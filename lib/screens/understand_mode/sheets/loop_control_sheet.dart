// lib/screens/understand_mode/sheets/loop_control_sheet.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/providers/player_provider.dart';

void showLoopControlSheet(BuildContext context, PlayerProvider player) {
  showAppGlassModalSheet(
    context: context,
    backgroundColor: AppSurfaceTone.modal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Điều khiển Loop',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.timer, color: AppColors.success),
                const SizedBox(width: 8),
                Text(
                  context.uiText('A: ${_formatDuration(player.loopStart!)}'),
                  style: const TextStyle(color: Colors.white),
                ),
                const Text(' → ', style: TextStyle(color: Colors.grey)),
                Text(
                  context.uiText('B: ${_formatDuration(player.loopEnd!)}'),
                  style: const TextStyle(color: Colors.white),
                ),
                const Spacer(),
                Text(
                  _formatDuration(player.loopEnd! - player.loopStart!),
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    player.clearLoop();
                    Navigator.pop(context);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                  child: const Text('Xóa Loop'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: AppColors.glassDeep,
                  ),
                  child: const Text('Xong'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    ),
  );
}

String _formatDuration(Duration d) {
  final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$mins:$secs';
}
