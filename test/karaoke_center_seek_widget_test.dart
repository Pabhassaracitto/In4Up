// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — nút "phát dòng ở đường giữa" (tương tác).
//
// Kiểm HÀNH VI, không chỉ source-scan:
//   • mặc định TẮT ⇒ không đường, không nút (không đổi màn nào đang dùng);
//   • bật ⇒ có đường giữa + nút 44×44; bấm ⇒ gọi `onCenterSeek` đúng MỘT lần;
//   • CUỘN không bao giờ tự seek (chỉ bấm mới seek);
//   • dòng nằm giữa có mốc 0 ms ⇒ không gọi (không đoán mốc);
//   • tắt bám dòng ⇒ có nút "về dòng đang phát", bấm thì hiện lại dòng đang
//     phát; bật bám dòng ⇒ không có nút đó.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/widgets/karaoke_transcript_view.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

List<LrcLine> lyrics({int count = 40}) => List.generate(
      count,
      (index) => LrcLine(
        timestamp: Duration(seconds: index * 2),
        text: 'Dòng $index',
      ),
    );

Widget host({
  required List<LrcLine> lines,
  int current = 0,
  bool autoFollow = true,
  bool centerSeekEnabled = false,
  bool showReturnToCurrent = false,
  ValueChanged<LrcLine>? onCenterSeek,
  ValueChanged<LrcLine>? onLineTap,
  KaraokeStyle style = const KaraokeStyle(),
  Duration Function()? positionOf,
  bool Function()? playingOf,
}) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            height: 200,
            child: KaraokeTranscriptView(
              lines: lines,
              currentLineIndex: current,
              currentWordIndex: 0,
              wordsForLine: (index) => lines[index].words,
              style: style,
              autoFollow: autoFollow,
              compact: true,
              centerSeekEnabled: centerSeekEnabled,
              showReturnToCurrent: showReturnToCurrent,
              onCenterSeek: onCenterSeek,
              positionOf: positionOf,
              playingOf: playingOf,
              onLineTap: onLineTap ?? (_) {},
            ),
          ),
        ),
      ),
    );

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

const _centerLineKey = Key('karaoke-center-seek-line');
const _centerButtonKey = Key('karaoke-center-seek-button');
const _returnButtonKey = Key('karaoke-return-to-current');

void main() {
  testWidgets('mặc định TẮT ⇒ không có đường giữa, không có nút', (
    tester,
  ) async {
    await tester.pumpWidget(host(lines: lyrics()));

    expect(find.byKey(_centerLineKey), findsNothing);
    expect(find.byKey(_centerButtonKey), findsNothing);
    expect(find.byKey(_returnButtonKey), findsNothing);
  });

  testWidgets('bật ⇒ có đường giữa + nút; bấm gọi onCenterSeek ĐÚNG MỘT lần', (
    tester,
  ) async {
    final calls = <LrcLine>[];
    final lineTaps = <LrcLine>[];
    await tester.pumpWidget(
      host(
        lines: lyrics(),
        centerSeekEnabled: true,
        onCenterSeek: calls.add,
        onLineTap: lineTaps.add,
      ),
    );
    await settle(tester);

    expect(find.byKey(_centerLineKey), findsOneWidget);
    expect(find.byKey(_centerButtonKey), findsOneWidget);

    // Chuẩn chạm 44×44 (luật cứng của kho).
    final size = tester.getSize(find.byKey(_centerButtonKey));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(find.byKey(_centerButtonKey));
    await tester.pump();

    expect(calls, hasLength(1));
    expect(
      calls.single.timestamp,
      greaterThan(Duration.zero),
      reason: 'chỉ phát dòng có mốc THẬT',
    );
    expect(lineTaps, isEmpty, reason: 'nút giữa không được giả làm bấm dòng');
  });

  testWidgets('CUỘN không tự seek (không auto-seek khi cuộn)', (tester) async {
    final calls = <LrcLine>[];
    await tester.pumpWidget(
      host(
        lines: lyrics(),
        centerSeekEnabled: true,
        onCenterSeek: calls.add,
      ),
    );
    await settle(tester);

    await tester.drag(
      find.byType(ScrollablePositionedList),
      const Offset(0, -220),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(calls, isEmpty);
  });

  testWidgets('dòng giữa có mốc 0 ms ⇒ bấm không seek (không đoán mốc)', (
    tester,
  ) async {
    final calls = <LrcLine>[];
    // Mọi dòng đều 0 ms ⇒ không dòng nào có mốc thật để phát.
    final lines = List.generate(
      6,
      (index) => LrcLine(timestamp: Duration.zero, text: 'Dòng $index'),
    );
    await tester.pumpWidget(
      host(
        lines: lines,
        centerSeekEnabled: true,
        onCenterSeek: calls.add,
      ),
    );
    await settle(tester);

    await tester.tap(find.byKey(_centerButtonKey));
    await tester.pump();

    expect(calls, isEmpty);
  });

  testWidgets('tắt bám dòng ⇒ có nút về dòng đang phát, bấm thì hiện lại dòng '
      'đang phát', (tester) async {
    await tester.pumpWidget(
      host(
        lines: lyrics(),
        current: 0,
        autoFollow: false,
        showReturnToCurrent: true,
      ),
    );
    await settle(tester);

    // Cuộn xa khỏi dòng đang phát.
    await tester.drag(
      find.byType(ScrollablePositionedList),
      const Offset(0, -400),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.byKey(_returnButtonKey), findsOneWidget);

    await tester.tap(find.byKey(_returnButtonKey));
    await settle(tester);

    final currentItem = find.byKey(const ValueKey('karaoke-line-0'));
    expect(currentItem, findsOneWidget);
    expect(currentItem.hitTestable(), findsOneWidget);
  });

  testWidgets('TƯƠNG TÁC: hiệu ứng Bụi vàng + nút giữa cùng lúc — chữ vẫn đọc '
      'được, bấm nút vẫn phát dòng giữa', (tester) async {
    final calls = <LrcLine>[];
    await tester.pumpWidget(
      host(
        lines: lyrics(),
        style: const KaraokeStyle(lyricsEffect: LyricsEffectMode.goldDust),
        positionOf: () => const Duration(milliseconds: 300),
        playingOf: () => true,
        centerSeekEnabled: true,
        onCenterSeek: calls.add,
      ),
    );
    await settle(tester);

    // Lớp chữ THẬT vẫn còn (hiệu ứng chỉ vẽ thêm).
    expect(find.text('Dòng 0'), findsOneWidget);

    await tester.tap(find.byKey(_centerButtonKey));
    await tester.pump();
    expect(calls, hasLength(1));
  });

  testWidgets('bật bám dòng ⇒ không có nút về dòng đang phát', (tester) async {
    await tester.pumpWidget(
      host(lines: lyrics(), current: 0, autoFollow: true, showReturnToCurrent: true),
    );
    await settle(tester);

    expect(find.byKey(_returnButtonKey), findsNothing);
  });
}
