// lib/screens/memory_mode/sheets/word_detail_sheet.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../models/memory_context_audio_logic.dart';
import '../models/memory_item.dart';
import '../models/memory_stage.dart';
import '../services/memory_source_launcher.dart';
import '../services/memory_vocab_audio.dart';

/// Chi tiết một từ trong vườn nhớ
/// Hiện: word, meaning, phonetic, example, context, stats, history
class WordDetailSheet extends StatelessWidget {
  final MemoryItem item;
  final VoidCallback? onDelete;
  final VoidCallback? onPlayAudio;
  final VoidCallback? onEdit;
  final ValueChanged<MemoryItem>? onUpdate;

  const WordDetailSheet({
    super.key,
    required this.item,
    this.onDelete,
    this.onPlayAudio,
    this.onEdit,
    this.onUpdate,
  });

  /// Hiển thị sheet
  static void show(
    BuildContext context, {
    required MemoryItem item,
    VoidCallback? onDelete,
    VoidCallback? onPlayAudio,
    VoidCallback? onEdit,
    ValueChanged<MemoryItem>? onUpdate,
  }) {
    HapticFeedback.mediumImpact();
    showAppGlassModalSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: WordDetailSheet(
          item: item,
          onDelete: onDelete,
          onPlayAudio: onPlayAudio,
          onEdit: onEdit,
          onUpdate: onUpdate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = item.stage;
    final screenHeight = MediaQuery.of(context).size.height;
    final linkedEntry = Provider.of<VocabularyProvider?>(
      context,
    )?.findByWord(item.word);
    final resolvedClip = resolveMemoryAudioClip(item, entry: linkedEntry);
    final sourceDescriptor =
        resolveMemorySourceDescriptor(item, entry: linkedEntry);

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.85),
      decoration: BoxDecoration(
        color: AppSurfaceTone.modal,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: stage.primaryColor.withValues(alpha: 0.3),
            width: 2,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: stage.primaryColor.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ===== HEADER: Stage + Word =====
                  _buildHeader(stage),
                  const SizedBox(height: 24),

                  // ===== MEANING =====
                  if (item.meaning != null) ...[
                    const _SectionTitle(label: 'Nghĩa', icon: Icons.translate),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Text(
                        item.meaning!,
                        style: const TextStyle(
                          fontSize: 18,
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ===== EXAMPLE =====
                  if (item.example != null) ...[
                    const _SectionTitle(
                        label: 'Ví dụ', icon: Icons.format_quote),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border(
                          left: BorderSide(
                            color: AppColors.jade.withValues(alpha: 0.5),
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        item.example!,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[300],
                          fontStyle: FontStyle.italic,
                          height: 1.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ===== CONTEXT & SOURCE ANCHOR (Quy tắc vàng #3 · P2.2) =====
                  if (item.context != null || sourceDescriptor != null) ...[
                    const _SectionTitle(
                        label: 'Ngữ cảnh gốc', icon: Icons.article),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.context != null &&
                              item.context!.trim().isNotEmpty)
                            Text(
                              context.uiText('📖 ${item.context!}'),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[300],
                                height: 1.5,
                              ),
                            ),
                          if (sourceDescriptor != null) ...[
                            if (item.context != null &&
                                item.context!.trim().isNotEmpty)
                              const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(
                                  sourceDescriptor.kind ==
                                          MemorySourceKind.audioClip
                                      ? Icons.headphones_rounded
                                      : Icons.link_rounded,
                                  size: 14,
                                  color: AppColors.accentRemember,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    sourceDescriptor.positionLabel != null
                                        ? '${sourceDescriptor.displayTitle} · ${sourceDescriptor.positionLabel}'
                                        : sourceDescriptor.displayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton.icon(
                                  key: const Key('memory-detail-open-source'),
                                  onPressed: () => MemorySourceLauncher.open(
                                    context,
                                    descriptor: sourceDescriptor,
                                    item: item,
                                    popSheetFirst: true,
                                  ),
                                  icon: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 15,
                                  ),
                                  label: Text(
                                    context.uiText(
                                      sourceDescriptor.actionLabel,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.accentRemember,
                                    minimumSize: const Size(44, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ===== MEMORY STATS =====
                  const _SectionTitle(
                      label: 'Trạng thái trí nhớ', icon: Icons.psychology),
                  const SizedBox(height: 12),
                  _buildMemoryStats(stage),
                  const SizedBox(height: 20),

                  // ===== STAGE JOURNEY =====
                  const _SectionTitle(
                      label: 'Hành trình', icon: Icons.timeline),
                  const SizedBox(height: 12),
                  _buildStageJourney(stage),
                  const SizedBox(height: 24),

                  // ===== NATIVE CONTEXT CLIP BUTTON (PLAN-063 P2.2) =====
                  if (resolvedClip != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        key: const Key('memory-detail-play-clip'),
                        onPressed: () async {
                          final ok = await MemoryVocabAudio.instance
                              .playContextClip(resolvedClip);
                          if (!ok) {
                            await MemoryVocabAudio.instance.speakOnce(
                              item.word,
                              languageCode: linkedEntry?.language,
                            );
                          }
                        },
                        icon: const Icon(Icons.graphic_eq_rounded, size: 18),
                        label: Text(
                          resolvedClip.formattedRange != null
                              ? '${context.uiText('Nghe câu gốc')} (${resolvedClip.formattedRange})'
                              : context.uiText('Nghe câu gốc'),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              AppColors.accentRemember.withValues(alpha: 0.16),
                          foregroundColor: AppColors.accentRemember,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ===== AUDIO BUTTON =====
                  if (onPlayAudio != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('memory-detail-play-tts'),
                        onPressed: onPlayAudio,
                        icon: const Icon(Icons.volume_up_rounded, size: 18),
                        label: const Text('Nghe phát âm'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF64B5F6),
                          side: BorderSide(
                            color: const Color(0xFF64B5F6).withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ===== EDIT BUTTON =====
                  if (onEdit != null) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          onEdit!();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Chỉnh sửa thẻ nhớ'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accentRemember,
                          side: BorderSide(
                            color: AppColors.accentRemember.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ===== DELETE BUTTON =====
                  if (onDelete != null)
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: () {
                          HapticFeedback.heavyImpact();
                          _confirmDelete(context);
                        },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Xóa khỏi vườn'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.withValues(alpha: 0.7),
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(MemoryStage stage) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Stage icon large
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: stage.primaryColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(stage.emoji, style: const TextStyle(fontSize: 32)),
        ),
        const SizedBox(width: 16),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Word
              Text(
                item.word,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: stage.primaryColor,
                  letterSpacing: 0.5,
                ),
              ),

              // Phonetic
              if (item.phonetic != null)
                Text(
                  item.phonetic!,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic,
                  ),
                ),

              const SizedBox(height: 6),

              // Tags row
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  // Stage label
                  _TagChip(
                    label: stage.label,
                    color: stage.primaryColor,
                  ),
                  // Word type
                  if (item.wordType != null)
                    _TagChip(
                      label: item.wordType!,
                      color: AppColors.jade,
                    ),
                  // CEFR level
                  if (item.cefrLevel != null)
                    _TagChip(
                      label: item.cefrLevel!,
                      color: AppColors.warning,
                    ),
                  // Custom tags
                  ...item.tags.map((tag) => _TagChip(
                        label: tag,
                        color: Colors.grey,
                      )),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMemoryStats(MemoryStage stage) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Strength bar
          Row(
            children: [
              Text(
                'Sức nhớ',
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
              const Spacer(),
              Text(
                '${(item.strength * 100).round()}%',
                style: TextStyle(
                  color: stage.primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: item.strength,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              valueColor: AlwaysStoppedAnimation(stage.primaryColor),
              minHeight: 6,
            ),
          ),

          const SizedBox(height: 16),

          // Stats grid
          Row(
            children: [
              _StatCell(
                label: 'Tổng ôn',
                value: '${item.totalReviews}',
                icon: Icons.replay,
              ),
              _StatCell(
                label: 'Đúng',
                value: '${(item.accuracy * 100).round()}%',
                icon: Icons.check_circle_outline,
                color: AppColors.success,
              ),
              _StatCell(
                label: 'Sai',
                value: '${item.incorrectCount}',
                icon: Icons.cancel_outlined,
                color: AppColors.danger,
              ),
              _StatCell(
                label: 'Hệ số',
                value: item.easeFactor.toStringAsFixed(1),
                icon: Icons.speed,
                color: AppColors.jade,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Timing info
          _TimingRow(
            label: 'Thêm vào',
            value: _formatDate(item.createdAt),
            icon: Icons.add_circle_outline,
          ),
          if (item.lastReviewedAt != null)
            _TimingRow(
              label: 'Ôn lần cuối',
              value: _formatRelative(item.lastReviewedAt!),
              icon: Icons.history,
            ),
          if (item.nextReviewAt != null)
            _TimingRow(
              label: item.needsReview ? 'Quá hạn' : 'Ôn tiếp',
              value: item.needsReview
                  ? '${item.overdueHours.toStringAsFixed(1)}h trước'
                  : _formatRelative(item.nextReviewAt!),
              icon: Icons.schedule,
              valueColor: item.needsReview ? AppColors.danger : null,
            ),
        ],
      ),
    );
  }

  Widget _buildStageJourney(MemoryStage currentStage) {
    return Row(
      children: MemoryStage.values.map((stage) {
        final isReached = stage.index <= currentStage.index;
        final isCurrent = stage == currentStage;

        return Expanded(
          child: Column(
            children: [
              // Connector line
              Row(
                children: [
                  if (stage.index > 0)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: isReached
                            ? stage.primaryColor.withValues(alpha: 0.6)
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  // Circle
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: isCurrent ? 36 : 24,
                    height: isCurrent ? 36 : 24,
                    decoration: BoxDecoration(
                      color: isReached
                          ? stage.primaryColor
                              .withValues(alpha: isCurrent ? 0.3 : 0.15)
                          : Colors.white.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                      border: isCurrent
                          ? Border.all(color: stage.primaryColor, width: 2)
                          : null,
                      boxShadow: isCurrent
                          ? [
                              BoxShadow(
                                color:
                                    stage.primaryColor.withValues(alpha: 0.3),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        stage.emoji,
                        style: TextStyle(fontSize: isCurrent ? 16 : 11),
                      ),
                    ),
                  ),
                  if (stage.index < MemoryStage.values.length - 1)
                    Expanded(
                      child: Container(
                        height: 2,
                        color: isReached && stage.index < currentStage.index
                            ? stage.primaryColor.withValues(alpha: 0.6)
                            : Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (isCurrent)
                Text(
                  stage.label,
                  style: TextStyle(
                    color: stage.primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _confirmDelete(BuildContext context) {
    showAppGlassDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.modal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Xóa từ này?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          context.uiText('Xóa "${item.word}" khỏi vườn nhớ?\nDữ liệu ôn tập sẽ mất.'),
          style: TextStyle(color: Colors.grey[400]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Close sheet
              onDelete?.call();
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _formatRelative(DateTime dt) {
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) {
      final absDiff = diff.abs();
      if (absDiff.inDays > 0) return '${absDiff.inDays} ngày trước';
      if (absDiff.inHours > 0) return '${absDiff.inHours} giờ trước';
      return '${absDiff.inMinutes} phút trước';
    } else {
      if (diff.inDays > 0) return 'sau ${diff.inDays} ngày';
      if (diff.inHours > 0) return 'sau ${diff.inHours} giờ';
      return 'sau ${diff.inMinutes} phút';
    }
  }
}

// ==================== HELPER WIDGETS ====================

class _SectionTitle extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionTitle({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey[400],
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final Color color;
  const _TagChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const _StatCell({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.grey;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 16, color: c.withValues(alpha: 0.6)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: c,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: Colors.grey[600], fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _TimingRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? valueColor;

  const _TimingRow({
    required this.label,
    required this.value,
    required this.icon,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey[600]),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: Colors.grey[500], fontSize: 12),
          ),
          const Spacer(),
          Text(
            context.uiText(value),
            style: TextStyle(
              color: valueColor ?? Colors.grey[400],
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
