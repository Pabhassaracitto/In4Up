// test/mascot/lipsync/vi_syllable_phoneme_mapper_test.dart
//
// LS-P0-2 — Test mapper tiếng Việt (PLAN-062 D1, V6 Q9).
// Bắt buộc pass: th→DD [tʰ] (không phải TH), ư/ơ không tròn môi,
// -p/-m→PP, -ng/-nh/-ch→kk, ≥200 âm tiết (sinh từ onset×nucleus).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('Quy tắc khóa V6 Q9', () {
    test('th tiếng Việt → DD [tʰ] bật hơi, KHÔNG phải TH', () {
      final out = ViSyllablePhonemeMapper.mapSyllable('thanh');
      expect(out.map((e) => e.viseme),
          [VisemeId.dd, VisemeId.aa, VisemeId.kk]);
      expect(out.first.ipa, 'tʰ');
      expect(out.first.meta?.aspirated, isTrue);
      expect(out.first.meta?.tonguePlace, TonguePlace.alveolar);
      expect(out.map((e) => e.viseme), isNot(contains(VisemeId.th)));
    });

    test('ư/ơ không tròn môi (rig lipRound = 0)', () {
      final u = ViSyllablePhonemeMapper.mapSyllable('bư');
      expect(u.map((e) => e.viseme), [VisemeId.pp, VisemeId.ih]);
      expect(rigForViseme(VisemeId.ih).lipRound, 0.0);
      final o = ViSyllablePhonemeMapper.mapSyllable('bơ');
      expect(o.map((e) => e.viseme), [VisemeId.pp, VisemeId.e]);
      expect(rigForViseme(VisemeId.e).lipRound, 0.0);
    });

    test('-p/-m cuối → PP; -ng/-nh/-ch cuối → kk', () {
      expect(ViSyllablePhonemeMapper.mapSyllable('ap').last.viseme,
          VisemeId.pp);
      expect(ViSyllablePhonemeMapper.mapSyllable('am').last.viseme,
          VisemeId.pp);
      expect(ViSyllablePhonemeMapper.mapSyllable('ang').last.viseme,
          VisemeId.kk);
      expect(ViSyllablePhonemeMapper.mapSyllable('anh').last.viseme,
          VisemeId.kk);
      expect(ViSyllablePhonemeMapper.mapSyllable('ach').last.viseme,
          VisemeId.kk);
    });

    test('dấu thanh không đổi viseme (tiếng == tieng)', () {
      final withTone =
          ViSyllablePhonemeMapper.mapSyllable('tiếng').map((e) => e.viseme);
      final noTone =
          ViSyllablePhonemeMapper.mapSyllable('tieng').map((e) => e.viseme);
      expect(withTone, noTone);
      expect(withTone, [VisemeId.dd, VisemeId.ih, VisemeId.kk]);
    });
  });

  group('Đủ onset / nucleus / coda', () {
    test('mọi onset + a đều ra viseme hợp lệ', () {
      const onsets = [
        'b', 'c', 'ch', 'd', 'đ', 'g', 'gh', 'gi', 'h', 'kh', 'l', 'm', 'n',
        'ng', 'ngh', 'nh', 'p', 'ph', 'qu', 'r', 's', 't', 'th', 'tr', 'v', 'x',
      ];
      for (final o in onsets) {
        final out = ViSyllablePhonemeMapper.mapSyllable('${o}a');
        expect(out, isNotEmpty, reason: 'onset $o');
        expect(out.last.viseme, VisemeId.aa, reason: 'onset $o');
      }
    });

    test('mọi nguyên âm gốc đều đúng viseme', () {
      const cases = {
        'ba': VisemeId.aa, 'bă': VisemeId.aa, 'bâ': VisemeId.aa,
        'be': VisemeId.e, 'bê': VisemeId.e, 'bơ': VisemeId.e,
        'bi': VisemeId.ih, 'by': VisemeId.ih,
        'bo': VisemeId.oh, 'bô': VisemeId.oh,
        'bu': VisemeId.ou, 'bư': VisemeId.ih,
      };
      for (final entry in cases.entries) {
        final out = ViSyllablePhonemeMapper.mapSyllable(entry.key);
        expect(out.last.viseme, entry.value, reason: entry.key);
      }
    });

    test('mọi coda đều đúng viseme', () {
      const cases = {
        'an': VisemeId.nn, 'am': VisemeId.pp, 'ap': VisemeId.pp,
        'at': VisemeId.dd, 'ac': VisemeId.kk, 'ach': VisemeId.kk,
        'ang': VisemeId.kk, 'anh': VisemeId.kk,
      };
      for (final entry in cases.entries) {
        final out = ViSyllablePhonemeMapper.mapSyllable(entry.key);
        expect(out.last.viseme, entry.value, reason: entry.key);
      }
    });

    test('≥200 âm tiết sinh (onset × nucleus) đều hợp lệ', () {
      const onsets = [
        'b', 'c', 'ch', 'd', 'đ', 'g', 'gh', 'gi', 'h', 'kh', 'l', 'm', 'n',
        'ng', 'ngh', 'nh', 'p', 'ph', 'qu', 'r', 's', 't', 'th', 'tr', 'v', 'x',
      ];
      const nuclei = ['a', 'ă', 'â', 'e', 'ê', 'ơ', 'i', 'y', 'o', 'ô', 'u', 'ư'];
      var count = 0;
      for (final o in onsets) {
        for (final n in nuclei) {
          final out = ViSyllablePhonemeMapper.mapSyllable('$o$n');
          expect(out, isNotEmpty, reason: '$o$n');
          count++;
        }
      }
      expect(count, greaterThanOrEqualTo(200));
    });
  });

  group('Câu thật', () {
    test('xin chào → SS ih nn | CH aa', () {
      final out = ViSyllablePhonemeMapper.mapText('xin chào');
      expect(out.map((e) => e.viseme), [
        VisemeId.ss, VisemeId.ih, VisemeId.nn,
        VisemeId.ch, VisemeId.aa,
      ]);
    });

    test('cảm ơn → kk aa PP | E nn (ơ không tròn môi)', () {
      final out = ViSyllablePhonemeMapper.mapText('cảm ơn');
      expect(out.map((e) => e.viseme), [
        VisemeId.kk, VisemeId.aa, VisemeId.pp,
        VisemeId.e, VisemeId.nn,
      ]);
    });

    test('nghiêng → kk ih kk (onset ngh)', () {
      final out = ViSyllablePhonemeMapper.mapSyllable('nghiêng');
      expect(out.map((e) => e.viseme),
          [VisemeId.kk, VisemeId.ih, VisemeId.kk]);
    });

    test('rỗng → rỗng', () {
      expect(ViSyllablePhonemeMapper.mapSyllable(''), isEmpty);
      expect(ViSyllablePhonemeMapper.mapText(''), isEmpty);
    });
  });
}
