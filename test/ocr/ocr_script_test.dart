import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_cancel_token.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('google_mlkit_text_recognizer');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final service = OcrService.forTest();
  late Directory temporary;
  late String path;
  const recognized = {'text': 'Synthetic OCR text', 'blocks': <Object>[]};
  final pixels = Uint8List.fromList(List.generate(32 * 32 * 4, (i) => i % 256));

  setUp(() async {
    calls.clear();
    temporary = await Directory.systemTemp.createTemp('ocr-script-test-');
    path = (await File(
      '${temporary.path}/synthetic.png',
    ).writeAsBytes([1, 2, 3])).path;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'vision#startTextRecognizer' ? recognized : null;
    });
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await temporary.delete(recursive: true);
  });

  test('default Latin and explicit script mappings on files', () async {
    expect((await service.recognizeFile(path)).isSuccess, isTrue);
    for (final script in OcrScript.values.skip(1)) {
      expect(
        (await service.recognizeFile(path, script: script)).isSuccess,
        isTrue,
      );
    }
    final starts = calls.where((c) => c.method == 'vision#startTextRecognizer');
    expect(starts.map((c) => (c.arguments as Map)['script']), [0, 1, 2]);
    expect(
      calls.where((c) => c.method == 'vision#closeTextRecognizer').length,
      3,
    );
  });

  test(
    'bitmap and block entry points forward scripts and retain BGRA guard',
    () async {
      await service.recognizeBitmap(
        pixels: pixels,
        width: 32,
        height: 32,
        script: OcrScript.chinese,
      );
      await service.recognizeBitmapBlocks(
        pixels: pixels,
        width: 32,
        height: 32,
        script: OcrScript.devanagari,
      );
      expect(
        calls
            .where((c) => c.method == 'vision#startTextRecognizer')
            .map((c) => (c.arguments as Map)['script']),
        [1, 2],
      );
      final count = calls.length;
      expect(
        (await service.recognizeBitmap(
          pixels: Uint8List(3),
          width: 32,
          height: 32,
        )).isSuccess,
        isFalse,
      );
      expect(calls.length, count);
    },
  );

  test(
    'concurrent requests retain script snapshot and distinct native IDs',
    () async {
      final pending = <int, Completer<Object>>{};
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method != 'vision#startTextRecognizer') return null;
        final script = (call.arguments as Map)['script'] as int;
        return (pending[script] = Completer<Object>()).future;
      });
      final chinese = service.recognizeFile(path, script: OcrScript.chinese);
      final devanagari = service.recognizeFile(
        path,
        script: OcrScript.devanagari,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pending.keys, containsAll([1, 2]));
      pending[2]!.complete(recognized);
      pending[1]!.complete(recognized);
      expect((await chinese).isSuccess && (await devanagari).isSuccess, isTrue);
      final starts = calls
          .where((c) => c.method == 'vision#startTextRecognizer')
          .toList();
      expect(starts.map((c) => (c.arguments as Map)['id']).toSet().length, 2);
    },
  );

  for (final cancel in [true, false]) {
    test(
      '${cancel ? 'cancel' : 'timeout'} releases UI but closes only after inference',
      () async {
        final native = Completer<Object>();
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'vision#startTextRecognizer'
              ? native.future
              : null;
        });
        final token = OcrCancelToken();
        final future = service.recognizeFile(
          path,
          cancelToken: token,
          timeout: Duration(milliseconds: cancel ? 1000 : 20),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (cancel) token.cancel();
        final result = await future;
        expect(cancel ? result.isCancelled : result.isTimeout, isTrue);
        expect(
          calls.where((c) => c.method == 'vision#closeTextRecognizer'),
          isEmpty,
        );
        native.complete(recognized);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          calls.where((c) => c.method == 'vision#closeTextRecognizer').length,
          1,
        );
      },
    );
  }

  test('unsupported and pre-cancelled requests never call native', () async {
    expect(
      (await OcrService.forTest(
        supported: false,
      ).recognizeFile(path)).isSuccess,
      isFalse,
    );
    final token = OcrCancelToken()..cancel();
    expect(
      (await service.recognizeFile(path, cancelToken: token)).isCancelled,
      isTrue,
    );
    expect(calls, isEmpty);
  });

  test(
    'batch retains completed page identities when later input fails',
    () async {
      final result = await service.recognizeFiles([
        path,
        '${temporary.path}/missing.png',
      ], script: OcrScript.chinese);
      expect(result.isSuccess, isFalse);
      expect(result.hasPartialText, isTrue);
      expect(result.plannedPages, 2);
      expect(result.pages.first.sourceImagePath, path);
      expect(result.pages.last.isSuccess, isFalse);
    },
  );
}
