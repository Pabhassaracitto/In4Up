import 'dart:async';

/// Hẹn giờ làm mờ thanh ĐÁY của trình đọc. Điều kiện "được phép" do màn hình
/// quyết định qua [update]; lớp này giữ thời gian và trạng thái đã mờ.
class ReaderChromeAutoHide {
  ReaderChromeAutoHide({
    required this.onFade,
    this.canFade,
    this.delay = const Duration(seconds: 5),
  });

  /// Gọi sau khi [faded] chuyển sang true.
  final void Function() onFade;

  /// Trả false (vd đang mở sheet) ⇒ đợi thêm một nhịp.
  final bool Function()? canFade;
  final Duration delay;

  Timer? _timer;
  bool _eligible = false;
  bool _faded = false;

  bool get faded => _faded;

  /// Gọi lại với cùng giá trị KHÔNG đếm lại. Đổi điều kiện (vd tạm dừng) luôn
  /// đưa thanh trở lại.
  void update({required bool eligible}) {
    if (eligible == _eligible) return;
    _eligible = eligible;
    _faded = false;
    _restart();
  }

  /// Hiện lại và đếm lại. Trả true nếu trước đó đang mờ.
  bool reveal() {
    final wasFaded = _faded;
    _faded = false;
    _restart();
    return wasFaded;
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    if (!_eligible || _faded) return;
    _timer = Timer(delay, () {
      _timer = null;
      if (canFade?.call() == false) {
        _restart();
        return;
      }
      _faded = true;
      onFade();
    });
  }

  void dispose() {
    _eligible = false;
    _timer?.cancel();
    _timer = null;
  }
}
