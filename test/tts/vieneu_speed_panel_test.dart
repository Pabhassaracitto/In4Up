// test/tts/vieneu_speed_panel_test.dart
//
// PSRC-VIENEU-SPEED — bảng tốc độ VieNeu dựng được, cập nhật theo số đo và
// nút «Tạo bản đọc» chỉ hiện khi có lối vào.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/vieneu_speed_stats.dart';
import 'package:in4up/features/tts/widgets/vieneu_speed_panel.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  testWidgets('chưa có số đo ⇒ không hiện RTF; có số đo ⇒ cập nhật', (tester) async {
    final stats = VieneuSpeedStats();
    await tester.pumpWidget(host(VieneuSpeedPanel(stats: stats)));
    expect(find.byKey(const Key('vieneu-speed-panel')), findsOneWidget);
    expect(find.textContaining('1.5'), findsNothing);
    expect(find.byKey(const Key('vieneu-open-render')), findsNothing);

    stats.record(chars: 100, synthMs: 6000, audioMs: 4000); // RTF 1,5
    await tester.pump();
    expect(find.textContaining('1.5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nút «Tạo bản đọc» gọi lối vào', (tester) async {
    var opened = 0;
    await tester.pumpWidget(host(
      VieneuSpeedPanel(stats: VieneuSpeedStats(), onCreateRendering: () => opened++),
    ));
    await tester.tap(find.byKey(const Key('vieneu-open-render')));
    expect(opened, 1);
  });
}
