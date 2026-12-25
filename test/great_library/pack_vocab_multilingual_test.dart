import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/great_library/models/pack_manifest.dart';
import 'package:in4up/features/great_library/services/pack_content.dart';
import 'package:in4up/features/great_library/services/pack_file.dart';
import 'package:in4up/features/great_library/services/pack_import_service.dart';
import 'package:in4up/features/great_library/services/pack_import_sinks_io.dart';
import 'package:in4up/features/translation/glossary/glossary_store.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/widgets/vocab_entry_meta.dart';

// Fail between two real Hive writes, not inside Hive's own put operation.
class _FailOnceVocabulary extends VocabularyProvider {
  int remaining = 2;

  @override
  Future<void> saveLibraryWord(WordEntry word, {String? expected}) async {
    remaining--;
    if (remaining == 0) throw StateError('injected-between-writes');
    await super.saveLibraryWord(word, expected: expected);
  }
}

class _FailOnceInstalledStore implements InstalledPackStore {
  final PrefsInstalledPackStore delegate = PrefsInstalledPackStore();
  bool fail = true;

  @override
  Future<Map<String, int>> readAll() => delegate.readAll();

  @override
  Future<void> writeAll(Map<String, int> versions) async {
    if (fail) {
      fail = false;
      throw StateError('injected-install-record-failure');
    }
    await delegate.writeAll(versions);
  }
}

class _Audio implements PackAudioSink {
  @override
  Future<PackSinkResult> importAudio(AudioPackPlan plan, PackMediaLookup media,
          Map<String, Uint8List> dataFiles, {required bool isUpdate}) async =>
      const PackSinkResult();
}

class _Image implements PackImageSink {
  @override
  Future<PackSinkResult> importImages(ImagePackPlan plan, PackMediaLookup media,
          {required bool isUpdate}) async => const PackSinkResult();
}

PackContents _pack(String id, String target, String text, {int version = 1}) =>
    PackContents(
      manifest: PackManifest(
        id: id, type: PackType.vocab, title: id, srcLang: 'en',
        dstLang: target, version: version, license: PackLicense.permissionGranted,
      ),
      dataFiles: {
        'entries.json': Uint8List.fromList(utf8.encode(jsonEncode([
          {'word': 'peace', 'meaning': text},
        ]))),
      },
      mediaFiles: const {},
    );

// Exercise actual ZIP creation, manifest validation, both hashes, and the same
// unpacked contents that go to the production sink. Fixtures are synthetic;
// this does not validate or grant rights to the Owner's source material.
PackContents _verifiedArchive(PackContents contents) {
  final archive = PackFile.build(
    manifest: contents.manifest.copyWith(
      author: const PackAuthor(uid: 'test', displayName: 'Test fixture'),
      entryCount: 1,
    ),
    dataFiles: contents.dataFiles,
    mediaFiles: contents.mediaFiles,
  );
  expect(PackFile.verify(archive.bytes, expectedFileSha256: archive.fileSha256),
      isEmpty);
  expect(PackFile.verify(archive.bytes, expectedFileSha256: '0' * 64),
      contains('file-sha256-mismatch'));
  return PackFile.extract(archive.bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late VocabularyProvider vocabulary;
  late PrefsInstalledPackStore store;
  late PackImportService service;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('library_meanings_');
    Hive.init(root.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    await settings.put('ipa_save_source', 'off');
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    vocabulary = VocabularyProvider();
    store = PrefsInstalledPackStore();
    service = PackImportService(
      vocabSink: GlVocabPackSink(vocabulary: vocabulary),
      audioSink: _Audio(), imageSink: _Image(), installedStore: store,
    );
  });
  tearDown(() async {
    await Hive.box<String>('vocabulary_v2').clear();
    await Hive.box<String>('vocabulary_form_link_ops_v1').clear();
    vocabulary.dispose();
  });
  tearDownAll(() async {
    await Hive.close();
    await root.delete(recursive: true);
  });

  for (final reverse in [false, true]) {
    test('both target meanings survive import and reload (reverse=$reverse)', () async {
      final vi = _verifiedArchive(_pack('pack_vi', 'vi', 'bình an'));
      final zh = _verifiedArchive(_pack('pack_zh', 'zh-TW', '平安'));
      final first = reverse ? zh : vi;
      final second = reverse ? vi : zh;
      expect((await service.importPack(first)).status, PackImportStatus.imported);
      final original = vocabulary.findByWord('peace')!;
      final id = original.id;
      original.understand = .7;
      // Simulate an existing personal edit, preserving the imported meaning.
      vocabulary.updateWord(id, meaning: 'my own definition');
      await Hive.box<String>('vocabulary_v2').flush();
      final result = await service.importPack(second);
      expect(result.status, PackImportStatus.imported);
      expect(result.merged, 1);
      final word = vocabulary.findByWord('peace')!;
      expect(word.id, id);
      expect(word.meaning, 'my own definition');
      expect(word.understand, .7);
      expect(word.libraryMeanings.map((m) => m.text).toSet(), {'bình an', '平安'});
      expect(word.displayMeanings, contains('VI: bình an'));
      expect(word.displayMeanings, contains('ZH-TW: 平安'));
      expect(GlossarySync.fromWordEntry(word), isNull);
      expect((await service.importPack(second)).status, PackImportStatus.alreadyInstalled);
      await vocabulary.loadData();
      final loaded = vocabulary.findByWord('peace')!;
      expect(loaded.id, id);
      expect(loaded.meaning, 'my own definition');
      expect(loaded.libraryMeanings.map((m) => m.text).toSet(), {'bình an', '平安'});
      expect(loaded.understand, .7);
      expect(await store.readAll(), {'pack_vi': 1, 'pack_zh': 1});
      // A fresh store instance reads the installed versions from preferences.
      expect(await PrefsInstalledPackStore().readAll(),
          {'pack_vi': 1, 'pack_zh': 1});
    });
  }

  test('updated pack appends changed meaning, preserving personal data', () async {
    await service.importPack(_pack('pack_vi', 'vi', 'bình an'));
    final result = await service.importPack(_pack('pack_vi', 'vi', 'an lạc', version: 2));
    expect(result.status, PackImportStatus.updated);
    final word = vocabulary.findByWord('peace')!;
    expect(word.meaning, 'bình an');
    expect(word.libraryMeanings.map((m) => m.text).toSet(), {'bình an', 'an lạc'});
    expect((await store.readAll())['pack_vi'], 2);
  });

  test('separate packs retain two meanings for the same target language', () async {
    expect((await service.importPack(_pack('one', 'vi', 'bình an'))).status,
        PackImportStatus.imported);
    expect((await service.importPack(_pack('two', 'vi', 'an lạc'))).status,
        PackImportStatus.imported);
    await vocabulary.loadData();
    final meanings = vocabulary.findByWord('peace')!.libraryMeanings;
    expect(meanings.map((m) => m.text).toSet(), {'bình an', 'an lạc'});
    expect(meanings.map((m) => m.packId).toSet(), {'one', 'two'});
  });

  test('failed update record leaves old version until successful retry', () async {
    expect((await service.importPack(_pack('update', 'vi', 'bình an'))).status,
        PackImportStatus.imported);
    final failingStore = _FailOnceInstalledStore();
    service = PackImportService(
      vocabSink: GlVocabPackSink(vocabulary: vocabulary),
      audioSink: _Audio(), imageSink: _Image(), installedStore: failingStore,
    );
    final update = _pack('update', 'vi', 'an lạc', version: 2);
    expect((await service.importPack(update)).status, PackImportStatus.failed);
    expect(await failingStore.readAll(), {'update': 1});
    await vocabulary.loadData();
    expect(vocabulary.findByWord('peace')!.libraryMeanings.map((m) => m.text).toSet(),
        {'bình an', 'an lạc'});
    final retry = await service.importPack(update);
    expect(retry.status, PackImportStatus.updated);
    expect(retry.skipped, 1);
    expect(await failingStore.readAll(), {'update': 2});
    expect(vocabulary.findByWord('peace')!.libraryMeanings, hasLength(2));
  });

  test('failure between Hive writes leaves version unset and retry preserves edits', () async {
    vocabulary.dispose();
    final failing = _FailOnceVocabulary();
    vocabulary = failing;
    service = PackImportService(
      vocabSink: GlVocabPackSink(vocabulary: vocabulary),
      audioSink: _Audio(), imageSink: _Image(), installedStore: store,
    );
    final personal = WordEntry(id: 'mine', word: 'peace', meaning: 'my meaning')
      ..understand = .75;
    vocabulary.addWord(personal);
    await Hive.box<String>('vocabulary_v2').flush();
    final pack = PackContents(
      manifest: PackManifest(id: 'partial', type: PackType.vocab,
          title: 'partial', srcLang: 'en', dstLang: 'vi',
          license: PackLicense.permissionGranted),
      dataFiles: {'entries.json': Uint8List.fromList(utf8.encode(jsonEncode([
        {'word': 'peace', 'meaning': 'bình an'},
        {'word': 'joy', 'meaning': 'niềm vui'},
      ])))},
      mediaFiles: const {},
    );
    final failed = await service.importPack(pack);
    expect(failed.status, PackImportStatus.failed);
    expect(failed.errorMessage, contains('injected-between-writes'));
    expect(await store.readAll(), isEmpty);
    await vocabulary.loadData();
    expect(vocabulary.findByWord('peace')!.meaning, 'my meaning');
    expect(vocabulary.findByWord('peace')!.understand, .75);
    expect(vocabulary.findByWord('peace')!.libraryMeanings.single.text, 'bình an');
    expect(vocabulary.findByWord('joy'), isNull);
    final retry = await service.importPack(pack);
    expect(retry.status, PackImportStatus.imported);
    expect(retry.skipped, 1);
    expect(retry.added, 1);
    expect(await store.readAll(), {'partial': 1});
    await vocabulary.loadData();
    expect(vocabulary.findByWord('peace')!.id, 'mine');
    expect(vocabulary.findByWord('peace')!.meaning, 'my meaning');
    expect(vocabulary.findByWord('peace')!.understand, .75);
    expect(vocabulary.findByWord('peace')!.libraryMeanings, hasLength(1));
    expect(vocabulary.findByWord('joy')!.meaning, 'niềm vui');
  });

  for (final corrupt in ['{invalid', '', '[]', '{"p":0}']) {
    test('corrupt installed store blocks import: $corrupt', () async {
      SharedPreferences.setMockInitialValues({PrefsInstalledPackStore.key: corrupt});
      final result = await service.importPack(_pack('retry', 'vi', 'bình an'));
      expect(result.status, PackImportStatus.failed);
      expect(result.errorMessage, contains('installed-packs-corrupt'));
      expect(vocabulary.allWords, isEmpty);
      expect(Hive.box<String>('vocabulary_v2').isEmpty, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrefsInstalledPackStore.key), corrupt);
    });
  }

  test('failed install record permits retry without duplicating meanings', () async {
    final failingStore = _FailOnceInstalledStore();
    service = PackImportService(
      vocabSink: GlVocabPackSink(vocabulary: vocabulary),
      audioSink: _Audio(), imageSink: _Image(), installedStore: failingStore,
    );
    final pack = _pack('retry', 'vi', 'bình an');
    expect((await service.importPack(pack)).status, PackImportStatus.failed);
    expect(await failingStore.readAll(), isEmpty);
    await vocabulary.loadData();
    expect(vocabulary.findByWord('peace')!.libraryMeanings, hasLength(1));
    final retry = await service.importPack(pack);
    expect(retry.status, PackImportStatus.imported);
    expect(retry.skipped, 1);
    expect(await failingStore.readAll(), {'retry': 1});
    expect(vocabulary.findByWord('peace')!.libraryMeanings, hasLength(1));
  });

  testWidgets('detail shows all saved meanings without ellipsis', (tester) async {
    final entry = WordEntry(id: 'ui', word: 'peace', meaning: 'personal',
        libraryMeanings: const [
          LibraryMeaning(packId: 'v1', targetLanguage: 'vi', text: 'bình an'),
          LibraryMeaning(packId: 'v2', targetLanguage: 'vi', text: 'an lạc'),
          LibraryMeaning(packId: 'z1', targetLanguage: 'zh', text: '平安'),
        ]);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(
        child: VocabEntryMetaInfo(entry: entry),
      )),
    ));
    final text = tester.widget<Text>(find.text(entry.displayMeanings));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(text.data, contains('personal'));
    expect(text.data, contains('VI: bình an'));
    expect(text.data, contains('VI: an lạc'));
    expect(text.data, contains('ZH: 平安'));
  });

  test('unrelated source language is a conflict; no installed version', () async {
    vocabulary.addWord(WordEntry(id: 'other', word: 'peace', meaning: 'original', language: 'de'));
    await Hive.box<String>('vocabulary_v2').flush();
    final result = await service.importPack(_pack('pack_vi', 'vi', 'bình an'));
    expect(result.status, PackImportStatus.failed);
    expect(result.errorMessage, contains('library-source-conflict'));
    expect(await store.readAll(), isEmpty);
    expect(vocabulary.findByWord('peace')!.meaning, 'original');
  });

  test('ambiguous existing senses fail before recording installation', () async {
    vocabulary.allWords.addAll([
      WordEntry(id: 'one', word: 'peace', meaning: 'first'),
      WordEntry(id: 'two', word: 'Peace', meaning: 'second'),
    ]);
    final result = await service.importPack(_pack('pack_vi', 'vi', 'bình an'));
    expect(result.status, PackImportStatus.failed);
    expect(await store.readAll(), isEmpty);
    expect(vocabulary.allWords.map((w) => w.meaning), ['first', 'second']);
  });

  test('matching source words use the same whitespace normalization', () async {
    vocabulary.addWord(WordEntry(
        id: 'existing', word: ' Peace ', meaning: 'personal', language: 'en'));
    await Hive.box<String>('vocabulary_v2').flush();
    final result = await service.importPack(_pack('pack_vi', 'vi', 'bình an'));
    expect(result.status, PackImportStatus.imported);
    expect(result.merged, 1);
    expect(vocabulary.allWords.length, 1);
    expect(vocabulary.allWords.single.id, 'existing');
    expect(vocabulary.allWords.single.meaning, 'personal');
    expect(vocabulary.allWords.single.libraryMeanings.single.text, 'bình an');
  });

  test('ambiguous senses in one pack fail before any word is written', () async {
    final contents = PackContents(
      manifest: PackManifest(id: 'ambiguous', type: PackType.vocab,
          title: 'ambiguous', srcLang: 'en', dstLang: 'vi',
          license: PackLicense.permissionGranted),
      dataFiles: {'entries.json': Uint8List.fromList(utf8.encode(jsonEncode([
        {'word': 'first', 'meaning': 'đầu tiên'},
        {'word': 'bank', 'meaning': 'bờ sông'},
        {'word': 'Bank', 'meaning': 'ngân hàng'},
      ])))},
      mediaFiles: const {},
    );
    final result = await service.importPack(contents);
    expect(result.status, PackImportStatus.failed);
    expect(result.errorMessage, contains('library-sense-conflict'));
    expect(vocabulary.allWords, isEmpty);
    expect(await store.readAll(), isEmpty);
    expect(Hive.box<String>('vocabulary_v2').isEmpty, isTrue);
  });

  test('punctuation-distinct words get distinct storage IDs', () async {
    final contents = PackContents(
      manifest: PackManifest(id: 'ids', type: PackType.vocab, title: 'ids',
          srcLang: 'en', dstLang: 'vi', license: PackLicense.permissionGranted),
      dataFiles: {'entries.json': Uint8List.fromList(utf8.encode(jsonEncode([
        {'word': 'a-b', 'meaning': 'first'},
        {'word': 'a b', 'meaning': 'second'},
      ])))},
      mediaFiles: const {},
    );
    expect((await service.importPack(contents)).status, PackImportStatus.imported);
    expect(vocabulary.allWords.length, 2);
    expect(vocabulary.allWords.map((w) => w.id).toSet().length, 2);
    await vocabulary.loadData();
    expect(vocabulary.allWords.length, 2);
  });

  test('old JSON and copy preserve additive meanings', () {
    final legacy = WordEntry(id: 'x', word: 'peace', meaning: 'personal').toJson();
    legacy.remove('libraryMeanings');
    final word = WordEntry.fromJson(legacy);
    word.updatedAt = DateTime.utc(2024, 5, 6);
    expect(word.copyWith().toJson(), word.toJson());
    expect(word.libraryMeanings, isEmpty);
    word.libraryMeanings.add(const LibraryMeaning(packId: 'p', targetLanguage: 'vi', text: 'bình an'));
    final copy = word.copyWith();
    copy.libraryMeanings.clear();
    expect(word.libraryMeanings.length, 1);
    final roundTrip = WordEntry.fromJson(jsonDecode(jsonEncode(word.toJson())) as Map<String, dynamic>);
    expect(roundTrip.libraryMeanings.single.text, 'bình an');
    expect(roundTrip.meaning, 'personal');
  });
}
