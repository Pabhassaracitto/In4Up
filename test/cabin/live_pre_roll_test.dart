import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/vad/live_pre_roll.dart';

void main() {
  test('keeps only the most recent audio and drains once', () {
    final buffer = LivePreRoll(maxSamples: 4);
    buffer.add([1, 2, 3]);
    buffer.add([4, 5, 6]);
    expect(buffer.take(), [3, 4, 5, 6]);
    expect(buffer.take(), isEmpty);
    buffer.add([7]);
    buffer.clear();
    expect(buffer.take(), isEmpty);
  });
}
