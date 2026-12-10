// lib/screens/read_mode/services/read_focus_policy.dart
//
// READ-FOCUS-003 — «Một dòng» phải là chế độ TẬP TRUNG thật.
//
// Triệu chứng đo được trước khi sửa: bật «Một dòng» chỉ làm
// `shouldAutoFollowPlayback` trả `false` (read_auto_scroll_policy.dart) — không
// đổi cỡ chữ, không đổi độ tương phản, dòng hiện tại vẫn nền alpha **0.08** +
// viền **0.25** như danh sách thường. Người dùng không thấy khác biệt ⇒ tính
// năng coi như không tồn tại (skill thẩm mỹ, quy tắc 3: «chế độ tập trung phải
// KHÁC HẲN bình thường về cỡ chữ và độ tương phản»).
//
// Tách riêng thành hàm THUẦN DART để đo được bằng số trên CI (không cần dựng
// widget tree). Số dưới đây là *sàn nghiệm thu* trong thư giao việc
// `docs/Bangiao/THU-7-READ-FOCUS-003-2026-12-10.md`:
//   * dòng hiện tại ≥ 1.6× cỡ chữ thường;
//   * dòng khác mờ ≤ 0.35;
//   * nền dòng hiện tại alpha ≥ 0.18, viền ≥ 0.5;
//   * vùng chạm nút chuyển câu ≥ 48 dp, nằm ở 1/3 dưới màn hình.

/// Hệ số cỡ chữ của dòng ĐANG ĐỌC so với cỡ chữ người dùng đặt.
///
/// Chọn đúng 1.6 (không phải 1.4) vì đây là sàn nghiệm thu: ở 1.4 mắt chỉ thấy
/// «to hơn một chút», người dùng vẫn phải nheo như danh sách thường.
const double readFocusFontScale = 1.6;

/// Độ mờ của các dòng KHÔNG phải dòng đang đọc.
///
/// Chọn «mờ đi» (0.35) chứ không «ẩn hẳn»: ẩn hẳn thì mất ngữ cảnh câu trước /
/// câu sau — người đọc không biết mình đang ở đâu trong đoạn, và muốn xem lại
/// câu trước phải thoát chế độ tập trung. Mờ 0.35 vẫn đọc lướt được nhưng
/// không tranh chấp thị giác với dòng chính (skill: «ít chi tiết TRANH NHAU»).
const double readFocusDimOpacity = 0.35;

/// Nền dòng đang đọc: 0.22 (sàn nghiệm thu 0.18, trước khi sửa là 0.08).
const double readFocusBackgroundAlpha = 0.22;

/// Viền dòng đang đọc: 0.55 (sàn nghiệm thu 0.5, trước khi sửa là 0.25).
const double readFocusBorderAlpha = 0.55;

/// Viền dày hơn dòng thường (1.0) để dòng chính «đứng riêng» khỏi nền.
const double readFocusBorderWidth = 2;

/// Vùng chạm tối thiểu (Material / accessibility).
const double readFocusMinTouchTarget = 48;

/// Cạnh nút chuyển câu — lớn hơn sàn 48 dp để ngón cái trên tablet bấm không trượt.
const double readFocusNavButtonSize = 56;

/// Cỡ chữ dòng đang đọc.
///
/// Không đặt trần: người dùng đã chọn cỡ chữ lớn thì chế độ tập trung vẫn phải
/// lớn hơn đúng tỉ lệ đã cam kết; vùng đọc cuộn được nên không tràn.
double readFocusFontSize(double baseFontSize) =>
    baseFontSize * readFocusFontScale;

/// Kết quả đo cho MỘT dòng: cỡ chữ và độ mờ phải vẽ.
class ReadFocusTextSpec {
  const ReadFocusTextSpec({
    required this.fontSize,
    required this.opacity,
    required this.isCurrent,
  });

  /// Cỡ chữ thật của dòng (đã nhân hệ số nếu là dòng đang đọc).
  final double fontSize;

  /// Độ mờ của cả dòng (1.0 = không mờ).
  final double opacity;

  /// Dòng này có phải dòng đang đọc không (quyết định nền/viền).
  final bool isCurrent;
}

/// [isCurrent] = dòng đang đọc (chế độ tập trung); [focusMode] = có đang ở chế
/// độ tập trung không. Ngoài chế độ tập trung, mọi dòng giữ nguyên như cũ
/// (1.0× cỡ chữ, không mờ) — đây là điều kiện «không hồi quy» của việc này.
ReadFocusTextSpec readFocusTextSpec({
  required double baseFontSize,
  required bool focusMode,
  required bool isCurrent,
}) {
  if (!focusMode) {
    return ReadFocusTextSpec(
      fontSize: baseFontSize,
      opacity: 1,
      isCurrent: isCurrent,
    );
  }
  return ReadFocusTextSpec(
    fontSize: isCurrent ? readFocusFontSize(baseFontSize) : baseFontSize,
    opacity: isCurrent ? 1 : readFocusDimOpacity,
    isCurrent: isCurrent,
  );
}

/// Độ đậm nền / viền của một dòng ở chế độ tập trung.
///
/// Trả về `null` khi không phải dòng đang đọc ⇒ tầng vẽ rơi về màu trạng thái
/// cũ (đang đọc TTS / dòng hiện tại / đang phát).
class ReadFocusEmphasis {
  const ReadFocusEmphasis({
    required this.backgroundAlpha,
    required this.borderAlpha,
    required this.borderWidth,
  });

  final double backgroundAlpha;
  final double borderAlpha;
  final double borderWidth;
}

const ReadFocusEmphasis readFocusEmphasis = ReadFocusEmphasis(
  backgroundAlpha: readFocusBackgroundAlpha,
  borderAlpha: readFocusBorderAlpha,
  borderWidth: readFocusBorderWidth,
);

/// Dòng đang đọc có nằm trong **1/3 dưới** màn hình không (kiểm bằng test:
/// toạ độ đỉnh nút / toạ độ tâm dòng so với chiều cao vùng đọc).
///
/// Tách thành hàm để test đo được mà không phụ thuộc cách dựng widget.
bool isInBottomThird({required double top, required double height}) {
  if (height <= 0) return false;
  return top >= height * 2 / 3;
}

/// Tâm dòng đang đọc có ở **giữa** vùng đọc không (sai số nửa dòng).
///
/// «Luôn ở giữa» là yêu cầu của thư: trước đây dòng đang đọc bám 28% chiều cao
/// (`ReadModeController._lineAnchorAlignment`) ⇒ ở chế độ một dòng nó nằm sát
/// trên, mắt phải nhảy.
bool isVerticallyCentered({
  required double lineCenter,
  required double viewportHeight,
  double tolerance = 48,
}) {
  if (viewportHeight <= 0) return false;
  return (lineCenter - viewportHeight / 2).abs() <= tolerance;
}
