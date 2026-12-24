import 'dart:async';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../models/color_mode.dart';
import '../../../services/syntax_highlighter_service.dart';
import '../models/pdf_sentence_cue.dart';
import '../models/pdf_word_info.dart';
import 'pdf_geometry.dart';

/// Nạp chữ một trang cho TTS THẤT BẠI (quá hạn `loadText` hoặc `loadText`
/// ném lỗi) — phân biệt hẳn với trang rỗng thật / trang scan không lớp chữ.
///
/// Trước đây `extractSentences` bắt TimeoutException rồi trả `[]` và CACHE
/// `[]` đó luôn: một trang chỉ chậm quá 12 giây bị coi là không có chữ, bị
/// bỏ đọc âm thầm cho tới khi cache bị xoá (phản hồi HUB trên PR #377,
/// PDF-SPEECH-AUDIT-001). Nay lỗi được ném ra (`isTimeout` tách bạch hai
/// nguyên nhân) và KHÔNG ghi cache, để vòng đọc hiện lỗi + cho thử lại.
class PdfSentenceLoadException implements Exception {
  PdfSentenceLoadException(this.pageIndex, this.cause, {required this.isTimeout});

  final int pageIndex;
  final Object cause;

  /// `true` = quá hạn chờ `loadText`; `false` = `loadText` ném lỗi khác.
  final bool isTimeout;

  @override
  String toString() =>
      'PdfSentenceLoadException(page $pageIndex, timeout: $isTimeout): $cause';
}

/// Trích chữ + toạ độ từ một trang PDF.
///
/// Hai luồng dùng chung dữ liệu này:
///  1) overlay tô màu theo từ (cần `bounds` từng từ),
///  2) TTS "karaoke" theo câu (cần `PdfSentenceCue` + rect theo dòng).
class PdfTextExtractor {
  /// Dòng kết thúc một câu khi tách câu cho TTS: dấu kết thúc, cho phép nháy
  /// đóng/ngoặc đóng đứng sau.
  ///
  /// VIẾT BẰNG RAW STRING 3 NHÁY. Trong `r'...'` một nháy, `\'` **không** thoát
  /// được nháy — chuỗi kết thúc ngay sau `\`, phần còn lại bị parser hiểu thành
  /// mã nguồn → ~20 error dây chuyền trong `flutter analyze` của CI mà grep mã
  /// thường không đọc ra. `test/pdf_reader/pdf_text_cleaning_test.dart` khóa
  /// hành vi này lại.
  static final RegExp sentenceEndPattern = RegExp(r'''[.!?…]["'”’)\]]*$''');

  // Cache per-page. Key phải tính tới CẢ colorMode lẫn nhu cầu phân tích từ,
  // vì với ColorMode.none code cũ bỏ qua `analyzeWord` → recall markers (vốn
  // đọc `analyzed`) vĩnh viễn không hiện khi người dùng tắt tô màu
  // (READ-630-03). Cache key bên dưới sửa đúng chỗ đó.
  final Map<int, List<PdfWordInfo>> _pageCache = {};
  final Map<int, String> _pageCacheKey = {};
  final Map<int, String> _textCache = {};
  final Map<int, List<PdfSentenceCue>> _sentenceCache = {};

  /// Extract toàn bộ text của một page (plain string).
  Future<String> extractPageText(PdfPage page, int pageIndex) async {
    final cached = _textCache[pageIndex];
    if (cached != null && cached.isNotEmpty) return cached;

    try {
      final textPage = await page.loadText();
      if (textPage == null) {
        return '';
      }
      final text = cleanExtractedText(textPage.fullText);
      if (text.isNotEmpty) {
        _textCache[pageIndex] = text;
      }
      return text;
    } catch (e) {
      debugPrint('PdfTextExtractor: error extracting page $pageIndex: $e');
      return '';
    }
  }

  /// Xóa các mục rỗng trong cache text để trích xuất lại đủ mọi trang.
  void clearEmptyTextCache() {
    _textCache.removeWhere((_, value) => value.trim().isEmpty);
  }

  /// Extract toàn bộ document thành string (dùng cho Text Mode).
  ///
  /// [onProgress] được gọi sau mỗi trang để UI hiện tiến độ — trước đây vòng lặp
  /// này chạy im lặng trên UI isolate nên file vài trăm trang trông như app treo.
  Future<String> extractFullText(
    PdfDocument document, {
    void Function(int pageIndex, int pageCount)? onProgress,
  }) async {
    final buffer = StringBuffer();
    final count = document.pages.length;
    for (int i = 0; i < count; i++) {
      final pageText = await extractPageText(document.pages[i], i);
      if (pageText.isNotEmpty) {
        buffer.writeln(pageText);
        buffer.writeln();
      }
      onProgress?.call(i, count);
      // Nhả UI isolate để app không bị coi là đơ trên file lớn.
      if (i % 8 == 7) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return buffer.toString();
  }

  /// Words + vị trí để overlay tô màu / recall marker / hit-test chạm.
  Future<List<PdfWordInfo>> extractWordsWithPositions(
    PdfPage page,
    int pageIndex,
    ColorMode colorMode, {
    bool needsAnalysis = false,
  }) async {
    final cacheKey = '${colorMode.name}|$needsAnalysis';
    if (_pageCache.containsKey(pageIndex) &&
        _pageCacheKey[pageIndex] == cacheKey) {
      return _pageCache[pageIndex]!;
    }

    try {
      final textPage = await page.loadText();
      if (textPage == null) return const [];

      final fullText = textPage.fullText;
      final charRects = textPage.charRects;
      final analyze = colorMode != ColorMode.none || needsAnalysis;

      final words = <PdfWordInfo>[];
      for (final m in RegExp(r'\S+').allMatches(fullText)) {
        final token = m.group(0)!.trim();
        if (token.isEmpty) continue;

        final bounds = _rectFromCharRects(charRects, m.start, m.end);

        final normalized = token.toLowerCase().replaceAll(RegExp(r'[^\w]'), '');
        final analyzed = (analyze && normalized.isNotEmpty)
            ? SyntaxHighlighterService.instance.analyzeWord(normalized)
            : null;

        words.add(PdfWordInfo(
          text: token,
          bounds: bounds,
          pageIndex: pageIndex,
          startOffset: m.start,
          endOffset: m.end,
          contextSnippet: _extractContextSnippet(fullText, m.start, m.end),
          analyzed: analyzed,
        ));
      }

      _pageCache[pageIndex] = words;
      _pageCacheKey[pageIndex] = cacheKey;
      return words;
    } catch (e) {
      debugPrint(
          'PdfTextExtractor: error extracting words page $pageIndex: $e');
      return const [];
    }
  }

  /// Tách trang thành từng CÂU kèm rect theo dòng — nền cho TTS karaoke và cho
  /// "lặp lại câu đang đọc".
  ///
  /// `fullText` của PDFium có một dòng văn bản = một dòng trong chuỗi, nên ta lấy
  /// dòng làm đơn vị dựng rect rồi gom thành câu. Nhờ vậy:
  ///  - rect tô sáng khớp hình dạng câu (không phải một khối chữ nhật khổng lồ
  ///    phủ cả khoảng trắng cuối dòng),
  ///  - offset vẫn neo trên text thô → reopened đúng `VocabContext`.
  /// Tách câu của một trang. Ném [PdfSentenceLoadException] khi nạp chữ
  /// thất bại — KHÔNG trả `[]` và KHÔNG cache thất bại (xem
  /// [extractSentencesFromLoader]). Trang rỗng thật / không lớp chữ vẫn
  /// trả `[]` bình thường (và có cache).
  Future<List<PdfSentenceCue>> extractSentences(
    PdfPage page,
    int pageIndex,
  ) {
    return extractSentencesFromLoader(pageIndex, () async {
      final textPage = await page.loadText();
      if (textPage == null) return null;
      return (fullText: textPage.fullText, charRects: textPage.charRects);
    });
  }

  /// Seam nạp chữ có tiêm [loader] — lõi của [extractSentences], tách ra để
  /// test được hành vi timeout/lỗi/cache mà không cần pdfrx (test giả lập
  /// loader treo, loader ném lỗi, loader trả kết quả về muộn sau timeout).
  ///
  /// Hợp đồng (PDF-SPEECH-AUDIT-001, phản hồi HUB):
  ///  - loader quá hạn ([timeout], mặc định 12s — `page.loadText()` có thể
  ///    treo với PDF hỏng/lớn) hoặc ném lỗi → ném [PdfSentenceLoadException],
  ///    KHÔNG ghi `_sentenceCache`: lần gọi sau nạp lại từ đầu, không mất
  ///    trang âm thầm. Kết quả của loader về muộn sau timeout bị bỏ qua
  ///    (không ghi cache) vì `await` đã ném lỗi trước khi tới dòng cache.
  ///  - loader trả `null` (trang không có lớp chữ) hoặc chữ rỗng → cache
  ///    `[]` như cũ: đó là đáp án xác định "trang này không có chữ để đọc".
  ///  - loader thành công → cache theo [pageIndex] như cũ.
  ///
  /// Lưu ý giới hạn: `.timeout()` không huỷ được future nền tảng. Nếu người
  /// dùng bấm Stop trong lúc đang chờ, loader nền vẫn chạy tới khi xong
  /// (tối đa [timeout] ở phía caller này) nhưng vòng đọc tự bỏ kết quả qua
  /// session guard; cache chỉ được ghi khi loader về đích đúng hạn.
  Future<List<PdfSentenceCue>> extractSentencesFromLoader(
    int pageIndex,
    Future<({String fullText, List<PdfRect> charRects})?> Function() loader, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final cached = _sentenceCache[pageIndex];
    if (cached != null) return cached;

    final ({String fullText, List<PdfRect> charRects})? textPage;
    try {
      textPage = await loader().timeout(timeout);
    } on TimeoutException catch (e) {
      debugPrint(
          'PdfTextExtractor: loadText quá hạn trang $pageIndex — không cache, báo lỗi để thử lại');
      throw PdfSentenceLoadException(pageIndex, e, isTimeout: true);
    } catch (e) {
      debugPrint(
          'PdfTextExtractor: loadText lỗi trang $pageIndex: $e — không cache, báo lỗi để thử lại');
      throw PdfSentenceLoadException(pageIndex, e, isTimeout: false);
    }

    if (textPage == null) {
      _sentenceCache[pageIndex] = const [];
      return const [];
    }
    final cues = buildSentencesFromText(
      textPage.fullText,
      textPage.charRects,
      pageIndex,
    );
    _sentenceCache[pageIndex] = cues;
    return cues;
  }

  /// Hàm tách câu THUẦN (không chạm `page.loadText`) — seam để test trực tiếp
  /// không cần pdfrx (PDF-SPEECH-AUDIT-001: kiểm tách câu tiếng Việt/Anh, xuống
  /// dòng không dấu chấm, đoạn ngắn/dài, thứ tự/offset).
  ///
  /// Quy tắc gộp/dứt câu:
  ///  - dòng kết thúc bằng dấu chấm câu (`sentenceEndPattern`) → dứt câu;
  ///  - đoạn gộp đạt ≥ 300 ký tự (`tooLong`) → dứt để không thành một câu quá
  ///    dài (tránh quá hạn tổng hợp);
  ///  - dòng CUỐI → dứt (không bỏ sót câu chưa có dấu chấm);
  ///  - dòng NGẮN không dấu chấm CHỈ tách thành câu riêng khi nó ĐỨNG RIÊNG
  ///    (có một dòng trống phía sau — ngắt đoạn thật, ví dụ tiêu đề). Dòng bẻ
  ///    gãy giữa câu (không ngắt đoạn) phải được GỘP tiếp → không khựng khi gặp
  ///    xuống dòng không dấu chấm (báo lỗi Owner 1.40.7+52).
  List<PdfSentenceCue> buildSentencesFromText(
    String fullText, [
    List<PdfRect> charRects = const [],
    int pageIndex = 0,
  ]) {
    final cues = <PdfSentenceCue>[];
    final lineStarts = <int>[];
    final lineEnds = <int>[];
    var cursor = 0;
    for (final raw in fullText.split('\n')) {
      if (raw.trim().isNotEmpty) {
        lineStarts.add(cursor);
        lineEnds.add(cursor + raw.length);
      }
      cursor += raw.length + 1;
    }
    if (lineStarts.isEmpty) return cues;

    // blankAfter[i] = giữa dòng i và dòng không-rỗng kế có ≥1 dòng trống
    // (ngắt đoạn thật). Dùng để PHÂN BIỆT tiêu đề đứng riêng (có ngắt đoạn)
    // với dòng cuối bị bẻ gãy giữa câu (không ngắt đoạn).
    final blankAfter = List<bool>.filled(lineStarts.length, false);
    for (int i = 0; i < lineStarts.length; i++) {
      if (i == lineStarts.length - 1) {
        blankAfter[i] = true; // dòng cuối = biên câu
        continue;
      }
      final gap = fullText.substring(lineEnds[i], lineStarts[i + 1]);
      // ≥2 ký tự '\n' giữa hai dòng = có ít nhất một dòng trống ở giữa
      // (kể cả dòng trống chứa toàn khoảng trắng, không chỉ '\n\n' nguyên văn).
      blankAfter[i] = '\n'.allMatches(gap).length >= 2;
    }

    final buffer = StringBuffer();
    var firstLine = -1;
    for (int i = 0; i < lineStarts.length; i++) {
      final line = fullText.substring(lineStarts[i], lineEnds[i]).trim();
      if (firstLine < 0) firstLine = i;
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(line);

      final accumulated = buffer.toString().trim();
      final endsWithPunctuation = sentenceEndPattern.hasMatch(line);
      final isShortHeading =
          line.length <= 42 && !endsWithPunctuation && blankAfter[i];
      final tooLong = accumulated.length >= 300;

      if (endsWithPunctuation ||
          isShortHeading ||
          tooLong ||
          i == lineStarts.length - 1) {
        final speak = cleanExtractedText(accumulated);
        if (speak.replaceAll(RegExp(r'[^\w]'), '').length >= 2) {
          cues.add(PdfSentenceCue(
            pageIndex: pageIndex,
            startOffset: lineStarts[firstLine],
            endOffset: lineEnds[i],
            speakText: speak,
            lineRects: _lineRectsFor(charRects, lineStarts, lineEnds,
                firstLine, i),
            rectHintSourceText: accumulated,
          ));
        }
        buffer.clear();
        firstLine = -1;
      }
    }
    return cues;
  }

  /// Rect cho từng dòng trong đoạn [fromLine..toLine] (inclusive).
  List<Rect> _lineRectsFor(
    List<PdfRect> charRects,
    List<int> lineStarts,
    List<int> lineEnds,
    int fromLine,
    int toLine,
  ) {
    final rects = <Rect>[];
    for (int li = fromLine; li <= toLine; li++) {
      rects.addAll(_rectPartsFromCharRects(charRects, lineStarts[li], lineEnds[li]));
    }
    return rects;
  }

  /// Gom charRects của một dòng thành 1..n rect.
  ///
  /// Tách khi khoảng hở ngang lớn (> 3 lần bề rộng ký tự trung bình): đó là chữ
  /// thụt đầu dòng, số trang ở lề phải, hoặc hai cột trên cùng một dòng. Không
  /// tách thì một rect duy nhất phủ cả vùng trắng giữa hai cột.
  List<Rect> _rectPartsFromCharRects(
      List<PdfRect> charRects, int start, int end) {
    final boxes = <Rect>[];
    final s = start.clamp(0, charRects.length);
    final e = end.clamp(s, charRects.length);
    for (int i = s; i < e; i++) {
      final r = _pdfRectToRect(charRects[i]);
      // Rect PDF có top > bottom (gốc dưới-trái) nên `r.height` ÂM với mọi
      // PDF thật: phép lọc `height <= 0` cũ loại sạch mọi ô chữ, khiến
      // `lineRects` luôn rỗng (karaoke không tô/không tự cuộn — lane THƯ-31
      // đã đo bằng PDFium thật ở PR #379). Dùng bộ kiểm không gian PDF của
      // repo (`pdf_geometry.dart`): chiều cao đúng nghĩa là top - bottom.
      if (!isPaintablePdfRect(r)) continue;
      boxes.add(r);
    }
    if (boxes.isEmpty) return const [];

    var avgWidth = 0.0;
    for (final b in boxes) {
      avgWidth += b.width;
    }
    avgWidth = avgWidth / boxes.length;
    final gapLimit = avgWidth * 3;

    final out = <Rect>[];
    var current = boxes.first;
    for (int i = 1; i < boxes.length; i++) {
      final next = boxes[i];
      // Chiều cao PDF dương (top - bottom): `current.height` âm nên ngưỡng
      // sameLine cũ luôn âm → mọi ô bị tách riêng lẻ. Ô đã qua
      // `isPaintablePdfRect` nên chiều cao này > 0.
      final height = pdfRectHeight(current);
      final sameLine = (next.top - current.top).abs() < height * 0.6;
      if (next.left - current.right > gapLimit || !sameLine) {
        out.add(current);
        current = next;
      } else {
        current = current.expandToInclude(next);
      }
    }
    out.add(current);
    return out;
  }

  /// Gom bounds từ charRects[start..end) thành một rect bao trọn.
  Rect _rectFromCharRects(List<PdfRect> charRects, int start, int end) {
    if (charRects.isEmpty) return Rect.zero;
    final s = start.clamp(0, charRects.length);
    final e = end.clamp(s, charRects.length);
    if (s >= e) return Rect.zero;

    Rect? out;
    for (int i = s; i < e; i++) {
      final r = _pdfRectToRect(charRects[i]);
      // Cùng bộ kiểm không gian PDF như `_rectPartsFromCharRects` (trước đây
      // `&&` nên rect lật ngược vô tình được giữ — nay nói rõ bằng
      // `isPaintablePdfRect` thay vì may rủi theo dấu của `height`).
      if (!isPaintablePdfRect(r)) continue;
      out = (out == null) ? r : out.expandToInclude(r);
    }
    return out ?? Rect.zero;
  }

  /// Convert PDF PdfRect → Flutter Rect, GIỮ nguyên hệ toạ độ gốc dưới-trái của
  /// PDF. Việc lật trục nằm ở `pdfRectToViewerRect` và overlay painter — hai chỗ
  /// đó dùng chung một công thức nên chạm trúng đâu sáng đúng đó.
  Rect _pdfRectToRect(PdfRect pdfRect) {
    return Rect.fromLTRB(
      pdfRect.left,
      pdfRect.top,
      pdfRect.right,
      pdfRect.bottom,
    );
  }

  String _extractContextSnippet(String source, int start, int end) {
    if (source.isEmpty) return '';

    var left = start.clamp(0, source.length);
    var right = end.clamp(0, source.length);

    while (left > 0) {
      final ch = source[left - 1];
      if (ch == '.' || ch == '!' || ch == '?' || ch == '\n') break;
      left--;
    }

    while (right < source.length) {
      final ch = source[right];
      if (ch == '.' || ch == '!' || ch == '?') {
        right++;
        break;
      }
      if (ch == '\n') break;
      right++;
    }

    if (right - left < 18) {
      left = (start - 72).clamp(0, source.length);
      right = (end + 92).clamp(0, source.length);
    }

    return source
        .substring(left, right)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Làm sạch text extract từ PDF (dùng chung cho TTS + Text Mode).
  String cleanExtractedText(String raw) {
    return raw
        // Xóa soft hyphen (word wrap trong PDF)
        .replaceAll('\u00AD', '')
        // Nối từ bị cắt ngang dòng: "enlighten-\nment" → "enlightenment"
        .replaceAll(RegExp(r'-\n(?=[a-z])'), '')
        // Nhiều space thành 1
        .replaceAll(RegExp(r' {2,}'), ' ')
        // Nhiều newline thành 2 (paragraph break)
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  void clearCache() {
    _pageCache.clear();
    _pageCacheKey.clear();
    _textCache.clear();
    _sentenceCache.clear();
  }

  /// Chỉ huỷ cache của những trang cần vẽ lại — thay cho `clearCache()` toàn
  /// phần, vốn khiến mỗi lần lưu 1 từ lại re-extract cả trang (giật).
  void invalidatePages(Iterable<int> pageIndexes) {
    for (final i in pageIndexes) {
      _pageCache.remove(i);
      _pageCacheKey.remove(i);
      _textCache.remove(i);
      _sentenceCache.remove(i);
    }
  }

  void clearPageCache(int pageIndex) => invalidatePages([pageIndex]);
}
