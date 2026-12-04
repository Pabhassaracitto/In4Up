import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/video_cue_translation_session.dart';
import 'package:in4up/features/video/services/subtitle_parser.dart';

void main() {
  test('snapshot follows the same cue clock and rejects stale source or language', () {
    final cues = <SubtitleCue>[
      const SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 3), text: 'one'),
      const SubtitleCue(start: Duration(seconds: 5), end: Duration(seconds: 7), text: 'two'),
    ];
    final snapshot = VideoCueTranslationSnapshot(
      cues: cues, languageKey: 'AUTO|VI', translations: ['một', 'hai'], visible: true,
    );
    expect(snapshot.atPosition(cues, 'AUTO|VI', const Duration(seconds: 1)), 'một');
    expect(snapshot.atPosition(cues, 'AUTO|VI', const Duration(seconds: 3)), isNull);
    expect(snapshot.atPosition(cues, 'AUTO|VI', const Duration(seconds: 5)), 'hai');
    expect(snapshot.atPosition(cues, 'AUTO|EN', const Duration(seconds: 5)), isNull);
    expect(snapshot.atPosition(List<SubtitleCue>.of(cues), 'AUTO|VI', const Duration(seconds: 5)), isNull);
    final hidden = VideoCueTranslationSnapshot(
      cues: cues, languageKey: 'AUTO|VI', translations: ['một', 'hai'], visible: false,
    );
    expect(hidden.atPosition(cues, 'AUTO|VI', const Duration(seconds: 1)), isNull);
    cues[1] = const SubtitleCue(start: Duration(seconds: 5), end: Duration(seconds: 7), text: 'changed');
    expect(snapshot.atPosition(cues, 'AUTO|VI', const Duration(seconds: 5)), isNull);
  });

  test('initial translations are copied and retry only fills gaps', () async {
    final values = <String?>['một', null];
    final session = VideoCueTranslationSession(['one', 'two'], initial: values);
    addTearDown(session.dispose);
    values[0] = 'changed';
    final seen = <String>[];
    await session.start((text) async { seen.add(text); return 'hai'; });
    expect(seen, ['two']);
    expect(session.translations, ['một', 'hai']);
  });

  test('progressive results are retained; retry touches only failed cues', () async {
    final session = VideoCueTranslationSession(['one', 'two', 'three']);
    addTearDown(session.dispose);
    final seen = <String>[];
    var fail = true;
    Future<String?> translate(String text) async {
      seen.add(text);
      if (text == 'two' && fail) return null;
      if (text == 'three' && fail) throw StateError('engine failed');
      return 'translated $text';
    }

    await session.start(translate);
    expect(session.processed, 3);
    expect(session.failed, 2);
    expect(session.translationAt(0), 'translated one');
    expect(session.translationAt(1), isNull);
    expect(session.translationAt(2), isNull);
    fail = false;
    seen.clear();
    await session.start(translate);
    expect(seen, ['two', 'three']);
    expect(session.failed, 0);
    expect(session.translatedCount, 3);
    expect(session.translationAt(0), 'translated one');
    expect(session.translationAt(2), 'translated three');
  });

  test('cancel waits for in-flight work, discards it and does not start another', () async {
    final session = VideoCueTranslationSession(['one', 'two']);
    addTearDown(session.dispose);
    final gate = Completer<String?>();
    var calls = 0;
    final task = session.start((_) {
      calls++;
      return gate.future;
    });
    expect(session.running, isTrue);
    session.cancel();
    expect(session.cancelling, isTrue);
    await session.start((_) async { calls++; return 'unexpected'; });
    expect(calls, 1);
    gate.complete('late result');
    await task;
    expect(session.running, isFalse);
    expect(session.translationAt(0), isNull);
    expect(session.translationAt(1), isNull);
    expect(calls, 1);
  });

  test('disposed session never notifies or publishes late results', () async {
    final session = VideoCueTranslationSession(['one']);
    final gate = Completer<String?>();
    final task = session.start((_) => gate.future);
    session.dispose();
    gate.complete('late');
    await task;
    expect(session.translationAt(0), isNull);
  });
}
