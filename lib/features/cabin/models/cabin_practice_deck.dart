import 'cabin_session.dart';

/// Explicit, non-scoring practice of translated lines from one session.
/// The original entry (including its timestamp and language direction) stays
/// attached; this does not change or merge any of the user's SRS schedules.
class CabinPracticeDeck {
  CabinPracticeDeck(Iterable<CabinTranscriptEntry> entries)
      : entries = List.unmodifiable(entries.where((entry) =>
            entry.sourceText.trim().isNotEmpty &&
            entry.translatedText.trim().isNotEmpty));

  final List<CabinTranscriptEntry> entries;
  int _index = 0;
  bool _revealed = false;

  int get index => _index;
  bool get revealed => _revealed;
  CabinTranscriptEntry? get current => entries.isEmpty ? null : entries[_index];
  bool get canGoBack => _index > 0;
  bool get canGoForward => _index + 1 < entries.length;

  bool hasReportedEnd(Duration duration) {
    final entry = current;
    final end = entry?.endOffset;
    return entry != null && !entry.offset.isNegative && end != null &&
        end <= duration && end - entry.offset >= const Duration(milliseconds: 50);
  }

  /// Prefer an STT-reported end if usable; it is still an engine estimate.
  /// Otherwise the next start is only an approximate end, not a sentence boundary.
  /// Search the full timeline, not the filtered practice subset.
  Duration? repeatEnd(Iterable<CabinTranscriptEntry> timeline, Duration duration) {
    final start = current?.offset;
    if (start == null || start.isNegative || duration <= start) return null;
    if (hasReportedEnd(duration)) return current!.endOffset;
    var end = duration;
    for (final entry in timeline) {
      if (entry.offset > start && entry.offset < end) end = entry.offset;
    }
    return end - start >= const Duration(milliseconds: 50) ? end : null;
  }

  void toggleAnswer() => _revealed = !_revealed;

  void previous() {
    if (!canGoBack) return;
    _index--;
    _revealed = false;
  }

  void next() {
    if (!canGoForward) return;
    _index++;
    _revealed = false;
  }
}
