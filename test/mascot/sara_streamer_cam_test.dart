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
        'ẩn nút mặt cắt dọc trên màn thường (showSagittalToggle: false) và tự mờ thanh icon sau 3.4s nghỉ, chạm vào hiện lại',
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

      // Màn thường không hiện nút X-Ray dọc nhưng vẫn có nút làm mờ icon giọt nước.
      expect(find.byKey(const Key('mascot-cam-xray-btn')), findsNothing);
      expect(find.byKey(const Key('mascot-cam-ghost-btn')), findsOneWidget);

      // Sau >3.4s không chạm, thanh icon tự mờ hoàn toàn và bật IgnorePointer.
      await tester.pump(const Duration(milliseconds: 3600));
      await tester.pump(const Duration(milliseconds: 350));
      final fadedIgnore = tester.widget<IgnorePointer>(
        find.ancestor(
          of: find.byKey(const Key('mascot-cam-ghost-btn')),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(fadedIgnore.ignoring, isTrue);

      // Chạm nhẹ đánh thức thanh icon mà chưa nhảy vào chat ngay nhịp đầu.
      await tester.tap(find.byType(MascotBubble));
      await tester.pump(const Duration(milliseconds: 350));
      expect(chatTapped, 0);
      final wokeIgnore = tester.widget<IgnorePointer>(
        find.ancestor(
          of: find.byKey(const Key('mascot-cam-ghost-btn')),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(wokeIgnore.ignoring, isFalse);
    });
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
