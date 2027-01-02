/// Kho kết quả **theo câu** cho hai cổng của tab Hiểu: «Nói lại» và «Dịch lại».
///
/// Vì sao cần: hai cổng đó có máy đo thật, nhưng máy đo nằm ở **màn khác**
/// (Shadowing và Viết › Luyện dịch). Không có kho này thì màn Hiểu chỉ nói được
/// "có máy đo", không hiện được con số — đúng chỗ #428 để hở.
///
/// Nguyên tắc:
/// * Khoá theo **câu đã chuẩn hoá** (trim · gộp khoảng trắng · chữ thường). Hai
///   màn dùng chung một câu thì phải ra cùng một khoá, nếu không số sẽ "mất".
/// * Chỉ ghi khi **thật sự có bài làm**: không có chuyện ghi 0.0 thay cho "chưa
///   làm". Chưa có khoá ⇒ `null` ⇒ màn Hiểu hiện "chưa có số".
/// * Giữ **lần gần nhất**, không giữ điểm cao nhất: con số phải phản ánh *bây
///   giờ*, không phải kỷ lục cũ.
/// * Chỉ trong RAM của phiên. Đây là số đo của phiên, không phải hồ sơ học tập;
///   hồ sơ dài hạn do `VocabularyOutputStore` và SM-2 lo.
library;

import 'package:flutter/foundation.dart';

/// Điểm đo được của một câu.
class UnderstandSentenceResult {
  const UnderstandSentenceResult({this.paraphrase, this.retranslate});

  /// «Nói lại» — `ShadowingResult.overallScore` (0..1).
  final double? paraphrase;

  /// «Dịch lại» — `TranslationExerciseResult.overlap` (0..1).
  final double? retranslate;

  UnderstandSentenceResult copyWith({double? paraphrase, double? retranslate}) =>
      UnderstandSentenceResult(
        paraphrase: paraphrase ?? this.paraphrase,
        retranslate: retranslate ?? this.retranslate,
      );
}

class UnderstandResultStore extends ChangeNotifier {
  UnderstandResultStore();

  static final UnderstandResultStore instance = UnderstandResultStore();

  final Map<String, UnderstandSentenceResult> _bySentence =
      <String, UnderstandSentenceResult>{};

  /// Chuẩn hoá câu thành khoá: trim · gộp khoảng trắng · chữ thường.
  static String keyFor(String sentence) => sentence
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();

  double? paraphraseFor(String sentence) =>
      _bySentence[keyFor(sentence)]?.paraphrase;

  double? retranslateFor(String sentence) =>
      _bySentence[keyFor(sentence)]?.retranslate;

  /// Ghi điểm «Nói lại». Bỏ qua giá trị ngoài 0..1 hoặc câu rỗng — thà không
  /// có số còn hơn có số sai.
  void recordParaphrase(String sentence, double score) {
    if (sentence.trim().isEmpty || !_valid(score)) return;
    final key = keyFor(sentence);
    _bySentence[key] =
        (_bySentence[key] ?? const UnderstandSentenceResult())
            .copyWith(paraphrase: score);
    notifyListeners();
  }

  /// Ghi điểm «Dịch lại».
  void recordRetranslate(String sentence, double score) {
    if (sentence.trim().isEmpty || !_valid(score)) return;
    final key = keyFor(sentence);
    _bySentence[key] =
        (_bySentence[key] ?? const UnderstandSentenceResult())
            .copyWith(retranslate: score);
    notifyListeners();
  }

  @visibleForTesting
  void clear() {
    _bySentence.clear();
    notifyListeners();
  }

  static bool _valid(double score) => score >= 0.0 && score <= 1.0;
}
