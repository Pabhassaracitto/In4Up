// lib/services/pronunciation_service.dart
// Service đánh giá phát âm

import 'dart:math' as math;

import '../models/phoneme_models.dart';
import '../models/shadowing_result.dart';
import 'cmu_dictionary_service.dart';
import 'phoneme_analyzer.dart';
import 'pronunciation_diff.dart';
import 'shadowing_text_scorer.dart';

class PronunciationService {
  /// So sánh toàn bộ câu mẫu bằng alignment thuần, không dùng điểm ngẫu nhiên.
  ///
  /// PRON-DIFF-001: điểm TỪ (độ phủ câu, PSRC-227) giữ nguyên; thêm chẩn đoán
  /// ÂM VỊ thật cho tiếng Anh — so âm vị của từ mẫu với âm vị của từ máy nghe
  /// được, thay vì gán cùng một điểm cho mọi âm vị của từ.
  static ShadowingResult analyze({
    required String originalText,
    required String recognizedText,
    List<double> originalWaveform = const [],
    List<double> userWaveform = const [],
    Duration originalDuration = Duration.zero,
    Duration userDuration = Duration.zero,
  }) {
    final textScore = ShadowingTextScorer.score(originalText, recognizedText);
    final phonemeMode = supportsPhonemes(originalText);
    final wordResults = <WordResult>[];
    for (final alignment in textScore.alignments) {
      final expected = alignment.expected;
      final recognized = alignment.recognized;
      final status = alignment.isCorrect
          ? WordStatus.correct
          : recognized == null
              ? WordStatus.missed
              : WordStatus.substituted;
      final phonemeResult =
          phonemeMode ? PhonemeAnalyzer.getPhonemes(expected) : null;
      wordResults.add(WordResult(
        expectedWord: expected,
        recognizedWord: recognized,
        status: status,
        score: alignment.credit,
        phonemeScores: phonemeResult == null
            ? const []
            : phonemeScoresFor(
                expectedPhonemes: phonemeResult.phonemes,
                recognizedWord: recognized,
                wordCredit: alignment.credit,
              ),
        phonemeResult: phonemeResult,
      ));
    }

    final acousticAnalysis =
        originalWaveform.isNotEmpty && userWaveform.isNotEmpty
            ? _analyzeAcoustics(originalWaveform, userWaveform)
            : null;

    return ShadowingResult(
      originalText: originalText,
      recognizedText: recognizedText,
      wordResults: wordResults,
      extraWordCount: textScore.extraWordCount,
      acousticAnalysis: acousticAnalysis,
      originalWaveform: originalWaveform,
      userWaveform: userWaveform,
      originalDuration: originalDuration,
      userDuration: userDuration,
    );
  }

  static final RegExp _englishWord = RegExp(r"^[a-z']+$");

  /// Âm vị CMU/G2P chỉ có nghĩa với tiếng Anh. Văn bản tiếng Việt (hoặc có
  /// chữ ngoài a–z) chỉ được chẩn đoán ở mức ký tự/dấu thanh.
  static bool supportsPhonemes(String text) {
    if (text.trim().isEmpty) return false;
    if (ShadowingTextScorer.detectNumberLanguage(text) !=
        ShadowingNumberLanguage.english) {
      return false;
    }
    final tokens = ShadowingTextScorer.normalizeTokens(
      text,
      numberLanguage: ShadowingNumberLanguage.english,
    );
    return tokens.isNotEmpty && tokens.every(_englishWord.hasMatch);
  }

  /// So âm vị từ mẫu với từ nghe được. `null` [recognized] = bỏ sót cả từ.
  static List<DiffSegment> phonemeDiff(String expected, String? recognized) {
    final exp = PhonemeAnalyzer.getPhonemes(expected).phonemes;
    final heard = recognized == null
        ? null
        : PhonemeAnalyzer.getPhonemes(recognized).phonemes;
    return PronunciationDiff.phonemes(exp, heard);
  }

  /// Điểm TỪNG âm vị (xác định): khớp 1.0, gần đúng 0.6, thay thế 0.25,
  /// bỏ sót 0. Từ đúng hoàn toàn (credit 1) ⇒ mọi âm vị đúng — không suy
  /// diễn lỗi khi STT đã nghe ra đúng từ.
  static List<PhonemeScore> phonemeScoresFor({
    required List<String> expectedPhonemes,
    required String? recognizedWord,
    required double wordCredit,
  }) {
    final List<DiffSegment> diff;
    if (recognizedWord != null && wordCredit >= 1.0) {
      diff = PronunciationDiff.phonemes(expectedPhonemes, expectedPhonemes);
    } else {
      diff = PronunciationDiff.phonemes(
        expectedPhonemes,
        recognizedWord == null
            ? null
            : PhonemeAnalyzer.getPhonemes(recognizedWord).phonemes,
      );
    }
    final scores = <PhonemeScore>[];
    for (final segment in diff) {
      if (segment.op == DiffOp.extra) continue;
      final double score;
      final PhonemeStatus status;
      switch (segment.op) {
        case DiffOp.match:
          score = 1.0;
          status = PhonemeStatus.correct;
        case DiffOp.near:
          score = 0.6;
          status = PhonemeStatus.acceptable;
        case DiffOp.substitute:
          score = 0.25;
          status = PhonemeStatus.needsWork;
        case DiffOp.missing:
        case DiffOp.extra:
          score = 0.0;
          status = PhonemeStatus.missed;
      }
      scores.add(PhonemeScore(
        phoneme: segment.expected,
        type: CMUDictionaryService.getPhonemeType(segment.expected),
        score: score,
        status: status,
        heard: segment.op == DiffOp.match ? null : segment.heard,
      ));
    }
    return scores;
  }

  static AcousticAnalysis _analyzeAcoustics(
    List<double> original,
    List<double> user,
  ) {
    final similarity = _waveformSimilarity(original, user);

    return AcousticAnalysis(
      pitchScore: similarity,
      energyScore: similarity,
      rhythmScore: similarity,
      spectralScore: similarity,
    );
  }

  static double _waveformSimilarity(List<double> a, List<double> b) {
    if (a.isEmpty || b.isEmpty) return 0.5;

    // Resample to same length
    final targetLen = math.min(100, math.min(a.length, b.length));
    final resampledA = _resample(a, targetLen);
    final resampledB = _resample(b, targetLen);

    // Calculate correlation
    double sum = 0.0;
    for (int i = 0; i < targetLen; i++) {
      sum += (1.0 - (resampledA[i] - resampledB[i]).abs());
    }

    return sum / targetLen;
  }

  static List<double> _resample(List<double> data, int targetLength) {
    final result = <double>[];
    for (int i = 0; i < targetLength; i++) {
      final srcIdx = (i * data.length / targetLength).floor();
      result.add(data[srcIdx.clamp(0, data.length - 1)]);
    }
    return result;
  }
}
