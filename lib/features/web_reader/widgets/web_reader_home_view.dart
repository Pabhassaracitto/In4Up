// ignore_for_file: deprecated_member_use, use_build_context_synchronously
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../providers/text_provider.dart';
import '../../curated/models/curated_item.dart';
import '../../curated/services/curated_feed.dart';
import '../../curated/ui/curated_settings_sheet.dart';
import '../models/web_collection.dart';
import '../../../services/vocab_batch/vocab_batch_models.dart';
import '../services/web_bundle.dart';
import '../web_reader_controller.dart';
import 'web_extraction_batch_sheet.dart';
import '../../../core/theme/tab_palette.dart';
enum _ReadingFeedFilter { all, inProgress, completed, recent, pinned, notes }

class WebReaderHomeView extends StatefulWidget {
  final WebReaderController controller;
  final ValueChanged<String> onNavigate;

  /// PLAN-064 — Mở một bundle offline (đã install) trong WebReaderScreen.
  final ValueChanged<String>? onOpenBundle;

  const WebReaderHomeView({
    super.key,
    required this.controller,
    required this.onNavigate,
    this.onOpenBundle,
  });

  @override
  State<WebReaderHomeView> createState() => _WebReaderHomeViewState();
}

class _WebReaderHomeViewState extends State<WebReaderHomeView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _ReadingFeedFilter _feedFilter = _ReadingFeedFilter.all;

  /// PLAN-064 — Danh sách bundle offline đã install.
  List<WebBundleInfo> _bundles = const [];
  bool _loadingBundles = false;
  bool _importingBundle = false;

  /// CURATED-001 — admin thấy mục "Đề xuất" kể cả khi chưa có mục nào (để
  /// còn lối vào màn quản trị). Người thường chỉ thấy khi có nội dung.
  late final Future<bool> _isCuratedAdmin = CuratedFeed.instance.isAdmin();

  @override
  void initState() {
    super.initState();
    _loadBundles();
    // Có mạng ⇒ kéo đề xuất mới (TTL 2 giờ); offline ⇒ giữ bản đã lưu.
    CuratedFeed.instance.ensureFresh();
  }

  Future<void> _loadBundles() async {
    setState(() => _loadingBundles = true);
    try {
      final bundles = await WebBundleStore.instance.listBundles();
      if (!mounted) return;
      setState(() {
        _bundles = bundles;
        _loadingBundles = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingBundles = false);
    }
  }

  /// PLAN-064 — Mở file picker cho gói web (.i4ubnd/.zip), trả path hoặc null.
  Future<String?> _pickBundleFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['i4ubnd', 'zip'],
    );
    if (result == null || result.files.isEmpty) return null;
    return result.files.first.path;
  }

  Future<void> _importBundle() async {
    if (_importingBundle) return;
    setState(() => _importingBundle = true);
    final pickedPath = await _pickBundleFile();
    final filePath = pickedPath;
    if (filePath == null || filePath.isEmpty) {
      if (mounted) setState(() => _importingBundle = false);
      return;
    }
    try {
      final info =
          await WebBundleStore.instance.installFromZip(File(filePath));
      if (!mounted) return;
      await _loadBundles();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context
                .uiText('Đã nhập gói web: {value0}')
                .replaceAll('{value0}', info.title),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _openBundle(info.directory);
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
              'Gói web không hợp lệ (thiếu manifest hoặc checksum sai).')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context
              .uiText('Không nhập được gói web: {value0}')
              .replaceAll('{value0}', filePath.split('/').last)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _importingBundle = false);
    }
  }

  void _openBundle(String directory) {
    final callback = widget.onOpenBundle;
    if (callback != null) {
      callback(directory);
    }
  }

  Future<void> _deleteBundle(WebBundleInfo bundle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF151B26),
        title: Text(context.uiText('Xoá gói web')),
        content: Text(
          context
              .uiText('Xoá gói «{value0}» khỏi thiết bị? Nội dung sẽ không còn đọc offline được.')
              .replaceAll('{value0}', bundle.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.uiText('Hủy')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.uiText('Xoá')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await WebBundleStore.instance.deleteBundle(bundle);
    if (!mounted) return;
    await _loadBundles();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0D1117),
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final pinnedCollections =
              _filterCollections(widget.controller.pinnedCollections);
          final presetCollections =
              _filterCollections(widget.controller.presetCollections);
          final curatedCollections =
              _filterCollections(widget.controller.curatedCollections);
          final userCollections =
              _filterCollections(widget.controller.userCollections);
          final pinnedArticles =
              _filterHistory(widget.controller.pinnedArticleEntries)
                  .take(6)
                  .toList();
          final notedArticles =
              _filterHistory(widget.controller.notedEntries).take(6).toList();
          final draftBatches = _filterDrafts(widget.controller.batchDrafts)
              .take(6)
              .toList();
          final resumeEntries =
              _filterHistory(widget.controller.resumeEntries).take(6).toList();
          final statusEntries = _buildStatusEntries();
          final bookmarks =
              _filterHistory(widget.controller.bookmarks).take(8).toList();
          final hasQuery = _normalizedQuery.isNotEmpty;
          final hasAnyResults = pinnedArticles.isNotEmpty ||
              notedArticles.isNotEmpty ||
              draftBatches.isNotEmpty ||
              resumeEntries.isNotEmpty ||
              pinnedCollections.isNotEmpty ||
              curatedCollections.isNotEmpty ||
              presetCollections.isNotEmpty ||
              userCollections.isNotEmpty ||
              statusEntries.isNotEmpty ||
              bookmarks.isNotEmpty;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroSection(context),
                const SizedBox(height: 18),
                _buildSearchBar(),
                const SizedBox(height: 12),
                _buildSearchMeta(
                  pinnedCount: pinnedCollections.length,
                  pinnedArticleCount: pinnedArticles.length,
                  noteCount: notedArticles.length,
                  draftCount: draftBatches.length,
                  presetCount: presetCollections.length,
                  userCount: userCollections.length,
                  bookmarkCount: bookmarks.length,
                  statusCount: statusEntries.length,
                  resumeCount: resumeEntries.length,
                  hasQuery: hasQuery,
                ),
                if (hasQuery && !hasAnyResults) ...[
                  const SizedBox(height: 18),
                  _buildEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Không thấy kết quả phù hợp',
                    description:
                        'Thử từ khoá ngắn hơn, tên miền, hoặc tên bộ sưu tập / link.',
                  ),
                ] else ...[
                  _buildWebOfflineSection(context, hasQuery),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    icon: Icons.play_circle_outline,
                    title: hasQuery
                        ? 'Tiếp tục đọc · ${resumeEntries.length}'
                        : 'Tiếp tục đọc',
                    subtitle:
                        'Nhớ trang mở gần nhất và những bài bạn đang đọc dở theo tiến độ.',
                  ),
                  const SizedBox(height: 14),
                  if (resumeEntries.isEmpty)
                    _buildCompactEmpty(
                      hasQuery
                          ? 'Không có trang tiếp tục đọc nào khớp với từ khoá này.'
                          : 'Khi bạn cuộn đọc trong Web Reader, app sẽ nhớ tiến độ để quay lại đúng chỗ gần nhất.',
                    )
                  else
                    _buildResumeGrid(resumeEntries),
                  if (pinnedArticles.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _SectionHeader(
                      icon: Icons.bookmarks_outlined,
                      title: hasQuery
                          ? 'Bài đã ghim · ${pinnedArticles.length}'
                          : 'Bài đã ghim',
                      subtitle:
                          'Ghim từng bài cụ thể để giữ những trang quan trọng ngoài collection.',
                    ),
                    const SizedBox(height: 14),
                    _buildArticleGrid(pinnedArticles),
                  ],
                  if (notedArticles.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _SectionHeader(
                      icon: Icons.sticky_note_2_outlined,
                      title: hasQuery
                          ? 'Bài có ghi chú · ${notedArticles.length}'
                          : 'Bài có ghi chú',
                      subtitle:
                          'Những bài bạn đã đính kèm ghi chú hoặc lưu trích đoạn khi đọc.',
                    ),
                    const SizedBox(height: 14),
                    _buildArticleGrid(notedArticles),
                  ],
                  if (draftBatches.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _SectionHeader(
                      icon: Icons.inventory_2_outlined,
                      title: hasQuery
                          ? 'Batch nháp · ${draftBatches.length}'
                          : 'Batch nháp',
                      subtitle:
                          'Lưu lại batch để mở tiếp sau, chỉnh thêm rồi mới import.',
                    ),
                    const SizedBox(height: 14),
                    _buildDraftGrid(draftBatches),
                  ],
                  if (pinnedCollections.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    _SectionHeader(
                      icon: Icons.push_pin_outlined,
                      title: 'Collection đã ghim',
                      subtitle:
                          'Các bộ sưu tập quan trọng được kéo lên đầu để mở nhanh.',
                    ),
                    const SizedBox(height: 14),
                    _buildCollectionGrid(pinnedCollections, allowManage: true),
                  ],
                  _buildCuratedSection(curatedCollections, hasQuery),
                  const SizedBox(height: 28),
                  _SectionHeader(
                    icon: Icons.dashboard_customize_outlined,
                    title: hasQuery
                        ? 'Bộ sưu tập có sẵn · ${presetCollections.length}'
                        : 'Bộ sưu tập có sẵn',
                    subtitle:
                        'Preset của app, luôn giữ lại khi bạn thêm nhóm riêng.',
                  ),
                  const SizedBox(height: 14),
                  if (presetCollections.isEmpty && hasQuery)
                    _buildCompactEmpty('Không có preset nào khớp với từ khoá này.')
                  else
                    _buildCollectionGrid(presetCollections, allowManage: false),
                  const SizedBox(height: 28),
                  _SectionHeader(
                    icon: Icons.folder_copy_outlined,
                    title: hasQuery
                        ? 'Nhóm của tôi · ${userCollections.length}'
                        : 'Nhóm của tôi',
                    subtitle: 'Tự tạo nhóm link để gom nguồn học cá nhân.',
                    action: TextButton.icon(
                      onPressed: () => _showCollectionEditor(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tạo nhóm'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (widget.controller.userCollections.isEmpty)
                    _buildEmptyState(
                      icon: Icons.folder_open,
                      title: 'Chưa có nhóm riêng',
                      description:
                          'Hãy tạo nhóm đầu tiên như “IELTS Reading”, “Pháp thoại buổi sáng”, hoặc “Nguồn nghiên cứu”.',
                      action: FilledButton.icon(
                        onPressed: () => _showCollectionEditor(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tạo nhóm đầu tiên'),
                      ),
                    )
                  else if (userCollections.isEmpty && hasQuery)
                    _buildCompactEmpty('Không có nhóm riêng nào khớp với từ khoá này.')
                  else
                    _buildCollectionGrid(userCollections, allowManage: true),
                  const SizedBox(height: 28),
                  _SectionHeader(
                    icon: Icons.bookmark_rounded,
                    title: hasQuery
                        ? 'Đã lưu nhanh · ${bookmarks.length}'
                        : 'Đã lưu nhanh',
                    subtitle:
                        'Bookmark từ khi bạn đang đọc trong Web Reader.',
                  ),
                  const SizedBox(height: 14),
                  _buildHistoryBlock(
                    items: bookmarks,
                    emptyIcon: Icons.bookmark_border,
                    emptyTitle: hasQuery
                        ? 'Không có bookmark khớp tìm kiếm'
                        : 'Chưa có bookmark',
                    emptyDescription: hasQuery
                        ? 'Thử tên trang, tên miền, hoặc xoá bộ lọc tìm kiếm.'
                        : 'Khi đang mở một trang, bấm biểu tượng bookmark trên toolbar để lưu lại.',
                  ),
                  const SizedBox(height: 28),
                  _SectionHeader(
                    icon: Icons.filter_list_rounded,
                    title: hasQuery
                        ? '${_feedFilterLabel(_feedFilter)} · ${statusEntries.length}'
                        : 'Bộ lọc trạng thái bài đọc',
                    subtitle:
                        'Lọc nhanh bài đang đọc dở, mới mở gần đây, đã đọc xong, hoặc bài đã ghim.',
                    action: widget.controller.history.isEmpty || hasQuery
                        ? null
                        : TextButton.icon(
                            onPressed: _confirmClearHistory,
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Xoá lịch sử'),
                          ),
                  ),
                  const SizedBox(height: 14),
                  _buildFeedFilterBar(),
                  const SizedBox(height: 14),
                  _buildHistoryBlock(
                    items: statusEntries,
                    emptyIcon: Icons.history_toggle_off,
                    emptyTitle: hasQuery
                        ? 'Không có bài nào khớp bộ lọc hiện tại'
                        : 'Chưa có bài nào trong bộ lọc này',
                    emptyDescription: hasQuery
                        ? 'Thử tên miền, tiêu đề trang, hoặc đổi bộ lọc trạng thái.'
                        : 'Hãy mở vài trang và cuộn đọc để hệ thống phân loại bài theo trạng thái.',
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  // ─── CURATED-001: Đề xuất từ quản trị ─────────────────────────

  String? _curatedDocId(WebCollection collection) {
    const prefix = CuratedItem.webCollectionIdPrefix;
    return collection.id.startsWith(prefix)
        ? collection.id.substring(prefix.length)
        : null;
  }

  Widget _buildCuratedSection(List<WebCollection> curated, bool hasQuery) {
    final feed = CuratedFeed.instance;
    return FutureBuilder<bool>(
      future: _isCuratedAdmin,
      builder: (context, snap) {
        final isAdmin = snap.data == true;
        if (!feed.enabled) {
          // Người dùng đã tắt: chỉ một dòng nhỏ để bật lại — không chiếm chỗ.
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showCuratedSettingsSheet(context),
                icon: const Icon(Icons.campaign_outlined, size: 18),
                label: const Text('Đề xuất từ quản trị: đang tắt'),
              ),
            ),
          );
        }
        if (curated.isEmpty && (hasQuery || !isAdmin)) {
          return const SizedBox.shrink();
        }
        final newCount = feed.newCount(const [CuratedKind.webCollection]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            _SectionHeader(
              icon: Icons.campaign_outlined,
              title: newCount > 0
                  ? context
                      .uiText('Đề xuất từ quản trị · {value0} mới')
                      .replaceAll('{value0}', '$newCount')
                  : 'Đề xuất từ quản trị',
              subtitle:
                  'Quản trị viên chọn cho mọi người — tự cập nhật khi có mạng. Ẩn mục không cần, hoặc tắt trong cài đặt.',
              action: IconButton(
                tooltip: context.uiText('Cài đặt đề xuất'),
                onPressed: () => showCuratedSettingsSheet(context),
                icon: const Icon(Icons.tune_rounded, color: Colors.white70),
              ),
            ),
            const SizedBox(height: 14),
            if (curated.isEmpty)
              _buildCompactEmpty(
                'Chưa có đề xuất nào. Mở cài đặt đề xuất → "Quản lý đề xuất" để đăng mục đầu tiên.',
              )
            else
              _buildCollectionGrid(curated, allowManage: false),
          ],
        );
      },
    );
  }

  Future<void> _hideCurated(String docId, String title) async {
    await CuratedFeed.instance.hide(docId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.uiText('Đã ẩn "{value0}"').replaceAll('{value0}', title),
        ),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: context.uiText('Hoàn tác'),
          onPressed: () => CuratedFeed.instance.restore(docId),
        ),
      ),
    );
  }

  /// Bản sao RIÊNG — giữ nguyên dù quản trị viên sửa/xoá mục gốc.
  Future<void> _copyCuratedToMine(WebCollection collection) async {
    final id = await widget.controller.createOrUpdateUserCollection(
      title: collection.title,
      description: collection.description,
      emoji: collection.emoji,
      links: collection.links
          .map((l) => WebCollectionLink(
                id: '',
                title: l.title,
                url: l.url,
                note: l.note,
              ))
          .toList(),
    );
    if (!mounted || id == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(
            'Đã lưu vào "Nhóm của tôi" — bạn có thể sửa tự do')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String get _normalizedQuery => _searchQuery.trim().toLowerCase();

  List<WebCollection> _filterCollections(List<WebCollection> collections) {
    if (_normalizedQuery.isEmpty) return collections;
    return collections.where(_matchesCollection).toList();
  }

  List<WebHistoryEntry> _filterHistory(List<WebHistoryEntry> items) {
    if (_normalizedQuery.isEmpty) return items;
    return items.where(_matchesHistory).toList();
  }

  List<WebExtractionDraft> _filterDrafts(List<WebExtractionDraft> drafts) {
    if (_normalizedQuery.isEmpty) return drafts;
    final q = _normalizedQuery;
    return drafts.where((draft) {
      if (draft.sourceLabel.toLowerCase().contains(q)) return true;
      if (draft.sourceText.toLowerCase().contains(q)) return true;
      return draft.candidates.any((candidate) =>
          candidate.normalized.contains(q) ||
          candidate.meaning.toLowerCase().contains(q) ||
          (candidate.topic ?? '').toLowerCase().contains(q));
    }).toList();
  }

  List<WebHistoryEntry> _buildStatusEntries() {
    final source = _filterHistory(widget.controller.history);
    switch (_feedFilter) {
      case _ReadingFeedFilter.inProgress:
        return source.where((entry) => entry.hasMeaningfulProgress).take(12).toList();
      case _ReadingFeedFilter.completed:
        return source.where((entry) => entry.progress >= 0.98).take(12).toList();
      case _ReadingFeedFilter.recent:
        return source.where(_isRecentEntry).take(12).toList();
      case _ReadingFeedFilter.pinned:
        return _filterHistory(widget.controller.pinnedArticleEntries)
            .take(12)
            .toList();
      case _ReadingFeedFilter.notes:
        return _filterHistory(widget.controller.notedEntries).take(12).toList();
      case _ReadingFeedFilter.all:
        return source.take(12).toList();
    }
  }

  String _feedFilterLabel(_ReadingFeedFilter filter) {
    switch (filter) {
      case _ReadingFeedFilter.all:
        return 'Tất cả bài đọc';
      case _ReadingFeedFilter.inProgress:
        return 'Đang đọc dở';
      case _ReadingFeedFilter.completed:
        return 'Đã đọc xong';
      case _ReadingFeedFilter.recent:
        return 'Mới mở gần đây';
      case _ReadingFeedFilter.pinned:
        return 'Bài đã ghim';
      case _ReadingFeedFilter.notes:
        return 'Bài có ghi chú';
    }
  }

  bool _isRecentEntry(WebHistoryEntry entry) {
    return DateTime.now().difference(entry.effectiveReadAt).inHours < 48;
  }

  bool _matchesCollection(WebCollection collection) {
    final q = _normalizedQuery;
    final haystacks = <String>[
      collection.title,
      collection.description,
      collection.emoji,
      ...collection.links.map((e) => e.title),
      ...collection.links.map((e) => e.note),
      ...collection.links.map((e) => e.url),
      ...collection.links.map((e) => e.domain),
    ].map((e) => e.toLowerCase());
    return haystacks.any((text) => text.contains(q));
  }

  bool _matchesHistory(WebHistoryEntry entry) {
    final q = _normalizedQuery;
    return entry.title.toLowerCase().contains(q) ||
        entry.url.toLowerCase().contains(q) ||
        entry.preview.toLowerCase().contains(q) ||
        widget.controller.articleNote(entry.url).toLowerCase().contains(q) ||
        _domain(entry.url).toLowerCase().contains(q);
  }

  Widget _buildHeroSection(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF121A2B), Color(0xFF18253D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: TabPalette.read.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'WEB READER · PHASE 3',
              style: TextStyle(
                color: Color(0xFF64B5F6),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Đọc tiếp đúng bài, đúng chỗ, đúng tiến độ',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Phase 3 đi sâu vào mạch học thật: nhớ bài vừa mở, theo dõi tiến độ cuộn đọc, và tạo lối quay lại nhanh cho những trang bạn đang đọc dở.',
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 13,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => _showCollectionEditor(),
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Tạo nhóm của tôi'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showLinkEditorForQuickCollection(),
                icon: const Icon(Icons.add_link_outlined),
                label: const Text('Thêm link vào nhóm'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// PLAN-064 — Section «Web Offline»: danh sách bundle đã install +
  /// nút import từ file.
  Widget _buildWebOfflineSection(BuildContext context, bool hasQuery) {
    final filtered = hasQuery
        ? _bundles.where((b) => b.title.toLowerCase().contains(_normalizedQuery) ||
            b.id.toLowerCase().contains(_normalizedQuery)).toList()
        : _bundles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          icon: Icons.cloud_off_outlined,
          title: hasQuery
              ? '${context.uiText('Web Offline')} · ${filtered.length}'
              : context.uiText('Web Offline'),
          subtitle: context.uiText(
              'Gói web offline (.i4ubnd/.zip) — đọc không cần mạng, update thủ công.'),
          action: TextButton.icon(
            onPressed: _importingBundle ? null : _importBundle,
            icon: const Icon(Icons.add_link_outlined, size: 18),
            label: Text(context.uiText('Thêm từ file')),
          ),
        ),
        const SizedBox(height: 14),
        if (_loadingBundles && _bundles.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (filtered.isEmpty)
          _buildCompactEmpty(
            hasQuery
                ? context.uiText('Không có gói web nào khớp với từ khoá này.')
                : context.uiText(
                    'Chưa có gói web nào. Bấm «Thêm từ file» để import gói .i4ubnd/.zip.'),
          )
        else
          Column(
            children: [
              for (final bundle in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.web_asset_outlined,
                            color: Color(0xFF64B5F6), size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bundle.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'v${bundle.displayVersion}',
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.uiText('Xoá gói'),
                          onPressed: () => _deleteBundle(bundle),
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.grey, size: 20),
                        ),
                        FilledButton(
                          onPressed: () => _openBundle(bundle.directory),
                          child: Text(context.uiText('Mở')),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (value) => setState(() => _searchQuery = value),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: context.uiText('Tìm bộ sưu tập, link, bookmark, lịch sử, tên miền...'),
        hintStyle: TextStyle(color: Colors.grey[500]),
        prefixIcon: const Icon(Icons.search, color: Colors.white70),
        suffixIcon: _searchQuery.trim().isEmpty
            ? null
            : IconButton(
                tooltip: context.uiText('Xoá tìm kiếm'),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.close, color: Colors.white70),
              ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF64B5F6)),
        ),
      ),
    );
  }

  Widget _buildSearchMeta({
    required int pinnedCount,
    required int pinnedArticleCount,
    required int noteCount,
    required int draftCount,
    required int presetCount,
    required int userCount,
    required int bookmarkCount,
    required int statusCount,
    required int resumeCount,
    required bool hasQuery,
  }) {
    final queryLabel = _searchQuery.trim().length > 24
        ? '${_searchQuery.trim().substring(0, 24)}…'
        : _searchQuery.trim();
    final chips = <Widget>[
      _InfoChip(icon: Icons.play_circle_outline, label: '$resumeCount tiếp tục'),
      _InfoChip(icon: Icons.bookmarks_outlined, label: '$pinnedArticleCount bài ghim'),
      _InfoChip(icon: Icons.sticky_note_2_outlined, label: '$noteCount ghi chú'),
      _InfoChip(icon: Icons.inventory_2_outlined, label: '$draftCount batch nháp'),
      _InfoChip(icon: Icons.push_pin_outlined, label: '$pinnedCount collection ghim'),
      _InfoChip(
          icon: Icons.dashboard_customize_outlined,
          label: '$presetCount preset'),
      _InfoChip(icon: Icons.folder_copy_outlined, label: '$userCount nhóm riêng'),
      _InfoChip(icon: Icons.bookmark_outline, label: '$bookmarkCount bookmark'),
      _InfoChip(icon: Icons.filter_list_rounded, label: '$statusCount theo bộ lọc'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (hasQuery)
          _InfoChip(
            icon: Icons.tune,
            label: 'Đang lọc: “$queryLabel”',
          ),
        ...chips,
      ],
    );
  }

  Widget _buildResumeGrid(List<WebHistoryEntry> entries) {
    final lastOpenedUrl = widget.controller.lastOpenedEntry?.url;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns = 1;
        if (width >= 1100) {
          columns = 3;
        } else if (width >= 760) {
          columns = 2;
        }
        final spacing = 14.0;
        final itemWidth = columns == 1
            ? width
            : (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: entries
              .map(
                (entry) => SizedBox(
                  width: itemWidth,
                  child: _ResumeCard(
                    entry: entry,
                    notePreview: widget.controller.articleNotePreview(entry.url),
                    isLastOpened: entry.url == lastOpenedUrl,
                    isPinned: widget.controller.isArticlePinned(entry.url),
                    hasNote: widget.controller.hasArticleNote(entry.url),
                    isCompleted: widget.controller.isArticleCompleted(entry.url),
                    onTap: () => widget.onNavigate(entry.url),
                    onTogglePin: () => widget.controller.toggleArticlePin(
                      entry.url,
                      title: entry.title,
                      preview: entry.preview,
                    ),
                    onToggleCompleted: () =>
                        widget.controller.isArticleCompleted(entry.url)
                            ? widget.controller.resetArticleProgress(
                                entry.url,
                                title: entry.title,
                                preview: entry.preview,
                              )
                            : widget.controller.markArticleCompleted(
                                entry.url,
                                title: entry.title,
                                preview: entry.preview,
                              ),
                    onEditNote: () => _editArticleNote(entry),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildArticleGrid(List<WebHistoryEntry> entries) {
    return _buildResumeGrid(entries);
  }

  Widget _buildDraftGrid(List<WebExtractionDraft> drafts) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns = 1;
        if (width >= 1100) {
          columns = 3;
        } else if (width >= 760) {
          columns = 2;
        }
        final spacing = 14.0;
        final itemWidth = columns == 1
            ? width
            : (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: drafts
              .map(
                (draft) => SizedBox(
                  width: itemWidth,
                  child: _DraftCard(
                    draft: draft,
                    onOpen: () => WebExtractionBatchSheet.show(
                      context,
                      controller: widget.controller,
                      sourceLabel: draft.sourceLabel,
                      sourceText: draft.sourceText,
                      fromSelection: draft.fromSelection,
                      initialDraft: draft,
                    ),
                    onDelete: () => widget.controller.deleteBatchDraft(draft.id),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildFeedFilterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FeedChip(
            label: 'Tất cả',
            selected: _feedFilter == _ReadingFeedFilter.all,
            onTap: () => setState(() => _feedFilter = _ReadingFeedFilter.all),
          ),
          const SizedBox(width: 8),
          _FeedChip(
            label: 'Đang đọc dở',
            selected: _feedFilter == _ReadingFeedFilter.inProgress,
            onTap: () =>
                setState(() => _feedFilter = _ReadingFeedFilter.inProgress),
          ),
          const SizedBox(width: 8),
          _FeedChip(
            label: 'Đã đọc xong',
            selected: _feedFilter == _ReadingFeedFilter.completed,
            onTap: () =>
                setState(() => _feedFilter = _ReadingFeedFilter.completed),
          ),
          const SizedBox(width: 8),
          _FeedChip(
            label: 'Mới mở',
            selected: _feedFilter == _ReadingFeedFilter.recent,
            onTap: () => setState(() => _feedFilter = _ReadingFeedFilter.recent),
          ),
          const SizedBox(width: 8),
          _FeedChip(
            label: 'Bài đã ghim',
            selected: _feedFilter == _ReadingFeedFilter.pinned,
            onTap: () => setState(() => _feedFilter = _ReadingFeedFilter.pinned),
          ),
          const SizedBox(width: 8),
          _FeedChip(
            label: 'Có ghi chú',
            selected: _feedFilter == _ReadingFeedFilter.notes,
            onTap: () => setState(() => _feedFilter = _ReadingFeedFilter.notes),
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionGrid(
    List<WebCollection> collections, {
    required bool allowManage,
  }) {
    final feed = CuratedFeed.instance;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int columns = 1;
        if (width >= 1100) {
          columns = 3;
        } else if (width >= 720) {
          columns = 2;
        }
        final spacing = 14.0;
        final itemWidth = columns == 1
            ? width
            : (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: collections
              .map(
                (collection) {
                  final canManage = allowManage && !collection.isPreset;
                  // CURATED-001: id `curated-<docId>` ⇒ mục quản trị đề xuất.
                  final curatedId = _curatedDocId(collection);
                  final isCurated = curatedId != null;
                  return SizedBox(
                    width: itemWidth,
                    child: _CollectionCard(
                      collection: collection,
                      allowManage: canManage,
                      isPinned:
                          widget.controller.isCollectionPinned(collection.id),
                      onTogglePin: () => widget.controller
                          .toggleCollectionPin(collection.id),
                      onOpen: () {
                        if (isCurated) feed.markSeen(curatedId);
                        _showCollectionSheet(collection);
                      },
                      onNavigate: (url) {
                        if (isCurated) feed.markSeen(curatedId);
                        widget.onNavigate(url);
                      },
                      isCurated: isCurated,
                      isNew: isCurated && feed.isNew(curatedId),
                      onHide: isCurated
                          ? () => _hideCurated(curatedId, collection.title)
                          : null,
                      onCopyToMine: isCurated
                          ? () => _copyCuratedToMine(collection)
                          : null,
                      onEdit: canManage
                          ? () => _showCollectionEditor(existing: collection)
                          : null,
                      onDelete: canManage
                          ? () => _confirmDeleteCollection(collection)
                          : null,
                      onAddLink: canManage
                          ? () => _showLinkEditor(collectionId: collection.id)
                          : null,
                    ),
                  );
                },
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildHistoryBlock({
    required List<WebHistoryEntry> items,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptyDescription,
  }) {
    if (items.isEmpty) {
      return _buildEmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        description: emptyDescription,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _HistoryTile(
              entry: items[i],
              notePreview: widget.controller.articleNotePreview(items[i].url),
              isPinned: widget.controller.isArticlePinned(items[i].url),
              hasNote: widget.controller.hasArticleNote(items[i].url),
              isCompleted: widget.controller.isArticleCompleted(items[i].url),
              isRecent: _isRecentEntry(items[i]),
              onTap: () {
                HapticFeedback.lightImpact();
                widget.onNavigate(items[i].url);
              },
              onTogglePin: () => widget.controller.toggleArticlePin(
                items[i].url,
                title: items[i].title,
                preview: items[i].preview,
              ),
              onToggleCompleted: () =>
                  widget.controller.isArticleCompleted(items[i].url)
                      ? widget.controller.resetArticleProgress(
                          items[i].url,
                          title: items[i].title,
                          preview: items[i].preview,
                        )
                      : widget.controller.markArticleCompleted(
                          items[i].url,
                          title: items[i].title,
                          preview: items[i].preview,
                        ),
              onEditNote: () => _editArticleNote(items[i]),
            ),
            if (i != items.length - 1)
              Divider(
                height: 1,
                color: Colors.white.withValues(alpha: 0.05),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String description,
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.textMuted, size: 34),
          const SizedBox(height: 12),
          Text(
            context.uiText(title),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText(description),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 13,
              height: 1.5,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action,
          ],
        ],
      ),
    );
  }

  Widget _buildCompactEmpty(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Text(
        context.uiText(message),
        style: TextStyle(color: Colors.grey[400], height: 1.45),
      ),
    );
  }

  Future<void> _showCollectionEditor({WebCollection? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final emojiCtrl = TextEditingController(text: existing?.emoji ?? '📁');

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: Text(existing == null ? 'Tạo nhóm mới' : 'Sửa nhóm'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _dialogField(
                  controller: titleCtrl,
                  label: 'Tên nhóm',
                  hint: 'Ví dụ: IELTS Reading',
                ),
                const SizedBox(height: 12),
                _dialogField(
                  controller: descCtrl,
                  label: 'Mô tả',
                  hint: 'Mục đích của nhóm này',
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                _dialogField(
                  controller: emojiCtrl,
                  label: 'Emoji',
                  hint: '📁 hoặc 🪷 hoặc 🇬🇧',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tên nhóm không được để trống')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(existing == null ? 'Tạo' : 'Lưu'),
            ),
          ],
        );
      },
    );

    if (shouldSave == true) {
      await widget.controller.createOrUpdateUserCollection(
        id: existing?.id,
        title: titleCtrl.text,
        description: descCtrl.text,
        emoji: emojiCtrl.text,
        links: existing?.links ?? const [],
      );
    }
  }

  Future<void> _showLinkEditorForQuickCollection() async {
    final collections = widget.controller.userCollections;
    if (collections.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hãy tạo ít nhất 1 nhóm trước đã')),
      );
      return;
    }

    String selectedId = collections.first.id;
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF151B26),
              title: const Text('Thêm link vào nhóm'),
              titleTextStyle: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              content: SizedBox(
                width: 460,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: selectedId,
                      dropdownColor: const Color(0xFF151B26),
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Nhóm đích'),
                      items: collections
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(context.uiText('${c.emoji} ${c.title}')),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setLocalState(() => selectedId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    _dialogField(
                      controller: titleCtrl,
                      label: 'Tên link',
                      hint: 'Ví dụ: Bài đọc 01',
                    ),
                    const SizedBox(height: 12),
                    _dialogField(
                      controller: urlCtrl,
                      label: 'URL',
                      hint: 'https://...',
                    ),
                    const SizedBox(height: 12),
                    _dialogField(
                      controller: noteCtrl,
                      label: 'Ghi chú',
                      hint: 'Nếu cần',
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Huỷ'),
                ),
                FilledButton(
                  onPressed: () {
                    if (urlCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Bạn cần nhập URL')),
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Thêm link'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldSave == true) {
      final added = await widget.controller.addLinkToUserCollection(
        collectionId: selectedId,
        title: titleCtrl.text,
        url: urlCtrl.text,
        note: noteCtrl.text,
      );
      if (mounted && !added) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link này đã có trong nhóm rồi')),
        );
      }
    }
  }

  Future<void> _showLinkEditor({required String collectionId}) async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController(
      text: widget.controller.currentUrl,
    );
    final noteCtrl = TextEditingController();

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: const Text('Thêm link vào nhóm'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _dialogField(
                  controller: titleCtrl,
                  label: 'Tên link',
                  hint: 'Ví dụ: Lesson 12',
                ),
                const SizedBox(height: 12),
                _dialogField(
                  controller: urlCtrl,
                  label: 'URL',
                  hint: 'https://...',
                ),
                const SizedBox(height: 12),
                _dialogField(
                  controller: noteCtrl,
                  label: 'Ghi chú',
                  hint: 'Nếu cần',
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () {
                if (urlCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bạn cần nhập URL')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Thêm'),
            ),
          ],
        );
      },
    );

    if (shouldSave == true) {
      final added = await widget.controller.addLinkToUserCollection(
        collectionId: collectionId,
        title: titleCtrl.text,
        url: urlCtrl.text,
        note: noteCtrl.text,
      );
      if (mounted && !added) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link này đã có trong nhóm rồi')),
        );
      }
    }
  }

  Future<void> _showCollectionSheet(WebCollection collection) async {
    await showAppGlassModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final currentCollection = collection.isPreset
                ? collection
                : widget.controller.userCollections.firstWhere(
                    (c) => c.id == collection.id,
                    orElse: () => collection,
                  );
            final isPinned =
                widget.controller.isCollectionPinned(currentCollection.id);
            final canSaveCurrentPage = !currentCollection.isPreset &&
                widget.controller.currentUrl.isNotEmpty &&
                widget.controller.state == WebReaderState.ready;

            return FractionallySizedBox(
              heightFactor: 0.85,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          currentCollection.emoji,
                          style: const TextStyle(fontSize: 28),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.uiText(currentCollection.title),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.uiText(currentCollection.description),
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.uiText(
                            isPinned ? 'Bỏ ghim' : 'Ghim bộ sưu tập',
                          ),
                          onPressed: () async {
                            await widget.controller
                                .toggleCollectionPin(currentCollection.id);
                            if (mounted) setModalState(() {});
                          },
                          icon: Icon(
                            isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                            color: isPinned ? Colors.amber : Colors.white70,
                          ),
                        ),
                        if (!currentCollection.isPreset)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: context.uiText('Thêm link'),
                                onPressed: () async {
                                  await _showLinkEditor(
                                      collectionId: currentCollection.id);
                                  if (mounted) setModalState(() {});
                                },
                                icon: const Icon(Icons.add_link,
                                    color: Colors.white),
                              ),
                              IconButton(
                                tooltip: context.uiText('Sửa nhóm'),
                                onPressed: () async {
                                  await _showCollectionEditor(
                                      existing: currentCollection);
                                  if (mounted) setModalState(() {});
                                },
                                icon: const Icon(Icons.edit_outlined,
                                    color: Colors.white),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.07)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded,
                              size: 18, color: Colors.blue[200]),
                          const SizedBox(width: 8),
                          Text(
                            context.uiText('${currentCollection.linkCount} liên kết'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            currentCollection.isPreset
                                ? 'Preset của app'
                                : 'Link do bạn thêm sẽ được lưu lại',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canSaveCurrentPage) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () async {
                            final added = await widget.controller
                                .addCurrentPageToUserCollection(
                                    currentCollection.id);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.uiText(added
                                      ? 'Đã lưu trang hiện tại vào nhóm "${currentCollection.title}"'
                                      : 'Trang này đã có sẵn trong nhóm "${currentCollection.title}"'),
                                ),
                              ),
                            );
                            setModalState(() {});
                          },
                          icon: const Icon(Icons.playlist_add),
                          label: const Text('Lưu trang hiện tại vào nhóm này'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Expanded(
                      child: currentCollection.links.isEmpty
                          ? _buildEmptyState(
                              icon: Icons.link_off,
                              title: 'Nhóm này chưa có liên kết',
                              description:
                                  'Thêm URL đầu tiên để dùng nhóm này như lối vào nhanh cho Web Reader.',
                              action: currentCollection.isPreset
                                  ? null
                                  : FilledButton.icon(
                                      onPressed: () async {
                                        await _showLinkEditor(
                                            collectionId: currentCollection.id);
                                        if (mounted) setModalState(() {});
                                      },
                                      icon: const Icon(Icons.add_link),
                                      label: const Text('Thêm liên kết'),
                                    ),
                            )
                          : ListView.separated(
                              itemCount: currentCollection.links.length,
                              separatorBuilder: (_, __) => Divider(
                                height: 1,
                                color: Colors.white.withValues(alpha: 0.06),
                              ),
                              itemBuilder: (context, index) {
                                final link = currentCollection.links[index];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 4),
                                  leading: CircleAvatar(
                                    radius: 20,
                                    backgroundColor: Colors.white12,
                                    child: Text(
                                      currentCollection.emoji,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                  title: Text(
                                    link.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text(
                                        link.domain,
                                        style: TextStyle(
                                          color: Colors.blue[200],
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (link.note.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          link.note,
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 12,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  trailing: currentCollection.isPreset
                                      ? const Icon(Icons.open_in_new,
                                          color: Colors.white54, size: 18)
                                      : IconButton(
                                          tooltip: context.uiText('Xoá link'),
                                          onPressed: () async {
                                            await widget.controller
                                                .removeLinkFromUserCollection(
                                              collectionId: currentCollection.id,
                                              linkId: link.id,
                                            );
                                            if (mounted) setModalState(() {});
                                          },
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.white70,
                                          ),
                                        ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    widget.onNavigate(link.url);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteCollection(WebCollection collection) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: const Text('Xoá nhóm này?'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: Text(
            context.uiText('Nhóm "${collection.title}" sẽ bị xoá, nhưng các preset mặc định và lịch sử duyệt sẽ không bị ảnh hưởng.'),
            style: TextStyle(color: Colors.grey[300], height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Xoá'),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true) {
      await widget.controller.deleteUserCollection(collection.id);
    }
  }

  Future<void> _confirmClearHistory() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: const Text('Xoá lịch sử duyệt?'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: Text(
            'Chỉ xoá lịch sử duyệt Web Reader. Bookmark và các bộ sưu tập của bạn vẫn được giữ nguyên.',
            style: TextStyle(color: Colors.grey[300], height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Xoá lịch sử'),
            ),
          ],
        );
      },
    );

    if (shouldClear == true) {
      await widget.controller.clearHistory();
    }
  }

  Future<void> _editArticleNote(WebHistoryEntry entry) async {
    final noteCtrl = TextEditingController(
      text: widget.controller.articleNote(entry.url),
    );

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: const Text('Ghi chú bài đọc'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title.isNotEmpty ? entry.title : entry.url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey[300], height: 1.45),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 10,
                  minLines: 6,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    'Ghi chú của bạn',
                    hint: 'Lưu tóm tắt, nhận xét, từ khoá, hoặc trích đoạn quan trọng...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (widget.controller.hasArticleNote(entry.url))
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                child: const Text('Xoá ghi chú'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'studio'),
              child: const Text('Mở trong Text Studio'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'save'),
              child: const Text('Lưu ghi chú'),
            ),
          ],
        );
      },
    );

    if (action == null || !mounted) return;

    if (action == 'delete') {
      await widget.controller.saveArticleNote(entry.url, '', title: entry.title);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xoá ghi chú bài đọc')),
      );
      return;
    }

    if (action == 'studio') {
      final noteText = noteCtrl.text.trim().isEmpty
          ? widget.controller.articleNote(entry.url)
          : noteCtrl.text.trim();
      if (noteText.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bài này chưa có ghi chú để mở')),
        );
        return;
      }
      context.read<TextProvider>().loadFromString(
            noteText,
            title: context.uiText(
            'Ghi chú · ${entry.title.isEmpty ? entry.url : entry.title}',
          ),
          );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã mở ghi chú trong Text Studio')),
      );
      return;
    }

    await widget.controller.saveArticleNote(
      entry.url,
      noteCtrl.text,
      title: entry.title,
      preview: entry.preview,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          noteCtrl.text.trim().isEmpty
              ? 'Đã xoá ghi chú bài đọc'
              : 'Đã lưu ghi chú cho bài đọc này',
        ),
      ),
    );
  }

  Widget _dialogField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: _inputDecoration(label, hint: hint),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: context.uiText(label),
      hintText: hint == null ? null : context.uiText(hint),
      labelStyle: TextStyle(color: Colors.grey[300]),
      hintStyle: TextStyle(color: Colors.grey[600]),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF64B5F6)),
      ),
    );
  }

  String _domain(String url) {
    try {
      return Uri.parse(url).host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: Colors.blue[200]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.uiText(title),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.uiText(subtitle),
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

class _DraftCard extends StatelessWidget {
  final WebExtractionDraft draft;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const _DraftCard({
    required this.draft,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final selectedCount = draft.candidates.where((c) => c.selected).length;
    final readyCount = draft.candidates.where((c) => c.isImportReady).length;
    final phraseCount = draft.candidates.where((c) => c.isPhrase).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  draft.sourceLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.uiText('Xoá nháp'),
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline,
                    color: Colors.white70, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            draft.fromSelection ? 'Nguồn: đoạn đã chọn' : 'Nguồn: cả bài web',
            style: TextStyle(color: Colors.grey[400], fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(icon: Icons.inventory_2_outlined, label: '${draft.candidates.length} mục'),
              _InfoChip(icon: Icons.done_all, label: '$selectedCount đã chọn'),
              _InfoChip(icon: Icons.verified_outlined, label: '$readyCount ready'),
              _InfoChip(icon: Icons.short_text, label: '$phraseCount phrase'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            draft.candidates.isEmpty
                ? 'Nháp này chưa có dữ liệu.'
                : draft.candidates.first.sampleContext,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.uiText(
                    'Cập nhật ${context.uiText(_HistoryTile._formatVisitedAt(draft.updatedAt))}',
                  ),
                  style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
                ),
              ),
              TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.folder_open, size: 18),
                label: const Text('Mở nháp'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  final WebHistoryEntry entry;
  final String notePreview;
  final bool isLastOpened;
  final bool isPinned;
  final bool hasNote;
  final bool isCompleted;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onToggleCompleted;
  final VoidCallback onEditNote;

  const _ResumeCard({
    required this.entry,
    required this.notePreview,
    required this.isLastOpened,
    required this.isPinned,
    required this.hasNote,
    required this.isCompleted,
    required this.onTap,
    required this.onTogglePin,
    required this.onToggleCompleted,
    required this.onEditNote,
  });

  @override
  Widget build(BuildContext context) {
    final progress = entry.progress.clamp(0.0, 1.0).toDouble();
    final showProgress = progress > 0.01;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: isLastOpened
                      ? Icons.history_toggle_off
                      : (isCompleted ? Icons.check_circle_outline : Icons.menu_book),
                  label: isLastOpened
                      ? 'Lần mở gần nhất'
                      : (isCompleted ? 'Đã đọc xong' : 'Đang đọc dở'),
                ),
                _InfoChip(
                  icon: Icons.language,
                  label: _HistoryTile._domain(entry.url),
                ),
                if (isPinned)
                  const _InfoChip(
                    icon: Icons.push_pin,
                    label: 'Đã ghim',
                  ),
                if (hasNote)
                  const _InfoChip(
                    icon: Icons.sticky_note_2_outlined,
                    label: 'Có ghi chú',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              entry.title.isNotEmpty ? entry.title : entry.url,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
            if (entry.preview.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                entry.preview.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
            if (notePreview.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF64B5F6).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF64B5F6).withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  notePreview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.blue[100],
                    fontSize: 12.3,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (showProgress) ...[
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(999),
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation(
                  progress >= 0.98 ? Colors.greenAccent : const Color(0xFF64B5F6),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    context.uiText('Tiến độ ~ ${entry.progressPercent}%'),
                    style: TextStyle(
                      color: Colors.blue[200],
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    context.uiText(
                      _HistoryTile._formatVisitedAt(entry.effectiveReadAt),
                    ),
                    style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
                  ),
                ],
              ),
            ] else ...[
              Text(
                context.uiText(
                  'Mới mở · ${context.uiText(_HistoryTile._formatVisitedAt(entry.effectiveReadAt))}',
                ),
                style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(isCompleted ? 'Mở lại bài' : 'Tiếp tục đọc'),
                ),
                OutlinedButton.icon(
                  onPressed: onTogglePin,
                  icon: Icon(
                    isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                    size: 18,
                  ),
                  label: Text(isPinned ? 'Bỏ ghim' : 'Ghim bài'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onToggleCompleted,
                  icon: Icon(
                    isCompleted ? Icons.restart_alt : Icons.check_circle_outline,
                    size: 18,
                  ),
                  label: Text(isCompleted ? 'Đọc lại' : 'Đọc xong'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isCompleted
                        ? (Colors.orange[200] ?? Colors.orangeAccent)
                        : (Colors.green[200] ?? Colors.greenAccent),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onEditNote,
                  icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                  label: Text(hasNote ? 'Sửa ghi chú' : 'Thêm ghi chú'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue[100],
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  final WebCollection collection;
  final bool allowManage;
  final bool isPinned;
  final VoidCallback onTogglePin;
  final VoidCallback onOpen;
  final ValueChanged<String> onNavigate;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAddLink;

  /// CURATED-001 — mục quản trị đề xuất: chip "Đề xuất", huy hiệu "Mới",
  /// menu Ẩn / Lưu vào nhóm của tôi.
  final bool isCurated;
  final bool isNew;
  final VoidCallback? onHide;
  final VoidCallback? onCopyToMine;

  const _CollectionCard({
    required this.collection,
    required this.allowManage,
    required this.isPinned,
    required this.onTogglePin,
    required this.onOpen,
    required this.onNavigate,
    this.onEdit,
    this.onDelete,
    this.onAddLink,
    this.isCurated = false,
    this.isNew = false,
    this.onHide,
    this.onCopyToMine,
  });

  @override
  Widget build(BuildContext context) {
    final previewLinks = collection.links.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(collection.emoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      collection.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      collection.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.uiText(
                  isPinned ? 'Bỏ ghim' : 'Ghim bộ sưu tập',
                ),
                visualDensity: VisualDensity.compact,
                onPressed: onTogglePin,
                icon: Icon(
                  isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: isPinned ? Colors.amber : Colors.white70,
                ),
              ),
              if (isCurated)
                PopupMenuButton<String>(
                  tooltip: context.uiText('Tác vụ đề xuất'),
                  color: const Color(0xFF151B26),
                  icon: const Icon(Icons.more_vert, color: Colors.white70),
                  onSelected: (value) {
                    if (value == 'copy') onCopyToMine?.call();
                    if (value == 'hide') onHide?.call();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                        value: 'copy', child: Text('Lưu vào nhóm của tôi')),
                    PopupMenuItem(value: 'hide', child: Text('Ẩn đề xuất này')),
                  ],
                ),
              if (allowManage)
                PopupMenuButton<String>(
                  color: const Color(0xFF151B26),
                  icon: const Icon(Icons.more_vert, color: Colors.white70),
                  onSelected: (value) {
                    switch (value) {
                      case 'add':
                        onAddLink?.call();
                        break;
                      case 'edit':
                        onEdit?.call();
                        break;
                      case 'delete':
                        onDelete?.call();
                        break;
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'add', child: Text('Thêm link')),
                    PopupMenuItem(value: 'edit', child: Text('Sửa nhóm')),
                    PopupMenuItem(value: 'delete', child: Text('Xoá nhóm')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: Icons.link,
                label: '${collection.linkCount} link',
              ),
              if (isNew)
                const _InfoChip(icon: Icons.fiber_new_rounded, label: 'Mới'),
              _InfoChip(
                icon: isCurated
                    ? Icons.campaign_outlined
                    : (collection.isPreset ? Icons.lock_outline : Icons.edit),
                label: isCurated
                    ? 'Đề xuất'
                    : (collection.isPreset ? 'Preset' : 'Tuỳ biến'),
              ),
              if (isPinned)
                const _InfoChip(
                  icon: Icons.push_pin,
                  label: 'Đã ghim',
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (previewLinks.isEmpty)
            Text(
              'Chưa có link nào trong nhóm này.',
              style: TextStyle(color: Colors.grey[500], fontSize: 12.5),
            )
          else
            ...previewLinks.map(
              (link) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => onNavigate(link.url),
                  borderRadius: BorderRadius.circular(12),
                  child: Ink(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.open_in_new,
                            size: 16, color: Colors.white70),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                link.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                link.domain,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.blue[200],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.view_list_rounded, size: 18),
              label: Text(
                context.uiText(collection.linkCount > previewLinks.length
                    ? 'Xem tất cả ${collection.linkCount} link'
                    : 'Mở chi tiết nhóm'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: 6),
          Text(
            context.uiText(label),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FeedChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? TabPalette.read.color.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? const Color(0xFF64B5F6).withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          context.uiText(label),
          style: TextStyle(
            color: selected ? const Color(0xFF90CAF9) : Colors.white70,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final WebHistoryEntry entry;
  final String notePreview;
  final bool isPinned;
  final bool hasNote;
  final bool isCompleted;
  final bool isRecent;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onToggleCompleted;
  final VoidCallback onEditNote;

  const _HistoryTile({
    required this.entry,
    required this.notePreview,
    required this.isPinned,
    required this.hasNote,
    required this.isCompleted,
    required this.isRecent,
    required this.onTap,
    required this.onTogglePin,
    required this.onToggleCompleted,
    required this.onEditNote,
  });

  @override
  Widget build(BuildContext context) {
    final progress = entry.progress.clamp(0.0, 1.0).toDouble();
    final showProgress = progress > 0.01;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.language, color: Colors.white70, size: 18),
      ),
      title: Text(
        entry.title.isNotEmpty ? entry.title : entry.url,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _domain(entry.url),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.blue[200], fontSize: 12),
            ),
            if (entry.preview.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                entry.preview.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey[400], fontSize: 11.8),
              ),
            ],
            if (notePreview.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                context.uiText('📝 $notePreview'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.blue[100], fontSize: 11.8),
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (isPinned)
                  const _InfoChip(icon: Icons.push_pin, label: 'Đã ghim'),
                if (hasNote)
                  const _InfoChip(
                    icon: Icons.sticky_note_2_outlined,
                    label: 'Có ghi chú',
                  ),
                if (isCompleted)
                  const _InfoChip(
                      icon: Icons.check_circle_outline, label: 'Đã xong')
                else if (showProgress)
                  _InfoChip(
                    icon: Icons.menu_book,
                    label: 'Đang đọc ${entry.progressPercent}%',
                  )
                else if (isRecent)
                  const _InfoChip(
                      icon: Icons.history_toggle_off, label: 'Mới mở'),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.uiText(_formatVisitedAt(entry.effectiveReadAt)),
                    style: TextStyle(color: Colors.grey[500], fontSize: 11.5),
                  ),
                ),
                if (showProgress)
                  Text(
                    context.uiText('${entry.progressPercent}%'),
                    style: TextStyle(
                      color: Colors.blue[200],
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            if (showProgress) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(999),
                backgroundColor: Colors.white10,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Color(0xFF64B5F6)),
              ),
            ],
          ],
        ),
      ),
      trailing: PopupMenuButton<String>(
        color: const Color(0xFF151B26),
        icon: const Icon(Icons.more_horiz, size: 18, color: Colors.white54),
        onSelected: (value) {
          switch (value) {
            case 'pin':
              onTogglePin();
              break;
            case 'complete':
              onToggleCompleted();
              break;
            case 'note':
              onEditNote();
              break;
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'pin',
            child: Text(isPinned ? 'Bỏ ghim bài này' : 'Ghim bài này'),
          ),
          PopupMenuItem(
            value: 'complete',
            child: Text(
              isCompleted ? 'Đánh dấu chưa đọc xong' : 'Đánh dấu đọc xong',
            ),
          ),
          PopupMenuItem(
            value: 'note',
            child: Text(hasNote ? 'Sửa ghi chú bài này' : 'Thêm ghi chú bài này'),
          ),
        ],
      ),
      onTap: onTap,
    );
  }

  static String _domain(String url) {
    try {
      return Uri.parse(url).host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }

  static String _formatVisitedAt(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    if (diff.inDays < 1) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    final day = time.day.toString().padLeft(2, '0');
    final month = time.month.toString().padLeft(2, '0');
    return '$day/$month/${time.year}';
  }
}
