import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// A bounded still-image copy for collecting, never the original gallery file.
/// Rebuild pixels on a fresh canvas so EXIF/GPS is not copied to the saved JPEG.
Uint8List? prepareAroundMePhoto(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > 12 * 1024 * 1024) return null;
  try {
    final decoder = img.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (info == null ||
        info.width < 1 ||
        info.height < 1 ||
        info.width > 24000000 ~/ info.height)
      return null;
    var image = decoder!.decodeFrame(0);
    if (image == null) return null;
    image = img.bakeOrientation(image);
    if (image.width > 1024 || image.height > 1024) {
      image = image.width >= image.height
          ? img.copyResize(image, width: 1024)
          : img.copyResize(image, height: 1024);
    }
    final clean = img.Image(
      width: image.width,
      height: image.height,
      numChannels: 3,
    );
    img.fill(clean, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(clean, image);
    return Uint8List.fromList(img.encodeJpg(clean, quality: 85));
  } catch (_) {
    return null;
  }
}
