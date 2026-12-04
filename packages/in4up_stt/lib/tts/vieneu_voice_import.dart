// VieNeu v3 data adapter. No Flutter/plugin dependency: import, repair and
// bundled presets share exactly the same parser and canonical disk format.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'vieneu_model_files.dart';
import 'vieneu_tts_paths.dart';

class VieneuImportVoice {
  VieneuImportVoice(this.id, this.name);
  final String id;
  final String name;
  String? codes;
  String? embedding;
  String? sample;
  bool get usable => codes != null || embedding != null || sample != null;
}

/// Only matrix codes with the v3 Turbo codec's 16 codebooks are accepted.
/// Canonical whitespace matters: audio.cpp's file reader does NOT parse CSV.
String? normalizeVieneuCodes(Object? raw) {
  final List<List<int>> rows = [];
  if (raw is List) {
    for (final row in raw) {
      if (row is! List || row.length != 16) return null;
      if (row.any((v) => v is! int || v < 0 || v > 1023)) return null;
      rows.add(row.cast<int>());
    }
  } else if (raw is String) {
    for (final line in raw.split('\n')) {
      final text = line.trim();
      if (text.isEmpty || text.startsWith('#')) continue;
      final values = text.split(RegExp(r'[\s,]+')).map(int.tryParse).toList();
      if (values.length != 16 || values.any((v) => v == null || v < 0 || v > 1023)) {
        return null;
      }
      rows.add(values.cast<int>());
    }
  } else {
    return null;
  }
  return rows.isEmpty ? null : '${rows.map((row) => row.join(' ')).join('\n')}\n';
}

String? _embedding(Object? raw) {
  if (raw is List) {
    if (raw.length != 192 || raw.any((v) => v is! num || !v.isFinite)) return null;
    return '${raw.join(',')}\n';
  }
  if (raw is String && isUsableVieneuSpeakerEmbedding(raw)) {
    if (raw.trim().split(',').any((v) => !(double.tryParse(v.trim())?.isFinite ?? false))) return null;
    return '${raw.trim()}\n';
  }
  return null;
}

/// Upstream voices_v3_turbo.json: {default_voice, presets: {name:
/// {speaker_emb: [192 floats], codes: [[16 integers], ...], aliases: [...]}}}.
List<VieneuImportVoice> parseVieneuPresets(String text) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return [];
  }
  if (decoded is! Map) return [];
  final presets = decoded['presets'] ?? decoded['voices'];
  if (presets is! Map) return [];
  final voices = <VieneuImportVoice>[];
  final seen = <String>{};
  for (final entry in presets.entries) {
    final value = entry.value;
    if (value is! Map) continue;
    final name = entry.key.toString();
    final id = sanitizeVieneuVoiceId(name);
    if (id.isEmpty || !seen.add(id)) continue;
    final voice = VieneuImportVoice(id, name)
      ..codes = normalizeVieneuCodes(value['codes'] ?? value['ref_codes'])
      ..embedding = _embedding(value['speaker_emb'] ?? value['speaker_embedding']);
    if (voice.usable) voices.add(voice);
  }
  return voices;
}

String _fileVoiceId(String file, String folder) {
  var stem = p.basenameWithoutExtension(file);
  final lower = stem.toLowerCase();
  const generic = {'ref_codes', 'codes', 'speaker.emb', 'speaker', 'embedding', 'sample', 'audio'};
  if (generic.contains(lower)) return folder;
  stem = stem.replaceFirst(RegExp(r'[._ -](ref_codes|codes|speaker\.emb|embedding|emb)$', caseSensitive: false), '');
  return sanitizeVieneuVoiceId(stem);
}

/// Read every logical voice, not just the first data file in each folder.
/// JSON libraries and flat <Name>.wav/.txt packs can contain many voices.
Future<List<VieneuImportVoice>> readVieneuVoiceFolder(Directory folder) async {
  final voices = <String, VieneuImportVoice>{};
  final files = await folder.list(followLinks: false).where((e) => e is File).cast<File>().toList();
  files.sort((a, b) => a.path.compareTo(b.path));
  final folderId = sanitizeVieneuVoiceId(p.basename(folder.path));
  for (final file in files) {
    final ext = p.extension(file.path).toLowerCase();
    if (ext == '.json') {
      if (await file.length() > 8 * 1024 * 1024) continue;
      try {
        for (final voice in parseVieneuPresets(await file.readAsString())) {
          voices[voice.id] = voice;
        }
      } on FormatException {
        // An unrelated binary file with a .json suffix is not a voice pack.
      }
      continue;
    }
    if (!{'.wav', '.txt', '.csv', '.emb', '.bin'}.contains(ext)) continue;
    final id = _fileVoiceId(file.path, folderId);
    if (id.isEmpty || id.startsWith('_')) continue;
    final voice = voices.putIfAbsent(id, () => VieneuImportVoice(id, id));
    if (ext == '.wav') {
      if (await file.length() > 1024) voice.sample = file.path;
    } else {
      if (await file.length() > 8 * 1024 * 1024) continue;
      final String text;
      try {
        text = await file.readAsString();
      } on FormatException {
        continue; // binary/pickle is not an audio.cpp text reference file
      }
      voice.embedding ??= _embedding(text);
      voice.codes ??= normalizeVieneuCodes(text);
    }
  }
  final result = voices.values.where((v) => v.usable).toList();
  // Older clones retain originals under samples/. They belong to this voice,
  // and must survive a folder import for speaker-encoder conditioning.
  if (result.length == 1 && result.single.sample == null) {
    final samples = Directory(p.join(folder.path, 'samples'));
    if (await samples.exists()) {
      final wavs = await samples.list(followLinks: false)
          .where((e) => e is File && p.extension(e.path).toLowerCase() == '.wav')
          .cast<File>().toList();
      wavs.sort((a, b) => a.path.compareTo(b.path));
      for (final wav in wavs) {
        if (await wav.length() > 1024) {
          result.single.sample = wav.path;
          break;
        }
      }
    }
  }
  return result;
}

/// Persist normalized files. Do not overwrite an existing user's voice.
/// Writes are staged in the destination directory, then renamed atomically.
Future<bool> writeVieneuImportVoice(VieneuImportVoice voice, Directory target) async {
  await target.create(recursive: true);
  var changed = false;
  Future<void> write(String name, String text) async {
    final out = File(p.join(target.path, name));
    if (await out.exists()) {
      try {
        final current = await out.readAsString();
        final valid = name == 'ref_codes.txt'
            ? normalizeVieneuCodes(current) != null : _embedding(current) != null;
        if (valid) return;
      } on FormatException {
        // Repair old binary/placeholder data only, never replace a real voice.
      }
    }
    final partial = File('${out.path}.part');
    await partial.writeAsString(text, flush: true);
    await partial.rename(out.path);
    changed = true;
  }
  if (voice.codes != null) await write('ref_codes.txt', voice.codes!);
  if (voice.embedding != null) await write('speaker.emb.txt', voice.embedding!);
  if (voice.sample != null) {
    final sample = File(p.join(target.path, 'sample.wav'));
    if (!await sample.exists()) {
      await File(voice.sample!).copy('${sample.path}.part');
      await File('${sample.path}.part').rename(sample.path);
      changed = true;
    }
  }
  return changed;
}

class VieneuVoiceImportSummary {
  final Set<String> found = {};
  final Set<String> imported = {};
}

Future<VieneuVoiceImportSummary> importVieneuVoiceTree(
  Directory source,
  Directory target, {
  String? rootName,
}) async {
  final report = VieneuVoiceImportSummary();
  if (!await source.exists()) {
    throw const VieneuVoiceImportException(VieneuVoiceImportProblem.unreadable);
  }
  Future<void> scan(Directory dir, int depth) async {
    if (depth > 6 || p.equals(p.normalize(dir.path), p.normalize(target.path))) return;
    final voices = await readVieneuVoiceFolder(dir);
    for (final voice in voices) {
      final id = dir.path == source.path && voice.id == sanitizeVieneuVoiceId(p.basename(source.path)) && rootName != null
          ? sanitizeVieneuVoiceId(rootName)
          : voice.id;
      if (id.isEmpty) continue;
      report.found.add(id);
      if (await writeVieneuImportVoice(voice, Directory(p.join(target.path, id)))) {
        report.imported.add(id);
      }
    }
    // Do not stop at the first voice: bundles can have both flat data and
    // nested voices. samples/ belongs to its parent, not a second voice.
    await for (final child in dir.list(followLinks: false)) {
      if (child is! Directory) continue;
      final name = p.basename(child.path);
      if (name.startsWith('.') || name.startsWith('_') || name == 'samples') continue;
      await scan(child, depth + 1);
    }
  }
  await scan(source, 0);
  return report;
}

/// Repair old imports such as voices/1794900777486/{Alice.txt,Bob.txt}.
/// Keep all original files; hide the old grouped entry only after every new
/// voice has been written. No automatic deletion of user data.
Future<void> splitLegacyVieneuVoices(Directory root) async {
  if (!await root.exists()) return;
  final folders = await root.list(followLinks: false).where((e) => e is Directory).cast<Directory>().toList();
  for (final folder in folders) {
    if (p.basename(folder.path).startsWith('_')) continue;
    final marker = File(p.join(folder.path, '.vieneu_split'));
    if (await marker.exists()) continue;
    final voices = await readVieneuVoiceFolder(folder);
    if (voices.length < 2) continue;
    for (final voice in voices) {
      final id = sanitizeVieneuVoiceId('${p.basename(folder.path)}__${voice.id}');
      await writeVieneuImportVoice(voice, Directory(p.join(root.path, id)));
    }
    await marker.writeAsString('split-v1\n', flush: true);
  }
}
