import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/mascot/mascot_skin_preference.dart';
import 'package:in4up/features/mascot/mascot_stage_preference.dart';
import 'package:in4up/features/mascot/widgets/sara_live_stage_sheet.dart';

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _start(TtsLipSyncCoordinator coord) {
  coord.startTimerUtterance(
      text: 'at', language: 'en-US', epoch: 73, isEpochValid: () => true);
}

SaraArticulatoryPainter _painter(
    WidgetTester tester, SaraArticulatoryMode mode) {
  final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint));
  return paints
      .map((w) => w.painter)
      .whereType<SaraArticulatoryPainter>()
      .firstWhere((p) => p.mode == mode);
}

void _expectSelected(
    WidgetTester tester, SaraArticulatoryMode mode, PhonemeViseme selected) {
  final p = _painter(tester, mode);
  final rig = rigForArticulation(selected.viseme, selected.meta);
  final expected = SagittalOralGeometry.sample(rig,
      viseme: selected.viseme, meta: selected.meta);
  expect(p.rig.maxChannelDelta(rig), lessThan(0.001));
  expect(p.viseme, selected.viseme);
  expect(p.articulation, selected.meta);
  final actual = p.resolveOralGeometry();
  expect(actual.profile.cleanIpa, expected.profile.cleanIpa);
  expect(actual.profile.manner, expected.profile.manner);
  expect(actual.tongueDorsum, expected.tongueDorsum);
  expect(actual.lowerIncisor.corners, expected.lowerIncisor.corners);
  expect(actual.isValid, isTrue);
}

void main() {
  setUp(() {
    MascotBubbleVisibility.instance.debugReset(visible: true);
    MascotLipSyncSettings.instance.debugReset(
        reading: false, chat: true, practice: true, focusMode: false);
    MascotSkinPreference.instance.debugReset(skin: MascotSkin.saraBodhiGirl);
    MascotStagePreference.instance.debugReset();
  });

  for (final mode in SaraArticulatoryMode.values) {
    testWidgets('stage $mode: active → pause → scrub → resume → stop',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SaraLipSyncStage(
        surface: MascotLipSyncSurface.practice,
        coordinator: coord,
        initialMode: mode,
        allowModeToggle: false,
        showScrubber: true,
        size: 104,
      ))));
      _start(coord);
      await tester.pump();
      await _frames(tester, 2);
      expect(coord.isActive, isTrue);
      coord.onPaused();
      await tester.pump();
      await _frames(tester, 16);
      final frozen = coord.targetGeometry;
      final scrubber =
          tester.widget<PhonemeScrubber>(find.byType(PhonemeScrubber));
      final index = scrubber.phonemes.indexWhere(
          (p) => p.ipa != frozen.profile.cleanIpa && p.viseme != VisemeId.sil);
      expect(index, greaterThanOrEqualTo(0));
      final selected = scrubber.phonemes[index];
      scrubber.onChanged(index);
      await tester.pump();
      await _frames(tester, 16);
      expect(coord.isPaused, isTrue);
      expect(coord.targetGeometry.tongueDorsum, frozen.tongueDorsum);
      expect(tester.widget<PhonemeScrubber>(find.byType(PhonemeScrubber)).index,
          index);
      expect(find.text('/${selected.ipa ?? selected.source}/'), findsOneWidget);
      _expectSelected(tester, mode, selected);
      expect(tester.binding.transientCallbackCount, 0);

      coord.onResumed();
      await tester.pump();
      final resumed = _painter(tester, mode);
      expect(resumed.geometry, isNotNull);
      expect(resumed.resolveOralGeometry().tongueDorsum,
          coord.targetGeometry.tongueDorsum);
      expect(resumed.viseme, coord.currentEvent.viseme);
      coord.onStopped();
      await tester.pump();
      await _frames(tester, 16);
      expect(_painter(tester, mode).rig, ArticulatoryRig7.sil);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'live sheet: paused scrub owns both panels, resume restores clock',
      (tester) async {
    final coord = TtsLipSyncCoordinator.instance;
    coord.onStopped();
    addTearDown(coord.onStopped);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () =>
                        showSaraLiveStageSheet(context, initialText: 'at'),
                    child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    _start(coord);
    await tester.pump();
    await _frames(tester, 2);
    coord.onPaused();
    await tester.pump();
    await _frames(tester, 16);
    final frozen = coord.targetGeometry;
    final scrubber =
        tester.widget<PhonemeScrubber>(find.byType(PhonemeScrubber));
    final index = scrubber.phonemes.indexWhere(
        (p) => p.ipa != frozen.profile.cleanIpa && p.viseme != VisemeId.sil);
    expect(index, greaterThanOrEqualTo(0));
    final selected = scrubber.phonemes[index];
    scrubber.onChanged(index);
    await tester.pump();
    await _frames(tester, 16);
    for (final mode in SaraArticulatoryMode.values) {
      _expectSelected(tester, mode, selected);
    }
    expect(coord.isPaused, isTrue);
    expect(coord.targetGeometry.tongueDorsum, frozen.tongueDorsum);
    expect(tester.widget<PhonemeScrubber>(find.byType(PhonemeScrubber)).index,
        index);
    expect(find.text('/${selected.ipa ?? selected.source}/'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    coord.onResumed();
    await tester.pump();
    await _frames(tester, 1);
    final front = _painter(tester, SaraArticulatoryMode.front);
    final xray = _painter(tester, SaraArticulatoryMode.sagittal);
    expect(front.rig, xray.rig);
    expect(front.geometry, same(xray.geometry));
    expect(front.viseme, coord.currentEvent.viseme);
    coord.onStopped();
    await tester.pump();
    await _frames(tester, 16);
    expect(
        _painter(tester, SaraArticulatoryMode.front).rig, ArticulatoryRig7.sil);
    expect(_painter(tester, SaraArticulatoryMode.sagittal).rig,
        ArticulatoryRig7.sil);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
