// DICT-001 §8 — Integration: import .mdx → lookup → auto-fill meaning,
// và Acceptance Test #4 (xóa), #5 (đa từ điển), #6 (file hỏng → lỗi rõ).
//
// Chạy SQLite qua sqflite_common_ffi; thư mục documents ghi đè bằng
// DictionaryService.documentsDirectoryOverride (test seam).

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_entry.dart';
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/services/dictionary_service.dart';
import 'package:in4up/features/dictionary/services/dict_device_channel.dart';
import 'package:in4up/features/dictionary/services/dict_db_service.dart';
import 'package:in4up/features/dictionary/services/dict_bubble_lookup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'mdx_test_builder.dart';

void main() {
  late Directory tempDir;
  late Directory docsDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('in4up-dict-import-');
    docsDir = Directory('${tempDir.path}/docs');
    await docsDir.create(recursive: true);
    DictionaryService.documentsDirectoryOverride = docsDir;
    DictionaryService.resetForTest();
  });

  tearDown(() async {
    await DictDbService.closeAllReaders();
    DictionaryService.resetForTest();
    DictionaryService.documentsDirectoryOverride = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> writeMdx(String name, Map<String, String> entries) async {
    return MdxTestBuilder(entries: entries)
        .writeToFile('${tempDir.path}/$name');
  }

  test('AT #1: import .mdx → danh sách có từ điển + entryCount > 0', () async {
    final mdx = await writeMdx('en_vi_a.mdx', {
      'hello': '<b>hello</b> — xin chào',
      'world': 'thế giới',
      'book': 'quyển sách',
    });

    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx],
      rootPath: '',
      mode: DictStorageMode.linked,
    );

    expect(outcome.isSuccess, isTrue, reason: 'Import phải thành công');
    expect(outcome.imported, hasLength(1));
    final dict = outcome.imported.first;
    expect(dict.entryCount, 3);
    expect(dict.name, 'Test Dictionary');
    expect(dict.sourceLang, 'en');
    expect(dict.targetLang, 'vi');
    expect(File(dict.dbPath).existsSync(), isTrue);
  });

  test('AT #2 + #3: lookup trả nghĩa; meaning auto-fill lấy từ kết quả đầu',
      () async {
    final mdx = await writeMdx('en_vi_b.mdx', {
      'hello': 'xin chào — lời chào',
    });
    await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx],
      rootPath: '',
      mode: DictStorageMode.linked,
    );

    final entries = await DictionaryService.instance.lookup('hello');
    expect(entries, isNotEmpty);
    // WordActionsSheet auto-fill: bestMeaning = entries.first.plainDefinition
    final bestMeaning = entries.first.plainDefinition;
    expect(bestMeaning, contains('xin chào'));

    // Lookup không phân biệt hoa/thường (§4).
    expect(await DictionaryService.instance.lookup('HELLO'), isNotEmpty);
  });

  test('AT #5: import nhiều từ điển → lookup gộp kết quả từ tất cả', () async {
    final a = await writeMdx('en_vi_c.mdx', {
      'hello': 'từ điển C — xin chào',
      'only_c': 'chỉ có ở C',
    });
    final b = await writeMdx('en_vi_d.mdx', {
      'hello': 'từ điển D — hello',
      'only_d': 'chỉ có ở D',
    });
    await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [a],
      rootPath: '',
      mode: DictStorageMode.linked,
    );
    await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [b],
      rootPath: '',
      mode: DictStorageMode.linked,
    );

    expect(DictionaryService.instance.dictionaries, hasLength(2));

    final hello = await DictionaryService.instance.lookup('hello');
    expect(hello, hasLength(2));
    expect(hello.map((e) => e.definition).toSet(),
        containsAll(['từ điển C — xin chào', 'từ điển D — hello']));

    expect(await DictionaryService.instance.lookup('only_c'), hasLength(1));
    expect(await DictionaryService.instance.lookup('only_d'), hasLength(1));
  });

  test('AT #4: xóa từ điển → lookup không còn trả kết quả từ dict đó',
      () async {
    final mdx = await writeMdx('en_vi_e.mdx', {'hello': 'nghĩa E'});
    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx],
      rootPath: '',
      mode: DictStorageMode.linked,
    );
    final dictId = outcome.imported.first.id;
    expect(await DictionaryService.instance.lookup('hello'), hasLength(1));

    await DictionaryService.instance.deleteDict(dictId);

    expect(DictionaryService.instance.dictionaries, isEmpty);
    expect(await DictionaryService.instance.lookup('hello'), isEmpty);
    // Index SQLite đã xoá khỏi storage.
    expect(File(outcome.imported.first.dbPath).existsSync(), isFalse);
  });

  test('toggle tắt từ điển → không tham gia lookup; bật lại → có lại',
      () async {
    final mdx = await writeMdx('en_vi_f.mdx', {'hello': 'nghĩa F'});
    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx],
      rootPath: '',
      mode: DictStorageMode.linked,
    );
    final dictId = outcome.imported.first.id;

    await DictionaryService.instance.toggleDict(dictId, false);
    expect(await DictionaryService.instance.lookup('hello'), isEmpty);

    await DictionaryService.instance.toggleDict(dictId, true);
    expect(await DictionaryService.instance.lookup('hello'), hasLength(1));
  });

  test('AT #6: file .mdx hỏng → lỗi rõ trong outcome, không crash', () async {
    final broken = File('${tempDir.path}/broken.mdx');
    broken.writeAsBytesSync(List.generate(128, (i) => i));

    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [broken.path],
      rootPath: '',
      mode: DictStorageMode.linked,
    );

    expect(outcome.isSuccess, isFalse);
    expect(outcome.error, isNotNull);
    // Lỗi phải nêu lý do cụ thể (tên set + lý do parse).
    // suggestedName bỏ đuôi file → error chứa 'broken' (không có .mdx).
    expect(outcome.error, contains('broken'));
    expect(outcome.error, contains('định dạng'));
  });

  test('manifest persisted — khởi động lại vẫn còn từ điển', () async {
    final mdx = await writeMdx('en_vi_g.mdx', {'hello': 'nghĩa G'});
    await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx],
      rootPath: '',
      mode: DictStorageMode.linked,
    );

    // Giả lập khởi động lại: reset singleton (manifest vẫn ở docs dir).
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();

    expect(DictionaryService.instance.dictionaries, hasLength(1));
    expect(await DictionaryService.instance.lookup('hello'), hasLength(1));
    expect(File('${docsDir.path}/dictionaries/manifest.json').existsSync(),
        isTrue);
  });
  for (final mode in [DictStorageMode.linked, DictStorageMode.imported]) {
    test('MDD bundle lookup and manifest persistence: ${mode.name}', () async {
      final mdx = await writeMdx('media.mdx', {'hello': 'hello'});
      final two = MdxTestBuilder(mdd: true, utf16: true,
        entries: {'\\b': 'second'}).writeToFile('${tempDir.path}/media.2.mdd');
      final base = MdxTestBuilder(mdd: true, utf16: true,
        entries: {'\\a': 'first'}).writeToFile('${tempDir.path}/media.mdd');
      final ten = MdxTestBuilder(mdd: true, utf16: true,
        entries: {'\\c': 'tenth'}).writeToFile('${tempDir.path}/media.10.mdd');
      final outcome = await DictionaryService.instance.importDictionaryBundle(
        absoluteFilePaths: [mdx, ten, two, base], rootPath: '', mode: mode);
      expect(outcome.isSuccess, isTrue, reason: outcome.error);
      final dict = outcome.imported.single;
      expect(dict.mddPaths, hasLength(3));
      expect(dict.mddPaths!.map((p) => p.split('/').last),
        ['media.mdd', 'media.2.mdd', 'media.10.mdd']);
      if (mode == DictStorageMode.imported) {
        expect(dict.mddPaths!.every((p) => p.startsWith(dict.resourcePath!)), isTrue);
      } else {
        expect(dict.mddPaths, [base, two, ten]);
      }
      expect(await DictionaryService.instance.readMddResource(dict.id, 'b'), 'second'.codeUnits);
      DictionaryService.resetForTest();
      await DictionaryService.instance.ensureInitialized();
      expect(DictionaryService.instance.dictionaries.single.mddPaths, dict.mddPaths);
      expect(await DictionaryService.instance.readMddResource(dict.id, 'c'), 'tenth'.codeUnits);
      expect(await DictionaryService.instance.lookup('hello'), hasLength(1));
    });
  }

  test('resource revision invalidates on reimport, relink and delete', () async {
    final service = DictionaryService.instance;
    final mdx = await writeMdx('images.mdx', {'hello': 'hello'});
    final before = service.resourceRevision.value;
    final outcome = await service.importDictionaryBundle(absoluteFilePaths: [mdx],
      rootPath: '', mode: DictStorageMode.linked);
    expect(service.resourceRevision.value, greaterThan(before));
    final id = outcome.imported.single.id;
    var revision = service.resourceRevision.value;
    await service.toggleDict(id, false);
    expect(service.resourceRevision.value, greaterThan(revision));
    revision = service.resourceRevision.value;
    await service.toggleDict(id, true);
    expect(service.resourceRevision.value, greaterThan(revision));
    revision = service.resourceRevision.value;
    expect(await service.relinkSafSource(id, treeUri: 'content://provider/tree/root',
      sourceWasFolder: true, files: [const DictDeviceFile(uri: 'content://provider/mdx',
        name: 'images.mdx', relativePath: 'images.mdx', sizeBytes: 1, extension: 'mdx')]), isTrue);
    expect(service.resourceRevision.value, greaterThan(revision));
    revision = service.resourceRevision.value;
    await service.deleteDict(id);
    expect(service.resourceRevision.value, greaterThan(revision));
  });

  test('SAF relink replaces selected MDD locations and persists them', () async {
    final mdx = await writeMdx('media.mdx', {'hello': 'hello'});
    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked);
    final id = outcome.imported.single.id;
    DictDeviceFile file(String name, String uri) => DictDeviceFile(
      uri: uri, name: name, relativePath: name, sizeBytes: 1,
      extension: name.endsWith('.mdx') ? 'mdx' : 'mdd');
    final changed = await DictionaryService.instance.relinkSafSource(id,
      treeUri: 'content://provider/tree/root', sourceWasFolder: true,
      files: [file('media.mdx', 'content://provider/mdx'),
        file('media.10.mdd', 'content://provider/ten'),
        file('media.2.mdd', 'content://provider/two')]);
    expect(changed, isTrue);
    expect(DictionaryService.instance.dictionaries.single.mddPaths,
      ['content://provider/two', 'content://provider/ten']);
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries.single.mddPaths,
      ['content://provider/two', 'content://provider/ten']);
    expect(await DictionaryService.instance.lookup('hello'), hasLength(1));
  });

  test('failed optional copy is reported and never registered as a part', () async {
    final mdx = await writeMdx('partial.mdx', {'hello': 'hello'});
    final missing = '${tempDir.path}/partial.1.mdd';
    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx, missing], rootPath: '', mode: DictStorageMode.imported);
    expect(outcome.isSuccess, isTrue, reason: outcome.error);
    expect(outcome.imported.single.mddPaths, isEmpty);
    expect(outcome.imported.single.missingResources, contains('partial.1.mdd'));
    expect(outcome.missingParts, contains('partial.1.mdd'));
    expect(await DictionaryService.instance.lookup('hello'), hasLength(1));
  });

  test('lookup report distinguishes missing, partial DB error, and truncation', () async {
    final a = await writeMdx('report-a.mdx', {'hello': 'original'});
    final b = await writeMdx('report-b.mdx', {'hello': 'other'});
    final first = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [a], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    final second = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [b], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    await DictDbService.insertBatch(first.dbPath, [
      for (var i = 0; i < 10; i++)
        {'headword': 'hello', 'definition': 'extra $i', 'dict_id': first.id},
    ]);
    var report = await DictionaryService.instance.lookupWithReport('hello');
    expect(report.entries, hasLength(11)); // 10 from first, 1 from second
    expect(report.truncatedSources, [first.name]);
    expect(report.failedSources, isEmpty);
    report = await DictionaryService.instance.lookupWithReport('hello', limitPerSource: 20);
    expect(report.entries, hasLength(12));
    expect(report.truncatedSources, isEmpty);
    await expectLater(DictionaryService.instance.lookupWithReport('hello', limitPerSource: 101),
      throwsRangeError);
    report = await DictionaryService.instance.lookupWithReport('absent');
    expect(report.entries, isEmpty);
    expect(report.failedSources, isEmpty);
    expect(report.truncatedSources, isEmpty);

    // A real SQLite schema failure, not a simulated missing word. The cached
    // read-only handle must be closed first (same invalidation production uses
    // before any write), otherwise sqflite returns that handle and DROP fails.
    await DictDbService.closeReader(second.dbPath);
    final db = await openDatabase(second.dbPath);
    await db.execute('DROP TABLE dict_entries');
    await db.close();
    report = await DictionaryService.instance.lookupWithReport('hello');
    expect(report.entries, hasLength(10));
    expect(report.failedSources, [second.name]);
    expect(report.truncatedSources, [first.name]);
    expect((await DictionaryService.instance.lookup('hello')), hasLength(10));
    report = await DictionaryService.instance.lookupWithReport('absent', dictId: second.id);
    expect(report.entries, isEmpty);
    expect(report.failedSources, [second.name]);
  });

  test('missing index survives restart and later manifest writes', () async {
    final mdx = await writeMdx('missing-index.mdx', {'hello': 'meaning'});
    final outcome = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked);
    final dict = outcome.imported.single;
    await DictDbService.deleteDb(dict.dbPath);
    DictionaryService.resetForTest();
    final service = DictionaryService.instance;
    await service.ensureInitialized();
    expect(service.dictionaries.single.id, dict.id);
    final report = await service.lookupWithReport('hello');
    expect(report.entries, isEmpty);
    expect(report.failedSources, [dict.name]);
    await service.toggleDict(dict.id, false); // writes manifest
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries.single.id, dict.id);
    expect(DictionaryService.instance.dictionaries.single.enabled, isFalse);
    expect(File(mdx).existsSync(), isTrue);
  });

  test('failed copy reimport preserves previous bundle, MDD and index', () async {
    final mdx = await writeMdx('stable.mdx', {'hello': 'old definition'});
    final mdd = MdxTestBuilder(mdd: true, utf16: true,
      entries: {'\\p': 'old resource'}).writeToFile('${tempDir.path}/stable.mdd');
    final service = DictionaryService.instance;
    final first = await service.importDictionaryBundle(
      absoluteFilePaths: [mdx, mdd], rootPath: '', mode: DictStorageMode.imported);
    expect(first.isSuccess, isTrue, reason: first.error);
    final old = first.imported.single;
    final oldMdx = File('${old.resourcePath}/stable.mdx');
    expect(oldMdx.existsSync(), isTrue);
    expect(await service.readMddResource(old.id, 'p'), 'old resource'.codeUnits);
    // Same basename but a corrupt replacement; source is deliberately distinct.
    final other = await Directory('${tempDir.path}/other').create();
    final corrupt = File('${other.path}/stable.mdx');
    await corrupt.writeAsBytes(List.filled(128, 0));
    final failed = await service.importDictionaryBundle(
      absoluteFilePaths: [corrupt.path], rootPath: '', mode: DictStorageMode.imported);
    expect(failed.isSuccess, isFalse);
    expect(oldMdx.existsSync(), isTrue);
    expect(service.dictionaries.single.resourcePath, old.resourcePath);
    expect((await service.lookup('hello')).single.definition, 'old definition');
    expect(await service.readMddResource(old.id, 'p'), 'old resource'.codeUnits);
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries.single.resourcePath, old.resourcePath);
    expect((await DictionaryService.instance.lookup('hello')).single.definition, 'old definition');
    expect(await DictionaryService.instance.readMddResource(old.id, 'p'), 'old resource'.codeUnits);
  });

  test('failed selected companion on reimport keeps prior copy intact', () async {
    final mdx = await writeMdx('protected.mdx', {'hello': 'old definition'});
    final mdd = MdxTestBuilder(mdd: true, utf16: true,
      entries: {'\\p': 'old resource'}).writeToFile('${tempDir.path}/protected.mdd');
    final service = DictionaryService.instance;
    final first = await service.importDictionaryBundle(
      absoluteFilePaths: [mdx, mdd], rootPath: '', mode: DictStorageMode.imported);
    final old = first.imported.single;
    final missing = '${tempDir.path}/protected.1.mdd';
    final failed = await service.importDictionaryBundle(
      absoluteFilePaths: [mdx, missing], rootPath: '', mode: DictStorageMode.imported);
    expect(failed.isSuccess, isFalse);
    expect(failed.error, contains('protected.1.mdd'));
    expect(service.dictionaries.single.resourcePath, old.resourcePath);
    expect(await service.readMddResource(old.id, 'p'), 'old resource'.codeUnits);
    expect((await service.lookup('hello')).single.definition, 'old definition');
  });

  test('successful copy reimport does not overwrite or delete previous bundle', () async {
    final mdx = await writeMdx('versioned.mdx', {'hello': 'first'});
    final service = DictionaryService.instance;
    final first = await service.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.imported);
    final old = first.imported.single;
    await writeMdx('versioned.mdx', {'hello': 'second'});
    final second = await service.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.imported);
    expect(second.isSuccess, isTrue, reason: second.error);
    expect(second.imported.single.resourcePath, isNot(old.resourcePath));
    expect(File('${old.resourcePath}/versioned.mdx').existsSync(), isTrue);
    expect((await service.lookup('hello')).single.definition, 'second');
  });

  test('concurrent initialization waits for the same manifest load', () async {
    final mdx = await writeMdx('startup.mdx', {'hello': 'ready'});
    final imported = await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked);
    final id = imported.imported.single.id;
    DictionaryService.resetForTest();
    final gate = Completer<void>();
    final started = Completer<void>();
    var starts = 0;
    DictionaryService.initializationStartedForTest = () async {
      starts++;
      started.complete();
      await gate.future;
    };
    final service = DictionaryService.instance;
    var lookupCompleted = false;
    final loading = service.ensureInitialized();
    await started.future;
    final lookup = service.lookup('hello').then((value) {
      lookupCompleted = true;
      return value;
    });
    final toggle = service.toggleDict(id, false);
    await Future<void>.delayed(Duration.zero);
    expect(lookupCompleted, isFalse);
    expect(starts, 1);
    gate.complete();
    await loading;
    // A lookup can race with disabling, but it must not see an uninitialized
    // list. Verify it separately with the dictionary re-enabled.
    await lookup;
    await toggle;
    expect(service.dictionaries.single.enabled, isFalse);
    await service.toggleDict(id, true);
    expect((await service.lookup('hello')).single.definition, 'ready');
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries.single.enabled, isTrue);
  });

  test('concurrent copy imports and delete execute in submission order', () async {
    final first = await writeMdx('queued.mdx', {'hello': 'first'});
    final other = await Directory('${tempDir.path}/second').create();
    final second = MdxTestBuilder(entries: {'hello': 'second'})
        .writeToFile('${other.path}/queued.mdx');
    final gate = Completer<void>();
    final started = Completer<void>();
    var mutations = 0;
    DictionaryService.mutationStartedForTest = () async {
      if (++mutations == 1) {
        started.complete();
        await gate.future;
      }
    };
    final service = DictionaryService.instance;
    final one = service.importDictionaryBundle(
      absoluteFilePaths: [first], rootPath: '', mode: DictStorageMode.imported);
    await started.future;
    var secondDone = false;
    final two = service.importDictionaryBundle(
      absoluteFilePaths: [second], rootPath: '', mode: DictStorageMode.imported)
        .then((result) { secondDone = true; return result; });
    await Future<void>.delayed(Duration.zero);
    expect(secondDone, isFalse);
    gate.complete();
    final old = (await one).imported.single;
    final newer = (await two).imported.single;
    expect(newer.id, old.id);
    expect(newer.resourcePath, isNot(old.resourcePath));
    expect((await service.lookup('hello')).single.definition, 'second');
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries.single.resourcePath, newer.resourcePath);
    expect((await DictionaryService.instance.lookup('hello')).single.definition, 'second');

    final next = DictionaryService.instance;
    final pause = Completer<void>();
    final entered = Completer<void>();
    var calls = 0;
    DictionaryService.mutationStartedForTest = () async {
      if (++calls == 1) { entered.complete(); await pause.future; }
    };
    final reimport = next.importDictionaryBundle(
      absoluteFilePaths: [first], rootPath: '', mode: DictStorageMode.imported);
    await entered.future;
    final deletion = next.deleteDict(newer.id);
    pause.complete();
    expect((await reimport).isSuccess, isTrue);
    await deletion;
    expect(next.dictionaries, isEmpty);
    DictionaryService.resetForTest();
    await DictionaryService.instance.ensureInitialized();
    expect(DictionaryService.instance.dictionaries, isEmpty);
  });

  test('mutation queue releases after an exception', () async {
    final service = DictionaryService.instance;
    var calls = 0;
    DictionaryService.mutationStartedForTest = () async {
      if (++calls == 1) throw StateError('simulated failure');
    };
    final failed = service.toggleDict('missing', false);
    final checkFailure = expectLater(failed, throwsStateError);
    final next = service.toggleDict('missing', true);
    await checkFailure;
    await next.timeout(const Duration(seconds: 5));
    expect(calls, 2);
  });

  test('bubble lookup reads fresh manifest and never mutates it', () async {
    final first = await writeMdx('bubble.mdx', {'hello': '<b>Hello</b> welcome'});
    final service = DictionaryService.instance;
    final installed = await service.importDictionaryBundle(
      absoluteFilePaths: [first], rootPath: '', mode: DictStorageMode.linked);
    final dict = installed.imported.single;
    final manifest = File('${docsDir.path}/dictionaries/manifest.json');
    final before = await manifest.readAsBytes();
    var result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.manifestError, isFalse);
    expect(result.lines.single, contains('welcome'));
    expect(result.lines.single, isNot(contains('<b>')));
    expect(await manifest.readAsBytes(), before);
    expect((await DictBubbleLookup.lookup('x' * 65, documents: docsDir)).invalidQuery, isTrue);
    await service.toggleDict(dict.id, false);
    result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.noDictionaries, isTrue);
    await service.toggleDict(dict.id, true);
    await DictDbService.deleteDb(dict.dbPath);
    result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.databaseError, isTrue);
    expect(result.noDictionaries, isFalse);
    await manifest.writeAsString('{incomplete');
    result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.manifestError, isTrue);
    expect(await manifest.readAsString(), '{incomplete');
  });

  test('bubble preview marks per-source record limits', () async {
    final mdx = await writeMdx('bubble-many.mdx', {'hello': 'first'});
    final service = DictionaryService.instance;
    final dict = (await service.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    await DictDbService.insertBatch(dict.dbPath, [
      for (var i = 0; i < 5; i++)
        {'headword': 'hello', 'definition': 'additional $i', 'dict_id': dict.id},
    ]);
    final result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.incomplete, isTrue);
    expect(result.lines, hasLength(3));
    expect(result.databaseError, isFalse);
  });

  // THƯ-50 follow-up (phản hồi Hub): hành vi qua ĐƯỜNG THẬT import → manifest
  // → lookupSources → DictBubbleEntry, không chỉ model thuần/source-scan.
  test('bubble entries carry headword, source label and full text; no invented phonetic', () async {
    final mdx = await writeMdx('bubble-structured.mdx', {'hello': '<b>Hello</b> welcome friend'});
    final dict = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    final result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.entries, hasLength(1));
    final entry = result.entries.single;
    expect(entry.headword, 'hello');
    expect(entry.sourceLabel, dict.name);
    expect(entry.phonetic, isNull);
    expect(entry.text, contains('welcome friend'));
    expect(entry.compact, contains('welcome'));
    expect(result.lines, hasLength(1));
  });

  test('bubble entries carry source phonetic and preserve per-entry order and text', () async {
    final mdx = await writeMdx('bubble-phonetic.mdx', {'hello': '<b>Hello</b> welcome friend'});
    final dict = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    await DictDbService.insertBatch(dict.dbPath, [
      {'headword': 'hello', 'definition': 'second sense here', 'phonetic': '/həˈləʊ/', 'dict_id': dict.id},
    ]);
    final result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.entries, hasLength(2));
    // ORDER BY id ASC: hàng import trước, hàng insertBatch sau — không gộp.
    expect(result.entries[0].text, contains('welcome friend'));
    expect(result.entries[0].phonetic, isNull);
    expect(result.entries[1].phonetic, '/həˈləʊ/');
    expect(result.entries[1].text, contains('second sense here'));
    expect(result.entries[1].sourceLabel, dict.name);
    expect(result.lines, hasLength(2));
  });

  test('bubble lookup keeps multiple dictionaries separate, in manifest order', () async {
    final service = DictionaryService.instance;
    final first = await writeMdx('bubble-multi-a.mdx', {'hello': 'welcome friend'});
    final second = await writeMdx('bubble-multi-b.mdx', {'hello': 'bonjour monde'});
    await service.importDictionaryBundle(
      absoluteFilePaths: [first], rootPath: '', mode: DictStorageMode.linked);
    await service.importDictionaryBundle(
      absoluteFilePaths: [second], rootPath: '', mode: DictStorageMode.linked);
    final result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.entries, hasLength(2));
    expect(result.entries[0].text, contains('welcome friend'));
    expect(result.entries[1].text, contains('bonjour monde'));
    expect(result.entries.map((e) => e.text).toSet(), hasLength(2));
    expect(result.databaseError, isFalse);
  });

  test('bubble lookup: not-found and all-disabled yield empty entries, no error flags', () async {
    final mdx = await writeMdx('bubble-empty.mdx', {'hello': 'welcome friend'});
    final dict = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    final missing = await DictBubbleLookup.lookup('zzqqx', documents: docsDir);
    expect(missing.entries, isEmpty);
    expect(missing.lines, isEmpty);
    expect(missing.noDictionaries, isFalse);
    expect(missing.manifestError, isFalse);
    await DictionaryService.instance.toggleDict(dict.id, false);
    final disabled = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(disabled.noDictionaries, isTrue);
    expect(disabled.entries, isEmpty);
    expect(disabled.lines, isEmpty);
  });

  test('bubble lookup truncates a very long definition and flags incomplete', () async {
    final mdx = await writeMdx('bubble-long.mdx', {'hello': 'welcome friend'});
    final dict = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    // Distinct words: a repeated single token is (rightly) treated as junk
    // by the cleaner, so use real varying text longer than the 480-rune cap.
    final longDefinition = [for (var i = 0; i < 200; i++) 'word$i'].join(' ');
    await DictDbService.insertBatch(dict.dbPath, [
      {'headword': 'hello', 'definition': longDefinition, 'dict_id': dict.id},
    ]);
    final result = await DictBubbleLookup.lookup('hello', documents: docsDir);
    expect(result.entries, hasLength(2));
    expect(result.incomplete, isTrue);
    // The 480-rune cut may land on a space, which fromEntry trims (479).
    expect(
      result.entries.any((e) =>
          e.text.runes.length >= DictBubbleLookup.maxLineRunes - 1 &&
          e.text.runes.length <= DictBubbleLookup.maxLineRunes),
      isTrue,
    );
  });

  group('DictBubbleEntry.fromEntry (pure snapshot rules)', () {
    DictEntry makeEntry({String headword = 'hello', String definition = 'a greeting', String? phonetic}) =>
        DictEntry(headword: headword, definition: definition, phonetic: phonetic, dictId: 'd1');

    test('explicit phonetic is trimmed; headword bounded; no phonetic invented', () {
      final withPhonetic = DictBubbleEntry.fromEntry(
        makeEntry(headword: 'w' * 200, phonetic: '  /həˈləʊ/  '), 'Src', fullText: 'a greeting');
      expect(withPhonetic, isNotNull);
      expect(withPhonetic!.phonetic, '/həˈləʊ/');
      expect(withPhonetic.headword.runes.length, 120);
      final without = DictBubbleEntry.fromEntry(makeEntry(), 'Src', fullText: 'a greeting');
      expect(without, isNotNull);
      expect(without!.phonetic, isNull);
      expect(without.compact, contains('a greeting'));
    });

    test('compact falls back to full text; null when both are empty', () {
      final fallback = DictBubbleEntry.fromEntry(
        makeEntry(definition: ''), 'Src', fullText: 'fallback text');
      expect(fallback!.compact, 'fallback text');
      expect(DictBubbleEntry.fromEntry(makeEntry(definition: ''), 'Src', fullText: '   '), isNull);
    });

    test('result toMap serializes entries for the worker channel', () {
      final snap = DictBubbleEntry.fromEntry(
        makeEntry(phonetic: '/x/'), 'Src', fullText: 'a greeting')!;
      final map = DictBubbleResult(lines: const ['Src: a greeting'], entries: [snap]).toMap();
      expect(map['lines'], ['Src: a greeting']);
      final entries = map['entries'] as List<Object?>;
      final first = entries.single as Map<String, Object?>;
      expect(first['headword'], 'hello');
      expect(first['phonetic'], '/x/');
      expect(first['source'], 'Src');
      expect(first['text'], 'a greeting');
    });
  });

  test('index-only phrase detection uses enabled dictionary without loading definitions', () async {
    final mdx = await writeMdx('vietnamese-phrases.mdx', {
      'hội thoại': 'conversation',
      'đối thoại': 'dialogue',
      'thoại': 'speech',
    });
    final dict = (await DictionaryService.instance.importDictionaryBundle(
      absoluteFilePaths: [mdx], rootPath: '', mode: DictStorageMode.linked)).imported.single;
    expect(await DictDbService.containsHeadword(dict.dbPath, 'hội thoại'), isTrue);
    expect(await DictDbService.containsHeadword(dict.dbPath, 'hội'), isFalse);
    expect(await DictDbService.containsHeadword(dict.dbPath, 'đối thoại'), isTrue);
    expect(await DictDbService.containsHeadword(dict.dbPath, 'Đối thoại'), isFalse);
    final report = await DictionaryService.instance.lookupWithReport('hội thoại');
    expect(report.entries.single.definition, contains('conversation'));
  });

}
