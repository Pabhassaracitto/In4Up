import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import 'dict_text_cleaner.dart';
import 'dictionary_service.dart';

/// One structured entry for the overlay's "meaning first, expand later"
/// layout (THƯ-50). [compact] is the existing popup preview text
/// ([DictEntry.compactDefinition]: first senses only); [text] is the full
/// cleaned line exactly as the flat [DictBubbleResult.lines] preview carried.
/// The native panel shows the first entry's compact text, then expands to
/// every entry's [text] in source order — meanings are never re-ranked,
/// merged or rewritten. [phonetic] is only ever a value the source entry
/// itself provided (its phonetic field, or IPA the cleaner extracted and
/// validated from the entry text); it is never guessed.
class DictBubbleEntry {
  final String headword;
  final String? phonetic;
  final String sourceLabel;
  final String compact;
  final String text;
  const DictBubbleEntry({
    required this.headword,
    this.phonetic,
    required this.sourceLabel,
    required this.compact,
    required this.text,
  });

  Map<String, Object?> toMap() => {
    'headword': headword,
    'phonetic': phonetic,
    'source': sourceLabel,
    'compact': compact,
    'text': text,
  };

  static String _bounded(String raw, int maxRunes) =>
      String.fromCharCodes(raw.runes.take(maxRunes));

  static String? _sourcePhonetic(DictEntry entry) {
    final explicit = (entry.phonetic ?? '').trim();
    if (explicit.isNotEmpty) return _bounded(explicit, 120);
    final extracted = entry.definitionView.ipa?.trim();
    if (extracted != null && extracted.isNotEmpty) {
      return _bounded(extracted, 120);
    }
    return null;
  }

  /// Builds the snapshot for one looked-up [entry] from dictionary [label].
  /// Returns null when the entry has no readable text at all.
  static DictBubbleEntry? fromEntry(DictEntry entry, String label,
      {required String fullText}) {
    final source = _bounded(label.trim(), 100);
    final compactRaw = entry.compactDefinition.trim();
    final compact = _bounded(
        compactRaw.isEmpty ? fullText.trim() : compactRaw,
        DictBubbleLookup.maxLineRunes);
    if (compact.isEmpty && fullText.trim().isEmpty) return null;
    return DictBubbleEntry(
      headword: _bounded(entry.headword.trim(), 120),
      phonetic: _sourcePhonetic(entry),
      sourceLabel: source,
      compact: compact,
      text: _bounded(fullText.trim(), DictBubbleLookup.maxLineRunes),
    );
  }
}

/// A compact, read-only snapshot for the Android overlay isolate. It never
/// instantiates DictionaryService or migrates/writes the shared manifest.
class DictBubbleResult {
  final bool invalidQuery;
  final bool manifestError;
  final bool noDictionaries;
  final bool incomplete;
  final bool databaseError;
  final List<String> lines;
  final List<DictBubbleEntry> entries;
  const DictBubbleResult({this.invalidQuery = false, this.manifestError = false,
    this.noDictionaries = false, this.incomplete = false,
    this.databaseError = false, this.lines = const [],
    this.entries = const []});

  Map<String, Object> toMap() => {
    'invalidQuery': invalidQuery, 'manifestError': manifestError,
    'noDictionaries': noDictionaries, 'incomplete': incomplete,
    'databaseError': databaseError, 'lines': lines,
    'entries': [for (final entry in entries) entry.toMap()],
  };
}

class DictBubbleLookup {
  static const maxManifestBytes = 2 * 1024 * 1024;
  static const maxSources = 24;
  static const maxLines = 12;
  static const maxDefinitionRunes = 8192;
  static const maxLineRunes = 480;

  /// Input is typed explicitly into the overlay, never obtained from clipboard,
  /// accessibility, OCR, network or another app's private data.
  static String? normalizeQuery(String raw) {
    final value = raw.trim();
    if (value.isEmpty || value.runes.length > 64 ||
        value.runes.any((r) => r < 0x20 || r == 0x7f)) return null;
    return value;
  }

  static Future<DictBubbleResult> lookup(String raw, {Directory? documents}) async {
    final word = normalizeQuery(raw);
    if (word == null) return const DictBubbleResult(invalidQuery: true);
    try {
      final root = documents ?? await getApplicationDocumentsDirectory();
      final directory = path.normalize(path.absolute(path.join(root.path, 'dictionaries')));
      final manifest = File(path.join(directory, 'manifest.json'));
      if (!await manifest.exists()) return const DictBubbleResult(noDictionaries: true);
      final file = await manifest.open();
      late final List<int> bytes;
      try { bytes = await file.read(maxManifestBytes + 1); } finally { await file.close(); }
      if (bytes.length > maxManifestBytes) throw const FormatException('Manifest too large');
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! List) throw const FormatException('Invalid manifest');
      final sources = <DictInfo>[];
      var sourceCap = false;
      for (final item in decoded) {
        final info = DictInfo.fromJson(Map<String, dynamic>.from(item as Map));
        if (!info.enabled) continue;
        if (sources.length == maxSources) { sourceCap = true; break; }
        // A manifest entry is not permission to open an arbitrary path.
        if (!path.isAbsolute(info.dbPath)) throw const FormatException('Invalid index path');
        final db = path.normalize(path.absolute(info.dbPath));
        if (!path.isWithin(directory, db) ||
            await FileSystemEntity.type(db, followLinks: false) == FileSystemEntityType.link) {
          throw const FormatException('Invalid dictionary index path');
        }
        sources.add(info);
      }
      if (sources.isEmpty) return const DictBubbleResult(noDictionaries: true);
      final report = await DictionaryService.lookupSources(word, sources,
        limitPerSource: 3, maxTotalResults: maxLines);
      final names = {for (final info in sources) info.id: info.name};
      final lines = <String>[];
      final entries = <DictBubbleEntry>[];
      var incomplete = sourceCap || report.truncatedSources.isNotEmpty;
      for (final entry in report.entries) {
        if (lines.length == maxLines) { incomplete = true; break; }
        final runes = entry.definition.runes;
        final shortDefinition = String.fromCharCodes(runes.take(maxDefinitionRunes));
        if (entry.definition.runes.length > maxDefinitionRunes) incomplete = true;
        final plain = DictTextCleaner.plain(shortDefinition, headword: entry.headword).trim();
        if (plain.isEmpty) continue;
        final label = String.fromCharCodes((names[entry.dictId] ?? entry.dictId).runes.take(100));
        final truncated = String.fromCharCodes(plain.runes.take(maxLineRunes));
        if (plain.runes.length > maxLineRunes) incomplete = true;
        lines.add('$label: $truncated');
        final snapshot = DictBubbleEntry.fromEntry(entry, label, fullText: truncated);
        if (snapshot != null) entries.add(snapshot);
      }
      return DictBubbleResult(lines: lines, incomplete: incomplete,
        entries: entries,
        databaseError: report.failedSources.isNotEmpty);
    } catch (_) {
      // Includes read while the UI is rewriting manifest: surface retry rather
      // than overwriting, treating it as no dictionaries, or losing metadata.
      return const DictBubbleResult(manifestError: true);
    }
  }
}
