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

/// Cặp từ Việt ↔ Anh ĐÁNG TIN CẬY dùng cho chế độ THAY THẾ.
///
/// Replace KHÔNG đoán theo vị trí (slot i ↔ slot i) — chỉ thay khi từ/cụm
/// nền có tương đương nghĩa trong bản dịch. [_reliablePairs] xây hai bảng
/// ánh xạ từ khai thác cặp này; những từ không có trong bảng (trợ từ,
/// động từ quá cụ thể, danh từ hiếm…) được GIỮ NGUYÊN — không thay bừa.
///
/// Các cụm đa âm tiết được ghi rõ («câu hỏi» ↔ «question», «trả lời» ↔
/// «answer») để tránh thay từng âm tiết làm sai nghĩa.
const List<List<String>> _reliablePairs = <List<String>>[
  // ── câu hỏi / hỏi ────────────────────────────────────────────────
  ['câu hỏi', 'question'],
  ['câu', 'question'],
  ['hỏi', 'question'],
  // ── đại từ / chỉ định ────────────────────────────────────────────
  ['này', 'this'],
  ['kia', 'that'],
  ['đó', 'that'],
  ['đây', 'this'],
  ['tôi', 'i'],
  ['bạn', 'you'],
  ['họ', 'they'],
  ['anh ấy', 'he'],
  ['cô ấy', 'she'],
  // ── trợ động từ / động từ thường ─────────────────────────────────
  ['cần', 'must'],
  ['phải', 'must'],
  ['có thể', 'can'],
  ['được', 'may'],
  ['sẽ', 'will'],
  ['đã', 'did'],
  ['đang', 'is'],
  ['là', 'is'],
  ['có', 'have'],
  ['không', 'not'],
  ['không', 'no'],
  // ── động từ học thuật thường gặp ─────────────────────────────────
  ['trả lời', 'answer'],
  ['đọc', 'read'],
  ['viết', 'write'],
  ['nói', 'speak'],
  ['nghe', 'listen'],
  ['thấy', 'see'],
  ['học', 'learn'],
  ['dạy', 'teach'],
  ['chơi', 'play'],
  ['làm', 'make'],
  ['tìm', 'find'],
  ['giúp', 'help'],
  ['biết', 'know'],
  ['nghĩ', 'think'],
  ['đi', 'go'],
  ['đến', 'come'],
  ['cho', 'give'],
  ['lấy', 'take'],
  ['sống', 'live'],
  ['cảm ơn', 'thanks'],
  ['xin', 'please'],
  // ── tính từ / trạng từ ────────────────────────────────────────────
  ['đúng', 'correct'],
  ['tốt', 'good'],
  ['xấu', 'bad'],
  ['lớn', 'big'],
  ['nhỏ', 'small'],
  ['mới', 'new'],
  ['cũ', 'old'],
  ['nhanh', 'fast'],
  ['chậm', 'slow'],
  ['dễ', 'easy'],
  ['khó', 'hard'],
  ['rất', 'very'],
  // ── danh từ thường gặp ───────────────────────────────────────────
  ['từ', 'word'],
  ['câu', 'sentence'],
  ['sách', 'book'],
  ['ngày', 'day'],
  ['thời gian', 'time'],
  ['ban', 'friend'],
  ['nước', 'water'],
  ['thức ăn', 'food'],
  ['nhà', 'house'],
  ['trường', 'school'],
  ['học sinh', 'student'],
  ['giáo viên', 'teacher'],
  ['yêu', 'love'],
  ['thích', 'like'],
  ['muốn', 'want'],
  ['công việc', 'work'],
  ['câu hỏi', 'questions'],
];

/// Độ dài cụm dài nhất trong [_reliablePairs] (số token VI).
const int _maxPhraseTokens = 2;

/// Chuẩn hoá từ Anh về dạng gốc (bỏ -s/-es/-ed/-ing/-ly) để so sánh
/// tương đương nghĩa («answered» ≡ «answer», «correctly» ≡ «correct»).
///
/// KHÔNG có quy tắc -er/-est: quy tắc đó sẽ làm sai nghĩa và phá vỡ
/// chính sách cặp từ — «answer»→«answ», «water»→«wat», «teacher»→
/// «teach» (trùng với «dạy»). Chỉ bỏ quy tắc có hại, giữ các quy tắc
/// an toàn cho các dạng thường gặp trong từ điển cặp.
String _stemEn(String word) {
  var s = word.toLowerCase();
  if (s.endsWith('ies') && s.length > 4) return '${s.substring(0, s.length - 3)}y';
  if (s.endsWith('ied') && s.length > 4) return '${s.substring(0, s.length - 3)}y';
  if (s.endsWith('es') && s.length > 3) return s.substring(0, s.length - 2);
  if (s.endsWith('s') && !s.endsWith('ss') && s.length > 2) {
    return s.substring(0, s.length - 1);
  }
  if (s.endsWith('ed') && s.length > 4) return s.substring(0, s.length - 2);
  if (s.endsWith('ing') && s.length > 5) return s.substring(0, s.length - 3);
  if (s.endsWith('ly') && s.length > 4) return s.substring(0, s.length - 2);
  return s;
}

/// Cấu trúc một cặp tương ứng đáng tin cậy đã xác định trong nền.
class _ReliablePair {
  const _ReliablePair(
    this.tokenStart,
    this.tokenEnd,
    this.replacement,
  );

  /// Chỉ số token nền đầu tiên (inclusive) của vùng bị thay thế.
  final int tokenStart;

  /// Chỉ số token nền cuối (exclusive).
  final int tokenEnd;

  /// Từ/cụm thay thế (giữ chính tả gốc của ngôn ngữ mới).
  final String replacement;
}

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

/// Xác định các cặp tương ứng ĐÁNG TIN CẬY giữa nền và ngôn ngữ mới.
///
/// ALIGNMENT THEO VỊ TÍCH (monotonic, không lùi): hai con trỏ — [i] trên
/// nền, [j] trên ngôn ngữ mới — chỉ TIÊN MẠO. Tại mỗi vị trí nền thử
/// khớp cụm dài nhất trước (theo [_reliablePairs]); tương đương phải
/// xuất hiện trong ngôn ngữ mới TẠI VỊ TÍCH j HOẶC SAU j — không tìm
/// tuỳ ý ở vị trí bất kỳ (tránh thay chức từ/sai vị trí làm sai nghĩa,
/// ví dụ «must» bị thay bằng «hỏi» chỉ vì «hỏi» có mặt đâu đó trong
/// bản dịch). Không khớp ⇒ bỏ qua (giữ nguyên nền), không đoán theo
/// vị trí.
///
/// Hướng VI nền: cụm nền là VI, tìm EN trong ngôn ngữ mới. Hướng EN
/// nền: token nền là EN, tìm cụm VI tương đương liên tiếp trong ngôn
/// ngữ mới (hướng ngược).
List<_ReliablePair> _findReliablePairs(
  List<String> backgroundTokens,
  List<String> insertTokens,
) {
  // Bảng ánh xạ: cụm VI (normalized) → các dạng gốc EN.
  final viToEn = <String, Set<String>>{};
  // Bảng ánh xạ: dạng gốc EN → các cụm VI (normalized, có dấu cách).
  final enToVi = <String, Set<String>>{};
  for (final pair in _reliablePairs) {
    final vi = pair[0].toLowerCase();
    final enBase = _stemEn(pair[1]);
    viToEn.putIfAbsent(vi, () => <String>{}).add(enBase);
    enToVi.putIfAbsent(enBase, () => <String>{}).add(vi);
  }

  final lowerInsert = insertTokens.map((t) => t.toLowerCase()).toList();
  final pairs = <_ReliablePair>[];

  // Con trỏ ngôn ngữ mới: chỉ TIÊN MẠO, không lùi — đảm bảo các cặp
  // được giữ theo thứ tự xuất hiện trong cả nền lẫn ngôn ngữ mới.
  var j = 0;
  for (var i = 0; i < backgroundTokens.length; i++) {
    var matched = false;

    // Hướng VI nền: cụm dài nhất trước («câu hỏi», «trả lời»).
    for (var len = _maxPhraseTokens; len >= 1; len--) {
      if (i + len > backgroundTokens.length) continue;
      final seg = backgroundTokens
          .sublist(i, i + len)
          .map((t) => t.toLowerCase())
          .join(' ');

      final enEqs = viToEn[seg];
      if (enEqs == null) continue;

      // Tương đương EN phải xuất hiện tại/sau j — không tìm tuỳ ý.
      for (var k = j; k < insertTokens.length; k++) {
        if (enEqs.contains(_stemEn(insertTokens[k].toLowerCase()))) {
          pairs.add(_ReliablePair(i, i + len, insertTokens[k]));
          j = k + 1;
          i += len - 1; // for-loop i++ ⇒ nhảy hết cụm nền.
          matched = true;
          break;
        }
      }
      if (matched) break;
    }
    if (matched) continue;

    // Hướng EN nền: token nền là EN (chỉ xét len == 1), tìm cụm VI
    // tương đương liên tiếp trong ngôn ngữ mới tại/sau j (dài nhất trước).
    final enBase = _stemEn(backgroundTokens[i].toLowerCase());
    final viEqs = enToVi[enBase];
    if (viEqs != null) {
      final viPhrases = viEqs.toList()..sort((a, b) => b.length - a.length);
      for (final viPhrase in viPhrases) {
        final viTokens = viPhrase.split(' ');
        if (viTokens.length > insertTokens.length - j) continue;
        for (var k = j; k + viTokens.length <= insertTokens.length; k++) {
          var ok = true;
          for (var m = 0; m < viTokens.length; m++) {
            if (lowerInsert[k + m] != viTokens[m]) {
              ok = false;
              break;
            }
          }
          if (ok) {
            final original = insertTokens
                .sublist(k, k + viTokens.length)
                .join(' ');
            pairs.add(_ReliablePair(i, i + 1, original));
            j = k + viTokens.length;
            matched = true;
            break;
          }
        }
        if (matched) break;
      }
    }

    // Không khớp: j KHÔNG tiến (từ ngôn ngữ mới tại j có thể tương
    // ứng với token nền khác chưa xét) — chỉ i tiến.
  }
  return pairs;
}

/// Dựng dòng trộn 80/20.
///
/// [backgroundText] là ngôn ngữ quen (80%), [insertText] là ngôn ngữ mới
/// (20%). Tỷ lệ chèn theo công thức: số từ chèn = nền × ratio / (1 − ratio),
/// với [ratio] mặc định 0.2 ⇒ 20% tổng số từ là từ mới.
///
/// Hai chế độ:
///   * [replace] = false (mặc định) — CHÈN: từ mới được chèn vào cạnh từ
///     nền, nền giữ nguyên (macaronic blending). Tỷ lệ: số từ chèn =
///     nền × ratio/(1−ratio) ⇒ từ mới chiếm đúng [ratio] tổng số từ.
///   * [replace] = true — THAY THẾ: từ mới ghi đè lên từ nền CHỈ KHI có
///     tương đương nghĩa đáng tin cậy (từ điển cặp từ [_reliablePairs]);
///     từ không xác định được tương ứng được GIỮ NGUYÊN — không đoán
///     theo vị trí. Tỷ lệ: số từ thay thế = nền × ratio ⇒ từ mới chiếm
///     đúng [ratio] tổng số từ (20 từ ⇒ thay 4 từ = 20%). Dấu câu, khoảng
///     trắng và viết hoa đầu câu được giữ nguyên.
///
/// Quy tắc an toàn:
///   * nền rỗng hoặc không có từ ⇒ trả nguyên nền (không chèn bậy);
///   * không từ khóa nào đáng chèn ⇒ trả nguyên nền;
///   * replace: không có cặp tương ứng đáng tin cậy nào ⇒ trả nguyên nền.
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

  // Chế độ THAY THẾ: chỉ thay khi có cặp tương ứng ĐÁNG TIN CẬY (từ
  // điển cặp từ), không đoán theo vị trí; không chắc ⇒ giữ nguyên nền.
  // REPLACE dùng TOÀN BỘ token ngôn ngữ mới (không qua lọc trợ từ) —
  // tương đương đáng tin cậy có thể là từ được từ điển cặp chuẩn
  // thừa nhận («cần»↔«must»), lọc trợ từ sẽ bỏ sót cặp đúng nghĩa.
  if (replace) {
    final bgTokens = <String>[];
    final bgMatches = <Match>[];
    for (final match in _word.allMatches(background)) {
      bgTokens.add(match.group(0)!);
      bgMatches.add(match);
    }
    if (bgTokens.isEmpty) {
      return MixedLanguage8020Result(text: background, keywords: const []);
    }

    final insTokens = <String>[];
    for (final match in _word.allMatches(inserted)) {
      insTokens.add(match.group(0)!);
    }

    final pairs = _findReliablePairs(bgTokens, insTokens);
    if (pairs.isEmpty) {
      // Không xác định được tương ứng đáng tin cậy ⇒ giữ nguyên nền.
      return MixedLanguage8020Result(text: background, keywords: const []);
    }

    // Tỷ lệ thay thế: số từ thay thế = tổng từ × ratio (20 từ ⇒ 4 thay
    // = 20% tổng), không dùng công thức chèn n/(1−ratio) (sẽ thành 25%).
    final replaceCount =
        (bgTokens.length * ratioClamped).round().clamp(0, pairs.length);
    if (replaceCount <= 0) {
      return MixedLanguage8020Result(text: background, keywords: const []);
    }

    // Nếu số cặp tìm được vượt giới hạn tỷ lệ, chọn đều nhau trong các
    // cặp (floor ⇒ chỉ số tăng nghiêm ngặt, không đè lên nhau).
    final chosen = <_ReliablePair>[];
    if (replaceCount >= pairs.length) {
      chosen.addAll(pairs);
    } else {
      for (var i = 0; i < replaceCount; i++) {
        final idx = (((i + 0.5) * pairs.length / replaceCount)).toInt();
        chosen.add(pairs[idx.clamp(0, pairs.length - 1)]);
      }
    }

    // Ghi đè vùng nền bằng từ/cụm mới. Dấu câu / khoảng trắng nằm ngoài
    // từ nên được giữ nguyên; viết hoa đầu câu của nền được truyền sang
    // từ mới.
    final buffer = StringBuffer();
    final spans = <MixedKeywordSpan>[];
    var base = 0;
    for (final pair in chosen) {
      final firstMatch = bgMatches[pair.tokenStart];
      final lastMatch = bgMatches[pair.tokenEnd - 1];
      // Giữ viết hoa: từ đầu của vùng bị thay thế là chữ hoa ⇒ từ mới
      // lên hoa đầu (ví dụ «Question» đầu câu thay thế «Câu hỏi»).
      final firstChar = firstMatch.group(0)![0];
      final replacement = firstChar.toUpperCase() == firstChar
          ? '${pair.replacement[0].toUpperCase()}${pair.replacement.substring(1)}'
          : pair.replacement;
      buffer.write(background.substring(base, firstMatch.start));
      final spanStart = buffer.length;
      buffer.write(replacement);
      spans.add(MixedKeywordSpan(
        start: spanStart,
        end: spanStart + replacement.length,
        word: replacement,
      ));
      base = lastMatch.end;
    }
    buffer.write(background.substring(base));

    return MixedLanguage8020Result(
      text: buffer.toString().trim(),
      keywords: spans,
    );
  }

  // CHÈN: không có từ khóa đáng chèn ⇒ trả nguyên nền (không chèn bậy
  // trợ từ hay từ đã quen thuộc).
  if (keywords.isEmpty) {
    return MixedLanguage8020Result(text: background, keywords: const []);
  }

  // Số từ cần chèn: nền × ratio/(1−ratio) ⇒ tổng = nền + chèn đạt đúng
  // tỷ lệ. Ví dụ nền 20 từ ⇒ 5 từ chèn (25% nền, 20% tổng).
  final targetCount = (backgroundWords.length * ratioClamped /
          (1 - ratioClamped))
      .round()
      .clamp(1, keywords.length.clamp(1, maxKeywords));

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
    // Khoảng trắng chèn nằm NGOẠI span — span chỉ bao phủ từ khóa
    // (highlight không dính khoảng trắng, substring(span) == từ khóa).
    buffer.write(' ');
    final start = buffer.length;
    buffer.write(keyword);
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
