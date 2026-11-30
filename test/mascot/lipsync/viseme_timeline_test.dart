// test/mascot/lipsync/viseme_timeline_test.dart
//
// LS-P0-1 — Test thuần cho schema `i4u.viseme.v1`, bảng `ArticulatoryRig7`
// và `Coarticulator` (PLAN-062 D1). Không cần thiết bị — chạy ở CI.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('VisemeTimeline JSON round-trip', () {
    test('toJson → fromJson giữ nguyên', () {
      final timeline = VisemeTimeline(
        locale: 'vi-VN',
        audioId: 'test-1',
        durationMs: 200,
        provenance: LipSyncProvenance.pcmAnchored,
        events: const [
          VisemeEvent(startMs: 0, endMs: 60, viseme: VisemeId.sil),
          VisemeEvent(
            startMs: 60,
            endMs: 140,
            viseme: VisemeId.dd,
            weight: 0.9,
            meta: ArticulatoryMeta(
              ipa: 'tʰ',
              tonguePlace: TonguePlace.alveolar,
              aspirated: true,
            ),
          ),
          VisemeEvent(startMs: 140, endMs: 200, viseme: VisemeId.aa),
        ],
      );

      final restored = VisemeTimeline.fromJson(timeline.toJson());

      expect(restored.schema, VisemeTimeline.schemaVersion);
      expect(restored.locale, 'vi-VN');
      expect(restored.audioId, 'test-1');
      expect(restored.durationMs, 200);
      expect(restored.provenance, LipSyncProvenance.pcmAnchored);
      expect(restored.events, timeline.events);
      expect(restored.isValid, isTrue);
    });

    test('fromJson ném lỗi khi vi phạm bất biến', () {
      expect(
        () => VisemeTimeline.fromJson({
          'schema': 'i4u.viseme.v1',
          'locale': 'en-US',
          'audioId': 'bad',
          'timebase': 'media_ms',
          'durationMs': 100,
          'provenance': 'pcm_anchored',
          'events': [
            {'startMs': 50, 'endMs': 40, 'viseme': 'PP', 'weight': 1.0},
          ],
        }),
        throwsFormatException,
      );
    });

    test('validate bắt chồng lấn và ngoài duration', () {
      const timeline = VisemeTimeline(
        locale: 'en-US',
        audioId: 'bad-2',
        durationMs: 100,
        provenance: LipSyncProvenance.clauseIllustrative,
        events: [
          VisemeEvent(startMs: 0, endMs: 80, viseme: VisemeId.aa),
          VisemeEvent(startMs: 60, endMs: 120, viseme: VisemeId.oh),
        ],
      );
      expect(timeline.isValid, isFalse);
      expect(timeline.validate(), isNotEmpty);
    });

    test('eventAt tìm đúng khoảng [startMs, endMs)', () {
      const timeline = VisemeTimeline(
        locale: 'en-US',
        audioId: 'at',
        durationMs: 200,
        provenance: LipSyncProvenance.wordBoundary,
        events: [
          VisemeEvent(startMs: 0, endMs: 60, viseme: VisemeId.sil),
          VisemeEvent(startMs: 60, endMs: 140, viseme: VisemeId.pp),
          VisemeEvent(startMs: 140, endMs: 200, viseme: VisemeId.aa),
        ],
      );
      expect(timeline.eventAt(0)?.viseme, VisemeId.sil);
      expect(timeline.eventAt(60)?.viseme, VisemeId.pp);
      expect(timeline.eventAt(139)?.viseme, VisemeId.pp);
      expect(timeline.eventAt(140)?.viseme, VisemeId.aa);
      expect(timeline.eventAt(200), isNull);
    });
  });

  group('ArticulatoryRig7 (V6 §5.2)', () {
    test('đủ 15 viseme, kênh trong [0,1]', () {
      expect(kVisemeRigTable.length, 15);
      for (final id in VisemeId.values) {
        final rig = rigForViseme(id);
        for (final v in [
          rig.jawOpen,
          rig.lipRound,
          rig.lipSpread,
          rig.lipPress,
          rig.lipBite,
          rig.tongueTip,
          rig.tongueBack,
        ]) {
          expect(v, inInclusiveRange(0.0, 1.0), reason: '$id');
        }
      }
    });

    test('kênh đặc trưng đúng spec', () {
      expect(rigForViseme(VisemeId.pp).lipPress, 1.0);
      expect(rigForViseme(VisemeId.ff).lipBite, 1.0);
      expect(rigForViseme(VisemeId.th).tongueTip, 1.0);
      expect(rigForViseme(VisemeId.aa).jawOpen, 0.95);
      expect(rigForViseme(VisemeId.ou).lipRound, 1.0);
      expect(rigForViseme(VisemeId.sil), ArticulatoryRig7.sil);
    });

    test('lerpTo nội suy tuyến tính', () {
      final mid = ArticulatoryRig7.sil.lerpTo(
        rigForViseme(VisemeId.aa),
        0.5,
      );
      expect(mid.jawOpen, closeTo(0.475, 1e-9));
    });
  });

  group('Coarticulator (giữ PP/FF/TH ≥ 60 ms)', () {
    test('PP 30 ms mượn từ nguyên âm kế để đủ 60 ms', () {
      const input = [
        VisemeEvent(startMs: 0, endMs: 30, viseme: VisemeId.pp),
        VisemeEvent(startMs: 30, endMs: 130, viseme: VisemeId.aa),
      ];
      final out = Coarticulator.apply(input);
      expect(out[0].durationMs, 60);
      expect(out[0].startMs, 0);
      expect(out[0].endMs, 60);
      expect(out[1].startMs, 60);
      expect(out[1].durationMs, 70);
      // Tổng thời lượng không đổi, đơn điệu giữ nguyên.
      expect(out[0].endMs, out[1].startMs);
      // Input không bị biến đổi.
      expect(input[0].durationMs, 30);
    });

    test('FF ở cuối mượn từ event trước', () {
      const input = [
        VisemeEvent(startMs: 0, endMs: 100, viseme: VisemeId.aa),
        VisemeEvent(startMs: 100, endMs: 130, viseme: VisemeId.ff),
      ];
      final out = Coarticulator.apply(input);
      expect(out[1].durationMs, 60);
      expect(out[1].startMs, 70);
      expect(out[0].endMs, 70);
    });

    test('event không cần giữ thì không đổi', () {
      const input = [
        VisemeEvent(startMs: 0, endMs: 100, viseme: VisemeId.aa),
        VisemeEvent(startMs: 100, endMs: 200, viseme: VisemeId.oh),
      ];
      final out = Coarticulator.apply(input);
      expect(out, input);
    });

    test('TH đã đủ 60 ms thì giữ nguyên', () {
      const input = [
        VisemeEvent(startMs: 0, endMs: 80, viseme: VisemeId.th),
        VisemeEvent(startMs: 80, endMs: 200, viseme: VisemeId.aa),
      ];
      final out = Coarticulator.apply(input);
      expect(out[0].durationMs, 80);
      expect(out[1].startMs, 80);
    });
  });
}
