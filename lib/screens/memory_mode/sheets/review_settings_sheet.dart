// lib/screens/memory_mode/sheets/review_settings_sheet.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../models/review_topic_scope.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../widgets/review_topic_picker.dart';
import '../controllers/memory_controller.dart';
import '../models/memory_item.dart';
import '../models/memory_topic_filter.dart';
import '../models/review_session.dart';
import '../models/memory_stage.dart';

/// Cài đặt trước khi bắt đầu ôn tập (hoặc tinh chỉnh ngay trong phiên ôn)
class ReviewSettingsSheet extends StatefulWidget {
  /// Chủ đề → số từ (từ WordList).
  final Map<String, int> topicCounts;
  final ReviewTopicScope initialTopicScope;

  /// Số thẻ của một chế độ trong phạm vi chủ đề đang chọn.
  final int Function(ReviewMode mode, ReviewTopicScope scope) countCards;
  final bool initialShowMeaningFirst;
  final bool initialAllowRateBeforeFlip;
  final ValueChanged<bool>? onShowMeaningFirstChanged;
  final ValueChanged<bool>? onAllowRateBeforeFlipChanged;
  final ValueChanged<ReviewSettings> onStart;

  const ReviewSettingsSheet({
    super.key,
    this.topicCounts = const {},
    this.initialTopicScope = const ReviewTopicScope.all(),
    required this.countCards,
    this.initialShowMeaningFirst = false,
    this.initialAllowRateBeforeFlip = true,
    this.onShowMeaningFirstChanged,
    this.onAllowRateBeforeFlipChanged,
    required this.onStart,
  });

  /// Mở cài đặt và bắt đầu phiên ôn trên [controller]. Lựa chọn chủ đề chỉ
  /// được ghi nhận khi bấm «Bắt đầu ôn tập»; đóng bảng là hủy.
  static void show(BuildContext context, MemoryController controller) {
    final vocab = Provider.of<VocabularyProvider?>(context, listen: false);
    bool Function(MemoryItem) filterFor(ReviewTopicScope scope) =>
        memoryTopicFilter(vocab?.allWords ?? const [], scope);

    showAppGlassModalSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: ReviewSettingsSheet(
          topicCounts: vocab?.topicWordCounts ?? const {},
          initialTopicScope:
              vocab?.reviewTopicScope ?? const ReviewTopicScope.all(),
          countCards: (mode, scope) =>
              controller.countReviewCards(mode, where: filterFor(scope)),
          initialShowMeaningFirst: controller.showMeaningFirst,
          initialAllowRateBeforeFlip: controller.allowRateBeforeFlip,
          onShowMeaningFirstChanged: controller.setShowMeaningFirst,
          onAllowRateBeforeFlipChanged: controller.setAllowRateBeforeFlip,
          onStart: (settings) {
            vocab?.setReviewTopicScope(settings.topicScope);
            controller.startReview(
              mode: settings.mode,
              maxCards: settings.maxCards,
              stageFilter: settings.stageFilter,
              shuffle: settings.shuffle,
              showMeaningFirst: settings.showMeaningFirst,
              allowRateBeforeFlip: settings.allowRateBeforeFlip,
              where: filterFor(settings.topicScope),
            );
          },
        ),
      ),
    );
  }

  @override
  State<ReviewSettingsSheet> createState() => _ReviewSettingsSheetState();
}

class _ReviewSettingsSheetState extends State<ReviewSettingsSheet> {
  ReviewMode _mode = ReviewMode.spaced;
  int _maxCards = 20;
  MemoryStage? _stageFilter;
  bool _shuffleOrder = false;
  late ReviewTopicScope _topicScope;
  late Map<ReviewMode, int> _cardCounts;
  late bool _showMeaningFirst;

  /// PSRC-197 — mặc định bật: chấm điểm được ngay khi thẻ chưa lật.
  late bool _allowRateBeforeFlip;

  @override
  void initState() {
    super.initState();
    _setTopicScope(widget.initialTopicScope);
    _showMeaningFirst = widget.initialShowMeaningFirst;
    _allowRateBeforeFlip = widget.initialAllowRateBeforeFlip;
  }

  void _setTopicScope(ReviewTopicScope scope) {
    _topicScope = scope;
    _cardCounts = {
      for (final mode in const [
        ReviewMode.spaced,
        ReviewMode.cram,
        ReviewMode.difficult,
        ReviewMode.random,
      ])
        mode: widget.countCards(mode, scope),
    };
  }

  @override
  Widget build(BuildContext context) {
    final hasCards = (_cardCounts[_mode] ?? 0) > 0;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: AppSurfaceTone.modal,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted,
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
                // Title
                const Row(
                  children: [
                    Text('💧', style: TextStyle(fontSize: 24)),
                    SizedBox(width: 8),
                    Text(
                      'Cài đặt ôn tập',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ===== TOPIC SCOPE =====
                Text(
                  'Chủ đề ôn tập',
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: ReviewTopicScopeButton(
                    scope: _topicScope,
                    topicCounts: widget.topicCounts,
                    onChanged: (scope) =>
                        setState(() => _setTopicScope(scope)),
                  ),
                ),
                const SizedBox(height: 12),

                // ===== MODE SELECTION =====
                Text(
                  'Chế độ',
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ModeChip(
                      mode: ReviewMode.spaced,
                      label: 'SRS',
                      emoji: '💧',
                      desc: '${_cardCounts[ReviewMode.spaced]} cần ôn',
                      isSelected: _mode == ReviewMode.spaced,
                      onTap: () => setState(() => _mode = ReviewMode.spaced),
                    ),
                    _ModeChip(
                      mode: ReviewMode.cram,
                      label: 'Ôn nhanh',
                      emoji: '🔥',
                      desc: 'Tất cả ${_cardCounts[ReviewMode.cram]} từ',
                      isSelected: _mode == ReviewMode.cram,
                      onTap: () => setState(() => _mode = ReviewMode.cram),
                    ),
                    _ModeChip(
                      mode: ReviewMode.difficult,
                      label: 'Từ khó',
                      emoji: '⚡',
                      desc: 'Hạt giống · Cây non · độ chính xác thấp',
                      isSelected: _mode == ReviewMode.difficult,
                      onTap: () => setState(() => _mode = ReviewMode.difficult),
                    ),
                    _ModeChip(
                      mode: ReviewMode.random,
                      label: 'Ngẫu nhiên',
                      emoji: '🎲',
                      desc: 'Xáo trộn tất cả',
                      isSelected: _mode == ReviewMode.random,
                      onTap: () => setState(() => _mode = ReviewMode.random),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // ===== MAX CARDS =====
                Row(
                  children: [
                    Text(
                      'Số thẻ tối đa',
                      style: TextStyle(color: Colors.grey[400], fontSize: 13),
                    ),
                    const Spacer(),
                    Text(
                      context.uiText('$_maxCards'),
                      style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _maxCards.toDouble(),
                  min: 5,
                  max: 100,
                  divisions: 19,
                  activeColor: AppColors.success,
                  inactiveColor: Colors.white.withValues(alpha: 0.1),
                  onChanged: (v) => setState(() => _maxCards = v.round()),
                ),

                const SizedBox(height: 12),

                // ===== OPTIONS =====
                _OptionSwitch(
                  label: 'Xáo trộn thứ tự',
                  value: _shuffleOrder,
                  onChanged: (v) => setState(() => _shuffleOrder = v),
                ),
                _OptionSwitch(
                  label: 'Hiện nghĩa trước (đảo thẻ)',
                  value: _showMeaningFirst,
                  onChanged: (v) {
                    setState(() => _showMeaningFirst = v);
                    widget.onShowMeaningFirstChanged?.call(v);
                  },
                ),
                // PSRC-197 — chấm điểm không cần lật thẻ.
                _OptionSwitch(
                  label: 'Chấm điểm khi chưa lật thẻ',
                  value: _allowRateBeforeFlip,
                  onChanged: (v) {
                    setState(() => _allowRateBeforeFlip = v);
                    widget.onAllowRateBeforeFlipChanged?.call(v);
                  },
                ),

                const SizedBox(height: 24),

                if (!hasCards)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Không có thẻ nào để ôn với lựa chọn này.',
                      key: Key('review-settings-empty'),
                      style: TextStyle(color: AppColors.warning, fontSize: 13),
                    ),
                  ),

                // ===== START BUTTON =====
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('review-settings-start'),
                    onPressed: !hasCards ? null : () {
                      HapticFeedback.mediumImpact();
                      Navigator.pop(context);
                      widget.onStart(ReviewSettings(
                        mode: _mode,
                        maxCards: _maxCards,
                        stageFilter: _stageFilter,
                        shuffle: _shuffleOrder,
                        showMeaningFirst: _showMeaningFirst,
                        allowRateBeforeFlip: _allowRateBeforeFlip,
                        topicScope: _topicScope,
                      ));
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text(
                      'Bắt đầu ôn tập',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReviewSettings {
  final ReviewMode mode;
  final int maxCards;
  final MemoryStage? stageFilter;
  final bool shuffle;
  final bool showMeaningFirst;

  /// PSRC-197 — cho phép chấm điểm khi thẻ chưa lật (mặc định bật).
  final bool allowRateBeforeFlip;

  /// Phạm vi chủ đề của phiên ôn (mặc định tất cả).
  final ReviewTopicScope topicScope;

  const ReviewSettings({
    this.mode = ReviewMode.spaced,
    this.maxCards = 20,
    this.stageFilter,
    this.shuffle = false,
    this.showMeaningFirst = false,
    this.allowRateBeforeFlip = true,
    this.topicScope = const ReviewTopicScope.all(),
  });
}

class _ModeChip extends StatelessWidget {
  final ReviewMode mode;
  final String label;
  final String emoji;
  final String desc;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.mode,
    required this.label,
    required this.emoji,
    required this.desc,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.success.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.success.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText(label),
                  style: TextStyle(
                    color:
                        isSelected ? AppColors.success : Colors.white70,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  context.uiText(desc),
                  style: TextStyle(color: Colors.grey[600], fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionSwitch extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _OptionSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            // I4U-SWITCH-TONE-001: bỏ màu núm riêng — chỉ đổi NÚM mà không
            // đổi thanh thì núm chìm vào nền jade (1.0–1.8:1).
            // Để SwitchThemeData lo: glassDeep trên jade = 10.53:1.
            inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
          ),
        ],
      ),
    );
  }
}
