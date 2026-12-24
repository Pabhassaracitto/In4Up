// test/listen_ab_advance_widget_test.dart
//
// LISTEN-AB-CONTEXT-001 (THƯ-39) — lặp A–B tự chọn câu hoặc khoảng qua đường
// PLAYER + UI PRODUCTION (`ABLoopControls`), không chỉ hàm thuần.
//
// Fail-trước trên mã PSRC-275: vùng A–B nằm trọn trong một câu mà không chạm
// biên mốc nào (trong sai số 50 ms) bị rơi về khoảng thời gian dù đã có lời —
// đúng lỗi owner báo. Ca "trong câu" + "lòng câu cuối" ĐỎ trước khi sửa,
// XANH sau; ca đúng biên / không lời là chốt hồi quy giữ nguyên hành vi cũ.
//
// Đăng ký vào `listen_queue_widget_test.dart` — ma trận CI chỉ chạy các file
// liệt kê sẵn và workflow là nam châm (không thêm được).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/widgets/ab_loop_controls.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

void main() => registerListenAbAdvanceWidgetTests();

void registerListenAbAdvanceWidgetTests() {
  group('LISTEN-AB-CONTEXT-001 — lặp tiếp qua UI production', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    late FakeQueueAudio audio;
    late FakeQueueStorage storage;
    late PlayerProvider player;
    late UnderstandProvider understand;

    Duration s(num seconds) =>
        Duration(milliseconds: (seconds * 1000).round());

    List<LrcLine> linesAt(List<num> seconds) => [
          for (final sec in seconds)
            LrcLine(timestamp: s(sec), text: 'Câu mốc $sec'),
        ];

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      audio = FakeQueueAudio();
      storage = FakeQueueStorage();
      understand = UnderstandProvider();
      player = PlayerProvider(
        understandProvider: understand,
        audioService: audio,
        storage: storage,
        recordRecentAudio: (_) async {},
        initializeSttService: false,
        loadCachedLrc: false,
      );
    });

    tearDown(() {
      player.dispose();
      understand.dispose();
    });

    Future<void> pumpControls(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<UnderstandProvider>.value(
                value: understand),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: ABLoopControls()),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> loadTrackWithLoop(
      WidgetTester tester,
      Duration a,
      Duration b, {
      List<LrcLine> lines = const [],
    }) async {
      await player.startQueue([
        AudioQueueItem(source: 'https://example.test/ab.mp3', title: 'ab'),
      ]);
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
      if (lines.isNotEmpty) understand.loadLrcLines(lines);
      player.setLoop(a, b, startImmediately: false);
      await pumpControls(tester);
    }

    final advanceIcon = find.byIcon(Icons.subdirectory_arrow_right_rounded);

    testWidgets('A–B nằm trọn trong câu (12–18, mốc 10/20) ⇒ bấm lặp tiếp '
        'ra đúng câu kế 20–30', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));

      expect(advanceIcon, findsOneWidget);
      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));
    });

    testWidgets('A–B đúng biên 10–20 ⇒ 20–30 (giữ hành vi cũ)', (tester) async {
      await loadTrackWithLoop(tester, s(10), s(20),
          lines: linesAt([0, 10, 20, 30, 40]));

      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));
    });

    testWidgets('không lời: 5–8 ⇒ 8–11 theo đúng khoảng B−A',
        (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(8));
      expect(player.loopEnd, s(11));
    });

    testWidgets('A–B trong lòng câu cuối (42–48) ⇒ giữ nguyên vùng, '
        'không lặng lẽ nhảy theo khoảng', (tester) async {
      await loadTrackWithLoop(tester, s(42), s(48),
          lines: linesAt([0, 10, 20, 30, 40]));

      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(42));
      expect(player.loopEnd, s(48));
    });
  });
}
