import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/screens/cabin_shadowing_screen.dart';
import 'package:in4up/features/cabin/services/cabin_shadowing_controller.dart';

class _Recorder implements CabinShadowingRecorder {
  int permissions = 0;
  int stops = 0;
  @override
  Future<bool> hasPermission() async { permissions++; return true; }
  @override
  Future<void> start(String path) async {}
  @override
  Future<void> stop() async { stops++; }
  @override
  Future<void> dispose() async {}
}

class _Playback implements CabinShadowingPlayback {
  @override
  Future<void> play(String path, {Duration? start, Duration? end}) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _Files implements CabinShadowingFiles {
  final deletion = Completer<void>();
  bool deleting = false;
  @override
  String get takePath => '/scratch/take.wav';
  @override
  Future<bool> hasTake() async => true;
  @override
  Future<void> delete() async { deleting = true; await deletion.future; }
}

void main() {
  testWidgets('opening route never requests mic, back waits for scratch deletion', (tester) async {
    final recorder = _Recorder();
    final files = _Files();
    final controller = CabinShadowingController(recorder: recorder,
        playback: _Playback(), captureBusy: () => false, createFiles: () async => files);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => CabinShadowingScreen(controller: controller, sourceText: 'Original source'),
      )), child: const Text('open')),
    ))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(recorder.permissions, 0);
    expect(find.text('Original source'), findsOneWidget);
    final starting = controller.startRecording();
    await tester.pump();
    await starting;
    await tester.tap(find.byType(BackButton));
    // An indeterminate recording indicator is still animating, so use bounded pumps.
    await tester.pump();
    expect(files.deleting, isTrue);
    expect(find.byType(CabinShadowingScreen), findsOneWidget);
    expect(recorder.stops, greaterThan(0));
    files.deletion.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(CabinShadowingScreen), findsNothing);
    expect(tester.takeException(), isNull);
    controller.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('backgrounding stops capture without automatically resuming it', (tester) async {
    final recorder = _Recorder();
    final files = _Files();
    files.deletion.complete();
    final controller = CabinShadowingController(recorder: recorder,
        playback: _Playback(), captureBusy: () => false, createFiles: () async => files);
    await tester.pumpWidget(MaterialApp(home: CabinShadowingScreen(
        controller: controller, sourceText: 'Original source')));
    final starting = controller.startRecording();
    await tester.pump();
    await starting;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(controller.state, CabinShadowingState.idle);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(controller.state, CabinShadowingState.idle);
    await tester.pumpWidget(const SizedBox.shrink());
    final closing = controller.close();
    await tester.pump();
    await closing;
    controller.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));
}
