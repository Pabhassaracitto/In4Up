import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/collection.dart';
import 'package:in4up/features/tipitaka/models/reader_appearance.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/screens/reader_screen.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_language_resolver.dart';
import 'package:in4up/features/tipitaka/services/scroll_sync.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_markup.dart';

class TipitakaWorkspaceTab {
  final TipitakaBook book;
  final String title;
  final int? initialSegmentId;
  final String? instanceId;

  const TipitakaWorkspaceTab({
    required this.book,
    required this.title,
    this.initialSegmentId,
    this.instanceId,
  });

  String get id => [
        book.id,
        initialSegmentId ?? 'all',
        if (instanceId != null) instanceId,
      ].join(':');
}

/// Obsidian-style reading workspace. A tab is mounted on first activation and
/// then kept mounted while hidden, so loaded pages, scroll offsets, selections,
/// and TTS cursors survive tab changes. Split view reveals a second mounted tab.
typedef TipitakaWorkspaceReaderBuilder = Widget Function(
  BuildContext context,
  TipitakaWorkspaceTab tab,
);

class TipitakaWorkspaceScreen extends StatefulWidget {
  final TipitakaWorkspaceTab initialTab;
  final List<TipitakaWorkspaceTab> additionalTabs;
  final TipitakaWorkspaceReaderBuilder? readerBuilder;

  const TipitakaWorkspaceScreen({
    super.key,
    required this.initialTab,
    this.additionalTabs = const [],
    this.readerBuilder,
  });

  @override
  State<TipitakaWorkspaceScreen> createState() =>
      _TipitakaWorkspaceScreenState();
}

class _TipitakaWorkspaceScreenState extends State<TipitakaWorkspaceScreen> {
  late final List<TipitakaWorkspaceTab> _tabs = [
    widget.initialTab,
    for (final tab in widget.additionalTabs)
      if (tab.id != widget.initialTab.id) tab,
  ];
  int _primaryIndex = 0;
  int? _secondaryIndex;
  bool _split = false;
  int _tabInstanceCounter = 0;
  final Set<String> _visitedTabIds = <String>{};
  final TipitakaScrollSyncController _scrollSync =
      TipitakaScrollSyncController();

  @override
  void initState() {
    super.initState();
    _visitedTabIds.add(_tabs.first.id);
  }

  @override
  void dispose() {
    _scrollSync.dispose();
    super.dispose();
  }

  /// PSRC-159: catalogue/outline titles must use an imported translation,
  /// not the raw app UI locale (which commonly has no pack installed).
  Future<String> _catalogLanguage() async {
    final uiLanguage = Localizations.localeOf(context).languageCode;
    final db = await TipitakaDb.openReady();
    // TIPI-PERF-01: cached language set — no full-canon count/probe per call.
    final languages = await TipitakaDb.availableLanguages(db);
    return resolveTipitakaDisplayLanguage(
      availableLanguages: languages,
      preferredLanguage: TipitakaReaderAppearance.instance.primaryLanguage,
      uiLanguage: uiLanguage,
    );
  }

  bool get _canSyncEditions {
    final secondary = _secondaryIndex;
    if (!_split || secondary == null) return false;
    final left = _tabs[_primaryIndex].book.catalogIndex;
    final right = _tabs[secondary].book.catalogIndex;
    return left.parallelFamilyCode == right.parallelFamilyCode &&
        _tabs[_primaryIndex].book.id != _tabs[secondary].book.id;
  }

  Future<void> _openParallelEdition(TipitakaWorkspaceTab source) async {
    try {
      final language = await _catalogLanguage();
      final db = await TipitakaDb.openReady();
      final book = await TipitakaDb.getParallelBook(
        db,
        source.book,
        languageCode: language,
      );
      if (!mounted) return;
      if (book == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Không tìm thấy bản đối chiếu cho sách này.'))),
        );
        return;
      }
      int? targetSegmentId;
      if (source.initialSegmentId != null) {
        final order = await TipitakaDb.getSegmentOrderIndex(
          db,
          source.initialSegmentId!,
        );
        if (order != null) {
          targetSegmentId = (await TipitakaDb.getSegmentAtOrder(db, book.id, order))?.id;
        }
      }
      final tab = TipitakaWorkspaceTab(
        book: book,
        title: book.displayTitle(language),
        initialSegmentId: targetSegmentId,
      );
      final existing = _tabs.indexWhere((item) => item.id == tab.id);
      setState(() {
        final sourceIndex = _tabs.indexWhere((item) => item.id == source.id);
        final targetIndex = existing >= 0 ? existing : _tabs.length;
        if (existing < 0) _tabs.add(tab);
        _visitedTabIds.add(_tabs[targetIndex].id);
        _primaryIndex = sourceIndex < 0 ? _primaryIndex : sourceIndex;
        _secondaryIndex = targetIndex;
        _split = true;
        _scrollSync.enabled = true;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Không thể mở bản đối chiếu: $error'))),
      );
    }
  }

  void _openTab(TipitakaWorkspaceTab tab) {
    final existing = _tabs.indexWhere((item) => item.id == tab.id);
    setState(() {
      final previous = _primaryIndex;
      if (existing >= 0) {
        _primaryIndex = existing;
      } else {
        _tabs.add(tab);
        _primaryIndex = _tabs.length - 1;
      }
      _visitedTabIds.add(_tabs[_primaryIndex].id);
      if (_tabs.length > 1 && previous != _primaryIndex) {
        _secondaryIndex = previous;
      }
    });
  }

  /// Keeps a separate reading instance of the current book and starting point.
  /// Repeated taps intentionally create independent tabs, while each reader is
  /// still mounted only after first activation to avoid eagerly loading every
  /// added book into memory.
  void _duplicateTab(TipitakaWorkspaceTab source) {
    _openTab(
      TipitakaWorkspaceTab(
        book: source.book,
        title: source.title,
        initialSegmentId: source.initialSegmentId,
        instanceId: 'copy-${++_tabInstanceCounter}',
      ),
    );
  }

  void _selectPrimary(int index) {
    if (index == _primaryIndex) return;
    setState(() {
      _visitedTabIds.add(_tabs[index].id);
      if (_split && index == _secondaryIndex) {
        _secondaryIndex = _primaryIndex;
      }
      _primaryIndex = index;
    });
  }

  void _toggleSplit() {
    if (_tabs.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Mở thêm một bài để dùng chế độ chia đôi.')),
        ),
      );
      return;
    }
    setState(() {
      _split = !_split;
      if (!_split) _scrollSync.enabled = false;
      if (_split && (_secondaryIndex == null || _secondaryIndex == _primaryIndex)) {
        _secondaryIndex = _primaryIndex == 0 ? 1 : 0;
        _visitedTabIds.add(_tabs[_secondaryIndex!].id);
      }
    });
  }

  void _closeTab(int index) {
    if (_tabs.length == 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      final oldPrimary = _primaryIndex;
      final oldSecondary = _secondaryIndex;
      _visitedTabIds.remove(_tabs[index].id);
      _tabs.removeAt(index);

      if (index < oldPrimary) {
        _primaryIndex = oldPrimary - 1;
      } else if (index == oldPrimary) {
        _primaryIndex = index.clamp(0, _tabs.length - 1).toInt();
      }

      if (oldSecondary != null) {
        if (index < oldSecondary) {
          _secondaryIndex = oldSecondary - 1;
        } else if (index == oldSecondary) {
          _secondaryIndex = null;
        }
      }
      if (_tabs.length < 2) {
        _split = false;
        _scrollSync.enabled = false;
        _secondaryIndex = null;
      } else if (_split &&
          (_secondaryIndex == null || _secondaryIndex == _primaryIndex)) {
        _secondaryIndex = _primaryIndex == 0 ? 1 : 0;
      }
      _visitedTabIds.add(_tabs[_primaryIndex].id);
      if (_split && _secondaryIndex != null) {
        _visitedTabIds.add(_tabs[_secondaryIndex!].id);
      }
    });
  }

  Future<void> _showBookPicker() async {
    try {
      final language = await _catalogLanguage();
      final db = await TipitakaDb.openReady();
      final collections = await TipitakaDb.getCollections(db);
      final groups = <TipitakaCollection, List<TipitakaBook>>{};
      for (final collection in collections) {
        groups[collection] = await TipitakaDb.getBooksByCollection(
          db,
          collection.id,
          languageCode: language,
        );
      }
      if (!mounted) return;
      final selected = await showAppGlassModalSheet<TipitakaBook>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: .82,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    context.uiText('Mở bài trong tab mới'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                for (final entry in groups.entries)
                  ExpansionTile(
                    title: Text(_collectionTitle(entry.key, language)),
                    children: [
                      for (final book in entry.value)
                        ListTile(
                          leading: const Icon(Icons.article_outlined),
                          title: Text(book.displayTitle(language)),
                          onTap: () => Navigator.pop(context, book),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
      if (selected != null) {
        await _showOutlinePicker(selected, language);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Không thể mở danh mục: $error'))),
      );
    }
  }

  Future<void> _showOutlinePicker(
    TipitakaBook book,
    String language,
  ) async {
    final db = await TipitakaDb.openReady();
    final outline = await TipitakaDb.getBookOutline(db, book.id);
    if (!mounted) return;
    if (outline.isEmpty) {
      _openTab(
        TipitakaWorkspaceTab(
          book: book,
          title: book.displayTitle(language),
        ),
      );
      return;
    }

    final selectedId = await showAppGlassModalSheet<int>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .82,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(context.uiText('Đọc toàn bộ nhóm/bộ')),
                subtitle: Text(book.displayTitle(language)),
                onTap: () => Navigator.pop(context, -1),
              ),
              const Divider(),
              for (var index = 0; index < outline.length; index++)
                ListTile(
                  leading: Text(context.uiText('${index + 1}')),
                  title: Text(_outlineTitle(outline[index], language, index)),
                  onTap: () => Navigator.pop(context, outline[index].id),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selectedId == null) return;
    final selectedIndex = selectedId < 0
        ? -1
        : outline.indexWhere((item) => item.id == selectedId);
    final selected = selectedIndex < 0 ? null : outline[selectedIndex];
    _openTab(
      TipitakaWorkspaceTab(
        book: book,
        title: selected == null
            ? book.displayTitle(language)
            : _outlineTitle(selected, language, selectedIndex),
        initialSegmentId: selected?.id,
      ),
    );
  }

  String _outlineTitle(
    TipitakaSegment segment,
    String language,
    int index,
  ) {
    var text = segment.translationFor(language).trim();
    if (text.isEmpty) text = segment.canonicalPaliText.trim();
    if (text.isEmpty) text = segment.firstTranslation?.value.trim() ?? '';
    text = cleanTipitakaText(text).replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.isEmpty ? '${index + 1}. ${context.uiText('Mục chưa có tiêu đề')}' : text;
  }

  String _collectionTitle(TipitakaCollection collection, String language) =>
      collection.displayTitle(language);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.uiText('Không gian đọc Tipiṭaka')),
        actions: [
          IconButton(
            onPressed: _showBookPicker,
            tooltip: context.uiText('Mở bài trong tab mới'),
            icon: const Icon(Icons.add),
          ),
          IconButton(
            key: const ValueKey('tipitaka-toggle-split'),
            onPressed: _toggleSplit,
            tooltip: context.uiText('Chia đôi màn hình'),
            icon: Icon(_split ? Icons.vertical_split : Icons.view_sidebar_outlined),
          ),
          if (_canSyncEditions)
            IconButton(
              key: const ValueKey('tipitaka-toggle-scroll-sync'),
              onPressed: () => setState(() {
                _scrollSync.enabled = !_scrollSync.enabled;
              }),
              tooltip: context.uiText('Đồng bộ cuộn hai ấn bản'),
              icon: Icon(
                _scrollSync.enabled ? Icons.sync : Icons.sync_disabled,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildTabStrip(context),
          const Divider(height: 1),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => _buildPanes(constraints),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabStrip(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        itemCount: _tabs.length,
        itemBuilder: (context, index) {
          final selected = index == _primaryIndex;
          final secondary = _split && index == _secondaryIndex;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Material(
              color: selected
                  ? Theme.of(context).colorScheme.primaryContainer
                  : secondary
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: ValueKey('tipitaka-tab-${_tabs[index].id}'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => _selectPrimary(index),
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      if (secondary) const Icon(Icons.looks_two_outlined, size: 16),
                      if (secondary) const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Text(
                          _tabs[index].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        key: ValueKey('tipitaka-duplicate-tab-${_tabs[index].id}'),
                        visualDensity: VisualDensity.compact,
                        tooltip: context.uiText('Nhân đôi tab'),
                        onPressed: () => _duplicateTab(_tabs[index]),
                        icon: const Icon(Icons.library_add_outlined, size: 16),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.uiText('Đóng tab'),
                        onPressed: () => _closeTab(index),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPanes(BoxConstraints constraints) {
    final secondary = _split ? _secondaryIndex : null;
    final half = constraints.maxWidth / 2;
    return Stack(
      children: [
        for (var index = 0; index < _tabs.length; index++)
          Positioned(
            left: index == _primaryIndex
                ? 0
                : index == secondary
                    ? half + .5
                    : 0,
            width: index == _primaryIndex
                ? (_split ? half - .5 : constraints.maxWidth)
                : index == secondary
                    ? half - .5
                    : constraints.maxWidth,
            top: 0,
            bottom: 0,
            child: Offstage(
              offstage: index != _primaryIndex && index != secondary,
              child: _visitedTabIds.contains(_tabs[index].id)
                  ? widget.readerBuilder?.call(context, _tabs[index]) ??
                      TipitakaReaderScreen(
                        key: ValueKey(
                          'tipitaka-workspace-${_tabs[index].id}',
                        ),
                        bookId: _tabs[index].book.id,
                        bookCode: _tabs[index].book.code,
                        bookName: _tabs[index].title,
                        book: _tabs[index].book,
                        initialSegmentId: _tabs[index].initialSegmentId,
                        embedded: true,
                        onOpenParallel: () =>
                            _openParallelEdition(_tabs[index]),
                        scrollSync: _canSyncEditions ? _scrollSync : null,
                      )
                  : const SizedBox.shrink(),
            ),
          ),
        if (_split)
          Positioned(
            left: half - .5,
            width: 1,
            top: 0,
            bottom: 0,
            child: ColoredBox(color: Theme.of(context).dividerColor),
          ),
      ],
    );
  }
}
