import 'dart:convert';

/// Kết quả chấm nhanh 1 chạm ngay trên Widget màn hình chính (`PLAN-054` / `ADR-0048`).
enum WidgetQuickReviewOutcome {
  again('again'),
  later('later'),
  mastered('mastered');

  const WidgetQuickReviewOutcome(this.wireName);

  final String wireName;

  static WidgetQuickReviewOutcome? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim().toLowerCase();
    for (final v in WidgetQuickReviewOutcome.values) {
      if (v.wireName == clean) return v;
    }
    return null;
  }
}

/// Một sự kiện chấm thẻ từ hàng đợi ngoại tuyến (`pending_srs_journal_v1`)
/// do Android `AppWidgetProvider` hoặc iOS `AppIntent` ghi lại.
class WidgetSrsJournalEvent {
  const WidgetSrsJournalEvent({
    required this.eventId,
    required this.wordId,
    required this.outcome,
    required this.actedAtEpochMs,
    this.word = '',
  });

  final String eventId;
  final String wordId;
  final String word;
  final WidgetQuickReviewOutcome outcome;
  final int actedAtEpochMs;

  DateTime get actedAt =>
      DateTime.fromMillisecondsSinceEpoch(actedAtEpochMs);

  Map<String, dynamic> toJson() => {
        'eventId': eventId,
        'wordId': wordId,
        if (word.isNotEmpty) 'word': word,
        'outcome': outcome.wireName,
        'actedAtEpochMs': actedAtEpochMs,
      };

  static WidgetSrsJournalEvent? tryFromJson(Map<String, dynamic> json) {
    final eventId = (json['eventId'] as String? ?? '').trim();
    final wordId = (json['wordId'] as String? ?? '').trim();
    final word = (json['word'] as String? ?? '').trim();
    final outcome =
        WidgetQuickReviewOutcome.tryParse(json['outcome'] as String?);
    if (eventId.isEmpty || (wordId.isEmpty && word.isEmpty) || outcome == null) {
      return null;
    }
    final actedAtEpochMs = (json['actedAtEpochMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return WidgetSrsJournalEvent(
      eventId: eventId,
      wordId: wordId,
      word: word,
      outcome: outcome,
      actedAtEpochMs: actedAtEpochMs,
    );
  }

  /// Giải mã mảng JSON sự kiện từ Native Store, tự động loại bỏ mục hỏng hoặc
  /// trùng `eventId` và sắp xếp theo thứ tự thời gian tăng dần.
  static List<WidgetSrsJournalEvent> parseJournalJson(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      final seenIds = <String>{};
      final events = <WidgetSrsJournalEvent>[];
      for (final raw in decoded) {
        if (raw is! Map) continue;
        final parsed =
            tryFromJson(Map<String, dynamic>.from(raw));
        if (parsed == null) continue;
        if (!seenIds.add(parsed.eventId)) continue;
        events.add(parsed);
      }
      events.sort((a, b) => a.actedAtEpochMs.compareTo(b.actedAtEpochMs));
      return events;
    } catch (_) {
      return const [];
    }
  }
}
