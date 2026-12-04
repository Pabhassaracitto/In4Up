// lib/features/mascot/widgets/mascot_proactive_chip.dart
//
// MASCOT-006 — Chip gợi ý chủ động của Sara trên bong bóng (PLAN-053 §6.1):
// 1 dòng, chạm để hành động theo gợi ý, tự biến mất sau 15 s, có nút bỏ qua.
// Chip tự lắng nghe `MascotProactiveService.instance` qua AnimatedBuilder —
// KHÔNG dùng Provider (bài học linux_shell_regression).
//
// File UI: chỉ import `localized_material.dart` (rule #5 AGENTS.md).

import 'dart:async';

import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_spacing.dart';
import '../mascot_proactive_rules.dart';
import '../mascot_proactive_service.dart';

class MascotProactiveChip extends StatefulWidget {
  /// Chạm chip: hành động theo loại gợi ý (mở tab/tiếp tục).
  final void Function(MascotProactiveHint hint) onHintTap;

  /// Chạm chip tổng kết (mở sheet chat + gửi câu tổng kết).
  final VoidCallback onSummaryTap;

  const MascotProactiveChip({
    super.key,
    required this.onHintTap,
    required this.onSummaryTap,
  });

  @override
  State<MascotProactiveChip> createState() => _MascotProactiveChipState();
}

class _MascotProactiveChipState extends State<MascotProactiveChip> {
  int _seenVersion = -1;
  bool _visible = false;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _syncVisibility(MascotProactiveService service) {
    final hasContent = service.summaryPending || service.currentHint != null;
    if (service.chipVersion != _seenVersion) {
      _seenVersion = service.chipVersion;
      _hideTimer?.cancel();
      _visible = hasContent;
      if (hasContent) {
        _hideTimer = Timer(kMascotProactiveChipVisibleFor, () {
          if (mounted) setState(() => _visible = false);
        });
      }
    }
  }

  String _chipText(BuildContext context, MascotProactiveService service) {
    if (service.summaryPending) {
      return context.uiText('Tổng kết hôm nay — chạm để xem');
    }
    final hint = service.currentHint;
    if (hint == null) return '';
      return switch (hint.kind) {
      MascotProactiveKind.reviewDue =>
        context.uiText('Có {n} từ đến hạn — chạm để ôn ngay')
            .replaceAll('{n}', hint.detail),
      MascotProactiveKind.resumeReading =>
        context.uiText('Đang đọc dở «{title}» — chạm để tiếp tục')
            .replaceAll('{title}', hint.detail),
      MascotProactiveKind.resumeListening =>
        context.uiText('Bài «{title}» đang dở — chạm để nghe tiếp')
            .replaceAll('{title}', hint.detail),
      MascotProactiveKind.streakNudge =>
        context.uiText('Giữ chuỗi {n} ngày — học chút nhé?')
            .replaceAll('{n}', hint.detail),
      // dailySummary không đi qua hint (chip tổng kết có nhánh riêng phía
      // trên) — case đầy đủ theo yêu cầu analyzer exhaustive switch.
      MascotProactiveKind.dailySummary =>
        context.uiText('Tổng kết hôm nay — chạm để xem'),
    };
  }

  void _handleTap(MascotProactiveService service) {
    if (service.summaryPending) {
      unawaited(service.markSummaryHandled());
      widget.onSummaryTap();
      setState(() => _visible = false);
      return;
    }
    final hint = service.currentHint;
    if (hint == null) return;
    unawaited(service.dismissCurrentHint());
    setState(() => _visible = false);
    widget.onHintTap(hint);
  }

  @override
  Widget build(BuildContext context) {
    final service = MascotProactiveService.instance;
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        _syncVisibility(service);
        final text = _chipText(context, service);
        final show = _visible && text.isNotEmpty;
        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.bottomCenter,
          child: show
              ? Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => _handleTap(service),
                    child: Container(
                      key: const ValueKey('mascot-proactive-chip'),
                      constraints: const BoxConstraints(maxWidth: 260),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF12283C).withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF53D6BD)
                              .withValues(alpha: 0.5),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.tips_and_updates_outlined,
                            size: 16,
                            color: Color(0xFFF4C95D),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFF8F4EA),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          _CloseButton(onTap: () {
                            final s = MascotProactiveService.instance;
                            if (s.summaryPending) {
                              unawaited(s.markSummaryHandled());
                            } else {
                              unawaited(s.dismissCurrentHint());
                            }
                            setState(() => _visible = false);
                          }),
                        ],
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }
}

class _CloseButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CloseButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Center(
          child: Icon(
            Icons.close_rounded,
            size: 16,
            color: Colors.white.withValues(alpha: 0.65),
          ),
        ),
      ),
    );
  }
}
