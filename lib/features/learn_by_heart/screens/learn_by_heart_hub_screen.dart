// lib/features/learn_by_heart/screens/learn_by_heart_hub_screen.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../controllers/learn_by_heart_provider.dart';
import '../i18n/learn_by_heart_l10n.dart';
import '../models/learn_by_heart_item.dart';
import '../models/recitation_category.dart';
import '../models/review_state.dart';
import '../services/learn_by_heart_sync_service.dart';
import '../../tipitaka/widgets/tipitaka_source_link.dart';
import 'active_recall_screen.dart';
import 'assessment_screen.dart';
import 'chunking_flow_screen.dart';
import 'item_editor_dialog.dart';
import 'new_learning_screen.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../widgets/sync_account_notice.dart';

class LearnByHeartHubScreen extends StatefulWidget {
  final bool embedded;

  const LearnByHeartHubScreen({
    super.key,
    this.embedded = false,
  });

  @override
  State<LearnByHeartHubScreen> createState() => _LearnByHeartHubScreenState();
}

class _LearnByHeartHubScreenState extends State<LearnByHeartHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LearnByHeartProvider>().loadData();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openItemEditor([LearnByHeartItem? item]) async {
    final result = await showDialog<LearnByHeartItem>(
      context: context,
      builder: (_) => ItemEditorDialog(initialItem: item),
    );
    if (result != null && mounted) {
      context.read<LearnByHeartProvider>().saveItem(result);
    }
  }

  void _startDailyReviewSession(LearnByHeartProvider provider) {
    final due = provider.dueItems;
    if (due.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tuyệt vời! Bạn đã hoàn thành toàn bộ bài ôn tập hôm nay.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveRecallScreen(item: due.first),
      ),
    );
  }

  // ==================== ĐỒNG BỘ ĐA THIẾT BỊ (LHB-006) ====================

  Widget _buildSyncButton(LearnByHeartL10n l10n) {
    return Consumer<LearnByHeartProvider>(
      builder: (context, provider, _) {
        if (!provider.isSyncEnabled) {
          return IconButton(
            icon: const Icon(Icons.cloud_off_rounded,
                color: Colors.white38, size: 20),
            tooltip: l10n.syncBadgeTooltip,
            onPressed: () => _openSyncSheet(provider, l10n),
          );
        }
        return ValueListenableBuilder<LhbSyncStatus>(
          valueListenable: provider.syncStatusNotifier,
          builder: (context, status, _) {
            return IconButton(
              icon: Icon(_syncIcon(status), color: _syncColor(status), size: 20),
              tooltip: l10n.syncBadgeTooltip,
              onPressed: () => _openSyncSheet(provider, l10n),
            );
          },
        );
      },
    );
  }

  IconData _syncIcon(LhbSyncStatus status) {
    switch (status) {
      case LhbSyncStatus.syncing:
        return Icons.cloud_sync_rounded;
      case LhbSyncStatus.success:
        return Icons.cloud_done_rounded;
      case LhbSyncStatus.error:
        return Icons.cloud_off_rounded;
      case LhbSyncStatus.otherAccount:
        return Icons.pause_circle_outline_rounded;
      case LhbSyncStatus.idle:
        return Icons.cloud_queue_rounded;
    }
  }

  Color _syncColor(LhbSyncStatus status) {
    switch (status) {
      case LhbSyncStatus.syncing:
        return const Color(0xFF42A5F5);
      case LhbSyncStatus.success:
        return TabPalette.remember.color;
      case LhbSyncStatus.error:
        return AppColors.danger;
      case LhbSyncStatus.otherAccount:
        return AppColors.warning;
      case LhbSyncStatus.idle:
        return Colors.white70;
    }
  }

  String _syncStatusLabel(LearnByHeartL10n l10n, LhbSyncStatus status) {
    switch (status) {
      case LhbSyncStatus.syncing:
        return l10n.syncSyncing;
      case LhbSyncStatus.success:
        return l10n.syncSuccess;
      case LhbSyncStatus.error:
        return l10n.syncError;
      case LhbSyncStatus.otherAccount:
        return context.uiText(kSyncPausedLabel);
      case LhbSyncStatus.idle:
        return l10n.syncIdle;
    }
  }

  String _formatLastSync(LearnByHeartL10n l10n, DateTime? at) {
    if (at == null) return l10n.syncNever;
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return l10n.syncLastSynced(l10n.syncJustNow);
    if (diff.inMinutes < 60) {
      return l10n.syncLastSynced(l10n.syncMinutesAgo(diff.inMinutes));
    }
    if (diff.inHours < 24) {
      return l10n.syncLastSynced(l10n.syncHoursAgo(diff.inHours));
    }
    return l10n.syncLastSynced(l10n.syncDaysAgo(diff.inDays));
  }

  /// Nút đồng bộ: khoá khi đang chạy; lỗi thì kèm gợi ý thử lại.
  Widget _buildSyncActions(
    LearnByHeartProvider prov,
    LearnByHeartL10n l10n,
    LhbSyncStatus status,
  ) {
    final busy = status == LhbSyncStatus.syncing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status == LhbSyncStatus.error) ...[
          Text(
            l10n.syncErrorHint,
            style: const TextStyle(
                color: AppColors.danger, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 10),
        ],
        if (status == LhbSyncStatus.otherAccount) const SyncAccountNotice(),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TabPalette.remember.color,
            ),
            onPressed: busy ? null : () => prov.syncNow(),
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: Text(l10n.syncNow),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => prov.syncNow(forceAll: true),
                icon: const Icon(Icons.cloud_download_rounded, size: 16),
                label: Text(
                  l10n.syncPullAll,
                  style: const TextStyle(fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => prov.pushAllToCloud(),
                icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                label: Text(
                  l10n.syncPushAll,
                  style: const TextStyle(fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _openSyncSheet(LearnByHeartProvider provider, LearnByHeartL10n l10n) {
    showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Consumer<LearnByHeartProvider>(
            builder: (context, prov, _) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.cloud_sync_rounded,
                          color: TabPalette.remember.color, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.syncTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<LhbSyncStatus>(
                        valueListenable: prov.syncStatusNotifier,
                        builder: (context, status, _) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _syncColor(status).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _syncColor(status).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            _syncStatusLabel(l10n, status),
                            style: TextStyle(
                              color: _syncColor(status),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.syncDescription,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 12, height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded,
                          color: Colors.white38, size: 14),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<DateTime?>(
                        valueListenable: prov.lastSyncedNotifier,
                        builder: (context, at, _) => Text(
                          _formatLastSync(l10n, at),
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  if (!prov.isSyncEnabled) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.orangeAccent.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.login_rounded,
                              color: Colors.orangeAccent, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.syncSignedOut,
                              style: const TextStyle(
                                  color: Colors.orangeAccent,
                                  fontSize: 11.5,
                                  height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (prov.isSyncEnabled)
                    ValueListenableBuilder<LhbSyncStatus>(
                      valueListenable: prov.syncStatusNotifier,
                      builder: (context, status, _) =>
                          _buildSyncActions(prov, l10n, status),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: Text(l10n.syncClose,
                          style: const TextStyle(color: Colors.white60)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildHeaderActions(LearnByHeartL10n l10n) {
    return [
      _buildSyncButton(l10n),
      IconButton(
        icon: Icon(Icons.add_circle_outline_rounded, color: TabPalette.remember.color),
        tooltip: context.uiText('Thêm bài kinh mới'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: () => _openItemEditor(),
      ),
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded, color: Colors.white70),
        color: const Color(0xFF1E293B),
        onSelected: (val) {
          if (val == 'reset') {
            _confirmResetDefaults();
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'reset',
            child: Row(
              children: [
                Icon(Icons.restart_alt_rounded, size: 18, color: Colors.orangeAccent),
                SizedBox(width: 8),
                Text('Khôi phục mẫu gốc', style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LearnByHeartL10n.of(context);

    final content = Consumer<LearnByHeartProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading) {
          return Center(
            child: CircularProgressIndicator(color: TabPalette.remember.color),
          );
        }

        final filteredItems = provider.filteredItems;

        return RefreshIndicator(
          onRefresh: provider.loadData,
          color: TabPalette.remember.color,
          backgroundColor: AppSurfaceTone.glassCard,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. Top Dashboard Stats & Quick SRS Action
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    widget.embedded ? 8 : 16,
                    16,
                    8,
                  ),
                  child: _buildHeroStatsCard(provider, l10n),
                ),
              ),

              // 2. Search & Category Filter Section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSearchBar(provider, l10n),
                      const SizedBox(height: 12),
                      _buildCategoryChips(provider, l10n),
                      const SizedBox(height: 8),
                      _buildStateFilterChips(provider, l10n),
                    ],
                  ),
                ),
              ),

              // 3. Items List
              if (filteredItems.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = filteredItems[index];
                        return _buildItemCard(item, provider);
                      },
                      childCount: filteredItems.length,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) {
      return ColoredBox(
        key: const Key('remember-embedded-learn-by-heart'),
        color: AppSurfaceTone.base,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(
                color: AppSurfaceTone.elevated,
                border: Border(
                  bottom: BorderSide(color: AppColors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_stories_rounded,
                    color: TabPalette.remember.color,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.moduleTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  ..._buildHeaderActions(l10n),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_stories_rounded, color: TabPalette.remember.color, size: 22),
            const SizedBox(width: 8),
            Text(
              l10n.moduleTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.2),
            ),
          ],
        ),
        actions: _buildHeaderActions(l10n),
      ),
      body: content,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openItemEditor(),
        backgroundColor: TabPalette.remember.color,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm bài mới', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildHeroStatsCard(LearnByHeartProvider provider, LearnByHeartL10n l10n) {
    final dueCount = provider.dueCount;
    final streak = provider.streak;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1E3A8A).withValues(alpha: 0.6),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF3B82F6).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.local_fire_department_rounded, color: AppColors.warning, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      l10n.streakText(streak),
                      style: const TextStyle(
                        color: Color(0xFFFFE082),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              _MiniStatPill(
                label: l10n.mastered,
                value: '${provider.masteredCount}',
                color: const Color(0xFF81C784),
              ),
              const SizedBox(width: 6),
              _MiniStatPill(
                label: l10n.totalCount,
                value: '${provider.totalCount}',
                color: const Color(0xFF90CAF9),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dueCount > 0 ? '$dueCount ${l10n.dueToday}' : l10n.allDoneToday,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dueCount > 0
                          ? 'Dựa trên thuật toán FSRS & chu kỳ quên tự nhiên.'
                          : 'Bạn đang duy trì thói quen ghi nhớ rất tốt!',
                      style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: () => _startDailyReviewSession(provider),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(dueCount > 0 ? l10n.reviewNow : l10n.practice),
                style: ElevatedButton.styleFrom(
                  backgroundColor: TabPalette.remember.color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(LearnByHeartProvider provider, LearnByHeartL10n l10n) {
    return TextField(
      controller: _searchCtrl,
      onChanged: provider.setSearchQuery,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54, size: 20),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                onPressed: () {
                  _searchCtrl.clear();
                  provider.setSearchQuery('');
                },
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF1E293B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: TabPalette.remember.color),
        ),
      ),
    );
  }

  Widget _buildCategoryChips(LearnByHeartProvider provider, LearnByHeartL10n l10n) {
    final selectedCat = provider.selectedCategory;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: Text(l10n.allCategories),
            selected: selectedCat == null,
            selectedColor: TabPalette.remember.color.withValues(alpha: 0.25),
            backgroundColor: AppSurfaceTone.glassCard,
            labelStyle: TextStyle(
              color: selectedCat == null ? const Color(0xFF81C784) : Colors.white70,
              fontSize: 11,
              fontWeight: selectedCat == null ? FontWeight.bold : FontWeight.normal,
            ),
            onSelected: (_) => provider.setCategory(null),
          ),
          ...RecitationCategory.values.map((cat) {
            final isSel = selectedCat == cat;
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                label: Text(cat.displayName),
                selected: isSel,
                selectedColor: cat.color.withValues(alpha: 0.25),
                backgroundColor: AppSurfaceTone.glassCard,
                labelStyle: TextStyle(
                  color: isSel ? cat.color : Colors.white70,
                  fontSize: 11,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (_) => provider.setCategory(cat),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStateFilterChips(LearnByHeartProvider provider, LearnByHeartL10n l10n) {
    final selectedState = provider.selectedStateFilter;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            label: Text(l10n.allStates),
            selected: selectedState == null,
            selectedColor: Colors.white.withValues(alpha: 0.15),
            backgroundColor: Colors.transparent,
            labelStyle: TextStyle(
              color: selectedState == null ? Colors.white : Colors.grey[400],
              fontSize: 11,
              fontWeight: selectedState == null ? FontWeight.bold : FontWeight.normal,
            ),
            onSelected: (_) => provider.setStateFilter(null),
          ),
          ...ReviewState.values.map((st) {
            final isSel = selectedState == st;
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: FilterChip(
                label: Text(st.displayName),
                selected: isSel,
                selectedColor: st.color.withValues(alpha: 0.2),
                backgroundColor: Colors.transparent,
                labelStyle: TextStyle(
                  color: isSel ? st.color : Colors.grey[400],
                  fontSize: 11,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (_) => provider.setStateFilter(st),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildItemCard(LearnByHeartItem item, LearnByHeartProvider provider) {
    final isDue = item.isDue;
    final state = item.reviewState;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDue ? TabPalette.remember.color.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NewLearningScreen(item: item),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: Category & Status Badge & Actions
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: item.category.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: item.category.color.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      item.category.displayName,
                      style: TextStyle(
                        color: item.category.color,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: state.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      state.displayName,
                      style: TextStyle(
                        color: state.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (item.isReadyForAssessment) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.workspace_premium_rounded, size: 12, color: AppColors.warning),
                          SizedBox(width: 3),
                          Text(
                            'Sẵn sàng test',
                            style: TextStyle(color: AppColors.warning, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded, color: Colors.white54, size: 20),
                    color: const Color(0xFF1E293B),
                    onSelected: (act) {
                      switch (act) {
                        case 'review':
                          Navigator.push(context, MaterialPageRoute(builder: (_) => ActiveRecallScreen(item: item)));
                          break;
                        case 'chunk':
                          Navigator.push(context, MaterialPageRoute(builder: (_) => ChunkingFlowScreen(item: item)));
                          break;
                        case 'assessment':
                          Navigator.push(context, MaterialPageRoute(builder: (_) => AssessmentScreen(item: item)));
                          break;
                        case 'edit':
                          _openItemEditor(item);
                          break;
                        case 'delete':
                          _confirmDeleteItem(item.id, provider);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'review',
                        child: Text('Ôn Active Recall', style: TextStyle(color: Colors.white)),
                      ),
                      const PopupMenuItem(
                        value: 'chunk',
                        child: Text('Học cuốn chiếu', style: TextStyle(color: Colors.white)),
                      ),
                      if (item.isReadyForAssessment)
                        const PopupMenuItem(
                          value: 'assessment',
                          child: Text('Kiểm tra thực chất', style: TextStyle(color: AppColors.warning)),
                        ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Chỉnh sửa', style: TextStyle(color: Colors.white)),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Xóa bài', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Title & Subtitle
              Text(
                item.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (item.subtitle.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
              if (item.sourceAnchor != null)
                TipitakaSourceLink(
                  anchor: item.sourceAnchor!,
                  compact: true,
                ),
              const SizedBox(height: 8),

              // Snippet Preview
              if (item.memorizeText.isNotEmpty)
                Text(
                  item.memorizeLines.take(2).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              const SizedBox(height: 10),

              // Bottom Metadata Row: Chunks count, Reps & Due info
              Row(
                children: [
                  Icon(Icons.layers_rounded, size: 14, color: Colors.grey[400]),
                  const SizedBox(width: 4),
                  Text(
                    context.uiText('${item.chunkList.length} đoạn'),
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.repeat_rounded, size: 14, color: Colors.grey[400]),
                  const SizedBox(width: 4),
                  Text(
                    context.uiText('Đã ôn ${item.totalReviews} lần'),
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                  ),
                  const Spacer(),
                  if (isDue)
                    const Text(
                      'Đến hạn ôn',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF81C784),
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  else if (item.nextReviewDate != null)
                    Text(
                      context.uiText('Ôn sau ${_formatDaysUntil(item.nextReviewDate!)}'),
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.menu_book_rounded, size: 64, color: Colors.white24),
          const SizedBox(height: 16),
          const Text(
            'Không tìm thấy bài học phù hợp',
            style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Thử thay đổi bộ lọc hoặc thêm bài mới vào danh sách',
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),
        ],
      ),
    );
  }

  String _formatDaysUntil(DateTime nextDate) {
    final diff = nextDate.difference(DateTime.now()).inDays;
    if (diff <= 0) return 'hôm nay';
    return '$diff ngày';
  }

  void _confirmDeleteItem(String id, LearnByHeartProvider provider) {
    showAppGlassDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.glassCard,
        title: const Text('Xác nhận xóa', style: TextStyle(color: Colors.white)),
        content: const Text('Bạn có chắc muốn xóa bài học này không? Tiến trình ôn tập sẽ bị mất.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteItem(id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }

  void _confirmResetDefaults() {
    showAppGlassDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.glassCard,
        title: const Text('Khôi phục dữ liệu mẫu', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Hành động này sẽ nạp lại toàn bộ 10 Kệ Pháp Cú và các bài kinh tụng chuẩn mẫu ban đầu. Bạn có muốn tiếp tục không?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<LearnByHeartProvider>().resetToDefaults();
            },
            style: ElevatedButton.styleFrom(backgroundColor: TabPalette.remember.color),
            child: const Text('Khôi phục'),
          ),
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        context.uiText('$label: $value'),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
