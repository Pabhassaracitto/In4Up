import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_practice_audio_gate.dart';

void main() {
  test('practice lease excludes live capture until explicit teardown release', () {
    final gate = CabinPracticeAudioGate();
    expect(gate.reservePractice(captureBusy: false), isTrue);
    expect(gate.reservePractice(captureBusy: false), isFalse);
    expect(gate.beginCapture(), isFalse);
    expect(gate.practiceReserved, isTrue);
    gate.releasePractice();
    expect(gate.beginCapture(), isTrue);
  });

  test('capture permission/start request excludes practice before live state', () {
    final gate = CabinPracticeAudioGate();
    expect(gate.beginCapture(), isTrue);
    expect(gate.captureRequested, isTrue);
    expect(gate.reservePractice(captureBusy: false), isFalse);
    expect(gate.beginCapture(), isFalse);
    gate.endCapture();
    expect(gate.reservePractice(captureBusy: false), isTrue);
  });

  test('active or paused capture remains excluded after start request ends', () {
    final gate = CabinPracticeAudioGate();
    gate.beginCapture();
    gate.endCapture();
    expect(gate.reservePractice(captureBusy: true), isFalse);
    expect(gate.reservePractice(captureBusy: false), isTrue);
  });
}
