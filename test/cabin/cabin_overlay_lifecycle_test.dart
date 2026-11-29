import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/services/cabin_overlay_lifecycle.dart';

void main() {
  test('opens and closes idempotently, and reports failures', () async {
    var closes = 0;
    final overlay = CabinOverlayLifecycle(
      openNative: () async => true,
      closeNative: () async { closes++; },
    );
    expect(await overlay.open(), isTrue);
    expect(overlay.visible, isTrue);
    await overlay.close();
    await overlay.close();
    expect(overlay.visible, isFalse);
    expect(closes, 2);
    final failed = CabinOverlayLifecycle(
      openNative: () async => false,
      closeNative: () async {},
    );
    expect(await failed.open(), isFalse);
    expect(failed.visible, isFalse);
  });

  test('stop while native open is in flight closes the late window', () async {
    final ready = Completer<bool>();
    final started = Completer<void>();
    var closes = 0;
    final overlay = CabinOverlayLifecycle(
      openNative: () { started.complete(); return ready.future; },
      closeNative: () async { closes++; },
    );
    final opening = overlay.open();
    await started.future;
    final closing = overlay.close();
    ready.complete(true);
    expect(await opening, isFalse);
    await closing;
    expect(overlay.visible, isFalse);
    expect(closes, greaterThanOrEqualTo(1));
  });

  test('close followed by a new open is serialized', () async {
    final events = <String>[];
    final overlay = CabinOverlayLifecycle(
      openNative: () async { events.add('open'); return true; },
      closeNative: () async { events.add('close'); },
    );
    await overlay.open();
    final closing = overlay.close();
    final opening = overlay.open();
    await closing;
    expect(await opening, isTrue);
    expect(events, ['open', 'close', 'open']);
    expect(overlay.visible, isTrue);
  });
}
