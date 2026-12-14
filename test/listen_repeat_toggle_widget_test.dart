// test/listen_repeat_toggle_widget_test.dart
//
// LISTEN-REPEAT-001 (THU-18) — nút lặp ba trạng thái trên hàng điều khiển
// tab Nghe: icon/nhãn theo trạng thái, vùng chạm ≥48 dp, màn hẹp chuyển
// hàng phụ và text lớn không tràn.

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/repeat_mode.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/listen_mode/listen_mode_control_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

/// Đăng ký vào `listen_queue_widget_test.dart` — ma trận CI chỉ chạy file
/// liệt kê sẵn và workflow là nam châm. Nhóm ngoài cùng để setUp/tearDown
/// chỉ áp cho nhóm test này, không ảnh hưởng test của file host.
void main() => registerListenRepeatToggleWidgetTests();

void registerListenRepeatToggleWidgetTests() {
  group('LISTEN-REPEAT-001 — nút lặp ba trạng thái', () {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeQueueAudio audio;
  late FakeQueueStorage storage;
  late PlayerProvider player;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    audio = FakeQueueAudio();
    storage = FakeQueueStorage();
    player = PlayerProvider(
      audioService: audio,
      storage: storage,
      // History writes có test riêng; seam này giữ I/O nền ra khỏi
      // fakeAsync zone của widget test (pattern listen_queue_widget_test).
      recordRecentAudio: (_) async {},
      initializeSttService: false,
      loadCachedLrc: false,
    );
  });

  tearDown(() {
    player.dispose();
  });

  /// MediaQuery nằm trong `home` (cùng pattern cabin/karaoke test) để ghim
  /// text scale cho subtree; Scaffold body nhận constraint cửa sổ test 800×600,
  /// còn chiều rộng hàng do test tự siết bằng SizedBox.
  ///
  /// `Consumer` bọc ngoài mô phỏng đúng đường rebuild production
  /// (`Consumer2<PlayerProvider, …>` bọc `_CorePlayerControls`): nút lặp
  /// không tự subscribe — nó đọc `repeatMode` khi cha rebuild.
  Widget pumpTree(Widget Function(PlayerProvider player) build,
      {TextScaler? scaler}) {
    return ChangeNotifierProvider<PlayerProvider>.value(
      value: player,
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: scaler ?? TextScaler.noScaling),
          child: Scaffold(
            body: Center(
              child: Consumer<PlayerProvider>(
                builder: (_, p, __) => build(p),
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('nút lặp ba trạng thái', () {
    testWidgets('một chạm vòng: tắt → một bài → toàn danh sách → tắt',
        (tester) async {
      await tester.pumpWidget(pumpTree((p) => SeekAndPlayRow(player: p)));
      await tester.pump();

      // Trạng thái tắt: icon repeat thường, nhãn "Không lặp".
      expect(player.repeatMode, RepeatMode.off);
      expect(find.byTooltip('No repeat'), findsOneWidget);
      expect(find.byIcon(Icons.repeat), findsOneWidget);
      expect(find.byIcon(Icons.repeat_one), findsNothing);

      // → lặp một bài: icon repeat_one + badge "1".
      await tester.tap(find.byKey(RepeatToggleButton.buttonKey));
      await tester.pump();
      expect(player.repeatMode, RepeatMode.one);
      expect(find.byTooltip('Repeat one'), findsOneWidget);
      expect(find.byIcon(Icons.repeat_one), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      // → lặp toàn danh sách: icon repeat + badge "∞".
      await tester.tap(find.byKey(RepeatToggleButton.buttonKey));
      await tester.pump();
      expect(player.repeatMode, RepeatMode.all);
      expect(find.byTooltip('Repeat entire queue'), findsOneWidget);
      expect(find.byIcon(Icons.repeat), findsOneWidget);
      expect(find.text('∞'), findsOneWidget);
      expect(find.byIcon(Icons.repeat_one), findsNothing);

      // → tắt: badge biến mất, về icon trung tính.
      await tester.tap(find.byKey(RepeatToggleButton.buttonKey));
      await tester.pump();
      expect(player.repeatMode, RepeatMode.off);
      expect(find.byTooltip('No repeat'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      expect(find.text('∞'), findsNothing);
    });

    testWidgets('năm nút vận chuyển cũ còn nguyên và nút lặp ≥48 dp',
        (tester) async {
      await tester.pumpWidget(pumpTree((p) => SeekAndPlayRow(player: p)));
      await tester.pump();

      for (final icon in [
        Icons.skip_previous,
        Icons.replay_10,
        Icons.play_arrow,
        Icons.forward_10,
        Icons.skip_next,
      ]) {
        expect(find.byIcon(icon), findsOneWidget, reason: '$icon bị mất');
      }

      final repeatSize =
          tester.getSize(find.byKey(RepeatToggleButton.buttonKey));
      expect(repeatSize.width, greaterThanOrEqualTo(48.0));
      expect(repeatSize.height, greaterThanOrEqualTo(48.0));
      // Đo nút (IconButton) bọc icon, không đo icon 26 dp bên trong.
      Finder buttonOf(IconData icon) => find.ancestor(
            of: find.byIcon(icon),
            matching: find.byType(IconButton),
          );
      expect(
        tester.getSize(buttonOf(Icons.skip_previous)).width,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester.getSize(buttonOf(Icons.skip_next)).width,
        greaterThanOrEqualTo(48.0),
      );
    });

    testWidgets('màn hẹp (300 dp): nút lặp xuống hàng phụ, không tràn',
        (tester) async {
      // 300 < 252 + 4 + 48 = 304 ⇒ phải chuyển sang hàng phụ thay vì chen
      // ép làm 5 nút cũ hẹp vùng chạm.
      await tester.pumpWidget(pumpTree(
        (p) => SizedBox(
          width: 300,
          child: SeekAndPlayRow(player: p),
        ),
      ));
      await tester.pump();

      // Không tràn: lỗi overflow sẽ làm test đỏ ngay khi pump.
      expect(tester.takeException(), isNull);

      // Đủ sáu nút, nút lặp vẫn ≥48 dp.
      expect(find.byKey(RepeatToggleButton.buttonKey), findsOneWidget);
      expect(
        tester.getSize(find.byKey(RepeatToggleButton.buttonKey)).width,
        greaterThanOrEqualTo(48.0),
      );
      for (final icon in [
        Icons.skip_previous,
        Icons.replay_10,
        Icons.play_arrow,
        Icons.forward_10,
        Icons.skip_next,
      ]) {
        expect(find.byIcon(icon), findsOneWidget, reason: '$icon bị mất');
      }

      // Chuyển trạng thái được ở hàng phụ.
      await tester.tap(find.byKey(RepeatToggleButton.buttonKey));
      await tester.pump();
      expect(player.repeatMode, RepeatMode.one);
      expect(find.byTooltip('Repeat one'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('text scale 2.0 (màn hẹp) không tràn, nút vẫn bấm được',
        (tester) async {
      await tester.pumpWidget(pumpTree(
        (p) => SizedBox(
          width: 300,
          child: SeekAndPlayRow(player: p),
        ),
        scaler: TextScaler.linear(2.0),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(RepeatToggleButton.buttonKey));
      await tester.pump();
      expect(player.repeatMode, RepeatMode.one);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(RepeatToggleButton.buttonKey)).width,
        greaterThanOrEqualTo(48.0),
      );
    });
  });
  });
}
