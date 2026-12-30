// THƯ-52 (TIPI-TAP-WORDLIST-001) — nghiệm thu HÀNH VI cho "chạm tra từ rồi
// lưu thật vào Wordlist", chạy trong job CI đang có (`flutter test
// test/vocabulary/`), không cần sửa workflow.
//
// Bốn nhóm bằng chứng:
//   1. Neo nguồn + ngữ cảnh mang đúng NGÔN NGỮ của khối đã chạm (Pāḷi ↔ bản
//      dịch) và cùng offset không đè lên nhau.
//   2. Lưu mới / lưu trùng / không có từ để lưu — từ tìm lại được trong kho
//      chung (Wordlist), nghĩa người dùng đã nhập không bị ghi đè.
//   3. Sheet hành động: chưa có nguồn thì NÓI RÕ và vẫn cho lưu; có nguồn thì
//      mời tra đúng nguồn; lưu chỉ xảy ra khi người dùng chạm.
//   4. Khối chữ: chạm một từ báo vị trí; chọn cụm vẫn báo selection như cũ và
//      cú chạm để dọn chọn không mở sheet tra từ.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_lookup_target.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_worklist_service.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_selectable_text.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_word_lookup_sheet.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _notice =
    'Chưa có từ điển cho ngôn ngữ này trên máy. Bạn vẫn có thể lưu từ vào Worklist.';

const _book = TipitakaBook(
  id: 1,
  collectionId: 1,
  code: 'DN',
  namePali: 'Dīgha Nikāya',
  nameEn: 'Long Discourses',
  nameVi: 'Trường Bộ Kinh',
  orderIndex: 0,
);

const _paliText = 'Evaṁ me sutaṁ: dhammaṁ deseti.';
const _viText = 'Tôi nghe như vầy: Ngài thuyết pháp.';

const _segment = TipitakaSegment(
  id: 7,
  bookId: 1,
  reference: 'DN 1.1',
  paragraphNo: 3,
  paliText: _paliText,
  translationVi: _viText,
  orderIndex: 0,
);

TipitakaWorklistService _service() => TipitakaWorklistService(
      sourceIdentityLoader: () async => 'tipitaka:test-db',
    );

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late VocabularyProvider provider;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('in4up_tipi_tap_');
    Hive.init(tempDir.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    // Không để bước lưu từ tự chạy resolve IPA (mạng/plugin) trong test.
    await settings.put('ipa_save_source', 'off');
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    provider = VocabularyProvider();
    await provider.loadData();
  });

  tearDown(() async {
    await provider.clearAllData();
  });

  group('neo nguồn + ngữ cảnh giữ đúng ngôn ngữ', () {
    test('Pāḷi: ngôn ngữ `pi`, trích dẫn và vị trí đúng đoạn đã chạm', () async {
      final target =
          tipitakaTapTargetAt(_paliText, _paliText.indexOf('dhammaṁ') + 2)!;
      final result = await _service().saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: target.word,
        startOffset: target.start,
        endOffset: target.end,
        selectionLanguage: 'pi',
        sourceText: _paliText,
      );

      expect(result.language, 'pi');
      expect(result.wasExisting, isFalse);

      final entry = provider.findByWord('dhammaṁ')!;
      expect(entry.language, 'pi');
      final context = entry.contexts.single;
      expect(context.sourceType, 'tipitaka');
      expect(context.anchorText, 'dhammaṁ');
      expect(context.textStartOffset, target.start);
      expect(context.textEndOffset, target.end);
      expect(context.surroundingText, _paliText,
          reason: 'ngữ cảnh phải là câu người học đã gặp');
      expect(context.pageOrPosition, 'paragraph 3');
      expect(context.sourceName, contains('DN 1.1'));

      final anchor = entry.tipitakaAnchors.single;
      expect(anchor.language, 'pi');
      expect(anchor.segmentId, 7);
      expect(anchor.startOffset, target.start);
      expect(entry.tipitakaContexts.single.selectionLanguage, 'pi');
    });

    test('bản dịch: ngôn ngữ là `vi`, ngữ cảnh là câu BẢN DỊCH (không phải Pāḷi)',
        () async {
      final start = _viText.indexOf('thuyết pháp');
      await _service().saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: 'thuyết pháp',
        startOffset: start,
        endOffset: start + 'thuyết pháp'.length,
        selectionLanguage: 'vi',
        sourceText: _viText,
      );

      final entry = provider.findByWord('thuyết pháp')!;
      expect(entry.language, 'vi');
      final context = entry.contexts.single;
      expect(context.surroundingText, _viText);
      expect(entry.tipitakaAnchors.single.language, 'vi');
      expect(entry.tipitakaContexts.single.selectionLanguage, 'vi');
    });

    test('Pāḷi và bản dịch ở CÙNG offset không ghi đè neo của nhau', () async {
      final service = _service();
      await service.saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: 'Evaṁ',
        startOffset: 0,
        endOffset: 4,
        selectionLanguage: 'pi',
        sourceText: _paliText,
      );
      await service.saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: _viText.substring(0, 4),
        startOffset: 0,
        endOffset: 4,
        selectionLanguage: 'vi',
        sourceText: _viText,
      );

      final paliAnchor = provider.findByWord('Evaṁ')!.tipitakaAnchors.single;
      final viAnchor = provider
          .findByWord(_viText.substring(0, 4))!
          .tipitakaAnchors
          .single;
      expect(paliAnchor.stableKey, 'tipitaka:1:7:0:4',
          reason: 'khoá Pāḷi phải giữ đúng dạng cũ để dữ liệu đã lưu không nhân đôi');
      expect(viAnchor.stableKey, 'tipitaka:1:7:0:4:vi');
      expect(paliAnchor.stableKey, isNot(viAnchor.stableKey));
    });
  });

  group('lưu vào Wordlist — có thật, tìm lại được, không phá dữ liệu cũ', () {
    test('lưu trùng: hợp nhất ngữ cảnh, KHÔNG ghi đè nghĩa đã nhập', () async {
      final service = _service();
      final first = await service.saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: 'dhammaṁ',
        startOffset: 15,
        endOffset: 22,
        selectionLanguage: 'pi',
        sourceText: _paliText,
      );
      provider.updateWord(first.wordId, meaning: 'giáo pháp');

      final target =
          tipitakaTapTargetAt(_paliText, _paliText.indexOf('dhammaṁ') + 2)!;
      final second = await service.saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: 'dhammaṁ',
        startOffset: target.start,
        endOffset: target.end,
        selectionLanguage: 'pi',
        sourceText: _paliText,
      );

      expect(second.wasExisting, isTrue);
      final entry = provider.findByWord('dhammaṁ')!;
      expect(entry.meaning, 'giáo pháp', reason: 'nghĩa người dùng nhập là bất khả xâm phạm');
      expect(entry.tipitakaAnchors.length, 1, reason: 'cùng một chỗ ⇒ một neo');
      expect(entry.contexts.length, 1);
      expect(provider.total, 1, reason: 'không được sinh entry trùng');
    });

    test('không có từ để lưu ⇒ ném lỗi, KHÔNG ghi gì (huỷ là huỷ)', () async {
      await expectLater(
        _service().saveSelection(
          vocabulary: provider,
          book: _book,
          segment: _segment,
          selectedText: '   ',
          startOffset: 0,
          endOffset: 3,
          selectionLanguage: 'pi',
        ),
        throwsArgumentError,
      );
      expect(provider.total, 0);
    });

    test('từ đã lưu từ nguồn khác (Đọc/PDF) vẫn tra ra và được bổ sung ngữ cảnh',
        () async {
      final seeded = provider.addWithAutoClassify(
        text: 'dhammaṁ',
        language: 'pi',
        meaning: 'pháp',
      );
      final result = await _service().saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: 'dhammaṁ',
        startOffset: 15,
        endOffset: 22,
        selectionLanguage: 'pi',
        sourceText: _paliText,
      );
      expect(result.wasExisting, isTrue);
      expect(result.wordId, seeded.id);
      expect(provider.findByWord('dhammaṁ')!.contexts.single.sourceType,
          'tipitaka');
      expect(provider.findByWord('dhammaṁ')!.meaning, 'pháp');
    });
  });

  group('sheet hành động — nguồn nói thật, lưu do người dùng chủ động', () {
    testWidgets('chưa có nguồn: nói rõ + vẫn cho lưu, không mời tra', (tester) async {
      final actions = <TipitakaWordAction>[];
      await tester.pumpWidget(_host(TipitakaWordLookupSheet(
        word: 'dhammaṁ',
        languageLabel: 'Tiếng Việt',
        citation: 'DN 1.1',
        source: TipitakaLookupSource.none,
        onAction: actions.add,
      )));

      expect(find.text('dhammaṁ'), findsWidgets);
      expect(find.byIcon(Icons.search), findsNothing);
      expect(find.text(AppUITranslations.translate(_notice, 'en')),
          findsOneWidget);
      expect(actions, isEmpty, reason: 'mở sheet KHÔNG được tự lưu');

      await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
      await tester.pump();
      expect(actions, [TipitakaWordAction.save]);
    });

    testWidgets('Pāḷi có DPD: hiện tên nguồn và mời tra DPD', (tester) async {
      final actions = <TipitakaWordAction>[];
      await tester.pumpWidget(_host(TipitakaWordLookupSheet(
        word: 'dhammaṁ',
        languageLabel: 'Pāḷi',
        citation: 'DN 1.1',
        source: TipitakaLookupSource.dpd,
        sourceName: 'DPD · Digital Pāḷi Dictionary',
        onAction: actions.add,
      )));

      expect(find.text('DPD · Digital Pāḷi Dictionary'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();
      expect(actions, [TipitakaWordAction.lookup]);
    });

    testWidgets('cụm không khoảng trắng dùng nhãn "cụm"; đóng thì chỉ đóng',
        (tester) async {
      final actions = <TipitakaWordAction>[];
      await tester.pumpWidget(_host(TipitakaWordLookupSheet(
        word: 'สวัสดี',
        languageLabel: 'ไทย',
        source: TipitakaLookupSource.installedDictionary,
        sourceName: 'Thai–Việt',
        isWholeCluster: true,
        onAction: actions.add,
      )));

      expect(
        find.text(AppUITranslations.translate('Lưu cụm từ vào Worklist', 'en')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(actions, [TipitakaWordAction.dismiss]);
    });
  });

  group('khối chữ: chạm tra từ không phá chọn cụm', () {
    testWidgets('chạm một điểm ⇒ báo offset hợp lệ để cắt từ', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(_host(SizedBox(
        width: 320,
        child: TipitakaSelectableText(
          text: _paliText,
          style: const TextStyle(fontSize: 16),
          onWordTap: taps.add,
          onRangeSelected: (_) {},
        ),
      )));

      await tester.tap(find.byType(SelectableText));
      await tester.pump();

      expect(taps, isNotEmpty, reason: 'chạm phải báo vị trí, nếu không "chạm tra từ" câm');
      final offset = taps.single;
      expect(offset, inInclusiveRange(0, _paliText.length));
      final target = tipitakaTapTargetAt(_paliText, offset)!;
      expect(_paliText.substring(target.start, target.end), target.word);
    });

    testWidgets('sau khi chọn cụm, cú chạm kế chỉ để dọn chọn', (tester) async {
      final taps = <int>[];
      final ranges = <TextSelection>[];
      await tester.pumpWidget(_host(SizedBox(
        width: 320,
        child: TipitakaSelectableText(
          text: _paliText,
          style: const TextStyle(fontSize: 16),
          onWordTap: taps.add,
          onRangeSelected: ranges.add,
        ),
      )));

      final selectable =
          tester.widget<SelectableText>(find.byType(SelectableText));
      selectable.onSelectionChanged!(
        TextSelection(baseOffset: 0, extentOffset: 4),
        SelectionChangedCause.drag,
      );
      expect(ranges.length, 1, reason: 'chọn cụm vẫn phải báo như hành vi cũ');
      expect(taps, isEmpty);

      selectable.onSelectionChanged!(
        TextSelection.collapsed(offset: 3),
        SelectionChangedCause.tap,
      );
      expect(taps, isEmpty, reason: 'cú chạm dọn chọn không được mở sheet');

      selectable.onSelectionChanged!(
        TextSelection.collapsed(offset: 3),
        SelectionChangedCause.tap,
      );
      expect(taps, [3]);
    });
  });
}
