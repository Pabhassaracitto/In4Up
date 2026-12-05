import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart' hide Text;
import 'package:flutter/material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/glass_scaffold_surface.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/app_typography.dart';

import '../../../widgets/floating_bubble_dismiss_zone.dart';
import '../screens/live_cabin_screen.dart';
import '../services/cabin_caption_pair.dart';
import '../services/stts_cabin_service.dart';

const Key liveCaptionBubbleCloseKey = Key('live_caption_bubble_close');

/// Bong bóng nổi phụ đề Live Cabin (theo WP1 / PLAN-008).
/// Hiển thị trực tiếp bản dịch cabin trên toàn bộ các màn hình của In4Up.
class LiveCaptionBubble extends StatefulWidget {
  const LiveCaptionBubble({super.key});

  @override
  State<LiveCaptionBubble> createState() => _LiveCaptionBubbleState();
}

class _LiveCaptionBubbleState extends State<LiveCaptionBubble> {
  final SttsCabinService _service = SttsCabinService();

  Offset _position = const Offset(20, 190);
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
  }

  @override
  void dispose() {
    if (_isDragging) {
      FloatingBubbleDismissController.instance.cancelDrag();
    }
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    _service.togglePause();
  }

  void _handleLongPress() {
    HapticFeedback.heavyImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LiveCabinScreen()),
    );
  }

  void _showFullCaption(String source, String target) {
    showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.6,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sheetContext.uiText('Phụ đề Cabin'),
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 16),
              SelectableText(source),
              const Divider(height: 32),
              SelectableText(target),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_service.shouldShowBubble || _service.isSystemOverlayVisible) {
      return const SizedBox.shrink();
    }

    final active = _service.activeCaption;
    final pair = CabinCaptionPair.fromCaption(active);
    final source = pair.source.isEmpty
        ? context.uiText('Đang nghe cabin...')
        : pair.source;
    final target = pair.target.isEmpty ? '…' : pair.target;
    final languages = '${(active?.sourceLang ?? _service.sourceLanguage).toUpperCase()} → '
        '${(active?.targetLang ?? _service.targetLanguage).toUpperCase()}';

    final screenSize = MediaQuery.of(context).size;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bubbleWidth = math.min(264.0, math.max(0.0, screenSize.width - 20));
    final maxX = math.max(10.0, screenSize.width - bubbleWidth - 10);
    final restingMaxY = math.max(80.0, screenSize.height - 180);
    final dragMaxY = math.max(80.0, screenSize.height - 78);
    final pos = Offset(
      _position.dx.clamp(10.0, maxX),
      _position.dy.clamp(80.0, _isDragging ? dragMaxY : restingMaxY),
    );

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: GestureDetector(
        onPanStart: (_) {
          setState(() => _isDragging = true);
          FloatingBubbleDismissController.instance.startDrag();
        },
        onPanUpdate: (details) {
          setState(() {
            _position += details.delta;
          });
          FloatingBubbleDismissController.instance.updateDrag(
            globalPoint: details.globalPosition,
            screenSize: screenSize,
            bottomInset: bottomInset,
          );
        },
        onPanEnd: (_) {
          final dismissed = FloatingBubbleDismissController.instance.endDrag();
          if (dismissed) {
            setState(() => _isDragging = false);
            HapticFeedback.mediumImpact();
            _service.stopCabin();
            return;
          }
          setState(() {
            _isDragging = false;
            _position = Offset(
              _position.dx.clamp(10.0, maxX),
              _position.dy.clamp(80.0, restingMaxY),
            );
          });
        },
        onPanCancel: () {
          FloatingBubbleDismissController.instance.cancelDrag();
          setState(() => _isDragging = false);
        },
        onTap: _handleTap,
        onLongPress: _handleLongPress,
        // GLASS-SYNC-001: phụ đề cabin cũng là kính jade Sara khi bật gương
        // (thay viền xanh dương rời rạc trước đây).
        child: AppGlassBubbleSurface(
          width: bubbleWidth,
          radius: BorderRadius.circular(16),
          accent: AppColors.jade,
          solidColor: AppSurfaceTone.modal,
          // Giữ nguyên chiều cao tối thiểu cũ (bong bóng không nhảy cỡ khi
          // phụ đề trống rồi có chữ).
          minHeight: 78,
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _buildExpanded(source, target, languages),
        ),
      ),
    );
  }

  Widget _buildExpanded(String source, String target, String languages) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 4, top: 4, bottom: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.jade.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _service.isPaused
                  ? Icons.pause_rounded
                  : Icons.interpreter_mode_rounded,
              color: AppColors.jade,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        languages,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.jade,
                          fontSize: AppTypography.captionSize,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_service.isDubbingEnabled) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.volume_up_rounded,
                        color: AppColors.jade,
                        size: 12,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: AppTypography.captionSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  target,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.jade,
                    fontSize: AppTypography.footnoteSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('live-caption-full-text'),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
            padding: EdgeInsets.zero,
            tooltip: context.uiText('Xem toàn bộ phụ đề'),
            onPressed: () => _showFullCaption(source, target),
            icon: Icon(Icons.open_in_full, size: 18, color: AppColors.jade),
          ),
          Tooltip(
            message: context.uiText('Đóng cabin'),
            child: GestureDetector(
              key: liveCaptionBubbleCloseKey,
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                _service.stopCabin();
              },
              child: SizedBox(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                child: Center(
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.32),
                      ),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.redAccent,
                      size: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
