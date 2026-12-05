import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/mascot_live_document.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up/models/vocab_context.dart';

void main() {
  final source = VocabContext.fromPdf(
    fileName: 'Book',
    page: 2,
    surroundingText: 'selected words',
    pageIndexHint: 1,
    pdfPath: '/book.pdf',
    anchorText: 'selected words',
    textStartOffset: 3,
    textEndOffset: 17,
  );
  const page = MascotDocumentCommand(
    MascotDocumentOperation.page,
    pageNumber: 2,
  );
  const translation = MascotDocumentCommand(
    MascotDocumentOperation.translateSelection,
  );
  const scan = MascotDocumentCommand(MascotDocumentOperation.ocrPage);
  const save = MascotDocumentCommand(MascotDocumentOperation.saveSelection);
  late MascotLiveDocument host;
  late bool alive;
  late int index;
  late List<String> calls;

  MascotLiveDocument make({
    MascotDocumentSelection? selection,
    Future<String?> Function(MascotDocumentSelection, bool Function())?
    translate,
    Future<String?> Function(int, bool Function())? ocr,
    Future<int?> Function(MascotDocumentSelection, bool Function())?
    saveSelection,
    bool Function()? canOcr,
  }) => MascotLiveDocument(
    path: '/book.pdf',
    title: 'Book',
    selection: selection ?? MascotDocumentSelection('selected words', source),
    isSourceAlive: () => alive,
    pageCount: () => 3,
    currentPage: () => index,
    goToPage: (page, current) async {
      expect(current(), isTrue);
      calls.add('page:$page');
      index = page;
      return true;
    },
    translate:
        translate ??
        (selection, current) async {
          calls.add('translate');
          expect(selection.context, same(source));
          return 'dịch';
        },
    ocr:
        ocr ??
        (page, current) async {
          calls.add('ocr:$page');
          return 'draft';
        },
    save:
        saveSelection ??
        (selection, current) async {
          calls.add('save');
          expect(selection.context, same(source));
          return 1;
        },
    canOcr: canOcr,
  );
  setUp(() {
    alive = true;
    index = 0;
    calls = [];
    host = make();
  });
  tearDown(() => host.dispose());

  test(
    'anchored VI/EN commands, not questions, quotes, negatives or compounds',
    () {
      for (final input in [
        'trang 2',
        'đến trang 2',
        'go to page 2!',
        'page 2',
      ]) {
        expect(
          MascotDocumentCommand.parse(input)?.pageNumber,
          2,
          reason: input,
        );
      }
      expect(
        MascotDocumentCommand.parse('dịch đoạn chọn')?.operation,
        MascotDocumentOperation.translateSelection,
      );
      expect(
        MascotDocumentCommand.parse('ocr trang này')?.operation,
        MascotDocumentOperation.ocrPage,
      );
      expect(
        MascotDocumentCommand.parse('lưu đoạn chọn vào từ vựng')?.operation,
        MascotDocumentOperation.saveSelection,
      );
      for (final input in [
        'do not go to page 2',
        '"page 2"',
        'page 2?',
        'page 2 then delete',
        'explain page 2',
        'page -1',
        'page 2.5',
        'page 2\nocr current page',
        'save selection to vocabulary?',
        'translate selection and save',
      ]) {
        expect(MascotDocumentCommand.parse(input), isNull, reason: input);
      }
    },
  );
  test('one-based page is validated before viewer call', () async {
    for (final number in [0, -1, 4]) {
      expect(
        (await host.execute(
          MascotDocumentCommand(
            MascotDocumentOperation.page,
            pageNumber: number,
          ),
          isCurrent: () => true,
        )).status,
        MascotActionStatus.unsupported,
      );
    }
    expect(calls, isEmpty);
    expect(
      (await host.execute(page, isCurrent: () => true)).status,
      MascotActionStatus.completed,
    );
    expect(calls, ['page:1']);
  });
  test('dead or disposed document never runs a callback', () async {
    alive = false;
    expect(
      (await host.execute(save, isCurrent: () => true)).status,
      MascotActionStatus.cancelled,
    );
    alive = true;
    host.dispose();
    expect(
      (await host.execute(page, isCurrent: () => true)).status,
      MascotActionStatus.cancelled,
    );
    expect(calls, isEmpty);
  });
  test('selection translation preserves immutable evidence', () async {
    final result = await host.execute(translation, isCurrent: () => true);
    expect(result.status, MascotActionStatus.completed);
    expect(result.text, 'dịch');
    expect(result.pageIndex, 1);
    expect(result.isDraft, isFalse);
    expect(source.textStartOffset, 3);
    expect(calls, ['translate']);
  });
  test(
    'wrong document or oversized selection cannot be translated/saved',
    () async {
      for (final selection in [
        MascotDocumentSelection(
          'words',
          source.copyWith(sourceRef: '/other.pdf'),
        ),
        MascotDocumentSelection('words', source.copyWith(pageIndexHint: 99)),
        MascotDocumentSelection('x' * 20001, source),
        MascotDocumentSelection('', source),
      ]) {
        final session = make(selection: selection);
        for (final command in [translation, save]) {
          expect(
            (await session.execute(command, isCurrent: () => true)).status,
            MascotActionStatus.unsupported,
          );
        }
        session.dispose();
      }
      expect(calls, isEmpty);
    },
  );
  test('cancellation suppresses late translation output', () async {
    final pending = Completer<String?>();
    host.dispose();
    host = make(translate: (_, __) => pending.future);
    final future = host.execute(translation, isCurrent: () => true);
    host.cancelPending();
    pending.complete('late');
    final result = await future;
    expect(result.status, MascotActionStatus.cancelled);
    expect(result.text, isNull);
  });
  test('new command supersedes old operation without stale output', () async {
    final pending = Completer<String?>();
    host.dispose();
    host = make(translate: (_, __) => pending.future);
    final old = host.execute(translation, isCurrent: () => true);
    await host.execute(page, isCurrent: () => true);
    pending.complete('late');
    expect((await old).status, MascotActionStatus.cancelled);
  });
  test(
    'OCR is labeled draft, associated with captured page and never auto-saved',
    () async {
      final result = await host.execute(scan, isCurrent: () => true);
      expect(result.isDraft, isTrue);
      expect(result.pageIndex, 0);
      expect(result.text, 'draft');
      expect(calls, ['ocr:0']);
    },
  );
  test('page change during OCR invalidates result', () async {
    final pending = Completer<String?>();
    host.dispose();
    host = make(ocr: (_, __) => pending.future);
    final future = host.execute(scan, isCurrent: () => true);
    index = 1;
    pending.complete('wrong page');
    expect((await future).status, MascotActionStatus.cancelled);
  });
  test('unsupported OCR is not dispatched', () async {
    host.dispose();
    host = make(canOcr: () => false);
    expect(
      (await host.execute(scan, isCurrent: () => true)).status,
      MascotActionStatus.unsupported,
    );
    expect(calls, isEmpty);
  });
  test('empty OCR is failure, not a successful scan', () async {
    host.dispose();
    host = make(ocr: (_, __) async => '  ');
    expect(
      (await host.execute(scan, isCurrent: () => true)).status,
      MascotActionStatus.failed,
    );
  });
  test(
    'save only completes on a positive mutation receipt, not dismissal',
    () async {
      for (final count in <int?>[null, 0, 1]) {
        host.dispose();
        host = make(saveSelection: (_, __) async => count);
        expect(
          (await host.execute(save, isCurrent: () => true)).status,
          count == null
              ? MascotActionStatus.cancelled
              : count > 0
              ? MascotActionStatus.completed
              : MascotActionStatus.failed,
        );
      }
    },
  );
  test('exceptions are failure and stale errors are cancellation', () async {
    host.dispose();
    host = make(translate: (_, __) async => throw StateError('offline'));
    expect(
      (await host.execute(translation, isCurrent: () => true)).status,
      MascotActionStatus.failed,
    );
    expect(
      (await host.execute(translation, isCurrent: () => false)).status,
      MascotActionStatus.cancelled,
    );
  });
  test(
    'accepted save receipt is delivered before editor exit animation',
    () async {
      final closed = Completer<void>();
      final receipt = captureMascotSaveReceipt((accepted) {
        accepted(1);
        return closed.future;
      });
      expect(await receipt, 1);
      expect(closed.isCompleted, isFalse);
      closed.complete();
    },
  );
  test('editor dismissal and errors never invent a positive receipt', () async {
    expect(await captureMascotSaveReceipt((accepted) async {}), isNull);
    await expectLater(
      captureMascotSaveReceipt((accepted) async {
        throw StateError('editor failed');
      }),
      throwsStateError,
    );
  });

  test('OCR draft chrome translated in all eight priority locales', () {
    const label = 'Bản nháp OCR — kiểm tra với trang gốc.';
    for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
      expect(AppUITranslations.translate(label, locale), isNot(label));
    }
  });
}
