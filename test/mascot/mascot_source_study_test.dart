import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/mascot_live_document.dart';
import 'package:in4up/features/mascot/mascot_source_study.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up/models/vocab_context.dart';

void main() {
  final context = VocabContext.fromPdf(
    fileName: 'Book',
    page: 2,
    surroundingText: 'Mindfulness supports concentration.',
    pdfPath: '/book.pdf',
    pageIndexHint: 1,
    textStartOffset: 12,
    textEndOffset: 47,
  );
  final selection = MascotDocumentSelection(
    'Mindfulness supports concentration.',
    context,
  );
  test(
    'local drafts are bounded, deterministic and retain original source evidence',
    () {
      final drafts = buildMascotStudyDrafts(selection);
      expect(drafts.length, 3);
      expect(drafts.map((d) => d.answer).toSet().length, 3);
      expect(
        drafts.map((d) => d.question),
        buildMascotStudyDrafts(selection).map((d) => d.question),
      );
      for (final draft in drafts) {
        expect(selection.text, contains(draft.answer));
        expect(draft.question, contains('＿＿＿'));
        expect(draft.question, isNot(contains(draft.answer)));
        expect(draft.source, same(selection));
        expect(draft.source.context.textStartOffset, 12);
      }
      expect(() => drafts.clear(), throwsUnsupportedError);
    },
  );
  test('empty, numeric and oversized selections do not invent drafts', () {
    for (final text in ['', '12 34 !', 'x' * 20001]) {
      expect(
        buildMascotStudyDrafts(MascotDocumentSelection(text, context)),
        isEmpty,
      );
    }
  });
  test('Unicode source words remain intact and repeated terms are unique', () {
    final drafts = buildMascotStudyDrafts(
      MascotDocumentSelection(
        'Chánh niệm chánh niệm concentration concentration.',
        context,
      ),
    );
    expect(
      drafts.map((d) => d.answer.toLowerCase()).toSet().length,
      drafts.length,
    );
    expect(drafts.any((d) => d.answer == 'Chánh'), isTrue);
  });
  test('citation is bounded source data, not generated model output', () {
    final citation = MascotSourceCitation.fromSelection('Trang chủ', selection);
    expect(citation.title, 'Trang chủ');
    expect(citation.context, same(context));
    expect(selection.text, contains(citation.excerpt));
    expect(citation.excerpt.length, lessThanOrEqualTo(200));
  });
  test(
    'host reveal requires the exact captured source, source lifetime and callback result',
    () async {
      var alive = true;
      var calls = 0;
      final host = MascotLiveDocument(
        path: '/book.pdf',
        title: 'Book',
        selection: selection,
        isSourceAlive: () => alive,
        pageCount: () => 3,
        currentPage: () => 0,
        goToPage: (_, current) async => true,
        translate: (_, current) async => null,
        ocr: (_, current) async => null,
        save: (_, current) async => null,
        revealSource: (source, current) async {
          calls++;
          expect(source, same(selection));
          return true;
        },
      );
      expect(
        await host.reveal(
          MascotDocumentSelection(selection.text, context),
          isCurrent: () => true,
        ),
        isFalse,
      );
      expect(await host.reveal(selection, isCurrent: () => true), isTrue);
      alive = false;
      expect(await host.reveal(selection, isCurrent: () => true), isFalse);
      expect(calls, 1);
      host.dispose();
    },
  );
  test(
    'save needs source membership and positive acceptance; no forged vocabulary',
    () async {
      var writes = 0;
      final host = MascotLiveDocument(
        path: '/book.pdf',
        title: 'Book',
        selection: selection,
        isSourceAlive: () => true,
        pageCount: () => 3,
        currentPage: () => 0,
        goToPage: (_, current) async => true,
        translate: (_, current) async => null,
        ocr: (_, current) async => null,
        save: (source, current) async {
          expect(source.context, same(context));
          expect(source.text, 'Mindfulness');
          writes++;
          return 1;
        },
      );
      expect(
        await host.saveReviewedWord('invented', isCurrent: () => true),
        MascotActionStatus.unsupported,
      );
      expect(writes, 0);
      expect(
        await host.saveReviewedWord('Mindfulness', isCurrent: () => false),
        MascotActionStatus.cancelled,
      );
      expect(
        await host.saveReviewedWord('Mindfulness', isCurrent: () => true),
        MascotActionStatus.completed,
      );
      expect(writes, 1);
      host.dispose();
    },
  );
  test('late reveal cannot succeed after disposal', () async {
    final pending = Completer<bool>();
    final host = MascotLiveDocument(
      path: '/book.pdf',
      title: 'Book',
      selection: selection,
      isSourceAlive: () => true,
      pageCount: () => 3,
      currentPage: () => 0,
      goToPage: (_, current) async => true,
      translate: (_, current) async => null,
      ocr: (_, current) async => null,
      save: (_, current) async => null,
      revealSource: (_, current) => pending.future,
    );
    final result = host.reveal(selection, isCurrent: () => true);
    host.dispose();
    pending.complete(true);
    expect(await result, isFalse);
  });
  test('new chrome has all eight priority translations', () {
    for (final label in [
      'Học đoạn này',
      'Kiểm tra tôi',
      'Mở đúng đoạn nguồn',
      'Nguồn đính kèm — không phải xác minh toàn bộ câu trả lời.',
      'Bản nháp từ đoạn chọn. Tự đối chiếu; không chấm điểm SRS.',
      'Chưa tạo được bản nháp từ đoạn này.',
    ]) {
      for (final locale in [
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
      ]) {
        expect(
          AppUITranslations.translate(label, locale),
          isNot(label),
          reason: '$locale $label',
        );
      }
    }
  });
}
