// lib/screens/memory_mode/widgets/memory_garden_view.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:provider/provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/storage_service.dart';

import '../controllers/memory_controller.dart';
import '../models/garden_row_layout.dart';
import '../models/memory_item.dart';
import '../models/garden_rating.dart';
import '../models/memory_stage.dart';
import 'memory_stage_filter_bar.dart';
import '../services/memory_vocab_audio.dart';
import '../sheets/word_detail_sheet.dart';
import 'flashcard_presenter.dart' show showEditMemoryCardDialog;
import 'memory_card_widget.dart';
import 'memory_garden_background.dart';
import 'stage_progress_bar.dart';

class MemoryGardenView extends StatefulWidget {
  const MemoryGardenView({super.key})
      : _readSeen = null,
        _markSeen = null;

  @visibleForTesting
  const MemoryGardenView.test({
    super.key,
    required bool Function() readSeen,
    required Future<void> Function() markSeen,
  })  : _readSeen = readSeen,
        _markSeen = markSeen;

  final bool Function()? _readSeen;
  final Future<void> Function()? _markSeen;

  @override
  State<MemoryGardenView> createState() => _MemoryGardenViewState();
}

class _MemoryGardenViewState extends State<MemoryGardenView> {
  late final bool _showOnboarding;

  @override
  void initState() {
    super.initState();
    _showOnboarding = !(widget._readSeen?.call() ??
        StorageService().getGardenOnboardingSeen());
    if (_showOnboarding) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          await (widget._markSeen?.call() ??
              StorageService().markGardenOnboardingSeen());
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MemoryController>(
      builder: (context, controller, _) {
        final items = controller.filteredItems;
        final stats = controller.stats;

        return MemoryGardenBackground(
          distribution: stats.stageDistribution,
          child: Column(
            children: [
              if (_showOnboarding)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(context.uiText('Nhấn giữ một từ để chấm điểm')),
                ),
              MemoryStageFilterBar(
                selectedStage: controller.filterStage,
                distribution: stats.stageDistribution,
                onSelect: controller.setFilterStage,
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: StageProgressBar(stats: stats),
              ),
              Expanded(
                child: items.isEmpty
                    ? _buildFilterEmpty(context, controller.filterStage)
                    : _buildGardenGrid(context, controller, items),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGardenGrid(
    BuildContext context,
    MemoryController controller,
    List<MemoryItem> items,
  ) {
    final rows = buildAdaptiveGardenRows(items);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8, bottom: 80),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  return _buildAdaptiveRow(context, controller, rows[index]);
                },
                childCount: rows.length,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdaptiveRow(
    BuildContext context,
    MemoryController controller,
    List<MemoryItem> rowItems,
  ) {
    if (rowItems.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: rowItems.map((item) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: MemoryCardWidget(
                item: item,
                onLongPress: () => _showRatingSheet(context, item),
                onTap: () => _openWordDetail(context, controller, item),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _openWordDetail(
    BuildContext context,
    MemoryController controller,
    MemoryItem item,
  ) {
    HapticFeedback.selectionClick();
    final linkedEntry = Provider.of<VocabularyProvider?>(
      context,
      listen: false,
    )?.findByWord(item.word);
    if (MemoryVocabAudio.instance.autoRead.value) {
      MemoryVocabAudio.instance.speakItem(item, entry: linkedEntry);
    }
    final originalIndex =
        controller.allItems.indexWhere((entry) => entry.id == item.id);
    WordDetailSheet.show(
      context,
      item: item,
      onPlayAudio: () => MemoryVocabAudio.instance.speakOnce(
        item.word,
        languageCode: linkedEntry?.language,
      ),
      onEdit: () => showEditMemoryCardDialog(context, item, controller),
      onDelete: () {
        controller.removeItem(item.id);
        if (!context.mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.uiText('Đã xóa "${item.word}" khỏi vườn')),
            action: SnackBarAction(
              label: context.uiText('Hoàn tác'),
              onPressed: () {
                controller.restoreItem(
                  item,
                  index: originalIndex >= 0 ? originalIndex : null,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRatingSheet(BuildContext context, MemoryItem item) async {
    final controller = context.read<MemoryController>();
    final rating = await showAppGlassModalSheet<GardenRating>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.word, style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final rating in GardenRating.values)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: switch (rating) {
                          GardenRating.again => AppColors.danger,
                          GardenRating.forgot => AppColors.warning,
                          GardenRating.good => const Color(0xFF81C784),
                          GardenRating.easy => const Color(0xFF2E7D32),
                        },
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(sheetContext, rating),
                      child: Text(sheetContext.uiText(rating.label)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (rating == null || !context.mounted) return;
    final updated = await controller.rateGardenWord(item.id, rating);
    if (updated == null || !context.mounted) return;
    final seconds = updated.nextReviewAt!
        .difference(updated.lastReviewedAt!)
        .inSeconds;
    final hours = (seconds + 3599) ~/ 3600;
    final description = hours >= 24 && hours % 24 == 0
        ? context.uiText('Ôn lại sau ${hours ~/ 24} ngày')
        : context.uiText('Ôn lại sau $hours giờ');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${context.uiText(rating.label)} · $description'),
      duration: const Duration(seconds: 2),
    ));
  }

  Widget _buildFilterEmpty(BuildContext context, MemoryStage? stage) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            stage?.emoji ?? '🌱',
            style: const TextStyle(fontSize: 48),
          ),
          const SizedBox(height: 12),
          Text(
            context.uiText(stage != null
                ? 'Chưa có từ nào ở giai đoạn "${context.uiText(stage.label)}"'
                : 'Chưa có từ nào'),
            style: TextStyle(color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }
}
