import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/asr/online_stream_flush.dart';

void main() {
  test('marks input complete, drains ready frames, then reads final result', () {
    final calls = <String>[];
    var readyFrames = 2;
    final result = finishOnlineStream<String>(
      inputFinished: () => calls.add('finish'),
      isReady: () => readyFrames > 0,
      decode: () {
        calls.add('decode');
        readyFrames--;
      },
      getResult: () {
        calls.add('result');
        return 'complete sentence';
      },
    );
    expect(result, 'complete sentence');
    expect(calls, ['finish', 'decode', 'decode', 'result']);
  });

  test('does not fabricate a final result after a decode failure', () {
    var resultRead = false;
    expect(
      () => finishOnlineStream<String>(
        inputFinished: () {},
        isReady: () => true,
        decode: () => throw StateError('decode failed'),
        getResult: () {
          resultRead = true;
          return 'fake';
        },
      ),
      throwsStateError,
    );
    expect(resultRead, isFalse);
  });
}
