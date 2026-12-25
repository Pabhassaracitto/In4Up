import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/services/mascot_lip_sync_settings.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/mascot/mascot_stage_preference.dart';
import 'package:in4up/features/mascot/widgets/reader_mascot_dock.dart';

void main() {
  setUp(() {
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotStagePreference.instance.debugReset();
    MascotLipSyncSettings.instance.debugReset(
      reading: false,
      chat: true,
      practice: true,
      focusMode: false,
    );
  });

  Widget host({bool obscured = false, double keyboard = 0, VoidCallback? tap}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(320, 640),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        // Match reader routes: evaluate the keyboard before Scaffold consumes
        // viewInsets while resizing its body.
        child: Builder(
            builder: (context) => Scaffold(
                  body: Stack(children: [
                    ReaderMascotDock(
                      obscured: obscured ||
                          MediaQuery.viewInsetsOf(context).bottom > 0,
                      onTap: tap,
                    ),
                  ]),
                )),
      ),
    );
  }

  testWidgets('static reader entry remains available with reading lipsync off',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(tap: () => taps++));
    await tester.pumpAndSettle();
    final target = find.byKey(const Key('reader-mascot-target'));
    expect(target, findsOneWidget);
    expect(tester.getSize(target), const Size(56, 56));
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(target);
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selection and keyboard yield space without changing preference',
      (tester) async {
    for (final page in [host(obscured: true), host(keyboard: 240)]) {
      await tester.pumpWidget(page);
      expect(find.byKey(const Key('reader-mascot-target')), findsNothing);
      expect(MascotBubbleVisibility.instance.visible, isTrue);
    }
    await tester.pumpWidget(host());
    expect(find.byKey(const Key('reader-mascot-target')), findsOneWidget);
  });

  testWidgets('hidden dock cannot collapse a loosely constrained reader stack',
      (tester) async {
    Widget reader({bool obscured = false}) => MaterialApp(
      home: Scaffold(body: Align(
        alignment: Alignment.topLeft,
        child: Stack(children: [
          const Positioned.fill(child: ColoredBox(key: Key('reader-page'), color: Colors.white)),
          ReaderMascotDock(obscured: obscured),
        ]),
      )),
    );
    Future<void> expectFullPage() async {
      await tester.pump();
      final size = tester.getSize(find.byKey(const Key('reader-page')));
      expect(size.width, greaterThan(300));
      expect(size.height, greaterThan(400));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(reader());
    await expectFullPage();
    // Both translation and selection set obscured=true.
    await tester.pumpWidget(reader(obscured: true));
    await expectFullPage();
    await tester.pumpWidget(reader());
    await MascotBubbleVisibility.instance.setVisible(false);
    await expectFullPage();
    await MascotBubbleVisibility.instance.setVisible(true);
    MascotLipSyncSettings.instance.debugReset(
      reading: true, chat: true, practice: true, focusMode: true,
    );
    await expectFullPage();
  });

  testWidgets('global hide and focus mode are honored reactively',
      (tester) async {
    await tester.pumpWidget(host());
    await MascotBubbleVisibility.instance.setVisible(false);
    await tester.pump();
    expect(find.byKey(const Key('reader-mascot-target')), findsNothing);
    await MascotBubbleVisibility.instance.setVisible(true);
    await tester.pump();
    expect(find.byKey(const Key('reader-mascot-target')), findsOneWidget);
    MascotLipSyncSettings.instance.debugReset(
      reading: true,
      chat: true,
      practice: true,
      focusMode: true,
    );
    await tester.pumpWidget(host());
    expect(find.byKey(const Key('reader-mascot-target')), findsNothing);
  });
  testWidgets('reader target supports screen reader and keyboard activation',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var taps = 0;
      await tester.pumpWidget(host(tap: () => taps++));
      await tester.pumpAndSettle();
      final target = find.byKey(const Key('reader-mascot-target'));
      final semanticTarget =
          find.ancestor(of: target, matching: find.byType(Semantics)).first;
      final node = tester.getSemantics(semanticTarget);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.binding.pipelineOwner.semanticsOwner!
          .performAction(node.id, SemanticsAction.tap);
      expect(taps, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, 2);
    } finally {
      semantics.dispose();
    }
  });
}
