// lib/models/waveform_source.dart
//
// THƯ-53 (HUB rà 2027-01-02): `WaveformProvider` đang **giả dữ liệu** khi thiếu
// file hoặc giải mã lỗi (`_generateFakeWaveformStatic`) mà UI không hề phân
// biệt. Người dùng nhìn một "sóng âm" trông y như thật nhưng không liên quan
// gì tới bài đang phát — đó là nói dối bằng hình ảnh.
//
// Nguồn sóng là thông tin PHẢI phơi ra, để UI:
//   • vẽ mờ hơn / gắn nhãn "ước lượng" thay vì giả vờ là thật;
//   • giữ hoặc ẩn tuỳ ngữ cảnh (tab Nghe) mà không đổi mặc định cũ.
//
// Không thêm phụ thuộc, không giải mã thêm, không xin quyền mới: chỉ đặt tên
// cho sự thật đã có trong provider.

/// Sóng âm đang hiển thị đến từ đâu.
enum WaveformSource {
  /// Chưa có gì (chưa tải bài / vừa đổi bài, dữ liệu cũ đã bị xoá).
  none,

  /// Trích từ chính file audio đang phát — dữ liệu THẬT.
  real,

  /// Sóng ước lượng (sinh giả) vì thiếu file hoặc giải mã lỗi — KHÔNG phải
  /// dữ liệu thật, không được dùng để kết luận gì về âm thanh.
  placeholder;

  bool get isReal => this == WaveformSource.real;

  bool get isPlaceholder => this == WaveformSource.placeholder;

  /// Nhãn ngắn cho log/chẩn đoán (không phải chuỗi UI).
  String get debugLabel => switch (this) {
        WaveformSource.none => 'none',
        WaveformSource.real => 'real',
        WaveformSource.placeholder => 'placeholder',
      };
}
