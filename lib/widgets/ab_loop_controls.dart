// lib/widgets/ab_loop_controls.dart
// in4up - Enhanced A-B Loop Controls
// Version 2.0 - Optimized for Buddhism & English Learning

import 'package:in4up/core/language/localized_material.dart';
import 'package:provider/provider.dart';

import '../features/media_tools/media_export_actions.dart';
import '../models/loop_advance.dart';
import '../models/loop_presets.dart';
import '../providers/player_provider.dart';
import '../screens/understand_mode/understand_provider.dart';
import 'loop_gap_label.dart';
import 'save_segment_dialog.dart';
import '../core/theme/app_colors.dart';
class ABLoopControls extends StatelessWidget {
  final bool showModeIndicator;
  final bool compact;

  const ABLoopControls({
    super.key,
    this.showModeIndicator = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, child) {
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: compact ? 8 : 12,
          ),
          decoration: BoxDecoration(
            color: _getBackgroundColor(player),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _getBorderColor(player),
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Mode Indicator (nếu bật)
              if (showModeIndicator && !compact) ...[
                _ModeIndicator(player: player),
                const SizedBox(height: 12),
              ],

              // Header
              _LoopHeader(player: player),
              const SizedBox(height: 12),

              // Main Controls
              _MainControls(player: player),

              // Extended Controls (khi đang loop)
              if (player.isLooping) ...[
                const SizedBox(height: 16),
                _ExtendedControls(player: player, compact: compact),
              ],

              // Gap Duration Slider (khi đang loop hoặc có A point)
              if ((player.isLooping || player.loopStart != null) &&
                  !compact) ...[
                const SizedBox(height: 16),
                _GapDurationSlider(player: player),
              ],
            ],
          ),
        );
      },
    );
  }

  Color _getBackgroundColor(PlayerProvider player) {
    if (player.isWaitingGap) {
      return AppColors.warning.withValues(alpha: 0.15); // Đang chờ gap
    }
    if (player.isLooping) {
      return AppColors.success.withValues(alpha: 0.15); // Đang loop
    }
    return Colors.white.withValues(alpha: 0.05); // Mặc định
  }

  Color _getBorderColor(PlayerProvider player) {
    if (player.isWaitingGap) {
      return AppColors.warning.withValues(alpha: 0.5);
    }
    if (player.isLooping) {
      return AppColors.success.withValues(alpha: 0.5);
    }
    return Colors.transparent;
  }
}

// ==================== MODE INDICATOR ====================

class _ModeIndicator extends StatelessWidget {
  final PlayerProvider player;

  const _ModeIndicator({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _getModeColor().withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _getModeColor().withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getModeIcon(), size: 16, color: _getModeColor()),
          const SizedBox(width: 6),
          Text(
            _getModeName(),
            style: TextStyle(
              color: _getModeColor(),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          // Quick mode switch buttons
          ...VipMode.values.map((mode) => _ModeButton(
                mode: mode,
                isActive: player.currentMode == mode,
                onTap: () => player.setMode(mode),
              )),
        ],
      ),
    );
  }

  Color _getModeColor() {
    switch (player.currentMode) {
      case VipMode.buddhism:
        return AppColors.warning; // Amber
      case VipMode.english:
        return AppColors.jade; // Blue
      case VipMode.music:
        return AppColors.jade; // Purple
    }
  }

  IconData _getModeIcon() {
    switch (player.currentMode) {
      case VipMode.buddhism:
        return Icons.self_improvement;
      case VipMode.english:
        return Icons.school;
      case VipMode.music:
        return Icons.music_note;
    }
  }

  String _getModeName() {
    switch (player.currentMode) {
      case VipMode.buddhism:
        return 'Phật Pháp';
      case VipMode.english:
        return 'Tiếng Anh';
      case VipMode.music:
        return 'Âm Nhạc';
    }
  }
}

class _ModeButton extends StatelessWidget {
  final VipMode mode;
  final bool isActive;
  final VoidCallback onTap;

  const _ModeButton({
    required this.mode,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(left: 4),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive
              ? _getModeColor().withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.1),
          border: Border.all(
            color: isActive ? _getModeColor() : Colors.transparent,
            width: 2,
          ),
        ),
        child: Icon(
          _getModeIcon(),
          size: 14,
          color: isActive ? _getModeColor() : Colors.grey,
        ),
      ),
    );
  }

  Color _getModeColor() {
    switch (mode) {
      case VipMode.buddhism:
        return AppColors.warning;
      case VipMode.english:
        return AppColors.jade;
      case VipMode.music:
        return AppColors.jade;
    }
  }

  IconData _getModeIcon() {
    switch (mode) {
      case VipMode.buddhism:
        return Icons.self_improvement;
      case VipMode.english:
        return Icons.school;
      case VipMode.music:
        return Icons.music_note;
    }
  }
}

// ==================== LOOP HEADER ====================

class _LoopHeader extends StatelessWidget {
  final PlayerProvider player;

  const _LoopHeader({required this.player});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Status Icon
        _StatusIcon(player: player),
        const SizedBox(width: 8),

        // Status Text — Flexible để chữ 200% ở màn hẹp không tràn hàng
        // (THƯ-39 kiểm ở 360dp ×2.0; Row cũ overflow tại đây).
        Flexible(
          child: Text(
            context.uiText(_getStatusText()),
            style: TextStyle(
              color: _getStatusColor(),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        // Loop Duration (nếu có)
        if (player.loopDuration != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _formatDuration(player.loopDuration!),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _getStatusText() {
    if (player.isWaitingGap) {
      return 'Đang chờ... ${player.gapDuration.toStringAsFixed(1)}s';
    }
    if (player.isLooping) {
      return 'Đang lặp đoạn';
    }
    return 'Lặp A-B';
  }

  Color _getStatusColor() {
    if (player.isWaitingGap) {
      return AppColors.warning;
    }
    if (player.isLooping) {
      return AppColors.success;
    }
    return Colors.grey;
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes;
    final secs = d.inSeconds % 60;
    if (mins > 0) {
      return '${mins}m ${secs}s';
    }
    return '${secs}s';
  }
}

class _StatusIcon extends StatelessWidget {
  final PlayerProvider player;

  const _StatusIcon({required this.player});

  @override
  Widget build(BuildContext context) {
    if (player.isWaitingGap) {
      return _AnimatedPauseIcon();
    }
    if (player.isLooping) {
      return _AnimatedLoopIcon();
    }
    return const Icon(
      Icons.loop,
      size: 18,
      color: Colors.grey,
    );
  }
}

class _AnimatedLoopIcon extends StatefulWidget {
  @override
  State<_AnimatedLoopIcon> createState() => _AnimatedLoopIconState();
}

class _AnimatedLoopIconState extends State<_AnimatedLoopIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Icon(
        Icons.loop,
        size: 18,
        color: AppColors.success,
      ),
    );
  }
}

class _AnimatedPauseIcon extends StatefulWidget {
  @override
  State<_AnimatedPauseIcon> createState() => _AnimatedPauseIconState();
}

class _AnimatedPauseIconState extends State<_AnimatedPauseIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Icon(
        Icons.pause_circle,
        size: 18,
        color: AppColors.warning,
      ),
    );
  }
}

// ==================== MAIN CONTROLS ====================

class _MainControls extends StatelessWidget {
  final PlayerProvider player;

  const _MainControls({required this.player});

  @override
  Widget build(BuildContext context) {
    // Wrap thay Row (THƯ-39): ở màn hẹp/chữ 200%, A + nội dung giữa + B tự
    // xuống hàng thay vì tràn ngang 61px như Row spaceEvenly cũ.
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        // Nút A
        _LoopButton(
          label: 'A',
          isActive: player.loopStart != null,
          time: player.loopStart,
          onTap: () => player.setLoopStart(),
          onLongPress: () {
            // Long press để xóa điểm A
            if (player.loopStart != null && !player.isLooping) {
              player.clearLoop();
            }
          },
          color: AppColors.success,
        ),

        // Center content
        _CenterContent(player: player),

        // Nút B
        _LoopButton(
          label: 'B',
          isActive: player.loopEnd != null,
          time: player.loopEnd,
          onTap: () => player.setLoopEnd(),
          onLongPress: () {
            // Long press để seek đến điểm B
            if (player.loopEnd != null) {
              player.seek(player.loopEnd!);
            }
          },
          color: AppColors.danger,
        ),
      ],
    );
  }
}

class _CenterContent extends StatelessWidget {
  final PlayerProvider player;

  const _CenterContent({required this.player});

  @override
  Widget build(BuildContext context) {
    if (player.isLooping) {
      return _LoopProgressIndicator(player: player);
    }

    // Hướng dẫn
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Icon(
            Icons.arrow_forward,
            color: Colors.grey.withValues(alpha: 0.5),
            size: 20,
          ),
          const SizedBox(height: 4),
          Text(
            player.loopStart != null ? 'Bấm B để lặp' : 'Bấm A để bắt đầu',
            style: TextStyle(
              color: Colors.grey.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoopProgressIndicator extends StatelessWidget {
  final PlayerProvider player;

  const _LoopProgressIndicator({required this.player});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Loop count badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: player.isWaitingGap
                  ? [AppColors.warning, AppColors.danger]
                  : [AppColors.jade, const Color(0xFF5B52CC)],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: (player.isWaitingGap
                        ? AppColors.warning
                        : AppColors.jade)
                    .withValues(alpha: 0.4),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                player.isWaitingGap ? Icons.hourglass_top : Icons.replay,
                size: 16,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                player.maxLoopCount > 0
                    ? '${player.loopCount}/${player.maxLoopCount}'
                    : '${player.loopCount}x',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),

        // Progress bar (nếu có max loop count)
        if (player.maxLoopCount > 0) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: 100,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: player.loopProgress,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                valueColor: AlwaysStoppedAnimation<Color>(
                  player.isWaitingGap
                      ? AppColors.warning
                      : AppColors.success,
                ),
                minHeight: 4,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ==================== EXTENDED CONTROLS ====================

class _ExtendedControls extends StatelessWidget {
  final PlayerProvider player;
  final bool compact;

  const _ExtendedControls({
    required this.player,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    // THƯ-39: bộ ba lựa chọn Tự động / Theo câu / Theo khoảng + dòng trạng
    // thái + nút lặp tiếp đứng thành cụm riêng TRÊN hàng nút cũ — người dùng
    // thấy ngay lần bấm tới sẽ theo câu hay theo khoảng trước khi bấm.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _NextLoopAdvanceControls(player: player),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
        // Skip Gap / Skip to next loop
        if (player.isWaitingGap)
          _ActionButton(
            icon: Icons.skip_next,
            label: 'Bỏ qua',
            color: AppColors.warning,
            onTap: () => player.toggleLoopPause(),
          )
        else
          _ActionButton(
            icon: Icons.fast_forward,
            label: 'Loop tiếp',
            color: AppColors.jade,
            onTap: () => player.skipToNextLoop(),
          ),

        // Save button
        _ActionButton(
          icon: Icons.bookmark_add,
          label: 'Lưu',
          color: AppColors.warning,
          onTap: () {
            showAppGlassModalSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => const SafeArea(
                top: false,
                child: SaveSegmentDialog(),
              ),
            );
          },
        ),

        // AVTOOL-003 (PLAN-047 P2) — xuất ĐOẠN A–B thành file ngắn để mang đi
        // (kèm LRC đã dịch mốc ⇒ còn karaoke + lặp A–B sau khi xuất).
        // Đặt NGAY CẠNH "Lưu" vì cùng một ý định: "giữ câu này lại".
        _ActionButton(
          icon: Icons.content_cut,
          label: 'Xuất đoạn',
          color: AppColors.jade,
          onTap: () async {
            final player = context.read<PlayerProvider>();
            if (!player.hasCompletedLoop) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  content: Text(context.uiText(
                      'Hãy đặt mốc A và B trước khi xuất đoạn.')),
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }
            await exportClipFromPlayer(context, player);
          },
        ),

        // Loop count selector
        if (!compact) _LoopCountSelector(player: player),

        // Clear button
        _ActionButton(
          icon: Icons.close,
          label: 'Xóa',
          color: AppColors.danger,
          onTap: () => player.clearLoop(),
        ),
          ],
        ),
      ],
    );
  }
}

/// LISTEN-AB-CONTEXT-001 (THƯ-39) — cụm điều khiển "lặp tiếp" production:
/// bộ chọn Tự động / Theo câu / Theo khoảng, dòng trạng thái nói rõ lần bấm
/// tới sẽ theo câu hay theo khoảng, và nút lặp tiếp.
///
/// Nhãn + trạng thái đến từ `previewNextLoopAdvance` — CÙNG phép tính thuần
/// sẽ chạy khi bấm (`advanceLoopToNext` trong PlayerLoopMixin) — nên nhãn
/// không bao giờ lệch hành vi. Khi preview cho thấy lần bấm tới không di
/// chuyển được vùng (câu cuối / cuối file / Theo câu mà thiếu mốc hợp lệ),
/// nút bị vô hiệu hóa kèm dòng trạng thái giải thích; race giữa preview và
/// tap (lời vừa đổi) vẫn được báo bằng SnackBar theo `basis`.
///
/// Lời đồng bộ xuất hiện GIỮA phiên (STT xong khi đang lặp): báo ngắn một lần
/// qua listener của UnderstandProvider — không seek, không đổi vùng A–B đang
/// lặp; quy tắc mới áp từ lần bấm tiếp. Đổi bài thì mốc cũ không nhiễm: đổi
/// bài luôn clear UnderstandProvider ở player, và listener ở đây nhận lại
/// mốc cơ sở im lặng khi `currentSongPath` thay đổi.
class _NextLoopAdvanceControls extends StatefulWidget {
  final PlayerProvider player;

  const _NextLoopAdvanceControls({required this.player});

  @override
  State<_NextLoopAdvanceControls> createState() =>
      _NextLoopAdvanceControlsState();
}

class _NextLoopAdvanceControlsState extends State<_NextLoopAdvanceControls> {
  UnderstandProvider? _understand;
  bool? _hadValidMarkers;
  String? _trackPath;

  Duration? get _knownDuration => widget.player.state.duration > Duration.zero
      ? widget.player.state.duration
      : null;

  bool _hasValidMarkersNow(UnderstandProvider understand) =>
      sanitizeLoopLineStarts(
        [for (final line in understand.lrcLines) line.timestamp],
        duration: _knownDuration,
      ).isNotEmpty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final understand = context.read<UnderstandProvider>();
    if (identical(understand, _understand)) return;
    _understand?.removeListener(_onLyricsChanged);
    _understand = understand;
    understand.addListener(_onLyricsChanged);
    _hadValidMarkers = _hasValidMarkersNow(understand);
    _trackPath = widget.player.currentSongPath;
  }

  @override
  void dispose() {
    _understand?.removeListener(_onLyricsChanged);
    super.dispose();
  }

  void _onLyricsChanged() {
    final understand = _understand;
    if (understand == null || !mounted) return;
    final nowValid = _hasValidMarkersNow(understand);
    final track = widget.player.currentSongPath;
    final previousTrack = _trackPath;
    final hadValid = _hadValidMarkers;
    _trackPath = track;
    _hadValidMarkers = nowValid;
    // Mốc cơ sở chưa có, hoặc vừa đổi bài: nhận trạng thái mới im lặng —
    // không báo "vừa xuất hiện" cho lời của bài mới.
    if (hadValid == null || previousTrack != track) return;
    if (hadValid || !nowValid || !widget.player.hasLoop) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Nghiệm thu Hub (điểm 4): xác nhận lại SAU post-frame bằng trạng
      // thái hiện tại — trước callback người dùng có thể đã đổi bài, xóa
      // lời hoặc đổi chế độ. Thông báo dùng căn cứ THỰC TẾ của lần bấm tới
      // (cùng preview với nút), không mặc định "theo câu".
      final player = widget.player;
      if (player.currentSongPath != track || !player.hasLoop) return;
      final freshUnderstand = context.read<UnderstandProvider>();
      if (!_hasValidMarkersNow(freshUnderstand)) return;
      final freshLines = [
        for (final line in freshUnderstand.lrcLines) line.timestamp,
      ];
      final preview = player.previewNextLoopAdvance(
        freshLines,
        markersComplete: freshUnderstand.lrcLinesComplete,
      );
      final String? message = switch (preview?.basis) {
        LoopAdvanceBasis.sentence =>
          'Đã có lời đồng bộ — lần bấm lặp tiếp theo sẽ theo câu.',
        LoopAdvanceBasis.interval =>
          'Đã có lời đồng bộ — lần bấm lặp tiếp theo sẽ theo khoảng.',
        LoopAdvanceBasis.lastSentence =>
          'Đã có lời đồng bộ — vùng hiện tại đang ở câu cuối nhận diện được.',
        _ => null,
      };
      if (message == null) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.uiText(message)),
          duration: const Duration(seconds: 2),
        ),
      );
    });
  }

  /// Dòng trạng thái (chuỗi nguồn tĩnh để shim dịch đúng từng locale).
  String _statusText(LoopAdvanceResult? preview) {
    if (preview == null) return 'Vùng A–B chưa hợp lệ';
    switch (preview.basis) {
      case LoopAdvanceBasis.sentence:
        return 'Sẽ lặp theo câu';
      case LoopAdvanceBasis.interval:
        // Tự động rơi về khoảng: phân biệt chưa có mốc nào với mốc chưa
        // đủ tin cậy (hasValidSentenceMarkers) để nhãn không nói sai.
        return preview.mode == LoopAdvanceMode.auto
            ? (preview.hasValidSentenceMarkers
                ? 'Sẽ lặp theo khoảng — mốc câu chưa đủ tin cậy trên bài này'
                : 'Sẽ lặp theo khoảng — chưa có lời đồng bộ hợp lệ')
            : 'Sẽ lặp theo khoảng';
      case LoopAdvanceBasis.lastSentence:
        return 'Đã ở câu cuối của bài';
      case LoopAdvanceBasis.sentenceUnavailable:
        return preview.hasValidSentenceMarkers
            ? 'Theo câu: mốc câu chưa đủ tin cậy trên bài này'
            : 'Theo câu: chưa có lời đồng bộ hợp lệ trên bài này';
      case LoopAdvanceBasis.endOfFile:
        return 'Đã chạm cuối bài';
      case LoopAdvanceBasis.invalidRegion:
        return 'Vùng A–B chưa hợp lệ';
    }
  }

  void _showBasisMessage(BuildContext context, LoopAdvanceBasis basis) {
    final String message;
    switch (basis) {
      case LoopAdvanceBasis.lastSentence:
        message =
            'Đây là câu cuối của bài — không còn câu tiếp theo để lặp.';
        break;
      case LoopAdvanceBasis.sentenceUnavailable:
        message = 'Theo câu: chưa có lời đồng bộ hợp lệ trên bài này';
        break;
      case LoopAdvanceBasis.endOfFile:
        message = 'Đã chạm cuối bài';
        break;
      case LoopAdvanceBasis.interval:
      case LoopAdvanceBasis.sentence:
      case LoopAdvanceBasis.invalidRegion:
        message = 'Vùng A–B chưa hợp lệ';
        break;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(context.uiText(message)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<UnderstandProvider, PlayerProvider>(
      builder: (context, understand, player, _) {
        final lineStarts = [
          for (final line in understand.lrcLines) line.timestamp,
        ];
        final preview = player.previewNextLoopAdvance(
          lineStarts,
          markersComplete: understand.lrcLinesComplete,
        );
        final basis = preview?.basis ?? LoopAdvanceBasis.invalidRegion;
        final canMove = basis == LoopAdvanceBasis.sentence ||
            basis == LoopAdvanceBasis.interval;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LoopAdvanceModeChips(player: player),
            const SizedBox(height: 8),
            Text(
              context.uiText(_statusText(preview)),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            _ActionButton(
              icon: Icons.subdirectory_arrow_right_rounded,
              // Nhãn theo căn cứ THỰC TẾ của lần bấm tới (preview cùng phép
              // tính với hành động) — một chỗ định nghĩa ở LoopPresets.
              label: LoopPresets.nextRepeatLabelForBasis(basis),
              color: AppColors.jade,
              enabled: canMove,
              onTap: canMove
                  ? () {
                      // Nghiệm thu Hub (điểm 6): đọc lại nguồn tại thời
                      // điểm BẤM — không dùng `lineStarts` của lần build
                      // trước. Bài vừa đổi (lời chưa đồng bộ theo bài mới)
                      // thì coi như chưa có mốc, tuyệt đối không dùng lời
                      // của bài cũ.
                      final freshUnderstand =
                          context.read<UnderstandProvider>();
                      final trackNow = player.currentSongPath;
                      final sameTrack = trackNow == _trackPath;
                      final freshLineStarts = sameTrack
                          ? [
                              for (final line in freshUnderstand.lrcLines)
                                line.timestamp,
                            ]
                          : <Duration>[];
                      _trackPath = trackNow;
                      final result = player.advanceLoopToNext(
                        freshLineStarts,
                        // Cùng lần đọc mới: lời từng phần chưa kết thúc
                        // không bao giờ được coi là đủ tin cậy theo câu.
                        markersComplete: sameTrack &&
                            freshUnderstand.lrcLinesComplete,
                      );
                      // Race: lời/vùng đổi giữa preview và tap ⇒ không di
                      // chuyển thì báo rõ lý do thay vì im lặng.
                      if (result.reachedEnd) {
                        _showBasisMessage(context, result.basis);
                      }
                    }
                  : null,
            ),
          ],
        );
      },
    );
  }
}

/// THƯ-39 — ba chip chọn chế độ lặp tiếp của phiên nghe. Vùng chạm mỗi chip
/// tối thiểu 48 dp; Wrap để màn hẹp / chữ lớn tự xuống hàng thay vì tràn.
class _LoopAdvanceModeChips extends StatelessWidget {
  final PlayerProvider player;

  const _LoopAdvanceModeChips({required this.player});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final mode in LoopPresets.advanceModes)
          Builder(builder: (context) {
            final selected = player.loopAdvanceMode == mode;
            final label = context.uiText(LoopPresets.advanceModeLabel(mode));
            return Semantics(
              button: true,
              label: label,
              child: GestureDetector(
                key: ValueKey<String>('loop-advance-mode-${mode.name}'),
                onTap: () => player.setLoopAdvanceMode(mode),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.jade.withValues(alpha: 0.25)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppColors.jade : Colors.white24,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: selected ? Colors.white : Colors.white70,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _LoopCountSelector extends StatelessWidget {
  final PlayerProvider player;

  const _LoopCountSelector({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.repeat_one, size: 14, color: Colors.white70),
          const SizedBox(width: 4),
          DropdownButton<int>(
            value: LoopPresets.safeDropdownValue(player.maxLoopCount),
            dropdownColor: const Color(0xFF2D2D44),
            underline: const SizedBox(),
            isDense: true,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            items: LoopPresets.dropdownValues.map((count) {
              return DropdownMenuItem(
                value: count,
                child: Text(LoopPresets.labelFor(count)),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                player.setMaxLoopCount(value);
              }
            },
          ),
        ],
      ),
    );
  }
}

// ==================== GAP DURATION SLIDER ====================

class _GapDurationSlider extends StatelessWidget {
  final PlayerProvider player;

  const _GapDurationSlider({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Header
          Row(
            children: [
              Icon(
                Icons.hourglass_empty,
                size: 16,
                color: player.gapDuration > 0
                    ? AppColors.warning
                    : Colors.grey,
              ),
              const SizedBox(width: 8),
              // Expanded (THƯ-39): chữ 200% ở màn hẹp không còn đẩy badge
              // tràn hàng như trước — nhãn co lại thay vì overflow.
              Expanded(
                child: Text(
                  'Khoảng lặng:',
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: player.gapDuration > 0
                      ? AppColors.warning.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  player.gapDuration > 0
                      ? formatGapDurationLabel(player.gapDuration)
                      : 'Tắt',
                  style: TextStyle(
                    color: player.gapDuration > 0
                        ? AppColors.warning
                        : Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Slider
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: AppColors.warning,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.2),
              thumbColor: AppColors.warning,
              overlayColor: AppColors.warning.withValues(alpha: 0.2),
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: player.gapDuration,
              min: 0.0,
              max: 10.0,
              divisions: 20,
              onChanged: (value) => player.setGapDuration(value),
            ),
          ),

          // Quick presets — Wrap thay Row (THƯ-39): ở chữ lớn/màn hẹp các
          // preset tự xuống hàng thay vì tràn ngang.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [0.0, 1.0, 2.0, 3.0, 5.0].map((seconds) {
              // AUDIT v1.30.1 (mục 7) — trước đây nhãn là
              // `'${seconds.toInt()}s'` nên mọi preset đều in số nguyên của
              // CHÍNH nó, còn slider chia 20 khoảng (0.5s/bước) lại in
              // `toInt()` ⇒ 1.5s hiện «1s», 2.5s hiện «2s»… Giá trị > 0 nay
              // đi qua [formatGapDurationLabel] nên chữ, badge và slider luôn khớp nhau.
              //
              // So sánh có dung sai: `gapDuration` là double sau khi kéo
              // slider ⇒ `== 2.0` có thể trượt vì 1.9999, làm preset «2s»
              // không sáng dù đang đúng 2s.
              final isActive = (player.gapDuration - seconds).abs() < 0.001;
              return GestureDetector(
                onTap: () => player.setGapDuration(seconds),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.warning.withValues(alpha: 0.3)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color:
                          isActive ? AppColors.warning : Colors.white24,
                    ),
                  ),
                  child: Text(
                    seconds == 0 ? 'Tắt' : formatGapDurationLabel(seconds),
                    style: TextStyle(
                      color: isActive ? AppColors.warning : Colors.grey,
                      fontSize: 11,
                      fontWeight:
                          isActive ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          // Tip based on mode
          const SizedBox(height: 8),
          _ModeTip(player: player),
        ],
      ),
    );
  }
}

class _ModeTip extends StatelessWidget {
  final PlayerProvider player;

  const _ModeTip({required this.player});

  @override
  Widget build(BuildContext context) {
    String tip;
    IconData icon;
    Color color;

    switch (player.currentMode) {
      case VipMode.buddhism:
        tip = '💡 Khoảng lặng giúp suy ngẫm, thấm nhuần lời dạy';
        icon = Icons.self_improvement;
        color = AppColors.warning;
        break;
      case VipMode.english:
        tip = '💡 Khoảng lặng để bạn lặp lại theo (Shadowing)';
        icon = Icons.record_voice_over;
        color = AppColors.jade;
        break;
      case VipMode.music:
        tip = '💡 Khoảng lặng tạo nhịp thở giữa các đoạn';
        icon = Icons.music_note;
        color = AppColors.jade;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tip,
              style: TextStyle(
                color: color.withValues(alpha: 0.8),
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== REUSABLE WIDGETS ====================

class _LoopButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final Duration? time;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Color color;

  const _LoopButton({
    required this.label,
    required this.isActive,
    this.time,
    required this.onTap,
    this.onLongPress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        // Tối thiểu 64dp thay vì cố định 64 (THƯ-39): chữ 200% làm nút A/B
        // cao lên thay vì tràn dọc trong vòng tròn cố định.
        constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive ? color : Colors.white.withValues(alpha: 0.1),
          border: Border.all(
            color: isActive ? color : Colors.white38,
            width: 3,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            if (time != null)
              Text(
                _formatTime(time!),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatTime(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  /// THƯ-39 — `false` khi lần bấm tới không di chuyển được vùng (câu cuối /
  /// cuối file / Theo câu mà thiếu mốc hợp lệ): nút xám rõ và không nhận tap,
  /// kèm dòng trạng thái giải thích ngay trên nút. Mặc định `true` để mọi
  /// caller cũ giữ nguyên hành vi.
  final bool enabled;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled ? color : Colors.white38;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: enabled
                ? color.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.5)
                  : Colors.white24,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: effectiveColor),
              const SizedBox(width: 6),
              // Flexible (THƯ-39): nhãn dài ở chữ 200% được xuống hàng trong
              // nút thay vì tràn ngang (CI bắt overflow tại Row này).
              Flexible(
                child: Text(
                  label,
                  softWrap: true,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: effectiveColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== COMPACT VERSION ====================

/// Phiên bản nhỏ gọn cho mini player
class ABLoopControlsCompact extends StatelessWidget {
  const ABLoopControlsCompact({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, child) {
        if (!player.hasLoop && player.loopStart == null) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: player.isLooping
                ? AppColors.success.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A indicator
              _CompactPoint(
                label: 'A',
                isActive: player.loopStart != null,
                color: AppColors.success,
              ),

              // Progress or arrow
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: player.isLooping
                    ? Text(
                        context.uiText('${player.loopCount}x'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : const Icon(
                        Icons.arrow_forward,
                        size: 12,
                        color: Colors.grey,
                      ),
              ),

              // B indicator
              _CompactPoint(
                label: 'B',
                isActive: player.loopEnd != null,
                color: AppColors.danger,
              ),

              // Clear button
              if (player.isLooping) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => player.clearLoop(),
                  child: const Icon(
                    Icons.close,
                    size: 16,
                    color: Colors.white54,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CompactPoint extends StatelessWidget {
  final String label;
  final bool isActive;
  final Color color;

  const _CompactPoint({
    required this.label,
    required this.isActive,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive ? color : Colors.transparent,
        border: Border.all(
          color: isActive ? color : Colors.grey,
          width: 2,
        ),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.grey,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
