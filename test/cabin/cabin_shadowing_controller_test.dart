import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_shadowing_controller.dart';

class _Recorder implements CabinShadowingRecorder {
  final events = <String>[];
  bool granted = true;
  bool failStart = false;
  bool failStop = false;
  bool failDispose = false;
  Completer<bool>? permission;
  Completer<void>? starting;
  @override
  Future<bool> hasPermission() async {
    events.add('permission');
    return permission == null ? granted : await permission!.future;
  }
  @override
  Future<void> start(String path) async {
    events.add('start');
    await starting?.future;
    if (failStart) throw StateError('start');
  }
  @override
  Future<void> stop() async {
    events.add('stop');
    if (failStop) throw StateError('stop');
  }
  @override
  Future<void> dispose() async {
    events.add('dispose');
    if (failDispose) throw StateError('dispose');
  }
}

class _Playback implements CabinShadowingPlayback {
  final events = <String>[];
  Completer<void>? stopping;
  Completer<void>? playing;
  bool fail = false;
  @override
  Future<void> play(String path, {Duration? start, Duration? end}) async {
    events.add('play:$path:${start?.inMilliseconds}:${end?.inMilliseconds}');
    if (fail) throw StateError('play');
    await playing?.future;
  }
  @override
  Future<void> stop() async {
    events.add('stop');
    await stopping?.future;
  }
  @override
  Future<void> dispose() async { events.add('dispose'); }
}

class _Files implements CabinShadowingFiles {
  bool exists = true;
  bool failDelete = false;
  int deletes = 0;
  @override
  String get takePath => '/scratch/owned/take.wav';
  @override
  Future<bool> hasTake() async => exists;
  @override
  Future<void> delete() async {
    deletes++;
    if (failDelete) throw StateError('disk');
  }
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late _Recorder recorder;
  late _Playback playback;
  late _Files files;
  late CabinShadowingController controller;
  late bool busy;
  late int created;
  setUp(() {
    recorder = _Recorder();
    playback = _Playback();
    files = _Files();
    busy = false;
    created = 0;
    controller = CabinShadowingController(recorder: recorder, playback: playback,
        captureBusy: () => busy, createFiles: () async { created++; return files; });
  });
  tearDown(() async {
    recorder.failStop = false;
    files.failDelete = false;
    await controller.close().timeout(const Duration(seconds: 5));
    controller.dispose();
  });

  test('no permission, recorder or disk work occurs on construction', () {
    expect(recorder.events, isEmpty);
    expect(created, 0);
    expect(controller.hasTake, isFalse);
  });

  test('active Cabin blocks recording and both playback paths', () async {
    busy = true;
    await controller.startRecording();
    await controller.playSample('/source.wav', start: Duration.zero,
        end: const Duration(seconds: 1));
    expect(recorder.events, isEmpty);
    expect(playback.events, isEmpty);
    expect(controller.failure, CabinShadowingFailure.captureBusy);
  });

  test('denied permission does not create a recording and permits retry', () async {
    recorder.granted = false;
    await controller.startRecording();
    expect(controller.failure, CabinShadowingFailure.permission);
    expect(created, 0);
    recorder.granted = true;
    await controller.startRecording();
    expect(controller.state, CabinShadowingState.recording);
  });

  test('record then stop makes only an existing owned take replayable', () async {
    await controller.startRecording();
    expect(controller.state, CabinShadowingState.recording);
    expect(controller.hasTake, isFalse);
    await controller.stop();
    expect(controller.hasTake, isTrue);
    await controller.playTake();
    await _flush();
    expect(playback.events, contains('play:/scratch/owned/take.wav:null:null'));
    expect(controller.state, CabinShadowingState.idle);
  });

  test('missing or header-only take never becomes replayable', () async {
    files.exists = false;
    await controller.startRecording();
    await controller.stop();
    await controller.playTake();
    expect(controller.hasTake, isFalse);
    expect(playback.events.where((e) => e.startsWith('play:')), isEmpty);
  });

  test('repeated start taps produce only one native start', () async {
    final first = controller.startRecording();
    await controller.startRecording();
    await first;
    await controller.startRecording();
    expect(recorder.events.where((e) => e == 'start'), hasLength(1));
  });

  test('stop during permission invalidates a late grant', () async {
    recorder.permission = Completer<bool>();
    final start = controller.startRecording();
    await _flush();
    final stop = controller.stop();
    recorder.permission!.complete(true);
    await Future.wait([start, stop]);
    expect(recorder.events, isNot(contains('start')));
    expect(controller.state, CabinShadowingState.idle);
  });

  test('Cabin becoming busy during permission prevents native start', () async {
    recorder.permission = Completer<bool>();
    final start = controller.startRecording();
    await _flush();
    busy = true;
    recorder.permission!.complete(true);
    await start;
    expect(recorder.events, isNot(contains('start')));
    expect(controller.failure, CabinShadowingFailure.captureBusy);
  });

  test('close during native start stops late capture and deletes owned folder', () async {
    recorder.starting = Completer<void>();
    final start = controller.startRecording();
    await _flush();
    expect(recorder.events, contains('start'));
    var notifications = 0;
    controller.addListener(() => notifications++);
    final close = controller.close();
    final atClose = notifications;
    recorder.starting!.complete();
    await start;
    expect(await close, isTrue);
    expect(recorder.events.indexOf('stop'), greaterThan(recorder.events.indexOf('start')));
    expect(recorder.events, contains('dispose'));
    expect(files.deletes, 1);
    expect(notifications, atClose);
    expect(controller.state, CabinShadowingState.closed);
  });

  test('partial start failure attempts stop and stays non-replayable', () async {
    recorder.failStart = true;
    await controller.startRecording();
    expect(recorder.events, containsAllInOrder(['start', 'stop']));
    expect(controller.failure, CabinShadowingFailure.recording);
    expect(controller.hasTake, isFalse);
    // Lifecycle stop after failure must not promote leftover partial bytes.
    await controller.stop();
    expect(controller.hasTake, isFalse);
  });

  test('failed native stop disposes recorder and disables another start', () async {
    await controller.startRecording();
    recorder.failStop = true;
    await controller.stop();
    expect(recorder.events, contains('dispose'));
    expect(controller.canRecord, isFalse);
    expect(controller.hasTake, isFalse);
    expect(controller.failure, CabinShadowingFailure.recording);
  });

  test('re-record removes previous scratch data before making a new take', () async {
    await controller.startRecording();
    await controller.stop();
    await controller.startRecording();
    expect(created, 2);
    expect(files.deletes, 1);
    expect(controller.hasTake, isFalse);
  });

  test('playback failure is recoverable and does not call recognition', () async {
    playback.fail = true;
    await controller.playSample('/source.wav', start: const Duration(seconds: 2),
        end: const Duration(seconds: 3));
    await _flush();
    expect(controller.failure, CabinShadowingFailure.playback);
    expect(recorder.events, isEmpty);
    await controller.startRecording();
    expect(controller.state, CabinShadowingState.recording);
  });

  test('record preparation stops playback without awaiting entire source', () async {
    playback.playing = Completer<void>();
    await controller.playSample('/source.wav', start: Duration.zero,
        end: const Duration(seconds: 1));
    expect(controller.state, CabinShadowingState.playingSample);
    await controller.startRecording();
    expect(controller.state, CabinShadowingState.recording);
    playback.playing!.complete();
    await _flush();
    expect(controller.state, CabinShadowingState.recording);
  });

  test('queued playback cannot start after capture has become busy', () async {
    playback.stopping = Completer<void>();
    final play = controller.playSample('/source.wav', start: Duration.zero,
        end: const Duration(seconds: 1));
    await _flush();
    busy = true;
    playback.stopping!.complete();
    await play;
    expect(playback.events.where((e) => e.startsWith('play:')), isEmpty);
  });

  test('close is idempotent and reports deletion failure truthfully', () async {
    await controller.startRecording();
    files.failDelete = true;
    final first = controller.close();
    expect(identical(first, controller.close()), isTrue);
    expect(await first, isFalse);
    expect(controller.failure, CabinShadowingFailure.cleanup);
    expect(files.deletes, 1);
  });

  test('native disposal failure is reported even when file cleanup succeeds', () async {
    await controller.startRecording();
    recorder.failDispose = true;
    expect(await controller.close(), isFalse);
    expect(controller.failure, CabinShadowingFailure.recording);
    expect(files.deletes, 1);
  });

  test('recording limit stops automatically but does not score', () async {
    expect(controller.recordingLimit, const Duration(seconds: 30));
    await controller.close();
    controller.dispose();
    controller = CabinShadowingController(recorder: recorder, playback: playback,
        createFiles: () async => files, captureBusy: () => false,
        recordingLimit: const Duration(milliseconds: 10));
    final stopped = Completer<void>();
    controller.addListener(() {
      if (controller.state == CabinShadowingState.idle && !stopped.isCompleted) {
        stopped.complete();
      }
    });
    final previousStops = recorder.events.where((e) => e == 'stop').length;
    await controller.startRecording();
    await stopped.future.timeout(const Duration(seconds: 2));
    expect(controller.state, CabinShadowingState.idle);
    expect(controller.hasTake, isTrue);
    expect(recorder.events.where((e) => e == 'stop').length, previousStops + 1);
  });
}
