import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/vocab_image/around_me_cutout.dart';
import 'package:in4up/features/vocab_image/around_me_photo.dart';

Uint8List _pngOf(int width, int height, {int channels = 3}) {
  final image = img.Image(width: width, height: height, numChannels: channels);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final leftHalf = x < width ~/ 2;
      image.setPixelRgba(
        x,
        y,
        leftHalf ? 230 : 20,
        y < height ~/ 2 ? 30 : 180,
        leftHalf ? 15 : 230,
        channels == 4 && x == 0 && y == 0 ? 0 : 255,
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _pngHeaderWithDimensions(int width, int height) {
  final bytes = Uint8List.fromList(
    img.encodePng(img.Image(width: 1, height: 1, numChannels: 3)),
  );

  void writeUint32(int offset, int value) {
    bytes[offset] = (value >> 24) & 0xff;
    bytes[offset + 1] = (value >> 16) & 0xff;
    bytes[offset + 2] = (value >> 8) & 0xff;
    bytes[offset + 3] = value & 0xff;
  }

  writeUint32(16, width);
  writeUint32(20, height);
  var crc = 0xffffffff;
  for (final byte in bytes.sublist(12, 29)) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  crc = (~crc) & 0xffffffff;
  writeUint32(29, crc);
  return bytes;
}

void main() => registerAroundMeCutoutTests();

void registerAroundMeCutoutTests() {
  group('AroundMeCropViewport', () {
    test('maps a landscape drag after top letterboxing to source pixels', () {
      const viewport = AroundMeCropViewport(
        imageWidth: 200,
        imageHeight: 100,
        viewportWidth: 400,
        viewportHeight: 260,
      );

      expect(viewport.displayedWidth, 400);
      expect(viewport.displayedHeight, 200);
      expect(viewport.imageTop, 30);
      final crop = viewport.mapSelection(80, 70, 240, 190);
      expect(crop, isNotNull);
      expect(crop!.left, 40);
      expect(crop.top, 20);
      expect(crop.width, 80);
      expect(crop.height, 60);
    });

    test('maps a portrait drag after horizontal letterboxing', () {
      const viewport = AroundMeCropViewport(
        imageWidth: 100,
        imageHeight: 200,
        viewportWidth: 400,
        viewportHeight: 260,
      );

      expect(viewport.displayedWidth, 130);
      expect(viewport.imageLeft, 135);
      final crop = viewport.mapSelection(161, 26, 239, 234);
      expect(crop, isNotNull);
      expect(crop!.left, 20);
      expect(crop.top, 20);
      expect(crop.width, 60);
      expect(crop.height, 160);
    });

    test('clips drags to the displayed image and rejects letterbox-only drags', () {
      const viewport = AroundMeCropViewport(
        imageWidth: 200,
        imageHeight: 100,
        viewportWidth: 400,
        viewportHeight: 260,
      );

      final clipped = viewport.mapSelection(0, 0, 200, 130);
      expect(clipped, isNotNull);
      expect(clipped!.left, 0);
      expect(clipped.top, 0);
      expect(clipped.width, 100);
      expect(clipped.height, 50);
      expect(viewport.mapSelection(20, 0, 300, 20), isNull);
      expect(viewport.mapSelection(20, 40, 30, 50), isNull);
    });

    test('rejects invalid viewport and non-finite gesture coordinates', () {
      const empty = AroundMeCropViewport(
        imageWidth: 0,
        imageHeight: 10,
        viewportWidth: 200,
        viewportHeight: 200,
      );
      expect(empty.mapSelection(0, 0, 100, 100), isNull);
      const valid = AroundMeCropViewport(
        imageWidth: 100,
        imageHeight: 100,
        viewportWidth: 200,
        viewportHeight: 200,
      );
      expect(valid.mapSelection(double.nan, 0, 100, 100), isNull);
    });
  });

  group('bounded decode and crop', () {
    test('reads a normal image header and rejects invalid/oversized bytes', () {
      final bytes = _pngOf(100, 80);
      expect(readAroundMeImageSize(bytes)?.width, 100);
      expect(readAroundMeImageSize(bytes)?.height, 80);
      expect(readAroundMeImageSize(Uint8List(0)), isNull);
      expect(readAroundMeImageSize(Uint8List.fromList([1, 2, 3])), isNull);
      final oversizedHeader = _pngHeaderWithDimensions(5000, 5000);
      expect(readAroundMeImageSize(oversizedHeader), isNull);
      expect(cropAroundMeImage(oversizedHeader, 0, 0, 1, 1), isNull);
      expect(
        readAroundMeImageSize(Uint8List(kAroundMeCutoutMaxBytes + 1)),
        isNull,
      );
    });

    test('crop output contains the selected source pixels, not a shifted region', () {
      final source = _pngOf(100, 80);
      final output = cropAroundMeImage(source, 50, 0, 50, 80);
      expect(output, isNotNull);
      final cropped = img.decodeJpg(output!)!;
      expect(cropped.width, 50);
      expect(cropped.height, 80);
      final pixel = cropped.getPixel(25, 40);
      expect(pixel.b, greaterThan(pixel.r));
      expect(pixel.g, greaterThan(100));
    });

    test('rejects empty, corrupt, zero-sized, out-of-bounds and oversized crops', () {
      final source = _pngOf(100, 80);
      expect(cropAroundMeImage(Uint8List(0), 0, 0, 1, 1), isNull);
      expect(cropAroundMeImage(Uint8List.fromList([1, 2, 3]), 0, 0, 1, 1), isNull);
      expect(cropAroundMeImage(source, 0, 0, 0, 1), isNull);
      expect(cropAroundMeImage(source, 0, 0, 1, 0), isNull);
      expect(cropAroundMeImage(source, -1, 0, 1, 1), isNull);
      expect(cropAroundMeImage(source, 99, 79, 2, 1), isNull);
      expect(
        cropAroundMeImage(
          Uint8List(kAroundMeCutoutMaxBytes + 1),
          0,
          0,
          1,
          1,
        ),
        isNull,
      );
    });

    test('crop-to-JPEG is bounded and safe to call through compute', () async {
      final source = _pngOf(1200, 600);
      final output = await compute(cropAroundMeImageArgs, (
        source,
        0,
        0,
        1200,
        600,
      ));
      expect(output, isNotNull);
      final cropped = img.decodeJpg(output!)!;
      expect(cropped.width, kAroundMeCutoutMaxEdge);
      expect(cropped.height, 512);
      expect(output.length, lessThanOrEqualTo(kAroundMeCutoutMaxBytes));
    });

    test('EXIF orientation is baked before crop coordinates are exposed', () {
      final tagged = img.Image(width: 20, height: 10, numChannels: 3);
      for (var y = 0; y < tagged.height; y++) {
        for (var x = 0; x < tagged.width; x++) {
          tagged.setPixelRgba(
            x,
            y,
            x < tagged.width ~/ 2 ? 230 : 15,
            30,
            x < tagged.width ~/ 2 ? 15 : 230,
            255,
          );
        }
      }
      tagged.exif.imageIfd[0x0112] = 6;
      tagged.exif.imageIfd[0x010F] = 'private camera';
      final raw = Uint8List.fromList(img.encodeJpg(tagged));
      final prepared = prepareAroundMePhoto(raw);
      expect(prepared, isNotNull);
      final size = readAroundMeImageSize(prepared!);
      expect(size?.width, 10);
      expect(size?.height, 20);
      final decoded = img.decodeJpg(prepared)!;
      expect(decoded.exif.imageIfd.containsKey(0x010F), isFalse);
      final topHalf = img.decodeJpg(cropAroundMeImage(prepared, 0, 0, 10, 10)!)!;
      final pixel = topHalf.getPixel(5, 5);
      expect(pixel.r, greaterThan(pixel.b));
    });
  });

  group('processed image normalization', () {
    test('bounded JPEG crop normalization limits the longest edge', () {
      final large = Uint8List.fromList(img.encodeJpg(img.Image(width: 1500, height: 750)));
      final normalized = normalizeAroundMeCutout(large);
      expect(normalized, isNotNull);
      final decoded = img.decodeJpg(normalized!)!;
      expect(decoded.width, 1024);
      expect(decoded.height, 512);
    });

    test('cutout remains an alpha PNG and is never flattened onto white', () {
      final bytes = _pngOf(100, 80, channels: 4);
      final normalized = normalizeAroundMeCutoutPng(bytes);
      expect(normalized, isNotNull);
      final decoded = img.decodePng(normalized!)!;
      expect(decoded.numChannels, greaterThanOrEqualTo(4));
      expect(decoded.getPixel(0, 0).a, 0);
      expect(decoded.getPixel(50, 40).a, 255);
      expect(normalized.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    });

    test('large alpha PNG is resized while retaining transparency', () {
      final bytes = _pngOf(1400, 700, channels: 4);
      final normalized = normalizeAroundMeCutoutPng(bytes);
      expect(normalized, isNotNull);
      final decoded = img.decodePng(normalized!)!;
      expect(decoded.width, kAroundMeCutoutMaxEdge);
      expect(decoded.height, 512);
      expect(decoded.numChannels, greaterThanOrEqualTo(4));
    });

    test('alpha PNG normalization is safe to call through compute', () async {
      final bytes = _pngOf(40, 30, channels: 4);
      final normalized = await compute(normalizeAroundMeCutoutPng, bytes);
      expect(normalized, isNotNull);
      final decoded = img.decodePng(normalized!)!;
      expect(decoded.getPixel(0, 0).a, 0);
    });

    test('rejects malformed or non-alpha removal output', () {
      expect(normalizeAroundMeCutout(Uint8List(1)), isNull);
      expect(normalizeAroundMeCutoutPng(Uint8List(0)), isNull);
      expect(
        normalizeAroundMeCutoutPng(_pngOf(10, 10, channels: 3)),
        isNull,
      );
    });
  });
}
