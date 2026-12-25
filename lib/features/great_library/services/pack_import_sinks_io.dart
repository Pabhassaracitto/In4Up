// lib/features/great_library/services/pack_import_sinks_io.dart
//
// GLIB-005 — Thư Viện Chung I4U (PLAN-049).
// Sink production (native, dart:io): Vocab → VocabularyProvider (+ ảnh qua
// VocabImageService); Audio → file persistent audio_imports/gl_<packId>/ +
// chỉ mục audio library + bind LRC (SourceArtifactStore); Image → kho
// vocabulary_images + index per-pack trong SharedPreferences.
//
// NGUYÊN TẮC ADDITIVE (KANBAN GLIB-005, không đụng ADR-0001): mọi merge chỉ
// ĐIỀN field còn trống — không ghi đè meaning/phonetic/example/SM-2 của user.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/audio_library_entry.dart';
import '../../../models/word_entry.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/audio_import_service.dart';
import '../../../services/source_artifact_store.dart';
import '../../../services/storage_service.dart';
import '../../vocab_image/vocab_image_service.dart';
import 'pack_content.dart';
import 'pack_import_service.dart';

/// InstalledPackStore bền vững qua SharedPreferences (key json map).
class PrefsInstalledPackStore implements InstalledPackStore {
  static const String key = 'gl_installed_packs';

  @override
  Future<Map<String, int>> readAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, int>{};
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const FormatException('installed-packs-corrupt');
    }
    if (decoded is! Map) {
      throw const FormatException('installed-packs-corrupt');
    }
    final versions = <String, int>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      final value = entry.value;
      final version = value is int ? value : int.tryParse('$value');
      if (key is! String || key.isEmpty || version == null || version < 1) {
        throw const FormatException('installed-packs-corrupt');
      }
      versions[key] = version;
    }
    return versions;
  }

  @override
  Future<void> writeAll(Map<String, int> versions) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, jsonEncode(versions))) {
      // The legacy preferences API updates its in-memory cache before the
      // platform write. Reload it before retrying, or a failed write could look
      // like an installed pack for the rest of this session.
      await prefs.reload();
      throw StateError('installed-packs-write-failed');
    }
  }
}

/// Vocab → WordEntry qua VocabularyProvider (đường vocab hiện có).
class GlVocabPackSink implements PackVocabSink {
  GlVocabPackSink({VocabularyProvider? vocabulary, VocabImageService? images})
      : _vocabulary = vocabulary ?? VocabularyProvider(),
        _images = images ?? VocabImageService.instance;

  final VocabularyProvider _vocabulary;
  final VocabImageService _images;

  @override
  Future<PackSinkResult> importVocab(
    VocabPackPlan plan,
    PackMediaLookup media, {
    required bool isUpdate,
  }) async {
    var added = 0;
    var merged = 0;
    var skipped = 0;
    final manifest = plan.manifest;
    final packTag = 'gl:${manifest.id}';
    final targetLanguage = manifest.dstLang.trim().replaceAll('_', '-');
    final sourceLanguage = manifest.srcLang.trim().replaceAll('_', '-');
    if (targetLanguage.isEmpty || sourceLanguage.isEmpty) {
      throw StateError('library-language-missing');
    }
    // The pack schema has no sense ID. Different translations for the same
    // source spelling within one pack cannot safely be treated as one sense.
    // Check the entire plan before the first write so a conflict is retryable.
    final packMeanings = <String, String>{};
    for (final item in plan.items) {
      final key = item.word.trim().toLowerCase();
      final previous = packMeanings[key];
      if (previous != null && previous != item.meaning.trim()) {
        throw StateError('library-sense-conflict: ${item.word}');
      }
      packMeanings[key] = item.meaning.trim();
      final matches = _vocabulary.allWords.where((word) =>
          word.word.trim().toLowerCase() == key).toList();
      if (matches.length > 1 || (matches.isNotEmpty &&
          !matches.single.languages.any((lang) =>
              lang.trim().replaceAll('_', '-').toLowerCase().split('-').first ==
              sourceLanguage.toLowerCase().split('-').first))) {
        throw StateError('library-source-conflict: ${item.word}');
      }
    }

    for (final item in plan.items) {
      final key = item.word.trim().toLowerCase();
      final matches = _vocabulary.allWords.where(
        (word) => word.word.trim().toLowerCase() == key,
      ).toList();
      // Recheck after earlier asynchronous writes: the collection may change.
      if (matches.length > 1 || (matches.isNotEmpty &&
          !matches.single.languages.any((lang) =>
              lang.trim().replaceAll('_', '-').toLowerCase().split('-').first ==
              sourceLanguage.toLowerCase().split('-').first))) {
        throw StateError('library-source-conflict: ${item.word}');
      }
      final existing = matches.isEmpty ? null : matches.single;
      if (existing == null) {
        String? imagePath;
        final imageName = item.imageName;
        if (imageName != null) {
          final bytes = media.bytes(imageName);
          if (bytes != null) imagePath = await _images.saveFromBytes(bytes);
        }
        final word = WordEntry(
          id: 'gl_${manifest.id}_${sha256.convert(utf8.encode(item.word.trim().toLowerCase()))}',
          word: item.word,
          meaning: item.meaning,
          libraryMeanings: [LibraryMeaning(
            packId: manifest.id, targetLanguage: targetLanguage,
            text: item.meaning,
          )],
          phonetic: item.phonetic,
          phoneticSource:
              (item.phonetic ?? '').trim().isEmpty ? null : 'user',
          example: item.example,
          imageUrl: imagePath,
          tags: [...manifest.tags, packTag],
          language: manifest.srcLang.isEmpty ? 'en' : manifest.srcLang,
          topics: List.of(manifest.tags),
        );
        await _vocabulary.saveLibraryWord(word);
        added++;
        continue;
      }

      // ── Additive merge: chỉ điền field TRỐNG, không đụng SM-2/text user ──
      final expected = jsonEncode(existing.toJson());
      final updated = existing.copyWith();
      var changed = false;
      if (!updated.libraryMeanings.any((meaning) =>
          meaning.packId == manifest.id &&
          meaning.targetLanguage.toLowerCase() == targetLanguage.toLowerCase() &&
          meaning.text == item.meaning)) {
        updated.libraryMeanings.add(LibraryMeaning(
          packId: manifest.id, targetLanguage: targetLanguage,
          text: item.meaning,
        ));
        changed = true;
      }
      if (updated.meaning.trim().isEmpty && item.meaning.trim().isNotEmpty) {
        updated.meaning = item.meaning;
        changed = true;
      }
      if ((updated.phonetic ?? '').trim().isEmpty &&
          (item.phonetic ?? '').trim().isNotEmpty) {
        updated.phonetic = item.phonetic;
        updated.phoneticSource = 'user';
        changed = true;
      }
      if ((updated.example ?? '').trim().isEmpty &&
          (item.example ?? '').trim().isNotEmpty) {
        updated.example = item.example;
        changed = true;
      }
      final imageName = item.imageName;
      if (imageName != null) {
        final bytes = media.bytes(imageName);
        if (bytes != null) {
          if ((updated.imageUrl ?? '').trim().isEmpty) {
            final path = await _images.saveFromBytes(bytes);
            if (path != null) {
              updated.imageUrl = path;
              changed = true;
            }
          } else if ((updated.imageUrl2 ?? '').trim().isEmpty) {
            final path = await _images.saveFromBytes(bytes);
            if (path != null) {
              updated.imageUrl2 = path;
              changed = true;
            }
          }
        }
      }
      if (!updated.tags.contains(packTag)) {
        updated.tags.add(packTag);
        changed = true;
      }
      if (changed) {
        updated.updatedAt = DateTime.now();
        await _vocabulary.saveLibraryWord(updated, expected: expected);
        merged++;
      } else {
        skipped++;
      }
    }
    return PackSinkResult(added: added, merged: merged, skipped: skipped);
  }

}

/// Audio → audio_imports/gl_<packId>/ + chỉ mục thư viện + bind LRC sidecar.
class GlAudioPackSink implements PackAudioSink {
  GlAudioPackSink({
    Future<Directory> Function()? documentsDir,
    StorageService? storage,
    SourceArtifactStore? artifacts,

    /// GLIB-005b — gọi sau khi thêm track để AudioLibraryProvider reload
    /// (provider cache _entries trong RAM; không reload thì tab Nghe không
    /// thấy track vừa nhập tới khi mở lại app). Wiring truyền từ UI.
    Future<void> Function()? onLibraryChanged,
  })  : _documentsDir = documentsDir ?? getApplicationDocumentsDirectory,
        _storage = storage ?? StorageService(),
        _artifacts = artifacts ?? SourceArtifactStore.instance,
        _onLibraryChanged = onLibraryChanged;

  final Future<Directory> Function() _documentsDir;
  final StorageService _storage;
  final SourceArtifactStore _artifacts;
  final Future<void> Function()? _onLibraryChanged;

  @override
  Future<PackSinkResult> importAudio(
    AudioPackPlan plan,
    PackMediaLookup media,
    Map<String, Uint8List> dataFiles, {
    required bool isUpdate,
  }) async {
    final root = await _documentsDir();
    final dir =
        Directory(p.join(root.path, AudioImportService.importDirName,
            'gl_${plan.manifest.id}'));
    if (!await dir.exists()) await dir.create(recursive: true);

    var added = 0;
    var skipped = 0;
    for (final track in plan.tracks) {
      final bytes = media.bytes(track.fileName);
      if (bytes == null) {
        skipped++;
        continue;
      }
      final file = File(p.join(dir.path, track.fileName));
      // Dedup: cùng tên + cùng độ dài → coi như đã import (không ghi đè).
      final exists = await file.exists() && await file.length() == bytes.length;
      if (!exists) {
        await file.writeAsBytes(bytes, flush: true);
      }

      final lrcName = track.lrcName;
      if (lrcName != null && dataFiles.containsKey(lrcName)) {
        final lrcFile = File(p.join(dir.path, lrcName));
        await lrcFile.writeAsBytes(dataFiles[lrcName]!, flush: true);
        await _artifacts.rememberLrc(
          audioPath: file.path,
          lrcPath: lrcFile.path,
        );
      }

      await _storage.saveAudioLibraryEntry(AudioLibraryEntry(
        libraryId: 'gl_${plan.manifest.id}_${_safeId(track.fileName)}',
        uri: file.path,
        title: track.title,
        folder: 'gl_${plan.manifest.id}',
        durationMs: (track.durationSec ?? 0) * 1000,
        sizeBytes: bytes.length,
        source: AudioSource.picked,
        addedAt: DateTime.now(),
      ));
      added++;
    }
    // Báo provider reload chỉ mục → track hiện ngay trong tab Nghe › Thư viện.
    if (added > 0) await _onLibraryChanged?.call();
    return PackSinkResult(added: added, skipped: skipped);
  }

  String _safeId(String name) =>
      name.replaceAll(RegExp(r'[^A-Za-z0-9_.-]+'), '_');
}

/// ImagePack → kho vocabulary_images (dùng chung với flashcard picker) +
/// index per-pack (caption/word) trong SharedPreferences.
///
/// GLIB-005b: nếu item có `word` và word đó ĐÃ có trong Vườn Nhớ mà chưa có
/// ảnh → gắn luôn làm imageUrl (additive, không ghi đè ảnh user) — nhờ vậy
/// ảnh pack hiện ngay trong thẻ từ/flashcard thay vì "mất tích" trong kho.
class GlImagePackSink implements PackImageSink {
  GlImagePackSink({VocabImageService? images, VocabularyProvider? vocabulary})
      : _images = images ?? VocabImageService.instance,
        _vocabulary = vocabulary;

  final VocabImageService _images;
  final VocabularyProvider? _vocabulary;

  static String indexKey(String packId) => 'gl_pack_images_$packId';

  @override
  Future<PackSinkResult> importImages(
    ImagePackPlan plan,
    PackMediaLookup media, {
    required bool isUpdate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = indexKey(plan.manifest.id);
    final existing = <Map<String, dynamic>>[];
    final raw = prefs.getString(key);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          existing.addAll(decoded.whereType<Map>()
              .map((e) => e.cast<String, dynamic>()));
        }
      } on Object {
        // index hỏng → dựng lại từ đầu (dữ liệu ảnh vẫn nằm trong kho).
      }
    }
    final knownPaths = existing.map((e) => e['path'] as String?).toSet();

    var added = 0;
    var merged = 0;
    var skipped = 0;
    for (final item in plan.items) {
      final bytes = media.bytes(item.imageName);
      if (bytes == null) {
        skipped++;
        continue;
      }
      final path = await _images.saveFromBytes(bytes);
      if (path == null) {
        skipped++;
        continue;
      }
      final isNewToPool = !knownPaths.contains(path);
      if (isNewToPool) {
        existing.add(<String, dynamic>{
          'path': path,
          'caption': item.caption,
          if (item.word != null) 'word': item.word,
        });
        knownPaths.add(path);
      }
      // Gắn ảnh vào từ trùng khớp trong Vườn Nhớ (chỉ khi từ chưa có ảnh).
      var attached = false;
      final word = item.word;
      final vocab = _vocabulary;
      if (word != null && vocab != null) {
        final w = vocab.findByWord(word);
        if (w != null && (w.imageUrl ?? '').trim().isEmpty) {
          w.imageUrl = path;
          w.updatedAt = DateTime.now();
          vocab.updateWord(w.id);
          attached = true;
        }
      }
      if (isNewToPool) {
        added++;
      } else if (attached) {
        merged++;
      } else {
        skipped++;
      }
    }
    await prefs.setString(key, jsonEncode(existing));
    return PackSinkResult(added: added, merged: merged, skipped: skipped);
  }
}
