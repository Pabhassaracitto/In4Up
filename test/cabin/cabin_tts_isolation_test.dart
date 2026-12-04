import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/tts_playback_gate.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';

void main() {
  test('reservation blocks immediately, release does not resume requests', () {
    final gate = TtsPlaybackGate();
    expect(gate.permits(2, 2), isTrue);
    final lease = gate.acquire();
    expect(gate.blocked, isTrue);
    expect(gate.permits(2, 2), isFalse);
    lease.release();
    expect(gate.blocked, isFalse);
    expect(gate.permits(2, 3), isFalse); // stop invalidated pending work
    expect(gate.permits(3, 3), isTrue); // only a fresh explicit request
  });

  test('overlapping owners cannot unblock each other or release twice', () {
    final gate = TtsPlaybackGate();
    final first = gate.acquire();
    final second = gate.acquire();
    first.release();
    first.release();
    expect(gate.blocked, isTrue);
    second.release();
    expect(gate.blocked, isFalse);
  });

  test('an async playback preparation cannot pass the gate during recording', () async {
    final gate = TtsPlaybackGate();
    final loading = Completer<void>();
    var played = false;
    final request = loading.future.then((_) {
      if (gate.permits(4, 4)) played = true;
    });
    final lease = gate.acquire();
    loading.complete();
    await request;
    expect(played, isFalse);
    lease.release();
    expect(played, isFalse);
  });

  test('async native stop holds a lease before capture can be granted', () async {
    final gate = TtsPlaybackGate();
    final stopped = Completer<void>();
    final pending = gate.acquireAfterStopping(() => stopped.future);
    expect(gate.blocked, isTrue);
    var granted = false;
    final completion = pending.then((lease) { granted = true; return lease; });
    await Future<void>.delayed(Duration.zero);
    expect(granted, isFalse);
    stopped.complete();
    final lease = await completion;
    expect(gate.blocked, isTrue);
    lease.release();
    expect(gate.blocked, isFalse);
  });

  test('failed native stop grants no capture and releases only its own lease', () async {
    final gate = TtsPlaybackGate();
    final other = gate.acquire();
    await expectLater(gate.acquireAfterStopping(() async {
      throw StateError('cannot stop native TTS');
    }), throwsStateError);
    expect(gate.blocked, isTrue);
    other.release();
    expect(gate.blocked, isFalse);
  });

  test('all global playback entry points and async epoch checks use the gate', () {
    // Wiring contract supplements the executable policy tests; not native QA.
    final service = File('lib/features/tts/tts_service.dart').readAsStringSync();
    for (final signature in [
      'Future<void> speak(String text,',
      'Future<void> previewVieneuVoice(String voiceId)',
      'Future<void> resume()',
      'Future<void> speakLines(',
      'Future<void> speakRepeat(',
    ]) {
      final start = service.indexOf(signature);
      expect(start, greaterThanOrEqualTo(0));
      final body = service.indexOf('async {', start);
      expect(service.substring(body, body + 100), contains('_rejectBlockedPlayback()'));
    }
    expect(service, contains('!_playbackGate.permits(epoch, _playbackEpoch)'));
    final block = service.substring(service.indexOf('Future<TtsPlaybackLease> blockPlayback()'));
    expect(block.indexOf('_playbackGate.acquireAfterStopping('), lessThan(block.indexOf('await stop()')));
    expect(block, contains('await _audioPlayer.stop();'));
    expect(block, contains('await _offlineEngine.stop();'));
  });

  test('shadowing holds global TTS block until asynchronous teardown finishes', () {
    final screen = File('lib/features/cabin/screens/cabin_practice_screen.dart').readAsStringSync();
    final shadow = screen.substring(screen.indexOf('Future<void> _shadow('),
        screen.indexOf('  void _move('));
    expect(shadow.indexOf('blockPlayback()'), lessThan(shadow.indexOf('await _stopPlayback()')));
    expect(shadow.indexOf('await controller.close()'), lessThan(shadow.indexOf('ttsLease?.release()')));
    expect(shadow, contains('finally {\n        ttsLease?.release();'));
  });

  test('same-timestamp concurrent sessions own distinct directories', () async {
    final root = Directory.systemTemp.createTempSync('cabin-concurrent-');
    final store = CabinSessionStore.instance;
    store.debugRootOverride = root.path;
    try {
      final dirs = await Future.wait(List.generate(24, (_) =>
          store.createSessionDir(DateTime(2026, 11, 29))));
      expect(dirs.map((dir) => dir.path).toSet().length, 24);
      for (var i = 0; i < dirs.length; i++) {
        File('${dirs[i].path}/owner').writeAsStringSync('$i');
      }
      await dirs.first.delete(recursive: true);
      for (var i = 1; i < dirs.length; i++) {
        expect(File('${dirs[i].path}/owner').readAsStringSync(), '$i');
      }
    } finally {
      store.debugRootOverride = null;
      root.deleteSync(recursive: true);
    }
  });
}
