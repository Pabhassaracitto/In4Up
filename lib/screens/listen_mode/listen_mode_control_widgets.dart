// lib/screens/listen_mode/listen_mode_control_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget điều khiển thuần (progress/seek/transport/
// play) ra khỏi listen_mode_screen.dart (file > 3.7K dòng). Widget KHÔNG phụ
// thuộc state ngoài — chỉ nhận dữ liệu qua constructor. Tên công khai (không _)
// vì private identifier là library-scoped. Chỉ di chuyển UI; hành vi không đổi.

import 'package:flutter/services.dart';
// hide RepeatMode: Flutter widgets cũng export `RepeatMode` — chỉ giữ tên
// của `models/repeat_mode.dart` (một nguồn sự thật của LISTEN-REPEAT-001).
import 'package:in4up/core/language/localized_material.dart' hide RepeatMode;
import 'package:provider/provider.dart';
import '../../providers/player_provider.dart';
import '../../models/repeat_mode.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/tab_palette.dart';
class SlimProgress extends StatelessWidget {
  const SlimProgress();

  @override
  Widget build(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, _) {
        final pos = player.state.position;
        final dur = player.state.duration;
        final durMs = dur.inMilliseconds;
        final posMs = pos.inMilliseconds;
        final pct =
            (durMs > 0 && posMs >= 0) ? (posMs / durMs).clamp(0.0, 1.0) : 0.0;
        final safePct = pct.isNaN || pct.isInfinite ? 0.0 : pct;

        return Row(children: [
          Text(_fmt(pos),
              style: TextStyle(fontSize: 11, color: Colors.grey[500])),
          const SizedBox(width: 8),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                thumbColor: TabPalette.listen.color,
                activeTrackColor: TabPalette.listen.color,
                inactiveTrackColor: Colors.white12,
              ),
              child: Slider(
                value: safePct,
                min: 0.0,
                max: 1.0,
                onChanged: durMs > 0 ? (v) => player.seekToPercent(v) : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(_fmt(dur),
              style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        ]);
      },
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ═══════════════════════════════════════════════════════════════
// SEEK + PLAY
// ═══════════════════════════════════════════════════════════════

class SeekAndPlayRow extends StatelessWidget {
  final PlayerProvider player;
  const SeekAndPlayRow({required this.player});

  // Bốn nút vận chuyển (IconButton ≥48 dp) + nút phát 60 dp = 252 dp.
  static const double transportWidth = 4 * 48 + 60;
  static const double repeatWidth = 48;
  static const double inlineGap = 4;

  @override
  Widget build(BuildContext context) {
    final transport = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TransportButton(
          icon: Icons.skip_previous,
          label: context.uiText('Bài trước'),
          onTap: player.canGoPreviousTrack ? () => player.previousTrack() : null,
        ),
        TransportButton(
          icon: Icons.replay_10,
          label: context.uiText('Lùi 10 giây'),
          onTap: () => player.replay10(),
        ),
        PlayButton(player: player),
        TransportButton(
          icon: Icons.forward_10,
          label: context.uiText('Tiến 10 giây'),
          onTap: () => player.forward10(),
        ),
        TransportButton(
          icon: Icons.skip_next,
          label: context.uiText('Bài sau'),
          onTap: player.canGoNextTrack ? () => player.nextTrack() : null,
        ),
      ],
    );

    // LISTEN-REPEAT-001 — nút lặp kẹp cạnh hàng khi đủ chỗ; màn hẹp chuyển
    // sang hàng phụ thay vì chen ép làm 5 nút cũ hẹp vùng chạm (luật ≥48 dp).
    return LayoutBuilder(builder: (context, constraints) {
      final fitsInline =
          constraints.maxWidth >= transportWidth + inlineGap + repeatWidth;
      if (fitsInline) {
        return Row(mainAxisSize: MainAxisSize.min, children: [
          transport,
          const SizedBox(width: inlineGap),
          RepeatToggleButton(player: player),
        ]);
      }
      return Column(mainAxisSize: MainAxisSize.min, children: [
        transport,
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [RepeatToggleButton(player: player)],
        ),
      ]);
    });
  }
}

/// Nút lặp ba trạng thái (LISTEN-REPEAT-001): tắt → một bài → toàn danh
/// sách → tắt. Icon/màu/badge và tooltip đổi theo TRẠNG THÁI THẬT đọc từ
/// `PlayerProvider.repeatMode` — một nguồn sự thật với engine và menu cũ,
/// không giả lập chỉ đổi icon. Vùng chạm 48×48 dp.
class RepeatToggleButton extends StatelessWidget {
  final PlayerProvider player;
  const RepeatToggleButton({super.key, required this.player});

  /// Key ổn định cho test / automation.
  static const Key buttonKey = Key('listen_repeat_toggle');

  @override
  Widget build(BuildContext context) {
    final mode = player.repeatMode;
    final label = switch (mode) {
      RepeatMode.off => context.uiText('Không lặp'),
      RepeatMode.one => context.uiText('Lặp một bài'),
      RepeatMode.all => context.uiText('Lặp toàn danh sách'),
    };
    final icon = mode == RepeatMode.one ? Icons.repeat_one : Icons.repeat;
    // Off = nút trung tính như hàng vận chuyển; bật = màu trạng thái đang
    // dùng cho mọi chỉ báo lặp trong app (AppColors.success).
    final color = mode == RepeatMode.off ? Colors.white70 : AppColors.success;
    final badge = switch (mode) {
      RepeatMode.one => '1',
      RepeatMode.all => '∞',
      RepeatMode.off => null,
    };
    return IconButton(
      key: buttonKey,
      tooltip: label,
      onPressed: () {
        HapticFeedback.lightImpact();
        player.cycleRepeatMode();
      },
      icon: badge == null
          ? Icon(icon, size: 26)
          : Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 26),
                Positioned(
                  top: -4,
                  right: -5,
                  child: Container(
                    constraints:
                        const BoxConstraints(minWidth: 14, minHeight: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        // Sàn typography repo-wide >=11sp (Sprint 4):
                        // read_listen_understand_owner_requests_test quét lib/.
                        fontSize: 11,
                        height: 1,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
      color: color,
      disabledColor: Colors.white24,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
  }
}

class TransportButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const TransportButton({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap!();
            },
      icon: Icon(icon, size: 26),
      color: Colors.white70,
      disabledColor: Colors.white24,
    );
  }
}

class PlayButton extends StatelessWidget {
  final PlayerProvider player;
  const PlayButton({required this.player});

  @override
  Widget build(BuildContext context) {
    final label = context.uiText(player.wantsPlayback ? 'Tạm dừng' : 'Phát');
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.mediumImpact();
            player.togglePlayPause();
          },
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                  colors: [TabPalette.listen.color, TabPalette.listen.color]),
              boxShadow: [
                BoxShadow(
                  color: TabPalette.listen.color.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              player.wantsPlayback ? Icons.pause : Icons.play_arrow,
              color: Colors.white,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}

