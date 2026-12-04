import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_playback_queue.dart';

void main() {
  test('stop invalidates a delayed load before it can play', () async {
    final queue = CabinPlaybackQueue();
    final loading = Completer<void>();
    final started = Completer<void>();
    final events = <String>[];
    final play = queue.run((current) async {
      events.add('load');
      started.complete();
      await loading.future;
      if (current()) events.add('play');
    });
    await started.future;
    final stop = queue.run((_) async { events.add('stop'); });
    loading.complete();
    await Future.wait([play, stop]);
    expect(events, ['load', 'stop']);
  });

  test('rapid requests skip obsolete queued work and serialize native calls', () async {
    final queue = CabinPlaybackQueue();
    final events = <int>[];
    await Future.wait([
      queue.run((_) async { events.add(1); }),
      queue.run((_) async { events.add(2); }),
      queue.run((_) async { events.add(3); }),
    ]);
    expect(events, [3]);
  });

  test('failed request is reported but does not poison the stop queue', () async {
    final queue = CabinPlaybackQueue();
    await expectLater(queue.run((_) async { throw StateError('load'); }), throwsStateError);
    var stopped = false;
    await queue.run((_) async { stopped = true; });
    expect(stopped, isTrue);
  });

  test('dispose invalidates active and queued work, including future requests', () async {
    final queue = CabinPlaybackQueue();
    final gate = Completer<void>();
    final started = Completer<void>();
    var played = false;
    final work = queue.run((current) async {
      started.complete();
      await gate.future;
      if (current()) played = true;
    });
    await started.future;
    queue.close();
    gate.complete();
    await work;
    await queue.run((_) async { played = true; });
    expect(played, isFalse);
  });
}
