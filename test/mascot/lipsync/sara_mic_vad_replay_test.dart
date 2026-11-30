// test/mascot/lipsync/sara_mic_vad_replay_test.dart
//
// LS-P1-1 — Widget + unit test cho `SaraMicVadCue` & `SaraTargetPhonemeReplay`
// (PLAN-062 D7, ADR-0047):
//   * Cue thu âm VAD đổi trạng thái chờ ↔ bắt giọng nói (không sinh viseme giả).
//   * Lọc đúng các âm bị lệch (`substitute`, `near`, `missing`), bỏ qua `match`
//     và `extra`.
//   * Bấm chip âm lệch hoặc nút Replay cập nhật khẩu hình mẫu + gọi callback
//     nghe mẫu từ (nếu truyền).
//   * Bắt buộc hiển thị nhãn minh bạch ADR-0047 ("không chấm điểm âm học (GOP)").
//   * Độc lập với lịch ôn SM-2 (`VocabularyProvider` không bị import/gọi).
//   * i18n `vi` + `en/hi/zh/zh_TW/si` không lộ chữ Việt khi `locale != vi`.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/shadowing/services/pronunciation_diff.dart';

void main() {
  group('SaraMicVadCue', () {
    testWidgets('hiển thị trạng thái chờ khi im lặng và VAD sáng khi có giọng nói',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SaraMicVadCue(amplitude: 0.02, voiceDetected: false),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('sara-mic-vad-cue')), findsOneWidget);
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SaraMicVadCue(amplitude: 0.55, voiceDetected: true),
          ),
        ),
      );
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    });
  });

  group('SaraTargetPhonemeReplay & ADR-0047 boundary', () {
    test('extractMismatchedTargets chỉ giữ âm lệch, loại match và extra', () {
      const segments = [
        DiffSegment(op: DiffOp.substitute, expected: 'θ', heard: 's'),
        DiffSegment(op: DiffOp.match, expected: 'ɪ', heard: 'ɪ'),
        DiffSegment(op: DiffOp.extra, expected: '', heard: 't'),
        DiffSegment(op: DiffOp.missing, expected: 'k', heard: null),
      ];

      final targets = SaraTargetPhonemeReplay.extractMismatchedTargets(segments);
      expect(targets.map((e) => e.viseme).toList(), [VisemeId.th, VisemeId.kk]);
    });

    testWidgets(
        'hiện nhãn minh bạch ADR-0047, đổi âm sai và gọi onSpeakTargetWord khi bấm replay',
        (tester) async {
      const segments = [
        DiffSegment(op: DiffOp.substitute, expected: 'θ', heard: 's'),
        DiffSegment(op: DiffOp.match, expected: 'ɪ', heard: 'ɪ'),
        DiffSegment(op: DiffOp.missing, expected: 'k', heard: null),
      ];

      final spokenWords = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaraTargetPhonemeReplay(
              segments: segments,
              targetWord: 'think',
              onSpeakTargetWord: spokenWords.add,
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('sara-target-phoneme-replay')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('sara-adr0047-honesty-label')),
        findsOneWidget,
        reason: 'Phải gắn nhãn minh bạch ADR-0047 (không giả danh GOP)',
      );
      expect(find.textContaining('TH'), findsOneWidget);

      // Chuyển sang âm sai thứ hai (/k/ → kk)
      await tester.tap(find.text('/k/'));
      await tester.pump();
      expect(find.textContaining('kk'), findsOneWidget);
      expect(spokenWords, ['think']);

      // Bấm nút Replay
      await tester.tap(find.byKey(const ValueKey('sara-replay-target-btn')));
      await tester.pump();
      expect(spokenWords.length, 2);
    });

    testWidgets('khi mọi âm đều match → ẩn hoàn toàn (SizedBox.shrink)',
        (tester) async {
      const allMatch = [
        DiffSegment(op: DiffOp.match, expected: 's', heard: 's'),
        DiffSegment(op: DiffOp.match, expected: 'iː', heard: 'iː'),
      ];
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SaraTargetPhonemeReplay(segments: allMatch),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('sara-target-phoneme-replay')),
        findsNothing,
      );
    });

    test('mã nguồn LS-P1-1 không import hay chạm lịch ôn SM-2 (VocabularyProvider)',
        () {
      final src = File(
        'lib/features/mascot/lipsync/widgets/sara_mic_vad_cue.dart',
      ).readAsStringSync();
      final lines = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(lines.contains('VocabularyProvider'), isFalse);
      expect(lines.contains('sm2'), isFalse);
    });
  });

  group('LS-P1-1 i18n — vi + en/hi/zh/zh_TW/si', () {
    final viOnly = RegExp(
      r'[đĐơƠưƯ]'
      r'|[ảạằắẳẵặầấẩẫậ]'
      r'|[ẻẽẹềếểễệ]'
      r'|[ỉĩị]'
      r'|[ỏọồốổỗộờớởỡợ]'
      r'|[ủũụừứửữự]'
      r'|[ỳỷỹỵ]',
    );

    const keys = [
      'Đang bắt giọng nói (VAD)',
      'Đang chờ giọng nói…',
      'Khẩu hình mẫu tại âm cần sửa',
      'Xem lại khẩu hình mẫu',
      'Chẩn đoán từ bản chép lời STT — khẩu hình mẫu để đối chiếu, không chấm điểm âm học (GOP).',
    ];

    for (final loc in ['en', 'hi', 'zh', 'zh_TW', 'si']) {
      test('locale=$loc dịch đủ, không còn ký tự tiếng Việt', () {
        for (final k in keys) {
          final translated = AppUITranslations.translate(k, loc);
          expect(translated, isNot(equals(k)), reason: '$k chưa dịch ở $loc');
          expect(viOnly.hasMatch(translated), isFalse,
              reason: '$k [$loc] lộ tiếng Việt: $translated');
        }
      });
    }
  });
}
