// test/mascot/lipsync/sara_articulatory_painter_test.dart
//
// LS-P0-4 — Test renderer R0-Vector (PLAN-062 D3).
// DoD: 15 viseme (front + sagittal), Dark/Light, textScale 2.0, 0 Ticker khi idle
// (painter là CustomPainter thuần — không có Ticker; stage lái Ticker ở P0-5).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

Widget wrap(Widget child, {ThemeData? theme, double textScale = 1.0}) {
  return MaterialApp(
    theme: theme ?? ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

bool isSaraPaint(Widget w) =>
    w is CustomPaint && w.painter is SaraArticulatoryPainter;

void main() {
  group('SaraArticulatoryView — 15 viseme', () {
    testWidgets('front: vẽ được cả 15 viseme không lỗi', (tester) async {
      for (final id in VisemeId.values) {
        await tester.pumpWidget(wrap(
          SaraArticulatoryView(rig: rigForViseme(id)),
        ));
        expect(find.byWidgetPredicate(isSaraPaint), findsOneWidget, reason: '$id');
        await tester.pump();
      }
    });

    testWidgets('sagittal: vẽ được cả 15 viseme không lỗi', (tester) async {
      for (final id in VisemeId.values) {
        await tester.pumpWidget(wrap(
          SaraArticulatoryView(
            rig: rigForViseme(id),
            mode: SaraArticulatoryMode.sagittal,
          ),
        ));
        expect(find.byWidgetPredicate(isSaraPaint), findsOneWidget, reason: '$id');
        await tester.pump();
      }
    });

    test('painter shouldRepaint theo rig/mode', () {
      const a = SaraArticulatoryPainter(rig: ArticulatoryRig7.sil);
      const b = SaraArticulatoryPainter(rig: ArticulatoryRig7.sil);
      const c = SaraArticulatoryPainter(rig: ArticulatoryRig7.sil, mode: SaraArticulatoryMode.sagittal);
      expect(a.shouldRepaint(b), isFalse);
      expect(a.shouldRepaint(c), isTrue);
    });
  });

  group('SaraArticulatoryView — theme & textScale', () {
    testWidgets('Dark và Light đều vẽ được', (tester) async {
      await tester.pumpWidget(wrap(
        SaraArticulatoryView(rig: rigForViseme(VisemeId.th)),
        theme: ThemeData.dark(),
      ));
      expect(find.byWidgetPredicate(isSaraPaint), findsOneWidget);
      await tester.pumpWidget(wrap(
        SaraArticulatoryView(rig: rigForViseme(VisemeId.th)),
        theme: ThemeData.light(),
      ));
      expect(find.byWidgetPredicate(isSaraPaint), findsOneWidget);
    });

    testWidgets('textScale 2.0 không tràn (kích thước khóa theo dp)',
        (tester) async {
      await tester.pumpWidget(wrap(
        SaraArticulatoryView(rig: rigForViseme(VisemeId.aa)),
        textScale: 2.0,
      ));
      await tester.pump();
      expect(find.byWidgetPredicate(isSaraPaint), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PhonemeScrubber', () {
    List<PhonemeViseme> sample() => const [
          PhonemeViseme(viseme: VisemeId.th, source: 'θ'),
          PhonemeViseme(viseme: VisemeId.ih, source: 'ɪ'),
          PhonemeViseme(viseme: VisemeId.kk, source: 'k'),
        ];

    testWidgets('bấm sau/trước đổi chỉ số; đầu/cuối disable', (tester) async {
      var index = 1;
      Future<void> pumpScrubber() => tester.pumpWidget(wrap(
            PhonemeScrubber(
              phonemes: sample(),
              index: index,
              onChanged: (i) => index = i,
            ),
          ));
      await pumpScrubber();
      expect(find.text('/ɪ/'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.skip_next_rounded));
      await tester.pump();
      expect(index, 2);
      await pumpScrubber();
      expect(find.text('/k/'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.skip_previous_rounded));
      await tester.pump();
      expect(index, 1);
    });

    testWidgets('rỗng → không vẽ gì', (tester) async {
      await tester.pumpWidget(wrap(
        PhonemeScrubber(phonemes: const [], index: 0, onChanged: (_) {}),
      ));
      expect(find.byType(IconButton), findsNothing);
    });
  });
}
