import '../../models/word_entry.dart';

/// Read-only lookup of CONFIRMED forms. No stemming, no rating mutations.
/// Exact entries override aliases, including an exact entry without a rating.
/// Ambiguous matches return null rather than leaking a different sense/language.
class VocabularyFormIndex {
  VocabularyFormIndex(Iterable<WordEntry> entries) {
    for (final entry in entries) {
      _add(_exact, entry.word, entry);
      for (final form in entry.surfaceForms) {
        _add(_aliases, form, entry);
      }
    }
  }

  final _exact = <String, List<WordEntry>>{};
  final _aliases = <String, List<WordEntry>>{};
  static String key(String text) => text.trim().toLowerCase();
  static String languageKey(String language) =>
      language.trim().toLowerCase().split(RegExp('[-_]')).first;

  void _add(Map<String, List<WordEntry>> map, String form, WordEntry entry) {
    final normalized = key(form);
    if (normalized.isEmpty) return;
    final matches = map.putIfAbsent(normalized, () => []);
    if (!matches.any((item) => item.id == entry.id)) matches.add(entry);
  }

  Iterable<WordEntry> _inLanguage(List<WordEntry>? entries, String? language) =>
      (entries ?? const <WordEntry>[]).where((entry) => language == null ||
          entry.languages.any((code) => languageKey(code) == languageKey(language)));

  Iterable<WordEntry> _inSense(Iterable<WordEntry> entries,
      String? partOfSpeech, String? senseLabel) => entries.where((entry) =>
          (partOfSpeech == null || key(entry.partOfSpeech ?? '') == key(partOfSpeech)) &&
          (senseLabel == null || key(entry.senseLabel ?? '') == key(senseLabel)));

  WordEntry? exact(String text, {String? language, String? partOfSpeech,
      String? senseLabel}) {
    final matches = _inSense(_inLanguage(_exact[key(text)], language),
        partOfSpeech, senseLabel).toList();
    return matches.length == 1 ? matches.single : null;
  }

  WordEntry? resolve(String text, {String? language, String? partOfSpeech,
      String? senseLabel}) {
    final exact = _inLanguage(_exact[key(text)], language).toList();
    // A sense mismatch must not bypass an existing exact entry via an alias.
    final candidates = exact.isNotEmpty ? exact : _inLanguage(_aliases[key(text)], language);
    final matches = _inSense(candidates, partOfSpeech, senseLabel).toList();
    return matches.length == 1 ? matches.single : null;
  }

  Iterable<String> get keys => {..._exact.keys, ..._aliases.keys};
}
