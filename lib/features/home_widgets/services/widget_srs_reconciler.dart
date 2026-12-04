import 'package:shared_preferences/shared_preferences.dart';

import '../../../providers/vocabulary_provider.dart';
import '../../../screens/memory_mode/controllers/memory_controller.dart';
import '../models/widget_srs_journal.dart';

/// Bộ đồng bộ nhật ký chấm thẻ ngoại tuyến từ Native Widget về kho từ vựng thật
/// (`PLAN-054` · `ADR-0048`).
///
/// Bảo chứng bất biến:
/// - **Idempotent tuyệt đối**: Lưu tối đa `128` `eventId` đã xử lý gần nhất nên
///   dù sự kiện bị gửi trùng cũng không bao giờ chấm SM-2 hai lần.
/// - **Bảo toàn Golden Rule #2**: Ủy quyền sang `VocabularyProvider.applyWidgetQuickOutcome`
///   (chỉ cập nhật trục thị giác `Hiểu` / `Đọc`, giữ nguyên `listenData` độc lập).
class HomeWidgetSrsReconciler {
  HomeWidgetSrsReconciler({
    int maxRememberedIds = 128,
  }) : _maxRememberedIds = maxRememberedIds;

  static const String prefsProcessedIdsKey =
      'home_widget_processed_srs_events_v1';

  static final HomeWidgetSrsReconciler instance = HomeWidgetSrsReconciler();

  final int _maxRememberedIds;
  final List<String> _recentProcessedIds = <String>[];
  bool _loadedFromPrefs = false;

  /// Áp dụng danh sách sự kiện vào bộ nhớ thuần (dùng trực tiếp cho Unit Test
  /// hoặc bên trong luồng đồng bộ thật). Trả về số sự kiện thực sự có hiệu lực.
  Future<int> reconcileEvents({
    required List<WidgetSrsJournalEvent> events,
    required bool Function(WidgetSrsJournalEvent event) applyToVocab,
    Future<void> Function(WidgetSrsJournalEvent event)? applyToMemory,
    bool persistIds = true,
  }) async {
    if (events.isEmpty) return 0;
    if (persistIds) {
      await _ensureLoaded();
    }

    var appliedCount = 0;
    for (final event in events) {
      if (_recentProcessedIds.contains(event.eventId)) {
        continue;
      }
      _rememberId(event.eventId);
      final applied = applyToVocab(event);
      if (applied) {
        appliedCount++;
      }
      if (applyToMemory != null && event.word.trim().isNotEmpty) {
        await applyToMemory(event);
      }
    }

    if (persistIds && appliedCount > 0) {
      await _saveProcessedIds();
    }
    return appliedCount;
  }

  /// Tiện ích cao cấp gắn trực tiếp với `VocabularyProvider` & `MemoryController`.
  Future<int> reconcileRawJson({
    required String? rawJson,
    required VocabularyProvider vocab,
    MemoryController? memoryController,
  }) async {
    final events = WidgetSrsJournalEvent.parseJournalJson(rawJson);
    if (events.isEmpty) return 0;
    return reconcileEvents(
      events: events,
      applyToVocab: (event) => vocab.applyWidgetQuickOutcome(
        event.wordId,
        fallbackWord: event.word,
        outcome: event.outcome.wireName,
        actedAt: event.actedAt,
      ),
      applyToMemory: memoryController == null
          ? null
          : (event) async {
              final wordText = event.word.trim().isNotEmpty
                  ? event.word
                  : (vocab.findById(event.wordId)?.word ?? '');
              if (wordText.isNotEmpty) {
                await memoryController.applyWidgetOutcomeByWord(
                  wordText,
                  event.outcome.wireName,
                );
              }
            },
    );
  }

  void resetForTest() {
    _recentProcessedIds.clear();
    _loadedFromPrefs = false;
  }

  void _rememberId(String id) {
    _recentProcessedIds.add(id);
    while (_recentProcessedIds.length > _maxRememberedIds) {
      _recentProcessedIds.removeAt(0);
    }
  }

  Future<void> _ensureLoaded() async {
    if (_loadedFromPrefs) return;
    _loadedFromPrefs = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          prefs.getStringList(prefsProcessedIdsKey) ?? const <String>[];
      for (final id in saved) {
        if (id.isNotEmpty && !_recentProcessedIds.contains(id)) {
          _rememberId(id);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveProcessedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        prefsProcessedIdsKey,
        List<String>.unmodifiable(_recentProcessedIds),
      );
    } catch (_) {}
  }
}
