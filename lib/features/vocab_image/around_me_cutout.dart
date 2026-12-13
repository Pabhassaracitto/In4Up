import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Hard limits shared by the Around Me crop and background-removal flow.
const int kAroundMeCutoutMaxBytes = 12 * 1024 * 1024;
const int kAroundMeCutoutMaxPixels = 24000000;
const int kAroundMeCutoutMaxEdge = 1024;
const int kAroundMeCutoutJpegQuality = 85;

/// Header dimensions read before allocating a decoded pixel buffer.
class AroundMeImageSize {
  const AroundMeImageSize(this.width, this.height);

  final int width;
  final int height;
}

/// Integer rectangle in the normalized source image's pixel coordinates.
class AroundMePixelCrop {
  const AroundMePixelCrop({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final int left;
  final int top;
  final int width;
  final int height;
}

/// Maps a drag in a BoxFit.contain viewport to the normalized image pixels.
///
/// The centered [imageLeft]/[imageTop] offsets are deliberate: an image that
/// is narrower or shorter than its viewport leaves letterboxing, and gesture
/// coordinates must be translated relative to the displayed image, not the
/// whole viewport. Points outside the image are clipped to its visible bounds.
class AroundMeCropViewport {
  const AroundMeCropViewport({
    required this.imageWidth,
    required this.imageHeight,
    required this.viewportWidth,
    required this.viewportHeight,
  });

  final int imageWidth;
  final int imageHeight;
  final double viewportWidth;
  final double viewportHeight;

  bool get isValid =>
      imageWidth > 0 &&
      imageHeight > 0 &&
      viewportWidth.isFinite &&
      viewportHeight.isFinite &&
      viewportWidth > 0 &&
      viewportHeight > 0;

  double get scale {
    if (!isValid) return 0;
    return math.min(
      viewportWidth / imageWidth,
      viewportHeight / imageHeight,
    ).toDouble();
  }

  double get displayedWidth => (imageWidth * scale).toDouble();
  double get displayedHeight => (imageHeight * scale).toDouble();
  double get imageLeft => ((viewportWidth - displayedWidth) / 2).toDouble();
  double get imageTop => ((viewportHeight - displayedHeight) / 2).toDouble();

  AroundMePixelCrop? mapSelection(
    double startX,
    double startY,
    double endX,
    double endY, {
    double minSelectionEdge = 24,
  }) {
    if (!isValid ||
        !startX.isFinite ||
        !startY.isFinite ||
        !endX.isFinite ||
        !endY.isFinite ||
        !minSelectionEdge.isFinite ||
        minSelectionEdge < 0) {
      return null;
    }

    final imageRight = imageLeft + displayedWidth;
    final imageBottom = imageTop + displayedHeight;
    final clippedStartX = _clampDouble(startX, imageLeft, imageRight);
    final clippedStartY = _clampDouble(startY, imageTop, imageBottom);
    final clippedEndX = _clampDouble(endX, imageLeft, imageRight);
    final clippedEndY = _clampDouble(endY, imageTop, imageBottom);

    final left = math.min(clippedStartX, clippedEndX);
    final top = math.min(clippedStartY, clippedEndY);
    final right = math.max(clippedStartX, clippedEndX);
    final bottom = math.max(clippedStartY, clippedEndY);
    if (right - left < minSelectionEdge ||
        bottom - top < minSelectionEdge) {
      return null;
    }

    final sourceLeft = ((left - imageLeft) / scale).floor();
    final sourceTop = ((top - imageTop) / scale).floor();
    final sourceRight = ((right - imageLeft) / scale).ceil();
    final sourceBottom = ((bottom - imageTop) / scale).ceil();
    final pixelLeft = sourceLeft.clamp(0, imageWidth - 1).toInt();
    final pixelTop = sourceTop.clamp(0, imageHeight - 1).toInt();
    final pixelRight = sourceRight.clamp(pixelLeft + 1, imageWidth).toInt();
    final pixelBottom = sourceBottom.clamp(pixelTop + 1, imageHeight).toInt();

    return AroundMePixelCrop(
      left: pixelLeft,
      top: pixelTop,
      width: pixelRight - pixelLeft,
      height: pixelBottom - pixelTop,
    );
  }
}

double _clampDouble(double value, double minValue, double maxValue) =>
    value < minValue ? minValue : (value > maxValue ? maxValue : value);

/// Read dimensions from the encoded header before decoding pixels.
///
/// Callers should use this before rendering an untrusted image or starting a
/// crop. It rejects compressed inputs above 12 MiB and headers above 24 MP.
AroundMeImageSize? readAroundMeImageSize(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > kAroundMeCutoutMaxBytes) return null;
  try {
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (info == null ||
        info.width < 1 ||
        info.height < 1 ||
        info.width > kAroundMeCutoutMaxPixels ~/ info.height) {
      return null;
    }
    return AroundMeImageSize(info.width, info.height);
  } catch (_) {
    return null;
  }
}

img.Image? _decodeBounded(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > kAroundMeCutoutMaxBytes) return null;
  try {
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (decoder == null ||
        info == null ||
        info.width < 1 ||
        info.height < 1 ||
        info.width > kAroundMeCutoutMaxPixels ~/ info.height) {
      return null;
    }
    final decoded = decoder.decodeFrame(0);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    if (oriented.width < 1 ||
        oriented.height < 1 ||
        oriented.width > kAroundMeCutoutMaxPixels ~/ oriented.height) {
      return null;
    }
    return oriented;
  } catch (_) {
    return null;
  }
}

/// Crop a rectangle in normalized-image pixel coordinates into a bounded JPEG.
///
/// Inputs from the screen have already passed through `prepareAroundMePhoto`,
/// which bakes EXIF orientation and strips metadata. Invalid/out-of-bounds
/// crops return null so the caller can retain the existing image unchanged.
Uint8List? cropAroundMeImage(
  Uint8List bytes,
  int x,
  int y,
  int width,
  int height,
) {
  if (x < 0 || y < 0 || width < 1 || height < 1) return null;
  final image = _decodeBounded(bytes);
  if (image == null ||
      x >= image.width ||
      y >= image.height ||
      width > image.width - x ||
      height > image.height - y) {
    return null;
  }

  try {
    var crop = img.copyCrop(
      image,
      x: x,
      y: y,
      width: width,
      height: height,
    );
    crop = _resizeToMaxEdge(crop);
    return _encodeCleanJpeg(crop);
  } catch (_) {
    return null;
  }
}

/// Isolate-safe crop entry point for Flutter's `compute`.
Uint8List? cropAroundMeImageArgs((Uint8List, int, int, int, int) args) =>
    cropAroundMeImage(args.$1, args.$2, args.$3, args.$4, args.$5);

/// Normalize a crop to the same 1024px / JPEG contract as Around Me photos.
Uint8List? normalizeAroundMeCutout(Uint8List bytes) {
  final image = _decodeBounded(bytes);
  if (image == null) return null;
  try {
    return _encodeCleanJpeg(_resizeToMaxEdge(image));
  } catch (_) {
    return null;
  }
}

/// Normalize a segmentation result for storage as PNG with alpha.
///
/// The PNG is the stored image. The UI only composites it visually over white;
/// it must not flatten the alpha channel before saving.
Uint8List? normalizeAroundMeCutoutPng(Uint8List bytes) {
  final image = _decodeBounded(bytes);
  if (image == null || image.numChannels < 4) return null;
  try {
    final normalized = img.encodePng(_resizeToMaxEdge(image));
    if (normalized.isEmpty || normalized.length > kAroundMeCutoutMaxBytes) {
      return null;
    }
    return Uint8List.fromList(normalized);
  } catch (_) {
    return null;
  }
}

img.Image _resizeToMaxEdge(img.Image image) {
  final maxEdge = math.max(image.width, image.height);
  if (maxEdge <= kAroundMeCutoutMaxEdge) return image;
  return image.width >= image.height
      ? img.copyResize(image, width: kAroundMeCutoutMaxEdge)
      : img.copyResize(image, height: kAroundMeCutoutMaxEdge);
}

Uint8List? _encodeCleanJpeg(img.Image image) {
  try {
    // Rebuilding pixels strips any metadata and consistently composites a
    // transparent crop over white before encoding the pre-removal JPEG.
    final clean = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
    );
    img.fill(clean, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(clean, image);
    final bytes = img.encodeJpg(clean, quality: kAroundMeCutoutJpegQuality);
    if (bytes.isEmpty || bytes.length > kAroundMeCutoutMaxBytes) return null;
    return Uint8List.fromList(bytes);
  } catch (_) {
    return null;
  }
}
