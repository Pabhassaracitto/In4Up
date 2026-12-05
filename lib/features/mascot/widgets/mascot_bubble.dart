// lib/features/mascot/widgets/mascot_bubble.dart
//
// MASCOT-004 — Bong bóng nổi của linh vật Sara trong MainShell (PLAN-053 §10,
// ADR-0041 D1). Overlay trong Stack của body — KHÔNG phải màn push.
//
// Diện mạo (owner chốt 2026-11-30):
//   - Mặc định: Cậu bé tóc sen nguyên bản (`MascotSkin.originLotusBoy`, 03D).
//   - Tuỳ chọn thứ 2: Cậu bé tóc sen nước trong suốt (`MascotSkin.waterLotusBoy`, 05).
// 2 trạng thái bong bóng: nổi (nhớ tương tác 12 s, 54 px) và autohide (thu nhỏ
// 40 px + mờ nhẹ) — chạm là phục hồi. Đang suy nghĩ ⇒ vành jade; khi TTS đọc ⇒
// khẩu hình 7 kênh thật (`PLAN-062`).
//
// File UI: chỉ import `localized_material.dart` (shim Text — rule #5).

import 'dart:async';

import 'package:in4up_ai/in4up_ai.dart';

import '../../../core/language/localized_material.dart';
import 'mascot_avatar.dart';

class MascotBubble extends StatefulWidget {
  final VoidCallback onTap;
  final GestureDragStartCallback? onPanStart;
  final GestureDragUpdateCallback? onPanUpdate;
  final GestureDragEndCallback? onPanEnd;
  final GestureDragCancelCallback? onPanCancel;

  const MascotBubble({
    super.key,
    required this.onTap,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanCancel,
  });

  @override
  State<MascotBubble> createState() => _MascotBubbleState();
}

class _MascotBubbleState extends State<MascotBubble> {
  static const Duration _autohideAfter = Duration(seconds: 12);

  Timer? _timer;
  bool _shrunk = false;

  @override
  void initState() {
    super.initState();
    _scheduleAutohide();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleAutohide() {
    _timer?.cancel();
    _timer = Timer(_autohideAfter, () {
      if (!mounted || AiServiceFacade().isChatLoading) return;
      setState(() => _shrunk = true);
    });
  }

  void _handleTap() {
    setState(() => _shrunk = false);
    _scheduleAutohide();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    // Tự lắng nghe facade qua SINGLETON (không phụ thuộc Provider — môi
    // trường widget test pump MainShell không có Provider AiServiceFacade;
    // lỗi linux_shell_regression run 45577189591).
    return AnimatedBuilder(
      animation: AiServiceFacade(),
      builder: (context, _) => _buildBubble(context),
    );
  }

  Widget _buildBubble(BuildContext context) {
    final busy = AiServiceFacade().isChatLoading;
    if (busy && _shrunk) _shrunk = false;
    final size = _shrunk ? 40.0 : 54.0;
    return Semantics(
      button: true,
      label: context.uiText('Hỏi Sara'),
      child: GestureDetector(
        onTap: _handleTap,
        onPanStart: widget.onPanStart == null
            ? null
            : (details) {
                if (_shrunk) setState(() => _shrunk = false);
                _timer?.cancel();
                widget.onPanStart!(details);
              },
        onPanUpdate: widget.onPanUpdate,
        onPanEnd: widget.onPanEnd == null
            ? null
            : (details) {
                _scheduleAutohide();
                widget.onPanEnd!(details);
              },
        onPanCancel: widget.onPanCancel == null
            ? null
            : () {
                _scheduleAutohide();
                widget.onPanCancel!();
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          width: size,
          height: size,
          child: MascotAvatar(
            size: size,
            busy: busy,
            speaking: false,
            dimmed: _shrunk,
          ),
        ),
      ),
    );
  }
}
