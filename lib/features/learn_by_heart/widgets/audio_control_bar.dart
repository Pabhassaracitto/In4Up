// lib/features/learn_by_heart/widgets/audio_control_bar.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import '../i18n/learn_by_heart_l10n.dart';
import '../models/learn_by_heart_item.dart';
import '../models/recitation_repeat.dart';
import '../services/multilingual_audio_service.dart';
import 'repeat_count_menu.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/theme/app_colors.dart';
class AudioControlBar extends StatelessWidget {
  final MultilingualAudioService audioService;
  final VoidCallback onPlayPause;
  final LearnByHeartItem? item;

  /// Điều chỉnh số lần lặp TTS RIÊNG cho 1 dòng (tưới nước từng cây).
  /// [count] null = bỏ override (về mặc định); >0 = đặt số lần (1…999).
  /// Màn hình gọi để persist vào item (lineRepeatOverrides).
  final void Function(int line, int? count)? onLineRepeatChanged;

  const AudioControlBar({
    super.key,
    required this.audioService,
    required this.onPlayPause,
    this.item,
    this.onLineRepeatChanged,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: audioService,
      builder: (context, _) {
        final isPlaying = audioService.isPlaying;
        final speed = audioService.speed;
        final langMode = audioService.langMode;
        final itemRepeats = audioService.itemRepeatCount;
        final lineRepeats = audioService.lineRepeatCount;
        final currentLine = audioService.currentLineIndex;
        final l10n = LearnByHeartL10n.of(context);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: TabPalette.remember.color.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              // Play / Pause main button
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onPlayPause();
                },
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: TabPalette.remember.color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
              // Speed selector
              _ActionButton(
                label: '${speed}x',
                icon: Icons.speed_rounded,
                isActive: speed != 1.0,
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (speed == 0.75) {
                    audioService.setSpeed(1.0);
                  } else if (speed == 1.0) {
                    audioService.setSpeed(1.25);
                  } else {
                    audioService.setSpeed(0.75);
                  }
                },
              ),

              // Repeat whole range (verse or selected chunk)
              _RepeatChip(
                icon: Icons.repeat_rounded,
                prefix: l10n.repeatItem,
                label: RecitationRepeat.itemLabel(
                  itemRepeats,
                  current: isPlaying ? audioService.itemRepeatCurrent : 0,
                ),
                isActive: itemRepeats != 1,
                onTap: () => showRepeatCountMenu(
                  context,
                  current: itemRepeats,
                  allowInfinite: true,
                  title: 'Số lần phát bài / đoạn',
                  onChanged: audioService.setItemRepeatCount,
                ),
              ),
              // Default per-line repeat
              _RepeatChip(
                icon: Icons.format_list_numbered_rounded,
                prefix: l10n.repeatLine,
                label: RecitationRepeat.lineLabel(lineRepeats),
                isActive: lineRepeats > 1,
                onTap: () => showRepeatCountMenu(
                  context,
                  current: lineRepeats,
                  allowInfinite: false,
                  title: 'Số lần phát mỗi câu',
                  onChanged: audioService.setLineRepeatCount,
                ),
              ),
              // Lặp RIÊNG cho câu ĐANG PHÁT (tưới nước từng cây): câu khó
              // nhớ tăng [＋], câu dễ giảm [－]; bấm chip = menu số lần,
              // nhấn giữ chip = về mặc định. Override persist theo item.
              if (currentLine != null && currentLine > 0) ...[
                _StepperButton(
                  icon: Icons.remove_rounded,
                  tooltip: l10n.repeatLineMinus,
                  enabled:
                      audioService.lineRepeatFor(currentLine) > 1,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onLineRepeatChanged?.call(
                      currentLine,
                      RecitationRepeat.clampLine(
                        audioService.lineRepeatFor(currentLine) - 1,
                      ),
                    );
                  },
                ),
                _RepeatChip(
                  icon: Icons.format_list_numbered_rounded,
                  prefix: '${l10n.repeatLine} $currentLine',
                  label: RecitationRepeat.lineLabel(
                    audioService.lineRepeatFor(currentLine),
                    current: isPlaying ? audioService.lineRepeatCurrent : 0,
                  ),
                  isActive: audioService
                          .lineRepeatOverride(currentLine) !=
                      null ||
                      audioService.lineRepeatFor(currentLine) !=
                          lineRepeats,
                  onTap: () => showRepeatCountMenu(
                    context,
                    current: audioService.lineRepeatFor(currentLine),
                    allowInfinite: false,
                    title: l10n.repeatLineCountTitle,
                    onChanged: (value) =>
                        onLineRepeatChanged?.call(currentLine, value),
                  ),
                  onLongPress: audioService
                          .lineRepeatOverride(currentLine) !=
                      null
                      ? () {
                          HapticFeedback.selectionClick();
                          onLineRepeatChanged?.call(currentLine, null);
                        }
                      : null,
                ),
                _StepperButton(
                  icon: Icons.add_rounded,
                  tooltip: l10n.repeatLinePlus,
                  enabled: audioService.lineRepeatFor(currentLine) < 999,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onLineRepeatChanged?.call(
                      currentLine,
                      RecitationRepeat.clampLine(
                        audioService.lineRepeatFor(currentLine) + 1,
                      ),
                    );
                  },
                ),
              ],
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Language selector popup
              PopupMenuButton<PlaybackLanguageMode>(
                initialValue: langMode,
                onSelected: (mode) {
                  HapticFeedback.selectionClick();
                  audioService.setLanguageMode(mode);
                },
                color: const Color(0xFF1E293B),
                itemBuilder: (context) {
                  final source = item?.sourceLanguage.displayName(
                        Localizations.localeOf(context).languageCode,
                      ) ??
                      'Pali';
                  final target = item?.targetLanguage.displayName(
                        Localizations.localeOf(context).languageCode,
                      ) ??
                      'Tiếng Việt';
                  return [
                    PopupMenuItem(
                      value: PlaybackLanguageMode.bilingual,
                      child: Text(
                        context.uiText('Song ngữ ($source + $target)'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    PopupMenuItem(
                      value: PlaybackLanguageMode.source,
                      child: Text(
                        context.uiText('Chỉ $source'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    PopupMenuItem(
                      value: PlaybackLanguageMode.target,
                      child: Text(
                        context.uiText('Chỉ $target'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ];
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.language_rounded, size: 16, color: AppColors.warning),
                      const SizedBox(width: 6),
                      Text(
                        _getLangLabel(langMode),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _getLangLabel(PlaybackLanguageMode mode) {
    final source = item?.sourceLanguage.labelEn ?? 'Pali';
    final target = item?.targetLanguage.labelVi ?? 'Tiếng Việt';
    switch (mode) {
      case PlaybackLanguageMode.bilingual:
        return 'Song ngữ';
      case PlaybackLanguageMode.source:
        return source;
      case PlaybackLanguageMode.target:
        return target;
    }
  }
}

class _RepeatChip extends StatelessWidget {
  final IconData icon;
  final String prefix;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _RepeatChip({
    required this.icon,
    required this.prefix,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.warning : Colors.white70;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.warning.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? AppColors.warning.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              context.uiText('$prefix $label'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút tăng/giảm vuông nhỏ cho số lần lặp 1 dòng.
class _StepperButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _StepperButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = enabled ? const Color(0xFF818CF8) : Colors.white24;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 30,
          height: 32,
          decoration: BoxDecoration(
            color: enabled
                ? TabPalette.remember.color.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled
                  ? TabPalette.remember.color.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? const Color(0xFF818CF8) : Colors.white70;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? TabPalette.remember.color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? TabPalette.remember.color.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
