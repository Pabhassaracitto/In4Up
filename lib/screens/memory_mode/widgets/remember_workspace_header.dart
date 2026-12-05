import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../../../widgets/collapsible_action_bar.dart';
import '../../../core/theme/tab_palette.dart';

/// NHỚ-WORKSPACE-002 — header của workspace Nhớ, tách rõ hai tầng:
///
/// 1. HOẠT ĐỘNG CHÍNH: Ôn tập (CTA chính, kèm badge từ đến hạn) và
///    Thuộc lòng (khi route đó khả dụng). Đây là nơi việc học diễn ra.
/// 2. XEM TIẾN ĐỘ: Word List / Timeline / Thống kê / Word Map — công cụ
///    xem dữ liệu, trình bày dạng chip cuộn ngang, không che CTA chính.
///
/// Widget này thuần trình bày (nhận số liệu + callback qua constructor),
/// không đọc provider — phần kết nối VocabularyProvider nằm ở
/// remember_workspace_screen.dart. Mọi callback giữ nguyên ngữ nghĩa cũ.

/// Key của CTA chính "Ôn tập".
const Key rememberPrimaryCtaKey = Key('remember_primary_cta');

/// Key của nút "Thuộc lòng" (hoạt động học chính thứ hai).
const Key rememberLearnByHeartKey = Key('remember_learn_by_heart');

/// Key của badge "Đến hạn" trong banner.
const Key rememberDueBadgeKey = Key('remember_due_badge');

/// Key của nhóm công cụ "Xem tiến độ".
const Key rememberProgressGroupKey = Key('remember_progress_group');

/// Key từng công cụ xem dữ liệu.
const Key rememberToolWordListKey = Key('remember_tool_word_list');
const Key rememberToolTimelineKey = Key('remember_tool_timeline');
const Key rememberToolStatsKey = Key('remember_tool_stats');
const Key rememberToolWordMapKey = Key('remember_tool_word_map');
const Key rememberToolQuickActionsKey = Key('remember_tool_quick_actions');

/// NHỚ-WORKSPACE-010 — tool bổ sung (từng chôn sâu trong Quick Actions).
const Key rememberToolSoundListKey = Key('remember_tool_sound_list');
const Key rememberToolTriangleKey = Key('remember_tool_triangle');
const Key rememberToolVennKey = Key('remember_tool_venn');
const Key rememberToolYouGlishKey = Key('remember_tool_youglish');
const Key rememberToolWordListStatsKey = Key('remember_tool_wordlist_stats');

class RememberWorkspaceHeader extends StatefulWidget {
  /// Số từ đến hạn ôn (badge trên banner + CTA chính).
  final int dueCount;

  /// Tổng số từ trong kho.
  final int totalWords;

  final VoidCallback onOpenReview;
  final VoidCallback? onOpenLearnByHeart;
  final VoidCallback onOpenWordList;
  final VoidCallback onOpenTimeline;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenQuickActions;

  /// NHỚ-WORKSPACE-010 — null ⇒ chip tương ứng ẨN (màn test cũ không truyền
  /// vẫn chạy; main_shell truyền đủ để người dùng thấy mọi tool tab Nhớ).
  final VoidCallback? onOpenSoundList;
  final VoidCallback? onOpenTriangle;
  final VoidCallback? onOpenVenn;
  final VoidCallback? onOpenYouGlish;
  final VoidCallback? onOpenWordListStats;

  const RememberWorkspaceHeader({
    super.key,
    required this.dueCount,
    required this.totalWords,
    required this.onOpenReview,
    required this.onOpenLearnByHeart,
    required this.onOpenWordList,
    required this.onOpenTimeline,
    required this.onOpenStats,
    required this.onOpenMap,
    required this.onOpenQuickActions,
    this.onOpenSoundList,
    this.onOpenTriangle,
    this.onOpenVenn,
    this.onOpenYouGlish,
    this.onOpenWordListStats,
  });

  @override
  State<RememberWorkspaceHeader> createState() =>
      _RememberWorkspaceHeaderState();
}

class _RememberWorkspaceHeaderState extends State<RememberWorkspaceHeader> {
  /// PSRC-255 — mặc định GỌN: chỉ tiêu đề + số đến hạn. Mô tả và tổng số từ
  /// mở ra khi cần, không ép người dùng cuộn qua cả banner dài.
  bool _detailsExpanded = false;

  /// Nhóm công cụ "Xem tiến độ" cũng gọn: một dòng + mũi tên; bấm mới hiện
  /// các chip. Không xoá/bỏ callback nào.
  bool _toolsExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCompactToolbar(context),
          if (_detailsExpanded) ...[
            const SizedBox(height: 6),
            _StatPill(
              value: '${widget.totalWords}',
              label: 'Tổng từ',
              color: const Color(0xFFA5D6A7),
            ),
          ],
          if (_toolsExpanded)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _buildToolsBar(context),
            ),
        ],
      ),
    );
  }

  Widget _buildCompactToolbar(BuildContext context) {
    final review = SizedBox(
      height: 36,
      child: ElevatedButton(
        key: rememberPrimaryCtaKey,
        onPressed: widget.onOpenReview,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.success,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.school, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                context.uiText('Ôn tập ngay'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (widget.dueCount > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  context.uiText('${widget.dueCount}'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final learn = widget.onOpenLearnByHeart == null
        ? null
        : SizedBox(
            height: 36,
            child: OutlinedButton.icon(
              key: rememberLearnByHeartKey,
              onPressed: widget.onOpenLearnByHeart,
              icon: const Icon(Icons.auto_stories_rounded, size: 15),
              label: const Text(
                'Thuộc lòng',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF81C784),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide(
                  color: AppColors.success.withValues(alpha: 0.4),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          );

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                review,
                if (learn != null) ...[
                  const SizedBox(width: 6),
                  learn,
                ],
                const SizedBox(width: 6),
                _StatPill(
                  key: rememberDueBadgeKey,
                  value: '${widget.dueCount}',
                  label: 'Đến hạn',
                  color: const Color(0xFF81C784),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          key: rememberDetailsToggleKey,
          tooltip: context.uiText(
            _detailsExpanded ? 'Thu gọn chi tiết' : 'Xem chi tiết',
          ),
          icon: Icon(
            _detailsExpanded ? Icons.info : Icons.info_outline,
            size: 17,
            color: Colors.white70,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () =>
              setState(() => _detailsExpanded = !_detailsExpanded),
        ),
        InkWell(
          key: rememberProgressGroupKey,
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _toolsExpanded = !_toolsExpanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.insights_rounded,
                  size: 16,
                  color: Colors.white70,
                ),
                const SizedBox(width: 2),
                Icon(
                  _toolsExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToolsBar(BuildContext context) {
    return CollapsibleActionBar(
      actions: [
        CollapsibleAction(
          widgetKey: rememberToolWordListKey,
          label: 'Word List',
          icon: Icons.format_list_bulleted,
          active: true,
          activeColor: AppColors.jade,
          onPressed: widget.onOpenWordList,
        ),
        CollapsibleAction(
          widgetKey: rememberToolTimelineKey,
          label: 'Timeline',
          icon: Icons.timeline,
          active: true,
          activeColor: TabPalette.remember.color,
          onPressed: widget.onOpenTimeline,
        ),
        CollapsibleAction(
          widgetKey: rememberToolStatsKey,
          label: context.uiText('Thống kê'),
          icon: Icons.bar_chart_rounded,
          active: true,
          activeColor: const Color(0xFF42A5F5),
          onPressed: widget.onOpenStats,
        ),
        CollapsibleAction(
          widgetKey: rememberToolWordMapKey,
          label: 'Word Map',
          icon: Icons.map_outlined,
          active: true,
          activeColor: AppColors.jade,
          onPressed: widget.onOpenMap,
        ),
        // ── NHỚ-WORKSPACE-010 — tool liên quan tab Nhớ từng nằm sâu trong
        // Quick Actions, người dùng không biết để dùng. Chip tự ẨN khi
        // callback null (tương thích ngược với màn test cũ).
        if (widget.onOpenSoundList != null)
          CollapsibleAction(
            widgetKey: rememberToolSoundListKey,
            label: context.uiText('Âm mục'),
            icon: Icons.menu_book_outlined,
            active: true,
            activeColor: AppColors.jade,
            onPressed: widget.onOpenSoundList,
          ),
        if (widget.onOpenWordListStats != null)
          CollapsibleAction(
            widgetKey: rememberToolWordListStatsKey,
            label: context.uiText('Thống kê từ'),
            icon: Icons.analytics_outlined,
            active: true,
            activeColor: const Color(0xFF42A5F5),
            onPressed: widget.onOpenWordListStats,
          ),
        if (widget.onOpenTriangle != null)
          CollapsibleAction(
            widgetKey: rememberToolTriangleKey,
            label: context.uiText('Tam giác'),
            icon: Icons.change_history_rounded,
            active: true,
            activeColor: AppColors.warning,
            onPressed: widget.onOpenTriangle,
          ),
        if (widget.onOpenVenn != null)
          CollapsibleAction(
            widgetKey: rememberToolVennKey,
            label: context.uiText('Venn'),
            icon: Icons.hub_outlined,
            active: true,
            activeColor: const Color(0xFFAB47BC),
            onPressed: widget.onOpenVenn,
          ),
        if (widget.onOpenYouGlish != null)
          CollapsibleAction(
            widgetKey: rememberToolYouGlishKey,
            label: context.uiText('YouGlish'),
            icon: Icons.record_voice_over,
            active: true,
            activeColor: const Color(0xFF00BCD4),
            onPressed: widget.onOpenYouGlish,
          ),
        CollapsibleAction(
          widgetKey: rememberToolQuickActionsKey,
          label: context.uiText('Công cụ nhanh'),
          icon: Icons.auto_awesome,
          active: true,
          activeColor: const Color(0xFF81C784),
          onPressed: widget.onOpenQuickActions,
        ),
      ],
    );
  }
}

/// Nút bật/tắt phần chi tiết của banner (mặc định gọn).
const Key rememberDetailsToggleKey = Key('remember_details_toggle');

class _StatPill extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatPill({
    super.key,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${context.uiText(label)}: $value',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
