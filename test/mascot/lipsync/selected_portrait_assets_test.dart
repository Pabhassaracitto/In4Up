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

  test('rigged portraits have alpha and opaque face landmarks',
      () async {
    expect(MascotSkin.calibratedValues.length, 6);
    expect(MascotSkin.fromId('water_lotus_boy'), MascotSkin.legacyLotusWater);
    expect(MascotSkin.fromId('origin_lotus_boy'), MascotSkin.originLotusBoy);
    expect(MascotSkin.fromId('kalyana_lotus_kid'), MascotSkin.originLotusBoy);
    for (final skin in MascotSkin.values.where((skin) => !skin.isStaticPreview)) {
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

  test('anatomy mock shares rigged face and jaw UVs', () {
    final html = File('brand/chatbot-concepts/live-preview/index.html')
        .readAsStringSync();
    const ids = {
      MascotSkin.originLotusBoy: 's01',
      MascotSkin.saraBodhiGirl: 's03',
      MascotSkin.mittaBodhiBoy: 's06',
      MascotSkin.in4upSignature: 'm09',
      MascotSkin.tutorMinhAnh: 'm15',
      MascotSkin.tutorBaoChau: 'm23',
      MascotSkin.tutorBaoNam: 'm16',
      MascotSkin.tutorMinhTriet: 'm17',
      MascotSkin.tutorLinhDan: 'm18',
      MascotSkin.tutorNhaUyen: 'm19',
      MascotSkin.tutorKhoiNguyen: 'm20',
      MascotSkin.tutorTuTam: 'm21',
      MascotSkin.tutorNhanBan: 'm22',
      MascotSkin.tutorHienTriet: 'm24',
      MascotSkin.aquaSpirit: 'm11',
      MascotSkin.songbird: 'm14',
    };
    for (final skin in ids.keys) {
      final row =
          RegExp("\\{ id:'${ids[skin]}'.*?\\},").firstMatch(html)!.group(0)!;
      final fields = {
        'mLx': skin.mouthLeftX,
        'mRx': skin.mouthRightX,
        'mCy': skin.mouthCenterY,
        'lift': skin.mouthCornerLiftY,
        'eyeLx': skin.eyeLeftCx,
        'eyeCy': skin.eyeCenterY,
        'eyeW': skin.eyeWidthRatio,
        'eyeH': skin.eyeHeightRatio,
        'chinY': skin.chinBottomY,
        'lockY': skin.jawBottomLockY,
        'jawRx': skin.jawCheekRx,
      };
      for (final entry in fields.entries) {
        final value =
            RegExp('\\b${entry.key}:([0-9.]+)').firstMatch(row)!.group(1)!;
        expect(double.parse(value), entry.value,
            reason: '${skin.name}.${entry.key} must not use old head-only UVs');
      }
    }
    for (final removed in ['s02', 's04', 's05']) {
      expect(html, isNot(contains("id:'$removed'")));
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
