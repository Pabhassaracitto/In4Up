// ═══════════════════════════════════════════════════════════════
// WORD LIST SCREEN — v4 Complete Merge
// Old: TTS, sort, selection, YouGlish, folders, import, settings
// New: Hierarchy, type filter, contexts, relationships, decompose
// ═══════════════════════════════════════════════════════════════

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/app_typography.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/shell_navigation_request.dart';
import '../../../models/review_topic_scope.dart';
import '../../../models/vocab_context.dart';
import '../../../models/vocabulary_type.dart';
import '../../../models/word_entry.dart';
import '../../../features/tipitaka/widgets/tipitaka_source_link.dart';
import '../../../providers/text_provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/vocab_classifier.dart';
import '../../../services/vocabulary/vocab_topic_manager.dart';
import '../../../widgets/review_topic_picker.dart';
import '../../../widgets/sync_status_badge.dart';
import '../../../widgets/vocabulary_review_screen.dart';
import '../../../widgets/vocab_entry_meta.dart';
import '../../memory_mode/controllers/memory_controller.dart';
import '../../../features/vocab_image/vocab_image_picker.dart';
import '../../../features/vocab_image/vocab_image_quick_add.dart';
import '../../../features/vocab_image/vocab_image_thumbnail.dart';
import '../../../features/vocab_image/vocab_media_slots_editor.dart';
import 'knowledge_graph_screen.dart';
import 'concept_screens.dart';
import 'single_word_review_screen.dart';
import 'topic_manage_sheet.dart';
import 'word_import_sheet.dart';
import 'word_list_models.dart' hide WordEntry;
import 'word_list_widgets.dart';
import 'wordlist_playback_service.dart';
import 'wordlist_read_settings_sheet.dart';
import '../youglish/youglish_mini_sheet.dart';
import '../../../core/theme/tab_palette.dart';
// ══════════════════════════════════════════════════════════
// MAIN SCREEN
// ══════════════════════════════════════════════════════════
class WordListScreen extends StatefulWidget {
  const WordListScreen({super.key});
  @override
  State<WordListScreen> createState() => _WordListScreenState();
}

class _WordListScreenState extends State<WordListScreen> {
  // ── Services ──
  final _playbackService = WordlistPlaybackService();

  // ── UI state ──
  final _searchCtrl = TextEditingController();
  bool _showSearch = false;
  bool _filterExpanded = false;
  String? _expandedId;
  WordListSortMode _sortMode = WordListSortMode.addTime;
  WordListSettings _settings = const WordListSettings();

  // ── Selection state ──
  bool _isSelecting = false;
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _playbackService.setWordlistScreenActive(true);
    _playbackService.addListener(_onPlaybackChanged);
  }

  void _onPlaybackChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _playbackService.removeListener(_onPlaybackChanged);
    _playbackService.setWordlistScreenActive(false);
    // Do NOT stop playback here – persistent across tabs, bubble will handle mute
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Sorted + filtered display list ──
  List<WordEntry> _getDisplayList(VocabularyProvider p) {
    final list = List<WordEntry>.from(p.displayedWords);
    _applySortMode(list);
    return list;
  }

  void _applySortMode(List<WordEntry> list) {
    switch (_sortMode) {
      case WordListSortMode.addTime:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case WordListSortMode.alphabetical:
        list.sort(
            (a, b) => a.word.toLowerCase().compareTo(b.word.toLowerCase()));
      case WordListSortMode.alphabeticalDesc:
        list.sort(
            (a, b) => b.word.toLowerCase().compareTo(a.word.toLowerCase()));
      case WordListSortMode.rankDescending:
      case WordListSortMode.easyFirst:
        list.sort((a, b) => b.mastery.compareTo(a.mastery));
      case WordListSortMode.familiarity:
      case WordListSortMode.hardFirst:
        list.sort((a, b) => a.mastery.compareTo(b.mastery));
      case WordListSortMode.random:
        list.shuffle();
      case WordListSortMode.sm2Due:
        list.sort((a, b) {
          if (a.isDue && !b.isDue) return -1;
          if (!a.isDue && b.isDue) return 1;
          return b.createdAt.compareTo(a.createdAt);
        });
    }
  }

  int _getRepeatCount(String id) => _playbackService.getRepeatCount(id);

  @override
  Widget build(BuildContext context) {
    // Watch MemoryController một lần tại đây để tránh lỗi assertion do quá nhiều dependents trong ListView
    final memoryController = context.watch<MemoryController>();
    final sownWords = memoryController.allItems
        .map((e) => e.word.trim().toLowerCase())
        .toSet();

    return Consumer<VocabularyProvider>(
      builder: (_, provider, __) {
    final items = _getDisplayList(provider);
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      body: SafeArea(
            child: Column(
              children: [
                _buildAppBar(provider),
                _buildTypeFilterBar(provider),
                _buildSubBar(provider, items),
                Expanded(child: _buildCompactList(provider, items, sownWords)),
                _buildPlayBar(items),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: TabPalette.read.color,
            onPressed: () => _showAddMenu(provider),
            child: const Icon(Icons.add, color: Colors.white),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════
  // APP BAR
  // ═══════════════════════════════════════════════════════
  Widget _buildAppBar(VocabularyProvider p) {
    final sm2Due = p.dueCount;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 430;
          return Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new,
                    color: Colors.white, size: 18),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero,
              ),
              const SizedBox(width: 4),
              if (!_showSearch) ...[
                Expanded(
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Wordlist',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                CountBadge(count: p.total, color: TabPalette.read.color),
                                if (sm2Due > 0)
                                  CountBadge(
                                    count: sm2Due,
                                    color: AppColors.danger,
                                    icon: Icons.alarm,
                                    label: 'ôn',
                                    onTap: () => setState(() => _sortMode = WordListSortMode.sm2Due),
                                  ),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            const Flexible(
                              child: Text('Wordlist',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 8),
                            CountBadge(count: p.total, color: TabPalette.read.color),
                            if (sm2Due > 0) ...[
                              const SizedBox(width: 8),
                              CountBadge(
                                count: sm2Due,
                                color: AppColors.danger,
                                icon: Icons.alarm,
                                label: 'ôn',
                                onTap: () => setState(() => _sortMode = WordListSortMode.sm2Due),
                              ),
                            ],
                          ],
                        ),
                ),
              ] else ...[
                Expanded(
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: context.uiText('Tìm từ, cụm từ, câu...'),
                        hintStyle: TextStyle(color: Colors.grey[600], fontSize: 13),
                        prefixIcon:
                            Icon(Icons.search, color: Colors.grey[600], size: 16),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                      ),
                      onChanged: p.setSearch,
                    ),
                  ),
                ),
              ],
              if (!compact && !_showSearch) const SyncStatusBadge(),
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search,
                    color: Colors.grey[400], size: 20),
                onPressed: () {
                  setState(() => _showSearch = !_showSearch);
                  if (!_showSearch) {
                    _searchCtrl.clear();
                    p.clearSearch();
                  }
                },
              ),
              IconButton(
                icon: Icon(Icons.view_sidebar_outlined,
                    color: Colors.grey[400], size: 20),
                onPressed: () => _showSmartGroupsSheet(p),
              ),
              IconButton(
                icon: Icon(Icons.hub_outlined, color: Colors.grey[400], size: 20),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const KnowledgeGraphScreen(),
                  ),
                ),
                tooltip: 'Knowledge Graph',
              ),
              // PLAN-043 Pha A (ADR-0023) — vào kho khái niệm đa ngữ.
              IconButton(
                icon: const Icon(Icons.psychology_alt_outlined,
                    color: Color(0xFF9C8FFF), size: 20),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ConceptsScreen(),
                  ),
                ),
                tooltip: context.uiText('Khái niệm đa ngữ'),
              ),
              _buildOverflowMenu(p),
            ],
          );
        },
      ),
    );
  }

  Widget _buildOverflowMenu(VocabularyProvider p) {
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert, color: Colors.grey[400], size: 20),
      color: const Color(0xFF1A2235),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (val) {
        switch (val) {
          case 'select':
            setState(() {
              _isSelecting = !_isSelecting;
              if (!_isSelecting) _selectedIds.clear();
            });
          case 'expand':
            setState(() => _settings = _settings.copyWith(
                definitionsExpanded: !_settings.definitionsExpanded));
          case 'toggle_def':
            final any =
                _settings.showShortDefinition || _settings.showFullDefinition;
            setState(() => _settings = _settings.copyWith(
                showShortDefinition: !any, showFullDefinition: false));
          case 'settings':
            _showSettingsSheet();
          case 'manage_topics':
            _manageTopics(p);
          case 'review_topics':
            _reviewByTopic(p);
          case 'review_forms':
            Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const VocabularyReviewScreen()));
        }
      },
      itemBuilder: (_) => [
        _menuItem('select', Icons.checklist, 'Chọn'),
        _menuItem('expand', Icons.unfold_more, 'Mở rộng tất cả'),
        const PopupMenuDivider(height: 1),
        _menuItem(
            'toggle_def',
            _settings.showShortDefinition
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            _settings.showShortDefinition ? 'Ẩn nghĩa' : 'Hiện nghĩa'),
        const PopupMenuDivider(height: 1),
        _menuItem('manage_topics', Icons.folder_outlined, 'Quản lý chủ đề'),
        _menuItem('review_topics', Icons.school_outlined, 'Ôn theo chủ đề'),
        _menuItem('review_forms', Icons.fact_check_outlined, 'Rà soát từ vựng cục bộ'),
        _menuItem('settings', Icons.tune, 'Tùy chọn'),
      ],
    );
  }

  /// VOCAB-TOPIC-MANAGE-001 (THƯ-54) — xem trước, xác nhận rồi mới ghi qua
  /// journal bền vững; sau khi ghi thành công cho phép Hoàn tác.
  Future<void> _manageTopics(
    VocabularyProvider p, {
    String? initialSource,
    TopicOperationKind initialKind = TopicOperationKind.delete,
  }) async {
    final result = await showTopicManageSheet(
      context,
      provider: p,
      initialSource: initialSource,
      initialKind: initialKind,
    );
    if (result == null || !mounted || !result.ok) return;
    final journal = result.journal;
    final merged = (journal?.plan.kind ?? initialKind) ==
        TopicOperationKind.merge;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(merged ? 'Đã gộp chủ đề.' : 'Đã xóa nhãn chủ đề.'),
      action: journal == null
          ? null
          : SnackBarAction(
              label: context.uiText('Hoàn tác'),
              onPressed: () async {
                final undo = await p.undoTopicOperation(journal.id);
                if (undo.ok || !mounted) return;
                // Hoàn tác không thành công phải phản hồi, không im lặng.
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(switch (undo.failure) {
                    TopicMutationFailure.write =>
                      undo.rolledBack
                          ? context.uiText(
                              'Không ghi được; mọi thay đổi đã được hoàn tác.')
                          : context.uiText(
                              'Lỗi ghi chưa hoàn tác được; hãy khởi động lại ứng dụng.'),
                    _ => context.uiText(
                        'Dữ liệu đã thay đổi; hãy xem lại rồi thử lại.'),
                  }),
                ));
              },
            ),
    ));
  }

  /// VOCAB-TOPIC-REVIEW-001 — chọn chủ đề rồi mở hàng ôn SM-2. Đang lọc danh
  /// sách theo một chủ đề thì chọn sẵn chủ đề đó (vẫn phải bấm Áp dụng).
  Future<void> _reviewByTopic(VocabularyProvider p) async {
    final filter = p.filterTopic;
    final scope = await showReviewTopicPicker(
      context,
      topicCounts: p.topicWordCounts,
      initial: p.reviewTopicScope.isAll && filter != null
          ? ReviewTopicScope.of([filter])
          : p.reviewTopicScope,
    );
    if (scope == null || !mounted) return;
    p.setReviewTopicScope(scope);
    ShellNavigationRequest.openTool('review');
  }

  PopupMenuItem<String> _menuItem(String v, IconData icon, String label) =>
      PopupMenuItem(
          value: v,
          child: Row(children: [
            Icon(icon, size: 16, color: Colors.grey[400]),
            const SizedBox(width: 10),
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 13))),
          ]));

  // ═══════════════════════════════════════════════════════
  // TYPE FILTER BAR
  // ═══════════════════════════════════════════════════════
  Widget _buildTypeFilterBar(VocabularyProvider p) {
    final hasActiveFilter = p.filterType != null ||
        p.filterLearningStatus != null ||
        p.filterLanguage != null ||
        p.filterTopic != null;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0A0F1A),
          border: Border(
            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
        ),
        child: Column(
          children: [
            // ── COLLAPSED SUMMARY ROW ──
            GestureDetector(
              onTap: () => setState(() => _filterExpanded = !_filterExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                child: Row(
                  children: [
                    Icon(
                      Icons.filter_list,
                      size: 14,
                      color: hasActiveFilter
                          ? TabPalette.read.color
                          : Colors.grey[600],
                    ),
                    const SizedBox(width: 8),
                    // Active filter summary chips
                    Expanded(
                      child: hasActiveFilter
                          ? SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  if (p.filterType != null)
                                    ActiveFilterBadge(
                                      label: p.filterType!.label(context),
                                      color: p.filterType!.color,
                                      onRemove: () => p.setFilterType(null),
                                    ),
                                  if (p.filterLearningStatus != null)
                                    ActiveFilterBadge(
                                      label: _statusLabel(p.filterLearningStatus!),
                                      color: _statusColor(p.filterLearningStatus!),
                                      onRemove: () =>
                                          p.setFilterLearningStatus(null),
                                    ),
                                  if (p.filterLanguage != null)
                                    ActiveFilterBadge(
                                      label: _langLabel(p.filterLanguage!),
                                      color: const Color(0xFF42A5F5),
                                      onRemove: () => p.setFilterLanguage(null),
                                    ),
                                  if (p.filterTopic != null)
                                    ActiveFilterBadge(
                                      label: p.filterTopic!,
                                      color: TabPalette.read.color,
                                      onRemove: () => p.setFilterTopic(null),
                                    ),
                                  if (p.filterDifficulty != null)
                                    ActiveFilterBadge(
                                      label: context
                                          .uiText(p.filterDifficulty!.label),
                                      color: p.filterDifficulty!.color,
                                      onRemove: () =>
                                          p.setFilterDifficulty(null),
                                    ),
                                ],
                              ),
                            )
                          : Text(
                              'Lọc theo thực thể, trạng thái, ngôn ngữ...',
                              style: TextStyle(
                                  color: AppColors.textMuted, fontSize: 11),
                            ),
                    ),
                    const SizedBox(width: 6),
                    // Clear all button (44×36 hit area)
                    if (hasActiveFilter)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          p.setFilterType(null);
                          p.setFilterLearningStatus(null);
                          p.setFilterLanguage(null);
                          p.setFilterTopic(null);
                          p.setFilterDifficulty(null);
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: 40,
                          ),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Icon(Icons.close,
                                  size: 14, color: Colors.grey[400]),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 4),
                    // Expand toggle
                    AnimatedRotation(
                      turns: _filterExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.keyboard_arrow_down,
                          size: 16, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ),

            // ── EXPANDED FILTER ROWS ──
            if (_filterExpanded) ...[
              Divider(
                color: Colors.white.withValues(alpha: 0.04),
                height: 1,
              ),
              _buildFilterRow(
                label: 'Thực thể',
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    FilterSegmentChip(
                      label: 'Tất cả',
                      isSelected: p.filterType == null,
                      onTap: () {
                        p.setFilterType(null);
                      },
                    ),
                    const SizedBox(width: 6),
                    ...VocabularyType.values.map((type) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterSegmentChip(
                            label: type.label(context),
                            color: type.color,
                            isSelected: p.filterType == type,
                            onTap: () {
                              p.setFilterType(type);
                            },
                          ),
                        )),
                  ]),
                ),
              ),
              _buildFilterRow(
                label: 'Trạng thái',
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    FilterSegmentChip(
                      label: 'Tất cả',
                      isSelected: p.filterLearningStatus == null,
                      onTap: () {
                        p.setFilterLearningStatus(null);
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterSegmentChip(
                      label: 'Cần ôn',
                      color: AppColors.danger,
                      isSelected: p.filterLearningStatus == 'due',
                      onTap: () {
                        p.setFilterLearningStatus('due');
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterSegmentChip(
                      label: 'Đang học',
                      color: TabPalette.read.color,
                      isSelected: p.filterLearningStatus == 'learning',
                      onTap: () {
                        p.setFilterLearningStatus('learning');
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterSegmentChip(
                      label: 'Thành thạo',
                      color: AppColors.warning,
                      isSelected: p.filterLearningStatus == 'mastered',
                      onTap: () {
                        p.setFilterLearningStatus('mastered');
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterSegmentChip(
                      label: 'Điểm mù',
                      color: const Color(0xFF616161),
                      isSelected: p.filterLearningStatus == 'blindSpot',
                      onTap: () {
                        p.setFilterLearningStatus('blindSpot');
                      },
                    ),
                  ]),
                ),
              ),
              _buildFilterRow(
                label: 'Ngôn ngữ',
                child: _buildLanguageRow(p),
              ),
              _buildFilterRow(
                label: 'Chủ đề',
                child: _buildTopicRow(p),
              ),
              // TPI-LEARN-002 — độ khó dùng chung toàn hệ (cùng bảng màu
              // với tab Đọc/Tipiṭaka): lọc đúng nhóm từ đang ôn.
              _buildFilterRow(
                label: context.uiText('Độ khó'),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    FilterSegmentChip(
                      label: context.uiText('Tất cả'),
                      isSelected: p.filterDifficulty == null,
                      onTap: () {
                        p.setFilterDifficulty(null);
                      },
                    ),
                    const SizedBox(width: 6),
                    for (final level in DifficultyLevel.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterSegmentChip(
                          label: context.uiText(level.label),
                          color: level.color,
                          isSelected: p.filterDifficulty == level,
                          onTap: () {
                            p.setFilterDifficulty(level);
                          },
                        ),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }

  // ── Helper label/color converters ──
  String _statusLabel(String s) => switch (s) {
        'due' => 'Cần ôn',
        'learning' => 'Đang học',
        'mastered' => 'Thành thạo',
        'blindSpot' => 'Điểm mù',
        _ => s,
      };

  Color _statusColor(String s) => switch (s) {
        'due' => AppColors.danger,
        'learning' => TabPalette.read.color,
        'mastered' => AppColors.warning,
        'blindSpot' => const Color(0xFF616161),
        _ => Colors.grey,
      };

  String _langLabel(String lang) => switch (lang) {
        'en' => 'Anh',
        'vi' => 'Việt',
        'pali' => 'Pali',
        'my' => 'Burmese',
        _ => lang,
      };

  // ── Extract language & topic rows ──
  Widget _buildLanguageRow(VocabularyProvider p) {
    final languages = p.allLanguages.toList()..sort();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        FilterSegmentChip(
          label: 'Tất cả',
          isSelected: p.filterLanguage == null,
          onTap: () {
            p.setFilterLanguage(null);
          },
        ),
        const SizedBox(width: 6),
        for (final lang in ['en', 'vi', 'pali', 'my'])
          if (!languages.contains(lang))
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterSegmentChip(
                label: _langLabel(lang),
                isSelected: p.filterLanguage == lang,
                onTap: () {
                  p.setFilterLanguage(lang);
                },
              ),
            ),
        for (final lang in languages)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterSegmentChip(
              label: _langLabel(lang),
              isSelected: p.filterLanguage == lang,
              onTap: () {
                p.setFilterLanguage(lang);
              },
              onDelete: p.isCustomLanguage(lang)
                  ? () => p.removeCustomLanguage(lang)
                  : null,
            ),
          ),
        AddChip(onTap: () => _promptAddLanguage(p)),
      ]),
    );
  }

  Widget _buildTopicRow(VocabularyProvider p) {
    final topics = p.allTopics.toList()..sort();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        FilterSegmentChip(
          label: 'Tất cả',
          isSelected: p.filterTopic == null,
          onTap: () {
            p.setFilterTopic(null);
          },
        ),
        const SizedBox(width: 6),
        for (final topic in topics)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterSegmentChip(
              label: topic,
              isSelected: p.filterTopic == topic,
              onTap: () {
                p.setFilterTopic(topic);
              },
              // VOCAB-TOPIC-MANAGE-001: nút × đi qua xem trước + journal,
              // không còn chỉ xoá metadata để lại nhãn trên từ.
              onDelete: p.isCustomTopic(topic)
                  ? () => _manageTopics(p, initialSource: topic)
                  : null,
            ),
          ),
        AddChip(onTap: () => _promptAddTopic(p)),
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Semantics(
            button: true,
            label: context.uiText('Quản lý chủ đề'),
            child: IconButton(
              key: const Key('topic-manage-button'),
              constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget),
              icon: Icon(Icons.folder_outlined,
                  size: 18, color: Colors.grey[400]),
              tooltip: context.uiText('Quản lý chủ đề'),
              onPressed: () => _manageTopics(p),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildFilterRow({required String label, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  void _promptAddLanguage(VocabularyProvider p) {
    final textC = TextEditingController();
    showAppGlassDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.glassCard,
        title: const Text('Thêm ngôn ngữ mới', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: textC,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: context.uiText('Nhập mã/tên ngôn ngữ (VD: Pali, Sanskrit...)'),
            hintStyle: TextStyle(color: Colors.grey[600], fontSize: 12),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.textMuted!)),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF42A5F5))),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = textC.text.trim();
              if (val.isNotEmpty) {
                await p.addCustomLanguage(val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF42A5F5)),
            child: const Text('Tạo & lọc'),
          ),
        ],
      ),
    );
  }

  void _promptAddTopic(VocabularyProvider p) {
    final textC = TextEditingController();
    showAppGlassDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.glassCard,
        title: const Text('Thêm chủ đề mới', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: textC,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: context.uiText('Nhập chủ đề (VD: Phật Pháp/Kinh Đoạn, Đời Sống...)'),
            hintStyle: TextStyle(color: Colors.grey[600], fontSize: 12),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.textMuted!)),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF42A5F5))),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = textC.text.trim();
              if (val.isNotEmpty) {
                await p.addCustomTopic(val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF42A5F5)),
            child: const Text('Tạo & lọc'),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  // SUB BAR (Sort + Play All + Repeat)
  // ═══════════════════════════════════════════════════════
  Widget _buildSubBar(VocabularyProvider p, List<WordEntry> items) {
    final isPlaying = _playbackService.isPlaying;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0F1A),
        border: Border(
            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.04))),
      ),
      child: Row(
        children: [
          DropdownChip(
            icon: _sortMode.icon,
            label: _sortMode.label,
            color: _sortMode == WordListSortMode.sm2Due
                ? AppColors.danger
                : _sortMode == WordListSortMode.hardFirst
                    ? AppColors.danger
                    : TabPalette.read.color,
            onTap: () => _showSortSheet(),
          ),
          const Spacer(),
          // PLAN-043 mục 2 — cài đặt đọc từ + nghĩa (thứ tự/lần lặp/ngôn ngữ).
          IconButton(
            tooltip: context.uiText('Đọc từ + nghĩa'),
            icon: const Icon(Icons.tune_rounded,
                size: 18, color: Color(0xFF9C8FFF)),
            visualDensity: VisualDensity.compact,
            onPressed: _showReadSettings,
          ),
          ListRepeatButton(
            count: _playbackService.listRepeatCount,
            current: _playbackService.listRepeatCurrent,
            onChanged: (v) => _playbackService.setListRepeatCount(v),
          ),
          const SizedBox(width: 8),
          PlayAllButton(
            isPlaying: isPlaying,
            onTap: () => isPlaying ? _stopPlayback() : _playAll(items),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  // COMPACT LIST
  // ═══════════════════════════════════════════════════════
  Widget _buildCompactList(
      VocabularyProvider p, List<WordEntry> items, Set<String> sownWords) {
    if (items.isEmpty) return _buildEmptyState(p);

    return Column(
      children: [
        if (_isSelecting && _selectedIds.isNotEmpty) _buildSelectionBar(),
        _buildStatsStrip(p),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final entry = items[i];
              final isPlaying = _playbackService.isPlaying &&
                  _playbackService.currentWord?.id == entry.id;
              final isSelected = _selectedIds.contains(entry.id);
              final isExpanded =
                  _expandedId == entry.id || _settings.definitionsExpanded;

              return _CompactListItem(
                entry: entry,
                index: i,
                isExpanded: isExpanded,
                isPlaying: isPlaying,
                isSelected: isSelected,
                isSelecting: _isSelecting,
                settings: _settings,
                isAlreadySown:
                    sownWords.contains(entry.word.trim().toLowerCase()),
                provider: p,
                repeatCount: _getRepeatCount(entry.id),
                playingRepeat:
                    isPlaying ? _playbackService.playingRepeatCurrent : 0,
                onTap: _isSelecting
                    ? () => setState(() {
                          _selectedIds.contains(entry.id)
                              ? _selectedIds.remove(entry.id)
                              : _selectedIds.add(entry.id);
                        })
                    : () => setState(() {
                          _expandedId =
                              _expandedId == entry.id ? null : entry.id;
                        }),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  if (!_isSelecting) setState(() => _isSelecting = true);
                  setState(() => _selectedIds.add(entry.id));
                },
                onRepeatChanged: (v) =>
                    _playbackService.setRepeatCount(entry.id, v),
                onEdit: () => _showEntryEditors(entry, p),
                onSpeak: () => _speakWord(entry),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatsStrip(VocabularyProvider p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: p.progress,
                minHeight: 3,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation(TabPalette.read.color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(context.uiText('${(p.progress * 100).toInt()}%'),
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: AppTypography.captionSize,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSelectionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppSurfaceTone.elevated,
      child: Row(
        children: [
          Text(context.uiText('${_selectedIds.length} đã chọn'),
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
          const Spacer(),
          // PSRC-21 — Xoá hàng loạt (icon đỏ, dialog xác nhận).
          TextButton.icon(
            onPressed: _selectedIds.isEmpty
                ? null
                : () => _confirmBulkDelete(),
            icon: Icon(Icons.delete_outline,
                color: AppColors.danger, size: 18),
            label: Text(context.uiText('Xoá'),
                style: const TextStyle(
                    color: AppColors.danger, fontSize: 12)),
          ),
          TextButton(
            onPressed: () => setState(() {
              _selectedIds.addAll(
                  _getDisplayList(context.read<VocabularyProvider>())
                      .map((e) => e.id));
            }),
            child: Text('Tất cả',
                style: TextStyle(color: TabPalette.read.color, fontSize: 12)),
          ),
          TextButton(
            onPressed: () => setState(() {
              _isSelecting = false;
              _selectedIds.clear();
            }),
            child: const Text('Xong',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  /// PSRC-21 — Dialog xác nhận xoá hàng loạt: tiêu đề "Xoá N từ?", nội dung
  /// cảnh báo không hoàn tác, nút Huỷ / Xoá. Xoá bằng cùng hành vi xoá từng
  /// từ hiện tại (`VocabularyProvider.removeWord` — chỉ xoá khỏi danh sách,
  /// không đụng SRS/Learn-by-Heart).
  Future<void> _confirmBulkDelete() async {
    final count = _selectedIds.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${context.uiText('Xoá')} $count ${context.uiText('từ')}?'),
        content: Text(context.uiText('Hành động này không thể hoàn tác.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.uiText('Huỷ')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.danger,
            ),
            child: Text(context.uiText('Xoá')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<VocabularyProvider>();
    // Copy ids trước khi xoá (removeWord notify mỗi lần — vẫn đúng hành vi).
    final ids = _selectedIds.toList();
    for (final id in ids) {
      provider.removeWord(id);
    }
    setState(() {
      _selectedIds.clear();
      _isSelecting = false;
    });
  }

  Widget _buildEmptyState(VocabularyProvider p) {
    final isSearching = p.searchQuery.isNotEmpty;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isSearching ? Icons.search_off : Icons.library_books_outlined,
              size: 52, color: AppColors.textMuted),
          const SizedBox(height: 16),
          Text(
              context.uiText(isSearching
                  ? 'Không tìm thấy "${p.searchQuery}"'
                  : 'Chưa có từ vựng'),
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(
              isSearching
                  ? 'Bạn có muốn lưu từ này vào danh sách?'
                  : 'Bôi đen từ khi đọc hoặc thêm thủ công',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          if (isSearching) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _addAndSaveNow(p, p.searchQuery),
              icon: const Icon(Icons.add),
              label: const Text('Lưu ngay từ này'),
              style: ElevatedButton.styleFrom(
                backgroundColor: TabPalette.read.color,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _addAndSaveNow(VocabularyProvider p, String text) {
    final ui = context;
    VocabContext? vocabContext;
    try {
      final textProvider = ui.read<TextProvider>();
      if (textProvider.currentDocument != null &&
          textProvider.currentLineIndex >= 0) {
        final line = textProvider.lines[textProvider.currentLineIndex].content;
        vocabContext = VocabContext.fromStory(
          storyTitle: textProvider.currentDocument!.title,
          lineIndex: textProvider.currentLineIndex,
          surroundingText: line,
          sourceRef: textProvider.contextSourceRefForLine(textProvider.currentLineIndex),
          sourceRefType: textProvider.currentContextSourceRefType,
        );
      }
    } catch (_) {}

    final entry = p.addWithAutoClassify(
      text: text,
      context: vocabContext,
    );

    // IMG-WEB-001: nếu bật "Tự gán ảnh đầu tiên" trong Cài đặt ảnh thì gán luôn
    // (không mở sheet); tắt thì để người dùng tự chạm "Thêm hình"/mở sheet chọn.
    // Không await — việc lưu từ không chờ mạng, và hàm tự im lặng bỏ qua khi lỗi.
    autoAssignVocabImage(
      provider: p,
      wordId: entry.id,
      word: entry.word,
      meaning: entry.meaning,
      currentImageUrl: entry.imageUrl,
    );

    HapticFeedback.mediumImpact();
    // Clear search after saving
    setState(() {
      _showSearch = false;
      _searchCtrl.clear();
      p.clearSearch();
    });

    final typeLabel = entry.vocabType == VocabularyType.word
        ? 'Từ'
        : entry.vocabType == VocabularyType.phrase
            ? 'Cụm từ'
            : 'Câu';

    ScaffoldMessenger.of(ui).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                ui.uiText(
                  'Đã lưu ${ui.uiText(typeLabel)}: $text',
                ),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            // IMG-WEB-001: "thêm từ" nhanh cũng gán được hình ngay. `SnackBar`
            // CHỈ có một `action:` (không có `actions:` số nhiều — dùng thử là
            // `flutter analyze` báo "named parameter isn't defined", đỏ CI),
            // nên "Thêm hình" nằm trong content, còn `action:` giữ vai trò SỬA.
            TextButton(
              onPressed: () => attachVocabImage(
                ui,
                wordId: entry.id,
                word: entry.word,
                meaning: entry.meaning,
                currentImageUrl: entry.imageUrl,
              ),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                ui.uiText('Thêm hình'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: ui.uiText('SỬA'),
          textColor: Colors.white,
          onPressed: () => _showEditSheet(entry, p),
        ),
      ),
    );
  }

  Future<void> _speakWord(WordEntry entry) async {
    await _playbackService.playSingle(entry);
  }

  void _showAddMenu(VocabularyProvider provider) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                    color: AppColors.textMuted,
                    borderRadius: BorderRadius.circular(2)),
              ),
              _addMenuItem(
                icon: Icons.add_circle_outline,
                title: 'Thêm thủ công',
                subtitle: 'Nhập từ vựng, nghĩa và ví dụ bằng tay',
                color: TabPalette.read.color,
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddSheet(provider);
                },
              ),
              const SizedBox(height: 12),
              _addMenuItem(
                icon: Icons.download_outlined,
                title: 'Nhập hàng loạt',
                subtitle: 'Import từ Clipboard, Text Provider hoặc File',
                color: AppColors.success,
                onTap: () {
                  Navigator.pop(ctx);
                  WordImportSheet.show(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════
  // PLAY BAR – now uses persistent service
  // ═══════════════════════════════════════════════════════
  Widget _buildPlayBar(List<WordEntry> items) {
    final isPlaying = _playbackService.isPlaying;
    if (!isPlaying && !(_isSelecting && _selectedIds.isNotEmpty))
      return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: isPlaying ? _buildPlayingBar(items) : _buildSelectingPlayBar(items),
    );
  }

  Widget _buildPlayingBar(List<WordEntry> items) {
    final current = _playbackService.currentWord;
    final listInfo = _playbackService.listRepeatCount == 0
        ? context.uiText('Vòng ${_playbackService.listRepeatCurrent}/∞')
        : _playbackService.listRepeatCount > 1
            ? context.uiText(
                'Vòng ${_playbackService.listRepeatCurrent}/${_playbackService.listRepeatCount}')
            : '';
    return Row(
      children: [
        Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: TabPalette.read.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.volume_up,
                color: Color(0xFF9C8FFF), size: 18)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
              Text(current?.word ?? '...',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              Text(
                  '${_playbackService.playingIndex + 1}/${items.length}'
                  '${_playbackService.playingRepeatCurrent > 1 ? context.uiText(' · lần ${_playbackService.playingRepeatCurrent}') : ''}'
                  '${listInfo.isNotEmpty ? '  $listInfo' : ''}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 11)),
            ])),
        GestureDetector(
          onTap: _stopPlayback,
          child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.stop, color: Colors.red, size: 18)),
        ),
      ],
    );
  }

  Widget _buildSelectingPlayBar(List<WordEntry> items) {
    return Row(
      children: [
        Text(context.uiText('${_selectedIds.length} đã chọn'),
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13)),
        const Spacer(),
        GestureDetector(
          onTap: () {
            final selected =
                items.where((e) => _selectedIds.contains(e.id)).toList();
            if (selected.isNotEmpty) _playAll(selected);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [TabPalette.read.color, TabPalette.read.color]),
                borderRadius: BorderRadius.circular(10)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.play_arrow, color: Colors.white, size: 16),
              SizedBox(width: 4),
              Text('Phát',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ]),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════
  // TTS PLAYBACK – delegated to persistent service
  // ═══════════════════════════════════════════════════════

  Future<void> _playAll(List<WordEntry> items) async {
    if (_playbackService.isPlaying) {
      await _stopPlayback();
      return;
    }
    if (items.isEmpty) return;
    await _playbackService.playAll(
      items,
      listRepeatCount: _playbackService.listRepeatCount,
    );
  }

  Future<void> _stopPlayback() async {
    await _playbackService.stopPlayback();
  }

  Future<void> _showReadSettings() async {
    await _playbackService.ensureReadSettingsLoaded();
    if (!mounted) return;
    final next = await WordlistReadSettingsSheet.show(
      context,
      _playbackService.readSettings,
    );
    if (next != null) {
      await _playbackService.updateReadSettings(next);
    }
  }

  // ═══════════════════════════════════════════════════════
  // SHEETS & DIALOGS
  // ═══════════════════════════════════════════════════════

  void _showSmartGroupsSheet(VocabularyProvider p) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        top: false,
        child: SmartGroupsSheet(provider: p),
      ),
    );
  }

  void _showSortSheet() {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        top: false,
        child: SortSheet(
          current: _sortMode,
          onSelected: (mode) {
            setState(() => _sortMode = mode);
            Navigator.pop(ctx);
          },
        ),
      ),
    );
  }

  void _showSettingsSheet() {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        top: false,
        child: SettingsSheet(
          settings: _settings,
          onChanged: (s) => setState(() => _settings = s),
        ),
      ),
    );
  }

  void _showAddSheet(VocabularyProvider p) {
    final textCtrl = TextEditingController();
    final meaningCtrl = TextEditingController();
    final topicCtrl = TextEditingController();
    VocabularyType? detectedType;
    String selectedLang = 'en';
    String? selectedImagePath;

    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: StatefulBuilder(
        builder: (_, setS) {
          final pad = MediaQuery.of(sheetCtx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + pad),
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.add_circle,
                          color: Color(0xFF42A5F5), size: 20),
                      const SizedBox(width: 10),
                      const Text('Thêm từ vựng',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const Spacer(),
                      if (detectedType != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: detectedType!.bgColor,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(detectedType!.label(context),
                              style: TextStyle(
                                  color: detectedType!.color,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    TextField(
                      controller: textCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDeco('Từ / Cụm từ / Câu / Đoạn *',
                          'VD: breakthrough or Pali text', const Color(0xFF42A5F5)),
                      onChanged: (t) => setS(() => detectedType =
                          t.trim().isEmpty ? null : VocabClassifier.classify(t)),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                        controller: meaningCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: _inputDeco('Nghĩa *', 'VD: bước đột phá',
                            AppColors.warning)),
                    const SizedBox(height: 10),
                    TextField(
                        controller: topicCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: _inputDeco('Chủ đề / Thư mục', 'VD: Phật Pháp hoặc Phật Pháp/Đời Sống',
                            TabPalette.read.color)),
                    const SizedBox(height: 12),
                    Center(
                      child: VocabImagePicker(
                        word: textCtrl.text,
                        meaning: meaningCtrl.text,
                        currentImageUrl: selectedImagePath,
                        onImageChanged: (path) => setS(() => selectedImagePath = path),
                        size: 120,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Ngôn ngữ', style: TextStyle(color: Colors.grey, fontSize: 11)),
                    const SizedBox(height: 4),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final lang in ['en', 'vi', 'pali', 'my'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  lang == 'en' ? 'Tiếng Anh' : lang == 'vi' ? 'Tiếng Việt' : lang == 'pali' ? 'Pali' : 'Burmese',
                                  style: TextStyle(color: selectedLang == lang ? Colors.white : Colors.grey, fontSize: 11),
                                ),
                                selected: selectedLang == lang,
                                selectedColor: const Color(0xFF42A5F5),
                                backgroundColor: Colors.white.withValues(alpha: 0.05),
                                onSelected: (val) {
                                  if (val) setS(() => selectedLang = lang);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            final text = textCtrl.text.trim(),
                                meaning = meaningCtrl.text.trim();
                            if (text.isEmpty || meaning.isEmpty) return;
                            final entry = p.addWithAutoClassify(
                              text: text,
                              meaning: meaning,
                              language: selectedLang,
                              topic: topicCtrl.text.trim().isEmpty ? null : topicCtrl.text.trim(),
                            );
                            if (selectedImagePath != null && selectedImagePath!.isNotEmpty) {
                              p.updateImageUrl(entry.id, selectedImagePath);
                            }
                            Navigator.pop(sheetCtx);
                            if (entry.vocabType != VocabularyType.word) {
                              _showDecomposeDialog(entry, p);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF42A5F5),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          child: const Text('Lưu',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        )),
                  ]),
            ),
          );
        },
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String label, String hint, Color color) =>
      InputDecoration(
        labelText: context.uiText(label),
        hintText: context.uiText(hint),
        hintStyle: TextStyle(color: Colors.grey[600], fontSize: 12),
        labelStyle: TextStyle(color: color, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: color, width: 1.5)),
      );

  void _showDecomposeDialog(WordEntry parent, VocabularyProvider p) {
    final result = p.autoDecompose(parent.word, parent.vocabType);
    if (result.isEmpty) return;
    final selWords = <String>{};
    final selPhrases = <String>{};

    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        top: false,
        child: StatefulBuilder(
        builder: (_, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.auto_awesome, color: AppColors.warning, size: 20),
                  SizedBox(width: 10),
                  Text('Gợi ý tách thành phần',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold)),
                ]),
                const SizedBox(height: 6),
                Text(context.uiText('Chọn từ/cụm muốn lưu riêng từ "${parent.word}"'),
                    style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                const SizedBox(height: 16),
                if (result.words.isNotEmpty) ...[
                  Text('Từ đơn:',
                      style: TextStyle(
                          color: VocabularyType.word.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: result.words.map((w) {
                        final sel = selWords.contains(w);
                        final exists = p.hasWord(w);
                        return DecomposeChip(
                            word: w,
                            selected: sel,
                            exists: exists,
                            color: VocabularyType.word.color,
                            onTap: exists
                                ? null
                                : () => setS(() {
                                      sel
                                          ? selWords.remove(w)
                                          : selWords.add(w);
                                    }));
                      }).toList()),
                  const SizedBox(height: 12),
                ],
                if (result.phrases.isNotEmpty) ...[
                  Text('Cụm từ:',
                      style: TextStyle(
                          color: VocabularyType.phrase.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: result.phrases.take(8).map((ph) {
                        final sel = selPhrases.contains(ph);
                        final exists = p.hasWord(ph);
                        return DecomposeChip(
                            word: ph,
                            selected: sel,
                            exists: exists,
                            color: VocabularyType.phrase.color,
                            onTap: exists
                                ? null
                                : () => setS(() {
                                      sel
                                          ? selPhrases.remove(ph)
                                          : selPhrases.add(ph);
                                    }));
                      }).toList()),
                  const SizedBox(height: 16),
                ],
                Row(children: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text('Bỏ qua',
                          style: TextStyle(color: Colors.grey[500]))),
                  const Spacer(),
                  if (selWords.isNotEmpty || selPhrases.isNotEmpty)
                    ElevatedButton(
                      onPressed: () {
                        p.saveDecomposeResults(
                            parentId: parent.id,
                            selectedWords: selWords.toList(),
                            selectedPhrases: selPhrases.toList(),
                            meanings: {});
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(
                                context.uiText('✅ Đã tạo ${selWords.length + selPhrases.length} entry con')),
                            backgroundColor: AppColors.success,
                            behavior: SnackBarBehavior.floating));
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: TabPalette.read.color),
                      child: Text(
                          context.uiText('Lưu ${selWords.length + selPhrases.length} mục')),
                    ),
                ]),
              ]),
        ),
        ),
      ),
    );
  }

  Future<void> _showEntryEditors(WordEntry entry, VocabularyProvider provider) async {
    final advanced = await showAppGlassModalSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(top: false, child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: const Text('Sửa chi tiết'),
            onTap: () => Navigator.pop(sheetContext, false)),
          ListTile(title: const Text('Kiểm tra nghĩa và từ loại'),
            onTap: () => Navigator.pop(sheetContext, true)),
        ],
      )),
    );
    if (!mounted || advanced == null) return;
    if (advanced) {
      await VocabEntryEditSheet.show(context, entry);
    } else {
      _showEditSheet(entry, provider);
    }
  }

  void _showEditSheet(WordEntry entry, VocabularyProvider p) {
    final wordC = TextEditingController(text: entry.word);
    final meanC = TextEditingController(text: entry.meaning);
    final ipaC = TextEditingController(text: entry.phonetic ?? '');
    final noteC = TextEditingController(text: entry.personalNotes ?? '');
    final topicC = TextEditingController(text: entry.topic ?? '');
    // READ-630-02: multi-topic / multi-language — thêm/bớt tag,
    // từ + ngữ cảnh giữ nguyên (xóa tag chỉ "mất 1 tab").
    final Set<String> extraTopics = entry.topics.skip(1).toSet();
    final Set<String> selectedLangs = entry.languages.toSet();
    final Set<String> baseLangs = {'en', 'vi', 'pali', 'my'};
    final Set<String> allLangOptions = {...baseLangs, ...p.allLanguages};
    final Set<String> allTopicOptions = p.allTopics;
    VocabularyType selectedType = entry.vocabType;
    String? selectedImagePath = entry.imageUrl;
    // VOCAB-MEDIA-003 (ADR-0013) — ảnh thứ hai (slot 2) của màn sửa từ.
    String? selectedImagePath2 = entry.imageUrl2;

    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: StatefulBuilder(
          builder: (context, setS) {
            final pad = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + pad),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.edit, color: Color(0xFF42A5F5), size: 20),
                      const SizedBox(width: 10),
                      const Text('Sửa chi tiết',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const Spacer(),
                      IconButton(
                          icon: Icon(Icons.delete_outline,
                              color: AppColors.danger, size: 20),
                          onPressed: () {
                            p.removeWord(entry.id);
                            Navigator.pop(ctx);
                          }),
                    ]),
                    const SizedBox(height: 16),
                    _editField(wordC, 'Từ / Cụm từ / Câu / Đoạn', Icons.text_fields),
                    const SizedBox(height: 10),
                    _editField(meanC, 'Nghĩa', Icons.translate),
                    const SizedBox(height: 10),
                    _editField(ipaC, 'Phiên âm / IPA', Icons.record_voice_over_outlined),
                    const SizedBox(height: 10),
                    _editField(noteC, 'Ghi chú', Icons.note_alt_outlined, maxLines: 2),
                    const SizedBox(height: 10),
                    _editField(topicC, 'Chủ đề chính / Thư mục', Icons.folder_outlined),
                    const SizedBox(height: 12),
                    // VOCAB-MEDIA-003 (ADR-0013) — ô minh họa 2 khung (ảnh
                    // chính + ảnh phụ), menu mỗi khung: Đổi/Xoá/Đặt làm chính.
                    Center(
                      child: VocabMediaSlotsEditor(
                        word: wordC.text,
                        meaning: meanC.text,
                        primaryUrl: selectedImagePath,
                        secondaryUrl: selectedImagePath2,
                        onChanged: (a, b) => setS(() {
                          selectedImagePath = a;
                          selectedImagePath2 = b;
                        }),
                        size: 110,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in List<String>.of(extraTopics))
                          ActionChip(
                            avatar: const Icon(Icons.close, size: 12),
                            label: Text(t,
                                style: const TextStyle(
                                    color: AppColors.warning, fontSize: 11)),
                            backgroundColor:
                                AppColors.warning.withValues(alpha: 0.14),
                            side: BorderSide(
                                color: AppColors.warning.withValues(alpha: 0.35)),
                            onPressed: () =>
                                setS(() => extraTopics.remove(t)),
                          ),
                        for (final t in allTopicOptions
                            .where((t) =>
                                t.trim().isNotEmpty &&
                                t != topicC.text.trim() &&
                                !extraTopics.contains(t))
                            .toList()
                              ..sort())
                          ChoiceChip(
                            label: Text(context.uiText('+ $t'),
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 11)),
                            selected: false,
                            backgroundColor: Colors.white.withValues(alpha: 0.04),
                            side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.1)),
                            onSelected: (_) => setS(() => extraTopics.add(t)),
                          ),
                      ],
                    ),

                    const SizedBox(height: 12),
                    const Text('Phân loại Thực thể', style: TextStyle(color: Colors.grey, fontSize: 11)),
                    const SizedBox(height: 4),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final type in VocabularyType.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  type.label(context),
                                  style: TextStyle(color: selectedType == type ? Colors.white : Colors.grey, fontSize: 11),
                                ),
                                selected: selectedType == type,
                                selectedColor: type.color,
                                backgroundColor: Colors.white.withValues(alpha: 0.05),
                                onSelected: (val) {
                                  if (val) setS(() => selectedType = type);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Text('Ngôn ngữ (chọn 1–n — đầu danh sách = chính)', style: TextStyle(color: Colors.grey, fontSize: 11)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final lang in List<String>.of(allLangOptions)..sort())
                          ChoiceChip(
                            label: Text(
                              context.uiText('${lang == 'en' ? 'Tiếng Anh' : lang == 'vi' ? 'Tiếng Việt' : lang == 'pali' ? 'Pali' : lang == 'my' ? 'Burmese' : lang}${selectedLangs.contains(lang) ? ' ✓' : ''}'),
                              style: TextStyle(color: selectedLangs.contains(lang) ? Colors.white : Colors.grey, fontSize: 11),
                            ),
                            selected: selectedLangs.contains(lang),
                            selectedColor: const Color(0xFF42A5F5),
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            onSelected: (val) {
                              setS(() {
                                if (val) {
                                  selectedLangs.add(lang);
                                } else if (selectedLangs.length > 1) {
                                  selectedLangs.remove(lang);
                                }
                              });
                            },
                          ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            p.updateWord(
                              entry.id,
                              word: wordC.text.trim(),
                              meaning: meanC.text.trim(),
                              phonetic: ipaC.text.trim(),
                              topics: [
                                if (topicC.text.trim().isNotEmpty)
                                  topicC.text.trim(),
                                ...extraTopics,
                              ],
                              languages: selectedLangs.toList(),
                              vocabType: selectedType,
                            );
                            // VOCAB-MEDIA-003: ghi cả 2 slot (updateMediaSlots
                            // tự giữ quy tắc promote khi xoá ảnh chính).
                            p.updateMediaSlots(
                                entry.id, selectedImagePath, selectedImagePath2);
                            if (noteC.text.trim().isNotEmpty) {
                              p.updateNotes(entry.id, noteC.text.trim());
                            }
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF42A5F5),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          child: const Text('Lưu',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        )),
                  ],
                ),
              ),
            );
          },
          ),
        );
      },
    );
  }

  Widget _editField(TextEditingController c, String label, IconData icon,
          {int maxLines = 1}) =>
      TextField(
        controller: c,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
            labelText: context.uiText(label),
            labelStyle: TextStyle(color: Colors.grey[400], fontSize: 12),
            prefixIcon: Icon(icon, color: Colors.grey[500], size: 16),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none)),
      );
}

// ══════════════════════════════════════════════════════════
// COMPACT LIST ITEM
// ══════════════════════════════════════════════════════════
class _CompactListItem extends StatelessWidget {
  final WordEntry entry;
  final int index;
  final bool isExpanded, isPlaying, isSelected, isSelecting;
  final bool isAlreadySown;
  final WordListSettings settings;
  final VocabularyProvider provider;
  final int repeatCount, playingRepeat;
  final VoidCallback onTap, onLongPress, onEdit, onSpeak;
  final ValueChanged<int> onRepeatChanged;

  const _CompactListItem({
    required this.entry,
    required this.index,
    required this.isExpanded,
    required this.isPlaying,
    required this.isSelected,
    required this.isAlreadySown,
    required this.isSelecting,
    required this.settings,
    required this.provider,
    required this.repeatCount,
    required this.playingRepeat,
    required this.onTap,
    required this.onLongPress,
    required this.onRepeatChanged,
    required this.onEdit,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    final typeColor = entry.vocabType.color;
    final isDue = entry.isDue;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: isPlaying
              ? TabPalette.read.color.withValues(alpha: 0.12)
              : isSelected
                  ? TabPalette.read.color.withValues(alpha: 0.10)
                  : isExpanded
                      ? const Color(0xFF111827)
                      : isDue
                          ? AppColors.danger.withValues(alpha: 0.04)
                          : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isPlaying
                ? TabPalette.read.color.withValues(alpha: 0.4)
                : isSelected
                    ? TabPalette.read.color.withValues(alpha: 0.35)
                    : isExpanded
                        ? typeColor.withValues(alpha: 0.3)
                        : isDue
                            ? AppColors.danger.withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.06),
            width: isPlaying ? 1.5 : 1,
          ),
        ),
        child: Column(children: [
          // ── Collapsed Row ──
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            child: Row(children: [
              // Selection checkbox or type badge
              if (isSelecting)
                Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                            color: isSelected
                                ? TabPalette.read.color
                                : Colors.transparent,
                            border: Border.all(
                                color: isSelected
                                    ? TabPalette.read.color
                                    : Colors.grey),
                            borderRadius: BorderRadius.circular(6)),
                        child: isSelected
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 13)
                            : null))
              else ...[
                if (entry.isUnborn)
                  _buildUnbornIndicator()
                else ...[
                  Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6)),
                      alignment: Alignment.center,
                      child: Text(entry.vocabType.badge,
                          style: TextStyle(
                              color: typeColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800))),
                  // TPI-LEARN-002 — chấm độ khó dùng chung: cùng màu với
                  // chip tô ở tab Đọc / kinh Tipiṭaka (null = chưa chấm).
                  if (entry.userDifficulty != null) ...[
                    const SizedBox(width: 6),
                    Semantics(
                      label: context.uiText(entry.userDifficulty!.label),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: entry.userDifficulty!.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 10),
                ],
              ],

              // Word + meaning
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      // Image thumbnail (if available)
                      if (entry.imageUrl != null && entry.imageUrl!.isNotEmpty) ...[
                        VocabImageThumbnail(
                          imageUrl: entry.imageUrl,
                          size: 36,
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (settings.showWord)
                        Flexible(
                            child: Text(entry.word,
                                style: TextStyle(
                                    color: isPlaying
                                        ? const Color(0xFF9C8FFF)
                                        : Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)),
                      if (settings.showPhonetic && entry.phonetic != null) ...[
                        const SizedBox(width: 6),
                        Text(entry.phonetic!,
                            style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: AppTypography.captionSize,
                                fontStyle: FontStyle.italic)),
                      ],
                    ]),
                    if (settings.showShortDefinition)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(children: [
                          Expanded(
                              child: Text(entry.meaning,
                                  style: TextStyle(
                                      color: Colors.grey[400], fontSize: 12),
                                  maxLines: isExpanded ? null : 1,
                                  overflow: isExpanded
                                      ? null
                                      : TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          SizedBox(
                              width: 40,
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                      value: entry.mastery,
                                      minHeight: 3,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.06),
                                      valueColor: AlwaysStoppedAnimation(entry
                                          .zone.color
                                          .withValues(alpha: 0.7))))),
                          const SizedBox(width: 4),
                          Text(context.uiText('${(entry.mastery * 100).toInt()}%'),
                              style: TextStyle(
                                  color: Colors.grey[500],
                                  fontSize: AppTypography.captionSize)),
                        ]),
                      ),
                  ])),

              // Encounter badge
              if (entry.encounterCount > 1)
                Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.push_pin_rounded,
                          size: 11,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${entry.encounterCount}',
                          style: const TextStyle(
                            fontSize: AppTypography.captionSize,
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )),

              // Per-word repeat
              PerWordRepeatBtn(
                  count: repeatCount,
                  isPlaying: isPlaying,
                  currentRepeat: playingRepeat,
                  onChanged: onRepeatChanged),
              const SizedBox(width: 2),

              // Seed Button (Gieo mầm vườn nhớ) - Sau icon lặp từ và trước YouGlish
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  final memoryController = context.read<MemoryController>();
                  if (isAlreadySown) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            context.uiText('🌱 "${entry.word}" đã được gieo trong vườn nhớ rồi!')),
                        backgroundColor: AppColors.success,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  } else {
                    final success = memoryController.addWord(
                      word: entry.word,
                      meaning: entry.meaning.isNotEmpty
                          ? entry.meaning
                          : 'Chưa có nghĩa',
                      phonetic: entry.phonetic,
                      example: entry.example,
                    );
                    if (success) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              context.uiText('🌱 Đã gieo mầm "${entry.word}" vào vườn trí nhớ!')),
                          backgroundColor: AppColors.success,
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isAlreadySown
                        ? AppColors.success.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: isAlreadySown
                          ? AppColors.success.withValues(alpha: 0.4)
                          : Colors.transparent,
                    ),
                  ),
                  child: Icon(
                    isAlreadySown ? Icons.spa : Icons.spa_outlined,
                    size: 13,
                    color: isAlreadySown
                        ? AppColors.success
                        : Colors.grey[500],
                  ),
                ),
              ),
              const SizedBox(width: 2),

              // YouGlish
              GestureDetector(
                onTap: () => YouGlishMiniSheet.show(context, entry.word),
                child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                        color: Color(0xFF00BCD4).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7)),
                    child: const Icon(Icons.record_voice_over,
                        size: 13, color: Color(0xFF00BCD4))),
              ),
              const SizedBox(width: 2),

              // TTS
              GestureDetector(
                onTap: onSpeak,
                child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                        color: isPlaying
                            ? TabPalette.read.color.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(7)),
                    child: Icon(Icons.volume_up_outlined,
                        size: 13,
                        color: isPlaying
                            ? const Color(0xFF9C8FFF)
                            : Colors.grey[500])),
              ),

              // Expand indicator
              Icon(isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 16, color: AppColors.textMuted),
            ]),
          ),

          // ── Expanded Detail ──
          if (isExpanded) _buildExpanded(context),
        ]),
      ),
    );
  }

  Widget _buildUnbornIndicator() {
    return Container(
      width: 24,
      height: 24,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(Icons.star, color: AppColors.warning, size: 14),
    )
        .animate(onPlay: (controller) => controller.repeat())
        .scale(
            duration: 1000.ms,
            begin: const Offset(0.8, 0.8),
            end: const Offset(1.1, 1.1),
            curve: Curves.easeInOut)
        .then()
        .scale(
            duration: 1000.ms,
            begin: const Offset(1.1, 1.1),
            end: const Offset(0.8, 0.8),
            curve: Curves.easeInOut);
  }

  Widget _buildExpanded(BuildContext ctx) {
    final children = provider.getChildren(entry.id);
    final parents = provider.getParents(entry.id);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Divider(color: Colors.white.withValues(alpha: 0.06), height: 4),
        const SizedBox(height: 8),

        // Contexts
        if (entry.contexts.isNotEmpty) ...[
          SectionHeader(
              icon: Icons.menu_book,
              label: 'Ngữ cảnh (${entry.contexts.length})'),
          const SizedBox(height: 6),
          ...entry.contexts.take(3).map((c) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06))),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.surroundingText.isNotEmpty)
                        Text('"${c.surroundingText}"',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.grey[300],
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                height: 1.4)),
                      if (c.sourceName != null) ...[
                        const SizedBox(height: 4),
                        Text(
                            '${c.sourceIcon} ${c.composeDisplaySource(
                              c.hasGeneratedPositionLabel &&
                                      c.pageOrPosition != null
                                  ? ctx.uiText(c.pageOrPosition!)
                                  : c.pageOrPosition,
                            )}',
                            style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: AppTypography.captionSize))
                      ],
                    ]),
              )),
          const SizedBox(height: 8),
        ],

        if (entry.tipitakaAnchors.isNotEmpty) ...[
          SectionHeader(
            icon: Icons.auto_stories_outlined,
            label: 'Tipiṭaka (${entry.tipitakaAnchors.length})',
          ),
          const SizedBox(height: 6),
          ...entry.tipitakaAnchors.take(3).map(
                (anchor) => Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${anchor.bookCode} · ${anchor.reference}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.grey[300], fontSize: 11),
                      ),
                    ),
                    TipitakaSourceLink(anchor: anchor, compact: true),
                  ],
                ),
              ),
          const SizedBox(height: 8),
        ],

        // Relationships
        if (parents.isNotEmpty || children.isNotEmpty) ...[
          const SectionHeader(icon: Icons.link, label: 'Liên kết'),
          const SizedBox(height: 6),
          if (parents.isNotEmpty) ...[
            Text('Xuất hiện trong:',
                style: TextStyle(color: Colors.grey[500], fontSize: 11)),
            const SizedBox(height: 4),
            Wrap(
                spacing: 6,
                runSpacing: 4,
                children: parents
                    .map((p) => RelatedChip(entry: p, prefix: '▲'))
                    .toList()),
          ],
          if (children.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Chứa:',
                style: TextStyle(color: Colors.grey[500], fontSize: 11)),
            const SizedBox(height: 4),
            Wrap(
                spacing: 6,
                runSpacing: 4,
                children: children
                    .map((c) => RelatedChip(entry: c, prefix: '▼'))
                    .toList()),
          ],
          const SizedBox(height: 8),
        ],

        // VOCAB-MEDIA-003 (ADR-0013) — ô minh họa 2 khung (ảnh chính + ảnh
        // phụ); khung trống có nút "+", mỗi khung có menu Đổi/Xoá/Đặt làm ảnh
        // chính. Danh sách (thu nhỏ) vẫn chỉ hiện 1 thumbnail ảnh chính.
        const SectionHeader(icon: Icons.image_outlined, label: 'Hình ảnh ghi nhớ'),
        const SizedBox(height: 6),
        Center(
          child: VocabMediaSlotsEditor(
            wordId: entry.id,
            word: entry.word,
            meaning: entry.meaning,
            primaryUrl: entry.imageUrl,
            secondaryUrl: entry.imageUrl2,
            size: 120,
          ),
        ),
        const SizedBox(height: 8),

        // Notes
        if (entry.personalNotes != null && entry.personalNotes!.isNotEmpty) ...[
          const SectionHeader(icon: Icons.note_alt_outlined, label: 'Ghi chú'),
          const SizedBox(height: 4),
          Text(entry.personalNotes!,
              style: TextStyle(
                  color: Colors.grey[400], fontSize: 12, height: 1.5)),
          const SizedBox(height: 8),
        ],

        // SM-2 Skills
        const SectionHeader(icon: Icons.bar_chart, label: 'Ôn tập'),
        const SizedBox(height: 6),
        Row(children: [
          SkillBar(
              label: 'Hiểu',
              value: entry.understand,
              color: const Color(0xFF42A5F5)),
          const SizedBox(width: 8),
          SkillBar(
              label: 'Nghe',
              value: entry.listen,
              color: const Color(0xFF66BB6A)),
          const SizedBox(width: 8),
          SkillBar(
              label: 'Đọc', value: entry.read, color: AppColors.danger),
        ]),
        if (entry.nextReview != null) ...[
          const SizedBox(height: 4),
          Text(
              ctx.uiText(entry.isDue
                  ? '⏰ Cần ôn tập!'
                  : '📅 Lần tới: ${entry.daysUntilDue} ngày nữa'),
              style: TextStyle(
                  color:
                      entry.isDue ? AppColors.danger : Colors.grey[600],
                  fontSize: 11)),
        ],

        // Actions
        const SizedBox(height: 10),
        Row(children: [
          ActionBtn(
              icon: Icons.edit_outlined,
              label: 'Sửa',
              color: const Color(0xFF42A5F5),
              onTap: onEdit),
          const SizedBox(width: 8),
          ActionBtn(
            icon: Icons.play_arrow,
            label: 'Ôn',
            color: AppColors.success,
            onTap: () => _navigateToReview(ctx, entry),
          ),
          const Spacer(),
          ActionBtn(
              icon: Icons.delete_outline,
              label: 'Xóa',
              color: AppColors.danger,
              onTap: () => provider.removeWord(entry.id)),
        ]),
      ]),
    );
  }

  void _navigateToReview(BuildContext ctx, WordEntry word) {
    // Filter provider để chỉ hiện word này trước
    // Sau đó navigate đến ReviewTab
    Navigator.of(ctx).push(
      MaterialPageRoute(
        builder: (_) => SingleWordReviewScreen(word: word),
      ),
    );
  }
}

