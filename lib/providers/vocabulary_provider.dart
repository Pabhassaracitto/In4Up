import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';

import '../features/translation/glossary/glossary_store.dart';
import '../features/grammar/models/phrase_info.dart';
import '../models/concept_node.dart';
import '../models/learning_activity.dart';
import '../models/tipitaka_source_anchor.dart';
import '../models/vocab_context.dart';
import '../models/vocabulary_type.dart';
import '../models/review_topic_scope.dart';
import '../models/word_entry.dart';
import '../services/auth_service.dart';
import '../services/ipa_resolver.dart';
import '../services/learning_activity_service.dart';
import '../services/storage_service.dart';
import '../services/vocab_classifier.dart';
import '../services/vocabulary/vocabulary_form_index.dart';
import '../services/vocabulary/vocabulary_reconciliation.dart';
import '../services/vocabulary/vocab_phrase_analyzer.dart';
import '../services/vocab_sync_service.dart';
import '../services/vocabulary/vocab_topic_manager.dart';
import 'vocabulary_bridge.dart';

/// Kết quả đọc journal chủ đề: các bản ghi đọc được + số bản ghi HỎNG.
/// Bản hỏng ⇒ trạng thái journal CHƯA XÁC ĐỊNH ĐƯỢC (không biết có lượt
/// ghi dở đang treo hay không) ⇒ mọi thao tác chủ đề mới bị từ chối cho
/// tới khi bản hỏng được dọn (fail-closed thật, không tự sửa — HUB).
class _TopicOpsSnapshot {
  const _TopicOpsSnapshot(this.ops, this.unreadable);
  final List<TopicOperationJournal> ops;
  final int unreadable;
}

class VocabularyProvider extends ChangeNotifier {
  static const String _boxName = 'vocabulary_v2';
  static const String _metaBoxName = 'vocabulary_meta';
  static const String _formLinkOpsBoxName = 'vocabulary_form_link_ops_v1';

  /// PLAN-043 (ADR-0023) — kho Nút Khái niệm, box RIÊNG additive.
  /// Pha A chưa sync box này (chỉ `conceptId` đi theo JSON của từ).
  static const String _conceptBoxName = 'concept_nodes_v1';
  static const String _customLanguagesKey = 'custom_languages';
  static const String _customTopicsKey = 'custom_topics';

  /// VOCAB-TOPIC-MANAGE-001 (THƯ-54) — journal bền vững cho xoá/gộp chủ đề.
  /// Only additive: client cũ bỏ qua box này, không đổi schema từ vựng.
  static const String _topicOpsBoxName = 'vocab_topic_ops_v1';

  final List<WordEntry> _words = [];

  /// VOCAB-SAVE-AUDIT-001 + phản hồi HUB 251e (PR #380): các lượt ghi Hive
  /// đang bay của `_saveWord`. Trước đây `_box.put(...)` bị bỏ qua Future
  /// trong try/catch đồng bộ — lỗi ghi bất đồng bộ (đầy đĩa, box đóng)
  /// thành lỗi async không ai bắt, caller đồng bộ (`addWithAutoClassify`)
  /// luôn tưởng đã lưu bền. Nay mọi lượt ghi được theo dõi ở đây và
  /// [flushPendingWordSaves] chờ chúng hoàn tất thật.
  final Set<Future<bool>> _pendingWordSaves = <Future<bool>>{};

  /// Kết quả lượt ghi MỚI NHẤT theo từng entry (phản hồi HUB, PR #380):
  /// một lượt ghi lỗi đã complete và rời khỏi [_pendingWordSaves] vẫn còn
  /// vết ở đây — `flushPendingWordSaves(entryIds: ...)` đối chiếu chính
  /// entry đó thay vì chỉ nhìn các future còn đang bay, nên flush sau
  /// không thể trả `true` giả cho entry vừa ghi lỗi. Retry cùng entry ghi
  /// đè kết quả mới; ghi đồng thời thì lượt có số thứ tự lớn hơn thắng.
  final Map<String, bool> _saveResultByEntry = <String, bool>{};
  final Map<String, int> _saveSeqByEntry = <String, int>{};
  int _wordSaveSeq = 0;

  /// Lỗi ghi gần nhất của `_persistWord` (null = chưa lỗi / đã ghi lại được).
  Object? _lastWordSaveError;
  Object? get lastWordSaveError => _lastWordSaveError;

  VocabularyFormIndex? _formIndex;
  VocabularyFormIndex get formIndex => _formIndex ??= VocabularyFormIndex(_words);

  @override
  void notifyListeners() {
    _formIndex = null;
    super.notifyListeners();
  }

  /// Confirmed identity only: never derive a stem or merge review histories.
  WordEntry? resolveSurfaceForm(String text, {String? language,
      String? partOfSpeech, String? senseLabel}) => formIndex.resolve(text,
          language: language, partOfSpeech: partOfSpeech, senseLabel: senseLabel);

  /// Removing a mistaken relation never removes its source contexts/reviews.
  void unlinkSurfaceForm(String id, String form) {
    final entry = _words.where((word) => word.id == id).firstOrNull;
    if (entry == null) return;
    entry.surfaceForms.removeWhere((item) =>
        VocabularyFormIndex.key(item) == VocabularyFormIndex.key(form));
    entry.updatedAt = DateTime.now();
    _saveWord(entry);
    notifyListeners();
  }


  bool _reconciling = false;
  final List<FormLinkOperation> _formLinkOperations = [];

  Box<String> get _formLinkOpsBox => Hive.box<String>(_formLinkOpsBoxName);

  static Future<void> _ensureFormLinkOpsBoxOpen() async {
    if (!Hive.isBoxOpen(_formLinkOpsBoxName)) {
      await Hive.openBox<String>(_formLinkOpsBoxName);
    }
  }

  static Future<void> _ensureTopicOpsBoxOpen() async {
    if (!Hive.isBoxOpen(_topicOpsBoxName)) {
      await Hive.openBox<String>(_topicOpsBoxName);
    }
  }

  Box<String> get _topicOpsBox => Hive.box<String>(_topicOpsBoxName);

  /// Các trạng thái journal nghĩa là CÒN lượt ghi chưa phục hồi. Khi có bất
  /// kỳ lượt nào ở các trạng thái này (hoặc journal có bản hỏng), PHIÊN
  /// hiện tại bị khóa mọi thao tác chủ đề cho tới khi recovery hoàn tất
  /// (loadData / mở lại app) — không cho phép lượt mới đè lên dữ liệu nửa
  /// before/nửa after (phản hồi HUB 2026-12-31).
  static const Set<String> _unrecoveredTopicStatuses = {
    TopicOperationJournal.statusPending,
    TopicOperationJournal.statusFailed,
    TopicOperationJournal.statusUndoing,
  };

  /// Tuần tự hoá mọi thao tác xoá/gộp/hoàn tác chủ đề trong cùng một phiên,
  /// chặn hai lượt cùng đọc một before-snapshot rồi ghi đè nhau.
  Future<void> _topicOpTail = Future.value();

  Future<T> _runTopicOperation<T>(Future<T> Function() body) async {
    final previous = _topicOpTail;
    final gate = Completer<void>();
    _topicOpTail = gate.future;
    try {
      await previous.catchError((_) {});
      return await body();
    } finally {
      if (!gate.isCompleted) gate.complete();
    }
  }

  /// Kết quả đọc journal: các bản ghi đọc được + số bản ghi HỎNG.
  /// Bản hỏng ⇒ trạng thái journal CHƯA XÁC ĐỊNH ĐƯỢC (không biết có lượt
  /// ghi dở hay không) ⇒ mọi thao tác chủ đề mới bị từ chối cho tới khi
  /// bản hỏng được dọn (fail-closed thật, không tự sửa — phản hồi HUB).
  _TopicOpsSnapshot _loadTopicOperations() {
    if (!Hive.isBoxOpen(_topicOpsBoxName)) {
      return const _TopicOpsSnapshot(<TopicOperationJournal>[], 0);
    }
    final out = <TopicOperationJournal>[];
    var unreadable = 0;
    for (final raw in _topicOpsBox.values) {
      try {
        out.add(
            TopicOperationJournal.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (e) {
        unreadable++;
        debugPrint('⚠️ VocabularyProvider: corrupt topic op skipped: $e');
      }
    }
    return _TopicOpsSnapshot(out, unreadable);
  }

  /// Số bản ghi journal chủ đề không đọc được. >0 ⇒ thao tác chủ đề bị
  /// từ chối (xem [_loadTopicOperations]).
  int get unreadableTopicOps => _loadTopicOperations().unreadable;

  /// Đúng khi còn lượt chủ đề CHƯA phục hồi (`pending`/`failed`/`undoing`)
  /// hoặc journal có bản hỏng. Khi đúng, MỌI thao tác chủ đề — kể cả
  /// thêm/xoá tên chủ đề custom — bị từ chối cho tới khi recovery hoàn tất
  /// (loadData / khởi động lại); UI phải báo rõ.
  bool get topicOpsLocked {
    final snapshot = _loadTopicOperations();
    if (snapshot.unreadable > 0) return true;
    return snapshot.ops
        .any((o) => _unrecoveredTopicStatuses.contains(o.status));
  }

  /// Failpoint kiểm thử (HUB 2027-01-01): nếu >0, lượt ghi journal chủ đề
  /// ném [TopicWriteException] SAU khi ghi thành công đúng N entry rồi tự
  /// đặt lại về 0 — mô phỏng lỗi ghi thật (đĩa đầy/box đóng) giữa lô,
  /// chứng minh rollback/undoing/recovery trên đường lỗi thật.
  @visibleForTesting
  int debugTopicWriteFailAfterN = 0;

  /// The latest operation which still has safely undoable deltas. Loaded from
  /// the journal during [loadData], so a process restart does not lose undo.
  FormLinkReceipt? get latestUndoableFormLinkReceipt {
    final ordered = List<FormLinkOperation>.of(_formLinkOperations)
      ..sort((left, right) => left.createdAt.compareTo(right.createdAt));
    for (final operation in ordered.reversed) {
      if (operation.isUndoable) return _receiptFor(operation);
    }
    return null;
  }

  Future<void> _persistFormLinkOperation(FormLinkOperation operation) async {
    await _formLinkOpsBox.put(operation.id, jsonEncode(operation.toJson()));
  }

  FormLinkReceipt _receiptFor(FormLinkOperation operation) {
    final applied = <String, List<String>>{};
    final after = <String, String>{};
    for (final item in operation.targets) {
      if (item.state != 'applied') continue;
      applied[item.targetId] = item.forms;
      after[item.targetId] = item.afterStamp;
    }
    return FormLinkReceipt(
      operationId: operation.id,
      added: applied,
      afterStamps: after,
    );
  }

  /// No automatic merge: persist operation intent before adding confirmed aliases.
  Future<FormLinkReceipt> confirmFormLinks(List<FormLinkProposal> selected) async {
    if (_reconciling) throw StateError('Vocabulary review already running');
    await _ensureFormLinkOpsBoxOpen();
    _reconciling = true;
    try {
      final current = {for (final p in VocabularyReconciliation.preview(
        _words, limit: 1 << 30)) p.key: p};
      final entries = {for (final word in _words) word.id: word};
      final claimedForms = <String, String>{};
      final grouped = <String, List<String>>{};
      for (final proposal in selected) {
        final fresh = current[proposal.key];
        final target = entries[proposal.targetId];
        if (fresh == null || target == null ||
            fresh.sourceStamp != proposal.sourceStamp ||
            fresh.targetStamp != proposal.targetStamp) continue;
        final formKey = VocabularyFormIndex.key(proposal.surface);
        if (claimedForms[formKey] != null && claimedForms[formKey] != target.id) continue;
        if (target.surfaceForms.any((form) =>
            VocabularyFormIndex.key(form) == formKey)) continue;
        final targetForms = grouped.putIfAbsent(target.id, () => <String>[]);
        if (targetForms.any((form) => VocabularyFormIndex.key(form) == formKey)) continue;
        claimedForms[formKey] = target.id;
        targetForms.add(proposal.surface);
      }
      if (grouped.isEmpty) {
        return FormLinkReceipt(operationId: '', added: const {}, afterStamps: const {});
      }

      final targets = <FormLinkOperationItem>[];
      for (final entry in grouped.entries) {
        final target = entries[entry.key]!;
        final before = FormLinkProposal.stamp(target);
        final preview = WordEntry.fromJson(target.toJson());
        preview.surfaceForms.addAll(entry.value);
        targets.add(FormLinkOperationItem(
          targetId: target.id,
          forms: entry.value,
          beforeStamp: before,
          afterStamp: FormLinkProposal.stamp(preview),
        ));
      }
      final operation = FormLinkOperation(
        id: const Uuid().v4(),
        createdAt: DateTime.now(),
        targets: targets,
      );
      // Write-ahead intent: no vocabulary entry changes before this succeeds.
      await _persistFormLinkOperation(operation);
      _formLinkOperations.add(operation);
      await _applyFormLinkOperation(operation);
      return _receiptFor(operation);
    } finally {
      _reconciling = false;
      notifyListeners();
    }
  }

  Future<void> _applyFormLinkOperation(FormLinkOperation operation) async {
    operation.state = 'applying';
    await _persistFormLinkOperation(operation);
    for (final item in operation.targets) {
      if (item.state != 'pending') continue;
      final entry = _words.where((word) => word.id == item.targetId).firstOrNull;
      if (entry == null) {
        item.state = 'conflict';
        await _persistFormLinkOperation(operation);
        continue;
      }
      final currentStamp = FormLinkProposal.stamp(entry);
      if (currentStamp == item.afterStamp) {
        if (_isSyncEnabled) _sync.markDirty(entry.id);
        item.state = 'applied';
        await _persistFormLinkOperation(operation);
      } else if (currentStamp != item.beforeStamp) {
        item.state = 'conflict';
        await _persistFormLinkOperation(operation);
      } else {
        final previousForms = List<String>.of(entry.surfaceForms);
        final previousUpdatedAt = entry.updatedAt;
        entry.surfaceForms.addAll(item.forms);
        entry.updatedAt = DateTime.now();
        try {
          await _box.put(entry.id, jsonEncode(entry.toJson()));
        } catch (_) {
          entry.surfaceForms = previousForms;
          entry.updatedAt = previousUpdatedAt;
          rethrow;
        }
        if (_isSyncEnabled) _sync.markDirty(entry.id);
        item.state = 'applied';
        await _persistFormLinkOperation(operation);
      }
    }
    operation.state = operation.targets.any((item) => item.state == 'conflict')
        ? 'partial'
        : 'applied';
    await _persistFormLinkOperation(operation);
  }

  /// Explicitly replay an operation ID. Repeated calls never add aliases twice.
  Future<FormLinkReceipt?> replayFormLinkOperation(String operationId) async {
    if (_reconciling) throw StateError('Vocabulary review already running');
    await _ensureFormLinkOpsBoxOpen();
    _reconciling = true;
    try {
      final operation = _findFormLinkOperation(operationId);
      if (operation == null) return null;
      if (operation.state == 'applying') await _applyFormLinkOperation(operation);
      return _receiptFor(operation);
    } finally {
      _reconciling = false;
      notifyListeners();
    }
  }

  FormLinkOperation? _findFormLinkOperation(String id) {
    for (final operation in _formLinkOperations) {
      if (operation.id == id) return operation;
    }
    final raw = _formLinkOpsBox.get(id);
    if (raw == null) return null;
    try {
      final operation = FormLinkOperation.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      _formLinkOperations.add(operation);
      return operation;
    } catch (_) {
      return null;
    }
  }

  /// Undo only operation-owned aliases. Review/context edits are not in the
  /// fingerprint, while lexical edits or sync conflicts safely skip a target.
  Future<int> undoFormLinks(FormLinkReceipt receipt) async {
    if (receipt.operationId.isEmpty) return 0;
    if (_reconciling) throw StateError('Vocabulary review already running');
    await _ensureFormLinkOpsBoxOpen();
    _reconciling = true;
    try {
      final operation = _findFormLinkOperation(receipt.operationId);
      if (operation == null || operation.state == 'undone') return 0;
      operation.state = 'undoing';
      await _persistFormLinkOperation(operation);
      var removed = 0;
      for (final item in operation.targets) {
        if (item.state != 'applied') continue;
        final entry = _words.where((word) => word.id == item.targetId).firstOrNull;
        if (entry == null) {
          item.state = 'conflict';
          await _persistFormLinkOperation(operation);
          continue;
        }
        final currentStamp = FormLinkProposal.stamp(entry);
        if (currentStamp == item.beforeStamp) {
          if (_isSyncEnabled) _sync.markDirty(entry.id);
          item.state = 'undone';
          await _persistFormLinkOperation(operation);
          continue;
        }
        if (currentStamp != item.afterStamp) {
          item.state = 'conflict';
          await _persistFormLinkOperation(operation);
          continue;
        }
        final previousForms = List<String>.of(entry.surfaceForms);
        final previousUpdatedAt = entry.updatedAt;
        final beforeCount = entry.surfaceForms.length;
        entry.surfaceForms.removeWhere((form) => item.forms.any((added) =>
            VocabularyFormIndex.key(added) == VocabularyFormIndex.key(form)));
        entry.updatedAt = DateTime.now();
        try {
          await _box.put(entry.id, jsonEncode(entry.toJson()));
        } catch (_) {
          entry.surfaceForms = previousForms;
          entry.updatedAt = previousUpdatedAt;
          rethrow;
        }
        removed += beforeCount - entry.surfaceForms.length;
        if (_isSyncEnabled) _sync.markDirty(entry.id);
        item.state = 'undone';
        await _persistFormLinkOperation(operation);
      }
      operation.state = operation.targets.any((item) => item.state == 'applied')
          ? 'partial'
          : operation.targets.any((item) => item.state == 'conflict')
              ? 'partial'
              : 'undone';
      await _persistFormLinkOperation(operation);
      return removed;
    } finally {
      _reconciling = false;
      notifyListeners();
    }
  }

  Future<void> _recoverFormLinkOperations() async {
    _formLinkOperations.clear();
    for (final raw in _formLinkOpsBox.values) {
      try {
        final operation = FormLinkOperation.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        if (operation.id.isEmpty) continue;
        _formLinkOperations.add(operation);
      } catch (error) {
        debugPrint('Vocabulary form-link journal record skipped: $error');
      }
    }
    for (final operation in _formLinkOperations) {
      try {
        if (operation.state == 'applying') {
          await _applyFormLinkOperation(operation);
        } else if (operation.state == 'undoing') {
          await _resumeFormLinkUndo(operation);
        }
      } catch (error) {
        debugPrint('Vocabulary form-link recovery deferred: $error');
      }
    }
  }

  Future<int> _resumeFormLinkUndo(FormLinkOperation operation) async {
    var removed = 0;
    for (final item in operation.targets) {
      if (item.state != 'applied') continue;
      final entry = _words.where((word) => word.id == item.targetId).firstOrNull;
      if (entry == null) {
        item.state = 'conflict';
      } else {
        final currentStamp = FormLinkProposal.stamp(entry);
        if (currentStamp == item.beforeStamp) {
          if (_isSyncEnabled) _sync.markDirty(entry.id);
          item.state = 'undone';
        } else if (currentStamp != item.afterStamp) {
          item.state = 'conflict';
        } else {
          final previousForms = List<String>.of(entry.surfaceForms);
          final previousUpdatedAt = entry.updatedAt;
          final beforeCount = entry.surfaceForms.length;
          entry.surfaceForms.removeWhere((form) => item.forms.any((added) =>
              VocabularyFormIndex.key(added) == VocabularyFormIndex.key(form)));
          entry.updatedAt = DateTime.now();
          try {
            await _box.put(entry.id, jsonEncode(entry.toJson()));
          } catch (_) {
            entry.surfaceForms = previousForms;
            entry.updatedAt = previousUpdatedAt;
            rethrow;
          }
          removed += beforeCount - entry.surfaceForms.length;
          if (_isSyncEnabled) _sync.markDirty(entry.id);
          item.state = 'undone';
        }
      }
      await _persistFormLinkOperation(operation);
    }
    operation.state = operation.targets.any((item) => item.state == 'applied') ||
            operation.targets.any((item) => item.state == 'conflict')
        ? 'partial'
        : 'undone';
    await _persistFormLinkOperation(operation);
    return removed;
  }

  /// Explicit new sense, NOT a split/migration of existing reviews/evidence.
  /// The original stays intact; the new sense starts with three fresh skills.
  Future<WordEntry> createSeparateSense(String originalId, {
    required String senseLabel, required String meaning, String? partOfSpeech,
  }) async {
    if (_reconciling) throw StateError('Vocabulary review already running');
    final original = _words.firstWhere((entry) => entry.id == originalId);
    final label = senseLabel.trim();
    final definition = meaning.trim();
    final pos = (partOfSpeech ?? '').trim().toLowerCase();
    if (label.isEmpty || definition.isEmpty) throw ArgumentError('Sense and meaning required');
    if (_words.any((entry) => VocabularyFormIndex.key(entry.word) ==
        VocabularyFormIndex.key(original.word) && entry.languages.any((language) =>
          original.languages.any((other) => VocabularyFormIndex.languageKey(language) ==
              VocabularyFormIndex.languageKey(other))) &&
        VocabularyFormIndex.key(entry.senseLabel ?? '') == VocabularyFormIndex.key(label))) {
      throw ArgumentError('Sense already exists');
    }
    _reconciling = true;
    try {
      final entry = WordEntry(id: const Uuid().v4(), word: original.word,
        meaning: definition, senseLabel: label, partOfSpeech: pos.isEmpty ? null : pos,
        language: original.language, languages: List.of(original.languages),
        vocabType: original.vocabType);
      await _box.put(entry.id, jsonEncode(entry.toJson()));
      _words.add(entry);
      if (_isSyncEnabled) _sync.markDirty(entry.id);
      notifyListeners();
      return entry;
    } finally {
      _reconciling = false;
    }
  }

  /// Danh sách Nút Khái niệm (ADR-0023) — rỗng với dữ liệu cũ.
  final List<ConceptNode> _concepts = [];
  MasteryZone? _filterZone;
  VocabularyType? _filterType;
  String? _filterSource;
  String _searchQuery = '';
  bool _isLoading = false;

  String? _filterLanguage;
  String? _filterTopic;
  String? _filterLearningStatus;

  /// TPI-LEARN-002 — lọc theo độ khó dùng chung (đánh ở Đọc/PDF/Web/
  /// YouTube/Tipiṭaka đều đi qua `userDifficulty`).
  DifficultyLevel? _filterDifficulty;

  final Set<String> _customLanguages = {};
  final Set<String> _customTopics = {};

  final VocabSyncService _sync = VocabSyncService();
  final StorageService _storage = StorageService();
  bool _isSyncEnabled = false;
  StreamSubscription<AppUser?>? _authSub;
  String? _syncUid;

  /// Đổi mỗi lần bật/tắt đồng bộ: lượt bật cũ về muộn không được đụng vào
  /// trạng thái của phiên hiện tại.
  int _syncSession = 0;

  // ─── Getters ─────────────────────────────────────────────
  List<WordEntry> get allWords => _words;

  // ─── Nút Khái niệm (PLAN-043, ADR-0023) ──────────────────
  List<ConceptNode> get concepts => List.unmodifiable(_concepts);

  ConceptNode? conceptById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in _concepts) {
      if (c.id == id) return c;
    }
    return null;
  }

  ConceptNode? conceptForEntry(WordEntry entry) => conceptById(entry.conceptId);

  /// Các entry thành viên của một khái niệm (thứ tự kho).
  List<WordEntry> membersOfConcept(String conceptId) =>
      _words.where((w) => w.conceptId == conceptId).toList();

  /// Tập ngôn ngữ một khái niệm đã phủ (theo các thành viên hiện có).
  Set<String> languagesOfConcept(String conceptId) => {
        for (final w in membersOfConcept(conceptId))
          if (w.language.trim().isNotEmpty) w.language.trim(),
      };
  bool get isLoading => _isLoading;
  bool get isSyncEnabled => _isSyncEnabled;
  VocabularyType? get filterType => _filterType;
  String? get filterLanguage => _filterLanguage;
  String? get filterTopic => _filterTopic;
  String? get filterLearningStatus => _filterLearningStatus;
  DifficultyLevel? get filterDifficulty => _filterDifficulty;
  String? get filterSource => _filterSource;
  String get searchQuery => _searchQuery;

  SyncStatus get syncStatus => _sync.status.value;
  DateTime? get lastSyncedAt => _sync.lastSyncedAt.value;

  Set<String> get allLanguages {
    final Set<String> langs = <String>{};
    for (final w in _words) {
      langs.addAll(w.languages.where((l) => l.isNotEmpty));
    }
    langs.addAll(_customLanguages);
    if (langs.isEmpty) return {'en'};
    return langs;
  }

  Set<String> get allTopics {
    final Set<String> topics = <String>{};
    for (final w in _words) {
      topics.addAll(w.topics.where((t) => t.isNotEmpty));
    }
    topics.addAll(_customTopics);
    return topics;
  }

  /// Chủ đề → số từ, cho bảng chọn chủ đề ôn (gồm chủ đề tạo tay chưa có từ).
  Map<String, int> get topicWordCounts {
    final counts = {for (final t in allTopics) t: 0};
    for (final w in _words) {
      for (final t in w.topics.toSet()) {
        if (t.isNotEmpty) counts[t] = counts[t]! + 1;
      }
    }
    return counts;
  }

  /// VOCAB-TOPIC-REVIEW-001 — phạm vi chủ đề của hàng ôn. Owner chốt
  /// (2026-12-23): chỉ giữ khi app còn mở, mở lại app là ôn tất cả ⇒ CỐ Ý
  /// không ghi xuống storage. Tách khỏi [filterTopic] (lọc danh sách).
  ReviewTopicScope _reviewTopicScope = const ReviewTopicScope.all();
  ReviewTopicScope get reviewTopicScope => _reviewTopicScope;

  void setReviewTopicScope(ReviewTopicScope scope) {
    _reviewTopicScope = scope;
    notifyListeners();
  }

  bool isCustomLanguage(String lang) => _customLanguages.contains(lang);
  bool isCustomTopic(String topic) => _customTopics.contains(topic);

  ValueNotifier<SyncStatus> get syncStatusNotifier => _sync.status;
  ValueNotifier<DateTime?> get lastSyncedNotifier => _sync.lastSyncedAt;

  Future<void> syncNow({bool forceAll = false}) async {
    if (!_isSyncEnabled) return;
    try {
      final pulledCount = await _sync.pullFromFirestore(forceAll: forceAll);
      if (pulledCount > 0) {
        await _reloadFromHive();
      }
      // Chưa kéo được thì chưa đẩy: giữ thứ tự Pull before Push, và không giao
      // thêm lệnh ghi cho SDK khi mạng đang hỏng. Hàng đợi chờ lần thử lại.
      if (_sync.needsPull) return;
      await _sync.flushPending();
    } catch (e, stack) {
      debugPrint('❌ syncNow error: $e\n$stack');
    }
  }

  void bindAuthState() {
    // Stream thống nhất: Firebase plugin (Android/Win) hoặc REST fallback (Linux)
    _authSub?.cancel();
    try {
      _authSub = AuthService().authStateChanges.listen((user) async {
        if (user == null) {
          disableSync();
          return;
        }
        await enableSync(user.uid);
      });
    } catch (e) {
      debugPrint('⚠️ bindAuthState failed: $e');
    }
  }

  List<WordEntry> get displayedWords {
    var list = List<WordEntry>.from(_words);

    if (_filterZone != null) {
      list = list.where((w) => w.zone == _filterZone).toList();
    }
    if (_filterType != null) {
      list = list.where((w) => w.vocabType == _filterType).toList();
    }
    if (_filterSource != null && _filterSource!.isNotEmpty) {
      list = list
          .where((w) => w.contexts.any((c) => c.sourceName == _filterSource))
          .toList();
    }
    if (_filterLanguage != null) {
      list = list.where((w) => w.languages.contains(_filterLanguage)).toList();
    }
    if (_filterTopic != null) {
      list = list.where((w) => w.topics.contains(_filterTopic)).toList();
    }
    if (_filterDifficulty != null) {
      list = list.where((w) => w.userDifficulty == _filterDifficulty).toList();
    }
    if (_filterLearningStatus != null) {
      switch (_filterLearningStatus) {
        case 'due':
          list = list.where((w) => w.understandData.isDue || w.listenData.isDue || w.readData.isDue).toList();
          break;
        case 'learning':
          list = list.where((w) => w.mastery > 0.0 && w.mastery < 0.9).toList();
          break;
        case 'mastered':
          list = list.where((w) => w.mastery >= 0.9).toList();
          break;
        case 'blindSpot':
          list = list.where((w) => w.zone == MasteryZone.blindSpot).toList();
          break;
      }
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where((w) =>
              w.word.toLowerCase().contains(q) ||
              w.meaning.toLowerCase().contains(q) ||
              w.surfaceForms.any((form) => form.toLowerCase().contains(q)) ||
              w.contexts
                  .any((c) => c.surroundingText.toLowerCase().contains(q)))
          .toList();
    }
    return list;
  }

  // ─── By Type ─────────────────────────────────────────────
  Map<VocabularyType, List<WordEntry>> get wordsByType {
    final m = {for (final t in VocabularyType.values) t: <WordEntry>[]};
    for (final w in _words) {
      m[w.vocabType]!.add(w);
    }
    return m;
  }

  int get wordCount =>
      _words.where((w) => w.vocabType == VocabularyType.word).length;
  int get phraseCount =>
      _words.where((w) => w.vocabType == VocabularyType.phrase).length;
  int get sentenceCount =>
      _words.where((w) => w.vocabType == VocabularyType.sentence).length;

  // ─── By Source ─────────────────────────────────────────────
  Map<String, List<WordEntry>> get wordsBySource {
    final m = <String, List<WordEntry>>{};
    for (final w in _words) {
      for (final ctx in w.contexts) {
        final source = ctx.sourceName ?? 'Manual';
        m.putIfAbsent(source, () => []);
        if (!m[source]!.any((e) => e.id == w.id)) {
          m[source]!.add(w);
        }
      }
      if (w.contexts.isEmpty) {
        m.putIfAbsent('Manual', () => []).add(w);
      }
    }
    return m;
  }

  List<String> get allSources => wordsBySource.keys.toList()..sort();

  // ─── By Date ─────────────────────────────────────────────
  Map<String, List<WordEntry>> get wordsByDate {
    final m = <String, List<WordEntry>>{};
    for (final w in _words) {
      final key = _dateKey(w.createdAt);
      m.putIfAbsent(key, () => []).add(w);
    }
    return Map.fromEntries(
        m.entries.toList()..sort((a, b) => b.key.compareTo(a.key)));
  }

  String _dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  // ─── Frequent ─────────────────────────────────────────────
  List<WordEntry> get frequentlyEncountered =>
      _words.where((w) => w.encounterCount > 1).toList()
        ..sort((a, b) => b.encounterCount.compareTo(a.encounterCount));

  List<WordEntry> get addedToday {
    final now = DateTime.now();
    return _words
        .where((w) =>
            w.createdAt.year == now.year &&
            w.createdAt.month == now.month &&
            w.createdAt.day == now.day)
        .toList();
  }

  List<WordEntry> get addedThisWeek {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return _words.where((w) => w.createdAt.isAfter(cutoff)).toList();
  }

  // ─── By Zone ─────────────────────────────────────────────
  Map<MasteryZone, List<WordEntry>> get wordsByZone {
    final m = {for (final z in MasteryZone.values) z: <WordEntry>[]};
    for (final w in _words) {
      m[w.zone]!.add(w);
    }
    return m;
  }

  // ─── Review queue ─────────────────────────────────────────
  List<WordEntry> get dueWords => _words.where((w) => w.isDue).toList()
    ..sort((a, b) {
      final d = a.daysUntilDue.compareTo(b.daysUntilDue);
      return d != 0 ? d : a.mastery.compareTo(b.mastery);
    });

  int get dueCount => dueWords.length;
  int get totalDueCount => _words.fold(0, (s, w) => s + w.dueSkills.length);

  List<WordEntry> get learningWords =>
      _words.where((w) => w.totalReviews > 0 && w.mastery < 0.8).toList();

  List<WordEntry> get masteredWords =>
      _words.where((w) => w.mastery >= 0.8).toList();

  // ─── Statistics ─────────────────────────────────────────────
  int get total => _words.length;
  int get blindSpots => wordsByZone[MasteryZone.blindSpot]!.length;
  int get masteredCount => wordsByZone[MasteryZone.mastered]!.length;

  double get progress =>
      _words.isEmpty ? 0 : _words.fold(0.0, (s, w) => s + w.mastery) / total;
  double get avgUnderstand =>
      _words.isEmpty ? 0 : _words.fold(0.0, (s, w) => s + w.understand) / total;
  double get avgListen =>
      _words.isEmpty ? 0 : _words.fold(0.0, (s, w) => s + w.listen) / total;
  double get avgRead =>
      _words.isEmpty ? 0 : _words.fold(0.0, (s, w) => s + w.read) / total;

  int get totalReviewsAllTime => _words.fold(0, (s, w) => s + w.totalReviews);

  double get avgAccuracy {
    final r = _words.where((w) => w.totalReviews > 0);
    if (r.isEmpty) return 0;
    return r.fold(0.0, (s, w) => s + w.accuracy) / r.length;
  }

  int reviewsInLastDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return _words
        .where((w) => w.lastReviewed.isAfter(cutoff) && w.totalReviews > 0)
        .length;
  }

  int wordsAddedInLastDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return _words.where((w) => w.createdAt.isAfter(cutoff)).length;
  }

  // ═══════════════════════════════════════════════════════
  // PERSISTENCE
  // ═══════════════════════════════════════════════════════

  static Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(_boxName)) await Hive.openBox<String>(_boxName);
    if (!Hive.isBoxOpen(_metaBoxName)) await Hive.openBox<String>(_metaBoxName);
    if (!Hive.isBoxOpen(_conceptBoxName)) {
      await Hive.openBox<String>(_conceptBoxName);
    }
    if (!Hive.isBoxOpen('vocabulary_output_v1')) {
      await Hive.openBox<String>('vocabulary_output_v1');
    }
    await _ensureFormLinkOpsBoxOpen();
    await _ensureTopicOpsBoxOpen();
  }

  Box<String> get _box => Hive.box<String>(_boxName);
  Box<String> get _metaBox => Hive.box<String>(_metaBoxName);
  Box<String> get _conceptBox => Hive.box<String>(_conceptBoxName);

  Future<void> enableSync(String uid) async {
    if (_isSyncEnabled && _syncUid == uid) return;

    // Bật NGAY, trước khi chờ mạng: sửa đổi trong lúc chờ vẫn phải vào hàng
    // đợi, và mạng hỏng thì người dùng còn thấy trạng thái lỗi để thử lại.
    final session = ++_syncSession;
    _isSyncEnabled = true;
    _syncUid = uid;
    _sync.localRevision
      ..removeListener(_onSyncRevision)
      ..addListener(_onSyncRevision);
    notifyListeners();
    try {
      // ★ CHIẾN LƯỢC: Pull before Push
      final pulledCount = await _sync.initialize(uid);
      if (session != _syncSession) return;

      // Reload lại list để hiển thị dữ liệu mới kéo về
      if (pulledCount > 0) {
        await _reloadFromHive();
      }

      // Sau khi đã Pull an toàn, mới xử lý các thay đổi đang chờ (nếu có)
      if (!_sync.needsPull) await _sync.flushPending();
    } catch (e, stack) {
      debugPrint('❌ enableSync error: $e\n$stack');
      if (session == _syncSession) {
        _isSyncEnabled = false;
        _syncUid = null;
      }
    } finally {
      if (session == _syncSession) notifyListeners();
    }
  }

  void _onSyncRevision() => unawaited(_reloadFromHive());

  void disableSync() {
    _syncSession++;
    _sync.localRevision.removeListener(_onSyncRevision);
    _isSyncEnabled = false;
    _syncUid = null;
    _sync.dispose();
    notifyListeners();
  }

  Future<void> forcePushAll() => _sync.pushAll();

  /// PSRC-262 — chẩn đoán "từ đã lưu trên cloud có nhiều hơn đang hiển thị
  /// không". Trả về số liệu best-effort (không ghi/xoá gì) để UI giải thích
  /// cho người dùng và gợi ý "Đồng bộ lại toàn bộ" khi cloud có nhiều hơn.
  Future<VocabSyncDiagnostic> inspectSyncCounts() => _sync.inspectCounts();

  /// Số từ ĐANG ĐƯỢC HIỂN THỊ (sau lọc/tìm) — để UI đối chiếu với [total]
  /// (tổng đã lưu cục bộ) khi người dùng thấy danh sách "ít hơn mong đợi".
  int get displayedCount => displayedWords.length;

  /// Ghi một entry xuống Hive, theo dõi trong [_pendingWordSaves] để
  /// [flushPendingWordSaves] chờ được. Trả future KHÔNG BAO GIỜ lỗi (lỗi
  /// được gói thành `false` + [lastWordSaveError]) nên mọi caller cũ bỏ
  /// qua kết quả vẫn an toàn — caller mới cần bằng chứng ghi bền thì
  /// `await flushPendingWordSaves()`.
  Future<bool> _saveWord(WordEntry w) {
    final seq = ++_wordSaveSeq;
    final future = _persistWord(w, seq);
    _pendingWordSaves.add(future);
    unawaited(future.whenComplete(() => _pendingWordSaves.remove(future)));
    return future;
  }

  Future<bool> _persistWord(WordEntry w, int seq) async {
    try {
      // TRƯỚC ĐÂY: `_box.put(...)` không await — Future lỗi (đầy đĩa/box
      // đóng) thoát khỏi try/catch đồng bộ thành lỗi async bị nuốt.
      await _box.put(w.id, jsonEncode(w.toJson()));
      if (_isSyncEnabled) _sync.markDirty(w.id);
      // Đồng bộ MỘT CHIỀU → glossary dịch: WordEntry Pali/Phật học +
      // meaning có giá trị → entry domain=user (không ghi đè entry có sẵn).
      // Best-effort: không bao giờ làm hỏng việc lưu từ vựng.
      unawaited(_syncGlossary(w));
      _lastWordSaveError = null;
      _recordSaveResult(w.id, seq, true);
      return true;
    } catch (e) {
      _lastWordSaveError = e;
      debugPrint('VocabularyProvider._saveWord error: $e');
      _recordSaveResult(w.id, seq, false);
      return false;
    }
  }

  /// Ghi kết quả theo entry — lượt cũ hoàn tất muộn không ghi đè lượt mới.
  void _recordSaveResult(String entryId, int seq, bool ok) {
    if (seq >= (_saveSeqByEntry[entryId] ?? -1)) {
      _saveSeqByEntry[entryId] = seq;
      _saveResultByEntry[entryId] = ok;
    }
  }

  /// Chờ các lượt ghi Hive hoàn tất THẬT rồi đối chiếu kết quả theo chính
  /// entry (phản hồi HUB, PR #380):
  ///  * Lượt ghi lỗi ĐÃ complete trước khi gọi flush vẫn tính `false` —
  ///    không suy từ "không còn future nào đang bay".
  ///  * Retry cùng entry: kết quả mới nhất quyết định.
  ///  * Ghi đồng thời nhiều entry: chờ tất cả, đánh giá từng entry.
  ///
  /// Truyền [entryIds] để chỉ khẳng định các entry đó (đường sheet đơn
  /// lẻ). Không truyền = mọi entry từng được ghi trong phiên này.
  /// Entry CHƯA có lượt ghi nào trong phiên này là trung lập: không có
  /// lượt ghi để thất bại — entry có sẵn từ bản ghi trên đĩa và lần lưu
  /// này không đổi gì (`addWithAutoClassify` không gọi `_saveWord` khi
  /// không có thay đổi) thì vẫn bền theo bản ghi cũ. Chỉ lượt ghi đã
  /// THỬ và lỗi mới tính `false`, và nó còn vết theo entry kể cả sau khi
  /// future đã complete. Đây là bằng chứng ghi bền thay cho việc suy từ
  /// "addWithAutoClassify không ném lỗi" (nó chỉ chứng minh đã thêm vào
  /// bộ nhớ).
  Future<bool> flushPendingWordSaves({Iterable<String>? entryIds}) async {
    var ok = true;
    // Chỉ CHỜ các lượt đang bay hoàn tất (kết quả của chúng đã được ghi
    // vào map theo entry trước khi future complete) — không lấy kết quả
    // thô của lượt khác làm bẩn entry không liên quan khi flush có phạm vi.
    while (_pendingWordSaves.isNotEmpty) {
      await Future.wait(_pendingWordSaves.toList());
    }
    final ids = entryIds?.toSet();
    final recorded = ids == null
        ? _saveResultByEntry.values
        : ids.map((id) => _saveResultByEntry[id]);
    if (recorded.contains(false)) ok = false;
    return ok;
  }

  Future<void> _syncGlossary(WordEntry w) async {
    try {
      await GlossaryStore().syncFromWordEntry(w);
    } catch (e) {
      debugPrint('VocabularyProvider._syncGlossary error: $e');
    }
  }

  Future<void> loadData() async {
    _isLoading = true;
    notifyListeners();
    await _reloadFromHive();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _reloadFromHive() async {
    try {
      await ensureBoxOpen();
      _words.clear();
      _customLanguages
        ..clear()
        ..addAll(_readMetaSet(_customLanguagesKey));
      _customTopics
        ..clear()
        ..addAll(_readMetaSet(_customTopicsKey));
      _words.addAll(_box.values.map((json) {
        try {
          return WordEntry.fromJson(jsonDecode(json) as Map<String, dynamic>);
        } catch (e) {
          debugPrint('⚠️ VocabularyProvider: corrupt entry skipped: $e');
          return null;
        }
      }).whereType<WordEntry>());
      await _recoverFormLinkOperations();
      // PLAN-043 (ADR-0023) — tải kho khái niệm cùng nhịp; bản ghi hỏng
      // bỏ qua đúng một bản như từ vựng. Box rỗng (dữ liệu cũ) là bình thường.
      _concepts.clear();
      _concepts.addAll(_conceptBox.values.map((json) {
        try {
          return ConceptNode.fromJson(
              jsonDecode(json) as Map<String, dynamic>);
        } catch (e) {
          debugPrint('⚠️ VocabularyProvider: corrupt concept skipped: $e');
          return null;
        }
      }).whereType<ConceptNode>());
      // VOCAB-TOPIC-MANAGE-001: lượt xoá/gộp bị kill giữa lô được rollback
      // fail-closed khi mở lại app, không âm thầm hoàn tất nửa vời.
      await _recoverTopicOperations();
      debugPrint('VocabularyProvider: loaded ${_words.length} words');
    } catch (e) {
      debugPrint('VocabularyProvider._reloadFromHive error: $e');
    }
  }

  Set<String> _readMetaSet(String key) {
    try {
      final raw = _metaBox.get(key);
      if (raw == null || raw.isEmpty) return <String>{};
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _saveMetaSet(String key, Set<String> values) async {
    await _metaBox.put(key, jsonEncode(values.toList()..sort()));
  }

  // ═══════════════════════════════════════════════════════
  // NÚT KHÁI NIỆM — thao tác (PLAN-043 Pha A, ADR-0023)
  // Kỷ luật: nối/tháo chỉ đổi `conceptId` của entry rồi lưu qua
  // `_saveWord` (sync theo từ như thường); xoá khái niệm = tháo mọi
  // thành viên + bỏ node, KHÔNG xoá entry/ảnh của người dùng.
  // ═══════════════════════════════════════════════════════

  Future<void> _saveConcept(ConceptNode node) async {
    try {
      node.touch();
      await _conceptBox.put(node.id, jsonEncode(node.toJson()));
    } catch (e) {
      debugPrint('VocabularyProvider._saveConcept error: $e');
    }
  }

  Future<ConceptNode> createConcept({
    String gloss = '',
    String? domain,
    String? imageRef,
  }) async {
    final node = ConceptNode.create(
      gloss: gloss,
      domain: domain,
      imageRef: imageRef,
    );
    _concepts.add(node);
    await _saveConcept(node);
    notifyListeners();
    return node;
  }

  Future<void> updateConcept(ConceptNode node) async {
    await _saveConcept(node);
    notifyListeners();
  }

  WordEntry? _wordById(String id) {
    for (final w in _words) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Nối một entry vào khái niệm (ghi đè móc nối cũ nếu có).
  Future<void> linkEntryToConcept(String entryId, String conceptId) async {
    final entry = _wordById(entryId);
    if (entry == null || conceptById(conceptId) == null) return;
    if (entry.conceptId == conceptId) return;
    entry.conceptId = conceptId;
    await _saveWord(entry);
    notifyListeners();
  }

  /// Tháo entry khỏi khái niệm của nó (entry giữ nguyên mọi thứ khác).
  Future<void> unlinkEntryFromConcept(String entryId) async {
    final entry = _wordById(entryId);
    if (entry == null || entry.conceptId == null) return;
    entry.conceptId = null;
    await _saveWord(entry);
    notifyListeners();
  }

  /// Tạo khái niệm mới từ một nhóm entry (luồng "duyệt gợi ý nối") —
  /// gloss mặc định lấy nghĩa chính của entry đầu tiên nếu không truyền.
  Future<ConceptNode?> linkEntriesAsConcept(
    List<String> entryIds, {
    String? gloss,
  }) async {
    final entries = entryIds.map(_wordById).whereType<WordEntry>().toList();
    if (entries.length < 2) return null;
    final node = await createConcept(
      gloss: (gloss ?? '').trim().isNotEmpty
          ? gloss!.trim()
          : entries.first.meaning.trim(),
      // Ảnh chung khởi điểm: ảnh riêng đầu tiên có trong nhóm (chỉ là
      // giá trị khởi tạo của node — không đụng ảnh của entry nào).
      imageRef: entries
          .map((e) => (e.imageUrl ?? '').trim())
          .firstWhere((u) => u.isNotEmpty, orElse: () => ''),
    );
    if ((node.imageRef ?? '').isEmpty) node.imageRef = null;
    for (final e in entries) {
      e.conceptId = node.id;
      await _saveWord(e);
    }
    notifyListeners();
    return node;
  }

  /// Xoá khái niệm: tháo nối mọi thành viên trước, rồi bỏ node.
  Future<void> deleteConcept(String conceptId) async {
    for (final member in membersOfConcept(conceptId)) {
      member.conceptId = null;
      await _saveWord(member);
    }
    _concepts.removeWhere((c) => c.id == conceptId);
    try {
      await _conceptBox.delete(conceptId);
    } catch (e) {
      debugPrint('VocabularyProvider.deleteConcept error: $e');
    }
    notifyListeners();
  }

  // ═══════════════════════════════════════════════════════
  // FILTER ACTIONS
  // ═══════════════════════════════════════════════════════

  void setFilter(MasteryZone? zone) {
    _filterZone = _filterZone == zone ? null : zone;
    notifyListeners();
  }

  void setFilterType(VocabularyType? type) {
    _filterType = _filterType == type ? null : type;
    notifyListeners();
  }

  void setFilterSource(String? source) {
    _filterSource = _filterSource == source ? null : source;
    notifyListeners();
  }

  void setSearch(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    notifyListeners();
  }

  void clearAllFilters() {
    _filterZone = null;
    _filterType = null;
    _filterSource = null;
    _filterLanguage = null;
    _filterTopic = null;
    _filterLearningStatus = null;
    _filterDifficulty = null;
    _searchQuery = '';
    notifyListeners();
  }

  /// Bật/tắt lọc theo một mức độ khó (gọi lại với mức đang bật ⇒ tắt).
  void setFilterDifficulty(DifficultyLevel? level) {
    _filterDifficulty = _filterDifficulty == level ? null : level;
    notifyListeners();
  }

  void setFilterLanguage(String? lang) {
    _filterLanguage = _filterLanguage == lang ? null : lang;
    notifyListeners();
  }

  void setFilterTopic(String? topic) {
    _filterTopic = _filterTopic == topic ? null : topic;
    notifyListeners();
  }

  void setFilterLearningStatus(String? status) {
    _filterLearningStatus = _filterLearningStatus == status ? null : status;
    notifyListeners();
  }

  Future<void> addCustomLanguage(String lang, {bool select = true}) async {
    final normalized = lang.trim();
    if (normalized.isEmpty) return;
    _customLanguages.add(normalized);
    if (select) _filterLanguage = normalized;
    await _saveMetaSet(_customLanguagesKey, _customLanguages);
    notifyListeners();
  }

  Future<void> removeCustomLanguage(String lang) async {
    _customLanguages.remove(lang);
    if (_filterLanguage == lang) _filterLanguage = null;
    await _saveMetaSet(_customLanguagesKey, _customLanguages);
    notifyListeners();
  }

  /// Phản hồi HUB 2026-12-31: thêm/xoá tên chủ đề custom NỐI CHUNG hàng
  /// đợi với xoá/gộp/hoàn tác (`_runTopicOperation`) — tên trùng tập delta
  /// không còn bị xen giữa lượt và bị gỡ/khôi phục lại trái ý người dùng.
  /// Phiên còn lượt chưa phục hồi (`topicOpsLocked`) ⇒ fail-closed không đụng.
  Future<void> addCustomTopic(String topic, {bool select = true}) =>
      _runTopicOperation(() async {
        if (topicOpsLocked) return;
        final normalized = topic.trim();
        if (normalized.isEmpty) return;
        _customTopics.add(normalized);
        if (select) _filterTopic = normalized;
        await _saveMetaSet(_customTopicsKey, _customTopics);
        notifyListeners();
      });

  Future<void> removeCustomTopic(String topic) =>
      _runTopicOperation(() async {
        if (topicOpsLocked) return;
        _customTopics.remove(topic);
        if (_filterTopic == topic) _filterTopic = null;
        await _saveMetaSet(_customTopicsKey, _customTopics);
        notifyListeners();
      });

  // ═══════════════════════════════════════════════════════
  // VOCAB-TOPIC-MANAGE-001 (THƯ-54) — XOÁ / GỘP CHỦ ĐỀ AN TOÀN
  //
  // Mọi lượt ghi đi qua journal `vocab_topic_ops_v1`:
  //   pending → (ghi từng entry + metadata) → applied
  // Lỗi giữa lô ⇒ rollback về before; kill/restart ⇒ rollback pending;
  // lượt applied có undo bền vững qua [undoTopicOperation].
  // ═══════════════════════════════════════════════════════

  TopicChangePlan previewTopicChange({
    required TopicOperationKind kind,
    required String source,
    String? target,
  }) =>
      planTopicChange(
        words: _words,
        customTopics: _customTopics,
        kind: kind,
        source: source,
        target: target,
        filterTopic: _filterTopic,
        reviewTopicScope: _reviewTopicScope,
      );

  TopicOperationJournal? get latestUndoableTopicOperation {
    final applied = _loadTopicOperations()
        .ops
        .where((op) => op.status == TopicOperationJournal.statusApplied)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return applied.isEmpty ? null : applied.last;
  }

  Future<TopicMutationResult> deleteTopic(String source) =>
      _executeTopicChange(kind: TopicOperationKind.delete, source: source);

  Future<TopicMutationResult> mergeTopic(String source, String target) =>
      _executeTopicChange(
          kind: TopicOperationKind.merge, source: source, target: target);

  Future<TopicMutationResult> _executeTopicChange({
    required TopicOperationKind kind,
    required String source,
    String? target,
  }) =>
      _runTopicOperation(() async {
        await ensureBoxOpen();
        // Còn lượt chưa phục hồi hoặc journal hỏng ⇒ khóa phiên: không cho
        // lượt mới đè lên dữ liệu nửa before/nửa after (phản hồi HUB).
        if (topicOpsLocked) {
          return const TopicMutationResult.stale();
        }
        TopicChangePlan plan;
        try {
          plan = previewTopicChange(kind: kind, source: source, target: target);
        } on TopicPlanException catch (e) {
          return TopicMutationResult.invalid(e.failure);
        }
        // Fail-closed khi thao tác trùng/đồng thời hoặc sync đổi dữ liệu
        // giữa lúc xem trước và lúc bấm xác nhận. Không đọc được storage
        // (box đóng/hỏng) cũng tính là stale — không ghi khi không chắc.
        final bool matches;
        try {
          matches = _matchesCurrentTopicState(plan);
        } catch (e) {
          debugPrint('VocabularyProvider: topic state check failed: $e');
          return const TopicMutationResult.stale();
        }
        if (!matches) {
          return const TopicMutationResult.stale();
        }
        final op = TopicOperationJournal(
          id: const Uuid().v4(),
          plan: plan,
          status: TopicOperationJournal.statusPending,
          createdAt: DateTime.now(),
        );
        await _topicOpsBox.put(op.id, jsonEncode(op.toJson()));
        try {
          await _writeTopicJournal(op, forward: true);
          _applySessionTopicState(op.plan.impact, forward: true);
          final applied = op.copyWith(
            status: TopicOperationJournal.statusApplied,
            appliedAt: DateTime.now(),
          );
          await _topicOpsBox.put(applied.id, jsonEncode(applied.toJson()));
          notifyListeners();
          return TopicMutationResult.success(applied);
        } catch (e) {
          debugPrint('VocabularyProvider._executeTopicChange rollback: $e');
          var rollbackOk = true;
          try {
            await _writeTopicJournal(op, forward: false);
            _applySessionTopicState(op.plan.impact, forward: false);
          } catch (rollbackError) {
            rollbackOk = false;
            debugPrint(
                'VocabularyProvider._executeTopicChange ROLLBACK FAILED: $rollbackError');
          }
          await _topicOpsBox.put(
            op.id,
            jsonEncode(op.copyWith(
              status: rollbackOk
                  ? TopicOperationJournal.statusRolledBack
                  : TopicOperationJournal.statusFailed,
            ).toJson()),
          );
          notifyListeners();
          return TopicMutationResult.writeFailed(rolledBack: rollbackOk);
        }
      });

  Future<TopicMutationResult> undoTopicOperation(String opId) =>
      _runTopicOperation(() async {
        await ensureBoxOpen();
        // Khóa phiên khi còn lượt chưa phục hồi (của thao tác KHÁC) hoặc
        // journal hỏng — không hoàn tác đè lên dữ liệu nửa vời.
        if (topicOpsLocked) {
          return const TopicMutationResult.stale();
        }
        final snapshot = _loadTopicOperations();
        final op = snapshot.ops
            .where((o) =>
                o.id == opId &&
                o.status == TopicOperationJournal.statusApplied)
            .firstOrNull;
        if (op == null) return const TopicMutationResult.stale();
        // PRE-CHECK (phản hồi HUB 2027-01-01): mọi từ phải còn nguyên ở
        // `after` TRƯỚC khi ghi ý định hoàn tác. Có từ lệch (sync/người
        // dùng sửa khác before/after sau lô) ⇒ trả `stale` NGAY — không
        // ghi ý định, không sửa từ nào, không khóa phiên: nếu cứ ghi ngược
        // thì các từ đứng trước từ lệch đã bị hoàn tác partial rồi mới
        // gặp divergent ⇒ recovery lặp vô hạn, khóa vĩnh viễn.
        for (final change in op.plan.changes) {
          final w = _words.where((e) => e.id == change.wordId).firstOrNull;
          if (w == null || !sameTopicList(w.topics, change.after)) {
            return const TopicMutationResult.stale();
          }
        }
        try {
          // GHI Ý ĐỊNH hoàn tác BỀN VỮNG trước khi đụng dữ liệu (phản hồi
          // HUB): kill giữa undo để lại `undoing` — mở lại app sẽ TIẾP TỤC
          // hoàn tác idempotent thay vì bỏ lô nửa before/nửa after.
          await _topicOpsBox.put(
            op.id,
            jsonEncode(op
                .copyWith(status: TopicOperationJournal.statusUndoing)
                .toJson()),
          );
        } catch (e) {
          // Không ghi được ý định ⇒ CHƯA đụng dữ liệu nào, thao tác vẫn
          // `applied` nguyên vẹn, undo có thể thử lại.
          debugPrint(
              'VocabularyProvider.undoTopicOperation: không ghi được ý định: $e');
          return const TopicMutationResult.writeFailed(rolledBack: true);
        }
        try {
          await _writeTopicJournal(op, forward: false);
          _applySessionTopicState(op.plan.impact, forward: false);
          final undone = op.copyWith(
              status: TopicOperationJournal.statusRolledBack);
          await _topicOpsBox.put(undone.id, jsonEncode(undone.toJson()));
          notifyListeners();
          return TopicMutationResult.success(undone);
        } catch (e) {
          // GIỮ `undoing` (đã bền): recovery sẽ tiếp tục hoàn tác khi mở
          // lại app/đọc lại Hive thay vì bỏ lô nửa vời.
          debugPrint(
              'VocabularyProvider.undoTopicOperation failed — giữ undoing để phục hồi: $e');
          notifyListeners();
          return const TopicMutationResult.writeFailed(rolledBack: false);
        }
      });

  bool _matchesCurrentTopicState(TopicChangePlan plan) {
    final byId = {for (final w in _words) w.id: w};
    for (final change in plan.changes) {
      final w = byId[change.wordId];
      if (w == null || !sameTopicList(w.topics, change.before)) return false;
      final raw = _box.get(change.wordId);
      if (raw != null) {
        try {
          final stored =
              WordEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          if (!sameTopicList(stored.topics, change.before)) return false;
        } catch (_) {
          return false;
        }
      }
    }
    return _customTopics.length == plan.impact.customTopicsBefore.length &&
        _customTopics.containsAll(plan.impact.customTopicsBefore);
  }

  /// Ghi/journal theo một hướng; mỗi entry chỉ đổi `topics` + `updatedAt`.
  /// [TopicWriteException] khi ghi Hive lỗi hoặc entry đã phân nhánh ngoài
  /// before/after ⇒ caller rollback.
  Future<void> _writeTopicJournal(
    TopicOperationJournal op, {
    required bool forward,
  }) async {
    final changes = forward
        ? op.plan.changes
        : List<TopicWordChange>.of(op.plan.changes).reversed.toList();
    var written = 0;
    for (final change in changes) {
      final expected = forward ? change.before : change.after;
      final next = forward ? change.after : change.before;
      final w = _words.where((e) => e.id == change.wordId).firstOrNull;
      if (w == null) {
        throw TopicWriteException('entry ${change.wordId} missing');
      }
      if (!sameTopicList(w.topics, expected) &&
          !sameTopicList(w.topics, next)) {
        throw TopicWriteException('entry ${change.wordId} diverged');
      }
      if (sameTopicList(w.topics, next)) continue;
      w.topics = List.of(next);
      w.updatedAt = DateTime.now();
      final saved = await _saveWord(w);
      if (!saved) {
        w.topics = List.of(expected);
        throw TopicWriteException('hive write failed: ${change.wordId}');
      }
      written++;
      // Failpoint kiểm thử (HUB yêu cầu test lỗi ghi THỰC giữa lô, không
      // giả lập bằng phân nhánh dữ liệu): ném lỗi SAU khi ghi thành công
      // đúng N entry — mô phỏng đĩa đầy/box đóng lúc nửa chừng.
      if (debugTopicWriteFailAfterN > 0 &&
          written >= debugTopicWriteFailAfterN) {
        debugTopicWriteFailAfterN = 0;
        throw TopicWriteException(
            'failpoint: simulated hive failure after $written writes');
      }
    }
    // Metadata: áp dụng ĐÚNG delta của lượt này (phản hồi HUB 2026-12-31 —
    // TRƯỚC ĐÂY clear() toàn bộ rồi gán lại ⇒ chủ đề người dùng tạo SAU
    // thao tác bị xoá mất khi rollback/undo). Thêm/bỏ đúng cặp
    // {trước→sau} của chính lượt; chủ đề không liên quan được bảo toàn.
    // Chiều xuôi kiểm chặt (fail-closed); chiều ngược khoan dung để phục
    // hồi idempotent dù metadata đã sang after hay còn ở before.
    final metaBefore = op.plan.impact.customTopicsBefore;
    final metaAfter = op.plan.impact.customTopicsAfter;
    final metaAdded = forward
        ? metaAfter.difference(metaBefore)
        : metaBefore.difference(metaAfter);
    final metaRemoved = forward
        ? metaBefore.difference(metaAfter)
        : metaAfter.difference(metaBefore);
    if (forward) {
      for (final t in metaRemoved) {
        if (!_customTopics.contains(t)) {
          throw TopicWriteException('metadata "$t" missing before removal');
        }
      }
    }
    _customTopics.addAll(metaAdded);
    _customTopics.removeAll(metaRemoved);
    await _saveMetaSet(_customTopicsKey, _customTopics);
  }

  void _applySessionTopicState(
    TopicChangeImpact impact, {
    required bool forward,
  }) {
    if (forward) {
      if (_filterTopic == impact.filterTopicBefore) {
        _filterTopic = impact.filterTopicAfter;
      }
      if (_topicScopeEquals(_reviewTopicScope, impact.scopeBefore)) {
        _reviewTopicScope = impact.scopeAfter;
      }
    } else {
      if (_filterTopic == impact.filterTopicAfter) {
        _filterTopic = impact.filterTopicBefore;
      }
      if (_topicScopeEquals(_reviewTopicScope, impact.scopeAfter)) {
        _reviewTopicScope = impact.scopeBefore;
      }
    }
  }

  bool _topicScopeEquals(ReviewTopicScope a, ReviewTopicScope b) =>
      a.topics.length == b.topics.length && a.topics.containsAll(b.topics);

  Future<void> _recoverTopicOperations() =>
      // Nối chung hàng đợi với mọi thao tác chủ đề: recovery không va chạm
      // lượt đang ghi (sync reloadData giữa lượt sẽ đợi lượt hoàn tất rồi
      // mới phục hồi; lượt đã `applied`/`rolledBack` sẽ bị bỏ qua).
      _runTopicOperation(() async {
    final snapshot = _loadTopicOperations();
    if (snapshot.unreadable > 0) {
      // Không dọn được trạng thái không đọc được: không tự chế hành vi,
      // chỉ ghi rõ và CHẶN thao tác mới (xem [unreadableTopicOps]).
      debugPrint(
          '⚠️ VocabularyProvider: ${snapshot.unreadable} bản ghi journal chủ đề hỏng — '
          'thao tác chủ đề bị từ chối cho tới khi bản hỏng được dọn');
    }
    // Phục hồi idempotent: `pending`/`failed` = lượt ghi dở ⇒ rollback về
    // before; `undoing` = undo dở ⇒ TIẾP TỤC hoàn tác (từng từ đã ở before
    // thì bỏ qua, còn ở after thì trả về before, metadata áp delta — chạy
    // lại an toàn nhiều lần, phản hồi HUB về kill giữa undo).
    final ops = snapshot.ops
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final op in ops) {
      if (!_unrecoveredTopicStatuses.contains(op.status)) {
        continue;
      }
      try {
        await _writeTopicJournal(op, forward: false);
        _applySessionTopicState(op.plan.impact, forward: false);
        await _topicOpsBox.put(
          op.id,
          jsonEncode(
              op.copyWith(status: TopicOperationJournal.statusRolledBack)
                  .toJson()),
        );
      } catch (e) {
        debugPrint('⚠️ VocabularyProvider._recoverTopicOperations failed: $e');
      }
    }
  });

  // ═══════════════════════════════════════════════════════
  // CRUD ACTIONS
  // ═══════════════════════════════════════════════════════

  void addWord(WordEntry w) {
    // Kiểm tra trùng lặp dựa trên ID hoặc từ (normalize)
    if (_words.any(
        (e) => e.id == w.id || e.word.toLowerCase() == w.word.toLowerCase())) {
      debugPrint('Word already exists: ${w.word}');
      return;
    }
    _words.add(w);
    _saveWord(w);
    _recordLearningEvent(w.word);
    notifyListeners();
    // READ-IPA-002: điền IPA còn trống theo waterfall (không đè dữ liệu có).
    _scheduleIpaResolve(w.id);
  }

  /// Điền IPA cho entry [id] nếu vẫn đang trống — theo mode
  /// `ipa_save_source` (auto/dict/g2p/off). Async (tra từ điển SQLite +
  /// CMU), không block luồng lưu; nếu user gõ tay trước khi resolve xong
  /// thì resolve thấy đã có giá trị → bỏ (invariant không ghi đè).
  void _scheduleIpaResolve(String id) {
    final mode = IpaSaveMode.fromName(_storage.getIpaSaveSource());
    if (mode == IpaSaveMode.off) return;
    WordEntry? w;
    for (final e in _words) {
      if (e.id == id) {
        w = e;
        break;
      }
    }
    if (w == null || (w.phonetic ?? '').trim().isNotEmpty) return;
    unawaited(_resolveIpaFor(id, mode));
  }

  Future<void> _resolveIpaFor(String id, IpaSaveMode mode) async {
    WordEntry? w;
    for (final e in _words) {
      if (e.id == id) {
        w = e;
        break;
      }
    }
    if (w == null || (w.phonetic ?? '').trim().isNotEmpty) return;

    final res = await IpaResolver.resolve(w.word, mode: mode);
    if (res == null) return;

    // Re-check sau await: user có thể đã gõ tay / xóa từ trong lúc tra.
    WordEntry? cur;
    for (final e in _words) {
      if (e.id == id) {
        cur = e;
        break;
      }
    }
    if (cur == null || (cur.phonetic ?? '').trim().isNotEmpty) return;
    cur.phonetic = res.ipa;
    cur.phoneticSource = res.source;
    cur.updatedAt = DateTime.now();
    _saveWord(cur);
    notifyListeners();
  }

  void addWords(List<WordEntry> words) {
    bool changed = false;
    for (final w in words) {
      if (_words.any((e) => e.word.toLowerCase() == w.word.toLowerCase())) {
        continue;
      }
      _words.add(w);
      _saveWord(w);
      _recordLearningEvent(w.word);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// HOME-STREAK-001 — "lưu/import từ" là một hoạt động học thật.
  ///
  /// Khoá theo chính từ (đã normalize) nên nhập lại cùng một từ trong ngày
  /// không làm số liệu tăng thêm; gọi ở đây, KHÔNG gọi trong build().
  void _recordLearningEvent(String word) {
    final key = word.trim().toLowerCase();
    if (key.isEmpty) return;
    unawaited(LearningActivityService.instance.record(
      LearningActivityKind.vocabulary,
      sourceKey: key,
    ));
  }


  /// Enriches an existing vocabulary item with a lossless Tipiṭaka source
  /// pointer instead of creating a duplicate Worklist entry.
  void addTipitakaContextToWord(
    String wordId,
    TipitakaSourceAnchor anchor,
    TipitakaContextSnapshot snapshot,
  ) {
    try {
      final word = _words.firstWhere((item) => item.id == wordId);
      word.addTipitakaContext(anchor, snapshot);
      _saveWord(word);
      notifyListeners();
    } catch (_) {
      debugPrint('addTipitakaContextToWord: word $wordId not found');
    }
  }

  WordEntry addWithAutoClassify({
    required String text,
    String meaning = '',
    String? phonetic,
    String? phoneticSource,
    VocabContext? context,
    VocabularyType? forceType,
    String language = 'en',
    String? topic,
    String? canonicalText,
    bool applyTypeToExisting = false,
    bool forceIndependent = false,
  }) {
    final normalized = (canonicalText ?? text).trim();
    if (normalized.isEmpty) throw ArgumentError.value(canonicalText ?? text, 'text');
    // Explicit canonical saves are scoped to a language. Old write callers
    // retain exact-only behavior; guesses never silently redirect writes.
    final existing = canonicalText == null
        ? (forceIndependent
            ? formIndex.exact(normalized, language: language)
            : resolveSurfaceForm(normalized))
        : formIndex.exact(normalized, language: language);
    final analysis = VocabPhraseAnalyzer.classify(normalized, language: language);
    final surface = text.trim();

    if (existing != null) {
      bool changed = false;
      if (applyTypeToExisting && forceType != null &&
          existing.vocabType != forceType) {
        existing.vocabType = forceType;
        changed = true;
      }
      if (canonicalText != null && surface.isNotEmpty &&
          VocabularyFormIndex.key(surface) != VocabularyFormIndex.key(existing.word) &&
          !existing.surfaceForms.contains(surface)) {
        existing.surfaceForms.add(surface);
        changed = true;
      }
      if (existing.phraseKind == null && analysis != null) {
        existing.phraseKind = analysis.kind.wireName;
        changed = true;
      }
      if (context != null) {
        existing.addContext(context);
        changed = true;
      }
      // A quick-save of a linked spelling must not fill the lemma's IPA or
      // definition from the surface form. Explicit forms carry target metadata.
      final canFillDetails = canonicalText != null ||
          VocabularyFormIndex.key(surface) == VocabularyFormIndex.key(existing.word);
      // Smart-fill: chỉ BỔ SUNG chỗ trống / tag mới — không ghi đè dữ liệu cũ
      if (canFillDetails && (phonetic ?? '').trim().isNotEmpty &&
          (existing.phonetic ?? '').trim().isEmpty) {
        existing.phonetic = phonetic!.trim();
        existing.phoneticSource = phoneticSource;
        changed = true;
      }
      if (canFillDetails && meaning.trim().isNotEmpty && existing.meaning.trim().isEmpty) {
        existing.meaning = meaning.trim();
        existing.isUnborn = false;
        changed = true;
      }
      if ((topic ?? '').trim().isNotEmpty) {
        existing.addTopic(topic!.trim());
        changed = true;
      }
      if (canFillDetails && language.trim().isNotEmpty) {
        existing.addLanguage(language.trim());
        changed = true;
      }
      if (changed) {
        existing.updatedAt = DateTime.now();
        _saveWord(existing);
        notifyListeners();
        if ((existing.phonetic ?? '').trim().isEmpty) {
          _scheduleIpaResolve(existing.id);
        }
      }
      return existing;
    }

    final type = forceType ?? (analysis != null
        ? VocabularyType.phrase : VocabClassifier.classify(normalized));

    final entry = WordEntry(
      id: 'v_${DateTime.now().millisecondsSinceEpoch}_${_words.length}',
      word: normalized,
      meaning: meaning,
      surfaceForms: canonicalText != null && surface.isNotEmpty &&
          VocabularyFormIndex.key(surface) != VocabularyFormIndex.key(normalized)
          ? [surface] : [],
      // Grammar subtype describes the recognized span independently of the
      // user's lexical-container choice (word/phrase/sentence).
      phraseKind: analysis?.kind.wireName,
      phonetic: phonetic,
      phoneticSource: phoneticSource,
      vocabType: type,
      contexts: context != null ? [context] : [],
      isUnborn: meaning.trim().isEmpty,
      language: language,
      topics: (topic ?? '').trim().isNotEmpty ? [topic!.trim()] : const [],
    );

    _words.add(entry);
    _saveWord(entry);
    notifyListeners();
    _scheduleIpaResolve(entry.id);
    return entry;
  }

  void addContextToWord(String wordId, VocabContext context) {
    try {
      final w = _words.firstWhere((w) => w.id == wordId);
      w.addContext(context);
      _saveWord(w);
      notifyListeners();
    } catch (_) {
      debugPrint('addContextToWord: word $wordId not found');
    }
  }

  DecomposeResult autoDecompose(String text, VocabularyType type) {
    return VocabClassifier.decompose(text, type);
  }

  List<WordEntry> saveDecomposeResults({
    required String parentId,
    required List<String> selectedWords,
    required List<String> selectedPhrases,
    required Map<String, String> meanings,
    VocabContext? sharedContext,
  }) {
    final created = <WordEntry>[];

    for (final word in selectedWords) {
      final entry = addWithAutoClassify(
        text: word,
        meaning: meanings[word] ?? '',
        forceType: VocabularyType.word,
        context: sharedContext,
      );
      _linkParentChild(parentId, entry.id);
      created.add(entry);
    }

    for (final phrase in selectedPhrases) {
      final entry = addWithAutoClassify(
        text: phrase,
        meaning: meanings[phrase] ?? '',
        forceType: VocabularyType.phrase,
        context: sharedContext,
      );
      _linkParentChild(parentId, entry.id);
      created.add(entry);
    }

    notifyListeners();
    return created;
  }

  void _linkParentChild(String parentId, String childId) {
    if (parentId == childId) return;
    try {
      final parent = _words.firstWhere((w) => w.id == parentId);
      final child = _words.firstWhere((w) => w.id == childId);
      parent.addChild(childId);
      child.addParent(parentId);
      _saveWord(parent);
      _saveWord(child);
    } catch (_) {
      debugPrint('_linkParentChild: parent or child not found');
    }
  }

  List<WordEntry> getChildren(String parentId) {
    try {
      final parent = _words.firstWhere((w) => w.id == parentId);
      return _words.where((w) => parent.childIds.contains(w.id)).toList();
    } catch (_) {
      return [];
    }
  }

  List<WordEntry> getParents(String childId) {
    try {
      final child = _words.firstWhere((w) => w.id == childId);
      return _words.where((w) => child.parentIds.contains(w.id)).toList();
    } catch (_) {
      return [];
    }
  }

  List<WordEntry> getRelated(String wordId) {
    return [...getParents(wordId), ...getChildren(wordId)];
  }

  void updateWord(String id,
      {String? word,
      String? meaning,
      String? partOfSpeech,
      String? senseLabel,
      String? expressionId,
      String? phonetic,
      String? example,
      String? language,
      String? topic,
      List<String>? topics,
      List<String>? languages,
      VocabularyType? vocabType}) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      if (word != null) w.word = word;
      if (partOfSpeech != null) w.partOfSpeech = partOfSpeech.trim().isEmpty ? null : partOfSpeech.trim().toLowerCase();
      if (senseLabel != null) w.senseLabel = senseLabel.trim().isEmpty ? null : senseLabel.trim();
      if (expressionId != null) w.expressionId = expressionId.trim().isEmpty ? null : expressionId.trim();
      if (meaning != null) {
        w.meaning = meaning;
        if (meaning.trim().isNotEmpty) w.isUnborn = false;
      }
      if (phonetic != null) {
        w.phonetic = phonetic;
        // Sửa tay trong EditSheet/bulk-edit → nguồn là 'user';
        // xóa trắng → bỏ cả nguồn (lần lưu sau resolver điền lại theo mode).
        w.phoneticSource =
            phonetic.trim().isEmpty ? null : 'user';
        if (phonetic.trim().isNotEmpty) w.isUnborn = false;
      }
      if (example != null) {
        w.example = example;
        if (example.trim().isNotEmpty) w.isUnborn = false;
      }
      if (language != null) w.language = language;
      // topic: thay chủ đề CHÍNH, giữ nguyên các chủ đề còn lại
      if (topic != null) {
        final v = topic.trim();
        final rest = w.topics.length > 1 ? w.topics.sublist(1) : const <String>[];
        w.topics = v.isEmpty ? rest : [v, ...rest];
      }
      if (topics != null) w.setTopics(topics);
      if (languages != null) w.setLanguages(languages);
      if (vocabType != null) w.vocabType = vocabType;
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void updateNotes(String id, String notes) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.personalNotes = notes;
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  /// Cập nhật hình ảnh cho từ vựng (slot 1 — ảnh chính).
  ///
  /// VOCAB-MEDIA-003 (ADR-0013): truyền null/rỗng = XOÁ ảnh chính; nếu từ
  /// đang có ảnh thứ hai (slot 2) thì ảnh phụ LÊN THAY (không mất dữ liệu —
  /// cùng quy tắc `WordEntry.setMediaSlot`).
  void updateImageUrl(String id, String? imageUrl) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.setMediaSlot(1, imageUrl);
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  /// VOCAB-MEDIA-003 (ADR-0013) — cập nhật ảnh thứ hai (slot 2).
  /// null/rỗng = xoá ảnh phụ (không đụng ảnh chính).
  void updateImageUrl2(String id, String? imageUrl2) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.setMediaSlot(2, imageUrl2);
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  /// VOCAB-MEDIA-003 (ADR-0013) — ghi cả 2 slot một lúc.
  ///
  /// Ghi slot 2 TRƯỚC rồi mới slot 1: nếu [primary] null mà [secondary] cũng
  /// null thì `setMediaSlot(1, null)` xoá hẳn (không promote nhầm ảnh phụ
  /// vừa bị xoá ở slot 2).
  void updateMediaSlots(String id, String? primary, String? secondary) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.setMediaSlot(2, secondary);
      w.setMediaSlot(1, primary);
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  /// VOCAB-MEDIA-003 (ADR-0013) — hoán đổi ảnh chính ↔ ảnh phụ
  /// ("Đặt làm ảnh chính" ở ô minh họa 2 khung).
  void swapImageSlots(String id) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.swapMediaSlots();
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void updateDifficulty(String id, DifficultyLevel? difficulty) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.userDifficulty = difficulty;
      w.updatedAt = DateTime.now();
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  WordEntry upsertDifficulty({
    required String text,
    required DifficultyLevel difficulty,
    VocabContext? context,
    VocabularyType? forceType,
    String meaning = '',
    String? phonetic,
    String language = 'en',
    String? topic,
  }) {
    final entry = addWithAutoClassify(
      text: text,
      meaning: meaning,
      phonetic: phonetic,
      forceType: forceType,
      context: context,
      language: language,
      topic: topic,
    );
    entry.userDifficulty = difficulty;
    entry.updatedAt = DateTime.now();
    _saveWord(entry);
    notifyListeners();
    return entry;
  }

  void removeWord(String id) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      for (final pid in w.parentIds) {
        try {
          final parent = _words.firstWhere((p) => p.id == pid);
          parent.removeChild(id);
          _saveWord(parent);
        } catch (_) {}
      }
      for (final cid in w.childIds) {
        try {
          final child = _words.firstWhere((c) => c.id == cid);
          child.removeParent(id);
          _saveWord(child);
        } catch (_) {}
      }
    } catch (_) {}

    _words.removeWhere((w) => w.id == id);
    _box.delete(id);
    if (_isSyncEnabled) _sync.markDeleted(id);
    notifyListeners();
  }

  void updateWordScore(String id, Skill skill, double value) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.updateScore(skill, value);
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void updateWordAllScores(String id, double u, double l, double r) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.updateAllScores(u, l, r);
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void quickAnswerWord(String id, Skill skill, bool correct) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.quickAnswer(skill, correct);
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void reviewWord(String id, int quality) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.review(quality: quality);
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void reviewWordSkill(String id, Skill skill, int quality) {
    try {
      final w = _words.firstWhere((w) => w.id == id);
      w.reviewSkill(skill, quality);
      _saveWord(w);
      notifyListeners();
    } catch (_) {}
  }

  void setWordZone(String id, MasteryZone zone) => setWordsZone([id], zone);

  /// Move a batch with one notification. As in [WordEntry.setZone], changing
  /// zones sets all three skill scores to the destination's defaults without
  /// merging their review histories. The current zone is a no-op, so an
  /// accidental drop cannot reset its existing scores.
  void setWordsZone(Iterable<String> ids, MasteryZone zone) {
    final wanted = ids.toSet();
    if (wanted.isEmpty) return;
    var changed = false;
    for (final word in _words) {
      if (!wanted.contains(word.id) || word.zone == zone) continue;
      word.setZone(zone);
      _saveWord(word);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  WordEntry? findByWord(String word) {
    final normalized = word.toLowerCase().trim();
    try {
      return _words.firstWhere((w) => w.word.toLowerCase() == normalized);
    } catch (_) {
      return null;
    }
  }

  /// Tra cứu theo id (LOTTIE-001: materializer cần đọc imageUrl hiện tại
  /// trước khi thay URL bằng path local — tránh đè ảnh user vừa đổi tay).
  WordEntry? findById(String id) {
    try {
      return _words.firstWhere((w) => w.id == id);
    } catch (_) {
      return null;
    }
  }

  bool hasWord(String word) => findByWord(word) != null;

  List<WordEntry> getDueForSkill(Skill skill) =>
      _words.where((w) => !w.isRetiredFromWidget && w.isSkillDue(skill)).toList()
        ..sort((a, b) =>
            a.skillDaysUntilDue(skill).compareTo(b.skillDaysUntilDue(skill)));

  /// PLAN-054 (ADR-0048) — các từ người dùng đã đánh dấu «✓ Đã thuộc / Xong không ôn»
  /// trên Widget màn hình chính (có thể khôi phục 1 chạm bất kỳ lúc nào).
  List<WordEntry> get widgetRetiredWords =>
      _words.where((w) => w.isRetiredFromWidget).toList()
        ..sort((a, b) => b.widgetRetiredAt!.compareTo(a.widgetRetiredAt!));

  /// PLAN-054 (ADR-0048) — áp dụng kết quả chấm nhanh từ Widget lên [entry].
  ///
  /// Bảo toàn Golden Rule #2:
  /// - Tuyệt đối KHÔNG gộp 3 điểm và KHÔNG tự động chạm `listenData` (vì thao
  ///   tác trên màn hình chính là đọc/nhớ nghĩa thị giác, chưa nghe âm thanh).
  /// - Dùng chính `SkillReviewData.review(q)` → `SM2Algorithm.calculate()` chuẩn
  ///   theo `ADR-0001`.
  static bool applyWidgetOutcomeToEntry(
    WordEntry entry, {
    required String outcome,
    DateTime? actedAt,
  }) {
    final ts = actedAt ?? DateTime.now();
    switch (outcome) {
      case 'again':
        entry.widgetRetiredAt = null;
        entry.understandData.review(1);
        if (entry.readData.isDue) {
          entry.readData.review(1);
        }
        entry.lastReviewed = ts;
        entry.updatedAt = ts;
        return true;
      case 'later':
        entry.understandData.review(4);
        if (entry.readData.isDue) {
          entry.readData.review(4);
        }
        entry.lastReviewed = ts;
        entry.updatedAt = ts;
        return true;
      case 'mastered':
        entry.widgetRetiredAt = ts;
        entry.understandData.review(5);
        entry.readData.review(5);
        entry.lastReviewed = ts;
        entry.updatedAt = ts;
        return true;
      default:
        return false;
    }
  }

  /// Áp dụng 1 sự kiện chấm nhanh từ Widget (tra theo `id`, fallback theo `word`).
  bool applyWidgetQuickOutcome(
    String id, {
    String? fallbackWord,
    required String outcome,
    DateTime? actedAt,
  }) {
    WordEntry? target = findById(id);
    if (target == null && fallbackWord != null && fallbackWord.trim().isNotEmpty) {
      target = findByWord(fallbackWord);
    }
    if (target == null) return false;
    final ok = applyWidgetOutcomeToEntry(
      target,
      outcome: outcome,
      actedAt: actedAt,
    );
    if (!ok) return false;
    _saveWord(target);
    _recordLearningEvent(target.word);
    notifyListeners();
    return true;
  }

  /// Đồng bộ chiều về kết quả ôn tập từ Vườn Nhớ (`MemoryController`) sang
  /// [WordEntry] tương ứng mà vẫn bảo toàn tuyệt đối Golden Rule #2 (`ADR-0001`):
  /// - KHÔNG bao giờ chạm vào `listenData` (vì thẻ Vườn Nhớ là ôn thị giác).
  /// - Cập nhật `understandData` (hoặc `readData` khi thẻ bật lật nghĩa trước)
  ///   qua chuẩn `SM2Algorithm.calculate()` của `SkillReviewData.review(quality)`.
  /// - Gán `lastReviewed = actedAt` khớp chính xác với `MemoryItem.lastReviewedAt`
  ///   để không gây vòng lặp đồng bộ hai chiều.
  bool applyMemoryReviewOutcome({
    required String memoryItemId,
    required String word,
    required int quality,
    bool meaningFirst = false,
    bool retired = false,
    DateTime? actedAt,
  }) {
    WordEntry? target;
    if (memoryItemId.startsWith('vocab_')) {
      target = findById(memoryItemId.substring(6));
    }
    if (target == null) {
      final normalized = word.trim();
      if (normalized.isNotEmpty) {
        target = formIndex.exact(normalized);
        if (target == null) {
          final lower = normalized.toLowerCase();
          final matches = _words
              .where((w) => w.word.trim().toLowerCase() == lower)
              .toList();
          if (matches.length == 1) {
            target = matches.first;
          }
        }
      }
    }
    if (target == null) return false;

    final ts = actedAt ?? DateTime.now();
    final q = quality.clamp(0, 5);
    if (q < 3) {
      target.widgetRetiredAt = null;
    }
    if (retired) {
      target.widgetRetiredAt = ts;
      target.understandData.review(5);
      target.readData.review(5);
    } else if (meaningFirst) {
      target.readData.review(q);
    } else {
      target.understandData.review(q);
    }
    target.lastReviewed = ts;
    target.updatedAt = ts;
    _saveWord(target);
    _recordLearningEvent(target.word);
    notifyListeners();
    return true;
  }

  /// Khôi phục 1 từ đã đánh dấu «✓ Đã thuộc» trên Widget về hàng đợi nhắc ôn.
  bool restoreWidgetRetiredWord(String id) {
    final target = findById(id);
    if (target == null || target.widgetRetiredAt == null) return false;
    target.widgetRetiredAt = null;
    target.updatedAt = DateTime.now();
    _saveWord(target);
    notifyListeners();
    return true;
  }

  /// Khôi phục toàn bộ từ đã ẩn khỏi hàng đợi Widget.
  int restoreAllWidgetRetiredWords() {
    var count = 0;
    final now = DateTime.now();
    for (final w in _words) {
      if (w.widgetRetiredAt != null) {
        w.widgetRetiredAt = null;
        w.updatedAt = now;
        _saveWord(w);
        count++;
      }
    }
    if (count > 0) notifyListeners();
    return count;
  }

  /// Ghi nhận tiếp xúc thị giác từ «Từ Đập Vào Mắt» (không nâng điểm SM-2).
  void incrementWordGlance(String id, {int delta = 1}) {
    if (delta <= 0) return;
    final target = findById(id);
    if (target == null) return;
    target.glanceCount += delta;
    _saveWord(target);
    notifyListeners();
  }

  List<WordEntry> weakest(Skill skill, {int count = 10}) =>
      (List<WordEntry>.from(_words)
            ..sort((a, b) => a.scoreOf(skill).compareTo(b.scoreOf(skill))))
          .take(count)
          .toList();

  List<WordEntry> importFromText(String text, {String defaultMeaning = ''}) {
    final words = text
        .split(RegExp(r'\s+'))
        .map((w) => w.trim().toLowerCase())
        .where((w) => w.length > 1)
        .toSet()
        .toList();

    final newWords = <WordEntry>[];
    for (final word in words) {
      if (!hasWord(word)) {
        final entry = WordEntry(
          id: 'w_${DateTime.now().millisecondsSinceEpoch}_${newWords.length}',
          word: word,
          meaning: defaultMeaning,
        );
        newWords.add(entry);
      }
    }
    if (newWords.isNotEmpty) addWords(newWords);
    return newWords;
  }

  Future<void> clearAllData() async {
    await _box.clear();
    if (Hive.isBoxOpen(_topicOpsBoxName)) await _topicOpsBox.clear();
    _words.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    VocabularyBridge.detach(this);
    _authSub?.cancel();
    _syncSession++;
    _sync.localRevision.removeListener(_onSyncRevision);
    _sync.dispose();
    super.dispose();
  }
}
