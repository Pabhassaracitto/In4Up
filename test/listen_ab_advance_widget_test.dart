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
import 'package:in4up/models/loop_advance.dart';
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

    Future<void> pumpControls(
      WidgetTester tester, {
      double width = 800,
      double textScale = 1.0,
      bool showModeIndicator = true,
      bool compact = false,
    }) async {
      tester.view.physicalSize = Size(width, 1600);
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
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ABLoopControls(
                    showModeIndicator: showModeIndicator,
                    compact: compact,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    final advanceIcon = find.byIcon(Icons.subdirectory_arrow_right_rounded);

    Future<void> loadTrackWithLoop(
      WidgetTester tester,
      Duration a,
      Duration b, {
      List<LrcLine> lines = const [],
      double width = 800,
      double textScale = 1.0,
      bool showModeIndicator = true,
      bool compact = false,
    }) async {
      // Đừng `await startQueue` thẳng trong fakeAsync: load hoàn tất qua
      // microtask/timer thật ⇒ treo tới timeout (pattern pumpQueue của
      // listen_queue_widget_test). Chạy nền + runAsync/pump tới khi queue idle.
      final started = player.startQueue([
        AudioQueueItem(source: 'https://example.test/ab.mp3', title: 'ab'),
      ]);
      for (var attempt = 0; attempt < 30; attempt++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 10));
        if (!player.isQueueLoading) break;
      }
      expect(await started, isTrue);
      if (lines.isNotEmpty) understand.loadLrcLines(lines);
      player.setLoop(a, b, startImmediately: false);
      await pumpControls(
        tester,
        width: width,
        textScale: textScale,
        showModeIndicator: showModeIndicator,
        compact: compact,
      );
    }

    Finder modeChip(String mode) =>
        find.byKey(ValueKey<String>('loop-advance-mode-$mode'));

    bool advanceButtonEnabled(WidgetTester tester) {
      final detector = tester.widget<GestureDetector>(
        find
            .ancestor(
              of: advanceIcon,
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      return detector.onTap != null;
    }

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

    testWidgets('ba lựa chọn hiển thị đủ; Tự động trong câu ⇒ nhãn + '
        'trạng thái theo câu', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));

      expect(find.text('Automatic'), findsOneWidget);
      expect(find.text('By sentence'), findsWidgets);
      expect(find.text('By interval'), findsOneWidget);
      expect(find.text('Repeat next sentence'), findsOneWidget);
      expect(find.text('Will repeat by sentence'), findsOneWidget);
      expect(advanceButtonEnabled(tester), isTrue);
    });

    testWidgets('chọn Theo khoảng: có lời vẫn lặp theo khoảng', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));

      await tester.ensureVisible(modeChip('interval'));
      await tester.tap(modeChip('interval'));
      await tester.pump();

      expect(find.text('Will repeat by interval'), findsOneWidget);
      expect(find.text('Repeat next segment'), findsOneWidget);

      await tester.tap(advanceIcon);
      await tester.pump();
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    testWidgets('chọn Theo câu mà không có lời hợp lệ: nút vô hiệu hóa + '
        'báo rõ, bấm không di chuyển vùng giả', (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      await tester.ensureVisible(modeChip('sentence'));
      await tester.tap(modeChip('sentence'));
      await tester.pump();

      expect(
        find.text('By sentence: this track has no valid synced lyrics'),
        findsOneWidget,
      );
      expect(advanceButtonEnabled(tester), isFalse);

      await tester.tap(advanceIcon, warnIfMissed: false);
      await tester.pump();
      expect(player.loopStart, s(5));
      expect(player.loopEnd, s(8));
    });

    testWidgets('Tự động không lời: trạng thái báo rõ sẽ theo khoảng',
        (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      expect(
        find.text(
            'Will repeat by interval — no valid synced lyrics yet'),
        findsOneWidget,
      );
      expect(find.text('Repeat next segment'), findsOneWidget);
      expect(advanceButtonEnabled(tester), isTrue);
    });

    testWidgets('lòng câu cuối: trạng thái câu cuối + nút vô hiệu hóa',
        (tester) async {
      await loadTrackWithLoop(tester, s(42), s(48),
          lines: linesAt([0, 10, 20, 30, 40]));

      expect(
        find.text('Already at the last sentence of this track'),
        findsOneWidget,
      );
      expect(advanceButtonEnabled(tester), isFalse);
    });

    testWidgets('lời xuất hiện giữa phiên: báo ngắn một lần, không đổi vùng, '
        'lần bấm tiếp theo câu', (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));
      final seeksBefore = audio.seeks.length;

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text(
            'Synced lyrics are now available — the next repeat tap will follow sentences.'),
        findsOneWidget,
      );
      // Không tự seek, không đổi vùng đang lặp.
      expect(audio.seeks.length, seeksBefore);
      expect(player.loopStart, s(5));
      expect(player.loopEnd, s(8));

      // Lần bấm tiếp mới áp quy tắc theo câu: A=5 trong câu 0–10 ⇒ 10–20.
      await tester.tap(advanceIcon);
      await tester.pump();
      expect(player.loopStart, s(10));
      expect(player.loopEnd, s(20));
    });

    testWidgets('màn hẹp 360dp + chữ 200%: không tràn, chip vẫn bấm được',
        (tester) async {
      await loadTrackWithLoop(
        tester,
        s(12),
        s(18),
        lines: linesAt([0, 10, 20, 30, 40]),
        width: 360,
        textScale: 2.0,
        showModeIndicator: false,
        // Compact: bề mặt production thu gọn (ẩn slider khoảng lặng + bộ đếm
        // vòng) — chốt riêng bề mặt cụm lặp tiếp THƯ-39 ở màn hẹp/chữ lớn.
        compact: true,
      );

      expect(tester.takeException(), isNull);
      expect(modeChip('interval'), findsOneWidget);
      expect(modeChip('sentence'), findsOneWidget);
      expect(modeChip('auto'), findsOneWidget);

      await tester.ensureVisible(modeChip('interval'));
      await tester.tap(modeChip('interval'));
      await tester.pump();
      expect(player.loopAdvanceMode.name, 'interval');
      expect(tester.takeException(), isNull);
    });

    // ── Nghiệm thu Hub THƯ-39 (2026-12-24) ────────────────────────────────

    testWidgets('giữ số lần + khoảng lặng khác mặc định khi bấm lặp tiếp '
        'qua UI', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));
      player.setMaxLoopCount(5);
      player.setGapDuration(2);

      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(20));
      expect(player.maxLoopCount, 5);
      expect(player.gapDuration, 2.0);
    });

    testWidgets('mốc đơn: Tự động báo mốc chưa đủ tin cậy; Theo câu vô '
        'hiệu hóa + báo rõ', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18), lines: linesAt([10]));

      expect(
        find.text('Will repeat by interval — sentence markers are not '
            'reliable enough on this track'),
        findsOneWidget,
      );

      await tester.ensureVisible(modeChip('sentence'));
      await tester.tap(modeChip('sentence'));
      await tester.pump();

      expect(
        find.text('By sentence: sentence markers are not reliable enough '
            'on this track'),
        findsOneWidget,
      );
      expect(advanceButtonEnabled(tester), isFalse);
    });

    testWidgets('lời xuất hiện khi đang chọn Theo khoảng: thông báo theo '
        'khoảng, không hứa theo câu', (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));
      await tester.ensureVisible(modeChip('interval'));
      await tester.tap(modeChip('interval'));
      await tester.pump();

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Synced lyrics are now available — the next repeat tap '
            'will follow the interval.'),
        findsOneWidget,
      );
    });

    testWidgets('lời xuất hiện khi vùng ở câu cuối: thông báo câu cuối',
        (tester) async {
      await loadTrackWithLoop(tester, s(42), s(48));

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Synced lyrics are now available — the current region '
            'is in the last recognized sentence.'),
        findsOneWidget,
      );
    });

    testWidgets('lời rồi bị xóa trước post-frame: không báo sai',
        (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      understand.clear();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('đổi chế độ trước post-frame: thông báo theo chế độ mới',
        (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoopAdvanceMode(LoopAdvanceMode.interval);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Synced lyrics are now available — the next repeat tap '
            'will follow the interval.'),
        findsOneWidget,
      );
    });

    testWidgets('đổi bài trước post-frame: không báo lời của bài cũ',
        (tester) async {
      await loadTrackWithLoop(tester, s(5), s(8));

      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      final started = player.startQueue([
        AudioQueueItem(source: 'https://example.test/ab3.mp3', title: 'ef'),
      ]);
      for (var attempt = 0; attempt < 30; attempt++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        if (!player.isQueueLoading) break;
      }
      expect(await started, isTrue);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('đọc lại dữ liệu lúc bấm: lời bị xóa sau build ⇒ theo '
        'khoảng, không dùng mốc cũ', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));

      // Không pump: closure của lần build vẫn giữ lineStarts cũ — đường
      // production phải đọc lại nguồn tại thời điểm bấm.
      understand.clear();

      await tester.tap(advanceIcon);
      await tester.pump();

      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    testWidgets('đọc lại dữ liệu lúc bấm: đổi bài sau build ⇒ không dùng '
        'lời bài cũ', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18),
          lines: linesAt([0, 10, 20, 30, 40]));

      // Đổi bài + đặt vùng trên bài MỚI mà không pump (UI chưa rebuild).
      final started = player.startQueue([
        AudioQueueItem(source: 'https://example.test/ab2.mp3', title: 'cd'),
      ]);
      for (var attempt = 0; attempt < 30; attempt++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        if (!player.isQueueLoading) break;
      }
      expect(await started, isTrue);
      expect(player.currentSongPath, contains('ab2.mp3'));
      player.setLoop(s(12), s(18), startImmediately: false);

      await tester.tap(advanceIcon);
      await tester.pump();

      // Mốc của bài cũ tuyệt đối không được dùng cho bài mới.
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    // ── Nghiệm thu Hub vòng 2: lời từng phần qua UI ───────────────────────

    testWidgets('lời từng phần đang chạy [0,10]: trạng thái khoảng chưa '
        'đủ tin cậy, nút vẫn bấm được, không tuyên bố câu cuối',
        (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18));

      // Như callback partial của STT: nạp mốc nhưng khai báo chưa hoàn chỉnh.
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      await tester.pump();

      expect(
        find.text('Will repeat by interval — sentence markers are not '
            'reliable enough on this track'),
        findsOneWidget,
      );
      expect(advanceButtonEnabled(tester), isTrue);

      await tester.tap(advanceIcon);
      await tester.pump();
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    testWidgets('lời hoàn chỉnh về sau: không tự đổi vùng, lần bấm tiếp '
        'theo câu', (tester) async {
      await loadTrackWithLoop(tester, s(12), s(18));
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      await tester.pump();

      // STT hoàn tất và nạp toàn bộ lời — vùng đang lặp giữ nguyên.
      understand.loadLrcLines(linesAt([0, 10, 20, 30]));
      await tester.pump();
      expect(player.loopStart, s(12));
      expect(player.loopEnd, s(18));

      await tester.tap(advanceIcon);
      await tester.pump();
      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));
    });
  });
}
