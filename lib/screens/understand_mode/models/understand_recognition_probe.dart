/// Máy đo **cổng «Nhận diện»** của tab Hiểu.
///
/// Vì sao cần tệp này: 5 cổng của tab Hiểu trước đây chỉ có 3 cổng có máy đo
/// (ngữ pháp · nói lại · dịch lại). Cổng «Nhận diện» bị ghi là *chưa đo* vì repo
/// chỉ có **tra từ** (`WordInsight`) — tra được một từ không có nghĩa là đã nhận
/// ra nó. Tệp này dựng bộ đo thật:
///
/// * Đề: một câu trong bài, **một từ bị khoét** thành `____`, kèm vài phương án
///   lấy từ chính câu đó.
/// * Chấm: chọn đúng ⇒ **1.0**, chọn sai ⇒ **0.0**, chưa chọn ⇒ **null**
///   (chưa trả lời thì chưa có số đo — không được coi là 0).
/// * Không có đường nào để người học **tự chấm**: điểm chỉ phụ thuộc chỉ số
///   phương án đã bấm. Đó là khác biệt với SM-2 (cổng «Nhớ»), nơi `quality` do
///   người học tự cho nên nó là *lịch ôn*, không phải máy đo.
///
/// Thuần Dart: không Flutter, không mạng, không plugin ⇒ test được không cần
/// dựng widget, và không làm nặng màn Hiểu.
///
/// Giới hạn — nói thẳng: đây là nhận diện **hình thức từ trong ngữ cảnh**, không
/// phải nhận diện *nghĩa*. Muốn đo nghĩa phải có từ điển song ngữ của bài, repo
/// chưa có bộ đó ở đường này.
library;

/// Một đề nhận diện dựng từ một câu cụ thể.
class RecognitionProbe {
  const RecognitionProbe({
    required this.prompt,
    required this.answer,
    required this.options,
  });

  /// Câu đã khoét từ: `Mắt không đọc từng ____. Nó nhảy…`
  final String prompt;

  /// Từ đúng (đã bị khoét khỏi [prompt]).
  final String answer;

  /// Các phương án, đã xếp cố định (không ngẫu nhiên ⇒ test tái lập được).
  final List<String> options;

  /// Chỉ số phương án đúng; `-1` nếu dữ liệu hỏng (không có đáp án trong đề).
  int get correctIndex {
    for (var i = 0; i < options.length; i++) {
      if (options[i].toLowerCase() == answer.toLowerCase()) return i;
    }
    return -1;
  }

  /// Đề chỉ dùng được khi có ≥2 phương án và có đúng một đáp án nằm trong đó.
  bool get isUsable => options.length >= 2 && correctIndex >= 0;
}

/// Chấm một lượt trả lời. `null` = chưa trả lời (không có số đo, không phải 0).
double? scoreRecognition(RecognitionProbe probe, int? pickedIndex) {
  if (pickedIndex == null) return null;
  if (!probe.isUsable) return null;
  if (pickedIndex < 0 || pickedIndex >= probe.options.length) return 0.0;
  return pickedIndex == probe.correctIndex ? 1.0 : 0.0;
}

/// Khoét một từ của [sentence] thành đề nhận diện.
///
/// Trả `null` khi câu quá ngắn để dựng đề (dưới 2 từ có nghĩa) — thà nói *chưa
/// dựng được đề* còn hơn bày một đề không chấm được.
///
/// Quy ước chọn (cố định, không ngẫu nhiên):
/// * **Từ bị khoét** = từ dài nhất (hoà ⇒ từ xuất hiện trước) — từ dài thường là
///   từ mang nghĩa, khoét nó thì đề mới khó vừa.
/// * **Phương án nhiễu** = các từ khác, xếp theo độ chênh độ dài so với đáp án
///   (gần trước) rồi theo chữ cái ⇒ nhiễu không quá dễ đoán.
/// * **Thứ tự phương án** = xếp chữ cái ⇒ hai lần dựng cùng một câu cho cùng đề.
RecognitionProbe? buildRecognitionProbe(String sentence, {int optionCount = 4}) {
  if (optionCount < 2) return null;
  final raw = sentence.trim();
  if (raw.isEmpty) return null;

  // Tách từ, bỏ dấu câu hai đầu, bỏ mảnh quá ngắn (mạo từ, dấu rời).
  final tokens = <String>[];
  final seen = <String>{};
  for (final piece in raw.split(RegExp(r'\s+'))) {
    final word = piece.replaceAll(RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true), '');
    if (word.length < 3) continue;
    if (!seen.add(word.toLowerCase())) continue;
    tokens.add(word);
  }
  if (tokens.length < 2) return null;

  var target = tokens.first;
  for (final token in tokens) {
    if (token.length > target.length) target = token;
  }

  final distractors = tokens.where((t) => t != target).toList()
    ..sort((a, b) {
      final byGap = (a.length - target.length).abs().compareTo(
            (b.length - target.length).abs(),
          );
      if (byGap != 0) return byGap;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
  final picked = distractors.take(optionCount - 1).toList();
  if (picked.isEmpty) return null;

  final options = <String>[target, ...picked]
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  // Khoét đúng lần xuất hiện đầu tiên của từ, giữ nguyên dấu câu của câu gốc.
  final pattern = RegExp(
    '(?<![\\p{L}\\p{N}])${RegExp.escape(target)}(?![\\p{L}\\p{N}])',
    unicode: true,
  );
  final prompt = raw.replaceFirst(pattern, '____');

  final probe = RecognitionProbe(
    prompt: prompt == raw ? '$raw\n(____)' : prompt,
    answer: target,
    options: options,
  );
  return probe.isUsable ? probe : null;
}

// ─────────────────────────────────────────────────────────────────────────────
// Cổng «Nhớ» — gợi nhớ TỰ DO (gõ lại), không có phương án để đoán.
//
// Khác cổng «Nhận diện» ở chỗ: nhận diện chỉ cần *thấy rồi chọn* (có phương án
// làm điểm tựa), còn nhớ là *tự dựng lại*. Nếu chỉ có trắc nghiệm thì người học
// có thể đúng nhờ loại trừ — đó không phải phép đo của trí nhớ.
//
// Giới hạn — nói thẳng: đây là **nhớ tức thời trong phiên** (vừa đọc câu này).
// Nó KHÔNG đo giữ được bao lâu; việc lên lịch ôn vẫn là SM-2
// (`lib/models/sm2_algorithm.dart`), nơi `quality` do người học tự cho nên là
// lịch ôn chứ không phải máy đo. Hai thứ khác nhau, không thay nhau.

/// Chuẩn hoá câu trả lời gõ tay trước khi so.
///
/// * gộp khoảng trắng, cắt khoảng trắng hai đầu;
/// * bỏ dấu câu ở hai đầu từng từ;
/// * **giữ nguyên dấu thanh**. Với tiếng Việt, bỏ dấu là chấp nhận `ma` cho
///   `má` — sai nghĩa mà vẫn được điểm, nên không bỏ.
String normalizeRecallAnswer(String raw) {
  final words = raw
      .trim()
      .split(RegExp(r'\s+'))
      .map((w) => w.replaceAll(
            RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true),
            '',
          ))
      .where((w) => w.isNotEmpty);
  return words.join(' ').toLowerCase();
}

/// Chấm một lượt gõ lại. `null` = chưa trả lời (không có số đo, không phải 0).
///
/// Đúng **1.0** khi khớp sau chuẩn hoá, sai **0.0**. Không có tham số tự chấm và
/// không có "gần đúng nửa điểm": hoặc dựng lại được từ, hoặc chưa.
double? scoreRecall(RecognitionProbe probe, String? typed) {
  final answer = normalizeRecallAnswer(typed ?? '');
  if (answer.isEmpty) return null;
  if (!probe.isUsable) return null;
  return answer == normalizeRecallAnswer(probe.answer) ? 1.0 : 0.0;
}
