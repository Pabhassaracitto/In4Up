import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart' hide Text;
import 'package:flutter/material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/app_typography.dart';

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

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
  }

  @override
  void dispose() {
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
    showModalBottomSheet<void>(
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
    final bubbleWidth = math.min(264.0, math.max(0.0, screenSize.width - 20));
    final maxX = math.max(10.0, screenSize.width - bubbleWidth - 10);
    final maxY = math.max(80.0, screenSize.height - 180);
    final pos = Offset(
      _position.dx.clamp(10.0, maxX),
      _position.dy.clamp(80.0, maxY),
    );

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position += details.delta;
          });
        },
        onTap: _handleTap,
        onLongPress: _handleLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          width: bubbleWidth,
          constraints: const BoxConstraints(minHeight: 78),
          decoration: BoxDecoration(
            color: AppColors.surfaceModal.withValues(
              alpha: 0.96,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF8DBBFF).withValues(alpha: 0.5),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8DBBFF).withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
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
              color: const Color(0xFF8DBBFF).withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _service.isPaused
                  ? Icons.pause_rounded
                  : Icons.interpreter_mode_rounded,
              color: const Color(0xFF8DBBFF),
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
                          color: Color(0xFF8DBBFF),
                          fontSize: AppTypography.captionSize,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_service.isDubbingEnabled) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.volume_up_rounded,
                        color: Color(0xFF8DBBFF),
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
                    color: Color(0xFFB6D2FF),
                    fontSize: AppTypography.captionSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  target,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8DBBFF),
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
            icon: const Icon(Icons.open_in_full, size: 18, color: Color(0xFF8DBBFF)),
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
