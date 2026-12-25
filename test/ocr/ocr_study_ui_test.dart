import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/ocr/ocr_flow.dart';
import 'package:in4up/features/ocr/ocr_result_dialog.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_service.dart';
import 'package:in4up/features/ocr/ocr_script_picker.dart';
import 'package:in4up/features/ocr/ocr_study_document.dart';
import 'package:in4up/features/ocr/ocr_study_store.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('new job and document replacement invalidate stale OCR work', () async {
    final provider = TextProvider();
    final first = OcrFlow.beginJob(provider);
    expect(first(), isTrue);
    final second = OcrFlow.beginJob(provider);
    expect(first(), isFalse);
    expect(second(), isTrue);
    provider.loadFromString('Another document.');
    expect(second(), isFalse);
    await Future<void>.delayed(Duration.zero);
    provider.dispose();
  });

  test(
    'restart load reconstructs page-to-line provenance; legacy images stay legacy',
    () async {
      final root = await Directory.systemTemp.createTemp('ocr-provider-test-');
      addTearDown(() => root.delete(recursive: true));
      final image = await File('${root.path}/source.png').writeAsBytes([1]);
      final manifest = await OcrStudyStore(documents: () async => root).save(
        OcrStudyDocument(
          title: 'Synthetic',
          pages: [
            OcrStudyPage(text: 'First page.', imagePath: image.path),
            OcrStudyPage(text: 'Second page.', imagePath: image.path),
          ],
        ),
      );
      final provider = TextProvider();
      expect(await provider.loadTextFile(manifest), isTrue);
      expect(provider.currentContextSourceRefType, 'ocrDocument');
      expect(
        provider.contextSourceRefForLine(0),
        OcrStudyDocument.pageRef(manifest, 0),
      );
      expect(
        provider.contextSourceRefForLine(provider.lines.length - 1),
        OcrStudyDocument.pageRef(manifest, 1),
      );
      provider.toggleAutoSplit(false);
      expect(
        provider.contextSourceRefForLine(1),
        OcrStudyDocument.pageRef(manifest, 1),
      );
      provider.loadFromString(
        'Legacy text',
        sourceType: TextSourceType.ocr,
        localPath: image.path,
      );
      expect(provider.currentContextSourceRefType, 'ocrImage');
      expect(provider.contextSourceRefForLine(0), image.path);
      provider.dispose();
    },
  );

  testWidgets('per-page editor keeps edits and page identity on back/next', (
    tester,
  ) async {
    OcrDraft? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                accepted = await OcrResultDialog.show(
                  context,
                  text: 'Unused',
                  suggestedTitle: 'Synthetic',
                  pages: const [
                    OcrStudyPage(text: 'First.', imagePath: '/first.png'),
                    OcrStudyPage(text: 'Second.', imagePath: '/second.png'),
                  ],
                );
              },
              child: const Text('Preview'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'First edited.');
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();
    expect(find.text('Second.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Second edited.');
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('First edited.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.save_alt));
    await tester.pumpAndSettle();
    expect(accepted!.pages.map((page) => page.text), [
      'First edited.',
      'Second edited.',
    ]);
    expect(accepted!.pages.last.imagePath, '/second.png');
  });

  for (final action in ['cancel', 'stale', 'failure', 'accept']) {
    testWidgets('confirmation boundary: $action', (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-confirm-test-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final source = (await tester.runAsync(
        () => File(
          '${root.path}/synthetic.png',
        ).writeAsBytes(img.encodePng(img.Image(width: 2, height: 2))),
      ))!;
      final study = OcrStudyDocument(
        title: 'Synthetic',
        pages: [OcrStudyPage(text: 'Scanned text.', imagePath: source.path)],
      );
      final provider = TextProvider()..loadFromString('Original document.');
      bool? loaded;
      var accepted = false;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    loaded = await OcrFlow.presentResult(
                      context,
                      OcrResult(text: study.content),
                      suggestedTitle: study.title,
                      document: study,
                      studyStore: OcrStudyStore(documents: () async => root),
                      onAccepted: (_) => accepted = true,
                    );
                  },
                  child: const Text('Preview'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Edited scan.');
      expect(provider.fullText, 'Original document.');
      expect(accepted, isFalse);
      if (action == 'stale') provider.loadFromString('Newer document.');
      if (action == 'failure') await tester.runAsync(source.delete);
      if (action == 'cancel') {
        await tester.tap(find.byKey(const ValueKey('ocr-preview-cancel')));
      } else {
        await tester.tap(find.byIcon(Icons.save_alt));
      }
      await tester.pumpAndSettle();
      // Real filesystem operations may finish outside the fake frame clock.
      for (var i = 0; i < 100 && loaded == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(loaded, action == 'accept');
      expect(accepted, action == 'accept');
      expect(
        provider.fullText,
        action == 'accept'
            ? 'Edited scan.'
            : action == 'stale'
            ? 'Newer document.'
            : 'Original document.',
      );
      if (action == 'accept') {
        final reopened = await tester.runAsync(
          () => OcrStudyStore.instance.load(provider.currentTextPath!),
        );
        expect(reopened!.content, 'Edited scan.');
      }
      await tester.pumpWidget(const SizedBox());
      provider.dispose();
    });
  }

  testWidgets(
    'script picker cancels without selecting and returns explicit script',
    (tester) async {
      OcrScript? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  picked = await OcrScriptPicker.show(context);
                },
                child: const Text('Choose'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(picked, OcrScript.latin);
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devanagari script'));
      await tester.pumpAndSettle();
      expect(picked, OcrScript.devanagari);
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(picked, isNull);
    },
  );

  test('new OCR chrome is translated in priority locales', () {
    for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si']) {
      for (final label in [
        'Hệ chữ OCR',
        'Chữ Trung',
        'Chữ Devanagari',
        'Mở nguồn trang',
        'Không tìm thấy bản quét đã lưu.',
        'Kết quả chưa đầy đủ. Chỉ các trang đã xong được giữ lại.',
        'Tiếp tục quét',
        'Thêm trang',
        'Thử lại trang này',
        'Xuất PDF ảnh (không có lớp chữ)',
        'Lưu ảnh & trang chưa nhận dạng',
        'Máy quét không phản hồi. Hãy thử lại hoặc chọn ảnh có sẵn.',
      ]) {
        expect(
          AppUITranslations.translate(label, locale),
          isNot(label),
          reason: '$locale: $label',
        );
      }
      expect(
        AppUITranslations.translate('Trang 2/3', locale),
        isNot('Trang 2/3'),
      );
    }
  });
}
