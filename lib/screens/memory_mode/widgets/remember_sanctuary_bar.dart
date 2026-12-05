// lib/screens/memory_mode/widgets/remember_sanctuary_bar.dart
//
// ADR-0069 (D2) · PLAN-063 (P1.2 — REMEMBER-SANCTUARY-P1):
// Thanh chuyển 3 ngăn (Apple HIG Segmented Control) cho không gian hợp nhất Tab Nhớ:
//   [ Từ & Khái niệm | Thuộc lòng | Âm mục ]

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

enum RememberSanctuarySegment {
  words,
  learnByHeart,
  soundGlossary,
}

const Key rememberSanctuaryBarKey = Key('remember_sanctuary_bar');
const Key rememberSanctuaryWordsKey = Key('remember_sanctuary_words');
const Key rememberSanctuaryReciteKey = Key('remember_sanctuary_recite');
const Key rememberSanctuarySoundKey = Key('remember_sanctuary_sound');

class RememberSanctuaryBar extends StatelessWidget {
  final RememberSanctuarySegment selected;
  final ValueChanged<RememberSanctuarySegment> onSelected;
  final int? wordsCount;
  final int? reciteCount;
  final int? soundCount;

  const RememberSanctuaryBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.wordsCount,
    this.reciteCount,
    this.soundCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: rememberSanctuaryBarKey,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _SegmentPill(
                segmentKey: rememberSanctuaryWordsKey,
                icon: Icons.yard_outlined,
                label: 'Từ & Khái niệm',
                count: wordsCount,
                active: selected == RememberSanctuarySegment.words,
                onTap: () => _select(RememberSanctuarySegment.words),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _SegmentPill(
                segmentKey: rememberSanctuaryReciteKey,
                icon: Icons.auto_stories_rounded,
                label: 'Thuộc lòng',
                count: reciteCount,
                active: selected == RememberSanctuarySegment.learnByHeart,
                onTap: () => _select(RememberSanctuarySegment.learnByHeart),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _SegmentPill(
                segmentKey: rememberSanctuarySoundKey,
                icon: Icons.menu_book_outlined,
                label: 'Âm mục',
                count: soundCount,
                active: selected == RememberSanctuarySegment.soundGlossary,
                onTap: () => _select(RememberSanctuarySegment.soundGlossary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _select(RememberSanctuarySegment next) {
    if (next == selected) return;
    HapticFeedback.selectionClick();
    onSelected(next);
  }
}

class _SegmentPill extends StatelessWidget {
  final Key segmentKey;
  final IconData icon;
  final String label;
  final int? count;
  final bool active;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.segmentKey,
    required this.icon,
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accentRemember;
    return Material(
      color: active
          ? accent.withValues(alpha: 0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        key: segmentKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 14,
                  color: active ? accent : Colors.white60,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : Colors.white70,
                    ),
                  ),
                ),
                if (count != null && count! > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    count! > 99 ? '99+' : '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: active ? accent : Colors.white54,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
