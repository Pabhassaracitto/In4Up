import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/services/mascot_lip_sync_settings.dart';
import 'package:in4up/features/mascot/lipsync/widgets/sara_tail_motion.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';

void main() {
  setUp(() {
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(focusMode: false);
  });

  Widget host({bool enabled = true, bool reduce = false, bool ticker = true}) =>
      MaterialApp(
          home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: TickerMode(
            enabled: ticker,
            child: Center(
                child: SizedBox(
              width: 160,
              height: 160,
              child: SaraTailMotion(
                assetPath: 'assets/icons/mascot_in4up_fish_tail.webp',
                enabled: enabled,
              ),
            ))),
      ));

  test('bounded two-swish envelope rests exactly at both ends', () {
    expect(SaraTailMotion.angleAt(0), 0);
    expect(SaraTailMotion.angleAt(1), 0);
    final samples = [
      for (var i = 0; i <= 100; i++) SaraTailMotion.angleAt(i / 100)
    ];
    expect(samples.reduce(math.max), greaterThan(.02));
    expect(samples.reduce(math.min), lessThan(-.02));
    expect(samples.every((v) => v.abs() <= .06), isTrue);
    for (var i = 0; i < 10; i++) {
      expect(
          SaraTailMotion.delayForCycle(i).inSeconds, inInclusiveRange(14, 22));
    }
  });

  testWidgets('one short pulse, then no ticker until the next long interval',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final state =
        tester.state<SaraTailMotionState>(find.byType(SaraTailMotion));
    expect(state.debugHasPendingTimer, isTrue);
    expect(state.debugIsAnimating, isFalse);
    await tester.pump(const Duration(seconds: 14));
    await tester.pump(const Duration(milliseconds: 130));
    expect(state.debugIsAnimating, isTrue);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(state.debugIsAnimating, isFalse);
    expect(state.debugHasPendingTimer, isTrue);
    expect(
        tester
            .widget<Transform>(find.byKey(const Key('sara-tail-transform')))
            .transform
            .storage[1],
        closeTo(0, 1e-8));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion, hidden route and disabled/busy cancel timers',
      (tester) async {
    for (final widget in [
      host(reduce: true),
      host(ticker: false),
      host(enabled: false)
    ]) {
      await tester.pumpWidget(widget);
      final state =
          tester.state<SaraTailMotionState>(find.byType(SaraTailMotion));
      expect(state.debugHasPendingTimer, isFalse);
      expect(state.debugIsAnimating, isFalse);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('focus, global hide and background lifecycle interrupt a pulse',
      (tester) async {
    await tester.pumpWidget(host());
    final state =
        tester.state<SaraTailMotionState>(find.byType(SaraTailMotion));
    await tester.pump(const Duration(seconds: 14));
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.debugIsAnimating, isTrue);
    MascotLipSyncSettings.instance.setFocusMode(true);
    expect(state.debugIsAnimating, isFalse);
    expect(state.debugHasPendingTimer, isFalse);
    MascotLipSyncSettings.instance.setFocusMode(false);
    expect(state.debugHasPendingTimer, isTrue);
    await MascotBubbleVisibility.instance.setVisible(false);
    expect(state.debugHasPendingTimer, isFalse);
    await MascotBubbleVisibility.instance.setVisible(true);
    state.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(state.debugHasPendingTimer, isFalse);
    state.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(state.debugHasPendingTimer, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
