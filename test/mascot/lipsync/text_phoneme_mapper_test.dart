// test/mascot/lipsync/text_phoneme_mapper_test.dart
//
// LS-P0-2 — Test mapper tiếng Anh (PLAN-062 D1).
// Không gọi `PhonemeAnalyzer.initialize()` ⇒ đi đường G2P rules (nhanh,
// tất định, không phụ thuộc asset CMU). Kỳ vọng theo G2P (vd think/thank
// cho /n/; CMU cho /ŋ/ — khác biệt đã ghi nhận, không ảnh hưởng bảng viseme).

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';

void main() {
  group('Bảng IPA → Viseme (đủ tập CMU)', () {
    test('mọi IPA của CMU đều có viseme (không sil trừ âm lạ)', () {
      // Tập IPA từ CMUDictionaryService._arpaToIPA (đã bỏ dấu trọng âm).
      const cmuIpa = [
        'ɑ', 'æ', 'ʌ', 'ə', 'ɔ', 'aʊ', 'aɪ', 'ɛ', 'ɝ', 'ɚ', 'eɪ', 'ɪ', 'i',
        'oʊ', 'ɔɪ', 'ʊ', 'u', 'b', 'tʃ', 'd', 'ð', 'f', 'g', 'h', 'dʒ', 'k',
        'l', 'm', 'n', 'ŋ', 'p', 'r', 's', 'ʃ', 't', 'θ', 'v', 'w', 'j', 'z', 'ʒ',
      ];
      for (final ipa in cmuIpa) {
        final pv = phonemeVisemeForIpa(ipa);
        expect(pv.viseme, isNot(VisemeId.sil), reason: 'IPA $ipa');
        expect(pv.ipa, ipa);
      }
    });

    test('viseme đặc trưng đúng V6 §5.2', () {
      expect(phonemeVisemeForIpa('θ').viseme, VisemeId.th);
      expect(phonemeVisemeForIpa('ð').viseme, VisemeId.th);
      expect(phonemeVisemeForIpa('p').viseme, VisemeId.pp);
      expect(phonemeVisemeForIpa('b').viseme, VisemeId.pp);
      expect(phonemeVisemeForIpa('m').viseme, VisemeId.pp);
      expect(phonemeVisemeForIpa('f').viseme, VisemeId.ff);
      expect(phonemeVisemeForIpa('v').viseme, VisemeId.ff);
      expect(phonemeVisemeForIpa('t').viseme, VisemeId.dd);
      expect(phonemeVisemeForIpa('d').viseme, VisemeId.dd);
      expect(phonemeVisemeForIpa('k').viseme, VisemeId.kk);
      expect(phonemeVisemeForIpa('ŋ').viseme, VisemeId.kk);
      expect(phonemeVisemeForIpa('ʃ').viseme, VisemeId.ch);
      expect(phonemeVisemeForIpa('tʃ').viseme, VisemeId.ch);
      expect(phonemeVisemeForIpa('s').viseme, VisemeId.ss);
      expect(phonemeVisemeForIpa('n').viseme, VisemeId.nn);
      expect(phonemeVisemeForIpa('l').viseme, VisemeId.nn);
      expect(phonemeVisemeForIpa('r').viseme, VisemeId.rr);
      expect(phonemeVisemeForIpa('ɑ').viseme, VisemeId.aa);
      expect(phonemeVisemeForIpa('æ').viseme, VisemeId.e);
      expect(phonemeVisemeForIpa('ɪ').viseme, VisemeId.ih);
      expect(phonemeVisemeForIpa('i').viseme, VisemeId.ih);
      expect(phonemeVisemeForIpa('ɔ').viseme, VisemeId.oh);
      expect(phonemeVisemeForIpa('ʊ').viseme, VisemeId.ou);
      expect(phonemeVisemeForIpa('u').viseme, VisemeId.ou);
    });

    test('mở rộng đã ghi rõ: ɝ/ɚ→RR, eɪ→E, h→E', () {
      expect(phonemeVisemeForIpa('ɝ').viseme, VisemeId.rr);
      expect(phonemeVisemeForIpa('ɚ').viseme, VisemeId.rr);
      expect(phonemeVisemeForIpa('eɪ').viseme, VisemeId.e);
      expect(phonemeVisemeForIpa('h').viseme, VisemeId.e);
    });

    test('bỏ dấu trọng âm; âm lạ → sil', () {
      expect(phonemeVisemeForIpa('ˈɪ').viseme, VisemeId.ih);
      expect(phonemeVisemeForIpa('ˌæ').viseme, VisemeId.e);
      expect(phonemeVisemeForIpa('???').viseme, VisemeId.sil);
    });

    test('meta: iː/uː long, ɪ/ʊ short, θ interdental', () {
      expect(
        phonemeVisemeForIpa('i').meta?.vowelLength,
        VowelLength.long,
      );
      expect(
        phonemeVisemeForIpa('ɪ').meta?.vowelLength,
        VowelLength.short,
      );
      expect(
        phonemeVisemeForIpa('θ').meta?.tonguePlace,
        TonguePlace.interdental,
      );
    });
  });

  group('TextPhonemeMapper (đường G2P)', () {
    // G2P cho /n/ (nn) trong think/thank; CMU cho /ŋ/ (kk) — test này đi
    // đường G2P (không initialize) nên kỳ vọng theo G2P.
    test('think → TH ih nn kk', () {
      final out = TextPhonemeMapper.mapWord('think');
      expect(out.map((e) => e.viseme),
          [VisemeId.th, VisemeId.ih, VisemeId.nn, VisemeId.kk]);
    });

    test('thank → TH E nn kk', () {
      final out = TextPhonemeMapper.mapWord('thank');
      expect(out.map((e) => e.viseme),
          [VisemeId.th, VisemeId.e, VisemeId.nn, VisemeId.kk]);
    });

    test('see → SS ih; say → SS E', () {
      expect(TextPhonemeMapper.mapWord('see').map((e) => e.viseme),
          [VisemeId.ss, VisemeId.ih]);
      expect(TextPhonemeMapper.mapWord('say').map((e) => e.viseme),
          [VisemeId.ss, VisemeId.e]);
    });

    test('mapText nối các từ theo thứ tự; rỗng → rỗng', () {
      final out = TextPhonemeMapper.mapText('think  say');
      expect(out.map((e) => e.viseme), [
        VisemeId.th, VisemeId.ih, VisemeId.nn, VisemeId.kk,
        VisemeId.ss, VisemeId.e,
      ]);
      expect(TextPhonemeMapper.mapWord(''), isEmpty);
      expect(TextPhonemeMapper.mapText(''), isEmpty);
    });
  });
}
