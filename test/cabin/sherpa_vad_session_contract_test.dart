import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Sherpa live VAD resets its internal state across sessions', () {
    // sherpa-onnx 1.13.8: clear() only empties the queued speech segments;
    // reset() additionally clears the VAD model and circular audio buffer.
    // This source contract cannot replace a native audio/device integration test.
    final source = File('packages/in4up_stt/lib/stt_engine_sherpa.dart')
        .readAsStringSync();
    expect(source, isNot(contains('_vad?.clear()')));
    expect(RegExp(r'_vad\?\.reset\(\)').allMatches(source).length, 3);
  });
}
