// test/mascot/mascot_skin_preference_test.dart
//
// Kiểm thử 2 diện mạo linh vật chính thức của Sara / I4U AI Chat hợp nhất với
// hệ thống khẩu hình 7 kênh (`PLAN-062`):
//   1. Mặc định: `MascotSkin.originLotusBoy` (cậu bé tóc sen nguyên mẫu 03D).
//   2. Tuỳ chọn thứ 2: `MascotSkin.mittaBodhiBoy` (cậu bé tóc sen nước trong suốt 05).
//   3. Đồng bộ trực tiếp với `SaraArticulatoryView` / `SaraLipSyncStage` /
//      `MascotAvatar` và trung thực âm–hình (`busy: true, speaking: false` giữ
//      0 Ticker; khi `TtsLipSyncCoordinator` phát giọng thật thì mở khẩu hình).
//
// Lưu ý: Hive dùng file I/O thật (`dart:io`) nên chỉ mở trong `test(...)` thuần
// và đóng sạch trước khi sang `testWidgets(...)` (`FakeAsync`).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/mascot/mascot_conversation_view.dart';
import 'package:in4up/features/mascot/widgets/mascot_avatar.dart';
import 'package:in4up/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('mascot_skin_pref_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() {
    MascotSkinPreference.instance.debugReset(skin: MascotSkin.originLotusBoy);
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  group('MascotSkinPreference (Hive persistence)', () {
    test('mặc định luôn là cậu bé tóc sen gốc (originLotusBoy)', () {
      final pref = MascotSkinPreference.instance;
      pref.debugReset();
      expect(pref.skin, MascotSkin.originLotusBoy);
      expect(
        pref.skin.assetPath,
        'assets/icons/mascot_lotus_boy_origin.webp',
      );
      expect(
        MascotSkin.mittaBodhiBoy.assetPath,
        'assets/icons/mascot_bodhi_boy_headset.webp',
      );
      for (final skin in MascotSkin.values) {
        expect(
          File(skin.assetPath).existsSync(),
          isTrue,
          reason: 'Thiếu file asset cho ${skin.name}: ${skin.assetPath}',
        );
      }
    });

    test('lưu bền & khôi phục chuẩn xác mọi diện mạo qua Hive settings',
        () async {
      expect(MascotSkin.values.length, 19);
      // Mẫu mầm nắng đã gỡ bỏ: dữ liệu cũ tự động rơi an toàn về mặc định.
      expect(
        MascotSkin.fromId('sunny_bodhi_sprout'),
        MascotSkin.originLotusBoy,
      );
      expect(MascotSkin.fromId('kalyana_lotus_kid'), MascotSkin.originLotusBoy);
      expect(MascotSkin.fromId('water_lotus_boy'), MascotSkin.legacyLotusWater);
      expect(MascotSkin.fromId('preview_sunny_v1'), MascotSkin.originLotusBoy);
      expect(MascotSkin.fromId('preview_pink_v1'), MascotSkin.originLotusBoy);
      for (final s in MascotSkin.values) {
        expect(s.hasTransparentCutout, isTrue, reason: s.name);
      }

      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotSkinPreference.instance;
        for (final target in MascotSkin.values) {
          await pref.setSkin(target);
          expect(pref.skin, target);
          expect(
            StorageService().getSetting<String>(kMascotSkinPrefKey),
            target.id,
          );
          pref.debugReset(skin: MascotSkin.originLotusBoy);
          pref.load();
          expect(pref.skin, MascotSkin.forBuild(target));
        }
      } finally {
        await box.close();
      }
    });

    test('chọn Mitta → notify + lưu bền vào Hive settings', () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotSkinPreference.instance;
        pref.debugReset();

        var notified = 0;
        void listener() => notified++;
        pref.addListener(listener);
        addTearDown(() => pref.removeListener(listener));

        await pref.setSkin(MascotSkin.mittaBodhiBoy);
        expect(pref.skin, MascotSkin.mittaBodhiBoy);
        expect(notified, 1);
        expect(
          StorageService().getSetting<String>(kMascotSkinPrefKey),
          'mitta_bodhi_boy',
        );

        // Giả lập khởi động lại app: reset RAM rồi load() từ Hive.
        pref.debugReset(skin: MascotSkin.originLotusBoy);
        pref.load();
        expect(pref.skin, MascotSkin.mittaBodhiBoy);
      } finally {
        await box.close();
      }
    });

    test('toggleSkin đổi qua lại giữa 2 diện mạo và không notify thừa',
        () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotSkinPreference.instance;
        await pref.setSkin(MascotSkin.originLotusBoy);
        expect(pref.skin, MascotSkin.originLotusBoy);

        var notified = 0;
        void listener() => notified++;
        pref.addListener(listener);
        addTearDown(() => pref.removeListener(listener));

        await pref.setSkin(MascotSkin.originLotusBoy);
        expect(notified, 0);

        await pref.toggleSkin();
        expect(pref.skin, MascotSkin.mittaBodhiBoy);
        expect(notified, 1);

        await pref.toggleSkin();
        expect(pref.skin, MascotSkin.originLotusBoy);
        expect(notified, 2);
      } finally {
        await box.close();
      }
    });

    test('giá trị lạ hoặc box đóng đều rơi an toàn về mặc định originLotusBoy',
        () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotSkinPreference.instance;
        await StorageService()
            .saveSetting(kMascotSkinPrefKey, 'unknown_skin_99');
        pref.load();
        expect(pref.skin, MascotSkin.originLotusBoy);

        await pref.setSkin(MascotSkin.mittaBodhiBoy);
      } finally {
        await box.close();
      }

      MascotSkinPreference.instance.load();
      expect(
        MascotSkinPreference.instance.skin,
        MascotSkin.originLotusBoy,
        reason: 'khi Hive chưa mở vẫn phải giữ mặc định cậu bé tóc sen gốc',
      );
    });
  });

  group('MascotAvatar, MascotSkinSelectorCard & SaraLipSyncStage integration',
      () {
    testWidgets(
      'idle và busy-silent không chặn pumpAndSettle; speaking chạy mượt rồi dừng sạch',
      (tester) async {
        final coord = TtsLipSyncCoordinator();
        addTearDown(coord.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: MascotAvatar(
                  size: 54,
                  busy: true,
                  speaking: false,
                  coordinator: coord,
                ),
              ),
            ),
          ),
        );
        // busy=true nhưng speaking=false (AI đang sinh chữ im lặng) => 0 Ticker!
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Chuyển sang trạng thái xem thử đang nói (6 khẩu hình ArticulatoryRig7).
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: MascotAvatar(
                  size: 54,
                  speaking: true,
                  coordinator: coord,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump(const Duration(milliseconds: 220));
        expect(tester.takeException(), isNull);

        // Ngừng nói => Ticker dừng hẳn, pumpAndSettle hoàn tất ngay.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: MascotAvatar(
                  size: 54,
                  speaking: false,
                  coordinator: coord,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SaraLipSyncStage đồng bộ tức thì khi đổi giữa Sen dung hợp và Mitta',
      (tester) async {
        final coord = TtsLipSyncCoordinator();
        addTearDown(coord.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SaraLipSyncStage(
                  surface: MascotLipSyncSurface.chat,
                  coordinator: coord,
                  size: 54,
                  allowModeToggle: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        Image currentImg() => tester.widget<Image>(find.byType(Image));
        expect(
          (currentImg().image as AssetImage).assetName,
          'assets/icons/mascot_lotus_boy_origin.webp',
        );

        await MascotSkinPreference.instance.setSkin(MascotSkin.mittaBodhiBoy);
        await tester.pumpAndSettle();
        expect(
          (currentImg().image as AssetImage).assetName,
          'assets/icons/mascot_bodhi_boy_headset.webp',
        );

        // Chạm đổi sang mặt cắt dọc lưỡi – răng (sagittal) => ẩn ảnh, vẽ mặt cắt.
        await tester.tap(find.byType(SaraLipSyncStage));
        await tester.pump();
        expect(find.byType(Image), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is SaraArticulatoryPainter,
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('MascotSkinSelectorCard chuyển qua lại cả 4 mẫu linh vật',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Center(
                child: SizedBox(
                  width: 380,
                  child: MascotSkinSelectorCard(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(MascotSkinPreference.instance.skin, MascotSkin.originLotusBoy);

      expect(find.byKey(const Key('mascot-skin-water')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('mascot-skin-mitta-bodhi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-skin-mitta-bodhi')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.mittaBodhiBoy);

      await tester.ensureVisible(find.byKey(const Key('mascot-skin-in4up')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-skin-in4up')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.in4upSignature);

      await tester.ensureVisible(find.byKey(const Key('mascot-skin-sara-bodhi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-skin-sara-bodhi')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.saraBodhiGirl);

      expect(find.byKey(const Key('mascot-skin-kalyana-kid')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('mascot-skin-mitta-bodhi')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-skin-mitta-bodhi')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.mittaBodhiBoy);

      await tester.ensureVisible(find.byKey(const Key('mascot-skin-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-skin-origin')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.originLotusBoy);
      expect(tester.takeException(), isNull);
    });

    test('nâng cấp Sen Nước cũ giữ ID và khôi phục theo cờ build', () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        await box.put(kMascotSkinPrefKey, 'water_lotus_boy');
        final pref = MascotSkinPreference.instance;
        pref.debugReset();
        pref.load();
        expect(pref.skin, MascotSkin.forBuild(MascotSkin.legacyLotusWater));
        expect(box.get(kMascotSkinPrefKey), 'water_lotus_boy');
      } finally {
        await box.close();
      }
    });

    testWidgets('bộ chọn mặc định theo đúng cờ build Sara', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(
          child: MascotSkinSelectorCard(),
        )),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mascot-lotus-variants')),
          kMascotFaceToFaceBeta ? findsOneWidget : findsNothing);
      expect(find.byKey(const Key('mascot-extra-humans')),
          kMascotFaceToFaceBeta ? findsOneWidget : findsNothing);
      expect(find.byKey(const Key('mascot-extra-mascots')),
          kMascotFaceToFaceBeta ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('diện mạo thử nghiệm chỉ phục hồi khi bật beta', () {
      for (final skin in [MascotSkin.legacyLotusJade, MascotSkin.legacyLotusWater,
          MascotSkin.fishHead, MascotSkin.tutorBaoChau]) {
        expect(MascotSkin.forBuild(skin, enableBeta: false),
            MascotSkin.originLotusBoy);
        expect(MascotSkin.forBuild(skin, enableBeta: true), skin);
      }
      expect(MascotSkin.forBuild(MascotSkin.in4upSignature, enableBeta: false),
          MascotSkin.in4upSignature);
    });

    test('giữ ba bản sen, bỏ Mầm Nắng và bé tóc sen hồng', () {
      expect(MascotSkin.values, containsAll([
        MascotSkin.originLotusBoy,
        MascotSkin.legacyLotusJade,
        MascotSkin.legacyLotusWater,
      ]));
      expect(MascotSkin.values.map((skin) => skin.id),
          isNot(contains('preview_sunny_v1')));
      expect(MascotSkin.values.map((skin) => skin.id),
          isNot(contains('preview_pink_v1')));
      expect(MascotSkin.originLotusBoy.titleVi, 'Sen ngọc–nước');
      expect(MascotSkin.fishHead.hasExperimentalRig, isTrue);
      expect(MascotSkin.fishHead.isHumanPortrait, isFalse);
    });

    testWidgets('mép mềm chỉ áp dụng cho khung ngực của nhân vật người',
        (tester) async {
      final pref = MascotSkinPreference.instance;
      Widget view(MascotSkin skin) => MaterialApp(home: Scaffold(
        body: SaraArticulatoryView(
          rig: ArticulatoryRig7.sil, skinOverride: skin, size: 160),
      ));
      await tester.pumpWidget(view(MascotSkin.tutorBaoChau));
      expect(find.byKey(const Key('mascot-bust-soft-edge')),
          kMascotFaceToFaceBeta ? findsOneWidget : findsNothing);
      await tester.pumpWidget(view(MascotSkin.in4upSignature));
      expect(find.byKey(const Key('mascot-bust-soft-edge')), findsNothing);
      await pref.setFrame(MascotPortraitFrame.head);
      await tester.pumpWidget(view(MascotSkin.tutorBaoChau));
      expect(find.byKey(const Key('mascot-bust-soft-edge')), findsNothing);
      final transforms = tester.widgetList<Transform>(find.byType(Transform));
      expect(transforms.any((t) => t.alignment == Alignment.topCenter),
          kMascotFaceToFaceBeta);
      expect(tester.takeException(), isNull);
    });

    test('khung chân dung lưu riêng và không đổi diện mạo', () async {
      final box = await Hive.openBox<dynamic>('settings');
      try {
        final pref = MascotSkinPreference.instance;
        await pref.setSkin(MascotSkin.tutorBaoChau);
        await pref.setFrame(MascotPortraitFrame.neck);
        pref.debugReset();
        pref.load();
        expect(pref.skin, MascotSkin.forBuild(MascotSkin.tutorBaoChau));
        expect(pref.frame, kMascotFaceToFaceBeta
            ? MascotPortraitFrame.neck : MascotPortraitFrame.bust);
        expect(MascotSkin.in4upSignature.isHumanPortrait, isFalse);
      } finally {
        await box.close();
      }
    });

    testWidgets('hai bản sen cũ nằm trong cùng nhóm và chọn độc lập',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MascotSkinSelectorCard(enableBetaSkins: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mascot-lotus-variants')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('mascot-lotus-legacy-jade')));
      await tester.tap(find.byKey(const Key('mascot-lotus-legacy-jade')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.legacyLotusJade);
      await tester.ensureVisible(find.byKey(const Key('mascot-lotus-legacy-water')));
      await tester.tap(find.byKey(const Key('mascot-lotus-legacy-water')));
      await tester.pumpAndSettle();
      expect(MascotSkinPreference.instance.skin, MascotSkin.legacyLotusWater);
      expect(MascotSkin.fromId('water_lotus_boy'), MascotSkin.legacyLotusWater);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'mọi diện mạo đều không còn khung viền tròn hay nền hộp tối che chữ, làm mờ hợp lý khi dimmed',
      (tester) async {
        for (final skin in MascotSkin.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SaraArticulatoryView(
                    rig: ArticulatoryRig7.sil,
                    skinOverride: skin,
                    dimmed: true,
                    size: 54,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.byType(ClipOval), findsNothing, reason: skin.name);
          expect(find.byType(Container), findsNothing, reason: skin.name);
          final fade = tester.widget<AnimatedOpacity>(
            find.byType(AnimatedOpacity),
          );
          expect(fade.opacity, closeTo(0.52, 0.01), reason: skin.name);
          expect(tester.takeException(), isNull);
        }

        // Khi đang xử lý (busy=true) chỉ bật vầng sáng ngọc mềm phía sau đầu, vẫn không cắt ClipOval hay tạo Container.
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SaraArticulatoryView(
                  rig: ArticulatoryRig7.sil,
                  skinOverride: MascotSkin.in4upSignature,
                  busy: true,
                  size: 54,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(ClipOval), findsNothing);
        expect(find.byType(Container), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('i18n 7 diện mạo linh vật (không lộ tiếng Việt khi locale != vi)', () {
    const sources = <String>[
      'Diện mạo linh vật',
      'Đổi diện mạo linh vật',
      'Chọn diện mạo yêu thích cho Sara & I4U: từ bộ đôi sứ ngọc tĩnh tại đến bộ bốn ấm áp gần Đời thấm Đạo.',
      'Phiên bản thân thiện đại chúng (Đời & Đạo)',
      'Cậu bé tóc sen',
      'Nguyên mẫu mặc định · cánh sen xanh ngọc & trắng ngà',
      'Cậu bé tóc sen nước',
      'Cánh sen nước trong suốt phát sáng nhụy vàng',
      'In4Up Không Nền',
      'Không nền',
      'Gọn thoáng không che chữ · búp mũi tên Bồ Đề ngọc vàng & tai nghe kính',
      'Sara Bồ Đề',
      'Đời & Đạo',
      'Bạn học tai nghe Hi-Fi ấm áp cài lá Bồ Đề vàng',
      'Mầm sương nắng',
      'Đại chúng',
      'Giọt nắng kem đào · lá Bồ Đề nâng nụ sen vàng',
      'Tiểu đồng sen hồng',
      'Sen hồng ấm',
      'Tiểu đồng hồng hào · tóc cánh sen hồng & gương sen',
      'Mitta Bồ Đề',
      'Trò chuyện',
      'Bạn nam hoodie trắng · tai nghe có mic cần & lá Bồ Đề vàng',
      'Đang dùng',
    ];

    test('dịch đủ cho en, hi, zh, zh_TW, si, my, th, ja, fr', () {
      for (final locale in [
        'en',
        'hi',
        'zh',
        'zh_TW',
        'si',
        'my',
        'th',
        'ja',
        'fr',
      ]) {
        for (final src in sources) {
          final translated = AppUITranslations.translate(src, locale);
          expect(
            translated,
            isNot(equals(src)),
            reason: 'Chuỗi "$src" chưa dịch cho locale=$locale',
          );
        }
      }
    });
  });
}
