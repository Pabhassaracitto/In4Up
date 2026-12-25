// Điểm vào tĩnh — không cần BuildContext
// Gọi từ TextProvider, WebReaderController, PdfReaderController, v.v.

import 'package:flutter/foundation.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';

import '../models/vocab_context.dart';
import '../models/vocabulary_type.dart';
import '../models/word_entry.dart';
import 'vocabulary_provider.dart';

class VocabularyBridge {
  static VocabularyProvider? _instance;

  /// Callbacks chờ bridge sẵn sàng (main_shell `init`) — dùng cho facade
  /// đọc-ghi chung như Tipiṭaka word-difficulty cần gắn listener muộn.
  static final List<void Function()> _readyListeners = [];

  static void init(VocabularyProvider? provider) {
    _instance = provider;
    if (provider == null) return;
    debugPrint('✅ VocabularyBridge initialized');
    final pending = List<void Function()>.of(_readyListeners);
    _readyListeners.clear();
    for (final callback in pending) {
      try {
        callback();
      } catch (e) {
        debugPrint('⚠️ VocabularyBridge ready-listener lỗi: $e');
      }
    }
  }

  /// A provider can be disposed during shell teardown/tests. Never attach new
  /// consumers to a dead ChangeNotifier or read its stale vocabulary later.
  static void detach(VocabularyProvider provider) {
    if (identical(_instance, provider)) _instance = null;
  }

  /// Chạy [callback] NGAY nếu bridge đã sẵn sàng, hoặc một lần khi `init`.
  /// Idempotent theo từng caller (caller tự giữ cờ của mình).
  static void addReadyListener(void Function() callback) {
    if (_instance != null) {
      callback();
      return;
    }
    _readyListeners.add(callback);
  }

  static void removeReadyListener(void Function() callback) {
    _readyListeners.remove(callback);
  }

  /// Provider đang sống để đăng listener đổi dữ liệu (null khi chưa init).
  static Listenable? get notifier => _instance;

  /// Provider đang sống (null khi chưa init) — dùng khi call site chỉ có
  /// `bool`/`null` trả về mà vẫn phải ghi tiếp metadata (vd ảnh VOCAB-IMG-002).
  static VocabularyProvider? get provider => _instance;

  /// Thêm từ từ bất kỳ đâu trong app
  static void addWord({
    required String word,
    required String meaning,
    String? phonetic,
    String? phoneticSource,
    String? example,
    String? source,
  }) {
    final inst = _instance;
    if (inst == null) {
      debugPrint('⚠️ VocabularyBridge: not initialized');
      return;
    }
    final normalized = word.toLowerCase().trim();
    if (normalized.isEmpty ||
        normalized.length < 2 ||
        inst.resolveSurfaceForm(normalized) != null) {
      return;
    }
    inst.addWord(WordEntry(
      id: 'bridge_${DateTime.now().millisecondsSinceEpoch}',
      word: normalized,
      meaning: meaning,
      phonetic: phonetic,
      phoneticSource: phoneticSource,
      example: example,
    ));
    debugPrint(
        '📚 VocabularyBridge: added "$normalized"${source != null ? " from $source" : ""}');
  }

  /// Thêm từ với thông tin phân tích ngôn ngữ
  static void addFromAnalyzed({
    required String word,
    String? meaning,
    String? phonetic,
    String? phoneticSource,
    String? example,
    String? wordTypeName,
    String? cefrLevelName,
    String? sourceFile,
  }) {
    addWord(
      word: word,
      meaning: meaning ?? '',
      phonetic: phonetic,
      phoneticSource: phoneticSource,
      example: example,
      source: sourceFile,
    );
  }

  /// Thêm vào WordList với context để tích luỹ ngữ cảnh gặp lại.
  static WordEntry? addContextual({
    required String text,
    String meaning = '',
    String? phonetic,
    String? example,
    VocabContext? context,
    VocabularyType? forceType,
    String language = 'en',
    String? topic,
    String? canonicalText,
    bool applyTypeToExisting = false,
    bool forceIndependent = false,
  }) {
    final inst = _instance;
    if (inst == null) {
      debugPrint('⚠️ VocabularyBridge: not initialized');
      return null;
    }

    final normalized = text.trim();
    if (normalized.isEmpty || normalized.length < 2) {
      return null;
    }

    final entry = inst.addWithAutoClassify(
      text: normalized,
      canonicalText: canonicalText,
      meaning: meaning,
      phonetic: phonetic,
      forceType: forceType,
      context: context,
      language: language,
      topic: topic,
      applyTypeToExisting: applyTypeToExisting,
      forceIndependent: forceIndependent,
    );

    final normalizedExample = example?.trim() ?? '';
    if (normalizedExample.isNotEmpty &&
        (entry.example == null || entry.example!.trim().isEmpty)) {
      inst.updateWord(entry.id, example: normalizedExample);
    }

    return entry;
  }

  /// VOCAB-SAVE-AUDIT-001 + phản hồi HUB (PR #380): chờ các lượt ghi Hive
  /// của provider hoàn tất THẬT và đối chiếu kết quả theo chính entry
  /// ([entryIds] — lượt ghi lỗi đã complete trước lúc chờ vẫn tính false,
  /// retry cùng entry tính kết quả mới nhất). `addContextual` trả về đồng
  /// bộ chỉ chứng minh entry đã vào bộ nhớ — caller cần báo "đã lưu" bền
  /// vững phải await hàm này (false = chưa/không ghi được xuống đĩa).
  /// Không truyền [entryIds] = mọi entry từng ghi trong phiên.
  static Future<bool> flushPendingWordSaves(
      {Iterable<String>? entryIds}) async {
    final inst = _instance;
    if (inst == null) return false;
    return inst.flushPendingWordSaves(entryIds: entryIds);
  }

  static WordEntry? upsertDifficulty({
    required String text,
    required DifficultyLevel difficulty,
    VocabContext? context,
    VocabularyType? forceType,
    String meaning = '',
    String? phonetic,
    String language = 'en',
    String? topic,
  }) {
    final inst = _instance;
    if (inst == null) {
      debugPrint('⚠️ VocabularyBridge: not initialized');
      return null;
    }
    return inst.upsertDifficulty(
      text: text.trim(),
      difficulty: difficulty,
      context: context,
      forceType: forceType,
      meaning: meaning,
      phonetic: phonetic,
      language: language,
      topic: topic,
    );
  }

  static void updateDifficulty(String id, DifficultyLevel? difficulty) {
    _instance?.updateDifficulty(id, difficulty);
  }

  static DifficultyLevel? difficultyOf(String word) =>
      _instance?.resolveSurfaceForm(word)?.userDifficulty;

  static Map<String, String> exportDifficultyMap() {
    final inst = _instance;
    if (inst == null) return const {};
    final out = <String, String>{};
    for (final key in inst.formIndex.keys) {
      final difficulty = inst.resolveSurfaceForm(key)?.userDifficulty;
      if (difficulty != null) out[key] = difficulty.name;
    }
    return out;
  }

  static Map<String, Map<String, dynamic>> exportRecallMetadata() {
    final inst = _instance;
    if (inst == null) return const {};
    final out = <String, Map<String, dynamic>>{};
    for (final key in inst.formIndex.keys) {
      final entry = inst.resolveSurfaceForm(key);
      if (entry == null) continue;
      out[key] = {
        'saved': true,
        'note': (entry.personalNotes?.trim().isNotEmpty ?? false),
        'due': entry.hasAnyDue,
        'count': entry.encounterCount,
        'canonical': entry.word,
      };
    }
    return out;
  }

  static bool hasWord(String word) => _instance?.hasWord(word) ?? false;
  static WordEntry? findByWord(String word) => _instance?.findByWord(word);
  static WordEntry? resolveSurfaceForm(String text, {String? language}) =>
      _instance?.resolveSurfaceForm(text, language: language);
  static WordEntry? findExactForm(String text, {String? language}) =>
      _instance?.formIndex.exact(text, language: language);


  static int get dueCount => _instance?.dueCount ?? 0;
  static int get totalCount => _instance?.total ?? 0;
  static bool get isReady => _instance != null;

  /// ADR-0069 (D1): Đồng bộ ngược chi tiết từ/nghĩa/IPA/ví dụ từ Vườn Nhớ
  /// sang VocabularyProvider khi kho đã sẵn sàng (an toàn trong môi trường test).
  static void syncDetailsForWord({
    required String word,
    String? meaning,
    String? phonetic,
    String? example,
  }) {
    final inst = _instance;
    if (inst == null) return;
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty) return;
    final existing = inst.findByWord(normalized);
    if (existing == null) return;
    inst.updateWord(
      existing.id,
      meaning: meaning,
      phonetic: phonetic,
      example: example,
    );
  }

  /// Đồng bộ chiều về kết quả chấm thẻ ở Vườn Nhớ sang [VocabularyProvider]
  /// (an toàn tuyệt đối khi bridge chưa khởi tạo trong unit test).
  static bool syncMemoryReview({
    required String memoryItemId,
    required String word,
    required int quality,
    bool meaningFirst = false,
    bool retired = false,
    DateTime? actedAt,
  }) {
    final inst = _instance;
    if (inst == null) return false;
    return inst.applyMemoryReviewOutcome(
      memoryItemId: memoryItemId,
      word: word,
      quality: quality,
      meaningFirst: meaningFirst,
      retired: retired,
      actedAt: actedAt,
    );
  }
}
