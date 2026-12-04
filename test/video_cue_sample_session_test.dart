import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/video_cue_sample_session.dart';

class FakeTransport extends ChangeNotifier implements VideoCueSampleTransport {
  @override
  Duration position = Duration.zero;
  @override
  Duration duration = const Duration(seconds: 10);
  @override
  bool initialized = true;
  final events = <String>[];
  Completer<void>? seekGate;
  bool failPlay = false;

  @override
  Future<void> pause() async { events.add('pause'); }
  @override
  Future<void> seek(Duration target) async {
    events.add('seek:${target.inMilliseconds}');
    await seekGate?.future;
    position = target;
    notifyListeners();
  }
  @override
  Future<void> play() async {
    events.add('play');
    if (failPlay) throw StateError('play');
  }
  void tick(Duration value) { position = value; notifyListeners(); }
}

void main() {
  test('plays the selected range, stops at end and can replay', () async {
    final player = FakeTransport();
    final session = VideoCueSampleSession(transport: player,
      start: const Duration(seconds: 2), end: const Duration(seconds: 4), speed: 1);
    await session.play();
    expect(player.events, ['pause', 'seek:2000', 'play']);
    expect(session.playing, true);
    player.tick(const Duration(milliseconds: 3999));
    expect(session.playing, true);
    player.tick(const Duration(seconds: 4));
    await Future<void>.delayed(Duration.zero);
    expect(session.phase, VideoCueSamplePhase.idle);
    expect(player.events.last, 'pause');
    await session.play();
    expect(player.events.where((e) => e == 'play').length, 2);
    await session.close();
    expect(player.events.last, 'pause');
    player.dispose();
  });

  test('close during seek waits for pending work and never starts playback', () async {
    final player = FakeTransport()..seekGate = Completer<void>();
    final session = VideoCueSampleSession(transport: player,
      start: const Duration(seconds: 2), end: const Duration(seconds: 4), speed: 1);
    final play = session.play();
    await Future<void>.delayed(Duration.zero);
    final close = session.close();
    player.seekGate!.complete();
    await Future.wait([play, close]);
    expect(player.events, ['pause', 'seek:2000', 'pause']);
    expect(session.phase, VideoCueSamplePhase.closed);
    player.dispose();
  });

  test('stop during seek and a failed playback leave video paused', () async {
    final player = FakeTransport()..seekGate = Completer<void>();
    final session = VideoCueSampleSession(transport: player,
      start: Duration.zero, end: const Duration(seconds: 4), speed: 1);
    final play = session.play();
    await Future<void>.delayed(Duration.zero);
    final stop = session.stop();
    player.seekGate!.complete();
    await Future.wait([play, stop]);
    expect(player.events, ['pause', 'seek:0', 'pause']);
    expect(session.phase, VideoCueSamplePhase.idle);
    player.failPlay = true;
    await session.play();
    expect(session.phase, VideoCueSamplePhase.error);
    expect(player.events.last, 'pause');
    await session.close();
    player.dispose();
  });

  test('invalid ranges do not seek or play', () async {
    final player = FakeTransport();
    final session = VideoCueSampleSession(transport: player,
      start: const Duration(seconds: 11), end: const Duration(seconds: 12), speed: 1);
    await session.play();
    expect(session.phase, VideoCueSamplePhase.error);
    expect(player.events, isEmpty);
    await session.close();
    player.dispose();
  });

  testWidgets('deadline pauses when position stops updating', (tester) async {
    final player = FakeTransport();
    final session = VideoCueSampleSession(transport: player,
      start: Duration.zero, end: const Duration(milliseconds: 50), speed: 1);
    await session.play();
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(session.phase, VideoCueSamplePhase.idle);
    expect(player.events.last, 'pause');
    await session.close();
    player.dispose();
  });
}
