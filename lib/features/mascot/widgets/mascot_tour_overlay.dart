// lib/features/mascot/widgets/mascot_tour_overlay.dart
//
// MASCOT-008 — Overlay highlight tour (PLAN-053 §6.3): tối màn, khoanh vùng
// widget thật (tìm theo key qua callback của main_shell), card giải thích +
// Tiếp/Bỏ qua. Mỗi bước BỎ QUA ĐƯỢC; bước không tìm thấy target (widget chưa
// mount) tự nhảy qua. Overlay dùng OverlayEntry root — KHÔNG push màn mới
// (ADR-0041 D1).
//
// File UI: chỉ import `localized_material.dart` (rule #5 AGENTS.md).

import 'dart:async';

import '../../../core/language/localized_material.dart';
import '../mascot_tour_registry.dart';
import '../../../utils/system_insets.dart';

/// Hàm tìm đích: main_shell giữ map GlobalKey tên trùng `targetKey`.
typedef MascotTourTargetResolver = Rect? Function(String targetKey);

/// Chạy trọn một tour; future hoàn tất khi đóng (xong hoặc bỏ qua).
Future<void> showMascotTour(
  BuildContext context, {
  required MascotTourDef tour,
  required MascotTourTargetResolver resolveTarget,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return Future.value();
  final completer = Completer<void>();
  late final OverlayEntry entry;
  var finished = false;

  void close() {
    if (finished) return;
    finished = true;
    if (entry.mounted) entry.remove();
    if (!completer.isCompleted) completer.complete();
  }

  entry = OverlayEntry(
    builder: (context) => _MascotTourView(
      tour: tour,
      resolveTarget: resolveTarget,
      onClose: close,
    ),
  );
  overlay.insert(entry);
  return completer.future;
}

class _MascotTourView extends StatefulWidget {
  final MascotTourDef tour;
  final MascotTourTargetResolver resolveTarget;
  final VoidCallback onClose;

  const _MascotTourView({
    required this.tour,
    required this.resolveTarget,
    required this.onClose,
  });

  @override
  State<_MascotTourView> createState() => _MascotTourViewState();
}

class _MascotTourViewState extends State<_MascotTourView> {
  int _stepIndex = -1;

  @override
  void initState() {
    super.initState();
    // Bắt đầu từ bước đầu tiên CÓ target nhìn thấy được.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _advanceToVisibleStep(startingAt: 0);
    });
  }

  /// Tìm bước tiếp theo có target — bỏ qua các bước widget chưa mount.
  void _advanceToVisibleStep({required int startingAt}) {
    for (var i = startingAt; i < widget.tour.steps.length; i++) {
      final rect = widget.resolveTarget(widget.tour.steps[i].targetKey);
      if (rect != null) {
        setState(() => _stepIndex = i);
        return;
      }
    }
    // Không còn bước nào hiện được → kết thúc tour.
    widget.onClose();
  }

  void _next() {
    final next = _stepIndex + 1;
    if (next >= widget.tour.steps.length) {
      widget.onClose();
      return;
    }
    _advanceToVisibleStep(startingAt: next);
  }

  void _skip() => widget.onClose();

  Rect? _currentRect() {
    if (_stepIndex < 0 || _stepIndex >= widget.tour.steps.length) return null;
    return widget.resolveTarget(widget.tour.steps[_stepIndex].targetKey);
  }

  @override
  Widget build(BuildContext context) {
    final step = _stepIndex >= 0 && _stepIndex < widget.tour.steps.length
        ? widget.tour.steps[_stepIndex]
        : null;
    if (step == null) return const SizedBox.shrink();
    final rect = _currentRect();
    final progress =
        '${_stepIndex + 1}/${widget.tour.steps.length}';

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          // Chạm ngoài card KHÔNG đóng tour — chỉ nút Bỏ qua (tránh mất chỗ
          // khi chạm nhầm trong lúc học).
          onTap: () {},
          child: Container(
            color: Colors.black.withValues(alpha: 0.72),
            child: Stack(
              children: [
                // Vòng sáng quanh target (khi tìm được rect).
                if (rect != null)
                  Positioned(
                    left: rect.left - 6,
                    top: rect.top - 6,
                    width: rect.width + 12,
                    height: rect.height + 12,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF53D6BD),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF53D6BD)
                                .withValues(alpha: 0.25),
                            blurRadius: 16,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                // Card giải thích — đặt gần target, mặc định đáy màn.
                // SAFE-EDGE-001: overlay gắn OVERLAY ROOT (ngoài Scaffold) ⇒
                // phần đáy phải tự chừa nav bar/gesture + bàn phím, nếu không
                // nút «Tiếp/Bỏ qua» của tour nằm sau thanh điều hướng.
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: keyboardAwareBottomOffset(context, 24),
                  child: Container(
                    key: ValueKey('mascot-tour-card-${step.id}'),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF12283C),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF4C95D).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.eco_outlined,
                              size: 16,
                              color: Color(0xFFF4C95D),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.uiText(step.title),
                                style: const TextStyle(
                                  color: Color(0xFFF4C95D),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Text(
                              progress,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.uiText(step.description),
                          style: const TextStyle(
                            color: Color(0xFFF8F4EA),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: _skip,
                              child: Text(
                                context.uiText('Bỏ qua'),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF53D6BD),
                                foregroundColor: const Color(0xFF06121E),
                              ),
                              onPressed: _next,
                              child: Text(
                                _stepIndex + 1 >= widget.tour.steps.length
                                    ? context.uiText('Xong')
                                    : context.uiText('Tiếp'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
