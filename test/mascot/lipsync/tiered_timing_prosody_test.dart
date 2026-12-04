// test/mascot/lipsync/tiered_timing_prosody_test.dart
//
// Kiểm thử đơn vị nhịp điệu sinh cơ học thực tế (`TieredTimingEngine.buildNaturalProsody`),
// tự co giãn tổng thời lượng theo `AudioPlayer.durationStream` và đồng bộ ranh giới từ
// phần cứng (`onRealtimeWordBoundary` — PLAN-065 / ADR-0080).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('TieredTimingEngine.buildNaturalProsody', () {
    test('phụ âm tắc ngắn hơn nguyên âm mở và dấu câu chèn khoảng nghỉ sil',
        () {
      final result = TieredTimingEngine.buildNaturalProsody(
        text: 'Ba má, cá.',
        locale: 'vi-VN',
        mapWord: ViSyllablePhonemeMapper.mapText,
        audioId: 'prosody-test-1',
        speed: 1.0,
      );

      expect(result.timeline.provenance, LipSyncProvenance.clauseIllustrative);
      expect(result.timeline.events, isNotEmpty);
      expect(result.wordAnchors.length, 3);
      expect(result.wordAnchors.first.word, 'Ba');
      expect(result.wordAnchors.last.word, 'cá');

      // Có khoảng nghỉ sil giữa dấu phẩy và cuối câu chấm.
      final silEvents = result.timeline.events
          .where((e) => e.viseme == VisemeId.sil && e.durationMs >= 100)
          .toList();
      expect(silEvents.length, greaterThanOrEqualTo(2));

      // Phụ âm bật môi PP ngắn hơn nguyên âm mở AA.
      final pp = result.timeline.events.firstWhere(
        (e) => e.viseme == VisemeId.pp,
      );
      final aa = result.timeline.events.firstWhere(
        (e) => e.viseme == VisemeId.aa,
      );
      expect(pp.durationMs, lessThan(aa.durationMs));
    });

    test('targetDurationMs tự co giãn mượt khớp tổng thời lượng file audio thật',
        () {
      final rescaled = TieredTimingEngine.buildNaturalProsody(
        text: 'Xin chào bạn hôm nay học vui nhé',
        locale: 'vi-VN',
        mapWord: ViSyllablePhonemeMapper.mapText,
        audioId: 'prosody-vi-1',
        targetDurationMs: 2400,
      );
      expect(rescaled.timeline.durationMs, 2400);
      expect(rescaled.wordAnchors, isNotEmpty);
    });
  });

  group('TtsLipSyncCoordinator real-time audio sync', () {
    test('durationStream tự động co giãn timeline khi player báo độ dài thật',
        () async {
      final posCtrl = StreamController<Duration>.broadcast();
      final durCtrl = StreamController<Duration?>.broadcast();
      final coord = TtsLipSyncCoordinator();
      addTearDown(() async {
        coord.dispose();
        await posCtrl.close();
        await durCtrl.close();
      });

      await coord.startMediaUtterance(
        text: 'Hello world from Sara companion',
        language: 'en-US',
        epoch: 1,
        isEpochValid: () => true,
        positionStream: posCtrl.stream,
        durationStream: durCtrl.stream,
      );

      expect(coord.timeline, isNotNull);
      expect(coord.timeline!.durationMs, greaterThan(200));

      // Khi AudioPlayer giải mã xong header MP3/WAV và phát ra duration thật (3200 ms):
      durCtrl.add(const Duration(milliseconds: 3200));
      await Future<void>.delayed(Duration.zero);

      expect(coord.timeline!.durationMs, 3200);
      coord.onStopped();
    });

    test('onRealtimeWordBoundary kéo khẩu hình khớp đúng từ phần cứng đang đọc',
        () {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);

      const text = 'Alpha Bravo Charlie Delta';
      coord.startTimerUtterance(
        text: text,
        language: 'en-US',
        epoch: 7,
        isEpochValid: () => true,
      );
      expect(coord.isActive, isTrue);

      final charlieStart = text.indexOf('Charlie');
      coord.onRealtimeWordBoundary(
        epoch: 7,
        startOffset: charlieStart,
        endOffset: charlieStart + 'Charlie'.length,
        word: 'Charlie',
      );

      expect(coord.currentWord, 'Charlie');
      final charlieAnchor = coord.wordAnchors.firstWhere(
        (w) => w.word == 'Charlie',
      );
      expect(
        coord.currentPositionMs,
        equals(charlieAnchor.timelineStartMs),
      );
      coord.onStopped();
    });
  });
}
