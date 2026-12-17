// lib/features/translation/mixed_language_8020.dart
//
// I4U-20-80 — Trộn 80/20 (Contextual Code-Switching / Macaronic Blending).
//
// Ý tưởng (owner): app đã có sẵn văn bản GỐC và BẢN DỊCH cho mỗi dòng. Từ đó
// có thể dựng một dòng "trộn": 80% là ngôn ngữ quen thuộc (nền), 20% là những
// từ khóa của ngôn ngữ mới được CHEN vào đúng ngữ cảnh — khiến ý nghĩa, âm
// thanh và chữ viết của từ mới xuất hiện CÙNG NHAU nhiều lần, cái quen thuộc
// "lây" cho cái xa lạ (giống người thân dẫn bạn lạ tới chơi, lâu ngày thành
// quen). Đi một mình (chỉ từ mới trơ trọi) sẽ không có ấn tượng.
//
// Hai chiều (kích hoạt từ toolbar / bảng hiển thị):
//   * nền = văn bản gốc, chèn từ bản dịch — «nền 80 Việt, chính 20 Anh»
//   * nền = bản dịch, chèn từ văn bản gốc — «nền 80 Anh, chính 20 Việt»
//
// File thuần Dart, không phụ thuộc Flutter ⇒ unit-test nhanh, dùng được ở
// nhiều nơi (reader, PDF panel…) mà không kéo UI.

/// Một từ khóa đã được chèn vào văn bản nền, kèm vị trí trong kết quả.
class MixedKeywordSpan {
  const MixedKeywordSpan({
    required this.start,
    required this.end,
    required this.word,
  });

  /// Vị trí bắt đầu (inclusive) trong [MixedLanguage8020Result.text].
  final int start;

  /// Vị trí kết thúc (exclusive) trong [MixedLanguage8020Result.text].
  final int end;

  /// Từ khóa đã chèn (giữ nguyên chính tả gốc của ngôn ngữ mới).
  final String word;

  @override
  String toString() => 'MixedKeywordSpan($start..$end, "$word")';
}

/// Kết quả dựng dòng trộn 80/20.
class MixedLanguage8020Result {
  const MixedLanguage8020Result({
    required this.text,
    required this.keywords,
  });

  /// Văn bản trộn (80% nền + 20% từ khóa xen kẽ).
  final String text;

  /// Các từ khóa đã chèn, theo thứ tự xuất hiện.
  final List<MixedKeywordSpan> keywords;

  bool get isEmpty => text.isEmpty;

  /// true khi không có từ khóa nào được chèn (chỉ là nền nguyên bản).
  bool get hasKeywords => keywords.isNotEmpty;
}

/// Chủ ngữ/tính từ/động từ dùng để lọc từ khóa (function words) — tiếng Anh.
const Set<String> _englishStopwords = <String>{
  'a', 'an', 'the', 'of', 'to', 'in', 'on', 'at', 'and', 'or', 'but', 'is',
  'are', 'was', 'were', 'be', 'been', 'being', 'am', 'do', 'does', 'did',
  'have', 'has', 'had', 'will', 'would', 'can', 'could', 'should', 'shall',
  'may', 'might', 'must', 'it', 'this', 'that', 'these', 'those', 'i', 'you',
  'he', 'she', 'we', 'they', 'me', 'him', 'her', 'us', 'them', 'my', 'your',
  'his', 'their', 'our', 'for', 'with', 'from', 'by', 'as', 'so', 'if', 'than',
  'too', 'very', 'just', 'about', 'into', 'over', 'under', 'after', 'before',
  'up', 'down', 'out', 'off', 'again', 'once', 'here', 'there', 'when',
  'where', 'why', 'how', 'all', 'any', 'both', 'each', 'few', 'more', 'most',
  'other', 'some', 'such', 'no', 'not', 'only', 'own', 'same',
};

/// Trợ từ/giới từ tiếng Việt dùng để lọc từ khóa.
const Set<String> _vietnameseStopwords = <String>{
  'là', 'của', 'và', 'có', 'không', 'ở', 'vào', 'ra', 'với', 'được', 'bị',
  'mà', 'thì', 'đã', 'sẽ', 'đang', 'rồi', 'nhưng', 'hay', 'hoặc', 'trong',
  'trên', 'dưới', 'đây', 'đó', 'gì', 'một', 'các', 'những', 'cái', 'cho',
  'từ', 'theo', 'như', 'này', 'kia', 'nó', 'anh', 'chị', 'cô', 'bác',
  'mình', 'tôi', 'bạn', 'họ', 'mỗi', 'về', 'đến', 'qua', 'bằng',
};

final RegExp _word = RegExp(r"[\p{L}\p{M}'’\-]+", unicode: true);
final RegExp _space = RegExp(r'\s', unicode: true);

/// Lọc từ khóa từ [insertText]: bỏ trợ từ, bỏ từ đã có trong nền.
/// Trả rỗng khi không còn từ nào đáng chèn (để caller trả nguyên nền,
/// không chèn bậy trợ từ hay từ đã quen thuộc).
List<String> _selectKeywords(
  String insertText,
  Set<String> backgroundWordsLower,
) {
  final filtered = <String>[];
  for (final match in _word.allMatches(insertText)) {
    final word = match.group(0)!;
    if (word.length < 2) continue;
    final lower = word.toLowerCase();
    if (_englishStopwords.contains(lower) ||
        _vietnameseStopwords.contains(lower)) {
      continue;
    }
    if (backgroundWordsLower.contains(lower)) continue;
    filtered.add(word);
  }
  return filtered;
}

/// Dựng dòng trộn 80/20.
///
/// [backgroundText] là ngôn ngữ quen (80%), [insertText] là ngôn ngữ mới
/// (20%). Tỷ lệ chèn theo công thức: số từ chèn = nền × ratio / (1 − ratio),
/// với [ratio] mặc định 0.2 ⇒ 20% tổng số từ là từ mới.
///
/// Hai chế độ:
///   * [replace] = false (mặc định) — CHÈN: từ mới được chèn vào cạnh từ
///     nền, nền giữ nguyên (macaronic blending).
///   * [replace] = true — THAY THẾ: từ mới ghi đè lên từ nền tại vị trí
///     tương ứng (từ Việt thay cho từ Anh / từ Anh thay cho Việt). Mỗi
///     vị trí chỉ còn một từ — không còn cụm lặp nghĩa song song
///     («câu seven hỏi», «ba three bức ảnh»). Dấu câu, khoảng trắng và
///     viết hoa đầu câu được giữ nguyên.
///
/// Quy tắc an toàn:
///   * nền rỗng hoặc không có từ ⇒ trả nguyên nền (không chèn bậy);
///   * không từ khóa nào đáng chèn ⇒ trả nguyên nền;
///   * các từ khóa được chèn/thay thế đều nhau trên nền, không đè lên nhau.
MixedLanguage8020Result buildMixed8020(
  String backgroundText,
  String insertText, {
  double ratio = 0.2,
  int maxKeywords = 12,
  bool replace = false,
}) {
  final background = backgroundText.trim();
  final inserted = insertText.trim();

  if (background.isEmpty) {
    // Không có nền để chèn vào ⇒ chỉ còn ngôn ngữ mới, không "trộn".
    return MixedLanguage8020Result(text: inserted, keywords: const []);
  }
  if (inserted.isEmpty) {
    return MixedLanguage8020Result(text: background, keywords: const []);
  }

  final ratioClamped = ratio.clamp(0.05, 0.9);

  final backgroundWords = <String>[];
  for (final match in _word.allMatches(background)) {
    backgroundWords.add(match.group(0)!);
  }
  final backgroundWordsLower =
      backgroundWords.map((w) => w.toLowerCase()).toSet();

  final keywords = _selectKeywords(inserted, backgroundWordsLower);
  if (keywords.isEmpty) {
    return MixedLanguage8020Result(text: background, keywords: const []);
  }

  // Số từ cần chèn: nền × ratio/(1−ratio) ⇒ tổng = nền + chèn đạt đúng
  // tỷ lệ. Ví dụ nền 20 từ ⇒ 5 từ chèn (25% nền, 20% tổng).
  final targetCount = (backgroundWords.length * ratioClamped /
          (1 - ratioClamped))
      .round()
      .clamp(1, keywords.length.clamp(1, maxKeywords));

  // Chế độ THAY THẾ: từ mới ghi đè lên từ nền tại vị trí tương ứng.
  if (replace) {
    final wordMatches = <Match>[];
    for (final match in _word.allMatches(background)) {
      wordMatches.add(match);
    }
    if (wordMatches.isEmpty) {
      return MixedLanguage8020Result(text: background, keywords: const []);
    }

    // Điểm thay thế: đầu mỗi từ của nền (tránh thay từ đầu câu khi thay
    // nhiều — ngữ cảnh quen phải đi trước cái xa lạ).
    final starts = <int>[];
    for (final match in wordMatches) {
      starts.add(match.start);
    }
    if (targetCount >= 2 && starts.length > 1) {
      starts.removeAt(0);
    }
    final count = targetCount.clamp(1, starts.length);

    // Chọn các điểm thay thế đều nhau trên nền (floor ⇒ các chỉ số tăng
    // nghiêm ngặt vì starts.length ≥ count, không đè lên nhau).
    final chosen = <int>[];
    for (var i = 0; i < count; i++) {
      final idx = (((i + 0.5) * starts.length / count)).toInt();
      chosen.add(starts[idx.clamp(0, starts.length - 1)]);
    }

    // Ghi đè từ nền bằng từ khóa. Dấu câu / khoảng trắng nằm ngoài từ
    // nên được giữ nguyên; viết hoa đầu câu của nền được truyền sang
    // từ khóa thay thế.
    final buffer = StringBuffer();
    final spans = <MixedKeywordSpan>[];
    var base = 0;
    for (var i = 0; i < chosen.length; i++) {
      final start = chosen[i];
      final wordMatch = wordMatches.firstWhere((m) => m.start == start);
      final keywordRaw = keywords[i % keywords.length];
      // Giữ viết hoa: từ nền bị thay thế là chữ hoa đầu câu ⇒ từ khóa
      // cũng lên hoa đầu (ví dụ «Now» đầu câu thay thế «Bây»).
      final firstChar = wordMatch.group(0)![0];
      final keyword = firstChar.toUpperCase() == firstChar
          ? keywordRaw[0].toUpperCase() + keywordRaw.substring(1)
          : keywordRaw;
      buffer.write(background.substring(base, wordMatch.start));
      final spanStart = buffer.length;
      buffer.write(keyword);
      spans.add(MixedKeywordSpan(
        start: spanStart,
        end: spanStart + keyword.length,
        word: keyword,
      ));
      base = wordMatch.end;
    }
    buffer.write(background.substring(base));

    return MixedLanguage8020Result(
      text: buffer.toString().trim(),
      keywords: spans,
    );
  }

  // Điểm chèn: cuối mỗi từ của nền (tránh vị trí đầu tiên khi chèn nhiều —
  // ngữ cảnh quen phải đi trước cái xa lạ).
  final anchors = <int>[];
  for (final match in _word.allMatches(background)) {
    anchors.add(match.end);
  }
  if (anchors.isEmpty) {
    return MixedLanguage8020Result(text: background, keywords: const []);
  }
  if (targetCount >= 2 && anchors.length > 1) {
    anchors.removeAt(0);
  }
  final count = targetCount.clamp(1, anchors.length);

  // Chọn các điểm chèn đều nhau trên nền (floor ⇒ các chỉ số tăng nghiêm
  // ngặt vì anchors.length ≥ count, không chèn đè lên nhau).
  final chosen = <int>[];
  for (var i = 0; i < count; i++) {
    final idx = (((i + 0.5) * anchors.length / count)).toInt();
    chosen.add(anchors[idx.clamp(0, anchors.length - 1)]);
  }

  // Dựng kết quả: chèn " từ" tại mỗi điểm, tính vị trí highlight.
  final buffer = StringBuffer();
  final spans = <MixedKeywordSpan>[];
  var base = 0;
  for (var i = 0; i < chosen.length; i++) {
    var anchor = chosen[i];
    // Chèn SAU dấu câu (né «word,keyword») — nhảy qua dấu câu nhưng KHÔNG
    // nhảy qua chữ.
    while (anchor < background.length &&
        !_word.hasMatch(background[anchor]) &&
        !_space.hasMatch(background[anchor])) {
      anchor += 1;
    }
    buffer.write(background.substring(base, anchor));
    final keyword = keywords[i % keywords.length];
    final start = buffer.length;
    buffer.write(' $keyword');
    spans.add(MixedKeywordSpan(
      start: start,
      end: buffer.length,
      word: keyword,
    ));
    base = anchor;
  }
  buffer.write(background.substring(base));

  return MixedLanguage8020Result(
    text: buffer.toString().trim(),
    keywords: spans,
  );
}
