import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_skin_preference.dart';

Future<({ui.Image image, List<int> rgba})> decode(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (image: image, rgba: bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('four approved UV portraits have real alpha and opaque face landmarks',
      () async {
    expect(MascotSkin.values.length, 4);
    expect(MascotSkin.fromId('water_lotus_boy'), MascotSkin.originLotusBoy);
    expect(MascotSkin.fromId('origin_lotus_boy'), MascotSkin.originLotusBoy);
    expect(MascotSkin.fromId('kalyana_lotus_kid'), MascotSkin.originLotusBoy);
    for (final skin in MascotSkin.values) {
      final decoded = await decode(skin.assetPath);
      addTearDown(decoded.image.dispose);
      expect(decoded.image.width, 512, reason: skin.name);
      expect(decoded.image.height, 512, reason: skin.name);
      int alpha(int x, int y) => decoded.rgba[(y * 512 + x) * 4 + 3];
      expect([alpha(0, 0), alpha(511, 0), alpha(0, 511), alpha(511, 511)],
          [0, 0, 0, 0]);
      final clear = [
        for (var i = 3; i < decoded.rgba.length; i += 4) decoded.rgba[i]
      ].where((a) => a == 0).length;
      expect(clear / (512 * 512), inInclusiveRange(.25, .85),
          reason: skin.name);
      for (final point in [
        (skin.mouthCenterX, skin.mouthCenterY),
        (skin.eyeLeftCx, skin.eyeCenterY),
        (skin.eyeRightCx, skin.eyeCenterY),
      ]) {
        expect(alpha((point.$1 * 512).round(), (point.$2 * 512).round()), 255,
            reason: '${skin.name} face must not be keyed out at $point');
      }
      expect(skin.noseLockY, lessThan(skin.mouthCenterY));
      expect(skin.mouthCenterY, lessThan(skin.chinBottomY));
      expect(skin.chinBottomY, lessThan(skin.jawBottomLockY));
    }
  });

  test('fish body cannot move the face when rear-fin texture is transformed',
      () async {
    final skin = MascotSkin.in4upSignature;
    final full = await decode(skin.assetPath);
    final body = await decode(skin.portraitAssetPath);
    final tail = await decode(skin.tailAssetPath!);
    addTearDown(full.image.dispose);
    addTearDown(body.image.dispose);
    addTearDown(tail.image.dispose);
    var mismatches = 0;
    var faceIntrusions = 0;
    for (var y = 0; y < 512; y++) {
      for (var x = 0; x < 512; x++) {
        final i = (y * 512 + x) * 4 + 3;
        final a = body.rgba[i], b = tail.rgba[i];
        final composite = a + b * (1 - a / 255);
        if ((composite - full.rgba[i]).abs() > 10) mismatches++;
        // Fin layer is confined to the rear quadrant; it contains no face.
        if ((y < 280 || x < 360) && b != 0) faceIntrusions++;
      }
    }
    expect(faceIntrusions, 0);
    expect(mismatches / (512 * 512), lessThan(.005));
  });
}
