import 'dart:async';

/// Hẹn giờ tự ẩn thanh điều khiển của trình đọc. Chỉ giữ thời gian; điều kiện
/// "được phép ẩn" do màn hình quyết định qua [update].
class ReaderChromeAutoHide {
  ReaderChromeAutoHide({
    required this.onHide,
    this.delay = const Duration(seconds: 5),
  });

  final void Function() onHide;
  final Duration delay;

  Timer? _timer;
  bool _armed = false;

  /// Gọi lại nhiều lần với cùng giá trị KHÔNG làm đếm lại từ đầu.
  void update({required bool armed}) {
    if (armed == _armed) return;
    _armed = armed;
    poke();
  }

  /// Người dùng vừa chạm: đếm lại.
  void poke() {
    _timer?.cancel();
    _timer = null;
    if (!_armed) return;
    _timer = Timer(delay, () {
      _timer = null;
      onHide();
    });
  }

  void dispose() {
    _armed = false;
    _timer?.cancel();
    _timer = null;
  }
}
