import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/vad/coalescing_async_action.dart';

void main() {
  test('simultaneous stops finalize once; the next session can stop again', () async {
    final first = Completer<void>();
    var calls = 0;
    final stop = CoalescingAsyncAction(() {
      calls++;
      return calls == 1 ? first.future : Future<void>.value();
    });
    final one = stop.run();
    final two = stop.run();
    expect(calls, 1);
    first.complete();
    await Future.wait([one, two]);
    await stop.run();
    expect(calls, 2);
  });

  test('errors propagate to all callers and a later operation can retry', () async {
    final first = Completer<void>();
    var calls = 0;
    final action = CoalescingAsyncAction(() {
      calls++;
      return calls == 1 ? first.future : Future<void>.value();
    });
    final one = expectLater(action.run(), throwsStateError);
    final two = expectLater(action.run(), throwsStateError);
    first.completeError(StateError('failed'));
    await Future.wait([one, two]);
    await action.run();
    expect(calls, 2);
  });
}
