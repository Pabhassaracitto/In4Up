// lib/models/repeat_mode.dart
//
// LISTEN-REPEAT-001 (THU-18) — ba trạng thái lặp của tab Nghe.
//
// MỘT nguồn sự thật cho cả nút ba trạng thái trên thanh điều khiển, menu cũ
// ("Thêm" → Lặp lại bài nghe) và engine phát (`PlayerLoopMixin.repeatMode`).
// Không giả lập chỉ đổi icon: trạng thái này là đầu ra thật của hàng đợi.

/// Chính sách lặp khi một bài hết tự nhiên:
/// * [off] — hết bài tiếp tục theo thứ tự hàng đợi; hết bài cuối thì dừng.
/// * [one] — hết bài tự phát lại bài hiện tại (lặp vô hạn; số lần hữu hạn
///   từ menu cũ là lớp phủ đếm, đạt giới hạn thì về [off] như hành vi cũ).
/// * [all] — hết bài cuối quay về đầu hàng đợi và tiếp tục.
enum RepeatMode {
  off,
  one,
  all;

  /// Vòng một chạm của nút: tắt → một bài → toàn danh sách → tắt.
  RepeatMode get next => switch (this) {
        RepeatMode.off => RepeatMode.one,
        RepeatMode.one => RepeatMode.all,
        RepeatMode.all => RepeatMode.off,
      };
}
