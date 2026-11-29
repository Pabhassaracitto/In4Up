import 'line_word_hit.dart';

/// Candidate headwords around the actual tapped token, in source order. This
/// is not a Vietnamese word segmenter: candidates must be verified against an
/// enabled dictionary, and the user decides which meaning they intended.
List<String> dictionaryPhraseCandidates({
  required String content,
  required List<String> words,
  required int wordIndex,
}) {
  if (wordIndex < 0 || wordIndex >= words.length || content.length > 65536) {
    return const [];
  }
  final spans = buildLineWordSpans(content: content, words: words);
  final byIndex = {for (final span in spans) span.wordIndex: span};
  final letters = RegExp(r'^[\p{L}\p{M}]+$', unicode: true);
  final separator = RegExp(r'^[ \t]+$');
  final output = <String>[];
  final seen = <String>{};
  // Two-word phrases first, followed by three-word phrases. At most five
  // candidates, with the tapped token in every candidate.
  for (var count = 2; count <= 3; count++) {
    for (var start = wordIndex - count + 1; start <= wordIndex; start++) {
      final end = start + count - 1;
      if (start < 0 || end >= words.length) continue;
      var valid = true;
      for (var i = start; i <= end; i++) {
        final span = byIndex[i];
        if (span == null || !letters.hasMatch(words[i])) {
          valid = false;
          break;
        }
        if (i > start) {
          final previous = byIndex[i - 1]!;
          if (!separator.hasMatch(content.substring(previous.end, span.start))) {
            valid = false;
            break;
          }
        }
      }
      if (!valid) continue;
      final phrase = words.sublist(start, end + 1).join(' ');
      if (phrase.runes.length > 64) continue;
      if (seen.add(phrase.toLowerCase())) output.add(phrase);
    }
  }
  return output;
}

/// At most one candidate scan at a time for the app isolate. Dismissed popups
/// abandon the remaining candidates; native SQLite I/O cannot be cancelled.
class DictionaryPhraseScanner {
  DictionaryPhraseScanner._();
  static bool _busy = false;

  static Future<List<String>> scan(
    List<String> candidates, {
    required Future<bool> Function(String) exists,
    required bool Function() isCurrent,
  }) async {
    if (_busy || candidates.isEmpty || !isCurrent()) return const [];
    _busy = true;
    try {
      final matches = <String>[];
      for (final candidate in candidates.take(5)) {
        if (!isCurrent()) break;
        try {
          if (await exists(candidate) && isCurrent()) matches.add(candidate);
        } catch (_) {
          // An unreadable index is not evidence that a phrase is absent.
        }
        if (matches.length == 3) break;
      }
      return isCurrent() ? matches : const [];
    } finally {
      _busy = false;
    }
  }
}

/// Try the spelling in the document first, then Unicode lowercase. SQLite's
/// NOCASE collation is ASCII-only, so capital Đ/Ê/… need an explicit fallback.
/// The returned key must be used for the later full lookup too. This does not
/// solve case variants stored in the index or Unicode normalization (NFC/NFD).
Future<String?> findDictionaryPhraseQuery(
  String phrase, {
  required Future<bool> Function(String) exists,
  required bool Function() isCurrent,
}) async {
  final variants = <String>{phrase, phrase.toLowerCase()};
  for (final variant in variants) {
    if (!isCurrent()) return null;
    if (await exists(variant) && isCurrent()) return variant;
  }
  return null;
}
