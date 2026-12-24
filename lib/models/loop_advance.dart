// lib/models/loop_advance.dart
// PSRC-275 — tính vùng lặp KẾ TIẾP khi bấm nút "Lặp câu tiếp" / "Lặp đoạn tiếp".
//
// Trước đây logic này nằm inline trong `_advanceToNextSentence`
// (`lib/widgets/ab_loop_controls.dart`) nên KHÔNG test được ở host VM, và có
// hai lỗi thời gian:
//
//   1. File ĐÃ có lời nhưng vùng A–B nằm gọn trong MỘT câu ⇒ không có "câu
//      kế tiếp" nên rơi về nhánh cắt 10 giây tuỳ tiện, lệch hẳn mốc câu.
//   2. File CHƯA có lời ⇒ độ dài đoạn mới hard-code 10 giây thay vì giữ đúng
//      B − A. Ví dụ A = 10 s, B = 20 s phải ra 20 → 30 s.
//
// Hàm dưới đây THUẦN (không I/O, không state) nên test được.
//
// LISTEN-AB-CONTEXT-001 (THƯ-39, Owner duyệt 2026-12-24) — hợp đồng MỚI thay
// điều kiện "A hoặc B phải trùng mốc dòng trong 50 ms" của PSRC-275, vốn làm
// owner thấy "dù đã có lời vẫn chỉ chuyển theo khoảng": người dùng đặt A–B
// nằm trọn TRONG một câu (không chạm biên nào) là trường hợp thường gặp nhất,
// không phải ngoại lệ. Nay mặc định Tự động xác định câu tương ứng với vùng
// A–B từ mốc câu hợp lệ của bài đang phát rồi đi câu kế tiếp; chỉ khi không
// có mốc hợp lệ (văn bản thuần chưa đồng bộ thời gian) mới đi theo khoảng
// đúng B − A và UI phải báo rõ. Xem ADR-0102.
//
// BỔ SUNG nghiệm thu Hub (2026-12-24): phân biệt dữ liệu ĐỦ tin cậy để xác
// định câu hiện tại/câu kế với trường hợp không đủ an toàn (một mốc đơn, A
// trước dòng đầu, vùng A–B trải nhiều câu, câu kế là câu cuối thiếu mốc kết
// thúc thật) — thiếu tin cậy thì Tự động đi theo khoảng và UI khai rõ,
// Theo câu dừng tại chỗ; không bao giờ biến ước lượng (span sao chép) thành
// mốc đáng tin. Độ dài vùng giữ NGUYÊN chính xác: theo khoảng đúng B − A,
// theo câu đúng biên mốc — không còn nới tối thiểu 400 ms âm thầm.

/// Cách nút lặp tiếp được chọn (THƯ-39) — lựa chọn của người dùng trong một
/// phiên nghe. KHÔNG lưu qua khởi động lại app (chưa có thỏa thuận lưu vĩnh
/// viễn); giá trị mặc định là [auto].
enum LoopAdvanceMode {
  /// Tự động theo ngữ cảnh: có mốc câu hợp lệ ⇒ theo câu; không có ⇒ theo
  /// khoảng B − A (UI báo rõ khi rơi về khoảng).
  auto,

  /// Luôn theo câu. Không có dữ liệu mốc hợp lệ, hoặc mốc chưa Đủ tin cậy
  /// để xác định câu hiện tại/câu kế ⇒ KHÔNG bịa mốc, KHÔNG âm thầm theo
  /// khoảng: kết quả mang [LoopAdvanceBasis.sentenceUnavailable] và vùng
  /// giữ nguyên để UI báo cho người dùng.
  sentence,

  /// Luôn theo khoảng: A mới = B cũ, B mới = A mới + (B − A) cũ, dù có lời.
  interval,
}

/// Căn cứ thực tế đã dùng để tính vùng kế tiếp — UI hiển thị và thông báo
/// theo giá trị này để nhãn LUÔN khớp việc nút sắp làm (một nguồn, cùng
/// hàm thuần với [_compute] ở dưới).
enum LoopAdvanceBasis {
  /// Vùng mới lấy từ mốc câu lời hợp lệ.
  sentence,

  /// Vùng mới suy ra từ độ dài B − A (không có mốc câu hợp lệ, hoặc người
  /// dùng chọn Theo khoảng).
  interval,

  /// Đã ở câu cuối nhận diện được mà không còn câu tiếp — vùng giữ nguyên.
  lastSentence,

  /// Người dùng chọn Theo câu nhưng bài không có mốc câu hợp lệ (hoặc mốc
  /// chưa đủ tin cậy) — vùng giữ nguyên, không giả vờ theo câu. UI phân
  /// biệt hai sub-case qua [LoopAdvanceResult.hasValidSentenceMarkers].
  sentenceUnavailable,

  /// B đã chạm cuối file (khi biết thời lượng) — không còn đoạn tiếp.
  endOfFile,

  /// Vùng A–B chưa hợp lệ (B ≤ A) — không đoán, vùng giữ nguyên.
  invalidRegion,
}

/// Kết quả tính vùng lặp kế tiếp.
class LoopAdvanceResult {
  const LoopAdvanceResult({
    required this.start,
    required this.end,
    required this.usedLyrics,
    required this.reachedEnd,
    required this.basis,
    required this.mode,
    required this.hasValidSentenceMarkers,
  });

  /// Mốc A mới.
  final Duration start;

  /// Mốc B mới.
  final Duration end;

  /// `true` khi vùng mới lấy từ mốc câu lời (LRC). Tương đương
  /// `basis == LoopAdvanceBasis.sentence` — giữ lại để caller cũ khỏi sửa.
  final bool usedLyrics;

  /// `true` khi KHÔNG di chuyển vùng (câu cuối / cuối file / vùng chưa hợp
  /// lệ / Theo câu mà thiếu mốc): caller nên báo người dùng thay vì lặng lẽ
  /// cắt một đoạn bịa. Đọc [basis] để biết lý do cụ thể.
  final bool reachedEnd;

  /// Căn cứ thực tế của lần tính này (câu / khoảng / không di chuyển + lý do).
  final LoopAdvanceBasis basis;

  /// Chế độ được yêu cầu lúc tính (Tự động / Theo câu / Theo khoảng).
  final LoopAdvanceMode mode;

  /// Bài đang phát có mốc câu hợp lệ sau khi làm sạch ([sanitizeLoopLineStarts])
  /// hay không — độc lập với chế độ đang chọn.
  final bool hasValidSentenceMarkers;

  @override
  String toString() =>
      'LoopAdvanceResult($start → $end, basis=$basis, mode=$mode, '
      'usedLyrics=$usedLyrics, reachedEnd=$reachedEnd)';
}

/// Độ dài tối thiểu của một vùng lặp (hợp đồng PSRC-275 cũ).
///
/// Nghiệm thu Hub cho THƯ-39 (2026-12-24): hằng số KHÔNG còn được áp dụng
/// để nới vùng — độ dài giữ nguyên CHÍNH XÁC (theo khoảng đúng B − A, theo
/// câu đúng biên mốc) vì nới âm thầm làm sai hợp đồng (đoạn 200 ms bị thành
/// 400 ms). Vùng 0 ms không thể sinh ra từ mốc thật vì
/// [sanitizeLoopLineStarts] đã loại trùng và sắp xếp chặt. Constant giữ lại
/// cho tương thích API của caller/test cũ.
const Duration kMinLoopAdvanceSpan = Duration(milliseconds: 400);

/// Trần độ dài cũ của nhánh theo khoảng (PSRC-275).
///
/// THƯ-39: không còn áp trần này nữa — Owner chốt "B mới = A mới + độ dài
/// A–B cũ", không tùy tiện đổi độ dài chỉ vì đoạn dài. Constant giữ lại để
/// caller cũ (nếu có) không vỡ biên dịch; ghi rõ là bị bỏ áp từ THƯ-39.
@Deprecated('THƯ-39 bỏ trần độ dài theo khoảng; xem ADR-0102')
const Duration kMaxLoopAdvanceSpan = Duration(minutes: 10);

/// Sai số cho phép khi xác định mốc A thuộc câu nào. LRC sinh từ STT có thể
/// lệch vài ms so với mốc người dùng bấm, nên so tuyệt đối sẽ trượt.
const Duration kLineMatchTolerance = Duration(milliseconds: 50);

/// Làm sạch mốc dòng lời thành danh sách dùng được cho phép tính THƯ-39:
/// bỏ mốc âm, bỏ mốc từ thời lượng trở đi (khi biết thời lượng), sắp xếp tăng
/// dần và bỏ mốc trùng nguyên văn.
///
/// Quan trọng: thuần biến đổi, KHÔNG sửa dữ liệu gốc ở nơi lưu (dòng lời trong
/// provider giữ nguyên). Đầu vào sai thứ tự / trùng / âm / ngoài thời lượng đều
/// được xử lý tại đây thay vì tin caller đã sort (hợp đồng cũ đòi caller sort
/// — một chỗ quên sort là mốc sai toàn bài).
List<Duration> sanitizeLoopLineStarts(
  List<Duration> lineStarts, {
  Duration? duration,
}) {
  final cleaned = <Duration>[];
  for (final start in lineStarts) {
    if (start.isNegative) continue;
    if (duration != null && duration > Duration.zero && start >= duration) {
      continue;
    }
    cleaned.add(start);
  }
  cleaned.sort();
  final deduped = <Duration>[];
  for (final start in cleaned) {
    if (deduped.isEmpty || deduped.last != start) deduped.add(start);
  }
  return deduped;
}

/// PSRC-275 — A hoặc B có trùng mốc bắt đầu của một dòng lời không (trong sai số
/// [kLineMatchTolerance]).
///
/// THƯ-39: hàm này KHÔNG còn là cổng quyết định theo câu / theo khoảng —
/// vùng nằm trọn trong câu mà không trùng biên vẫn theo câu ở chế độ Tự động.
/// Giữ lại làm API tương thích cho caller cũ và để test đối chiếu "đúng biên".
bool loopRegionAlignsWithLines(Duration a, Duration b, List<Duration> lineStarts) {
  for (final line in lineStarts) {
    if ((line - a).abs() <= kLineMatchTolerance) return true;
    if ((line - b).abs() <= kLineMatchTolerance) return true;
  }
  return false;
}

/// THƯ-39 — chỉ số câu chứa mốc [a] trong [lines] ĐÃ làm sạch.
///
/// Câu chứa A = dòng cuối có mốc bắt đầu ≤ A + sai số [kLineMatchTolerance]
/// (sai số để mốc A đặt lệch vài ms trước biên vẫn tính thuộc câu sắp tới,
/// đúng tinh thần dung sai cũ). A đứng trước dòng đầu tiên ⇒ -1 (chưa vào
/// câu nào; câu kế tiếp khi đó là dòng đầu tiên).
int _sentenceIndexContaining(Duration a, List<Duration> lines) {
  final limit = a + kLineMatchTolerance;
  var containing = -1;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i] <= limit) {
      containing = i;
    } else {
      break;
    }
  }
  return containing;
}

/// Nghiệm thu Hub cho THƯ-39 — dữ liệu mốc có ĐỦ tin cậy để xác định "câu
/// chứa A" không, trong [lines] ĐÃ làm sạch:
///  * cần ít nhất 2 mốc — một mốc đơn không tạo thành câu có biên biết được;
///  * A phải thuộc một câu đã xác định (không đứng trước mốc đầu tiên);
///  * vùng [A, B) không được trải quá câu chứa A (B vượt mốc bắt đầu của câu
///    sau) — khi đó vùng không "tương ứng" với một câu duy nhất.
///
/// Thiếu một điều kiện ⇒ không đủ an toàn: Tự động đi theo khoảng (UI khai
/// rõ qua [LoopAdvanceResult.hasValidSentenceMarkers]), Theo câu dừng tại
/// chỗ. Câu kế là câu cuối (thiếu mốc kết thúc thật) cũng thuộc nhóm chưa
/// đủ tin cậy — xử lý ở nhánh theo câu trong [computeNextLoopRegion], không
/// bịa B bằng độ dài đoạn cũ.
bool _sentenceDataSufficient(Duration a, Duration b, List<Duration> lines) {
  if (lines.length < 2) return false;
  final idx = _sentenceIndexContaining(a, lines);
  if (idx < 0) return false;
  if (idx + 1 < lines.length && b > lines[idx + 1]) return false;
  return true;
}

/// THƯ-39 — tính vùng lặp kế tiếp theo [mode].
///
/// Neo của phép "theo câu" là mốc A (giữ nguyên ngữ nghĩa đã nghiệm thu ở
/// PSRC-275 cho ca đúng biên: vùng 10–20 với mốc 10/20/30 ⇒ câu kế 20–30):
/// xác định câu chứa A rồi lấy câu ngay sau nó làm vùng mới, đầu vùng = mốc
/// của câu kế, cuối vùng = mốc của câu sau nữa — luôn là biên THẬT từ dữ
/// liệu, không sao chép độ dài đoạn cũ làm B cho câu cuối.
///
/// Chỉ theo câu khi dữ liệu ĐỦ tin cậy (xem [_sentenceDataSufficient]) và
/// câu kế không phải câu cuối thiếu mốc kết thúc:
///
/// Lời từng phần (partial STT chưa kết thúc — [markersComplete] = false,
/// do nguồn khai báo chứ không suy từ số mốc) không bao giờ đủ tin cậy:
/// Tự động theo khoảng, Theo câu báo chưa đủ, không tuyên bố câu cuối dù
/// đã có nhiều mốc. Khi lời hoàn chỉnh về sau, căn cứ mới áp từ lần bấm
/// tiếp theo.
///
///   • Tự động + đủ tin cậy ⇒ theo câu như trên.
///   • Tự động + không mốc / chưa đủ tin cậy ⇒ theo khoảng, `basis ==
///     interval` (UI báo rõ qua `hasValidSentenceMarkers` phân biệt "chưa có
///     lời hợp lệ" và "mốc chưa đủ tin cậy" — không bịa mốc câu).
///   • Theo câu + không mốc / chưa đủ tin cậy ⇒
///     [LoopAdvanceBasis.sentenceUnavailable], giữ nguyên vùng.
///   • Theo khoảng ⇒ luôn dịch đúng B − A, kể cả khi có lời.
///   • Ở câu cuối đã nhận diện được ⇒ [LoopAdvanceBasis.lastSentence], giữ
///     nguyên vùng trong MỌI chế độ muốn theo câu (không lặng lẽ đổi sang
///     khoảng — Owner chốt rõ điểm này).
///
/// [lineStarts] chưa cần sắp xếp: được làm sạch qua [sanitizeLoopLineStarts].
/// [duration] là tổng thời lượng file nếu biết, để không đặt mốc vượt file.
LoopAdvanceResult computeNextLoopRegion({
  required Duration a,
  required Duration b,
  required List<Duration> lineStarts,
  Duration? duration,
  LoopAdvanceMode mode = LoopAdvanceMode.auto,
  bool markersComplete = true,
}) {
  final validLines = sanitizeLoopLineStarts(lineStarts, duration: duration);
  final hasMarkers = validLines.isNotEmpty;

  LoopAdvanceResult unchanged(LoopAdvanceBasis basis) => LoopAdvanceResult(
        start: a,
        end: b,
        usedLyrics: false,
        reachedEnd: true,
        basis: basis,
        mode: mode,
        hasValidSentenceMarkers: hasMarkers,
      );

  // Vùng A–B chưa hợp lệ ⇒ không đoán, trả lại đúng vùng cũ.
  if (b <= a) return unchanged(LoopAdvanceBasis.invalidRegion);

  // Đã chạm cuối file ⇒ không còn đoạn nào để lặp.
  if (duration != null && duration > Duration.zero && b >= duration) {
    return unchanged(LoopAdvanceBasis.endOfFile);
  }

  final span = b - a;

  // ── Theo câu (Tự động khi có mốc, hoặc Theo câu bắt buộc) ──────────────
  final wantsSentence = mode != LoopAdvanceMode.interval;
  if (wantsSentence) {
    if (!hasMarkers) {
      // Tự động thiếu mốc ⇒ rơi xuống khoảng ở dưới (và báo rõ qua basis).
      // Theo câu bắt buộc thiếu mốc ⇒ dừng tại chỗ, không giả vờ theo câu.
      if (mode == LoopAdvanceMode.sentence) {
        return unchanged(LoopAdvanceBasis.sentenceUnavailable);
      }
    } else {
      // Có mốc: chỉ theo câu khi dữ liệu ĐỦ tin cậy và câu kế có mốc kết
      // thúc thật. Mốc đơn / A trước dòng đầu / vùng trải nhiều câu / câu
      // kế là câu cuối / lời từng phần chưa kết thúc ⇒ chưa đủ an toàn
      // (nghiệm thu Hub) — ước lượng không bao giờ thành mốc đáng tin.
      final sufficient =
          markersComplete && _sentenceDataSufficient(a, b, validLines);
      final idx = _sentenceIndexContaining(a, validLines);
      if (sufficient && idx >= validLines.length - 1) {
        // A đã nằm trong câu cuối nhận diện được — không còn câu nào để
        // nhảy. THƯ-39: giữ vùng + báo câu cuối, TUYỆT ĐỐI không rơi về
        // khoảng.
        return unchanged(LoopAdvanceBasis.lastSentence);
      }
      if (sufficient && idx + 1 < validLines.length - 1) {
        final nextStart = validLines[idx + 1];
        final nextEnd = validLines[idx + 2];
        return LoopAdvanceResult(
          start: nextStart,
          end: _clampEnd(nextStart, nextEnd, duration),
          usedLyrics: true,
          reachedEnd: false,
          basis: LoopAdvanceBasis.sentence,
          mode: mode,
          hasValidSentenceMarkers: true,
        );
      }
      if (mode == LoopAdvanceMode.sentence) {
        return unchanged(LoopAdvanceBasis.sentenceUnavailable);
      }
      // Tự động + chưa đủ tin cậy ⇒ khoảng ở dưới; hasValidSentenceMarkers
      // vẫn true để UI báo "mốc chưa đủ tin cậy" thay vì "chưa có lời".
    }
  }

  // ── Theo khoảng: A mới = B cũ, giữ NGUYÊN độ dài B − A (THƯ-39 bỏ trần
  // 10 phút cũ). Chỉ kẹp theo thời lượng file ở _clampEnd.
  //   5–8   ⇒ 8–11   ⇒ 11–14
  //   15–40 ⇒ 40–65  (1:05)
  final nextStart = b;
  return LoopAdvanceResult(
    start: nextStart,
    end: _clampEnd(nextStart, nextStart + span, duration),
    usedLyrics: false,
    reachedEnd: false,
    basis: LoopAdvanceBasis.interval,
    mode: mode,
    hasValidSentenceMarkers: hasMarkers,
  );
}

/// THƯ-39 — xem trước căn cứ của lần bấm "lặp tiếp" tới mà KHÔNG di chuyển
/// vùng. UI dùng chính hàm này (qua player) để nhãn nút và dòng trạng thái
/// khớp đúng việc sắp làm; vì cùng một phép tính với [computeNextLoopRegion]
/// nên nhãn không bao giờ lệch hành vi.
LoopAdvanceResult previewNextLoopRegion({
  required Duration a,
  required Duration b,
  required List<Duration> lineStarts,
  Duration? duration,
  LoopAdvanceMode mode = LoopAdvanceMode.auto,
  bool markersComplete = true,
}) =>
    computeNextLoopRegion(
      a: a,
      b: b,
      lineStarts: lineStarts,
      duration: duration,
      mode: mode,
      markersComplete: markersComplete,
    );

/// Kẹp mốc cuối vùng mới theo độ dài file khi đã biết độ dài — NHƯNG giữ
/// nguyên độ dài vùng chính xác (theo khoảng đúng B − A; theo câu đúng biên
/// mốc kế tiếp). Nghiệm thu Hub cho THƯ-39: bỏ nới tối thiểu
/// [kMinLoopAdvanceSpan] âm thầm vì nó đổi độ dài người dùng đã đặt (đoạn
/// 200 ms thành 400 ms). Vùng 0 không sinh được: nhánh khoảng đã chặn
/// `B >= duration` ở trên nên đầu vùng luôn trước cuối file, nhánh theo câu
/// lấy từ hai mốc liên tiếp đã loại trùng trong [sanitizeLoopLineStarts].
Duration _clampEnd(Duration start, Duration end, Duration? duration) {
  var result = end;
  final known =
      (duration == null || duration <= Duration.zero) ? null : duration;
  if (known != null && known > start && result > known) {
    result = known;
  }
  if (result < start) result = start;
  return result;
}
