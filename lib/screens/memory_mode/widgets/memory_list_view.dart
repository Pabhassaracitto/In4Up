// lib/screens/memory_mode/widgets/memory_list_view.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../controllers/memory_controller.dart';
import '../models/memory_item.dart';
import '../models/memory_stage.dart';
import '../services/memory_vocab_audio.dart';
import '../sheets/word_detail_sheet.dart';
import 'flashcard_presenter.dart' show showEditMemoryCardDialog;
import 'memory_stage_filter_bar.dart';

class MemoryListView extends StatelessWidget {
  const MemoryListView({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MemoryController>(
      builder: (context, controller, _) {
        final items = controller.filteredItems;
        final stats = controller.stats;

        return Column(
          children: [
            // Bộ lọc giai đoạn: bản trước CHỈ có ở Vườn, nên ở Danh sách người
            // học vẫn bị lọc mà không có chỗ đổi/xoá — tưởng mất từ.
            MemoryStageFilterBar(
              selectedStage: controller.filterStage,
              distribution: stats.stageDistribution,
              onSelect: controller.setFilterStage,
            ),
            Expanded(
              child: items.isEmpty
                  ? _buildEmpty(context, controller)
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final entry = Provider.of<VocabularyProvider?>(
                          context,
                          listen: false,
                        )?.findByWord(item.word);
                        return _MemoryListTile(
                          item: item,
                          onSpeak: () => MemoryVocabAudio.instance.speakItem(
                            item,
                            entry: entry,
                          ),
                          onTap: () => _openDetail(context, controller, item),
                          onDismissed: () =>
                              _deleteWithUndo(context, controller, item),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  /// Rỗng vì **bộ lọc**, không phải vì hết từ — phải nói rõ và cho bỏ lọc ngay,
  /// nếu không người học tưởng dữ liệu mất.
  Widget _buildEmpty(BuildContext context, MemoryController controller) {
    final stage = controller.filterStage;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          key: const Key('memory-list-filter-empty'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              stage == null
                  ? context.uiText('Chưa có từ nào trong Vườn Nhớ.')
                  : context.uiText(
                      'Chưa có từ ở giai đoạn «${stage.label}».',
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
            if (stage != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                key: const Key('memory-list-clear-filter'),
                onPressed: () => controller.setFilterStage(null),
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: Text(context.uiText('Bỏ lọc — xem tất cả')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openDetail(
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
    WordDetailSheet.show(
      context,
      item: item,
      onPlayAudio: () => MemoryVocabAudio.instance.speakOnce(
        item.word,
        languageCode: linkedEntry?.language,
      ),
      onEdit: () => showEditMemoryCardDialog(context, item, controller),
      onDelete: () => _deleteWithUndo(context, controller, item),
    );
  }

  void _deleteWithUndo(
    BuildContext context,
    MemoryController controller,
    MemoryItem item,
  ) {
    final originalIndex =
        controller.allItems.indexWhere((entry) => entry.id == item.id);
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
  }
}

class _MemoryListTile extends StatelessWidget {
  final MemoryItem item;
  final VoidCallback onSpeak;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  const _MemoryListTile({
    required this.item,
    required this.onSpeak,
    required this.onTap,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    final stage = item.stage;

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 6),
          padding: EdgeInsets.all(stage.index <= 1 ? 14 : 10),
          decoration: BoxDecoration(
            color: item.displayBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: stage.borderWidth > 0
                ? Border.all(
                    color: stage.primaryColor.withValues(alpha: 0.3),
                    width: stage.borderWidth.clamp(0, 2),
                  )
                : null,
          ),
          child: Row(
            children: [
              Text(stage.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.word,
                      style: TextStyle(
                        fontSize: 14 * stage.fontScale.clamp(0.9, 1.3),
                        fontWeight: stage.index <= 2
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: item.displayColor,
                      ),
                    ),
                    if (item.meaning != null)
                      Text(
                        item.meaning!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Tooltip(
                message: context.uiText('Nghe phát âm'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onSpeak,
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    child: Center(
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: stage.primaryColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.volume_up_rounded,
                          size: 16,
                          color: stage.primaryColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    context.uiText('${(item.strength * 100).round()}%'),
                    style: TextStyle(
                      fontSize: 12,
                      color: stage.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (item.needsReview)
                    const Text(
                      'Cần ôn',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFFF6B6B),
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  else if (item.nextReviewAt != null)
                    Text(
                      _formatNextReview(context, item.nextReviewAt!),
                      style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatNextReview(BuildContext context, DateTime next) {
    final diff = next.difference(DateTime.now());
    if (diff.inDays > 0) return context.uiText('sau ${diff.inDays} ngày');
    if (diff.inHours > 0) return context.uiText('sau ${diff.inHours} giờ');
    final mins = diff.inMinutes < 1 ? 1 : diff.inMinutes;
    return context.uiText('sau $mins phút');
  }
}
