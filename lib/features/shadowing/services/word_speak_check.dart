/// PRON-WORD-001 — chấm phát âm MỘT từ/cụm ngắn (kiểu "跟读" của Eudic).
///
/// Thuần, xác định: nhận từ mục tiêu + bản chép lời STT, chọn đoạn nghe được
/// khớp nhất (STT hay chèn "I", "the", dấu chấm…), rồi so ở mức ký tự và —
/// với tiếng Anh — mức âm vị. Dùng chung cho pop tra từ và nút "luyện lại từ
/// này" trong kết quả Shadowing (một động cơ, hai bề mặt).
library;

import 'phoneme_analyzer.dart';
import 'pronunciation_diff.dart';
import 'pronunciation_service.dart';
import 'shadowing_text_scorer.dart';

class WordSpeakCheckResult {
  const WordSpeakCheckResult({
    required this.target,
    required this.transcript,
    required this.heard,
    required this.charDiff,
    required this.phonemeDiff,
    required this.score,
  });

  final String target;
  final String transcript;

  /// Đoạn trong bản chép lời được so với [target] (null = không nghe ra gì).
  final String? heard;
  final List<DiffSegment> charDiff;

  /// `null` khi không phải tiếng Anh (chỉ chẩn đoán ký tự/dấu thanh).
  final List<DiffSegment>? phonemeDiff;

  /// 0..1 — theo âm vị (tiếng Anh) hoặc ký tự (ngôn ngữ khác).
  final double score;

  int get scorePercent => (score * 100).round();
  bool get isCorrect => score >= 0.999;
  bool get hasPhonemes => phonemeDiff != null;
}

class WordSpeakCheck {
  WordSpeakCheck._();

  static WordSpeakCheckResult evaluate(String target, String transcript) {
    final language = ShadowingTextScorer.detectNumberLanguage(target);
    final targetTokens =
        ShadowingTextScorer.normalizeTokens(target, numberLanguage: language);
    final heardTokens =
        ShadowingTextScorer.normalizeTokens(transcript, numberLanguage: language);
    final targetJoined = targetTokens.join(' ');
    final phonemeMode = PronunciationService.supportsPhonemes(target);

    if (targetTokens.isEmpty || heardTokens.isEmpty) {
      return WordSpeakCheckResult(
        target: targetJoined.isEmpty ? target : targetJoined,
        transcript: transcript,
        heard: null,
        charDiff: PronunciationDiff.chars(targetJoined, null),
        phonemeDiff: phonemeMode
            ? PronunciationDiff.phonemes(_phonemesOf(targetTokens), null)
            : null,
        score: 0,
      );
    }

    // Cửa sổ liên tiếp cùng số từ với mục tiêu, khớp ký tự cao nhất.
    final k = targetTokens.length.clamp(1, heardTokens.length);
    String bestHeard = heardTokens.take(k).join(' ');
    var bestAccuracy = -1.0;
    for (var start = 0; start + k <= heardTokens.length; start++) {
      final window = heardTokens.sublist(start, start + k).join(' ');
      final accuracy = window == targetJoined
          ? 2.0
          : PronunciationDiff.accuracy(_foldedChars(targetJoined, window));
      if (accuracy > bestAccuracy) {
        bestAccuracy = accuracy;
        bestHeard = window;
      }
    }

    final charDiff = PronunciationDiff.chars(targetJoined, bestHeard);
    final exact = bestHeard == targetJoined;
    List<DiffSegment>? phonemeDiff;
    if (phonemeMode) {
      final expected = _phonemesOf(targetTokens);
      phonemeDiff = PronunciationDiff.phonemes(
        expected,
        exact ? expected : _phonemesOf(bestHeard.split(' ')),
      );
    }
    final score = exact
        ? 1.0
        : PronunciationDiff.accuracy(phonemeDiff ?? charDiff)
            // Gần đúng tối đa 0.95 khi chữ khác — không cho 100% một từ
            // STT nghe ra KHÁC mục tiêu (vd đồng âm "two"/"to").
            .clamp(0.0, 0.95)
            .toDouble();

    return WordSpeakCheckResult(
      target: targetJoined,
      transcript: transcript,
      heard: bestHeard,
      charDiff: charDiff,
      phonemeDiff: phonemeDiff,
      score: score,
    );
  }

  static List<DiffSegment> _foldedChars(String a, String b) =>
      PronunciationDiff.chars(
        ShadowingTextScorer.accentFold(a),
        ShadowingTextScorer.accentFold(b),
      );

  static List<String> _phonemesOf(List<String> tokens) => [
        for (final token in tokens)
          if (token.isNotEmpty) ...PhonemeAnalyzer.getPhonemes(token).phonemes,
      ];
}
