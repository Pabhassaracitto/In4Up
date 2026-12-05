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

  WordEntry? exact(String text, {String? language}) {
    final matches = _inLanguage(_exact[key(text)], language).toList();
    return matches.length == 1 ? matches.single : null;
  }

  WordEntry? resolve(String text, {String? language}) {
    final exact = _inLanguage(_exact[key(text)], language).toList();
    if (exact.isNotEmpty) return exact.length == 1 ? exact.single : null;
    final aliases = _inLanguage(_aliases[key(text)], language).toList();
    return aliases.length == 1 ? aliases.single : null;
  }

  Iterable<String> get keys => {..._exact.keys, ..._aliases.keys};
}
