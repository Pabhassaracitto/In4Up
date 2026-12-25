import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_cancel_token.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_service.dart';
import 'package:in4up/services/text_library_service.dart';

class _PageService extends OcrService {
  _PageService(this.run) : super.forTest();
  final OcrResult Function(String, OcrScript, OcrCancelToken?) run;

  @override
  Future<OcrResult> recognizeFile(
    String imagePath, {
    Duration timeout = kOcrDefaultTimeout,
    OcrCancelToken? cancelToken,
    OcrScript script = OcrScript.latin,
  }) async => run(imagePath, script, cancelToken);
}

void main() {
  test('service validates native page limits before platform access', () async {
    for (final limit in [0, -1, 51]) {
      await expectLater(
        OcrService.instance.scanDocumentPages(pageLimit: limit),
        throwsArgumentError,
      );
    }
    await expectLater(
      OcrService.instance.scanDocumentPages(timeout: Duration.zero),
      throwsArgumentError,
    );
  });

  test(
    'page failure continues in order, preserves script and reports progress',
    () async {
      final calls = <String>[];
      final progress = <String>[];
      final scripts = <OcrScript>[];
      final service = _PageService((path, script, token) {
        calls.add(path);
        scripts.add(script);
        if (path == '2')
          return OcrResult.failure(sourceImagePath: path, error: 'bad page');
        return OcrResult(text: 'page $path', sourceImagePath: path);
      });
      final result = await service.recognizeFiles(
        ['1', '2', '3'],
        script: OcrScript.devanagari,
        continueOnPageError: true,
        onProgress: (done, total) => progress.add('$done/$total'),
      );
      expect(calls, ['1', '2', '3']);
      expect(scripts, [
        OcrScript.devanagari,
        OcrScript.devanagari,
        OcrScript.devanagari,
      ]);
      expect(progress, ['1/3', '2/3', '3/3']);
      expect(result.pages.map((page) => page.sourceImagePath), ['1', '2', '3']);
      expect(result.pages[1].isSuccess, isFalse);
      expect(result.text, 'page 1\n\npage 3');
      expect(result.plannedPages, 3);
      expect(result.isSuccess, isFalse);
      expect(result.hasPartialText, isTrue);
    },
  );

  test(
    'cancellation after an earlier failure remains cancellation and stops',
    () async {
      final calls = <String>[];
      final progress = <int>[];
      final service = _PageService((path, script, token) {
        calls.add(path);
        if (path == '1') return OcrResult.failure(error: 'bad page');
        if (path == '2') return OcrResult.cancelled(sourceImagePath: path);
        return OcrResult(text: path);
      });
      final result = await service.recognizeFiles(
        ['1', '2', '3'],
        continueOnPageError: true,
        onProgress: (done, total) => progress.add(done),
      );
      expect(calls, ['1', '2']);
      expect(progress, [1, 2]);
      expect(result.isCancelled, isTrue);
      expect(result.pages, hasLength(2));
      expect(result.plannedPages, 3);
    },
  );

  test(
    'default gallery behavior still stops at the first failed page',
    () async {
      final calls = <String>[];
      final service = _PageService((path, script, token) {
        calls.add(path);
        return path == '2'
            ? OcrResult.failure(error: 'bad')
            : OcrResult(text: path);
      });
      final result = await service.recognizeFiles(['1', '2', '3']);
      expect(calls, ['1', '2']);
      expect(result.pages, hasLength(2));
      expect(result.plannedPages, 3);
    },
  );

  test(
    'explicit Firestore library sync carries text/translations, not OCR sources',
    () {
      final entry = TextLibraryEntry(
        id: 'id',
        title: 'Study',
        content: 'Page 1\n\nPage 2',
        wordCount: 4,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        translations: const {
          'VI': ['translated'],
        },
      );
      final data = entry.toFirestore();
      expect(data['content'], 'Page 1\n\nPage 2');
      expect(data['translations'], {
        'VI': ['translated'],
      });
      expect(
        data.keys,
        unorderedEquals([
          'title',
          'content',
          'category',
          'wordCount',
          'createdAt',
          'updatedAt',
          'translations',
        ]),
      );
      for (final key in [
        'images',
        'pages',
        'manifest',
        'script',
        'sourceImagePath',
      ]) {
        expect(data.containsKey(key), isFalse);
      }
    },
  );

  test(
    'timeout stops later recognition even when continuation is enabled',
    () async {
      final calls = <String>[];
      final service = _PageService((path, script, token) {
        calls.add(path);
        return path == '2' ? OcrResult.timedOut() : OcrResult(text: path);
      });
      final result = await service.recognizeFiles([
        '1',
        '2',
        '3',
      ], continueOnPageError: true);
      expect(calls, ['1', '2']);
      expect(result.isTimeout, isTrue);
      expect(result.text, '1');
    },
  );
}
