// test/mascot/lipsync/lip_sync_clock_test.dart
//
// LS-P0-3 — Test đồng hồ khẩu hình (PLAN-062 D2).
// DoD: pause/resume/stop, barge-in hủy timeline đồng bộ (≤60 ms — thực tế
// 0 ms vì stop() không await), epoch lệch bị bỏ.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

VisemeTimeline testTimeline() => const VisemeTimeline(
      locale: 'en-US',
      audioId: 'clock-1',
      durationMs: 300,
      provenance: LipSyncProvenance.clauseIllustrative,
      events: [
        VisemeEvent(startMs: 0, endMs: 100, viseme: VisemeId.pp),
        VisemeEvent(startMs: 100, endMs: 300, viseme: VisemeId.aa),
      ],
    );

void main() {
  group('LipSyncClock (position stream — just_audio)', () {
    test('vị trí stream quyết định event hiện tại', () async {
      final clock = LipSyncClock(timeline: testTimeline(), epoch: 7);
      final controller = StreamController<Duration>.broadcast();
      clock.attachPositionStream(controller.stream, expectedEpoch: 7);
      clock.start();

      controller.add(const Duration(milliseconds: 50));
      await Future<void>.delayed(Duration.zero);
      expect(clock.positionMs, 50);
      expect(clock.currentEvent?.viseme, VisemeId.pp);

      controller.add(const Duration(milliseconds: 150));
      await Future<void>.delayed(Duration.zero);
      expect(clock.currentEvent?.viseme, VisemeId.aa);

      await controller.close();
      clock.dispose();
    });

    test('epoch lệch → bỏ cập nhật', () async {
      final clock = LipSyncClock(timeline: testTimeline(), epoch: 7);
      final controller = StreamController<Duration>.broadcast();
      clock.attachPositionStream(controller.stream, expectedEpoch: 99);
      clock.start();

      controller.add(const Duration(milliseconds: 50));
      await Future<void>.delayed(Duration.zero);
      // Chưa gắn được stream (epoch lệch) ⇒ vị trí giữ nguyên 0.
      expect(clock.positionMs, 0);

      await controller.close();
      clock.dispose();
    });
  });

  group('LipSyncClock (timer — offline)', () {
    test('timer tiến vị trí; pause giữ; resume chạy tiếp', () async {
      final clock = LipSyncClock(timeline: testTimeline(), epoch: 1);
      clock.startTimerClock(interval: const Duration(milliseconds: 10));
      clock.start();

      await Future<void>.delayed(const Duration(milliseconds: 45));
      final posAfterRun = clock.positionMs;
      expect(posAfterRun, greaterThan(0));

      clock.pause();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(clock.positionMs, posAfterRun);

      clock.resume();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(clock.positionMs, greaterThan(posAfterRun));

      clock.dispose();
    });
  });

  group('LipSyncClock (barge-in / stop)', () {
    test('stop đồng bộ: isRunning false + currentEvent null ngay', () {
      final clock = LipSyncClock(timeline: testTimeline(), epoch: 1);
      clock.startTimerClock(interval: const Duration(milliseconds: 10));
      clock.start();
      expect(clock.isRunning, isTrue);

      // Không await — stop phải có hiệu lực ngay (DoD ≤60 ms).
      clock.stop();
      expect(clock.isRunning, isFalse);
      expect(clock.currentEvent, isNull);

      clock.dispose();
    });
  });
}
