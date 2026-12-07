// lib/features/tts/tts_speech_text.dart
//
// TTS-CLEAN-001 — văn bản ĐỌC THÀNH TIẾNG.
//
// Văn bản đưa vào TTS đến từ PDF, web, Markdown, ghi chú dán vào… nên mang
// theo đủ thứ ký hiệu trình bày: `**đậm**`, `# tiêu đề`, gạch đầu dòng, link,
// emoji, dòng kẻ `-----`, dấu `|` của bảng, chú thích `[1]`, số trang. Trước
// đây tất cả được đưa nguyên cho engine: Edge/Piper đọc "sao sao", VieNeu thì
// tốn thêm thời gian tổng hợp chính những ký hiệu đó (và dễ đọc lạc).
//
// Nguyên tắc:
//   * MỘT chỗ duy nhất — `TtsService.speak`, «Tạo bản đọc», đọc trước, xuất
//     file đều gọi hàm ở đây ⇒ mọi nguồn (PDF, web, tab Đọc, từ điển, Sara)
//     được hưởng như nhau, không vá từng màn hình. Chữ HIỂN THỊ không đổi.
//   * Chỉ bỏ theo NGỮ CẢNH: cặp `**…**`, ký hiệu ở ĐẦU dòng, chuỗi lặp. Gạch
//     nối trong `Covid-19`, `2020-2021`, dấu trừ, `C++`, `2*3` được giữ.
//   * Số trang chỉ bị bỏ khi văn bản là một TÀI LIỆU (nhiều dòng) hoặc khi nơi
//     gọi biết đó là một dòng của tài liệu ([isPageMarkerLine]) — người dùng
//     bấm nghe đúng chữ "12" ở từ điển thì vẫn phải nghe "mười hai".
//   * Không tự đọc số/ngày/viết tắt: việc đó engine (sea-g2p, Edge, Piper) làm
//     tốt hơn; tự làm dễ phá chỗ engine đã xử lý đúng.
//   * Hàm theo từng dòng ([cleanSpeechLine]) là cái lõi: đọc trực tiếp từng
//     dòng và «Tạo bản đọc» cắt theo dòng cho ra CÙNG chữ ⇒ cùng khoá cache.

/// Dòng chỉ là dấu trang: `12`, `- 12 -`, `— 3 —`, `Trang 12`, `Page 3 of 10`,
/// `12/300`, `p. 4`.
final RegExp _pageMarkerLine = RegExp(
  r'^(?:'
  r'[-–—~•·.\s]*\d{1,4}[-–—~•·.\s]*'
  r'|(?:trang|tr\.|page|pg\.?|p\.)\s*\d{1,4}'
  r'(?:\s*(?:/|of|trên|của)\s*\d{1,4})?'
  r'|\d{1,4}\s*/\s*\d{1,4}'
  r')$',
  caseSensitive: false,
);

/// Dòng chỉ có cấu trúc, không có nội dung để đọc: rào code ``` / ~~~, dòng
/// kẻ `-----` `=====` `*****` `─────`, dòng phân cách của bảng Markdown.
final RegExp _structuralLine = RegExp(
  r'^\s*(?:'
  r'(?:```|~~~).*'
  r'|[-–—=_*~#.·•─━═\s]{3,}'
  r'|\|?\s*:?-{2,}:?\s*(?:\|\s*:?-{2,}:?\s*)+\|?'
  r')\s*$',
);

final RegExp _heading = RegExp(r'^\s{0,3}#{1,6}\s+');
final RegExp _headingTail = RegExp(r'\s+#+\s*$');
final RegExp _blockquote = RegExp(r'^\s*(?:>\s*)+');
// Ký hiệu đầu dòng (bullet) PHẢI có khoảng trắng theo sau: `-5 độ` giữ nguyên.
final RegExp _bullet =
    RegExp(r'^\s*[-*+•·▪●○◦‣◆◇■□►▸➤✓✔☐☑]\s+');
final RegExp _taskBox = RegExp(r'^\[[ xX]\]\s+');

final RegExp _image = RegExp(r'!\[([^\]]*)\]\([^)]*\)');
final RegExp _link = RegExp(r'\[([^\]]+)\]\([^)\s]*\)');
final RegExp _autoLink = RegExp(r'<(?:https?://|mailto:)[^>\s]+>');
final RegExp _url = RegExp(r'(?:https?://|www\.)[^\s<>()\[\]]+');
final RegExp _htmlTag = RegExp(r'</?[a-zA-Z][a-zA-Z0-9]*(?:\s[^<>]{0,80})?/?>');
final RegExp _footnoteRef = RegExp(r'\[\^[^\]\s]{1,12}\]');
final RegExp _numericCitation = RegExp(
  r'\[\d{1,3}(?:\s*[,–-]\s*\d{1,3})*\]'
  r'(?:\s*,?\s*\[\d{1,3}(?:\s*[,–-]\s*\d{1,3})*\])*',
);
final RegExp _superscriptDigits = RegExp(r'[¹²³⁴⁵⁶⁷⁸⁹⁰]+');

final RegExp _bold = RegExp(r'\*\*(?=\S)(.+?)(?<=\S)\*\*');
final RegExp _boldUnderscore = RegExp(r'__(?=\S)(.+?)(?<=\S)__');
final RegExp _strike = RegExp(r'~~(?=\S)(.+?)(?<=\S)~~');
final RegExp _italicStar = RegExp(
  r'(?<![\p{L}\p{N}*])\*(?=\S)([^*\n]+?)(?<=\S)\*(?![\p{L}\p{N}*])',
  unicode: true,
);
final RegExp _italicUnderscore = RegExp(
  r'(?<![\p{L}\p{N}_])_(?=\S)([^_\n]+?)(?<=\S)_(?![\p{L}\p{N}_])',
  unicode: true,
);
final RegExp _inlineCode = RegExp(r'`([^`\n]+)`');

/// Dẫn chấm của mục lục kèm số trang ở cuối: `Chương 1 ........ 12`.
final RegExp _leaderWithPage = RegExp(r'\s*(?:\.{4,}|…{2,}|·{3,})\s*\d{1,4}\s*$');
/// Chuỗi kẻ/điền chỗ trống — bỏ TRƯỚC bước nhấn mạnh (nếu không `______`
/// bị hiểu là `__…__`).
final RegExp _fillRuns = RegExp(r'_{3,}|-{3,}|={3,}|\.{4,}|…{2,}|·{3,}');

/// Ký hiệu nhấn mạnh mồ côi còn sót SAU bước nhấn mạnh (`**chưa đóng`).
final RegExp _strayMarks = RegExp(r'\*{2,}|_{2,}|~{2,}|`+');
final RegExp _arrow = RegExp(r'\s*[→⇒←⇐↔⇔⟶⟹➔➜➝➞]\s*');
final RegExp _emoji = RegExp(
  r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]'
  r'(?:[\u{FE0F}\u{20E3}]|\u{200D}[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}])*',
  unicode: true,
);
final RegExp _invisible = RegExp('[\u00AD\u200B\uFEFF\uFE0F\u20E3]');

final RegExp _spaces = RegExp(r'[ \t\u00A0]+');
final RegExp _spaceBeforePunct = RegExp(r' +([,.;:!?…])');
final RegExp _repeatedSeparators = RegExp(r'([,;:])(?:\s*[,;:])+');
final RegExp _emptyBrackets = RegExp(r'\(\s*\)|\[\s*\]');
final RegExp _leadingSeparators = RegExp(r'^[\s,;:|]+');
final RegExp _trailingSeparators = RegExp(r'[\s,;:|]+$');
final RegExp _speakable = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// [line] chỉ là dấu trang (`12`, `- 12 -`, `Trang 12`, `Page 3 of 10`)?
///
/// Dùng khi nơi gọi BIẾT đây là một dòng của tài liệu (tab Đọc, «Tạo bản
/// đọc»); [speechTextForTts] tự áp dụng khi văn bản có nhiều dòng.
bool isPageMarkerLine(String line) {
  final t = line.trim();
  return t.isNotEmpty && _pageMarkerLine.hasMatch(t);
}

/// Dòng chỉ có cấu trúc (rào code, dòng kẻ, phân cách bảng) — không có gì
/// để đọc.
bool isStructuralLine(String line) => _structuralLine.hasMatch(line);

/// Chữ ĐỌC THÀNH TIẾNG của MỘT dòng: bỏ ký hiệu trình bày, giữ nội dung.
///
/// Trả `''` khi dòng không còn chữ hay số nào để đọc.
String cleanSpeechLine(String line) {
  if (line.trim().isEmpty || isStructuralLine(line)) return '';
  var s = line.replaceAll(_invisible, '');

  // Cấu trúc đầu dòng (Markdown / ghi chú).
  final unheaded = s.replaceFirst(_heading, '');
  s = unheaded.length == s.length
      ? unheaded
      : unheaded.replaceFirst(_headingTail, '');
  s = s.replaceFirst(_blockquote, '');
  s = s.replaceFirst(_bullet, '');
  s = s.replaceFirst(_taskBox, '');

  // Link, ảnh, URL, thẻ HTML, chú thích.
  s = s.replaceAllMapped(_image, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_link, (m) => m[1] ?? '');
  s = s.replaceAll(_autoLink, '');
  s = s.replaceAll(_url, '');
  s = s.replaceAll(_htmlTag, ' ');
  s = s.replaceAll(_footnoteRef, '');
  s = s.replaceAll(_numericCitation, '');
  s = s.replaceAll(_superscriptDigits, '');

  // Mục lục (dẫn chấm + số trang), chuỗi kẻ, chỗ trống.
  s = s.replaceFirst(_leaderWithPage, '');
  s = s.replaceAll(_fillRuns, ' ');

  // Nhấn mạnh: giữ chữ, bỏ ký hiệu bao quanh.
  s = s.replaceAllMapped(_bold, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_boldUnderscore, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_strike, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_italicStar, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_italicUnderscore, (m) => m[1] ?? '');
  s = s.replaceAllMapped(_inlineCode, (m) => m[1] ?? '');

  // Ký hiệu mồ côi, mũi tên, emoji.
  s = s.replaceAll(_strayMarks, ' ');
  s = s.replaceAll(_arrow, ', ');
  s = s.replaceAll(_emoji, ' ');

  // Bảng: `a | b | c` ⇒ `a, b, c` (chỉ khi có từ hai dấu `|`).
  if ('|'.allMatches(s).length >= 2) {
    s = s.replaceAll(RegExp(r'\s*\|\s*'), ', ');
  }

  // Dọn khoảng trắng và dấu câu mồ côi do các bước trên để lại.
  s = s.replaceAll(_emptyBrackets, ' ');
  s = s.replaceAll(_spaces, ' ');
  s = s.replaceAllMapped(_spaceBeforePunct, (m) => m[1]!);
  s = s.replaceAllMapped(_repeatedSeparators, (m) => m[1]!);
  s = s.replaceFirst(_leadingSeparators, '');
  s = s.replaceFirst(_trailingSeparators, '');
  s = s.trim();
  return _speakable.hasMatch(s) ? s : '';
}

/// Chữ ĐỌC THÀNH TIẾNG của [text] (một câu, một dòng hay cả tài liệu).
///
/// Làm sạch TỪNG dòng bằng [cleanSpeechLine]. Khi [text] có từ hai dòng có
/// nội dung trở lên (tức là một tài liệu), các dòng chỉ là số trang cũng bị
/// bỏ. Trả `''` khi không còn gì để đọc.
String speechTextForTts(String text) {
  if (text.trim().isEmpty) return '';
  final lines = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final document = lines.where((l) => l.trim().isNotEmpty).length > 1;
  final out = <String>[];
  for (final line in lines) {
    if (document && isPageMarkerLine(line)) continue;
    final cleaned = cleanSpeechLine(line);
    if (cleaned.isNotEmpty) out.add(cleaned);
  }
  return out.join('\n');
}

/// Đoạn đọc của một TÀI LIỆU, cắt THEO DÒNG — đúng như tab Đọc đọc trực tiếp
/// (mỗi dòng một lần `speak`, mỗi lần cắt bằng `chunkTextForTts`).
///
/// «Tạo bản đọc» dùng hàm này để đoạn của nó trùng chữ — và vì thế trùng
/// khoá cache — với đoạn đã nghe trực tiếp. [chunker] là `chunkTextForTts`
/// (truyền vào để file này không phụ thuộc bộ cắt).
List<String> speechChunksByLine(
  String text,
  int maxChars,
  List<String> Function(String text, int maxChars) chunker, {
  bool clean = true,
}) {
  final out = <String>[];
  for (final line
      in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
    if (clean && isPageMarkerLine(line)) continue;
    // Nguyên văn: giữ đúng chữ của dòng như tab Đọc đưa cho `speak` (không
    // trim — `chunkTextForTts` giữ nguyên câu ngắn ⇒ trùng khoá cache).
    final spoken = clean ? cleanSpeechLine(line) : line;
    if (spoken.trim().isEmpty) continue;
    out.addAll(chunker(spoken, maxChars));
  }
  return out;
}
