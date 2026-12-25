import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_study_document.dart';
import 'package:in4up/features/ocr/ocr_study_store.dart';

void main() {
  late Directory root;
  late File image;
  late OcrStudyStore store;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr-study-test-');
    image = await File('${root.path}/temporary.png').writeAsBytes([1, 2, 3]);
    store = OcrStudyStore(documents: () async => root);
  });
  tearDown(() => root.delete(recursive: true));
  OcrStudyDocument study() => OcrStudyDocument(
    title: 'Synthetic study',
    script: OcrScript.devanagari,
    partial: true,
    plannedPages: 3,
    pages: [
      OcrStudyPage(text: 'First page edited.', imagePath: image.path),
      const OcrStudyPage(
        text: 'Second page edited.',
        pdfPath: '/original/book.pdf',
        pdfIdentity: 'stat-identity',
        pdfPageIndex: 7,
      ),
    ],
  );

  test(
    'restart restores edits, script, partial state and exact per-page sources',
    () async {
      final path = await store.save(study());
      await image.delete();
      final reopened = await OcrStudyStore(
        documents: () async => root,
      ).load(path);
      expect(reopened.content, 'First page edited.\n\nSecond page edited.');
      expect(reopened.pages.first.imagePath, isNot(image.path));
      expect(await File(reopened.pages.first.imagePath!).readAsBytes(), [
        1,
        2,
        3,
      ]);
      expect(reopened.pages.last.pdfPageIndex, 7);
      expect(reopened.pages.last.pdfIdentity, 'stat-identity');
      expect(reopened.script, OcrScript.devanagari);
      expect(reopened.partial, isTrue);
      expect(reopened.plannedPages, 3);
      final ref = OcrStudyDocument.parseRef(OcrStudyDocument.pageRef(path, 1));
      expect(ref.path, path);
      expect(ref.page, 1);
      expect(OcrStudyDocument.parseRef(path).page, isNull);
    },
  );

  test(
    'editing creates a new snapshot without deleting vocabulary evidence',
    () async {
      final first = await store.save(study());
      final second = await store.save(
        OcrStudyDocument(
          title: 'Edited',
          pages: [OcrStudyPage(text: 'Changed.', imagePath: image.path)],
        ),
      );
      expect(first, isNot(second));
      expect((await store.load(first)).pages.first.text, 'First page edited.');
      expect((await store.load(second)).content, 'Changed.');
    },
  );

  test('failed OCR status is durable and an explicit image-only study is partial', () async {
    final document = OcrStudyDocument(title: 'Images', partial: true, pages: [
      OcrStudyPage(text: '', imagePath: image.path, recognitionFailed: true),
      OcrStudyPage(text: '', imagePath: image.path, recognitionFailed: true),
    ]);
    await expectLater(store.save(document), throwsFormatException);
    final path = await store.save(document, allowEmpty: true);
    final reopened = await store.load(path);
    expect(reopened.content, isEmpty);
    expect(reopened.pages, hasLength(2));
    expect(reopened.pages.every((page) => page.recognitionFailed), isTrue);
    expect(reopened.isPartial, isTrue);
    expect(await File(reopened.pages.first.imagePath!).exists(), isTrue);
    expect(reopened.pages.first.withText('Manual').recognitionFailed, isFalse);
  });

  test('missing source retains saved text on reopen', () async {
    final path = await store.save(study());
    final loaded = await store.load(path);
    await File(loaded.pages.first.imagePath!).delete();
    expect((await store.load(path)).content, study().content);
  });

  test('copy/write failure publishes no manifest and cleans staging', () async {
    await image.delete();
    await expectLater(store.save(study()), throwsA(isA<FileSystemException>()));
    final entries = await Directory('${root.path}/ocr_studies').list().toList();
    expect(entries, isEmpty);
  });

  test('stale job aborts atomic publication', () async {
    await expectLater(
      store.save(study(), isCurrent: () => false),
      throwsA(isA<OcrStudySaveCancelled>()),
    );
    expect(
      await Directory('${root.path}/ocr_studies').list().toList(),
      isEmpty,
    );
  });

  test(
    'rejects directory traversal and unsupported manifest versions',
    () async {
      final path = await store.save(study());
      final file = File(path);
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      (json['pages'] as List).first['image'] = '../outside.png';
      await file.writeAsString(jsonEncode(json));
      await expectLater(store.load(path), throwsFormatException);
      json['version'] = 99;
      await file.writeAsString(jsonEncode(json));
      await expectLater(store.load(path), throwsFormatException);
    },
  );

  test(
    'PDF without identity is rejected instead of inventing a source path',
    () async {
      await expectLater(
        store.save(
          OcrStudyDocument(
            title: 'Bad',
            pages: [
              const OcrStudyPage(
                text: 'Text',
                pdfPath: '/original/book.pdf',
                pdfPageIndex: 0,
              ),
            ],
          ),
        ),
        throwsFormatException,
      );
    },
  );
}
