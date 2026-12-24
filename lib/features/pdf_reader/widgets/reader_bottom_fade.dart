import 'package:flutter/widgets.dart';

/// Ẩn/hiện cụm thanh đáy của trình đọc.
///
/// * [visible] false do người dùng chạm nền: trượt xuống như trước.
/// * [faded] true do đang nghe đọc: chỉ mờ dần thật chậm, nhích rất nhẹ.
///
/// Khi ẩn, chạm đi xuyên xuống trang PDF phía dưới.
class ReaderBottomFade extends StatelessWidget {
  const ReaderBottomFade({
    super.key,
    required this.visible,
    required this.faded,
    required this.child,
    this.onPointerDown,
  });

  static const Duration fadeOut = Duration(milliseconds: 900);

  final bool visible;
  final bool faded;
  final Widget child;
  final VoidCallback? onPointerDown;

  @override
  Widget build(BuildContext context) {
    final shown = visible && !faded;
    return Listener(
      onPointerDown: (_) => onPointerDown?.call(),
      child: IgnorePointer(
        ignoring: !shown,
        child: AnimatedSlide(
          duration: faded ? fadeOut : const Duration(milliseconds: 220),
          offset: shown ? Offset.zero : Offset(0, faded ? 0.15 : 1.1),
          curve: faded ? Curves.easeInOut : Curves.easeOutCubic,
          child: AnimatedOpacity(
            duration: faded ? fadeOut : const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            opacity: shown ? 1 : 0,
            child: child,
          ),
        ),
      ),
    );
  }
}
