// test/mascot/sara_streamer_cam_test.dart
//
// Kiểm thử widget & i18n cho cơ chế Khung nhân vật kiểu Streamer (`MascotBubble`,
// `MascotStreamerDock`, `MascotStreamerCamConfigCard`, `showSaraLiveStageSheet` —
// PLAN-065 / ADR-0080):
//   * Bong bóng nhỏ (`orb`) phóng tay lên `streamerM` -> `streamerL` -> thu gọn.
//   * Tự động bung lên `streamerM` khi `TtsLipSyncCoordinator` phát tiếng nói
//     và tự thu gọn sau 1.4s khi dứt câu (không treo `pumpAndSettle`).
//   * Kéo thả `MascotStreamerDock` tự hút nam châm sang góc mới.
//   * Mở `showSaraLiveStageSheet` hiển thị đồng thời Trực diện HD + Mặt cắt lưỡi
//     X-Ray + `PhonemeScrubber`.
//   * 100% chuỗi UI mới dịch đủ 9 ngôn ngữ (không lộ tiếng Việt khi locale != vi).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_skin_preference.dart';
import 'package:in4up/features/mascot/mascot_stage_preference.dart';
import 'package:in4up/features/mascot/widgets/mascot_bubble.dart';
import 'package:in4up/features/mascot/widgets/sara_live_stage_sheet.dart';

void main() {
  setUp(() {
    MascotSkinPreference.instance.debugReset(skin: MascotSkin.saraBodhiGirl);
    MascotStagePreference.instance.debugReset();
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  group('MascotBubble Streamer Cam & Auto-Bloom', () {
    testWidgets(
      'phóng tay từ bong bóng nhỏ → Streamer vừa → bật X-Ray & Nhìn xuyên → thu gọn',
      (tester) async {
        final coord = TtsLipSyncCoordinator();
        addTearDown(coord.dispose);

        var chatTapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  MascotStreamerDock(
                    child: MascotBubble(
                      onTap: () => chatTapped++,
                      coordinator: coord,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        // Ban đầu ở dạng bong bóng nhỏ, có nút phóng nhanh `mascot-orb-expand-btn`.
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_m')),
          findsNothing,
        );
        expect(find.byKey(const Key('mascot-orb-expand-btn')), findsOneWidget);

        // Bấm nút phóng -> bung lên khung Streamer M (136 dp).
        await tester.tap(find.byKey(const Key('mascot-orb-expand-btn')));
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.mode, MascotCamMode.streamerM);
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_m')),
          findsOneWidget,
        );

        // Bật chế độ nhìn xuyên nền (Ghost Peek).
        await tester.tap(find.byKey(const Key('mascot-cam-ghost-btn')));
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.ghostPeek, isTrue);

        // Đổi sang mặt cắt dọc lưỡi - răng ngay trên khung Streamer.
        await tester.tap(find.byKey(const Key('mascot-cam-xray-btn')));
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is SaraArticulatoryView &&
                w.mode == SaraArticulatoryMode.sagittal,
          ),
          findsOneWidget,
        );

        // Bấm phóng tiếp -> Streamer L (188 dp) -> Streamer XL (248 dp).
        await tester.tap(find.byKey(const Key('mascot-cam-size-btn')));
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.mode, MascotCamMode.streamerL);
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_l')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('mascot-cam-size-btn')));
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.mode, MascotCamMode.streamerXL);
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_xl')),
          findsOneWidget,
        );

        // Thu gọn lại về bong bóng nhỏ.
        await tester.tap(find.byKey(const Key('mascot-cam-collapse-btn')));
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.mode, MascotCamMode.orb);
        expect(chatTapped, 0);
      },
    );

    testWidgets(
      'tự động bung khung Streamer khi Sara cất tiếng nói và tự thu gọn khi dứt câu',
      (tester) async {
        final coord = TtsLipSyncCoordinator();
        final posCtrl = StreamController<Duration>.broadcast();
        addTearDown(() async {
          coord.dispose();
          await posCtrl.close();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  MascotStreamerDock(
                    child: MascotBubble(
                      onTap: () {},
                      coordinator: coord,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_m')),
          findsNothing,
        );

        // Bắt đầu phát tiếng nói -> tự bung lên Streamer Cam M kèm trạng thái LIVE!
        await coord.startMediaUtterance(
          text: 'Hello pronunciation learner',
          language: 'en-US',
          epoch: 1,
          isEpochValid: () => true,
          positionStream: posCtrl.stream,
        );
        posCtrl.add(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_m')),
          findsOneWidget,
        );
        expect(find.text('LIVE'), findsOneWidget);

        // Ngừng nói -> sau 1.4s tự thu gọn lại thành bong bóng nhỏ.
        coord.onStopped();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pump();
        expect(
          find.byKey(const Key('mascot-streamer-cam-streamer_m')),
          findsNothing,
        );
      },
    );

    testWidgets('kéo thả MascotStreamerDock hút nam châm sang góc trên-trái',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Scaffold(
              body: Stack(
                children: [
                  MascotStreamerDock(
                    child: MascotBubble(
                      onTap: () {},
                      coordinator: coord,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(MascotStagePreference.instance.corner, MascotCamCorner.bottomRight);

      // Kéo mạnh từ dưới-phải sang trên-trái màn hình.
      await tester.drag(
        find.byType(MascotBubble),
        const Offset(-300, -520),
      );
      await tester.pumpAndSettle();
      expect(MascotStagePreference.instance.corner, MascotCamCorner.topLeft);
    });

    testWidgets(
        'ẩn nút mặt cắt dọc trên màn thường (showSagittalToggle: false), dịu nền sau 8s nghỉ mà KHÔNG khóa hay làm mất nút',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      await MascotStagePreference.instance.setMode(MascotCamMode.streamerM);
      var chatTapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                MascotStreamerDock(
                  child: MascotBubble(
                    onTap: () => chatTapped++,
                    coordinator: coord,
                    showSagittalToggle: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // Màn thường không hiện nút X-Ray dọc nhưng vẫn có đủ các nút điều khiển ≥ 48×48.
      expect(find.byKey(const Key('mascot-cam-xray-btn')), findsNothing);
      expect(find.byKey(const Key('mascot-cam-ghost-btn')), findsOneWidget);

      // Trước mốc 8s (vd 4s): thanh điều khiển vẫn sáng rõ 100% để người dùng thong thả thao tác.
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 300));
      var hudOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const Key('mascot-cam-hud-opacity')),
      );
      expect(hudOpacity.opacity, closeTo(1.0, 1e-5));

      // Sau >8s không chạm và không có focus: chỉ dịu xuống kHudCalmOpacity (0.42),
      // TUYỆT ĐỐI không bật IgnorePointer khóa cảm ứng và không ẩn về 0.0.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 350));
      hudOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const Key('mascot-cam-hud-opacity')),
      );
      expect(hudOpacity.opacity, closeTo(MascotBubble.kHudCalmOpacity, 1e-5));
      expect(
        find.ancestor(
          of: find.byKey(const Key('mascot-cam-ghost-btn')),
          matching: find.byWidgetPredicate(
            (w) => w is IgnorePointer && w.ignoring,
          ),
        ),
        findsNothing,
      );

      // Ngay cả khi đang ở trạng thái dịu nền, bấm nút HUD ăn ngay ở nhịp đầu tiên
      // và đồng thời đánh thức thanh công cụ sáng 1.0 trở lại.
      await tester.tap(find.byKey(const Key('mascot-cam-ghost-btn')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(MascotStagePreference.instance.ghostPeek, isTrue);
      hudOpacity = tester.widget<AnimatedOpacity>(
        find.byKey(const Key('mascot-cam-hud-opacity')),
      );
      expect(hudOpacity.opacity, closeTo(1.0, 1e-5));

      // Bấm vào nhân vật mở hội thoại ngay mà không nuốt nhịp chạm đầu.
      await tester.tap(find.byKey(const Key('mascot-cam-avatar-btn')));
      await tester.pump();
      expect(chatTapped, 1);
    });

    testWidgets(
      'đảm bảo hit target ≥ 48×48 logical px, Semantics screen reader và điều hướng bàn phím Tab/Enter/Space giữ thanh công cụ không tự mờ',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final coord = TtsLipSyncCoordinator();
          addTearDown(coord.dispose);

        var chatTapped = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  MascotStreamerDock(
                    child: MascotBubble(
                      onTap: () => chatTapped++,
                      coordinator: coord,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        // 1. Ở chế độ bong bóng nhỏ (orb): cả avatar và nút phóng đều ≥ 48×48 và không chồng lấn.
        final orbAvatarSize =
            tester.getSize(find.byKey(const Key('mascot-orb-avatar-btn')));
        final orbExpandSize =
            tester.getSize(find.byKey(const Key('mascot-orb-expand-btn')));
        expect(orbAvatarSize.width, greaterThanOrEqualTo(48.0));
        expect(orbAvatarSize.height, greaterThanOrEqualTo(48.0));
        expect(orbExpandSize.width, greaterThanOrEqualTo(48.0));
        expect(orbExpandSize.height, greaterThanOrEqualTo(48.0));
        final orbAvatarRect =
            tester.getRect(find.byKey(const Key('mascot-orb-avatar-btn')));
        final orbExpandRect =
            tester.getRect(find.byKey(const Key('mascot-orb-expand-btn')));
        expect(
          orbAvatarRect.deflate(0.5).overlaps(orbExpandRect.deflate(0.5)),
          isFalse,
        );

        // Kích hoạt nút phóng bằng hành động Semantics (mô phỏng VoiceOver / TalkBack).
        final expandSemId = tester
            .getSemantics(find.byKey(const Key('mascot-orb-expand-btn')))
            .id;
        tester.binding.pipelineOwner.semanticsOwner!
            .performAction(expandSemId, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.mode, MascotCamMode.streamerM);

        // 2. Ở chế độ Streamer M: đo kích thước vùng chạm ≥ 48×48 cho cả avatar & 4 nút HUD.
        const hudKeys = <Key>[
          Key('mascot-cam-xray-btn'),
          Key('mascot-cam-ghost-btn'),
          Key('mascot-cam-size-btn'),
          Key('mascot-cam-collapse-btn'),
        ];
        final camAvatarSize =
            tester.getSize(find.byKey(const Key('mascot-cam-avatar-btn')));
        expect(camAvatarSize.width, greaterThanOrEqualTo(48.0));
        expect(camAvatarSize.height, greaterThanOrEqualTo(48.0));

        final hudRects = <Rect>[];
        for (final key in hudKeys) {
          final finder = find.byKey(key);
          final sz = tester.getSize(finder);
          expect(sz.width, greaterThanOrEqualTo(48.0), reason: '$key width');
          expect(sz.height, greaterThanOrEqualTo(48.0), reason: '$key height');

          final sem = tester.widget<Semantics>(finder);
          expect(sem.properties.button, isTrue, reason: '$key isButton');
          expect(sem.properties.enabled, isTrue, reason: '$key isEnabled');
          expect(sem.properties.focusable, isTrue, reason: '$key isFocusable');
          expect(sem.properties.label, isNotNull, reason: '$key label');
          expect(sem.properties.label!.trim(), isNotEmpty, reason: '$key label');
          expect(sem.properties.onTap, isNotNull, reason: '$key semantics tap');

          final rect = tester.getRect(finder);
          for (final prev in hudRects) {
            expect(
              rect.deflate(0.5).overlaps(prev.deflate(0.5)),
              isFalse,
              reason: '$key không được chồng lấn nút kế bên',
            );
          }
          hudRects.add(rect);
        }

        final avatarRect = tester.getRect(
          find.byKey(const Key('mascot-cam-avatar-btn')),
        );
        final hudRect = tester.getRect(
          find.byKey(const Key('mascot-cam-hud-opacity')),
        );
        expect(avatarRect.center.dx, closeTo(hudRect.center.dx, 0.5));

        // Trạng thái toggled của Semantics phản ánh đúng trạng thái bật/tắt.
        expect(
          tester
              .widget<Semantics>(find.byKey(const Key('mascot-cam-xray-btn')))
              .properties
              .toggled,
          isFalse,
        );
        expect(
          tester
              .widget<Semantics>(find.byKey(const Key('mascot-cam-ghost-btn')))
              .properties
              .toggled,
          isFalse,
        );

        // 3. Điều hướng bàn phím thuần túy: Tab qua avatar -> X-Ray -> Ghost Peek,
        //    bấm Enter / Space kích hoạt công cụ và giữ thanh công cụ sáng 1.0 suốt >12s.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab); // mascot-cam-avatar-btn
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(chatTapped, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab); // mascot-cam-xray-btn
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Semantics>(find.byKey(const Key('mascot-cam-xray-btn')))
              .properties
              .toggled,
          isTrue,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab); // mascot-cam-ghost-btn
        await tester.pump();
        expect(
          tester
              .widget<Semantics>(find.byKey(const Key('mascot-cam-ghost-btn')))
              .properties
              .focused,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.ghostPeek, isTrue);
        expect(
          tester
              .widget<Semantics>(find.byKey(const Key('mascot-cam-ghost-btn')))
              .properties
              .toggled,
          isTrue,
        );

        // Đang giữ focus bàn phím trên HUD: dù trôi qua 12 giây (> 8s timeout),
        // thanh công cụ vẫn sáng 1.0 và bấm Space vẫn điều khiển được ngay.
        await tester.pump(const Duration(seconds: 12));
        await tester.pump(const Duration(milliseconds: 350));
        final focusedOpacity = tester.widget<AnimatedOpacity>(
          find.byKey(const Key('mascot-cam-hud-opacity')),
        );
        expect(focusedOpacity.opacity, closeTo(1.0, 1e-5));
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(MascotStagePreference.instance.ghostPeek, isFalse);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'màn hẹp 320px + chữ phóng 200% + accessibleNavigation & màn siêu hẹp 220px không tràn khung và vẫn giữ vùng chạm ≥ 48×48',
      (tester) async {
        final coord = TtsLipSyncCoordinator();
        final posCtrl = StreamController<Duration>.broadcast();
        addTearDown(() async {
          coord.dispose();
          await posCtrl.close();
        });

        await MascotStagePreference.instance.setMode(MascotCamMode.streamerM);

        // 1. Màn hẹp 320×568 + cỡ chữ 200% + accessibleNavigation=true khi đang LIVE.
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(2.0),
                accessibleNavigation: true,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    MascotStreamerDock(
                      child: MascotBubble(
                        onTap: () {},
                        coordinator: coord,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await coord.startMediaUtterance(
          text: 'Internationalization pronunciation',
          language: 'en-US',
          epoch: 1,
          isEpochValid: () => true,
          positionStream: posCtrl.stream,
        );
        posCtrl.add(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);

        for (final key in const <Key>[
          Key('mascot-cam-xray-btn'),
          Key('mascot-cam-ghost-btn'),
          Key('mascot-cam-size-btn'),
          Key('mascot-cam-collapse-btn'),
        ]) {
          final sz = tester.getSize(find.byKey(key));
          expect(sz.width, greaterThanOrEqualTo(48.0), reason: '320px $key w');
          expect(sz.height, greaterThanOrEqualTo(48.0), reason: '320px $key h');
        }

        // Khi dừng nói và qua >12s với accessibleNavigation=true, thanh nút vẫn sáng 1.0.
        coord.onStopped();
        await tester.pump(const Duration(seconds: 12));
        await tester.pump(const Duration(milliseconds: 350));
        final a11yOpacity = tester.widget<AnimatedOpacity>(
          find.byKey(const Key('mascot-cam-hud-opacity')),
        );
        expect(a11yOpacity.opacity, closeTo(1.0, 1e-5));
        expect(tester.takeException(), isNull);

        // 2. Màn chia đôi siêu hẹp 220×568: Wrap tự xuống dòng 2×2 thay vì thu nhỏ nút.
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(220, 568),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    MascotStreamerDock(
                      child: MascotBubble(
                        onTap: () {},
                        coordinator: coord,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        for (final key in const <Key>[
          Key('mascot-cam-xray-btn'),
          Key('mascot-cam-ghost-btn'),
          Key('mascot-cam-size-btn'),
          Key('mascot-cam-collapse-btn'),
        ]) {
          final sz = tester.getSize(find.byKey(key));
          expect(sz.width, greaterThanOrEqualTo(48.0), reason: '220px $key w');
          expect(sz.height, greaterThanOrEqualTo(48.0), reason: '220px $key h');
        }
      },
    );
  });

  group('showSaraLiveStageSheet & MascotStreamerCamConfigCard', () {
    testWidgets(
      'mở Sân khấu Sara cận cảnh hiển thị cả Trực diện HD, Mặt cắt lưỡi X-Ray và thanh âm vị',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: MascotStreamerCamConfigCard(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open-sara-live-stage-btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('sara-live-stage-sheet')), findsOneWidget);
        expect(find.byKey(const Key('sara-live-stage-avatar')), findsOneWidget);
        expect(find.byKey(const Key('sara-live-stage-xray')), findsOneWidget);
        expect(find.byType(PhonemeScrubber), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('i18n PLAN-065 (không lộ tiếng Việt khi locale != vi)', () {
    const sources = <String>[
      'Bong bóng nhỏ',
      'Streamer vừa',
      'Streamer lớn',
      'Streamer đại',
      'Mặt cắt lưỡi – răng',
      'Nhìn xuyên nền',
      'Phóng khung Streamer Sara',
      'Phóng lớn hơn',
      'Sân khấu Sara cận cảnh',
      'Thu gọn về bong bóng',
      'Chạm hình Sara để đổi Trực diện ↔ Mặt cắt lưỡi. Bấm loa ở tin nhắn bất kỳ để quan sát khẩu hình thật.',
      'Khung Streamer & Khẩu hình 3D',
      'Khung cận cảnh khẩu hình Sara',
      'Khẩu hình',
      'Luyện chậm 0.65×',
      'Bình thường thu gọn thành bong bóng nhỏ; tự mở rộng khi phát giọng đọc rồi thu lại khi dứt câu.',
      'Chạm thanh âm vị hoặc bấm Đọc để xem khẩu hình',
      'Chậm 0.65× soi miệng',
      'Câu luyện khẩu hình',
      'Khung nhân vật kiểu Streamer',
      'Khẩu hình 3D & cử chỉ trực tiếp · hoạt động 100% ngoại tuyến',
      'Lưỡi – răng',
      'Phóng lớn Sara như cửa sổ bình luận viên góc màn hình; kéo thả sang 4 góc để không che bài học.',
      'Tự bung khung Streamer khi Sara nói',
      'Đọc chuẩn 1.0×',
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
