// THƯ-52 (TIPI-TAP-WORDLIST-001) — phản hồi HUB trên PR #415, điểm 2:
//
//   `_openWordLookup` gọi `openDictionarySelection(..., source: 'tipitaka')`
//   KHÔNG truyền ngôn ngữ/bộ, nên màn Từ điển tra trong MỌI bộ đang bật: chạm
//   một từ tiếng Việt trong bản dịch vẫn có thể ra mục của bộ Anh–Việt/Pháp–Việt
//   — đọc nghĩa của một từ khác ngôn ngữ.
//
// Tệp này khoá ba tầng bằng chứng:
//   1. Hàm lọc THUẦN (`dict_language_filter.dart`): khai báo `sourceLang` nào
//      phục vụ ngôn ngữ nào (`VI` ≡ `vi-VN` ≡ `vi`, `pi` ≡ `pli`), bộ không
//      khai ngôn ngữ bị loại, `null` giữ nguyên hành vi cũ.
//   2. TÍCH HỢP THẬT với SQLite (`sqflite_common_ffi` + import .mdx thật):
//      hai bộ cùng chứa một headword, bộ SAI ngôn ngữ chứa "mồi"; tra có lọc
//      thì không bao giờ ra mồi, tra không lọc thì ra (chứng minh mồi có thật,
//      tức lọc mới là thứ cứu kết quả). Kèm `dictIds` của service: danh sách
//      rỗng ⇒ không kết quả, KHÔNG âm thầm mở rộng ra mọi bộ.
//   3. Màn Từ điển THẬT: mở từ reader với `initialLanguage` thì chỉ hiện/chỉ
//      tra bộ phù hợp ngôn ngữ; không có `initialLanguage` thì giữ nguyên hành
//      vi cũ (mọi bộ đang bật).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_entry.dart';
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/services/dict_db_service.dart';
import 'package:in4up/features/dictionary/services/dict_language_filter.dart';
import 'package:in4up/features/dictionary/services/dictionary_service.dart';
import 'package:in4up/features/dictionary/widgets/dictionary_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../dictionary/mdx_test_builder.dart';

DictInfo _dict(
  String id,
  String name, {
  String? sourceLang,
  String? targetLang,
  bool enabled = true,
}) =>
    DictInfo(
      id: id,
      name: name,
      sourceLang: sourceLang,
      targetLang: targetLang,
      entryCount: 1,
      dbPath: '/tmp/$id.sqlite',
      enabled: enabled,
      importedAt: DateTime(2026),
    );

DictEntry _entry(String word, String definition, String dictId) => DictEntry(
      headword: word,
      definition: definition,
      dictId: dictId,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lọc bộ theo ngôn ngữ — hàm thuần', () {
    test('mã ngôn ngữ so sánh được: VI ≡ vi-VN ≡ vi, pi ≡ pli', () {
      expect(dictLanguageBase('VI'), 'vi');
      expect(dictLanguageBase('vi-VN'), 'vi');
      expect(dictLanguageBase('vi_VN'), 'vi');
      expect(dictLanguageBase('  Pi '), 'pi');
      expect(dictLanguageBase(''), isNull);
      expect(dictLanguageBase(null), isNull);
      expect(dictLanguageBase('und'), isNull,
          reason: 'không xác định thì không được coi là khớp');
    });

    test('chỉ bộ khai ĐÚNG ngôn ngữ nguồn mới phục vụ từ đó', () {
      final vi = _dict('vi', 'Việt–Việt', sourceLang: 'VI', targetLang: 'VI');
      final en = _dict('en', 'Anh–Việt', sourceLang: 'EN', targetLang: 'VI');
      final unknown = _dict('x', 'Bộ không rõ ngôn ngữ');
      final pali = _dict('pi', 'Pāḷi–Việt', sourceLang: 'PI', targetLang: 'VI');

      expect(dictServesLanguage(vi, 'vi'), isTrue);
      expect(dictServesLanguage(vi, 'vi-VN'), isTrue);
      expect(dictServesLanguage(en, 'vi'), isFalse,
          reason: 'bộ Anh–Việt KHÔNG phục vụ từ tiếng Việt');
      expect(dictServesLanguage(en, 'en'), isTrue);
      expect(dictServesLanguage(unknown, 'vi'), isFalse,
          reason: 'không khai ngôn ngữ ⇒ không dám nhận');
      expect(dictServesLanguage(pali, 'pi'), isTrue);
      expect(dictServesLanguage(pali, 'pli'), isTrue,
          reason: 'Pāḷi có hai mã tuỳ nguồn khai');
      expect(dictServesLanguage(pali, 'vi'), isFalse);
    });

    test('danh sách nguồn: đúng ngôn ngữ, giữ thứ tự, bỏ bộ đã tắt', () {
      final dicts = [
        _dict('vi1', 'Việt–Việt', sourceLang: 'VI'),
        _dict('en1', 'Anh–Việt', sourceLang: 'EN'),
        _dict('vi2', 'Từ điển tiếng Việt', sourceLang: 'vi-VN'),
        _dict('vi3', 'Bộ đã tắt', sourceLang: 'VI', enabled: false),
      ];
      expect(
        dictionarySourcesForLanguage(dicts, 'vi').map((d) => d.id).toList(),
        ['vi1', 'vi2'],
        reason: 'nhiều bộ phù hợp đều được giữ, theo đúng thứ tự người dùng xếp',
      );
      expect(
        dictionarySourcesForLanguage(dicts, null).map((d) => d.id).toList(),
        ['vi1', 'en1', 'vi2'],
        reason: 'không khai ngôn ngữ ⇒ hành vi cũ (mọi bộ đang bật)',
      );
      expect(dictionarySourcesForLanguage(dicts, '').map((d) => d.id).toList(),
          ['vi1', 'en1', 'vi2']);
      expect(dictionarySourcesForLanguage(dicts, 'th'), isEmpty);
    });
  });

  group('tích hợp THẬT với SQLite — không tra nhầm bộ ngôn ngữ khác', () {
    late Directory tempDir;
    late Directory docsDir;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('in4up-dict-lang-');
      docsDir = Directory('${tempDir.path}/docs');
      await docsDir.create(recursive: true);
      DictionaryService.documentsDirectoryOverride = docsDir;
      DictionaryService.resetForTest();
    });

    tearDown(() async {
      await DictDbService.closeAllReaders();
      DictionaryService.resetForTest();
      DictionaryService.documentsDirectoryOverride = null;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    Future<DictInfo> importMdx(
      String fileName,
      Map<String, String> entries,
    ) async {
      final path = MdxTestBuilder(entries: entries)
          .writeToFile('${tempDir.path}/$fileName');
      final outcome = await DictionaryService.instance.importDictionaryBundle(
        absoluteFilePaths: [path],
        rootPath: '',
        mode: DictStorageMode.linked,
      );
      expect(outcome.isSuccess, isTrue, reason: 'import phải thành công');
      return outcome.imported.single;
    }

    test('từ tiếng Việt: bộ Anh–Việt có mồi cùng chữ nhưng KHÔNG được trả về',
        () async {
      // Bộ đúng ngôn ngữ: Việt–Việt (`Viet-Viet…` ⇒ sourceLang VI).
      final viDict = await importMdx('Viet-Viet_a.mdx', {
        'nhà': 'ngôi nhà, chỗ ở của con người',
        'cây': 'thực vật có thân gỗ',
      });
      // Bộ SAI ngôn ngữ (Anh–Việt) nhưng tình cờ có cùng headword — mồi.
      final enDict = await importMdx('Anh-Viet_b.mdx', {
        'house': 'nhà, căn nhà',
        'nhà': 'MỒI SAI NGÔN NGỮ — mục này không được hiện khi tra từ Việt',
      });
      expect(viDict.sourceLang, 'VI');
      expect(enDict.sourceLang, 'EN');

      final enabled = DictionaryService.instance.enabledDictionaries;
      expect(enabled, hasLength(2));

      final sources = dictionarySourcesForLanguage(enabled, 'vi');
      expect(sources.map((d) => d.id).toList(), [viDict.id],
          reason: 'chỉ bộ Việt–Việt phục vụ từ tiếng Việt');

      final filtered = await DictionaryService.lookupSources('nhà', sources);
      expect(filtered.entries, hasLength(1));
      expect(filtered.entries.single.definition, contains('ngôi nhà'));
      expect(filtered.entries.single.definition, isNot(contains('MỒI')),
          reason: 'không được trả mục của bộ ngôn ngữ khác');

      // Chứng minh mồi CÓ THẬT: tra không lọc mới thấy nó.
      final unfiltered =
          await DictionaryService.lookupSources('nhà', enabled);
      expect(unfiltered.entries.length, greaterThan(1),
          reason: 'nếu không có mồi thì test này không chứng minh được gì');

      // Cùng đường đó qua `lookupWithReport(dictIds:)`.
      final report = await DictionaryService.instance
          .lookupWithReport('nhà', dictIds: [viDict.id]);
      expect(report.entries, hasLength(1));
      expect(report.entries.single.definition, contains('ngôi nhà'));
    });

    test('danh sách nguồn rỗng ⇒ KHÔNG kết quả, không mở rộng ra mọi bộ',
        () async {
      await importMdx('Viet-Viet_a.mdx', {'nhà': 'ngôi nhà'});
      final report =
          await DictionaryService.instance.lookupWithReport('nhà', dictIds: []);
      expect(report.entries, isEmpty,
          reason: 'lọc còn 0 bộ thì phải nói "không có", không tra bừa');
    });

    test('từ tiếng Anh dùng bộ Anh–Việt, không dùng bộ Việt–Việt', () async {
      final viDict = await importMdx('Viet-Viet_a.mdx', {
        'house': 'MỒI — mục tiếng Việt không được dùng cho từ tiếng Anh',
      });
      final enDict = await importMdx('Anh-Viet_b.mdx', {
        'house': 'nhà, căn nhà',
      });
      final sources = dictionarySourcesForLanguage(
        DictionaryService.instance.enabledDictionaries,
        'en',
      );
      expect(sources.map((d) => d.id).toList(), [enDict.id]);
      expect(sources.map((d) => d.id), isNot(contains(viDict.id)));
      final report = await DictionaryService.lookupSources('house', sources);
      expect(report.entries.single.definition, contains('căn nhà'));
    });
  });

  group('màn Từ điển thật — lọc theo ngôn ngữ của từ vừa chạm', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('mở với initialLanguage: chỉ bộ phù hợp được hiện và được tra',
        (tester) async {
      final vi = _dict('vi1', 'Việt–Việt', sourceLang: 'VI', targetLang: 'VI');
      final en = _dict('en1', 'Anh–Việt', sourceLang: 'EN', targetLang: 'VI');
      List<DictInfo>? searched;

      await tester.pumpWidget(MaterialApp(
        home: DictionaryScreen(
          initialQuery: 'nhà',
          initialLanguage: 'vi',
          loadDictionariesForTest: () async => [vi, en],
          lookupSourcesForTest: (word, sources, limit) async {
            searched = sources;
            return DictLookupReport(
              entries: [_entry(word, 'ngôi nhà, chỗ ở', sources.single.id)],
            );
          },
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(searched, isNotNull,
          reason: 'màn phải thực sự tra khi mở kèm từ cần tra');
      expect(searched!.map((d) => d.id).toList(), ['vi1'],
          reason: 'chỉ bộ Việt–Việt được tra cho từ tiếng Việt');
      expect(searched!.map((d) => d.id), isNot(contains('en1')));

      // Chip lọc cũng chỉ đếm bộ phù hợp — người dùng thấy đúng thực tế.
      expect(find.textContaining('(1)'), findsWidgets);
      expect(find.text('Anh–Việt'), findsNothing);
    });

    testWidgets('không có initialLanguage: giữ nguyên hành vi cũ (mọi bộ)',
        (tester) async {
      final vi = _dict('vi1', 'Việt–Việt', sourceLang: 'VI', targetLang: 'VI');
      final en = _dict('en1', 'Anh–Việt', sourceLang: 'EN', targetLang: 'VI');
      List<DictInfo>? searched;

      await tester.pumpWidget(MaterialApp(
        home: DictionaryScreen(
          initialQuery: 'house',
          loadDictionariesForTest: () async => [vi, en],
          lookupSourcesForTest: (word, sources, limit) async {
            searched = sources;
            return DictLookupReport(entries: [_entry(word, 'nhà', 'en1')]);
          },
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(searched!.map((d) => d.id).toList(), ['vi1', 'en1'],
          reason: 'lối vào không khai ngôn ngữ phải tra như trước đây');
    });

    testWidgets('ngôn ngữ không có bộ nào: nói rõ lý do thay vì "chưa có từ điển"',
        (tester) async {
      final en = _dict('en1', 'Anh–Việt', sourceLang: 'EN', targetLang: 'VI');
      await tester.pumpWidget(MaterialApp(
        home: DictionaryScreen(
          initialLanguage: 'th',
          loadDictionariesForTest: () async => [en],
          lookupSourcesForTest: (word, sources, limit) async {
            throw StateError('không có bộ nào thì không được tra');
          },
        ),
      ));
      await tester.pump();
      await tester.pump();

      // Locale mặc định của test là en ⇒ câu tiếng Anh của pack.
      expect(find.textContaining('No dictionary for this language'), findsWidgets,
          reason: 'phải nói đúng lý do: máy có bộ, nhưng không phải ngôn ngữ này');
    });
  });
}
