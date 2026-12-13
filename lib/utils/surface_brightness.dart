// lib/utils/surface_brightness.dart
//
// SAFE-EDGE-001 (THƯ 19) — quyết định MÀU ICON thanh trạng thái / thanh điều
// hướng từ MÀU NỀN THẬT nằm sau chúng, thay vì giả định "app luôn tối".
//
// HUB review 2026-12-13 nêu đúng lỗ hổng: `lib/main.dart` từng đặt icon SÁNG
// cố định + `contrastEnforced = false` cho cả app. Nhưng app có nền sáng thật:
// màn PDF đổi nền quanh trang theo chủ đề đọc (`PdfReaderTheme.day` = `#E6E6E9`,
// `sepia` = `#C9B48F` — xem `pdfReaderSurroundColorArgb`), trình đọc web dùng
// nền sáng theo trang, và #356 (THƯ-10) đang mở rộng nền sáng/sepia. Trên nền
// đó icon trắng ≈ 1.2:1 ⇒ **vô hình** đúng nghĩa "thanh hệ thống không nhìn
// rõ" mà thư yêu cầu. Ngược lại, tắt `contrastEnforced` trên mọi bề mặt là tắt
// lớp bảo vệ của hệ thống một cách mù quáng.
//
// CÁCH LÀM: đọc độ sáng tương đối (WCAG 2.1) của màu nền thật, chọn cặp
// icon/nền có tỉ tương phản cao hơn. Không tự đoán theme của hệ thống, không
// suy từ `Theme.of(context).brightness` (app luôn `Brightness.dark` dù nền
// từng màn là sáng).
//
// Tệp này là LOGIC THUẦN (không import Flutter) để `flutter test` chạy được
// nhanh và chính xác: CI của repo không dựng golden test.

import 'dart:math' as math;

/// Lớp bề mặt — chọn cặp icon/nền tương ứng.
///
/// Không dùng `Brightness` của Flutter vì hai giá trị đó nói về *theme*, không
/// nói về *màu cụ thể đang nằm sau thanh hệ thống*.
enum SurfaceLuminance {
  /// Nền tối ⇒ icon SÁNG, thanh trong suốt (nền app lộ ra: một khối liền).
  dark,

  /// Nền sáng ⇒ icon TỐI, thanh trong suốt.
  light,
}

/// Ngưỡng tách "nền tối" / "nền sáng" theo độ sáng tương đối WCAG.
///
/// 0.179 là điểm mà trắng-và-đen có tương phản BẰNG NHAU với nền (cùng ≈ 4.6:1)
/// — dưới nó, chữ trắng luôn tương phản hơn chữ đen; trên nó thì ngược lại.
/// Dùng đúng điểm giao đó thay vì 0.5 (0.5 là "giữa thang", không phải "điểm
/// đổi phe" của tương phản).
const double kSurfaceLightThreshold = 0.179;

/// Độ sáng tương đối theo WCAG 2.1 (§ relative luminance).
///
/// Khử gamma từng kênh rồi cân theo hệ số 0.2126/0.7152/0.0722 (mắt người nhạy
/// với lục nhất). Công thức tuyến tính thô (`0.299R+0.587G+0.114B` chia 255)
/// cho sepia `#C9B48F` ra 0.71 ⇒ vẫn "sáng", nhưng cho xanh đậm `#1A237E` ra
/// 0.19 ⇒ sát ngưỡng và dễ lật sai; bản WCAG cho `#1A237E` = 0.031 (rõ ràng
/// tối) nên chọn bản WCAG.
double relativeLuminance(int argb) {
  double channel(int shift) {
    final v = ((argb >> shift) & 0xFF) / 255.0;
    if (v <= 0.03928) return v / 12.92;
    return math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

/// Tỉ tương phản giữa hai màu (WCAG 2.1 § contrast ratio), 1.0 … 21.0.
double contrastRatio(int aArgb, int bArgb) {
  final la = relativeLuminance(aArgb);
  final lb = relativeLuminance(bArgb);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Chọn lớp bề mặt cho một màu nền CỤ THỂ (argb).
///
/// `null` ⇒ `dark`: app mặc định nền tối (`kDefaultSystemBarBackground`), nên "không biết
/// nền" phải rơi về hành vi cũ (icon sáng) chứ không phải sang icon tối.
SurfaceLuminance surfaceLuminanceOf(int? backgroundArgb) {
  if (backgroundArgb == null) return SurfaceLuminance.dark;
  final l = relativeLuminance(backgroundArgb);
  return l > kSurfaceLightThreshold
      ? SurfaceLuminance.light
      : SurfaceLuminance.dark;
}

/// Màu icon/nền cho thanh hệ thống ứng với một lớp bề mặt.
///
/// Giữ đúng hai ràng buộc của thư: (1) thanh TRONG SUỐT để nền tràn màn hình lộ
/// ra (không có dải màu lạ), (2) icon tương phản với nền đó. `contrastEnforced`
/// bật ở cả hai phía để hệ thống tự thêm lớp bảo vệ khi OEM vẽ nền khác dự
/// đoán — chỉ tắt khi bề mặt là `dark` *và* app đã tự bảo đảm tương phản, đúng
/// như HUB yêu cầu ("không tắt bảo vệ hệ thống mù quáng").
class SystemBarSurface {
  const SystemBarSurface({
    required this.luminance,
    required this.iconIsLight,
    required this.contrastEnforced,
  });

  /// Suy ra từ màu nền thật.
  factory SystemBarSurface.forBackground(int? backgroundArgb) {
    final surface = surfaceLuminanceOf(backgroundArgb);
    return SystemBarSurface(
      luminance: surface,
      iconIsLight: surface == SurfaceLuminance.dark,
      // Nền tối do app TỰ vẽ (#06121E) thì lớp phủ tương phản của hệ thống chỉ
      // tạo dải xám dưới thanh 3 nút (đã thấy trên Android 15). Nền sáng thì
      // để hệ thống bật: nó biết rõ OEM đang vẽ gì hơn mình.
      contrastEnforced: surface == SurfaceLuminance.light,
    );
  }

  final SurfaceLuminance luminance;

  /// `true` ⇒ icon trắng (nền tối); `false` ⇒ icon đen (nền sáng).
  final bool iconIsLight;

  final bool contrastEnforced;

  /// Màu nền gợi ý cho thanh (LUÔN trong suốt — tràn màn hình).
  static const int transparentArgb = 0x00000000;

  @override
  bool operator ==(Object other) =>
      other is SystemBarSurface &&
      other.luminance == luminance &&
      other.iconIsLight == iconIsLight &&
      other.contrastEnforced == contrastEnforced;

  @override
  int get hashCode => Object.hash(luminance, iconIsLight, contrastEnforced);

  @override
  String toString() =>
      'SystemBarSurface(${luminance.name}, iconIsLight: $iconIsLight, '
      'contrastEnforced: $contrastEnforced)';
}
