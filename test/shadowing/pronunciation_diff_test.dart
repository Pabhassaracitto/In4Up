// PRON-DIFF-001 — chẩn đoán mức KÝ TỰ / ÂM VỊ (thuần, xác định) + mẹo sửa +
// chấm một từ (pop tra từ). Không cần plugin: CMU chưa nạp ⇒ dùng G2P luật,
// đủ để kiểm tra căn chỉnh.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/shadowing/models/phoneme_models.dart';
import 'package:in4up/features/shadowing/services/pronunciation_diff.dart';
import 'package:in4up/features/shadowing/services/pronunciation_service.dart';
import 'package:in4up/features/shadowing/services/pronunciation_tips.dart';
import 'package:in4up/features/shadowing/services/word_speak_check.dart';
import 'package:in4up/features/shadowing/widgets/word_feedback_view.dart';

void main() {
  group('PronunciationDiff.phonemes', () {
    test('think → sink: chỉ /θ/ bị thay bằng /s/, phần còn lại đúng', () {
      final diff = PronunciationService.phonemeDiff('think', 'sink');
      final errors = diff.where((d) => d.op != DiffOp.match).toList();
      expect(errors, hasLength(1));
      expect(errors.single.expected, 'θ');
      expect(errors.single.heard, 's');
      expect(errors.single.op, DiffOp.substitute);
      expect(errors.single.issueLabel, '/θ/→/s/');
    });

    test('cặp gần nhau /i/–/ɪ/ là "gần đúng", ʌ/ə tương đương', () {
      expect(PronunciationDiff.phonemeCost('iː', 'ɪ'), closeTo(0.4, 1e-9));
      expect(PronunciationDiff.phonemeCost('ˈʌ', 'ə'), 0);
      expect(PronunciationDiff.phonemeCost('θ', 's'), 1);
      final diff = PronunciationDiff.phonemes(['ʃ', 'i', 'p'], ['ʃ', 'ɪ', 'p']);
      expect(diff.map((d) => d.op), [DiffOp.match, DiffOp.near, DiffOp.match]);
      expect(diff[1].issueLabel, '/i/≈/ɪ/');
    });

    test('bỏ sót cả từ ⇒ mọi âm vị missing', () {
      final diff = PronunciationDiff.phonemes(['k', 'æ', 't'], null);
      expect(diff.every((d) => d.op == DiffOp.missing), isTrue);
      expect(diff.first.issueLabel, '/k/→∅');
      expect(PronunciationDiff.accuracy(diff), 0);
    });

    test('accuracy: khớp 1, gần đúng 0.6, thừa bị trừ', () {
      final diff = PronunciationDiff.phonemes(['ʃ', 'i', 'p'], ['ʃ', 'ɪ', 'p', 's']);
      // (1 + 0.6 + 1) / (3 + 1 thừa)
      expect(PronunciationDiff.accuracy(diff), closeTo(2.6 / 4, 1e-9));
    });
  });

  group('PronunciationDiff.chars', () {
    test('mèo → meo: chỉ ký tự mang dấu là "gần đúng"', () {
      final diff = PronunciationDiff.chars('mèo', 'meo');
      expect(diff.map((d) => d.op), [DiffOp.match, DiffOp.near, DiffOp.match]);
      expect(diff[1].expected, 'è');
    });

    test('thiếu ký tự cuối được đánh dấu missing', () {
      final diff = PronunciationDiff.chars('cat', 'ca');
      expect(diff.last.op, DiffOp.missing);
      expect(diff.last.expected, 't');
    });
  });

  group('PronunciationTips', () {
    test('nuốt phụ âm cuối ⇒ mẹo âm cuối có điền âm vị', () {
      final diff = PronunciationDiff.phonemes(['k', 'æ', 't'], ['k', 'æ']);
      final tips = PronunciationTips.forWord(diff);
      expect(tips.first, startsWith('Mất âm cuối /t/'));
    });

    test('/p/ đọc thành /b/ ⇒ mẹo bật hơi', () {
      final diff = PronunciationService.phonemeDiff('pig', 'big');
      expect(PronunciationTips.forWord(diff), [PronunciationTips.aspirationTip]);
    });

    test('forWord: lỗi nặng trước gần đúng, không trùng, tối đa limit', () {
      final diff = PronunciationDiff.phonemes(
        ['θ', 'i', 'ð', 'ɪ', 'θ'],
        ['s', 'ɪ', 'd', 'i', 's'],
      );
      final tips = PronunciationTips.forWord(diff, limit: 2);
      expect(tips, hasLength(2));
      expect(tips.toSet(), hasLength(2));
      expect(tips.first, contains('/θ/'));
      expect(tips[1], contains('/ð/'));
    });

    test('mọi chuỗi mẹo đều có bản dịch đủ 8 locale (rule #5)', () {
      const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
      for (final source in PronunciationTips.allSourceStrings) {
        final entry = generatedPriorityNativePack[source];
        expect(entry, isNotNull, reason: 'thiếu trong pack: $source');
        for (final locale in locales) {
          expect(entry![locale], isNotNull, reason: '$locale: $source');
        }
      }
    });
  });

  group('WordSpeakCheck.evaluate', () {
    test('nói đúng từ ⇒ 100%, mọi âm vị xanh', () {
      final r = WordSpeakCheck.evaluate('think', 'Think.');
      expect(r.scorePercent, 100);
      expect(r.isCorrect, isTrue);
      expect(r.hasPhonemes, isTrue);
      expect(r.phonemeDiff!.every((d) => d.isMatch), isTrue);
    });

    test('đồng âm khác chữ ⇒ tối đa 95%, không chấm 100%', () {
      final r = WordSpeakCheck.evaluate('see', 'sea');
      expect(r.score, lessThanOrEqualTo(0.95));
      expect(r.isCorrect, isFalse);
    });

    test('STT chèn từ đệm ⇒ chọn đúng đoạn khớp nhất', () {
      final r = WordSpeakCheck.evaluate('think', 'I sink');
      expect(r.heard, 'sink');
      final errors = r.phonemeDiff!.where((d) => !d.isMatch).toList();
      expect(errors.single.expected, 'θ');
    });

    test('bản chép lời rỗng ⇒ 0%, heard null', () {
      final r = WordSpeakCheck.evaluate('think', '   ');
      expect(r.score, 0);
      expect(r.heard, isNull);
    });

    test('tiếng Việt ⇒ chỉ chẩn đoán ký tự/dấu thanh, không âm vị', () {
      final r = WordSpeakCheck.evaluate('mèo', 'meo');
      expect(r.hasPhonemes, isFalse);
      expect(r.charDiff.any((d) => d.op == DiffOp.near), isTrue);
      expect(r.isCorrect, isFalse);
    });
  });

  group('PronunciationService — điểm từng âm vị thật', () {
    test('từ đúng (credit 1) ⇒ mọi âm vị correct', () {
      final scores = PronunciationService.phonemeScoresFor(
        expectedPhonemes: const ['θ', 'ɪ', 'ŋ', 'k'],
        recognizedWord: 'think',
        wordCredit: 1.0,
      );
      expect(scores.every((p) => p.status == PhonemeStatus.correct), isTrue);
    });

    test('think → sink ⇒ chỉ /θ/ needsWork kèm heard = s', () {
      final result = PronunciationService.analyze(
        originalText: 'I think so',
        recognizedText: 'I sink so',
      );
      final think = result.wordResults[1];
      final bad = think.phonemeScores
          .where((p) => p.status != PhonemeStatus.correct)
          .toList();
      expect(bad, hasLength(1));
      expect(bad.single.phoneme, 'θ');
      expect(bad.single.heard, 's');
      final history = result.toJson();
      final words = history['wordBreakdown'] as List;
      expect((words[1] as Map)['phonemeIssues'], ['/θ/→/s/']);
    });

    test('văn bản tiếng Việt ⇒ không suy diễn âm vị', () {
      expect(PronunciationService.supportsPhonemes('Tôi đi học'), isFalse);
      expect(PronunciationService.supportsPhonemes("I don't know"), isTrue);
    });
  });

  group('WordFeedbackAnalysis', () {
    test('gom "âm cần luyện" lặp lại trên cả câu, nhiều lần nhất trước', () {
      final result = PronunciationService.analyze(
        originalText: 'think thin cat',
        recognizedText: 'sink sin ca',
      );
      final items = WordFeedbackItem.fromResult(result);
      final focus = WordFeedbackAnalysis.focusSounds(items, phonemeMode: true);
      expect(focus, isNotEmpty);
      expect(focus.first.phoneme, 'θ');
      expect(focus.first.count, 2);
      expect(focus.first.words, ['think', 'thin']);
    });
  });
}
