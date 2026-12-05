// lib/features/learn_by_heart/widgets/bilingual_verse_view.dart

import 'package:in4up/core/language/localized_material.dart';
import '../models/line_timestamp.dart';
import '../models/recitation_repeat.dart';
import '../services/multilingual_audio_service.dart';
import 'repeat_count_menu.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/theme/app_colors.dart';
class BilingualVerseView extends StatelessWidget {
  final List<LineTimestamp> lineTimestamps;
  final int? activeLine;
  final PlaybackLanguageMode languageMode;
  final double fontSize;
  final void Function(LineTimestamp line)? onLineTap;
  final MultilingualAudioService? audioService;

  /// Persist số lần lặp TTS riêng của 1 câu (màn hình ghi vào item).
  /// [count] null = bỏ override về mặc định (nhấn giữ chip).
  final void Function(int line, int? count)? onLineRepeatChanged;

  const BilingualVerseView({
    super.key,
    required this.lineTimestamps,
    this.activeLine,
    this.languageMode = PlaybackLanguageMode.bilingual,
    this.fontSize = 17.0,
    this.onLineTap,
    this.audioService,
    this.onLineRepeatChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      shrinkWrap: true,
      itemCount: lineTimestamps.length,
      itemBuilder: (context, index) {
        final ts = lineTimestamps[index];
        final isActive = activeLine == ts.line;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          decoration: BoxDecoration(
            color: isActive
                ? TabPalette.remember.color.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActive
                  ? TabPalette.remember.color.withValues(alpha: 0.6)
                  : Colors.white.withValues(alpha: 0.06),
              width: isActive ? 1.5 : 1.0,
            ),
          ),
          child: InkWell(
            onTap: onLineTap != null ? () => onLineTap!(ts) : null,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isActive
                        ? TabPalette.remember.color
                        : Colors.white.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    context.uiText('${ts.line}'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Colors.white : Colors.white60,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Pali Text
                      if (languageMode != PlaybackLanguageMode.target &&
                          ts.paliText != null &&
                          ts.paliText!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            ts.paliText!,
                            style: TextStyle(
                              fontSize: fontSize * 0.95,
                              fontStyle: FontStyle.italic,
                              color: isActive
                                  ? AppColors.warning
                                  : const Color(0xFFFFE082).withValues(alpha: 0.85),
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),

                      // Vietnamese Text
                      if (languageMode != PlaybackLanguageMode.source &&
                          ts.text != null &&
                          ts.text!.isNotEmpty)
                        Text(
                          ts.text!,
                          style: TextStyle(
                            fontSize: fontSize,
                            color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.88),
                            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                            height: 1.45,
                          ),
                        ),
                    ],
                  ),
                ),
                if (audioService != null) ...[
                  const SizedBox(width: 6),
                  _LineRepeatChip(
                    count: audioService!.lineRepeatFor(ts.line),
                    hasOverride: audioService!.lineRepeatOverride(ts.line) != null,
                    playingCurrent: isActive ? audioService!.lineRepeatCurrent : 0,
                    title: 'Số lần phát câu ${ts.line}',
                    onChanged: (value) {
                      audioService!.setLineRepeatOverride(ts.line, value);
                      onLineRepeatChanged?.call(ts.line, value);
                    },
                    onReset: audioService!.lineRepeatOverride(ts.line) !=
                            null &&
                        onLineRepeatChanged != null
                        ? () {
                            audioService!.clearLineRepeatOverride(ts.line);
                            onLineRepeatChanged!(ts.line, null);
                          }
                        : null,
                  ),
                ],
                if (isActive)
                  Padding(
                    padding: EdgeInsets.only(left: 6, top: 2),
                    child: Icon(
                      Icons.volume_up_rounded,
                      color: TabPalette.remember.color,
                      size: 18,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LineRepeatChip extends StatelessWidget {
  final int count;
  final bool hasOverride;
  final int playingCurrent;
  final String title;
  final ValueChanged<int> onChanged;
  final VoidCallback? onReset;

  const _LineRepeatChip({
    required this.count,
    this.hasOverride = false,
    required this.playingCurrent,
    required this.title,
    required this.onChanged,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final active = count > 1 || playingCurrent > 0 || hasOverride;
    final color = active ? AppColors.warning : Colors.grey;
    return GestureDetector(
      // opaque = TOÀN bộ vùng chip (kể cả padding) đều bắt chạm —
      // trước đây deferToChild + chip ~39×19px nhỏ quá: chạm lệch chút
      // là rơi về InkWell của CẢ DÒNG (chọn/phát cả dòng thay vì mở menu).
      behavior: HitTestBehavior.opaque,
      onTap: () => showRepeatCountMenu(
        // context CỦA CHIP → menu neo sát chip (trước neo vào rect của
        // cả ListView → menu hiện ngoài màn hình, "như không phản ứng").
        context,
        current: count,
        allowInfinite: false,
        title: title,
        onChanged: onChanged,
      ),
      onLongPress: onReset,
      child: Container(
        // Vùng chạm lớn hơn mắt thấy (min 44×40) — dễ bấm trên điện thoại.
        constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppColors.warning.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? AppColors.warning.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.repeat, size: 12, color: color),
              const SizedBox(width: 3),
              Text(
                RecitationRepeat.lineLabel(count, current: playingCurrent),
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
