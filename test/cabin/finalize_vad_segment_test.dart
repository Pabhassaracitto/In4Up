import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/vad/finalize_segment.dart';

void main() {
  test('decodes a completed segment once and clears the partial buffer', () {
    final calls = <String>[];
    finalizeVadSegment(
      sampleCount: 3200,
      decode: () => calls.add('decode'),
      clearPartial: () => calls.add('clear'),
    );
    expect(calls, ['decode', 'clear']);
  });

  test('short completed segment clears partials without decoding', () {
    final calls = <String>[];
    finalizeVadSegment(
      sampleCount: 3199,
      decode: () => calls.add('decode'),
      clearPartial: () => calls.add('clear'),
    );
    expect(calls, ['clear']);
  });

  test('decoder failure also clears partials and propagates', () {
    final calls = <String>[];
    expect(
      () => finalizeVadSegment(
        sampleCount: 3200,
        decode: () => throw StateError('failed'),
        clearPartial: () => calls.add('clear'),
      ),
      throwsStateError,
    );
    expect(calls, ['clear']);
  });
}
