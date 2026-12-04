import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/memory_mode/services/memory_vocab_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('turning off while save is pending stops now and cancels auto speech', () async {
    final firstWrite = Completer<void>();
    final writes = <bool>[];
    final spoken = <String>[];
    var stops = 0;
    final audio = MemoryVocabAudio.test(
      readPreference: () async => false,
      writePreference: (value) async {
        writes.add(value);
        if (writes.length == 1) await firstWrite.future;
      },
      stopPlayback: () async { stops++; },
      speakWord: (word) async { spoken.add(word); },
    );
    await audio.ensureLoaded();
    final on = audio.toggleFor(word: 'one');
    await Future<void>.delayed(Duration.zero);
    final off = audio.toggleFor(word: 'one');
    await Future<void>.delayed(Duration.zero);
    expect(stops, 1);
    expect(audio.autoRead.value, false);
    firstWrite.complete();
    await Future.wait([on, off]);
    expect(writes, [true, false]);
    expect(spoken, isEmpty);
  });

  test('a pending preference load cannot overwrite a user action', () async {
    final read = Completer<bool>();
    final audio = MemoryVocabAudio.test(
      readPreference: () => read.future,
      writePreference: (_) async {},
      stopPlayback: () async {},
      speakWord: (_) async {},
    );
    final loading = audio.ensureLoaded();
    await audio.setAutoRead(true);
    read.complete(false);
    await loading;
    expect(audio.autoRead.value, isTrue);
  });

  test('re-enabling waits for the prior stop before speaking', () async {
    final stop = Completer<void>();
    final spoken = <String>[];
    final audio = MemoryVocabAudio.test(
      readPreference: () async => true,
      writePreference: (_) async {},
      stopPlayback: () => stop.future,
      speakWord: (word) async { spoken.add(word); },
    );
    await audio.ensureLoaded();
    final off = audio.toggleFor(word: 'one');
    await Future<void>.delayed(Duration.zero);
    final on = audio.toggleFor(word: 'two');
    await Future<void>.delayed(Duration.zero);
    expect(spoken, isEmpty);
    stop.complete();
    await Future.wait([off, on]);
    expect(spoken, ['two']);
  });

  test('ADR-0069 D2: speakOnce speaks consecutive cards without muting global autoRead', () async {
    final spoken = <String>[];
    final audio = MemoryVocabAudio.test(
      readPreference: () async => true,
      writePreference: (_) async {},
      stopPlayback: () async {},
      speakWord: (word) async {
        spoken.add(word);
      },
    );
    await audio.ensureLoaded();
    expect(audio.autoRead.value, isTrue);

    await audio.speakOnce('anchor');
    await audio.speakOnce('beacon');
    expect(spoken, ['anchor', 'beacon']);
    expect(
      audio.autoRead.value,
      isTrue,
      reason: 'Per-card speaker must not flip global autoRead off on the second tap',
    );

    await audio.toggleAutoRead();
    expect(audio.autoRead.value, isFalse);
    await audio.speakOnce('compass');
    expect(spoken, ['anchor', 'beacon', 'compass']);
    expect(audio.autoRead.value, isFalse);
  });
}
