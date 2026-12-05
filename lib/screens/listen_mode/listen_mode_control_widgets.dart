// lib/screens/listen_mode/listen_mode_control_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget điều khiển thuần (progress/seek/transport/
// play) ra khỏi listen_mode_screen.dart (file > 3.7K dòng). Widget KHÔNG phụ
// thuộc state ngoài — chỉ nhận dữ liệu qua constructor. Tên công khai (không _)
// vì private identifier là library-scoped. Chỉ di chuyển UI; hành vi không đổi.

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:provider/provider.dart';
import '../../providers/player_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    return Row(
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

