import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/models/stt_result.dart';
import 'package:in4up/screens/home/quick_capture/quick_capture_controller.dart';

class _StartupSource implements QuickCaptureSttSource {
  _StartupSource(this.text, {this.succeeds = true, this.gate});
  final String text;
  final bool succeeds;
  final Completer<void>? gate;
  final _controller = StreamController<SttResult>.broadcast(sync: true);
  int stops = 0;
  int releases = 0;

  @override
  QuickCaptureEngineKind get kind => QuickCaptureEngineKind.sherpaOffline;
  @override
  String get language => 'en';
  @override
  bool get isReady => true;
  @override
  String? get unavailableReason => null;
  @override
  String? get lastError => succeeds ? null : 'failed';
  @override
  Stream<SttResult> get results => _controller.stream;

  @override
  Future<bool> start() async {
    _controller.add(SttResult(
      fullText: text,
      segments: const [],
      engineUsed: SttEngineType.sherpa,
      language: 'en',
      processingTime: Duration.zero,
      audioFingerprint: '',
      isFinal: true,
    ));
    if (gate != null) await gate!.future;
    await Future<void>.delayed(Duration.zero);
    return succeeds;
  }

  @override
  Future<void> stop() async { stops++; }
  @override
  Future<void> release() async { releases++; }
  void fail(Object error) => _controller.addError(error);
  Future<void> close() => _controller.close();
}

void main() {
  test('preserves results emitted before source startup completes', () async {
    final source = _StartupSource('first sentence');
    final controller = QuickCaptureController(sources: [source]);
    expect(await controller.start(), isTrue);
    expect(controller.finalSegments, ['first sentence']);
    await controller.stop();
    controller.dispose();
    await source.close();
  });

  test('discards startup results from a failed source before fallback', () async {
    final failed = _StartupSource('not from selected source', succeeds: false);
    final selected = _StartupSource('selected source');
    final controller = QuickCaptureController(sources: [failed, selected]);
    expect(await controller.start(), isTrue);
    expect(controller.finalSegments, ['selected source']);
    expect(failed.stops, 1);
    expect(failed.releases, 1);
    await controller.stop();
    controller.dispose();
    await failed.close();
    await selected.close();
  });
  test('stop during startup discards buffered text and stops the late source',
      () async {
    final gate = Completer<void>();
    final source = _StartupSource('late result', gate: gate);
    final controller = QuickCaptureController(sources: [source]);
    final starting = controller.start();
    await Future<void>.delayed(Duration.zero);
    await controller.stop();
    expect(await controller.start(), isFalse); // old start still settling
    gate.complete();
    expect(await starting, isFalse);
    expect(controller.status, QuickCaptureStatus.idle);
    expect(controller.transcript, isEmpty);
    expect(source.stops, 1);
    controller.dispose();
    await source.close();
  });

  test('stream failure releases the active source', () async {
    final source = _StartupSource('first');
    final controller = QuickCaptureController(sources: [source]);
    expect(await controller.start(), isTrue);
    source.fail(StateError('stream failed'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(controller.failure, QuickCaptureFailure.streamFailed);
    expect(source.stops, 1);
    expect(source.releases, 1);
    controller.dispose();
    await source.close();
  });

}
