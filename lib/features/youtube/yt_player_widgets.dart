// lib/features/youtube/yt_player_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget thuần của YtPlayerScreen ra khỏi
// yt_player_screen.dart (file > 3.8K dòng). Widget KHÔNG phụ thuộc state
// ngoài — chỉ nhận dữ liệu qua constructor. Tên công khai (không _) vì
// private identifier là library-scoped. Chỉ di chuyển UI; hành vi không đổi.

import 'package:in4up/core/language/localized_material.dart';

import 'models/yt_subtitle.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/tab_palette.dart';

class WordChip extends StatelessWidget {
  final LrWord word;
  final VoidCallback onTap;

  /// Đang bật khay màu ⇒ vẽ gạch chấm dưới từ để thấy chỗ bấm được.
  final bool paintMode;

  const WordChip({
    required this.word,
    required this.onTap,
    this.paintMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = word.type == 'other' || word.type == 'prep'
        ? Colors.white
        : word.typeColor;

    return GestureDetector(
      onTap: onTap,
      child: Text(
        context.uiText('${word.text} '),
        style: TextStyle(
          // YT-BATCH-LINE-001: "đang học" phải TRÔNG KHÁC "chưa biết", nếu
          // không thì bấm "Học cả câu" xong người dùng không thấy gì đổi.
          color: word.state == WordState.learning
              ? const Color(0xFFCE93D8)
              : color,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.4,
          decoration: switch (word.state) {
            WordState.known => TextDecoration.underline,
            WordState.learning => TextDecoration.underline,
            // Từ "chưa đánh dấu" chỉ có gạch chấm khi đang cầm cọ — để thấy
            // ngay vùng bấm được mà không làm rối câu khi đọc bình thường.
            _ => paintMode ? TextDecoration.underline : null,
          },
          decorationStyle: switch (word.state) {
            WordState.learning => TextDecorationStyle.dotted,
            WordState.known => TextDecorationStyle.solid,
            _ => TextDecorationStyle.dashed,
          },
          decorationColor: switch (word.state) {
            WordState.learning => TabPalette.forMode(TabPalette.listen, 2),
            WordState.known => AppColors.success.withValues(alpha: 0.6),
            _ => const Color(0xFF53D6BD).withValues(alpha: 0.5),
          },
        ),
      ),
    );
  }
}

class WordStatsRow extends StatefulWidget {
  final int known, learning, ignored, total;
  const WordStatsRow(
      {required this.known,
      required this.learning,
      required this.ignored,
      required this.total});

  @override
  State<WordStatsRow> createState() => _WordStatsRowState();
}

class _WordStatsRowState extends State<WordStatsRow> {
  String? _tooltip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            StatChip(
              label: '✓ ${widget.known}',
              color: AppColors.success,
              bgColor: const Color(0xFF1B5E20),
              onTap: () => setState(
                  () => _tooltip = _tooltip == 'known' ? null : 'known'),
            ),
            const SizedBox(width: 6),
            StatChip(
              label: '📖 ${widget.learning}',
              color: TabPalette.forMode(TabPalette.listen, 2),
              bgColor: const Color(0xFF4A148C),
              onTap: () => setState(
                  () => _tooltip = _tooltip == 'learning' ? null : 'learning'),
            ),
            const SizedBox(width: 6),
            StatChip(
              label: '⊘ ${widget.ignored}',
              color: Colors.grey,
              bgColor: Colors.grey.withValues(alpha: 0.2),
              onTap: () => setState(
                  () => _tooltip = _tooltip == 'ignored' ? null : 'ignored'),
            ),
            const SizedBox(width: 8),
            Text(context.uiText('/ ${widget.total}'),
                style: TextStyle(color: Colors.grey[600], fontSize: 11)),
          ],
        ),
        if (_tooltip != null) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _tooltip == 'known'
                  ? 'Known\n(Click to show / hide)'
                  : _tooltip == 'learning'
                      ? 'Learning\n(Click to show / hide)'
                      : 'Ignored\n(Click to show / hide)',
              style: TextStyle(color: Colors.grey[300], fontSize: 11),
            ),
          ),
        ],
      ],
    );
  }
}

class StatChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const StatChip({
    required this.label,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  /// Đang ở trạng thái bật (khay màu / lặp câu) ⇒ nền đậm + viền rõ để người
  /// dùng thấy ngay "tôi đang cầm cọ" chứ không đoán qua chữ.
  final bool active;

  const ActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: active ? 0.35 : 0.15),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: color.withValues(alpha: active ? 1 : 0.4),
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
