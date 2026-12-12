// test/around_me_cutout_test.dart
//
// VOCAB-CUTOUT-001 (THƯ-15 · P1) — crop + chuẩn hoá Around Me.
// Pure-Dart helpers (không Flutter) ⇒ test nhanh, chạy trong worker isolate
// qua `compute` (đúng chuẩn hoá ảnh ADR-0097).

import 'package:flutter/foundation.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/vocab_image/around_me_cutout.dart';

Uint8List jpegOf(int w, int h) =>
    Uint8List.fromList(img.encodeJpg(img.Image(width: w, height: h)));

void main() {
  group('cropAroundMeImage', () {
    test('crop vùng trong ảnh ⇒ ảnh nhỏ hơn, vùng đúng', () {
      final bytes = jpegOf(100, 80);
      final out = cropAroundMeImage(bytes, 10, 10, 50, 40);
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!);
      expect(decoded, isNotNull);
      expect(decoded!.width, 50);
      expect(decoded.height, 40);
    });

    test('crop vượt biên / vùng rỗng ⇒ null (giữ ảnh gốc)', () {
      final bytes = jpegOf(100, 80);
      expect(cropAroundMeImage(bytes, -5, 0, 10, 10), isNull);
      expect(cropAroundMeImage(bytes, 0, 0, 0, 10), isNull);
      expect(cropAroundMeImage(bytes, 0, 0, 10, -3), isNull);
      // Vùng vượt hữu biên ảnh.
      expect(cropAroundMeImage(bytes, 80, 60, 50, 40), isNull);
    });

    test('input quá giới hạn / không giải mã ⇒ null', () {
      expect(cropAroundMeImage(Uint8List(0), 0, 0, 1, 1), isNull);
      expect(
        cropAroundMeImage(Uint8List.fromList([1, 2, 3]), 0, 0, 1, 1),
        isNull,
      );
    });

    test('crop một pixel corner ⇒ hợp lệ', () {
      final bytes = jpegOf(50, 50);
      final out = cropAroundMeImage(bytes, 49, 49, 1, 1);
      expect(out, isNotNull);
      expect(img.decodeImage(out!)!.width, 1);
    });

    test('đáp ứng tiêu chuẩn với compute (isolate-safe record arg)', () async {
      final bytes = jpegOf(100, 100);
      final out = await compute(cropAroundMeImageArgs, (
        bytes,
        20,
        20,
        40,
        40,
      ));
      expect(out, isNotNull);
      expect(img.decodeImage(out!)!.width, 40);
    });
  });

  group('normalizeAroundMeCutout', () {
    test('ảnh đã nhỏ ⇒ giữ kích thước hợp lệ', () {
      final out = normalizeAroundMeCutout(jpegOf(200, 100));
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, lessThanOrEqualTo(kAroundMeCutoutMaxEdge));
    });

    test('ảnh dài vượt giới hạn ⇒ thu nhỏ cạnh dài', () {
      final out = normalizeAroundMeCutout(jpegOf(3000, 100));
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, lessThanOrEqualTo(kAroundMeCutoutMaxEdge));
    });

    test('input hỏng ⇒ null', () {
      expect(normalizeAroundMeCutout(Uint8List(2)), isNull);
    });
  });

  group('normalizeAroundMeCutoutPng', () {
    test('PNG alpha giữ kênh alpha', () {
      final png = Uint8List.fromList(
        img.encodePng(img.Image(width: 100, height: 100, numChannels: 4)),
      );
      final out = normalizeAroundMeCutoutPng(png);
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.numChannels, greaterThanOrEqualTo(4));
    });

    test('PNG lớn ⇒ thu nhỏ cạnh dài', () {
      final png = Uint8List.fromList(
        img.encodePng(img.Image(width: 4000, height: 500, numChannels: 4)),
      );
      final out = normalizeAroundMeCutoutPng(png);
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, lessThanOrEqualTo(kAroundMeCutoutMaxEdge));
    });

    test('input hỏng / rỗng ⇒ null', () {
      expect(normalizeAroundMeCutoutPng(Uint8List(0)), isNull);
      expect(normalizeAroundMeCutoutPng(Uint8List.fromList([9, 9])), isNull);
    });
  });
}
