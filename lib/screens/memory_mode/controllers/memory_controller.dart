// lib/screens/memory_mode/controllers/memory_controller.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../models/learning_activity.dart';
import '../../../models/vocab_context.dart';
import '../../../models/word_entry.dart';
import '../../../providers/vocabulary_bridge.dart';
import '../../../services/learning_activity_service.dart';
import '../models/memory_item.dart';
import '../models/memory_stage.dart';
import '../models/memory_stats.dart';
import '../models/memory_vocab_sync_logic.dart';
import '../models/rating_gate.dart';
import '../models/review_session.dart';
import '../services/memory_vocab_audio.dart';
import '../models/garden_rating.dart';
import '../services/memory_storage_service.dart';

class MemoryController extends ChangeNotifier {
  // ==================== DATA ====================
  final List<MemoryItem> _allItems = [];
  List<MemoryItem> get allItems => List.unmodifiable(_allItems);

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  // ==================== SESSION STATE ====================
  ReviewSession? _currentSession;
  ReviewSession? get currentSession => _currentSession;

  List<MemoryItem> _reviewQueue = [];
  List<MemoryItem> get reviewQueue => List.unmodifiable(_reviewQueue);

  int _currentCardIndex = -1;
  int get currentCardIndex => _currentCardIndex;

  MemoryItem? get currentCard =>
      _currentCardIndex >= 0 && _currentCardIndex < _reviewQueue.length
          ? _reviewQueue[_currentCardIndex]
          : null;

  bool _isCardFlipped = false;
  bool get isCardFlipped => _isCardFlipped;

  bool _isReviewing = false;
  bool get isReviewing => _isReviewing;

  /// PSRC-197 — cho phép chấm điểm khi thẻ CHƯA lật.
  /// Mặc định bật: người đã nhớ nghĩa không phải lật thẻ rồi mới chấm
  /// (nhịp học không bị đứt). Tắt được ở sheet Cài đặt ôn tập để quay lại
  /// kỷ luật "lật trước khi chấm".
  bool _allowRateBeforeFlip = true;
  bool get allowRateBeforeFlip => _allowRateBeforeFlip;

  /// ADR-0069 (D3) — đảo mặt thẻ: hiện nghĩa trước để gợi nhớ từ vựng (active
  /// production), mặt sau mới lộ từ + phiên âm + âm thanh.
  bool _showMeaningFirst = false;
  bool get showMeaningFirst => _showMeaningFirst;

  /// THƯ-35 (VOCAB-LEARN-FIRST-001) — bước học trước khi kiểm tra.
  /// Mặc định bật: mở thẻ là xem từ/nghĩa/ví dụ/nguồn và nghe trước, người
  /// học chủ động chuyển sang kiểm tra. Bước học KHÔNG tính đúng/sai, KHÔNG
  /// tạo lịch ôn, KHÔNG ghi tiến độ — chỉ luồng đánh giá (`gradeCurrentCard`)
  /// mới cập nhật SRS theo hợp đồng hiện hành.
  bool _learnBeforeTest = true;
  bool get learnBeforeTest => _learnBeforeTest;

  /// Thẻ hiện tại có được chấm điểm ngay bây giờ không (nguồn sự thật duy
  /// nhất cho cả nút bấm lẫn vuốt — xem `RatingGate`).
  bool get canRateCurrentCard => RatingGate.allowsRating(
        isFlipped: _isCardFlipped,
        allowRateBeforeFlip: _allowRateBeforeFlip,
      );

  // ==================== VIEW STATE ====================
  MemoryViewMode _viewMode = MemoryViewMode.garden;
  MemoryViewMode get viewMode => _viewMode;

  MemoryStage? _filterStage;
  MemoryStage? get filterStage => _filterStage;

  MemorySortMode _sortMode = MemorySortMode.urgency;
  MemorySortMode get sortMode => _sortMode;

  // ==================== STATS = [CACHE] ====================
  int _reviewedTodayCount = 0;
  int _correctTodayCount = 0;
  MemoryStats? _cachedStats;

  // ==================== STORAGE ====================
  final MemoryStorageService _storage = MemoryStorageService.instance;

  // ==================== COMPUTED ====================

  List<MemoryItem> get dueItems =>
      _allItems.where((item) => item.needsReview).toList()
        ..sort((a, b) => b.urgencyScore.compareTo(a.urgencyScore));

  List<MemoryItem> get filteredItems {
    var items = _filterStage != null
        ? _allItems.where((i) => i.stage == _filterStage).toList()
        : List<MemoryItem>.from(_allItems);

    switch (_sortMode) {
      case MemorySortMode.urgency:
        items.sort((a, b) => b.urgencyScore.compareTo(a.urgencyScore));
        break;
      case MemorySortMode.alphabetical:
        items.sort(
            (a, b) => a.word.toLowerCase().compareTo(b.word.toLowerCase()));
        break;
      case MemorySortMode.stage:
        items.sort((a, b) => a.stage.index.compareTo(b.stage.index));
        break;
      case MemorySortMode.newest:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case MemorySortMode.accuracy:
        items.sort((a, b) => a.accuracy.compareTo(b.accuracy));
        break;
    }
    return items;
  }

  MemoryStats get stats {
    if (_cachedStats != null) return _cachedStats!;

    final distribution = <MemoryStage, int>{};
    for (final stage in MemoryStage.values) {
      distribution[stage] = _allItems.where((i) => i.stage == stage).length;
    }

    _cachedStats = MemoryStats(
      totalItems: _allItems.length,
      stageDistribution: distribution,
      dueToday: dueItems.length,
      reviewedToday: _reviewedTodayCount,
      correctToday: _correctTodayCount,
      averageAccuracy: _allItems.isEmpty
          ? 0.0
          : _allItems.map((i) => i.accuracy).reduce((a, b) => a + b) /
              _allItems.length,
    );
    return _cachedStats!;
  }

  @override
  void notifyListeners() {
    _cachedStats = null; // Clear cache on any change
    super.notifyListeners();
  }

  // ==================== INIT ====================

  MemoryController() {
    _loadFromStorage();
  }

  Future<void> _loadFromStorage() async {
    try {
      final items = await _storage.loadItems();
      _allItems.clear();
      _allItems.addAll(items);

      final todayStats = await _storage.loadTodayStats();
      _reviewedTodayCount = todayStats['reviewed'] ?? 0;
      _correctTodayCount = todayStats['correct'] ?? 0;

      _isLoaded = true;
      debugPrint('🧠 Controller loaded: ${_allItems.length} items');
      notifyListeners();
    } catch (e) {
      debugPrint('🧠 Load error: $e');
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    try {
      await _storage.saveItems(_allItems);
      await _storage.saveTodayStats(_reviewedTodayCount, _correctTodayCount);
    } catch (e) {
      debugPrint('🧠 Persist error: $e');
    }
  }

  // ==================== ⭐ THÊM TỪ - PHẦN QUAN TRỌNG NHẤT ⭐ ====================

  /// Thêm 1 từ vào vườn nhớ
  /// Trả về true nếu thêm thành công, false nếu đã tồn tại
  bool addWord({
    required String word,
    String? meaning,
    String? phonetic,
    String? example,
    String? context,
    String? imageUrl,
    String? imageUrl2,
    String? audioPath,
    Duration? audioStart,
    Duration? audioEnd,
    String? wordType,
    String? cefrLevel,
    String? sourceFile,
    int? sourceLine,
    List<String> tags = const [],
  }) {
    // Kiểm tra trùng (case-insensitive)
    final wordLower = word.trim().toLowerCase();
    if (wordLower.isEmpty) return false;

    if (_allItems.any((i) => i.word.trim().toLowerCase() == wordLower)) {
      debugPrint('🧠 Word "$word" already exists, skipping');
      return false;
    }

    final item = MemoryItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_${word.hashCode}',
      word: word.trim(),
      meaning: meaning?.trim(),
      phonetic: phonetic?.trim(),
      example: example?.trim(),
      context: context?.trim(),
      imageUrl: imageUrl?.trim(),
      imageUrl2: imageUrl2?.trim(),
      audioPath: audioPath,
      audioStart: audioStart,
      audioEnd: audioEnd,
      createdAt: DateTime.now(),
      nextReviewAt: DateTime.now(), // Cần ôn ngay
      wordType: wordType,
      cefrLevel: cefrLevel,
      sourceFile: sourceFile,
      sourceLine: sourceLine,
      tags: tags,
    );

    _allItems.add(item);
    _persist(); // Lưu xuống storage
    // ADR-0069 (D1): Đồng bộ ngược sang VocabularyProvider khi sẵn sàng.
    VocabularyBridge.addWord(
      word: item.word,
      meaning: item.meaning ?? '',
      phonetic: item.phonetic,
      example: item.example,
      source: item.sourceFile,
    );
    // HOME-STREAK-001: lưu từ vào Vườn trí nhớ cũng là hoạt động học thật.
    // Khoá theo từ (normalize) nên thêm trùng trong ngày không tăng số liệu.
    unawaited(LearningActivityService.instance.record(
      LearningActivityKind.vocabulary,
      sourceKey: wordLower,
    ));
    notifyListeners();

    debugPrint('🧠 ✅ Added word: "$word" → total: ${_allItems.length}');
    return true;
  }

  /// Kiểm tra từ/cụm đã có trong Vườn Nhớ hay chưa (theo khóa chuẩn hóa).
  bool hasWord(String word) {
    final key = normalizeRememberEntryKey(word);
    if (key.isEmpty) return false;
    return _allItems.any((i) => normalizeRememberEntryKey(i.word) == key);
  }

  /// ADR-0069 · PLAN-063 (P2.1 & P2.2): Gieo từ/cụm mới vào Vườn Nhớ hoặc bổ sung
  /// phi phá hủy đoạn cắt âm thanh gốc `[audioStart..audioEnd]` + ngữ cảnh nguồn
  /// nếu từ đã có sẵn; đồng thời tích lũy [VocabContext] vào [VocabularyBridge].
  MemoryItem? plantOrEnrichWord({
    required String word,
    String? meaning,
    String? phonetic,
    String? example,
    String? context,
    String? audioPath,
    Duration? audioStart,
    Duration? audioEnd,
    String? wordType,
    String? cefrLevel,
    String? sourceFile,
    int? sourceLine,
    VocabContext? vocabContext,
    String language = 'en',
  }) {
    final normalizedKey = normalizeRememberEntryKey(word);
    if (normalizedKey.isEmpty) return null;

    if (vocabContext != null) {
      VocabularyBridge.addContextual(
        text: word.trim(),
        meaning: meaning ?? '',
        phonetic: phonetic,
        example: example,
        context: vocabContext,
        language: language,
      );
    }

    final existingIdx = _allItems.indexWhere(
      (i) => normalizeRememberEntryKey(i.word) == normalizedKey,
    );
    if (existingIdx >= 0) {
      final enriched = _allItems[existingIdx].withEnrichedContext(
        meaning: meaning,
        phonetic: phonetic,
        example: example,
        context: context,
        audioPath: audioPath,
        audioStart: audioStart,
        audioEnd: audioEnd,
        sourceFile: sourceFile,
        sourceLine: sourceLine,
      );
      _allItems[existingIdx] = enriched;
      for (var q = 0; q < _reviewQueue.length; q++) {
        if (_reviewQueue[q].id == enriched.id) {
          _reviewQueue[q] = enriched;
        }
      }
      _persist();
      notifyListeners();
      return enriched;
    }

    addWord(
      word: word,
      meaning: meaning,
      phonetic: phonetic,
      example: example,
      context: context,
      audioPath: audioPath,
      audioStart: audioStart,
      audioEnd: audioEnd,
      wordType: wordType,
      cefrLevel: cefrLevel,
      sourceFile: sourceFile,
      sourceLine: sourceLine,
    );
    final addedIdx = _allItems.indexWhere(
      (i) => normalizeRememberEntryKey(i.word) == normalizedKey,
    );
    return addedIdx >= 0 ? _allItems[addedIdx] : null;
  }

  /// ADR-0069 (D1) · PLAN-063 (P1.1): Gieo mầm và bổ sung metadata tự động
  /// từ [VocabularyProvider.allWords] vào Vườn Nhớ (idempotent, phi phá hủy,
  /// không chạm vào 3 trục SM-2 của [WordEntry]).
  int syncWithVocabulary(
    List<WordEntry> entries, {
    List<Map<String, dynamic>> pendingQueue = const [],
  }) {
    if (!_isLoaded) return 0;

    var changedCount = 0;
    final indexByKey = <String, int>{};
    for (var i = 0; i < _allItems.length; i++) {
      final key = normalizeRememberEntryKey(_allItems[i].word);
      if (key.isNotEmpty) {
        indexByKey.putIfAbsent(key, () => i);
      }
    }

    for (final raw in pendingQueue) {
      final word = (raw['word'] as String? ?? '').trim();
      final key = normalizeRememberEntryKey(word);
      if (key.isEmpty || indexByKey.containsKey(key)) continue;
      final startMs = raw['audioStart'] as int?;
      final endMs = raw['audioEnd'] as int?;
      final item = MemoryItem(
        id: 'pending_${DateTime.now().microsecondsSinceEpoch}_${word.hashCode}',
        word: word,
        meaning: (raw['meaning'] as String?)?.trim(),
        phonetic: (raw['phonetic'] as String?)?.trim(),
        example: (raw['example'] as String?)?.trim(),
        context: (raw['context'] as String?)?.trim(),
        audioPath: raw['audioPath'] as String?,
        audioStart: startMs != null ? Duration(milliseconds: startMs) : null,
        audioEnd: endMs != null ? Duration(milliseconds: endMs) : null,
        createdAt: DateTime.now(),
        nextReviewAt: DateTime.now(),
        wordType: raw['wordType'] as String?,
        cefrLevel: raw['cefrLevel'] as String?,
        sourceFile: raw['sourceFile'] as String?,
        sourceLine: raw['sourceLine'] as int?,
      );
      indexByKey[key] = _allItems.length;
      _allItems.add(item);
      changedCount++;
    }

    for (final entry in entries) {
      final key = normalizeRememberEntryKey(entry.word);
      if (key.isEmpty) continue;

      final existingIdx = indexByKey[key];
      if (existingIdx == null) {
        final planted = buildMemoryItemFromWordEntry(entry);
        indexByKey[key] = _allItems.length;
        _allItems.add(planted);
        changedCount++;
      } else {
        final merged = syncMemoryItemWithWordEntry(
          _allItems[existingIdx],
          entry,
        );
        if (merged != null) {
          _allItems[existingIdx] = merged;
          for (var q = 0; q < _reviewQueue.length; q++) {
            if (_reviewQueue[q].id == merged.id) {
              _reviewQueue[q] = merged;
            }
          }
          changedCount++;
        }
      }
    }

    if (changedCount > 0) {
      _persist();
      notifyListeners();
    }
    return changedCount;
  }

  /// Import hàng loạt từ danh sách Map
  int importWords(List<Map<String, dynamic>> words) {
    int added = 0;
    for (final w in words) {
      final word = w['word'] as String? ?? '';
      if (word.isEmpty) continue;

      final success = addWord(
        word: word,
        meaning: w['meaning'] as String?,
        phonetic: w['phonetic'] as String?,
        example: w['example'] as String?,
        context: w['context'] as String?,
        imageUrl: w['imageUrl'] as String?,
        imageUrl2: w['imageUrl2'] as String?,
        wordType: w['wordType'] as String?,
        cefrLevel: w['cefrLevel'] as String?,
        sourceFile: w['sourceFile'] as String?,
      );
      if (success) added++;
    }
    debugPrint('🧠 Imported $added/${words.length} words');
    return added;
  }

  void removeItem(String id) {
    _allItems.removeWhere((i) => i.id == id);
    _persist();
    notifyListeners();
  }

  /// ADR-0069 (D3) — khôi phục nguyên vẹn thẻ vừa xóa (kèm lịch SRS và vị trí
  /// ban đầu) khi người học bấm «Hoàn tác» trên SnackBar.
  void restoreItem(MemoryItem item, {int? index}) {
    if (_allItems.any((i) => i.id == item.id)) return;
    final targetIndex = (index ?? _allItems.length).clamp(0, _allItems.length);
    _allItems.insert(targetIndex, item);
    _persist();
    notifyListeners();
  }

  /// Edit the memory card itself; keep scheduling and the active queue intact.
  void updateDetails(String id, {required String meaning, required String phonetic, required String example}) {
    final index = _allItems.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final updated = _allItems[index].withDetails(
      meaning: meaning, phonetic: phonetic, example: example,
    );
    _allItems[index] = updated;
    for (var i = 0; i < _reviewQueue.length; i++) {
      if (_reviewQueue[i].id == id) _reviewQueue[i] = updated;
    }
    VocabularyBridge.syncDetailsForWord(
      word: updated.word,
      meaning: meaning,
      phonetic: phonetic,
      example: example,
    );
    _persist();
    notifyListeners();
  }

  /// LOTTIE-001 — ghi đè/bỏ minh họa (ảnh hoặc Lottie) của một thẻ.
  /// Cập nhật cả phần tử trong reviewQueue đang mở (nếu có) để flashcard
  /// hiển thị mới ngay, không cần thoát phiên ôn tập.
  ///
  /// VOCAB-MEDIA-003 (ADR-0013): truyền null/rỗng = XOÁ ảnh chính; nếu thẻ
  /// đang có ảnh thứ hai (slot 2) thì ảnh phụ LÊN THAY (cùng quy tắc
  /// `WordEntry.setMediaSlot` — không mất dữ liệu).
  void updateImageUrl(String id, String? imageUrl) {
    var changed = false;
    MemoryItem apply(MemoryItem item) =>
        (imageUrl == null || imageUrl.trim().isEmpty)
            ? item.removePrimaryMedia()
            : item.withImageUrl(imageUrl);
    final idx = _allItems.indexWhere((i) => i.id == id);
    if (idx >= 0) {
      _allItems[idx] = apply(_allItems[idx]);
      changed = true;
    }
    for (var i = 0; i < _reviewQueue.length; i++) {
      if (_reviewQueue[i].id == id) {
        _reviewQueue[i] = apply(_reviewQueue[i]);
        changed = true;
      }
    }
    if (!changed) return;
    _persist();
    notifyListeners();
  }

  /// VOCAB-MEDIA-003 (ADR-0013) — ghi đè/bỏ minh họa THỨ HAI (slot 2) của
  /// một thẻ. null/rỗng = xoá ảnh phụ (không đụng ảnh chính).
  void updateImageUrl2(String id, String? imageUrl2) {
    var changed = false;
    final idx = _allItems.indexWhere((i) => i.id == id);
    if (idx >= 0) {
      _allItems[idx] = _allItems[idx].withImageUrl2(imageUrl2);
      changed = true;
    }
    for (var i = 0; i < _reviewQueue.length; i++) {
      if (_reviewQueue[i].id == id) {
        _reviewQueue[i] = _reviewQueue[i].withImageUrl2(imageUrl2);
        changed = true;
      }
    }
    if (!changed) return;
    _persist();
    notifyListeners();
  }

  // ==================== REVIEW SESSION ====================

  void startReview({
    ReviewMode mode = ReviewMode.spaced,
    int? maxCards,
    MemoryStage? stageFilter,
    bool shuffle = false,
    bool? showMeaningFirst,
    bool? allowRateBeforeFlip,
    bool? learnBeforeTest,
  }) {
    if (showMeaningFirst != null) {
      _showMeaningFirst = showMeaningFirst;
    }
    if (allowRateBeforeFlip != null) {
      _allowRateBeforeFlip = allowRateBeforeFlip;
    }
    if (learnBeforeTest != null) {
      _learnBeforeTest = learnBeforeTest;
    }

    List<MemoryItem> queue;

    switch (mode) {
      case ReviewMode.spaced:
        queue = dueItems;
        break;
      case ReviewMode.cram:
        queue = List.from(_allItems)..shuffle();
        break;
      case ReviewMode.difficult:
        queue = _allItems
            .where((i) =>
                i.stage == MemoryStage.seed ||
                i.stage == MemoryStage.sprout ||
                i.accuracy < 0.6)
            .toList()
          ..sort((a, b) => b.urgencyScore.compareTo(a.urgencyScore));
        break;
      case ReviewMode.stage:
        final targetStage = stageFilter ?? _filterStage;
        queue = (targetStage != null
                ? _allItems.where((i) => i.stage == targetStage).toList()
                : filteredItems)
            .where((i) => i.needsReview)
            .toList();
        if (queue.isEmpty && targetStage != null) {
          queue = _allItems.where((i) => i.stage == targetStage).toList();
        }
        break;
      case ReviewMode.random:
        queue = List.from(_allItems)..shuffle();
        break;
    }

    if (stageFilter != null && mode != ReviewMode.stage) {
      queue = queue.where((i) => i.stage == stageFilter).toList();
    }

    if (shuffle && mode != ReviewMode.cram && mode != ReviewMode.random) {
      queue = List.from(queue)..shuffle();
    }

    if (maxCards != null && queue.length > maxCards) {
      queue = queue.sublist(0, maxCards);
    }

    if (queue.isEmpty) {
      debugPrint('🧠 No cards to review');
      return;
    }

    _reviewQueue = queue;
    _currentCardIndex = 0;
    _isCardFlipped = false;
    _isReviewing = true;

    _currentSession = ReviewSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      startedAt: DateTime.now(),
      mode: mode,
    );

    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  /// Rate a garden item without starting or advancing a review session.
  /// Uses the same MemoryItem operations and daily counters as flashcards.
  Future<MemoryItem?> rateGardenWord(String id, GardenRating rating) async {
    final index = _allItems.indexWhere((item) => item.id == id);
    if (index < 0) return null;
    final item = _allItems[index];
    final grade = rating.grade;
    final updated = rating.apply(item);
    _allItems[index] = updated;
    for (var i = 0; i < _reviewQueue.length; i++) {
      if (_reviewQueue[i].id == id) _reviewQueue[i] = updated;
    }
    _syncReviewGradeToVocabulary(updated, grade);
    _reviewedTodayCount++;
    if (grade != ReviewGrade.forgot) _correctTodayCount++;
    notifyListeners();
    await _persist();
    return updated;
  }

  /// PLAN-054 (ADR-0048) — đồng bộ kết quả chấm nhanh từ Widget vào Vườn Trí Nhớ
  /// theo từ vựng (không làm gãy phiên ôn hiện tại).
  Future<MemoryItem?> applyWidgetOutcomeByWord(
    String word,
    String outcome,
  ) async {
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final index = _allItems.indexWhere(
      (item) => item.word.trim().toLowerCase() == normalized,
    );
    if (index < 0) return null;
    final current = _allItems[index];
    final MemoryItem updated;
    switch (outcome) {
      case 'again':
        updated = current.markIncorrect();
        break;
      case 'later':
        updated = current.markCorrect();
        break;
      case 'mastered':
        updated = current.markRetired();
        break;
      default:
        return null;
    }
    _allItems[index] = updated;
    for (var i = 0; i < _reviewQueue.length; i++) {
      if (_reviewQueue[i].id == current.id) _reviewQueue[i] = updated;
    }
    _reviewedTodayCount++;
    if (outcome != 'again') _correctTodayCount++;
    notifyListeners();
    await _persist();
    return updated;
  }

  /// PSRC-197 — bật/tắt "chấm điểm khi chưa lật thẻ".
  /// Đổi giữa phiên ôn KHÔNG reset thẻ hiện tại (chỉ ảnh hưởng nút/vuốt).
  void setAllowRateBeforeFlip(bool value) {
    if (_allowRateBeforeFlip == value) return;
    _allowRateBeforeFlip = value;
    notifyListeners();
  }

  void setShowMeaningFirst(bool value) {
    if (_showMeaningFirst == value) return;
    _showMeaningFirst = value;
    notifyListeners();
  }

  /// THƯ-35 — bật/tắt bước học trước khi kiểm tra giữa phiên.
  /// Không đụng thẻ hiện tại, không ghi SRS (chỉ đổi cách UI dựng thẻ).
  void setLearnBeforeTest(bool value) {
    if (_learnBeforeTest == value) return;
    _learnBeforeTest = value;
    notifyListeners();
  }

  void flipCard() {
    _isCardFlipped = !_isCardFlipped;
    HapticFeedback.lightImpact();
    notifyListeners();
    // AUDIT v1.30.1 (mục 8) & PLAN-063 (P2.2): tự phát đoạn cắt câu gốc (hoặc
    // fallback TTS BCP-47) khi LẬT thẻ sang mặt đáp án.
    if (_isCardFlipped && MemoryVocabAudio.instance.autoRead.value) {
      final card = currentCard;
      if (card != null && card.word.trim().isNotEmpty) {
        final linked = VocabularyBridge.findByWord(card.word);
        unawaited(MemoryVocabAudio.instance.speakItem(card, entry: linked));
      }
    }
  }

  Future<void> gradeCurrentCard(ReviewGrade grade) async {
    // PSRC-197 — vẫn là cổng duy nhất: UI đã chặn trước, đây là chốt cuối
    // (không chấm "mù" nếu một đường gọi mới quên kiểm tra).
    if (!canRateCurrentCard) return;
    if (currentCard == null) return;
    final item = currentCard!;
    MemoryItem updated;

    switch (grade) {
      case ReviewGrade.forgot:
        updated = item.markIncorrect();
        break;
      case ReviewGrade.hard:
        updated = item.markHard();
        _correctTodayCount++;
        break;
      case ReviewGrade.good:
      case ReviewGrade.easy:
        updated = item.markCorrect();
        _correctTodayCount++;
        break;
      case ReviewGrade.retired: // ← THÊM
        updated = item.markRetired();
        _correctTodayCount++;
        break;
      case ReviewGrade.snoozed: // ← THÊM
        updated = item.markSnoozed();
        // Không tính vào correctToday
        break;
    }

    final idx = _allItems.indexWhere((i) => i.id == item.id);
    if (idx >= 0) _allItems[idx] = updated;
    _syncReviewGradeToVocabulary(updated, grade);
    _reviewedTodayCount++;

    // Haptic theo grade
    switch (grade) {
      case ReviewGrade.forgot:
        HapticFeedback.heavyImpact();
        break;
      case ReviewGrade.hard:
        HapticFeedback.mediumImpact();
        break;
      case ReviewGrade.good:
      case ReviewGrade.easy:
        HapticFeedback.lightImpact();
        break;
      case ReviewGrade.retired: // ← THÊM: double tap rung
        HapticFeedback.mediumImpact();
        await Future.delayed(const Duration(milliseconds: 100));
        HapticFeedback.lightImpact();
        break;
      case ReviewGrade.snoozed: // ← THÊM: rung nhẹ 1 lần
        HapticFeedback.selectionClick();
        break;
    }

    _moveToNextCard();
    _persist();
  }

  void _syncReviewGradeToVocabulary(MemoryItem updated, ReviewGrade grade) {
    if (grade == ReviewGrade.snoozed) return;
    final quality = switch (grade) {
      ReviewGrade.forgot => 1,
      ReviewGrade.hard => 3,
      ReviewGrade.good => 4,
      ReviewGrade.easy => 5,
      ReviewGrade.retired => 5,
      ReviewGrade.snoozed => 0,
    };
    VocabularyBridge.syncMemoryReview(
      memoryItemId: updated.id,
      word: updated.word,
      quality: quality,
      meaningFirst: _showMeaningFirst,
      retired: grade == ReviewGrade.retired,
      actedAt: updated.lastReviewedAt,
    );
  }

  void _moveToNextCard() {
    _isCardFlipped = false;

    if (_currentCardIndex >= _reviewQueue.length - 1) {
      _completeSession();
    } else {
      _currentCardIndex++;
    }
    notifyListeners();
  }

  void _completeSession() {
    _isReviewing = false;
    _currentCardIndex = -1;
    _reviewQueue = [];
    _persist();
    notifyListeners();
  }

  void exitReview() {
    _isReviewing = false;
    _currentCardIndex = -1;
    _isCardFlipped = false;
    _reviewQueue = [];
    _persist();
    notifyListeners();
  }

  // ==================== VIEW CONTROL ====================

  void setViewMode(MemoryViewMode mode) {
    _viewMode = mode;
    notifyListeners();
  }

  void setFilterStage(MemoryStage? stage) {
    _filterStage = stage;
    notifyListeners();
  }

  void setSortMode(MemorySortMode mode) {
    _sortMode = mode;
    notifyListeners();
  }

  // ==================== DEBUG ====================

  /// Debug: thêm từ test
  void addTestWords() {
    final testWords = [
      {'word': 'hello', 'meaning': 'xin chào'},
      {'word': 'world', 'meaning': 'thế giới'},
      {'word': 'beautiful', 'meaning': 'đẹp'},
      {'word': 'knowledge', 'meaning': 'kiến thức'},
      {'word': 'remember', 'meaning': 'nhớ'},
      {'word': 'practice', 'meaning': 'thực hành'},
      {'word': 'language', 'meaning': 'ngôn ngữ'},
      {'word': 'science', 'meaning': 'khoa học'},
    ];
    importWords(testWords);
  }

  @override
  void dispose() {
    _persist();
    super.dispose();
  }
}

enum MemoryViewMode { garden, list, flashcard }

enum MemorySortMode { urgency, alphabetical, stage, newest, accuracy }
