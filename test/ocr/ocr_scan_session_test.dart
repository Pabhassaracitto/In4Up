import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_scan_session.dart';

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr-camera-session-');
  });
  tearDown(() => root.delete(recursive: true));

  Future<List<String>> sources(int count, {int size = 3}) async {
    final paths = <String>[];
    for (var i = 1; i <= count; i++) {
      final file = File('${root.path}/source-$i.jpg');
      await file.writeAsBytes(List<int>.filled(size, i));
      paths.add(file.path);
    }
    return paths;
  }

  test('production native limits are bounded by RAM and remaining pages', () {
    const gib = 1024 * 1024 * 1024;
    expect(OcrScanLimits.maxDocumentPages, 50);
    expect(OcrScanLimits.roundPages(4 * gib, 50), 20);
    expect(OcrScanLimits.roundPages(3 * gib, 50), 20);
    expect(OcrScanLimits.roundPages(3 * gib - 1, 50), 10);
    expect(OcrScanLimits.roundPages(null, 50), 10);
    expect(OcrScanLimits.roundPages(4 * gib, 11), 11);
    expect(OcrScanLimits.roundPages(4 * gib, 10), 10);
    expect(OcrScanLimits.roundPages(4 * gib, 0), 0);
  });

  test(
    '50 pages are copied in batch order; originals survive; cleanup is owned',
    () async {
      final input = await sources(50);
      final session = OcrScanSession(temporary: () async => root);
      await session.add(input.take(20).toList());
      await session.add(input.skip(20).take(20).toList());
      await session.add(input.skip(40).toList());
      expect(session.paths, hasLength(50));
      expect(session.remaining, 0);
      expect(session.bytes, 150);
      expect(session.firstSource, input.first);
      for (var i = 0; i < 50; i++) {
        expect(await File(session.paths[i]).readAsBytes(), [
          i + 1,
          i + 1,
          i + 1,
        ]);
        expect(session.paths[i], endsWith('.jpg'));
        expect(await File(input[i]).exists(), isTrue);
      }
      final owned = session.paths.first;
      await Future.wait([session.dispose(), session.dispose()]);
      expect(await File(owned).exists(), isFalse);
      expect(await File(input.first).exists(), isTrue);
      await session.dispose();
    },
  );

  test(
    'failed batch is atomic and earlier confirmed copies stay available',
    () async {
      final input = await sources(3);
      final session = OcrScanSession(temporary: () async => root);
      addTearDown(session.dispose);
      await session.add([input.first]);
      final first = session.paths.single;
      await expectLater(
        session.add([input[1], '${root.path}/missing.jpg']),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.missingImage,
          ),
        ),
      );
      expect(session.paths, [first]);
      expect(await File(first).exists(), isTrue);
      expect(session.bytes, 3);
      expect(
        await Directory(File(first).parent.parent.path).list().toList(),
        hasLength(1),
      );
      await session.add([input[1], input[2]]);
      expect(session.paths, hasLength(3));
    },
  );

  test(
    'duplicate paths, aliases, empty images and limits never silently drop pages',
    () async {
      final input = await sources(3);
      final session = OcrScanSession(
        temporary: () async => root,
        maxPages: 2,
        maxImageBytes: 6,
      );
      addTearDown(session.dispose);
      await expectLater(
        session.add([input.first, input.first]),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.duplicateImage,
          ),
        ),
      );
      final alias = Link('${root.path}/alias.jpg');
      await alias.create(input.first);
      await session.add([input.first]);
      await expectLater(
        session.add([alias.path]),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.duplicateImage,
          ),
        ),
      );
      final empty = await File('${root.path}/empty.jpg').writeAsBytes([]);
      await expectLater(
        session.add([empty.path]),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.missingImage,
          ),
        ),
      );
      await session.add([input[1]]);
      await expectLater(
        session.add([input[2]]),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.pageLimit,
          ),
        ),
      );
      final budget = OcrScanSession(
        temporary: () async => root,
        maxImageBytes: 5,
      );
      addTearDown(budget.dispose);
      await expectLater(
        budget.add(input.take(2).toList()),
        throwsA(
          isA<OcrScanBatchException>().having(
            (e) => e.kind,
            'kind',
            OcrScanBatchError.storageLimit,
          ),
        ),
      );
      expect(budget.paths, isEmpty);
    },
  );

  test(
    'temporary directory failures are explicit and do not modify originals',
    () async {
      final input = await sources(1);
      final session = OcrScanSession(
        temporary: () async => Directory('${root.path}/missing'),
      );
      addTearDown(session.dispose);
      await expectLater(
        session.add(input),
        throwsA(isA<FileSystemException>()),
      );
      expect(session.paths, isEmpty);
      expect(await File(input.single).exists(), isTrue);
    },
  );

  test(
    'concurrent copy is rejected and dispose waits for an active copy',
    () async {
      final input = await sources(1, size: 1024 * 1024);
      final session = OcrScanSession(temporary: () async => root);
      final copy = session.add(input);
      await expectLater(session.add(input), throwsStateError);
      final dispose = session.dispose();
      await Future.wait([copy, dispose]);
      expect(session.paths, hasLength(1));
      expect(await File(session.paths.single).exists(), isFalse);
      expect(await File(input.single).exists(), isTrue);
    },
  );
}
