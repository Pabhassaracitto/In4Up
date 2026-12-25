// lib/screens/memory_mode/widgets/memory_top_bar.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../widgets/sync_status_badge.dart';
import '../controllers/memory_controller.dart';
import '../models/review_session.dart';
import '../services/memory_vocab_audio.dart';
import '../sheets/memory_stats_sheet.dart';
import '../sheets/review_settings_sheet.dart';

class MemoryTopBar extends StatelessWidget {
  const MemoryTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MemoryController>();
    final stats = controller.stats;

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: Row(
        children: [
          _ViewToggle(
            current: controller.viewMode,
            onChanged: controller.setViewMode,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _ReviewChip(
                    icon: Icons.water_drop,
                    label: 'SRS',
                    color: AppColors.success,
                    count: stats.dueToday,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      controller.startReview(mode: ReviewMode.spaced);
                    },
                  ),
                  const SizedBox(width: 6),
                  _ReviewChip(
                    icon: Icons.local_fire_department,
                    label: 'Ôn nhanh',
                    color: AppColors.warning,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      controller.startReview(
                        mode: ReviewMode.cram,
                        maxCards: 20,
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                  _ReviewChip(
                    icon: Icons.warning_amber,
                    label: 'Khó',
                    color: AppColors.danger,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      controller.startReview(mode: ReviewMode.difficult);
                    },
                  ),
                  const SizedBox(width: 6),
                  _TopBarIconBtn(
                    key: const Key('memory-top-stats'),
                    icon: Icons.bar_chart_rounded,
                    tooltip: context.uiText('Thống kê Vườn Nhớ'),
                    onTap: () {
                      MemoryStatsSheet.show(context, stats: stats);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          ValueListenableBuilder<bool>(
            valueListenable: MemoryVocabAudio.instance.autoRead,
            builder: (context, autoRead, _) {
              return _TopBarIconBtn(
                key: const Key('memory-top-auto-read'),
                icon: autoRead
                    ? Icons.record_voice_over_rounded
                    : Icons.voice_over_off_rounded,
                active: autoRead,
                tooltip: context.uiText(
                  autoRead ? 'Tắt tự đọc từ vựng' : 'Bật tự đọc từ vựng',
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  MemoryVocabAudio.instance.toggleAutoRead();
                },
              );
            },
          ),
          const SizedBox(width: 4),
          _TopBarIconBtn(
            key: const Key('memory-top-review-settings'),
            icon: Icons.tune_rounded,
            tooltip: context.uiText('Cài đặt ôn tập'),
            onTap: () {
              ReviewSettingsSheet.show(
                context,
                totalDue: stats.dueToday,
                totalItems: stats.totalItems,
                stageDistribution: stats.stageDistribution,
                initialShowMeaningFirst: controller.showMeaningFirst,
                initialAllowRateBeforeFlip: controller.allowRateBeforeFlip,
                initialLearnBeforeTest: controller.learnBeforeTest,
                onShowMeaningFirstChanged: controller.setShowMeaningFirst,
                onAllowRateBeforeFlipChanged: controller.setAllowRateBeforeFlip,
                onLearnBeforeTestChanged: controller.setLearnBeforeTest,
                onStart: (settings) {
                  controller.startReview(
                    mode: settings.mode,
                    maxCards: settings.maxCards,
                    stageFilter: settings.stageFilter,
                    shuffle: settings.shuffle,
                    showMeaningFirst: settings.showMeaningFirst,
                    allowRateBeforeFlip: settings.allowRateBeforeFlip,
                    learnBeforeTest: settings.learnBeforeTest,
                  );
                },
              );
            },
          ),
          const SizedBox(width: 4),
          const SyncStatusBadge(),
          const SizedBox(width: 4),
          _TopBarIconBtn(
            key: const Key('memory-top-sort'),
            icon: Icons.sort_rounded,
            tooltip: context.uiText('Sắp xếp'),
            onTap: () {
              HapticFeedback.selectionClick();
              _showSortMenu(context, controller);
            },
          ),
        ],
      ),
    );
  }

  void _showSortMenu(BuildContext context, MemoryController controller) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sắp xếp',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            ...MemorySortMode.values.map((mode) {
              final isSelected = controller.sortMode == mode;
              return ListTile(
                leading: Icon(
                  _sortIcon(mode),
                  color: isSelected ? AppColors.success : Colors.grey,
                ),
                title: Text(
                  _sortLabel(mode),
                  style: TextStyle(
                    color:
                        isSelected ? AppColors.success : Colors.white70,
                  ),
                ),
                trailing: isSelected
                    ? Icon(Icons.check,
                        color: AppColors.success, size: 20)
                    : null,
                onTap: () {
                  controller.setSortMode(mode);
                  Navigator.pop(context);
                },
              );
            }),
          ],
        ),
      ),
    ),
    );
  }

  IconData _sortIcon(MemorySortMode mode) {
    switch (mode) {
      case MemorySortMode.urgency:
        return Icons.priority_high;
      case MemorySortMode.alphabetical:
        return Icons.sort_by_alpha;
      case MemorySortMode.stage:
        return Icons.park;
      case MemorySortMode.newest:
        return Icons.schedule;
      case MemorySortMode.accuracy:
        return Icons.trending_up;
    }
  }

  String _sortLabel(MemorySortMode mode) {
    switch (mode) {
      case MemorySortMode.urgency:
        return 'Khẩn cấp nhất';
      case MemorySortMode.alphabetical:
        return 'A-Z';
      case MemorySortMode.stage:
        return 'Theo giai đoạn';
      case MemorySortMode.newest:
        return 'Mới nhất';
      case MemorySortMode.accuracy:
        return 'Độ chính xác';
    }
  }
}

class _ViewToggle extends StatelessWidget {
  final MemoryViewMode current;
  final ValueChanged<MemoryViewMode> onChanged;

  const _ViewToggle({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleBtn(
            key: const Key('memory-view-garden'),
            icon: Icons.grid_view,
            tooltip: context.uiText('Chế độ Vườn'),
            isSelected: current == MemoryViewMode.garden,
            onTap: () => onChanged(MemoryViewMode.garden),
          ),
          _ToggleBtn(
            key: const Key('memory-view-list'),
            icon: Icons.list,
            tooltip: context.uiText('Chế độ Danh sách'),
            isSelected: current == MemoryViewMode.list,
            onTap: () => onChanged(MemoryViewMode.list),
          ),
        ],
      ),
    );
  }
}

class _ToggleBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isSelected;
  final VoidCallback onTap;

  const _ToggleBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.success.withValues(alpha: 0.2)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              size: 16,
              color: isSelected ? AppColors.success : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBarIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _TopBarIconBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.success.withValues(alpha: 0.20)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: active
                  ? Border.all(
                      color: AppColors.success.withValues(alpha: 0.45),
                    )
                  : null,
            ),
            child: Icon(
              icon,
              size: 18,
              color: active ? const Color(0xFF66BB6A) : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final int? count;
  final VoidCallback onTap;

  const _ReviewChip({
    required this.icon,
    required this.label,
    required this.color,
    this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: color.withValues(alpha: 0.28)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (count != null && count! > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      context.uiText('$count'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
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
