import 'package:flutter/widgets.dart' show StringCharacters;

/// Validated display-only focus from an immutable vocabulary sentence snapshot.
/// Never search a modified source for a similar word or silently move a range.
class CabinTextFocus {
  const CabinTextFocus._(this.snapshot, this.text, this.start, this.end);

  final String snapshot;
  final String text;
  final int start;
  final int end;

  static CabinTextFocus? tryCreate({required String? snapshot,
      required String? text, required int? start, required int? end}) {
    if (snapshot == null || text == null || text.isEmpty || start == null ||
        end == null || start < 0 || end <= start || end > snapshot.length ||
        snapshot.substring(start, end) != text) return null;
    // UTF-16 offsets alone can split a surrogate, combining mark or ZWJ emoji.
    // A display highlight must cover complete grapheme clusters at both ends.
    var position = 0;
    var validStart = start == 0;
    var validEnd = false;
    for (final cluster in snapshot.characters) {
      position += cluster.length;
      if (position == start) validStart = true;
      if (position == end) validEnd = true;
      if (position >= end) break;
    }
    if (!validStart || !validEnd) return null;
    return CabinTextFocus._(snapshot, text, start, end);
  }

  bool appliesTo(String currentText) => currentText == snapshot;
}
