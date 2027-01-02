import 'dart:async';

import '../../learn_by_heart/screens/active_recall_screen.dart';
import '../../mascot/mascot_controller.dart';
import '../../mascot/mascot_bubble_visibility.dart';
import '../../mascot/mascot_intent_registry.dart';
import '../../mascot/shell_action_hub.dart';
import '../../../screens/ai_chat/ai_chat_screen.dart';
import '../../mascot/mascot_context_builder.dart';
import '../../mascot/mascot_dharma_guard.dart';
import '../../mascot/widgets/mascot_chat_sheet.dart';

import 'package:in4up/features/tts/widgets/reader_voice_tile.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/language/selection_text_trim.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';

import 'package:in4up/features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/reader_appearance.dart';
import 'package:in4up/features/tipitaka/models/highlight.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/models/word_difficulty.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_word_difficulty_store.dart';
import 'package:in4up/features/tipitaka/services/reading_position_store.dart';
import 'package:in4up/features/tipitaka/services/scroll_sync.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_language_resolver.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_learn_by_heart_service.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_markup.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_coverage.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_karaoke.dart';
import 'package:in4up/features/tipitaka/services/dpd_dictionary_service.dart';
import 'package:in4up/features/tipitaka/widgets/dpd_word_lookup_sheet.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_selectable_text.dart';
import 'package:in4up/features/tipitaka/widgets/tipitaka_word_lookup_sheet.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_lookup_target.dart';
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/services/dict_language_filter.dart';
import 'package:in4up/features/dictionary/services/dictionary_service.dart';
import 'package:in4up/features/dictionary/widgets/dictionary_selection_action.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_tts.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_worklist_service.dart';
import 'package:in4up/screens/read_mode/services/read_auto_scroll_policy.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/features/mascot/lipsync/widgets/sara_lip_sync_stage.dart';
import 'package:in4up/features/tipitaka/screens/download_screen.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:in4up/features/tts/tts_service.dart';

/// A continuous, paragraph-aligned Tipiṭaka reader, laid out like a book page
/// rather than a scroll of cards — the direction set by OpenTipitaka.
///
/// Highlights:
///  * one centred reading column (max ~800 px on wide screens), paragraphs
///    separated by hairlines instead of cards;
///  * immersive `SliverAppBar` that hides while scrolling down, with a thin
///    progress line measuring the *reading position* (not loaded rows);
///  * CSCD-aware layout: book/chapter/subhead/center headings, verse (`gatha`)
///    indentation, inline `hangnum` paragraph numbers, and edition page
///    markers (`<pb ed="M" n="…"/>` → “M …” chips);
///  * persistent display settings (display mode, primary translation
///    language, sepia/night surfaces, font scale) via
///    [TipitakaReaderAppearance];
///  * two-directional paging: jumping from the TOC into the middle of a book
///    can still page *backwards* to earlier paragraphs.
class TipitakaReaderScreen extends StatefulWidget {
  final int bookId;
  final String bookCode;
  final String bookName;
  final TipitakaBook? book;
  final int? initialSegmentId;
  final bool embedded;
  final VoidCallback? onOpenParallel;
  final TipitakaScrollSyncController? scrollSync;

  const TipitakaReaderScreen({
    super.key,
    required this.bookId,
    required this.bookCode,
    this.bookName = '',
    this.book,
    this.initialSegmentId,
    this.embedded = false,
    this.onOpenParallel,
    this.scrollSync,
  });

  @override
  State<TipitakaReaderScreen> createState() => _TipitakaReaderScreenState();
}

class _TipitakaReaderScreenState extends State<TipitakaReaderScreen> {
  static const _pageSize = 60;
  static int _globalTtsGeneration = 0;

  final _scrollController = ScrollController();
  final TipitakaReaderAppearance _appearance = TipitakaReaderAppearance.instance;
  List<TipitakaSegment> _segments = const [];
  int _totalCount = 0;
  int _loadedOffset = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _loadingPrevious = false;
  bool _hasMore = true;
  String? _error;
  Map<int, TipitakaHighlight> _highlights = const {};
  bool _applyingSyncedScroll = false;

  bool _hasPali = true;
  Set<String> _availableLanguages = const {};
  double _ttsSpeed = 1.0;
  bool _selectionSheetOpen = false;
  final _initialSegmentKey = GlobalKey();
  final GlobalKey _prependAnchorKey = GlobalKey();
  int? _prependAnchorSegmentId;
  late final TipitakaBook _worklistBook;
  late int? _requestedSegmentId;
  final TtsService _tts = TtsService();
  int? _speakingSegmentId;
  bool _readingArticle = false;
  int _ttsCursor = 0;
  // TPI-LEARN-002 F3 — karaoke K1: cụm từ đang phát + auto-follow (P1).
  TipitakaKaraoke? _karaoke;
  // TPI-LEARN-002 F5 — độ phủ từ đã biết (trên các đoạn đã tải) + ôn từ khó.
  TipitakaCoverage? _coverage;
  List<String> _coverageTokens = [];
  bool _reviewingWords = false;
  final GlobalKey _speakingSegmentKey = GlobalKey();
  DateTime? _manualScrollUntil;
  double _scrollProgress = 0;
  bool _restoreAttempted = false;
  double _lastSavedPixels = -1;
  DateTime _lastPositionSavedAt =
      DateTime.fromMillisecondsSinceEpoch(0);

  TipitakaDisplayVisibility get _displayVisibility =>
      TipitakaDisplayVisibility.resolve(
        mode: _appearance.displayMode,
        hasPali: _hasPali,
      );

  bool get _showPali => _displayVisibility.showPali;

  // Databases without an imported Pāli pack make "Pali only" meaningless;
  // fall through to translations so the reader is never blank.
  bool get _showPrimaryTranslation => _displayVisibility.showTranslation;

  bool get _showEnglishSecondary =>
      _showPrimaryTranslation &&
      _appearance.englishSecondary &&
      _appearance.primaryLanguage != 'en' &&
      _availableLanguages.contains('en');

  int get _previousSlot => _loadedOffset > 0 ? 1 : 0;

  int get _itemCount => _segments.length + 2 + _previousSlot;

  @override
  void initState() {
    super.initState();
    _ttsSpeed = _tts.speed;
    _requestedSegmentId = widget.initialSegmentId;
    _worklistBook = widget.book ??
        TipitakaBook(
          id: widget.bookId,
          collectionId: 0,
          code: widget.bookCode,
          namePali: widget.bookCode,
          nameEn: widget.bookName,
          nameVi: widget.bookName,
          orderIndex: 0,
        );
    _appearance.addListener(_onAppearanceChanged);
    TipitakaWordDifficultyStore.instance
        .addListener(_onWordLevelsChanged);
    unawaited(TipitakaWordDifficultyStore.instance.ensureLoaded());
    TipitakaDb.importRevision.addListener(_onDatabaseImportChanged);
    _appearance.ensureLoaded();
    _scrollController.addListener(_onScroll);
    widget.scrollSync?.addListener(_onSyncedScroll);
    _loadFirstPage();
  }

  @override
  void didUpdateWidget(covariant TipitakaReaderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollSync != widget.scrollSync) {
      oldWidget.scrollSync?.removeListener(_onSyncedScroll);
      widget.scrollSync?.addListener(_onSyncedScroll);
    }
  }

  @override
  void dispose() {
    // Final "Đọc tiếp" checkpoint before the screen tears down.
    if (_scrollController.hasClients && widget.bookId > 0 && !_loading) {
      TipitakaReadingPositions.save(
        widget.bookId,
        _scrollController.position.pixels,
        _totalCount,
      );
    }
    _appearance.removeListener(_onAppearanceChanged);
    TipitakaWordDifficultyStore.instance
        .removeListener(_onWordLevelsChanged);
    TipitakaDb.importRevision.removeListener(_onDatabaseImportChanged);
    widget.scrollSync?.removeListener(_onSyncedScroll);
    if (_readingArticle || _speakingSegmentId != null || _reviewingWords) {
      _globalTtsGeneration++;
      _tts.stop();
    }
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onAppearanceChanged() {
    if (mounted) setState(() {});
  }

  void _onWordLevelsChanged() {
    // A word's difficulty rating changed elsewhere (or finished loading) — repaint
    // the reader so colours stay in sync without reopening the book.
    // F5: độ phủ từ đã biết cũng đổi theo — recompute từ token đã cache.
    _refreshCoverage();
    if (mounted) setState(() {});
  }

  /// TPI-LEARN-002 F5 — độ phủ từ đã biết trên các đoạn ĐÃ TẢI (tăng dần
  /// khi cuộn). Token được cache theo đoạn nên recompute khi chấm từ chỉ
  /// là duyệt danh sách — rẻ, không tokenize lại.
  void _refreshCoverage() {
    if (_coverageTokens.isEmpty) {
      _coverage = null;
      return;
    }
    final store = TipitakaWordDifficultyStore.instance;
    _coverage = computeTipitakaCoverage(
      tokens: _coverageTokens,
      isKnown: (word) => store.levelFor(word) == DifficultyLevel.easy,
    );
  }

  List<String> _tokensOfSegments(List<TipitakaSegment> segments) {
    final out = <String>[];
    for (final segment in segments) {
      out.addAll(tipitakaContentTokens(segment.canonicalPaliText));
    }
    return out;
  }

  void _rateWord(String word, String language) =>
      _openWordRatingSheet(word, language);

  // TPI-LEARN-002 F9 (#23) — chọn NHIỀU từ để đánh giá (cụm danh từ, idioms,
  // từ nhiều âm tiết): long-press đặt neo, chạm token khác mở rộng dải,
  // nút xác nhận gộp token thành cụm rồi vào sheet chấm chuẩn (_rateWord).
  // Selection nằm trong reader state — sống qua rebuild của từng khối.
  _PhraseSelection? _phraseSel;

  void _phraseLongPress(int segmentId, String language, int tokenIndex) {
    SafeHaptics.selectionClick();
    setState(() {
      _phraseSel = _PhraseSelection(
        segmentId: segmentId,
        language: language,
        anchor: tokenIndex,
        focus: tokenIndex,
      );
    });
  }

  void _phraseTap(int tokenIndex) {
    final selection = _phraseSel;
    if (selection == null) return;
    setState(() {
      _phraseSel = _PhraseSelection(
        segmentId: selection.segmentId,
        language: selection.language,
        anchor: selection.anchor,
        focus: tokenIndex,
      );
    });
  }

  void _phraseCancel() {
    if (_phraseSel == null) return;
    setState(() => _phraseSel = null);
  }

  /// F9 (#23) — dọn selection rồi chấm cụm: key đi qua `normalizeTipitakaWord`
  /// (giữ khoảng trắng ⇒ phrase-key như tab Đọc) trong `_openWordRatingSheet`.
  void _phraseRate(String phrase, String language) {
    setState(() => _phraseSel = null);
    _rateWord(phrase, language);
  }

  void _openWordRatingSheet(String word, String language) {
    final store = TipitakaWordDifficultyStore.instance;
    final key = normalizeTipitakaWord(word);
    if (key.isEmpty || !mounted) return;
    final current = store.levelFor(key);
    // TPI-LEARN-002 F7 — danh sách ngôn ngữ có thể chấm: Pāli + các ngôn ngữ
    // bản dịch hiện có trong sách + English; luôn bao gồm ngôn ngữ của từ
    // đang được chấm (dù nó không nằm trong danh sách trên).
    final candidates = <String>{'pi'};
    for (final code in _availableLanguages) {
      if (code != 'pi') candidates.add(code);
    }
    candidates.add('en');
    if (language.isNotEmpty) candidates.add(language);
    final languageOptions = candidates.toList()..sort();
    String selectedLang =
        languageOptions.contains(language) ? language : 'pi';
    showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.uiText('Đánh giá độ khó từ'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  word,
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 12),
                // TPI-LEARN-002 F7 — chọn ngôn ngữ của từ được chấm (mặc định =
                // ngôn ngữ khối đang hiển thị; user có thể đổi nếu muốn).
                Row(
                  children: [
                    Text(context.uiText('Ngôn ngữ')),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<String>(
                        value: selectedLang,
                        isExpanded: true,
                        items: [
                          for (final code in languageOptions)
                            DropdownMenuItem(
                              value: code,
                              child: Text(tipitakaLanguageLabel(code)),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setSheetState(() => selectedLang = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    // 4 mức dùng chung toàn app (Đọc/PDF/Web/YouTube/wordlist)
                    // — chấm trong này hiện màu ở mọi tab, không còn enum riêng.
                    for (final level in DifficultyLevel.values)
                      _WordRatingButton(
                        level: level,
                        selected: current == level,
                        onTap: () async {
                          // Source links may open the reader without a full book.
                          // Resolve it before attaching provenance; never guess it.
                          TipitakaBook? book = widget.book;
                          if (book == null) {
                            try {
                              final db = await TipitakaDb.openReady();
                              book =
                                  await TipitakaDb.getBookById(db, widget.bookId);
                            } catch (_) {
                              // Keep the global rating even if lookup fails.
                            }
                          }
                          // F9 (#23) — truyền word THÔ: setLevel tự
                          // normalize bên trong, và khoảng trắng còn đó
                          // để nhận diện cụm → ghi forceType 'phrase'.
                          await store.setLevel(word, level,
                              language: selectedLang,
                              bookKey: book == null
                                  ? null
                                  : tipitakaVocabularyBookKey(book));
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                      ),
                  ],
                ),
                // THƯ-52 — chế độ chấm từ giữ nguyên "chạm = chấm độ khó",
                // nên đường TRA TỪ ở chế độ này nằm ngay trong sheet chấm:
                // một hành động phụ, không đổi cử chỉ cũ.
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.search),
                  title: Text(
                    context.uiText(
                      selectedLang == 'pi' || selectedLang == 'pli'
                          ? 'Look up in the Pāḷi dictionary'
                          : 'Tra từ điển',
                    ),
                  ),
                  subtitle: Text(word),
                  onTap: () async {
                    final lookupWord = word;
                    final lookupLanguage = selectedLang;
                    Navigator.of(ctx).pop();
                    await _openWordLookup(lookupWord, lookupLanguage);
                  },
                ),
                if (current != null) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () async {
                      await store.removeLevel(key);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.uiText('Xoá đánh giá')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onDatabaseImportChanged() {
    if (!mounted) return;
    if (_segments.isNotEmpty && _scrollController.hasClients) {
      final position = _scrollController.position;
      final progress = position.maxScrollExtent <= 0
          ? 0.0
          : (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0);
      final index = (progress * _segments.length)
          .floor()
          .clamp(0, _segments.length - 1)
          .toInt();
      _requestedSegmentId = _segments[index].id;
    }
    _loadFirstPage();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent > 0) {
      final progress =
          (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0).toDouble();
      if ((progress * 120).round() != (_scrollProgress * 120).round()) {
        setState(() => _scrollProgress = progress);
      }
    }
    _maybeSavePosition(position.pixels);
    if (!_applyingSyncedScroll && _segments.isNotEmpty) {
      final relative = position.maxScrollExtent <= 0
          ? 0.0
          : (position.pixels / position.maxScrollExtent).clamp(0.0, 1.0);
      widget.scrollSync?.publish(
        bookId: widget.bookId,
        order: _loadedOffset + (relative * _segments.length).floor(),
      );
    }
    if (_loadingMore || !_hasMore) return;
    if (position.extentAfter < 700) _loadMore();
  }

  Future<void> _onSyncedScroll() async {
    final sync = widget.scrollSync;
    if (sync == null || !sync.enabled || sync.sourceBookId == widget.bookId ||
        _applyingSyncedScroll || _loading) {
      return;
    }
    _applyingSyncedScroll = true;
    try {
      final target = sync.orderIndex
          .clamp(0, _totalCount > 0 ? _totalCount - 1 : 0)
          .toInt();
      if (target < _loadedOffset || target >= _loadedOffset + _segments.length) {
        final db = await TipitakaDb.openReady();
        final segment = await TipitakaDb.getSegmentAtOrder(db, widget.bookId, target);
        if (segment != null && mounted) {
          _requestedSegmentId = segment.id;
          await _loadFirstPage();
          await WidgetsBinding.instance.endOfFrame;
        }
      }
      if (!mounted || !_scrollController.hasClients || _segments.isEmpty) return;
      final relative = ((target - _loadedOffset) / _segments.length).clamp(0.0, 1.0);
      final position = _scrollController.position;
      _scrollController.jumpTo(
        (relative * position.maxScrollExtent)
            .clamp(0.0, position.maxScrollExtent)
            .toDouble(),
      );
    } finally {
      _applyingSyncedScroll = false;
    }
  }

  Future<void> _loadHighlights() async {
    try {
      final db = await TipitakaDb.openReady();
      final items = await TipitakaDb.getHighlights(db, bookId: widget.bookId);
      if (mounted) {
        setState(() => _highlights = {for (final item in items) item.segmentId: item});
      }
    } catch (_) {
      // Annotations are optional and must never prevent canonical text loading.
    }
  }

  /// Throttled "Đọc tiếp" checkpoint: persists the scroll offset when the
  /// user has moved meaningfully and at most ~once per 1.2 s.
  void _maybeSavePosition(double pixels) {
    if (widget.bookId <= 0 || _loading) return;
    if ((pixels - _lastSavedPixels).abs() < 320) return;
    final now = DateTime.now();
    if (now.difference(_lastPositionSavedAt).inMilliseconds < 1200) return;
    _lastSavedPixels = pixels;
    _lastPositionSavedAt = now;
    TipitakaReadingPositions.save(widget.bookId, pixels, _totalCount);
  }

  /// Restores the saved "Đọc tiếp" offset after opening a book from the top,
  /// paging forward until the content is tall enough to host it.
  Future<void> _restoreReadingPosition() async {
    try {
      final saved = await TipitakaReadingPositions.load(widget.bookId);
      if (!mounted ||
          saved == null ||
          saved.pixels < TipitakaReadingPositions.minMeaningfulPixels) {
        return;
      }
      var guard = 0;
      while (mounted && _hasMore && guard < 25) {
        final position =
            _scrollController.hasClients ? _scrollController.position : null;
        if (position == null ||
            position.maxScrollExtent >= saved.pixels) {
          break;
        }
        guard++;
        await _loadMore();
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      final limit = position.hasContentDimensions
          ? position.maxScrollExtent
          : 0.0;
      final target = saved.pixels.clamp(0.0, limit).toDouble();
      if (target >= TipitakaReadingPositions.minMeaningfulPixels) {
        _scrollController.jumpTo(target);
      }
    } catch (_) {
      // Best-effort resume: a restore failure must never block reading.
    }
  }

  Key _keyForSegment(TipitakaSegment segment) {
    if (segment.id == _requestedSegmentId) return _initialSegmentKey;
    if (segment.id == _prependAnchorSegmentId) return _prependAnchorKey;
    return ValueKey('tipitaka-segment-${segment.id}');
  }

  Future<void> _loadFirstPage() async {
    final uiLanguage = Localizations.localeOf(context).languageCode;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _segments = const [];
        _loadedOffset = 0;
        _hasMore = true;
        _loadingPrevious = false;
        _prependAnchorSegmentId = null;
        _scrollProgress = 0;
      });
    }
    try {
      // Persisted reader settings must win before we decide whether the
      // selected language still exists in the current DB (PSRC-159).
      await _appearance.ensureLoaded();
      final db = await TipitakaDb.openReady();
      // TIPI-PERF-01: `info()` probes every translation column with a full
      // scan on a full canon, and the reader only needs the language set —
      // which is cached per installed pack. Count and languages also run in
      // parallel instead of one after the other.
      final basics = await Future.wait<Object?>([
        TipitakaDb.getBookSegmentCount(db, widget.bookId),
        TipitakaDb.availableLanguages(db),
      ]);
      final total = basics[0]! as int;
      final availableLanguages = basics[1]! as Set<String>;
      // PSRC-159: a persisted language/mode from a previous (Pāli-only) DB
      // must not keep hiding an imported target translation forever.
      final previousLanguage = _appearance.primaryLanguage;
      final displayLanguage = resolveTipitakaDisplayLanguage(
        availableLanguages: availableLanguages,
        preferredLanguage: previousLanguage,
        uiLanguage: uiLanguage,
      );
      if (displayLanguage != previousLanguage && displayLanguage != 'pi') {
        _appearance.primaryLanguage = displayLanguage;
        if (_appearance.displayMode == TipitakaDisplayMode.paliOnly) {
          _appearance.displayMode = TipitakaDisplayMode.bilingual;
        }
      }
      final requestedOffset = _requestedSegmentId == null
          ? 0
          : (await TipitakaDb.getSegmentOrderIndex(db, _requestedSegmentId!) ?? 0)
              .clamp(0, total > 0 ? total - 1 : 0)
              .toInt();
      final firstPage = await TipitakaDb.getSegmentsByBook(
        db,
        widget.bookId,
        limit: _pageSize,
        offset: requestedOffset,
      );
      if (!mounted) return;
      // F5 — độ phủ tính lại từ trang đầu (DB import cũng đi qua đây).
      _coverageTokens = _tokensOfSegments(firstPage);
      _refreshCoverage();
      setState(() {
        _totalCount = total;
        _availableLanguages = availableLanguages;
        _hasPali = availableLanguages.contains('pi');
        _loadedOffset = requestedOffset;
        _segments = firstPage;
        _hasMore = _loadedOffset + firstPage.length < total;
        _loading = false;
      });
      await _loadHighlights();
      if (_requestedSegmentId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final target = _initialSegmentKey.currentContext;
          if (target != null) Scrollable.ensureVisible(target, alignment: .22);
        });
      } else if (!_restoreAttempted) {
        _restoreAttempted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _restoreReadingPosition();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _segments = const [];
        _error = error.toString();
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final db = await TipitakaDb.openReady();
      final nextPage = await TipitakaDb.getSegmentsByBook(
        db,
        widget.bookId,
        limit: _pageSize,
        offset: _loadedOffset + _segments.length,
      );
      if (!mounted) return;
      // F5 — token của trang mới nối vào cache độ phủ.
      _coverageTokens.addAll(_tokensOfSegments(nextPage));
      _refreshCoverage();
      setState(() {
        _segments = [..._segments, ...nextPage];
        _hasMore =
            _loadedOffset + _segments.length < _totalCount && nextPage.isNotEmpty;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _error = error.toString();
      });
    }
  }

  /// Pages backwards after a deep jump (TOC / search result): prepends one
  /// page of earlier paragraphs and re-anchors the previously first segment.
  Future<void> _loadPrevious() async {
    if (_loadingPrevious || _loadedOffset <= 0) return;
    _prependAnchorSegmentId = _segments.isEmpty ? null : _segments.first.id;
    setState(() => _loadingPrevious = true);
    try {
      final db = await TipitakaDb.openReady();
      final newOffset =
          (_loadedOffset - _pageSize).clamp(0, _loadedOffset).toInt();
      final previousPage = await TipitakaDb.getSegmentsByBook(
        db,
        widget.bookId,
        limit: _loadedOffset - newOffset,
        offset: newOffset,
      );
      if (!mounted) return;
      // F5 — token của trang phía trước nối vào cache độ phủ (thứ tự không
      // quan trọng với đếm lượt xuất hiện).
      _coverageTokens.addAll(_tokensOfSegments(previousPage));
      _refreshCoverage();
      setState(() {
        _segments = [...previousPage, ..._segments];
        _loadedOffset = newOffset;
        _loadingPrevious = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final anchor = _prependAnchorKey.currentContext;
        if (anchor != null) {
          Scrollable.ensureVisible(
            anchor,
            alignment: .03,
            duration: Duration.zero,
          );
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingPrevious = false;
        _prependAnchorSegmentId = null;
        _error = error.toString();
      });
    }
  }

  Future<void> _openSettings() async {
    await showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) => AnimatedBuilder(
          animation: _appearance,
          builder: (context, _) {
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
            final languages = _contentLanguages;
            final englishAvailable =
                _availableLanguages.contains('en') &&
                _appearance.primaryLanguage != 'en';
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + bottomInset),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.uiText('Cài đặt hiển thị'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    _SettingsSectionLabel(context.uiText('Chế độ đọc')),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<TipitakaDisplayMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: TipitakaDisplayMode.bilingual,
                            enabled: _hasPali,
                            icon: const Icon(Icons.translate, size: 18),
                            label: Text(context.uiText('Song ngữ')),
                          ),
                          ButtonSegment(
                            value: TipitakaDisplayMode.paliOnly,
                            enabled: _hasPali,
                            icon: const Icon(Icons.menu_book_outlined, size: 18),
                            label: const Text('Pāḷi'),
                          ),
                          ButtonSegment(
                            value: TipitakaDisplayMode.translationOnly,
                            icon: const Icon(Icons.article_outlined, size: 18),
                            label: Text(context.uiText('Bản dịch')),
                          ),
                        ],
                        selected: {
                          _hasPali
                              ? _appearance.displayMode
                              : TipitakaDisplayMode.translationOnly,
                        },
                        onSelectionChanged: (selection) {
                          _appearance.displayMode = selection.first;
                          if (selection.first ==
                              TipitakaDisplayMode.translationOnly) {
                            _appearance.englishSecondary = false;
                          }
                        },
                      ),
                    ),
                    if (!_hasPali)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          context.uiText(
                            'Chưa import Pāli; bản dịch vẫn đọc độc lập.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 18),
                    _SettingsSectionLabel(context.uiText('Ngôn ngữ bản dịch')),
                    const SizedBox(height: 4),
                    Text(
                      context.uiText(
                        'Độc lập với ngôn ngữ giao diện — xem Pāli kèm bản dịch bất kỳ đã import.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final language in languages)
                          ChoiceChip(
                            label: Text(tipitakaLanguageLabel(language)),
                            selected:
                                _appearance.primaryLanguage == language,
                            onSelected: (_) =>
                                _appearance.primaryLanguage = language,
                          ),
                      ],
                    ),
                    if (englishAvailable)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _appearance.englishSecondary,
                        title: Text(context.uiText('Kèm thêm English')),
                        subtitle: Text(
                          context.uiText('Hiển thị English dưới bản dịch chính'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        onChanged: (value) =>
                            _appearance.englishSecondary = value,
                      ),
                    const SizedBox(height: 10),
                    _SettingsSectionLabel(context.uiText('Nền trang đọc')),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _themeChip(
                          context,
                          TipitakaReadingTheme.system,
                          context.uiText('Hệ thống'),
                          Icons.brightness_auto_outlined,
                        ),
                        _themeChip(
                          context,
                          TipitakaReadingTheme.light,
                          context.uiText('Sáng'),
                          Icons.light_mode_outlined,
                        ),
                        _themeChip(
                          context,
                          TipitakaReadingTheme.sepia,
                          'Sepia',
                          Icons.coffee_outlined,
                        ),
                        _themeChip(
                          context,
                          TipitakaReadingTheme.dark,
                          context.uiText('Tối'),
                          Icons.dark_mode_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.uiText('Hiện chú thích dị bản trong dòng')),
                      subtitle: Text(context.uiText('Tắt để thu gọn chú thích thành chip bên dưới đoạn.')),
                      value: _appearance.apparatusInline,
                      onChanged: (value) => _appearance.apparatusInline = value,
                    ),
                    const SizedBox(height: 18),
                    _SettingsSectionLabel(context.uiText('Độ khó từ vựng')),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.uiText('Hiện màu độ khó mọi ngôn ngữ')),
                      subtitle: Text(
                        context.uiText('Nhấn vào một từ (Pāli/bản dịch/English) để đánh giá — đồng bộ tab Đọc và wordlist.'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      value: _appearance.wordDifficultyEnabled,
                      onChanged: (value) =>
                          _appearance.wordDifficultyEnabled = value,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.uiText('Làm mờ từ dễ đã biết')),
                      subtitle: Text(
                        context.uiText(
                          'Giảm độ nét từ đã đánh giá "Dễ" để tập trung từ khó.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      value: _appearance.fadeKnownWords,
                      onChanged: _appearance.wordDifficultyEnabled
                          ? (value) => _appearance.fadeKnownWords = value
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _LegendDot(
                          color: DifficultyLevel.easy.color,
                          label: context.uiText('Dễ'),
                        ),
                        _LegendDot(
                          color: DifficultyLevel.medium.color,
                          label: context.uiText('Trung bình'),
                        ),
                        _LegendDot(
                          color: DifficultyLevel.hard.color,
                          label: context.uiText('Khó'),
                        ),
                        _LegendDot(
                          color: DifficultyLevel.veryHard.color,
                          label: context.uiText('Rất khó'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _SettingsSectionLabel(context.uiText('Cỡ chữ')),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _appearance.fontScale,
                            min: TipitakaReaderAppearance.minFontScale,
                            max: TipitakaReaderAppearance.maxFontScale,
                            divisions: 16,
                            label:
                                '${(_appearance.fontScale * 100).round()}%',
                            onChanged: (value) =>
                                _appearance.fontScale = value,
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            context.uiText('${(_appearance.fontScale * 100).round()}%'),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // TPI-LEARN-002 F4 — phát âm độc lập hiển thị: người
                    // dùng xem song ngữ vẫn nghe Pāli-only, và ngược lại.
                    _SettingsSectionLabel(context.uiText('Ngôn ngữ phát âm')),
                    SegmentedButton<TipitakaAudioMode>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: TipitakaAudioMode.followDisplay,
                          icon: const Icon(Icons.record_voice_over_outlined,
                              size: 18),
                          label: Text(context.uiText('Theo hiển thị')),
                        ),
                        ButtonSegment(
                          value: TipitakaAudioMode.paliOnly,
                          enabled: _hasPali,
                          icon: const Icon(Icons.menu_book_outlined, size: 18),
                          label: const Text('Pāḷi'),
                        ),
                        ButtonSegment(
                          value: TipitakaAudioMode.translationOnly,
                          icon: const Icon(Icons.article_outlined, size: 18),
                          label: Text(context.uiText('Chỉ bản dịch')),
                        ),
                        ButtonSegment(
                          value: TipitakaAudioMode.bilingual,
                          icon: const Icon(Icons.translate, size: 18),
                          label: Text(context.uiText('Song ngữ')),
                        ),
                      ],
                      selected: {_appearance.audioMode},
                      onSelectionChanged: (selection) =>
                          _appearance.audioMode = selection.first,
                    ),
                    const SizedBox(height: 10),
                    const ReaderVoiceTile(TtsReader.tipitaka),
                    _SettingsSectionLabel(context.uiText('Tốc độ đọc')),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _ttsSpeed,
                            min: 0.5,
                            max: 1.5,
                            divisions: 10,
                            label: '${_ttsSpeed.toStringAsFixed(2)}x',
                            onChanged: (value) {
                              setSheetState(() => _ttsSpeed = value);
                              _tts.configure(speed: value);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            context.uiText('${_ttsSpeed.toStringAsFixed(2)}x'),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // TPI-LEARN-002 F5 — read-along (kế thừa `readAloud*`
                    // của YouTube): lượt đọc cả bài, lặp mỗi đoạn, nghỉ
                    // giữa các đoạn.
                    _SettingsSectionLabel(
                        context.uiText('Số lượt đọc lại cả bài')),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _appearance.readAloudPasses.toDouble(),
                            min: TipitakaReaderAppearance.minReadAloudPasses
                                .toDouble(),
                            max: TipitakaReaderAppearance.maxReadAloudPasses
                                .toDouble(),
                            divisions: TipitakaReaderAppearance
                                    .maxReadAloudPasses -
                                TipitakaReaderAppearance.minReadAloudPasses,
                            label: '${_appearance.readAloudPasses}',
                            onChanged: (value) =>
                                _appearance.readAloudPasses = value.round(),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            '${_appearance.readAloudPasses}',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _SettingsSectionLabel(
                        context.uiText('Số lần lặp mỗi đoạn')),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _appearance.readAloudRepeats.toDouble(),
                            min: TipitakaReaderAppearance.minReadAloudRepeats
                                .toDouble(),
                            max: TipitakaReaderAppearance.maxReadAloudRepeats
                                .toDouble(),
                            divisions: TipitakaReaderAppearance
                                    .maxReadAloudRepeats -
                                TipitakaReaderAppearance.minReadAloudRepeats,
                            label: '${_appearance.readAloudRepeats}',
                            onChanged: (value) =>
                                _appearance.readAloudRepeats = value.round(),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            '${_appearance.readAloudRepeats}',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _SettingsSectionLabel(
                        context.uiText('Khoảng nghỉ giữa các đoạn')),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _appearance.readAloudGapMs.toDouble(),
                            min: TipitakaReaderAppearance.minReadAloudGapMs
                                .toDouble(),
                            max: TipitakaReaderAppearance.maxReadAloudGapMs
                                .toDouble(),
                            divisions: 12,
                            label:
                                '${(_appearance.readAloudGapMs / 1000).toStringAsFixed(1)}s',
                            onChanged: (value) =>
                                _appearance.readAloudGapMs = value.round(),
                          ),
                        ),
                        SizedBox(
                          width: 52,
                          child: Text(
                            context.uiText(
                                '${(_appearance.readAloudGapMs / 1000).toStringAsFixed(1)}s'),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // TPI-LEARN-002 F6 — karaoke từng từ (mặc định TẮT): đọc
                    // trọn câu mượt, chỉ tô nền đoạn; bật để highlight từng chữ.
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(context.uiText('Hiện karaoke từng từ')),
                      subtitle: Text(
                        context.uiText(
                          'Tắt (mặc định): đọc trọn câu, TTS mượt, chỉ tô nền đoạn đang đọc.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      value: _appearance.karaokeWordByWord,
                      onChanged: (value) =>
                          _appearance.karaokeWordByWord = value,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _appearance.reset,
                        icon: const Icon(Icons.restart_alt, size: 18),
                        label: Text(context.uiText('Đặt lại mặc định')),
                      ),
                    ),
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

  Widget _themeChip(
    BuildContext context,
    TipitakaReadingTheme theme,
    String label,
    IconData icon,
  ) {
    return ChoiceChip(
      avatar: Icon(icon, size: 17),
      label: Text(label),
      selected: _appearance.readingTheme == theme,
      onSelected: (_) => _appearance.readingTheme = theme,
    );
  }

  List<String> get _contentLanguages {
    const preferred = ['vi', 'en', 'my', 'th'];
    final available =
        _availableLanguages.where((code) => code != 'pi').toSet();
    final ordered = <String>[];
    for (final code in preferred) {
      if (available.remove(code)) ordered.add(code);
    }
    final extras = available.toList()..sort();
    ordered.addAll(extras);
    if (!ordered.contains(_appearance.primaryLanguage)) {
      ordered.insert(0, _appearance.primaryLanguage);
    }
    return ordered;
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  /// THƯ-52 (TIPI-TAP-WORDLIST-001) — chọn một khoảng ở BẤT KỲ khối chữ nào:
  /// Pāḷi, bản dịch chính, hay khối English.
  ///
  /// Trước đây CHỈ khối Pāḷi được nối selection, nên bôi chọn trong bản dịch
  /// không làm gì (đúng khoảng thiếu mà thư nêu). `blockText` do chính khối
  /// chữ gửi lên thay vì dựng lại từ `canonicalPaliText`: khi chú thích dị bản
  /// hiện nội tuyến, chuỗi dựng lại KHÁC chuỗi đang hiển thị ⇒ offset lệch.
  void _onTextSelection(
    TipitakaSegment segment,
    String language,
    String blockText,
    TextSelection selection,
  ) {
    if (_selectionSheetOpen || selection.isCollapsed) return;
    final start = selection.start.clamp(0, blockText.length).toInt();
    final end = selection.end.clamp(0, blockText.length).toInt();
    if (start >= end) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selectionSheetOpen) return;
      _showSelectionActions(
        segment,
        language,
        blockText,
        blockText.substring(start, end),
        start,
        end,
      );
    });
  }

  /// THƯ-52 — CHẠM một từ: cắt đúng từ theo ranh giới Unicode rồi mở sheet
  /// hành động (tra nguồn phù hợp + lưu Wordlist). Chạm vào khoảng trắng hay
  /// dấu câu thì im lặng — KHÔNG đoán bừa một từ gần đó.
  void _onWordTap(
    TipitakaSegment segment,
    String language,
    String blockText,
    int offset,
  ) {
    if (_selectionSheetOpen) return;
    final target = tipitakaTapTargetAt(blockText, offset);
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selectionSheetOpen) return;
      _showWordQuickActions(segment, language, blockText, target);
    });
  }

  Future<void> _showSelectionActions(
    TipitakaSegment segment,
    String language,
    String blockText,
    String selectedText,
    int startOffset,
    int endOffset,
  ) async {
    _selectionSheetOpen = true;
    try {
      final isWord = normalizeDpdQuery(selectedText).isNotEmpty;
      // THƯ-52 — hành động tra cứu phụ thuộc NGÔN NGỮ của khối đã chọn:
      // Pāḷi → DPD; bản dịch → bộ từ điển đã cài (dùng chung màn Từ điển của
      // app, không dựng kho tra cứu thứ hai).
      final pali = isTipitakaPaliLanguage(language);
      final action = await showAppGlassModalSheet<String>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.bookmark_add_outlined),
                title: Text(
                  context.uiText(isWord ? 'Lưu từ vào Wordlist' : 'Lưu cụm từ vào Wordlist'),
                ),
                subtitle: Text(selectedText),
                onTap: () => Navigator.pop(context, 'save'),
              ),
              if (isWord)
                ListTile(
                  leading: const Icon(Icons.search),
                  title: Text(
                    context.uiText(
                      pali
                          ? 'Look up in the Pāḷi dictionary'
                          : 'Tra từ điển',
                    ),
                  ),
                  subtitle: Text(
                    '${tipitakaLanguageLabel(language)} · $selectedText',
                  ),
                  onTap: () => Navigator.pop(context, 'lookup'),
                ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(context.uiText('Sao chép kèm trích dẫn')),
                onTap: () => Navigator.pop(context, 'copy'),
              ),
              // TPI-LEARN-002 F9 (#23) — chấm ĐỘ KHỐ cho vùng chọn (đa từ:
              // cụm danh từ, idioms, từ nhiều âm tiết). LUÔN hiện: sheet này
              // chỉ mở khi study mode TẮT (bật study = khối chuyển sang view
              // từ gõ, không selection); phrase-key đồng bộ wordlist/Đọc.
              ListTile(
                leading: const Icon(Icons.tune),
                title: Text(context.uiText('Đánh giá độ khó từ')),
                subtitle: Text(selectedText),
                onTap: () => Navigator.pop(context, 'rate'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || action == null) return;
      if (action == 'lookup') {
        await _openWordLookup(selectedText, language);
        return;
      }
      if (action == 'copy') {
        await Clipboard.setData(ClipboardData(
          text: '$selectedText\n— ${_citation(segment)} (In4Up Tipiṭaka)',
        ));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Đã sao chép lựa chọn.'))),
          );
        }
        return;
      }
      if (action == 'rate') {
        // F9 (#23) — cắt ký tự biên (`dhamma,` → `dhamma`) rồi vào sheet
        // chấm chuẩn; `_openWordRatingSheet` tự normalize thành phrase-key.
        _rateWord(trimBoundaryPunct(selectedText), language);
        return;
      }
      await _saveSelection(
        segment,
        selectedText,
        startOffset,
        endOffset,
        selectionLanguage: language,
        sourceText: blockText,
      );
    } finally {
      _selectionSheetOpen = false;
    }
  }

  /// Nguồn tra đã xác định trên máy — KHÔNG tự tải, KHÔNG gọi mạng.
  ///
  /// Bộ từ điển được chọn theo **khai báo `sourceLang`** của bộ
  /// (`dictionarySourcesForLanguage`) — cùng một hàm mà màn Từ điển dùng để
  /// lọc nguồn, nên nhãn nguồn trong sheet và bộ thật sự được tra không thể
  /// lệch nhau.
  Future<_TipitakaLookupResolution> _resolveLookupSource(String language) async {
    var dpdInstalled = false;
    var matches = <DictInfo>[];
    if (isTipitakaPaliLanguage(language)) {
      try {
        dpdInstalled = await DpdDictionaryService.instance.isInstalled();
      } catch (_) {
        // Thiếu plugin/không đọc được bộ nhớ ⇒ coi như CHƯA cài và nói rõ,
        // không được giả vờ đã tra ra nghĩa.
        dpdInstalled = false;
      }
    }
    try {
      await DictionaryService.instance.ensureInitialized();
      matches = dictionarySourcesForLanguage(
        DictionaryService.instance.enabledDictionaries,
        language,
      );
    } catch (_) {
      matches = const <DictInfo>[];
    }
    final kind = tipitakaLookupSourceFor(
      language,
      dpdInstalled: dpdInstalled,
      dictionaryInstalled: matches.isNotEmpty,
    );
    final names = matches.map((dict) => dict.name).toList(growable: false);
    final name = switch (kind) {
      TipitakaLookupSource.dpd => 'DPD · Digital Pāḷi Dictionary',
      // Nhiều bộ cùng phục vụ ngôn ngữ này: nêu tên bộ đầu và số bộ còn lại,
      // không để người học tưởng chỉ có một bộ được tra.
      TipitakaLookupSource.installedDictionary => names.length <= 1
          ? (names.isEmpty ? '' : names.first)
          : '${names.first} (+${names.length - 1})',
      TipitakaLookupSource.none => '',
    };
    return _TipitakaLookupResolution(
      kind: kind,
      name: name,
      dictionaries: names.length,
    );
  }

  /// THƯ-52 — sheet cho MỘT từ vừa chạm: tra đúng nguồn, rồi lưu Wordlist do
  /// người dùng chủ động. Không tự lưu, không tự mở mạng.
  Future<void> _showWordQuickActions(
    TipitakaSegment segment,
    String language,
    String blockText,
    TipitakaTapTarget target,
  ) async {
    final word = trimBoundaryPunct(target.word);
    if (word.isEmpty) return;
    _selectionSheetOpen = true;
    try {
      final source = await _resolveLookupSource(language);
      if (!mounted) return;
      final action = await showAppGlassModalSheet<TipitakaWordAction>(
        // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
        backgroundColor: AppSurfaceTone.modal,
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (sheetContext) => TipitakaWordLookupSheet(
          word: word,
          languageLabel: tipitakaLanguageLabel(language),
          citation: _citation(segment),
          source: source.kind,
          sourceName: source.name,
          isWholeCluster: target.isWholeCluster,
          showRating: _appearance.wordDifficultyEnabled,
          onAction: (value) => Navigator.of(sheetContext).pop(value),
        ),
      );
      if (!mounted || action == null) return;
      switch (action) {
        case TipitakaWordAction.lookup:
          await _openWordLookup(word, language);
          return;
        case TipitakaWordAction.copy:
          await Clipboard.setData(ClipboardData(
            text: '$word\n— ${_citation(segment)} (In4Up Tipiṭaka)',
          ));
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Đã sao chép lựa chọn.'))),
          );
          return;
        case TipitakaWordAction.rate:
          _rateWord(word, language);
          return;
        case TipitakaWordAction.save:
          await _saveSelection(
            segment,
            word,
            target.start,
            target.end,
            selectionLanguage: language,
            sourceText: blockText,
          );
          return;
        case TipitakaWordAction.dismiss:
          return;
      }
    } finally {
      _selectionSheetOpen = false;
    }
  }

  Future<void> _showDpdWordLookup(String word) {
    final query = normalizeDpdQuery(word);
    if (query.isEmpty) return Future<void>.value();
    return showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: DpdWordLookupSheet(query: query),
      ),
    );
  }

  /// Tra một từ bằng nguồn ĐÃ CÀI phù hợp ngôn ngữ — một đường duy nhất cho
  /// mọi lối vào (vùng chọn, chạm một từ, sheet chấm độ khó ở chế độ học).
  ///
  /// Không có nguồn thì nói thẳng, KHÔNG mở màn trống và KHÔNG tự tải gì.
  Future<void> _openWordLookup(String rawWord, String language) async {
    final word = trimBoundaryPunct(rawWord);
    if (word.isEmpty || !mounted) return;
    final source = await _resolveLookupSource(language);
    if (!mounted) return;
    switch (source.kind) {
      case TipitakaLookupSource.dpd:
        await _showDpdWordLookup(word);
        return;
      case TipitakaLookupSource.installedDictionary:
        // Cùng một màn Từ điển của app (ADR-0018) — chỉ tra bộ đã cài, không
        // gửi nội dung lên mạng; `language` để màn đó CHỈ tra bộ phù hợp ngôn
        // ngữ của từ vừa chạm (không ra nghĩa của bộ ngôn ngữ khác).
        openDictionarySelection(
          context,
          word,
          source: 'tipitaka',
          language: language,
        );
        return;
      case TipitakaLookupSource.none:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.uiText(
                'Chưa có từ điển cho ngôn ngữ này trên máy. Bạn vẫn có thể lưu từ vào Wordlist.',
              ),
            ),
          ),
        );
        return;
    }
  }

  String _citation(TipitakaSegment segment) {
    final reference = segment.reference.trim();
    final technical = reference.isEmpty ||
        reference.contains('_') ||
        RegExp(r'^(SEG|ROW|PARA)?\s*\d+$', caseSensitive: false)
            .hasMatch(reference);
    if (!technical) return reference;
    final index = _segments.indexWhere((item) => item.id == segment.id);
    final number = index < 0 ? segment.orderIndex + 1 : _loadedOffset + index + 1;
    return '${context.uiText('Đoạn')} $number';
  }

  String _shareText(TipitakaSegment segment) {
    final pali = parseTipitakaText(segment.canonicalPaliText).text;
    final translation = _resolveTranslation(
      segment,
      _appearance.primaryLanguage,
    ).text;
    return [
      if (pali.isNotEmpty) pali,
      if (translation.isNotEmpty) translation,
      '— ${_citation(segment)} (In4Up Tipiṭaka)',
    ].join('\n');
  }

  Future<void> _shareSegment(TipitakaSegment segment) async {
    await SharePlus.instance.share(ShareParams(text: _shareText(segment)));
  }

  Future<void> _editHighlight(TipitakaSegment segment) async {
    final existing = _highlights[segment.id];
    var color = existing?.color ?? 'yellow';
    final note = TextEditingController(text: existing?.note ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.uiText('Đánh dấu và ghi chú đoạn')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.uiText('Màu đánh dấu')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: [
                  for (final item in const ['yellow', 'green', 'blue', 'pink'])
                    ChoiceChip(
                      label: Text(context.uiText(_highlightColorLabel(item))),
                      selected: color == item,
                      avatar: CircleAvatar(backgroundColor: _highlightColor(item)),
                      onSelected: (_) => setDialogState(() => color = item),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: note,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: context.uiText('Ghi chú'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'delete'),
                child: Text(context.uiText('Xoá đánh dấu')),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(context.uiText('Huỷ')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'save'),
              child: Text(context.uiText('Lưu')),
            ),
          ],
        ),
      ),
    );
    try {
      final db = await TipitakaDb.openReady();
      if (result == 'delete') {
        await TipitakaDb.deleteHighlight(db, widget.bookId, segment.id);
      } else if (result == 'save') {
        await TipitakaDb.saveHighlight(
          db,
          bookId: widget.bookId,
          segmentId: segment.id,
          color: color,
          note: note.text,
        );
      } else {
        return;
      }
      await _loadHighlights();
    } finally {
      note.dispose();
    }
  }

  Future<void> _saveWholeSegment(TipitakaSegment segment) async {
    final text = _segmentStudyText(segment);
    if (text.isEmpty) return;
    // THƯ-52 — đoạn được lưu có thể là Pāḷi hoặc bản dịch (sách chỉ có bản
    // dịch): ghi đúng ngôn ngữ thay vì mặc định `pi`.
    final pali = cleanTipitakaText(segment.canonicalPaliText);
    await _saveSelection(
      segment,
      text,
      0,
      text.length,
      forceType: VocabularyType.paragraph,
      selectionLanguage:
          pali.isNotEmpty ? 'pi' : (segment.firstTranslation?.key ?? 'pi'),
      sourceText: text,
    );
  }

  bool _openingRecall = false;

  Future<void> _consultSegment(TipitakaSegment segment) async {
    try {
      final language = _showPrimaryTranslation
          ? _segmentTranslationLanguage(segment)
          : 'pi';
      final raw = language == 'pi'
          ? segment.canonicalPaliText
          : segment.translationFor(language);
      final text = raw.trim();
      if (text.isEmpty) return;
      final capture = await const TipitakaWorklistService().capture(
        book: _worklistBook,
        segment: segment,
        selectedText: text,
        startOffset: raw.indexOf(text),
        endOffset: raw.indexOf(text) + text.length,
        translationLanguage: language == 'pi'
            ? _segmentTranslationLanguage(segment)
            : language,
        selectionLanguage: language,
      );
      if (!mounted) return;
      context.read<MascotController>().beginSession(MascotContextData(
        surface: 'Tipiṭaka',
        documentTitle: widget.bookName,
      ));
      await showMascotChatSheet(
        context,
        initialDharmaSource: MascotDharmaSource(
          title: widget.bookName.isEmpty ? widget.bookCode : widget.bookName,
          anchor: capture.anchor,
          snapshot: capture.snapshot,
        ),
        onOpenPalette: () {
          final action = MascotIntentRegistry.byId('mascot_palette')!;
          unawaited(ShellActionHub.instance.execute(action));
        },
        onOpenFullChat: () {
          if (!mounted) return;
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const AiChatScreen(),
          ));
        },
        onHideBubble: () =>
            unawaited(MascotBubbleVisibility.instance.setVisible(false)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.uiText(
            'Chưa mở được nguồn để cùng tra. Hãy thử lại.')),
      ));
    }
  }

  Future<void> _learnWholeSegment(TipitakaSegment segment) async {
    if (_openingRecall) return;
    _openingRecall = true;
    try {
      final languages = <String>{
        if (segment.canonicalPaliText.trim().isNotEmpty) 'pi',
        for (final code in ['vi', 'en', 'my', 'th', ...segment.translations.keys])
          if (code != 'pi' && segment.translationFor(code).trim().isNotEmpty) code,
      };
      if (languages.isEmpty) return;
      final preferred = _showPrimaryTranslation
          ? _segmentTranslationLanguage(segment) : 'pi';
      final ordered = languages.toList()
        ..sort((a, b) {
          if (a == b) return 0;
          if (a == preferred) return -1;
          if (b == preferred) return 1;
          return a.compareTo(b);
        });
      final language = ordered.length == 1 ? ordered.single
          : await showAppGlassModalSheet<String>(
              context: context,
              showDragHandle: true,
              builder: (sheetContext) => SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(context.uiText('Chọn ngôn ngữ để ôn ngay')),
                    ),
                    for (final code in ordered)
                      ListTile(
                        title: Text(code.toUpperCase()),
                        onTap: () => Navigator.pop(sheetContext, code),
                      ),
                  ]),
                ),
              ),
            );
      if (language == null || !mounted) return;
      await _stopTts();
      if (!mounted) return;
      final index = _segments.indexWhere((item) => item.id == segment.id);
      final item = await const TipitakaLearnByHeartService().savePassage(
        provider: context.read<LearnByHeartProvider>(),
        studyLanguage: language,
        book: _worklistBook,
        segment: segment,
        bookName: widget.bookName.trim().isEmpty
            ? widget.bookCode
            : widget.bookName,
        contextBefore:
            index > 0 ? _segmentStudyText(_segments[index - 1]) : '',
        contextAfter: index >= 0 && index + 1 < _segments.length
            ? _segmentStudyText(_segments[index + 1])
            : '',
      );
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ActiveRecallScreen(item: item),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Không thể thêm vào Học thuộc lòng: $error'))),
      );
    } finally {
      _openingRecall = false;
    }
  }

  Future<void> _saveSelection(
    TipitakaSegment segment,
    String selectedText,
    int startOffset,
    int endOffset, {
    VocabularyType? forceType,

    /// Ngôn ngữ của khối chữ đã chọn (THƯ-52) — `pi` cho Pāḷi, mã bản dịch
    /// cho khối bản dịch. Thiếu tham số này thì từ tiếng Việt chọn trong bản
    /// dịch bị lưu thành từ Pāḷi.
    String selectionLanguage = 'pi',

    /// Toàn văn khối chứa từ — ngữ cảnh lưu xuống Wordlist.
    String sourceText = '',
  }) async {
    try {
      final index = _segments.indexWhere((item) => item.id == segment.id);
      final before =
          index > 0 ? _segmentStudyText(_segments[index - 1]) : '';
      final after = index >= 0 && index + 1 < _segments.length
          ? _segmentStudyText(_segments[index + 1])
          : '';
      final result = await const TipitakaWorklistService().saveSelection(
        vocabulary: context.read<VocabularyProvider>(),
        book: _worklistBook,
        segment: segment,
        selectedText: selectedText,
        startOffset: startOffset,
        endOffset: endOffset,
        translationLanguage: _segmentTranslationLanguage(segment),
        contextBefore: before,
        contextAfter: after,
        forceType: forceType,
        selectionLanguage: selectionLanguage,
        sourceText: sourceText,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.wasExisting
                ? context.uiText('Đã thêm ngữ cảnh Tipiṭaka vào từ đã có.')
                // THƯ-52 — nói rõ ĐÃ lưu TỪ NÀO và ở ngôn ngữ nào, để người
                // dùng tìm lại được đúng thứ mình vừa chọn.
                : context
                    .uiText('Đã lưu “{value0}” vào Wordlist.')
                    .replaceAll(
                      '{value0}',
                      '${result.selectedText} · '
                          '${tipitakaLanguageLabel(result.language)}',
                    ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context
                .uiText('Không thể lưu vào Wordlist: {value0}')
                .replaceAll('{value0}', '$error'),
          ),
        ),
      );
    }
  }

  String _segmentStudyText(TipitakaSegment segment) {
    final pali = cleanTipitakaText(segment.canonicalPaliText);
    if (pali.isNotEmpty) return pali;
    final translation = segment.firstTranslation;
    return cleanTipitakaText(translation?.value ?? '');
  }

  String _segmentTranslationLanguage(TipitakaSegment segment) {
    final primary = _appearance.primaryLanguage;
    if (segment.translationFor(primary).trim().isNotEmpty) return primary;
    if ((segment.translationVi ?? '').trim().isNotEmpty) return 'vi';
    if ((segment.translationEn ?? '').trim().isNotEmpty) return 'en';
    return segment.firstTranslation?.key ?? primary;
  }


  Future<void> _stopTts() async {
    _globalTtsGeneration++;
    await _tts.stop();
    if (mounted) {
      setState(() {
        _readingArticle = false;
        _speakingSegmentId = null;
        _karaoke = null;
        // F5 — dừng mọi phiên TTS kể cả ôn từ khó.
        _reviewingWords = false;
      });
    }
  }

  /// TPI-LEARN-002 F3 — tự cuộn theo đoạn đang TTS. Dùng đúng chính sách
  /// READ-UI-121 của tab Đọc: nhường quyền cuộn cho người dùng 5 giây sau
  /// mỗi cú kéo tay rồi tự nối lại; đoạn chưa dựng (ngoài vùng cache) được
  /// nhảy xấp xỉ theo tỉ lệ như `_onSyncedScroll`, frame kế tiếp chính xác.
  void _followSpeakingSegment() {
    final id = _speakingSegmentId;
    if (id == null || !_scrollController.hasClients || _segments.isEmpty) {
      return;
    }
    final index = _segments.indexWhere((s) => s.id == id);
    if (index < 0) return;
    final manualScrollActive = _manualScrollUntil != null &&
        DateTime.now().isBefore(_manualScrollUntil!);
    final follow = shouldAutoFollowPlayback(
      autoSyncEnabled: true,
      isRunning: true,
      singleLineMode: false,
      manualScrollActive: manualScrollActive,
      lineIndex: index,
      lineCount: _segments.length,
    );
    if (!follow) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      void reveal() {
        final target = _speakingSegmentKey.currentContext;
        if (target == null) return;
        Scrollable.ensureVisible(
          target,
          alignment: .15,
          duration: const Duration(milliseconds: 320),
        );
      }

      reveal();
      if (_speakingSegmentKey.currentContext != null) return;
      // Segment chưa được SliverList dựng (vượt cacheExtent) — nhảy gần
      // đúng vị trí theo tỉ lệ, rồi chính xác hoá bằng ensureVisible frame sau.
      final relative = index / _segments.length;
      final position = _scrollController.position;
      _scrollController.jumpTo(
        (relative * position.maxScrollExtent)
            .clamp(0.0, position.maxScrollExtent)
            .toDouble(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reveal();
      });
    });
  }

  /// Tắt karaoke khi phiên TTS kết thúc (idempotent).
  void _clearKaraoke() {
    if (_karaoke == null) return;
    _karaoke = null;
    if (mounted) setState(() {});
  }

  List<TipitakaSpeechChunk> _speechChunks(TipitakaSegment segment) =>
      tipitakaSpeechChunks(
        segment: segment,
        mode: _hasPali
            ? _appearance.displayMode
            : TipitakaDisplayMode.translationOnly,
        translationLanguage: _appearance.primaryLanguage,
        includeEnglish: _appearance.englishSecondary,
        // TPI-LEARN-002 F4 — «Ngôn ngữ phát âm» độc lập hiển thị.
        audioMode: _appearance.audioMode,
      );

  Future<void> _speakSegmentChunks(
    TipitakaSegment segment,
    int generation,
  ) async {
    // TPI-LEARN-002 F5 — read-along: lặp mỗi đoạn N lần (shadowing), nghỉ
    // giữa các lượt theo `readAloudGapMs`.
    // TPI-LEARN-002 F6 — karaoke từng từ mặc định TẮT: TTS đọc TRỌN chunk một
    // lượt (mượt như bình thường), chỉ tô nền block đoạn đang phát (do
    // `isSpeaking`), KHÔNG quét màu từng chữ.
    // TPI-LEARN-002 F9 (#21) — BẬT karaoke cũng đọc TRỌN chunk (hết "nghẽn/
    // ngắt" của cụm-từng-cụm), highlight nhảy theo TIẾN TRÌNH phát
    // (`playbackProgress` → `karaokeClusterForProgress`); engine offline
    // không có timeline ⇒ không highlight từng chữ (nền block vẫn tô).
    final repeats = _appearance.readAloudRepeats;
    final gapMs = _appearance.readAloudGapMs;
    final wordByWord = _appearance.karaokeWordByWord;
    for (var repeat = 0; repeat < repeats; repeat++) {
      if (repeat > 0 && gapMs > 0) {
        await Future.delayed(Duration(milliseconds: gapMs));
        if (generation != _globalTtsGeneration) return;
      }
      for (final chunk in _speechChunks(segment)) {
        if (generation != _globalTtsGeneration) return;
        // F6 (mặc định) — đọc TRỌN chunk, KHÔNG set `_karaoke`: renderer chỉ
        // giữ nền block đoạn đang phát (isSpeaking). State sạch cả khi vừa
        // tắt karaoke giữa chừng (tránh di tích highlight cũ).
        if (!wordByWord && _karaoke != null) {
          setState(() {
            _karaoke = null;
          });
        }
        List<String> clusters = const [];
        if (wordByWord) {
          // F9 (#21) — khởi tạo danh sách cụm (khớp [displayText] đang hiển
          // thị); activeIndex -1 = chưa cụm nào, sẽ nhảy theo tiến trình.
          clusters = splitKaraokeClusters(chunk.displayText);
          setState(() {
            _karaoke = TipitakaKaraoke(
              clusters: clusters,
              activeIndex: -1,
              isPali: chunk.isPali,
              languageCode: chunk.languageCode,
            );
          });
        }
        // MỘT lệnh speak cho CẢ chunk — âm nối tiếp như nhánh F6; giọng vẫn
        // nhận dạng chuẩn hoá (Pāli qua `preparePaliForTts` bên trong TTS).
        await _tts.speak(chunk.text, reader: TtsReader.tipitaka,
            language: chunk.languageCode, matchVoiceLanguage: true);
        if (_tts.playbackUnavailable) {
          _clearKaraoke();
          return;
        }
        StreamSubscription<double>? progressSub;
        Completer<void>? progressDone;
        if (wordByWord && _tts.playbackHasTimeline) {
          // Speak trả về khi âm mới BẮT ĐẦU (play() bất đồng bộ) — subscribe
          // ngay, event đầu tiên đã là vị trí hiện tại của chunk NÀY.
          progressDone = Completer<void>();
          progressSub = _tts.playbackProgress.listen(
            (progress) {
              final done = progressDone;
              if (progress >= 0.995 && done != null && !done.isCompleted) {
                // F9.1 — gần hết chunk ⇒ chốt "xong" thứ hai, phòng
                // awaitLineFinished không thấy completed (backend không
                // kịp báo) khiến reader treo ở cuối đoạn.
                done.complete();
              }
              if (!mounted ||
                  generation != _globalTtsGeneration ||
                  _speakingSegmentId != segment.id) {
                return;
              }
              final index = karaokeClusterForProgress(progress, clusters);
              final current = _karaoke;
              if (current == null || current.activeIndex == index) return;
              setState(() {
                _karaoke = TipitakaKaraoke(
                  clusters: current.clusters,
                  activeIndex: index,
                  isPali: current.isPali,
                  languageCode: current.languageCode,
                );
              });
            },
            // F9.1 — nuốt lỗi stream (lifecycle positionStream/…) — một lỗi
            // không được làm chết vòng lặp chuyển đoạn.
            onError: (Object _) {},
            cancelOnError: false,
          );
        }
        try {
          // TPI-LEARN-002 F8 — barrier: chờ chunk này hết hẳn rồi mới chunk
          // kế (Pāli → bản dịch → EN) — nếu không bị cắt giữa chừng,
          // "chưa đọc hết đoạn đã nhảy sang câu khác". F9.1: race với mốc
          // tiến trình ≥0.995 — lần nào tới trước cũng coi là chunk xong.
          final waits = <Future<void>>[_tts.awaitLineFinished()];
          final doneWait = progressDone;
          if (doneWait != null) waits.add(doneWait.future);
          await Future.any(waits);
        } finally {
          // F9.1 — KHÔNG await cancel(): cancel generator chỉ được tối đa
          // ~120 ms (poll) và tuyệt đối không được chặn vòng chuyển đoạn.
          unawaited(progressSub?.cancel());
        }
      }
      if (generation != _globalTtsGeneration) return;
    }
    _clearKaraoke();
  }

  Future<void> _toggleSegmentTts(
    TipitakaSegment segment,
    int absoluteIndex,
  ) async {
    if (_speakingSegmentId == segment.id) {
      await _stopTts();
      return;
    }
    if (_speechChunks(segment).isEmpty) return;
    final generation = ++_globalTtsGeneration;
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _readingArticle = false;
      _speakingSegmentId = segment.id;
      _ttsCursor = absoluteIndex;
      _karaoke = null;
      // F5 — phát đoạn đơn lẻ thay phiên ôn từ khó.
      _reviewingWords = false;
    });
    _followSpeakingSegment();
    await _speakSegmentChunks(segment, generation);
    if (!mounted || generation != _globalTtsGeneration) return;
    setState(() {
      _speakingSegmentId = null;
      _karaoke = null;
      _ttsCursor = _tts.playbackUnavailable ? absoluteIndex : absoluteIndex + 1;
    });
  }

  Future<void> _toggleArticleTts() async {
    if (_readingArticle) {
      await _stopTts();
      return;
    }
    final generation = ++_globalTtsGeneration;
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _readingArticle = true;
      // F5 — đọc bài thay phiên ôn từ khó.
      _reviewingWords = false;
    });
    final startOffset = _ttsCursor.clamp(0, _totalCount).toInt();
    // TPI-LEARN-002 F5 — read-along: đọc lại cả bài N lượt (mỗi lượt bắt
    // đầu từ cùng vị trí), nghỉ giữa các đoạn theo `readAloudGapMs`.
    final passes = _appearance.readAloudPasses;
    final gapMs = _appearance.readAloudGapMs;
    try {
      final db = await TipitakaDb.openReady();
      for (var pass = 0; pass < passes; pass++) {
        var offset = startOffset == 0 && _loadedOffset > 0
            ? _loadedOffset
            : startOffset;
        while (offset < _totalCount && generation == _globalTtsGeneration) {
          final page = await TipitakaDb.getSegmentsByBook(
            db,
            widget.bookId,
            limit: 30,
            offset: offset,
          );
          if (page.isEmpty) break;
          for (final segment in page) {
            if (generation != _globalTtsGeneration) return;
            setState(() {
              _speakingSegmentId = segment.id;
              _ttsCursor = offset;
              _karaoke = null;
            });
            // TPI-LEARN-002 F3 — tự cuộn theo đoạn đang đọc (nhường tay
            // người dùng 5s rồi nối lại, chính sách tab Đọc).
            _followSpeakingSegment();
            await _speakSegmentChunks(segment, generation);
            if (generation != _globalTtsGeneration || _tts.playbackUnavailable) return;
            offset++;
            _ttsCursor = offset;
            // F5 — khoảng nghỉ giữa các đoạn (trừ đoạn cuối của lượt cuối;
            // khoảng nghỉ sau đoạn cuối của lượt trước chính là khoảng
            // nghỉ giữa các lượt đọc lại cả bài).
            if (gapMs > 0 && (offset < _totalCount || pass < passes - 1)) {
              await Future.delayed(Duration(milliseconds: gapMs));
              if (generation != _globalTtsGeneration) return;
            }
          }
        }
      }
    } finally {
      if (mounted && generation == _globalTtsGeneration) {
        setState(() {
          _readingArticle = false;
          _speakingSegmentId = null;
          _karaoke = null;
          if (_ttsCursor >= _totalCount) _ttsCursor = 0;
        });
      }
    }
  }

  /// TPI-LEARN-002 F5 — "ôn từ khó của sách này": đọc các từ đã chấm trong
  /// sách theo thứ tự khó → dễ (giống `speakDifficultWordsFirst` của tab
  /// Đọc), mỗi từ lặp theo `repeatCount` và tốc độ theo `ttsSpeed` của mức.
  /// Từ Pāli qua giọng Hindi như các chunk thường.
  Future<void> _toggleVocabReview() async {
    if (_reviewingWords) {
      await _stopTts();
      return;
    }
    final store = TipitakaWordDifficultyStore.instance;
    final ratings =
        store.ratingsForBook(tipitakaVocabularyBookKey(_worklistBook));
    if (ratings.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Chưa có từ khó nào để ôn'))),
      );
      return;
    }
    final words = orderDifficultWordsFirst(ratings);
    final generation = ++_globalTtsGeneration;
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _readingArticle = false;
      _speakingSegmentId = null;
      _reviewingWords = true;
      _karaoke = null;
    });
    final previousSpeed = _ttsSpeed;
    try {
      for (final word in words) {
        if (generation != _globalTtsGeneration) return;
        final level = ratings[word]!;
        _tts.configure(speed: level.ttsSpeed);
        for (var i = 0; i < level.repeatCount; i++) {
          if (generation != _globalTtsGeneration) return;
          await _tts.speak(
            preparePaliForTts(word),
            reader: TtsReader.tipitaka,
            language: 'hi',
            matchVoiceLanguage: true,
          );
          if (_tts.playbackUnavailable) return;
          // TPI-LEARN-002 F8 — barrier: chờ từ này đọc xong rồi mới lặp/từ
          // kế (không thì các lần speak cắt nhau).
          await _tts.awaitLineFinished();
          if (i < level.repeatCount - 1) {
            await Future.delayed(const Duration(milliseconds: 500));
          }
        }
        await Future.delayed(const Duration(milliseconds: 800));
      }
    } finally {
      // Trả tốc độ người dùng đã chọn (tab Đọc reset về 1.0; ở đây giữ
      // đúng slider hiện tại của reader).
      _tts.configure(speed: previousSpeed);
      if (mounted && generation == _globalTtsGeneration) {
        setState(() => _reviewingWords = false);
      }
    }
  }

  String _outlineTitle(TipitakaSegment segment) {
    final translated = cleanTipitakaText(
      segment.translationFor(_appearance.primaryLanguage),
    );
    final secondary = translated.isNotEmpty
        ? translated
        : cleanTipitakaText(segment.firstTranslation?.value ?? '');
    final text = secondary.isNotEmpty
        ? secondary
        : cleanTipitakaText(segment.canonicalPaliText).isNotEmpty
            ? cleanTipitakaText(segment.canonicalPaliText)
            : cleanTipitakaText(segment.firstTranslation?.value ?? '');
    return text.isEmpty ? context.uiText('Mục chưa có tiêu đề') : text;
  }

  Future<void> _openTableOfContents() async {
    final db = await TipitakaDb.openReady();
    final outline = await TipitakaDb.getBookOutline(db, widget.bookId);
    if (!mounted) return;
    final selected = await showAppGlassModalSheet<TipitakaSegment>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        var query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final needle = query.trim().toLowerCase();
            final items = needle.isEmpty
                ? outline
                : outline
                    .where((segment) => _outlineTitle(segment)
                        .toLowerCase()
                        .contains(needle))
                    .toList();
            return SafeArea(
              child: FractionallySizedBox(
                heightFactor: .82,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.format_list_numbered),
                      title: Text(
                        context.uiText('Mục lục chi tiết'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      trailing: Text(
                        context.uiText('${items.length}/${outline.length}'),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: TextField(
                        autofocus: outline.length > 12,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: const Icon(Icons.search, size: 20),
                          hintText: context.uiText('Lọc mục lục…'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (value) =>
                            setSheetState(() => query = value),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Text(
                                context.uiText('Không có mục nào khớp bộ lọc.'),
                              ),
                            )
                          : ListView.builder(
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final segment = items[index];
                                return ListTile(
                                  dense: true,
                                  leading: Text(
                                    context.uiText('${outline.indexOf(segment) + 1}'),
                                  ),
                                  title: Text(
                                    _outlineTitle(segment),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () =>
                                      Navigator.pop(context, segment),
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
    if (selected == null) return;
    _requestedSegmentId = selected.id;
    _ttsCursor = await TipitakaDb.getSegmentOrderIndex(db, selected.id) ?? 0;
    await _loadFirstPage();
    _scrollToTop();
  }

  void _showTechnicalDetails() {
    final index = _worklistBook.catalogIndex;
    showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.data_object),
          title: Text(context.uiText('Chi tiết kỹ thuật')),
          subtitle: Text(context.uiText('${index.normalizedCode}\n${index.sourceTable}')),
        ),
      ),
    );
  }

  ThemeData _resolveReadingTheme(ThemeData base) {
    final theme = _appearance.readingTheme;
    if (theme == TipitakaReadingTheme.system) return base;
    // `ColorScheme.fromSeed` runs the Material colour algorithm (~ms). The
    // reader rebuilds on every scroll step, appearance change and TTS cue, so
    // resolving the same seed+mode again is pure waste.
    if (identical(base, _themeCacheBase) &&
        theme == _themeCacheMode &&
        _themeCache != null) {
      return _themeCache!;
    }
    final resolved = _buildReadingTheme(base, theme);
    _themeCacheBase = base;
    _themeCacheMode = theme;
    _themeCache = resolved;
    return resolved;
  }

  ThemeData? _themeCache;
  ThemeData? _themeCacheBase;
  TipitakaReadingTheme? _themeCacheMode;

  ThemeData _buildReadingTheme(
    ThemeData base,
    TipitakaReadingTheme theme,
  ) {
    if (theme == TipitakaReadingTheme.light) {
      return _applyScheme(
        base,
        ColorScheme.fromSeed(
          seedColor: base.colorScheme.primary,
          brightness: Brightness.light,
        ),
      );
    }
    if (theme == TipitakaReadingTheme.sepia) {
      return _applyScheme(
        base,
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF836546),
          brightness: Brightness.light,
        ).copyWith(
          surface: const Color(0xFFF5EDDC),
          surfaceContainerLowest: const Color(0xFFFBF7EC),
          surfaceContainerLow: const Color(0xFFF2E9D5),
          surfaceContainer: const Color(0xFFEEE3CC),
          surfaceContainerHigh: const Color(0xFFEADCC1),
          surfaceContainerHighest: const Color(0xFFE5D6B9),
          onSurface: const Color(0xFF3B332A),
          onSurfaceVariant: const Color(0xFF5E5546),
          outlineVariant: const Color(0xFFC9BCA3),
        ),
      );
    }
    return _applyScheme(
      base,
      ColorScheme.fromSeed(
        seedColor: base.colorScheme.primary,
        brightness: Brightness.dark,
      ).copyWith(
        surface: const Color(0xFF14110D),
        surfaceContainerLowest: const Color(0xFF0F0D0A),
        surfaceContainerLow: const Color(0xFF1A1712),
        surfaceContainer: const Color(0xFF1F1B15),
        surfaceContainerHigh: const Color(0xFF25211A),
        surfaceContainerHighest: const Color(0xFF2D2820),
      ),
    );
  }

  ThemeData _applyScheme(ThemeData base, ColorScheme scheme) {
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
    );
  }

  @override
  Widget build(BuildContext context) {
    final readerTheme = _resolveReadingTheme(Theme.of(context));
    if (_loading) {
      // TIPI-PERF-01: a full-screen spinner told the user nothing and made a
      // 300 ms open feel like a stall. The skeleton paints the real chrome
      // (title, progress, page shape) on the first frame, and the text fades
      // in as soon as the first page arrives.
      return Theme(
        data: readerTheme,
        child: _ReaderLoadingSkeleton(
          title: widget.bookName.trim(),
          showBackButton: !widget.embedded,
        ),
      );
    }
    if (_error != null && _segments.isEmpty) {
      return Theme(
        data: readerTheme,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded,
            title: const Text('Tipiṭaka'),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.menu_book_outlined, size: 56),
                  const SizedBox(height: 12),
                  Text(
                    context.uiText('Không thể mở nội dung sách.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _loadFirstPage,
                    icon: const Icon(Icons.refresh),
                    label: Text(context.uiText('Thử lại')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TipitakaDownloadScreen(),
                      ),
                    ),
                    child: Text(context.uiText('Quản lý dữ liệu')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final requestedTitle = widget.bookName.trim();
    final title = requestedTitle.isEmpty ||
            _worklistBook.isTechnicalTitle(requestedTitle)
        ? _worklistBook.displayTitle(_appearance.primaryLanguage)
        : requestedTitle;
    return Theme(
      data: readerTheme,
      child: Scaffold(
        floatingActionButton: _segments.length > _pageSize
            ? FloatingActionButton.small(
                heroTag: 'tipitaka-reader-top',
                onPressed: _scrollToTop,
                tooltip: context.uiText('Về đầu sách'),
                child: const Icon(Icons.keyboard_arrow_up),
              )
            : null,
        body: RefreshIndicator(
          onRefresh: _loadFirstPage,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final available = constraints.maxWidth;
              final horizontal = available > 840
                  ? ((available - 800) / 2).clamp(12.0, 480.0).toDouble()
                  : 12.0;
              // TPI-LEARN-002 F3 — nhường quyền cuộn cho người dùng 5s
              // (READ-UI-121): chỉ cú kéo tay thật (dragDetails) mới đếm.
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  // `dragDetails` chỉ có trên ScrollUpdateNotification
                  // (đúng pattern tab Đọc): chỉ kéo tay thật mới đếm.
                  if (notification is ScrollUpdateNotification &&
                      notification.dragDetails != null) {
                    _manualScrollUntil =
                        DateTime.now().add(readAutoScrollManualPause);
                  }
                  return false;
                },
                child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    automaticallyImplyLeading: !widget.embedded,
                    floating: true,
                    snap: true,
                    titleSpacing: 16,
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (_speakingSegmentId != null)
                          const ReaderPlaybackLabel(TtsReader.tipitaka)
                        else Text(
                          _segments.isEmpty
                              ? '0/$_totalCount ${context.uiText('đoạn')}'
                              : '${context.uiText('Đoạn')} ${_loadedOffset + 1}'
                                '–${_loadedOffset + _segments.length}'
                                '/$_totalCount',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    actions: [
                      if (widget.onOpenParallel != null)
                        IconButton(
                          tooltip: context.uiText('Mở bản đối chiếu'),
                          onPressed: widget.onOpenParallel,
                          icon: const Icon(Icons.compare_arrows),
                        ),
                      IconButton(
                        tooltip: context.uiText('Mục lục chi tiết'),
                        onPressed: _openTableOfContents,
                        icon: const Icon(Icons.format_list_numbered),
                      ),
                      if (_readingArticle || _speakingSegmentId != null)
                        const SaraInlineDockedSlot(),
                      IconButton(
                        tooltip: _readingArticle
                            ? context.uiText('Dừng đọc bài')
                            : context.uiText('Đọc bài từ vị trí hiện tại'),
                        onPressed: _toggleArticleTts,
                        icon: Icon(_readingArticle
                            ? Icons.stop_circle
                            : Icons.play_circle),
                      ),
                      IconButton(
                        tooltip: context.uiText('Cài đặt hiển thị'),
                        onPressed: _openSettings,
                        icon: const Icon(Icons.tune),
                      ),
                      IconButton(
                        tooltip: context.uiText('Chi tiết kỹ thuật'),
                        onPressed: _showTechnicalDetails,
                        icon: const Icon(Icons.info_outline),
                      ),
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(3),
                      child: _scrollProgress <= 0
                          ? const SizedBox(height: 3)
                          : LinearProgressIndicator(
                              value: _scrollProgress,
                              minHeight: 3,
                              backgroundColor: Colors.transparent,
                            ),
                    ),
                  ),
                  SliverPadding(
                    padding:
                        EdgeInsets.fromLTRB(horizontal, 12, horizontal, 32),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildItem(context, index, title),
                        childCount: _itemCount,
                      ),
                    ),
                  ),
                ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int index, String title) {
    if (index == 0) return _buildBookHeader(context, title);
    final segmentStart = 1 + _previousSlot;
    if (index < segmentStart) return _buildPreviousLoader(context);
    final segmentIndex = index - segmentStart;
    if (segmentIndex < _segments.length) {
      final segment = _segments[segmentIndex];
      final number = _loadedOffset + segmentIndex + 1;
      final kind = tipitakaBlockKind(segment);
      if (kind == TipitakaBlockKind.hangnum) {
        return _ParagraphNumberLine(
          key: ValueKey('tipitaka-hangnum-${segment.id}'),
          label: tipitakaParagraphNumber(segment),
        );
      }
      final isSpeaking = _speakingSegmentId == segment.id;
      return _SectionBlock(
        // Đoạn đang phát dùng GlobalKey riêng để auto-follow (F3) tìm
        // đúng context cho `Scrollable.ensureVisible`.
        key: isSpeaking ? _speakingSegmentKey : _keyForSegment(segment),
        segment: segment,
        number: number,
        kind: kind,
        showPali: _showPali,
        showPrimaryTranslation: _showPrimaryTranslation,
        primaryLanguage: _appearance.primaryLanguage,
        showEnglishSecondary: _showEnglishSecondary,
        fontScale: _appearance.fontScale,
        isSpeaking: isSpeaking,
        karaoke: isSpeaking ? _karaoke : null,
        isAnchor: _requestedSegmentId == segment.id,
        highlight: _highlights[segment.id],
        apparatusInline: _appearance.apparatusInline,
        onEditHighlight: _editHighlight,
        onShareSegment: _shareSegment,
        onSpeakSegment: (value) =>
            _toggleSegmentTts(value, _loadedOffset + segmentIndex),
        onTextSelection: _onTextSelection,
        onWordTap: _onWordTap,
        onSaveSegment: _saveWholeSegment,
        onLearnSegment: _learnWholeSegment,
        onConsultSegment: _consultSegment,
        wordStore: _appearance.wordDifficultyEnabled
            ? TipitakaWordDifficultyStore.instance
            : null,
        fadeKnownWords: _appearance.fadeKnownWords,
        onRateWord: _appearance.wordDifficultyEnabled ? _rateWord : null,
        // F9 (#23) — chọn cụm nhiều từ: chỉ bật khi đang bật tính năng chấm.
        phraseSelection: _appearance.wordDifficultyEnabled ? _phraseSel : null,
        onPhraseLongPress: _appearance.wordDifficultyEnabled
            ? _phraseLongPress
            : null,
        onPhraseTap: _phraseTap,
        onPhraseCancel: _phraseCancel,
        onPhraseRate: _phraseRate,
      );
    }
    return _buildEndOfBook(context);
  }

  Widget _buildPreviousLoader(BuildContext context) {
    if (_loadingPrevious) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Center(
        child: TextButton.icon(
          onPressed: _loadPrevious,
          icon: const Icon(Icons.expand_less),
          label: Text(context.uiText('Tải các đoạn phía trước')),
        ),
      ),
    );
  }

  Widget _buildBookHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final edition = _worklistBook.catalogIndex.editionLabel;
    final languageNames = _availableLanguages
        .where((code) => code != 'pi')
        .map(tipitakaLanguageLabel)
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            edition.isEmpty
                ? 'TIPIṬAKA'
                : 'TIPIṬAKA · ${edition.toUpperCase()}',
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: scheme.secondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 25 * _appearance.fontScale,
              height: 1.25,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
              fontFamily: tipitakaSerifFamily,
              fontFamilyFallback: tipitakaSerifFallback,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _hasPali
                ? context.uiText(
                    'Đọc song song Pāli và bản dịch theo từng đoạn. Nội dung tự tải thêm khi cuộn.',
                  )
                : context.uiText(
                    'Đang đọc bản dịch độc lập. Nên import Pāli để đối chiếu tốt hơn.',
                  ),
            style: theme.textTheme.bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.notes, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  languageNames.isEmpty
                      ? '$_totalCount ${context.uiText('đoạn')}'
                      : '$_totalCount ${context.uiText('đoạn')} · $languageNames',
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          // TPI-LEARN-002 F5 — độ phủ từ đã biết (trên các đoạn đã tải) +
          // nút ôn từ khó của sách này.
          if (_hasPali) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.school_outlined,
                    size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _coverage == null || _coverage!.tokens == 0
                        ? context.uiText('Độ phủ từ đã biết')
                        : '${context.uiText('Độ phủ từ đã biết')}: '
                            '${_coverage!.percent}%',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                TextButton.icon(
                  onPressed: _reviewingWords ? _stopTts : _toggleVocabReview,
                  icon: Icon(
                    _reviewingWords
                        ? Icons.stop_circle_outlined
                        : Icons.repeat_outlined,
                    size: 18,
                  ),
                  label: Text(_reviewingWords
                      ? context.uiText('Dừng ôn từ khó')
                      : context.uiText('Ôn từ khó của sách này')),
                ),
              ],
            ),
          ],
          if (!_hasPali) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText('Pāli không bắt buộc để tiếp tục đọc.'),
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _buildEndOfBook(BuildContext context) {
    final theme = Theme.of(context);
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMore,
            icon: const Icon(Icons.expand_more),
            label: Text(context.uiText('Tải thêm đoạn')),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          Divider(
            indent: 120,
            endIndent: 120,
            color: theme.colorScheme.outlineVariant,
          ),
          const SizedBox(height: 10),
          Text(
            context.uiText('Đã hiển thị toàn bộ nội dung sách.'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Slim inline paragraph-number line for CSCD `hangnum` rows (1. 2. 3.) —
/// previously each one inflated into a full card.
class _ParagraphNumberLine extends StatelessWidget {
  final String label;

  const _ParagraphNumberLine({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: .5,
              fontWeight: FontWeight.w700,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: .85),
            ),
      ),
    );
  }
}

/// One semantic section of the page: a heading (book/chapter/subhead/center)
/// or a paragraph with reference chip, action row and aligned text blocks.
class _SectionBlock extends StatelessWidget {
  final TipitakaSegment segment;
  final int number;
  final TipitakaBlockKind kind;
  final bool showPali;
  final bool showPrimaryTranslation;
  final String primaryLanguage;
  final bool showEnglishSecondary;
  final double fontScale;
  final bool isSpeaking;
  final bool isAnchor;
  final TipitakaHighlight? highlight;

  /// TPI-LEARN-002 F3 — trạng thái karaoke (cụm từ đang phát) của đoạn này.
  final TipitakaKaraoke? karaoke;
  final bool apparatusInline;
  final Future<void> Function(TipitakaSegment segment)? onEditHighlight;
  final Future<void> Function(TipitakaSegment segment)? onShareSegment;
  final Future<void> Function(TipitakaSegment segment)? onSpeakSegment;
  /// THƯ-52 — chọn một khoảng ở khối chữ nào (kèm ngôn ngữ + toàn văn khối).
  final void Function(TipitakaSegment segment, String language, String blockText,
      TextSelection selection)? onTextSelection;

  /// THƯ-52 — chạm một từ (offset UTF-16 trong khối chữ).
  final void Function(TipitakaSegment segment, String language, String blockText,
      int offset)? onWordTap;
  final Future<void> Function(TipitakaSegment segment)? onSaveSegment;
  final Future<void> Function(TipitakaSegment segment)? onLearnSegment;
  final Future<void> Function(TipitakaSegment segment)? onConsultSegment;
  final TipitakaWordDifficultyStore? wordStore;
  final bool fadeKnownWords;
  final void Function(String word, String language)? onRateWord;

  /// TPI-LEARN-002 F9 (#23) — vùng token đang chọn để đánh giá cụm nhiều
  /// từ (null = không có; chỉ "nằm" trong khối khớp segmentId + language).
  final _PhraseSelection? phraseSelection;
  final void Function(int segmentId, String language, int tokenIndex)?
      onPhraseLongPress;
  final ValueChanged<int>? onPhraseTap;
  final VoidCallback? onPhraseCancel;
  final void Function(String phrase, String language)? onPhraseRate;

  const _SectionBlock({
    super.key,
    required this.segment,
    required this.number,
    required this.kind,
    required this.showPali,
    required this.showPrimaryTranslation,
    required this.primaryLanguage,
    required this.showEnglishSecondary,
    required this.fontScale,
    required this.isSpeaking,
    required this.isAnchor,
    required this.highlight,
    this.karaoke,
    required this.apparatusInline,
    this.onEditHighlight,
    this.onShareSegment,
    this.onSpeakSegment,
    this.onTextSelection,
    this.onWordTap,
    this.onSaveSegment,
    this.onLearnSegment,
    this.onConsultSegment,
    this.wordStore,
    this.fadeKnownWords = false,
    this.onRateWord,
    this.phraseSelection,
    this.onPhraseLongPress,
    this.onPhraseTap,
    this.onPhraseCancel,
    this.onPhraseRate,
  });

  @override
  Widget build(BuildContext context) {
    final parsedPali = parseTipitakaText(
      segment.canonicalPaliText,
      apparatusInline: apparatusInline,
    );
    final paliText = parsedPali.text;
    final translation = _resolveTranslation(segment, primaryLanguage);
    final englishText = cleanTipitakaText(segment.translationEn ?? '');

    // F9 (#23) — selection cụm chỉ hiệu lực trong khối khớp segment + ngôn
    // ngữ; range (lo..hi) và callback xác nhận tính tại đây (khối nào biết
    // văn bản của khối đó để gộp token).
    final phraseSelection = this.phraseSelection;
    _PhraseSelection? phraseFor(String language) {
      if (phraseSelection == null ||
          phraseSelection.segmentId != segment.id ||
          phraseSelection.language != language) {
        return null;
      }
      return phraseSelection;
    }

    (int, int)? rangeFor(String language) {
      final selection = phraseFor(language);
      if (selection == null) return null;
      return (selection.lo, selection.hi);
    }

    ValueChanged<int>? tapFor(String language) =>
        phraseFor(language) == null ? null : onPhraseTap;

    VoidCallback? confirmFor(String language, String blockText) {
      final selection = phraseFor(language);
      if (selection == null || onPhraseRate == null) return null;
      return () {
        final tokens = karaokeTokens(blockText);
        if (tokens.isEmpty) {
          onPhraseCancel?.call();
          return;
        }
        final lo = selection.lo.clamp(0, tokens.length - 1).toInt();
        final hi = selection.hi.clamp(0, tokens.length - 1).toInt();
        onPhraseRate!(
          tokens.sublist(lo, hi + 1).join(' '),
          language,
        );
      };
    }

    VoidCallback? cancelFor(String language) =>
        phraseFor(language) == null ? null : onPhraseCancel;

    final phraseLongPress = onPhraseLongPress;
    final transLang = translation.language ?? primaryLanguage;
    final showEnglishBlock = showEnglishSecondary &&
        englishText.isNotEmpty &&
        translation.language != 'en';

    if (kind != TipitakaBlockKind.paragraph &&
        kind != TipitakaBlockKind.gatha) {
      // Headings keep the canonical title when no translation exists, even
      // in translation-only mode — an empty heading would strand the reader.
      final headingPali = showPali || translation.text.isEmpty ? paliText : '';
      return _HeadingBlock(
        kind: kind,
        paliText: headingPali,
        translationText: showPrimaryTranslation ? translation.text : '',
        englishText: showEnglishSecondary ? englishText : '',
        fontScale: fontScale,
      );
    }

    final visiblePali = showPali && paliText.isNotEmpty;
    final visibleTranslation =
        showPrimaryTranslation && translation.text.isNotEmpty;
    // Translation-only mode must never strand the reader on an empty slot:
    // fall back to the canonical text, clearly labelled as Pāli.
    final paliFallback = showPrimaryTranslation &&
        !visiblePali &&
        translation.text.isEmpty &&
        paliText.isNotEmpty;
    final hasVisibleText =
        visiblePali || visibleTranslation || showEnglishBlock || paliFallback;
    final verse = kind == TipitakaBlockKind.gatha;

    final scheme = Theme.of(context).colorScheme;
    // TPI-LEARN-002 F3 — karaoke chỉ tô khối khớp ngôn ngữ của chunk đang
    // phát (Pāli ↔ chunk isPali; bản dịch/EN ↔ languageCode).
    final activeKaraoke = karaoke;
    final karaokeLang =
        (activeKaraoke?.languageCode ?? '').trim().toLowerCase();
    final primaryLang =
        (translation.language ?? '').trim().toLowerCase().replaceAll('_', '-');
    final karaokeOnPali = activeKaraoke != null &&
        activeKaraoke.isActive &&
        activeKaraoke.isPali;
    final karaokeOnTranslation = activeKaraoke != null &&
        activeKaraoke.isActive &&
        !activeKaraoke.isPali &&
        karaokeLang.isNotEmpty &&
        karaokeLang == primaryLang;
    final karaokeOnEnglish = activeKaraoke != null &&
        activeKaraoke.isActive &&
        !activeKaraoke.isPali &&
        karaokeLang == 'en';
    final decorated = isSpeaking || isAnchor || highlight != null;
    return GestureDetector(
      onLongPress: onEditHighlight == null ? null : () => onEditHighlight!(segment),
      child: Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: decorated
          ? BoxDecoration(
              color: isSpeaking
                  ? scheme.primaryContainer.withValues(alpha: .24)
                  : highlight != null
                      ? _highlightColor(highlight!.color).withValues(alpha: .22)
                      : scheme.secondaryContainer.withValues(alpha: .28),
              borderRadius: BorderRadius.circular(14),
            )
          : null,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SegmentMetaBar(
            segment: segment,
            number: number,
            isSpeaking: isSpeaking,
            onSpeakSegment: onSpeakSegment,
            onSaveSegment: onSaveSegment,
            onLearnSegment: onLearnSegment,
            onConsultSegment: onConsultSegment,
            onEditHighlight: onEditHighlight,
            onShareSegment: onShareSegment,
          ),
          if (visiblePali || paliFallback) ...[
            const SizedBox(height: 12),
            _TextBlock(
              label: 'PĀḶI',
              text: paliText,
              fontSize: 18 * fontScale,
              italic: true,
              verse: verse,
              color: scheme.onSurface,
              wordStore: wordStore,
              fadeKnownWords: fadeKnownWords,
              karaoke: karaokeOnPali ? activeKaraoke : null,
              language: 'pi',
              onRateWord: onRateWord,
              phraseRange: rangeFor('pi'),
              onPhraseLongPress: phraseLongPress == null
                  ? null
                  : (index) => phraseLongPress(segment.id, 'pi', index),
              onPhraseTap: tapFor('pi'),
              onPhraseCancel: cancelFor('pi'),
              onPhraseConfirm: confirmFor('pi', paliText),
              onSelectionChanged: onTextSelection == null
                  ? null
                  : (selection) =>
                      onTextSelection!(segment, 'pi', paliText, selection),
              onWordTap: onWordTap == null
                  ? null
                  : (offset) => onWordTap!(segment, 'pi', paliText, offset),
            ),
          ],
          // TPI-LEARN-002 F8 — wordStore cho MỌI khối (bản dịch/EN như Pāli):
          // màu độ khó đã chấm ở tab Đọc/wordlist hiện ra khi bật cài đặt,
          // và chạm từ trong khối này chấm được tại chỗ (F7 đã nối onRateWord).
          if (visibleTranslation) ...[
            const SizedBox(height: 12),
            _TextBlock(
              label: tipitakaLanguageLabel(transLang).toUpperCase(),
              text: translation.text,
              fontSize: 16 * fontScale,
              color: scheme.onSurface,
              tinted: true,
              wordStore: wordStore,
              fadeKnownWords: fadeKnownWords,
              karaoke: karaokeOnTranslation ? activeKaraoke : null,
              language: translation.language ?? primaryLanguage,
              onRateWord: onRateWord,
              phraseRange: rangeFor(transLang),
              onPhraseLongPress: phraseLongPress == null
                  ? null
                  : (index) => phraseLongPress(segment.id, transLang, index),
              onPhraseTap: tapFor(transLang),
              onPhraseCancel: cancelFor(transLang),
              onPhraseConfirm: confirmFor(transLang, translation.text),
              onSelectionChanged: onTextSelection == null
                  ? null
                  : (selection) => onTextSelection!(
                      segment, transLang, translation.text, selection),
              onWordTap: onWordTap == null
                  ? null
                  : (offset) =>
                      onWordTap!(segment, transLang, translation.text, offset),
            ),
          ],
          if (showEnglishBlock) ...[
            const SizedBox(height: 12),
            _TextBlock(
              label: 'ENGLISH',
              text: englishText,
              fontSize: 16 * fontScale,
              color: scheme.onSurface,
              tinted: true,
              wordStore: wordStore,
              fadeKnownWords: fadeKnownWords,
              karaoke: karaokeOnEnglish ? activeKaraoke : null,
              language: 'en',
              onRateWord: onRateWord,
              phraseRange: rangeFor('en'),
              onPhraseLongPress: phraseLongPress == null
                  ? null
                  : (index) => phraseLongPress(segment.id, 'en', index),
              onPhraseTap: tapFor('en'),
              onPhraseCancel: cancelFor('en'),
              onPhraseConfirm: confirmFor('en', englishText),
              onSelectionChanged: onTextSelection == null
                  ? null
                  : (selection) =>
                      onTextSelection!(segment, 'en', englishText, selection),
              onWordTap: onWordTap == null
                  ? null
                  : (offset) => onWordTap!(segment, 'en', englishText, offset),
            ),
          ],
          if (!hasVisibleText)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                context.uiText('Đoạn này chưa có nội dung văn bản.'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          if (!apparatusInline && parsedPali.apparatus.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final note in parsedPali.apparatus)
                  ActionChip(
                    avatar: const Icon(Icons.info_outline, size: 16),
                    label: Text(context.uiText('Chú thích dị bản')),
                    onPressed: () => showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
                      context: context,
                      showDragHandle: true,
                      builder: (context) => SafeArea(
                        child: ListTile(
                          leading: const Icon(Icons.info_outline),
                          title: Text(context.uiText('Chú thích dị bản')),
                          subtitle: SelectableText(note),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if ((highlight?.note ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.sticky_note_2_outlined, size: 17),
                const SizedBox(width: 7),
                Expanded(child: Text(highlight!.note)),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Divider(
            height: 1,
            thickness: .6,
            color: scheme.outlineVariant.withValues(alpha: .7),
          ),
        ],
      ),
    ));
  }
}

/// Reference chip + per-paragraph actions, adaptive to the available width so
/// the workspace split view on narrow screens never overflows: page markers
/// and the line number drop first, then save/learn fold into an overflow
/// menu, and in the tightest panes everything lives in that menu.
class _SegmentMetaBar extends StatelessWidget {
  final TipitakaSegment segment;
  final int number;
  final bool isSpeaking;
  final Future<void> Function(TipitakaSegment segment)? onSpeakSegment;
  final Future<void> Function(TipitakaSegment segment)? onSaveSegment;
  final Future<void> Function(TipitakaSegment segment)? onLearnSegment;
  final Future<void> Function(TipitakaSegment segment)? onConsultSegment;
  final Future<void> Function(TipitakaSegment segment)? onEditHighlight;
  final Future<void> Function(TipitakaSegment segment)? onShareSegment;

  const _SegmentMetaBar({
    required this.segment,
    required this.number,
    required this.isSpeaking,
    this.onSpeakSegment,
    this.onSaveSegment,
    this.onLearnSegment,
    this.onConsultSegment,
    this.onEditHighlight,
    this.onShareSegment,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;
        final tight = constraints.maxWidth < 330;
        final menuItems = <PopupMenuEntry<String>>[
          if (onConsultSegment != null)
            PopupMenuItem<String>(
              value: 'consult',
              child: _menuRow(context, Icons.eco_outlined,
                  context.uiText('Cùng Sara tra đoạn này')),
            ),
          if (tight && onSpeakSegment != null)
            PopupMenuItem<String>(
              value: 'speak',
              child: _menuRow(
                context,
                isSpeaking ? Icons.stop_circle : Icons.volume_up_outlined,
                isSpeaking
                    ? context.uiText('Dừng đọc đoạn')
                    : context.uiText('Đọc đoạn này'),
              ),
            ),
          if (onSaveSegment != null)
            PopupMenuItem<String>(
              value: 'save',
              child: _menuRow(
                context,
                Icons.bookmark_add_outlined,
                context.uiText('Lưu đoạn vào Wordlist'),
              ),
            ),
          if (onEditHighlight != null)
            PopupMenuItem<String>(
              value: 'highlight',
              child: _menuRow(
                context,
                Icons.highlight_outlined,
                context.uiText('Đánh dấu và ghi chú'),
              ),
            ),
          if (onShareSegment != null)
            PopupMenuItem<String>(
              value: 'share',
              child: _menuRow(
                context,
                Icons.share_outlined,
                context.uiText('Chia sẻ đoạn'),
              ),
            ),
          if (onLearnSegment != null)
            PopupMenuItem<String>(
              value: 'learn',
              child: _menuRow(
                context,
                Icons.school_outlined,
                context.uiText('Ôn đoạn này ngay'),
              ),
            ),
        ];
        final useOverflowMenu = onConsultSegment != null || tight ||
            (compact && (onSaveSegment != null || onLearnSegment != null ||
                onEditHighlight != null || onShareSegment != null));
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: .75),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  _referenceLabel(context, segment, number),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            if (!compact)
              for (final marker
                  in tipitakaPageMarkers(segment.canonicalPaliText).take(2))
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      marker,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
            const Spacer(),
            if (onSpeakSegment != null && !tight)
              IconButton(
                tooltip: isSpeaking
                    ? context.uiText('Dừng đọc đoạn')
                    : context.uiText('Đọc đoạn này'),
                visualDensity: VisualDensity.compact,
                color: scheme.onSurfaceVariant,
                onPressed: () => onSpeakSegment!(segment),
                icon: Icon(
                  isSpeaking ? Icons.stop_circle : Icons.volume_up_outlined,
                ),
              ),
            if (useOverflowMenu && menuItems.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: context.uiText('Thêm thao tác'),
                iconSize: 21,
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                onSelected: (value) {
                  if (value == 'consult') {
                    onConsultSegment?.call(segment);
                  } else if (value == 'speak') {
                    onSpeakSegment?.call(segment);
                  } else if (value == 'save') {
                    onSaveSegment?.call(segment);
                  } else if (value == 'highlight') {
                    onEditHighlight?.call(segment);
                  } else if (value == 'share') {
                    onShareSegment?.call(segment);
                  } else if (value == 'learn') {
                    onLearnSegment?.call(segment);
                  }
                },
                itemBuilder: (context) => menuItems,
              )
            else ...[
              if (onSaveSegment != null)
                IconButton(
                  tooltip: context.uiText('Lưu đoạn vào Wordlist'),
                  visualDensity: VisualDensity.compact,
                  color: scheme.onSurfaceVariant,
                  onPressed: () => onSaveSegment!(segment),
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
              if (onEditHighlight != null)
                IconButton(
                  tooltip: context.uiText('Đánh dấu và ghi chú'),
                  visualDensity: VisualDensity.compact,
                  color: scheme.onSurfaceVariant,
                  onPressed: () => onEditHighlight!(segment),
                  icon: const Icon(Icons.highlight_outlined),
                ),
              if (onShareSegment != null)
                IconButton(
                  tooltip: context.uiText('Chia sẻ đoạn'),
                  visualDensity: VisualDensity.compact,
                  color: scheme.onSurfaceVariant,
                  onPressed: () => onShareSegment!(segment),
                  icon: const Icon(Icons.share_outlined),
                ),
              if (onLearnSegment != null)
                IconButton(
                  tooltip: context.uiText('Ôn đoạn này ngay'),
                  visualDensity: VisualDensity.compact,
                  color: scheme.onSurfaceVariant,
                  onPressed: () => onLearnSegment!(segment),
                  icon: const Icon(Icons.school_outlined),
                ),
            ],
            if (!compact)
              Text(
                context.uiText('#$number'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        );
      },
    );
  }

  Widget _menuRow(BuildContext context, IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 19),
        const SizedBox(width: 10),
        Flexible(child: Text(label, maxLines: 1)),
      ],
    );
  }
}

Color _highlightColor(String value) => switch (value) {
      'green' => const Color(0xFF81C784),
      'blue' => const Color(0xFF64B5F6),
      'pink' => const Color(0xFFF48FB1),
      _ => AppColors.warning,
    };

String _highlightColorLabel(String value) => switch (value) {
      'green' => 'Xanh lá',
      'blue' => 'Xanh dương',
      'pink' => 'Hồng',
      _ => 'Vàng',
    };

String _referenceLabel(
  BuildContext context,
  TipitakaSegment segment,
  int number,
) {
  final reference = segment.reference.trim();
  final technical = reference.isEmpty ||
      reference.contains('_') ||
      RegExp(r'^(SEG|ROW|PARA)?\s*\d+$', caseSensitive: false)
          .hasMatch(reference);
  if (technical) return '${context.uiText('Đoạn')} $number';
  return reference;
}

/// Resolves the best translation for display: primary language first, then
/// the fixed translation columns, then any imported translation pack.
({String text, String? language}) _resolveTranslation(
  TipitakaSegment segment,
  String primaryLanguage,
) {
  final primary = cleanTipitakaText(segment.translationFor(primaryLanguage));
  if (primary.isNotEmpty) return (text: primary, language: primaryLanguage);
  for (final code in const ['vi', 'en', 'my', 'th']) {
    if (code == primaryLanguage) continue;
    final text = cleanTipitakaText(segment.translationFor(code));
    if (text.isNotEmpty) return (text: text, language: code);
  }
  final other = segment.firstTranslation;
  if (other != null) {
    final text = cleanTipitakaText(other.value);
    if (text.isNotEmpty) return (text: text, language: other.key);
  }
  return (text: '', language: null);
}

class _HeadingBlock extends StatelessWidget {
  final TipitakaBlockKind kind;
  final String paliText;
  final String translationText;
  final String englishText;
  final double fontScale;

  const _HeadingBlock({
    required this.kind,
    required this.paliText,
    required this.translationText,
    required this.englishText,
    required this.fontScale,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isBook = kind == TipitakaBlockKind.book;
    final isChapter = kind == TipitakaBlockKind.chapter;
    final isCenter = kind == TipitakaBlockKind.center;
    final titleSize =
        (isBook ? 22.0 : isChapter ? 20.0 : isCenter ? 17.0 : 18.0) *
            fontScale;
    final centered = isBook || isCenter;
    return Padding(
      padding: EdgeInsets.fromLTRB(6, isBook ? 26 : 16, 6, 6),
      child: Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (paliText.isNotEmpty)
            SelectableText(
              paliText,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: titleSize,
                height: 1.35,
                fontWeight:
                    isBook || isChapter ? FontWeight.w800 : FontWeight.w700,
                fontStyle: isCenter ? FontStyle.italic : FontStyle.normal,
                color: scheme.primary,
                fontFamily: tipitakaSerifFamily,
              fontFamilyFallback: tipitakaSerifFallback,
              ),
            ),
          if (translationText.isNotEmpty) ...[
            const SizedBox(height: 5),
            SelectableText(
              translationText,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: titleSize * .76,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: scheme.secondary,
                fontFamily: tipitakaSerifFamily,
              fontFamilyFallback: tipitakaSerifFallback,
              ),
            ),
          ],
          if (englishText.isNotEmpty) ...[
            const SizedBox(height: 4),
            SelectableText(
              englishText,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: titleSize * .68,
                height: 1.45,
                color: scheme.onSurfaceVariant,
                fontFamily: tipitakaSerifFamily,
              fontFamilyFallback: tipitakaSerifFallback,
              ),
            ),
          ],
          if (paliText.isEmpty &&
              translationText.isEmpty &&
              englishText.isEmpty)
            Text(context.uiText('Đoạn tiêu đề chưa có nội dung.')),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            thickness: .6,
            indent: isBook ? 60 : 0,
            endIndent: isBook ? 60 : 0,
            color: scheme.outlineVariant,
          ),
        ],
      ),
    );
  }
}

class _WordDifficultyPaliText extends StatelessWidget {
  final String text;
  final double fontSize;
  final bool italic;
  final Color baseColor;
  final TipitakaWordDifficultyStore wordStore;
  final bool fadeKnownWords;

  /// TPI-LEARN-002 F3 — karaoke: cụm từ đang phát (null = không tô).
  final TipitakaKaraoke? karaoke;
  final void Function(String word, String language)? onRateWord;
  final String language;

  /// F9 (#23) — chọn cụm nhiều từ: dải token (lo..hi) đang được chọn để
  /// đánh giá (null = không chọn); long-press bắt đầu, chạm mở rộng.
  final (int, int)? phraseRange;
  final ValueChanged<int>? onPhraseLongPress;
  final ValueChanged<int>? onPhraseTap;
  final VoidCallback? onPhraseCancel;
  final VoidCallback? onPhraseConfirm;

  const _WordDifficultyPaliText({
    required this.text,
    required this.fontSize,
    required this.italic,
    required this.baseColor,
    required this.wordStore,
    required this.fadeKnownWords,
    this.karaoke,
    required this.language,
    this.onRateWord,
    this.phraseRange,
    this.onPhraseLongPress,
    this.onPhraseTap,
    this.onPhraseCancel,
    this.onPhraseConfirm,
  });

  TextStyle _style(Color color) => TextStyle(
        color: color,
        fontSize: fontSize,
        height: 1.72,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        fontFamily: tipitakaSerifFamily,
        fontFamilyFallback: tipitakaSerifFallback,
      );

  @override
  Widget build(BuildContext context) {
    // Word-difficulty study view: every Pāli word becomes a tappable, colour-
    // coded chip. Whitespace is re-inserted as plain spaces so spacing stays
    // natural. Newlines are flattened to spaces (Pāli paragraphs are single
    // line); this is an opt-in study mode, so copy/selection is intentionally
    // dropped here.
    // TPI-LEARN-002 F3: cùng tokenization với `splitKaraokeClusters` nên
    // chỉ số token khớp tuyệt đối với cụm đang phát.
    final scheme = Theme.of(context).colorScheme;
    final words = karaokeTokens(text);
    final activeKaraoke = karaoke;
    final range = phraseRange;
    final widgets = <Widget>[];
    for (var i = 0; i < words.length; i++) {
      final token = words[i];
      final key = normalizeTipitakaWord(token);
      final level = key.isEmpty ? null : wordStore.levelFor(key);
      final color = level?.color ?? baseColor;
      final faded = fadeKnownWords && level == DifficultyLevel.easy;
      final spoken = activeKaraoke != null &&
          activeKaraoke.isActive &&
          activeKaraoke.isTokenSpoken(i);
      // F9 (#23) — token nằm trong dải chọn cụm: nền tertiary (khác karaoke
      // primary) để phân biệt "đang chọn để chấm" với "đang phát".
      final inPhrase = range != null && i >= range.$1 && i <= range.$2;
      widgets.add(
        GestureDetector(
          onTap: () {
            // F9 (#23) — đang chọn cụm: chạm = mở rộng dải (không chấm đơn).
            if (range != null) {
              onPhraseTap?.call(i);
              return;
            }
            if (onRateWord == null) return;
            onRateWord!(token, language);
          },
          onLongPress: onPhraseLongPress == null
              ? null
              : () => onPhraseLongPress!(i),
          child: Text(
            token,
            style: _style(color).copyWith(
                  color: faded ? color.withValues(alpha: 0.32) : color,
                  // Karaoke: cụm đã đọc nổi bật — vẫn GIỮ màu độ khó
                  // (study view) nên chỉ thêm đậm + nền.
                  fontWeight: spoken || inPhrase ? FontWeight.w800 : null,
                  backgroundColor: spoken
                      ? scheme.primaryContainer.withValues(alpha: .85)
                      : inPhrase
                          ? scheme.tertiaryContainer.withValues(alpha: .9)
                          : null,
                ),
          ),
        ),
      );
      if (i < words.length - 1) {
        widgets.add(Text(' ', style: _style(baseColor)));
      }
    }
    // F9 (#23) — hàng xác nhận: chấm cụm (gộp token thành phrase-key) / huỷ.
    final showConfirm =
        range != null && (onPhraseConfirm != null || onPhraseCancel != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 0, runSpacing: 2, children: widgets),
        if (showConfirm)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.fact_check_outlined, size: 16),
                  label: Text(
                    '${context.uiText('Đánh giá độ khó từ')} · '
                    '${range!.$2 - range.$1 + 1}',
                  ),
                  onPressed: onPhraseConfirm,
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: Text(context.uiText('Huỷ')),
                  onPressed: onPhraseCancel,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _WordRatingButton extends StatelessWidget {
  final DifficultyLevel level;
  final bool selected;
  final VoidCallback onTap;

  const _WordRatingButton({
    required this.level,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: level.color.withValues(alpha: selected ? 0.28 : 0.14),
          border: Border.all(color: level.color, width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          context.uiText(level.label),
          style: TextStyle(color: level.color, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _TextBlock extends StatelessWidget {
  final String label;
  final String text;
  final double fontSize;
  final bool italic;
  final bool verse;
  final Color color;
  final bool tinted;
  final ValueChanged<TextSelection>? onSelectionChanged;

  /// THƯ-52 — chạm một điểm trong khối chữ (offset UTF-16). Chỉ dùng ở chế độ
  /// đọc thường: chế độ chấm từ đã có nghĩa riêng cho cú chạm (F7) nên KHÔNG
  /// bị chiếm dụng.
  final ValueChanged<int>? onWordTap;
  final TipitakaWordDifficultyStore? wordStore;
  final bool fadeKnownWords;

  /// TPI-LEARN-002 F3 — karaoke: cụm từ đang phát (null = không tô).
  final TipitakaKaraoke? karaoke;
  final void Function(String word, String language)? onRateWord;
  final String language;

  /// F9 (#23) — dải token đang chọn để đánh giá cụm (null = không chọn).
  final (int, int)? phraseRange;
  final ValueChanged<int>? onPhraseLongPress;
  final ValueChanged<int>? onPhraseTap;
  final VoidCallback? onPhraseCancel;
  final VoidCallback? onPhraseConfirm;

  const _TextBlock({
    required this.label,
    required this.text,
    required this.fontSize,
    required this.color,
    this.italic = false,
    this.verse = false,
    this.tinted = false,
    this.onSelectionChanged,
    this.onWordTap,
    this.wordStore,
    this.fadeKnownWords = false,
    this.karaoke,
    required this.language,
    this.onRateWord,
    this.phraseRange,
    this.onPhraseLongPress,
    this.onPhraseTap,
    this.onPhraseCancel,
    this.onPhraseConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Word-difficulty study mode: replace the plain selectable paragraph with a
    // tappable, colour-coded word view. The default path is untouched.
    if (wordStore != null) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(verse ? 26 : 13, 10, 13, 11),
        decoration: BoxDecoration(
          color: tinted
              ? scheme.surfaceContainerHighest.withValues(alpha: .45)
              : null,
          border: Border(
            left: BorderSide(
              color: tinted ? scheme.secondary : scheme.primary,
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w800,
                    color: tinted ? scheme.secondary : scheme.primary,
                  ),
            ),
            const SizedBox(height: 6),
            _WordDifficultyPaliText(
              text: text,
              fontSize: fontSize,
              italic: italic,
              baseColor: color,
              wordStore: wordStore!,
              fadeKnownWords: fadeKnownWords,
              karaoke: karaoke,
              language: language,
              onRateWord: onRateWord,
              phraseRange: phraseRange,
              onPhraseLongPress: onPhraseLongPress,
              onPhraseTap: onPhraseTap,
              onPhraseCancel: onPhraseCancel,
              onPhraseConfirm: onPhraseConfirm,
            ),
          ],
        ),
      );
    }
    final activeKaraoke = karaoke;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(verse ? 26 : 13, 10, 13, 11),
      decoration: BoxDecoration(
        color: tinted
            ? scheme.surfaceContainerHighest.withValues(alpha: .45)
            : null,
        border: Border(
          left: BorderSide(
            color: tinted ? scheme.secondary : scheme.primary,
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                  color: tinted ? scheme.secondary : scheme.primary,
                ),
          ),
          const SizedBox(height: 6),
          // TPI-LEARN-002 F3 — karaoke thay SelectableText trong lúc phát
          // (mất selection tạm thời là đánh đổi có chủ đích, như study view).
          if (activeKaraoke != null && activeKaraoke.isActive)
            _KaraokeText(
              text: text,
              fontSize: fontSize,
              italic: italic,
              baseColor: color,
              karaoke: activeKaraoke,
            )
          else
            TipitakaSelectableText(
              text: text,
              onRangeSelected: onSelectionChanged,
              onWordTap: onWordTap,
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                height: 1.72,
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                fontFamily: tipitakaSerifFamily,
                fontFamilyFallback: tipitakaSerifFallback,
              ),
            ),
        ],
      ),
    );
  }
}

/// TPI-LEARN-002 F3 — khối chữ (bản dịch/EN, hoặc Pāli khi study view tắt)
/// tô theo cụm karaoke: cụm đã đọc sáng màu chủ đạo + đậm, chưa đọc để màu
/// gốc. Token lấy đúng từ chữ gốc nên không bao giờ lệch chính tả.
class _KaraokeText extends StatelessWidget {
  final String text;
  final double fontSize;
  final bool italic;
  final Color baseColor;
  final TipitakaKaraoke karaoke;

  const _KaraokeText({
    required this.text,
    required this.fontSize,
    required this.italic,
    required this.baseColor,
    required this.karaoke,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = karaokeTokens(text);
    final widgets = <Widget>[];
    for (var i = 0; i < tokens.length; i++) {
      final spoken = karaoke.isTokenSpoken(i);
      widgets.add(
        Text(
          tokens[i],
          style: TextStyle(
            color: spoken ? scheme.primary : baseColor,
            fontSize: fontSize,
            height: 1.72,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            fontWeight: spoken ? FontWeight.w800 : FontWeight.w500,
            backgroundColor:
                spoken ? scheme.primaryContainer.withValues(alpha: .85) : null,
            fontFamily: tipitakaSerifFamily,
            fontFamilyFallback: tipitakaSerifFallback,
          ),
        ),
      );
      if (i < tokens.length - 1) {
        widgets.add(Text(' ', style: TextStyle(color: baseColor)));
      }
    }
    return Wrap(spacing: 0, runSpacing: 2, children: widgets);
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  final String label;

  const _SettingsSectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            letterSpacing: .4,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.primary,
          ),
    );
  }
}

/// First-frame placeholder for the Tipiṭaka reader.
///
/// Shows the book's real title and the shape of a reading page instead of an
/// indeterminate spinner, so opening a book feels instant even when the first
/// SQLite page takes a moment on a large canon.
class _ReaderLoadingSkeleton extends StatelessWidget {
  final String title;
  final bool showBackButton;

  const _ReaderLoadingSkeleton({
    required this.title,
    required this.showBackButton,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final skeletonColor = scheme.onSurface.withValues(alpha: .08);
    final accentColor = scheme.onSurface.withValues(alpha: .05);

    Widget line(double widthFactor, double height) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: widthFactor,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: skeletonColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: showBackButton,
        title: Text(
          title.isEmpty ? 'Tipiṭaka' : title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(2),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth;
          final horizontal = available > 840
              ? ((available - 800) / 2).clamp(12.0, 480.0).toDouble()
              : 12.0;
          return ListView(
            padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 32),
            physics: const NeverScrollableScrollPhysics(),
            children: [
              line(.55, 22),
              const SizedBox(height: 10),
              line(.32, 12),
              const SizedBox(height: 22),
              for (var block = 0; block < 6; block++) ...[
                Container(
                  height: 10,
                  width: 34,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                line(1, 14),
                line(.96, 14),
                line(.7, 14),
                const SizedBox(height: 22),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// THƯ-52 — nguồn tra đã xác định trên máy cho một khối chữ.
///
/// `name` là thứ hiện cho người dùng thấy mình đang tra ở đâu (`DPD`,
/// tên bộ từ điển đã cài) — rỗng khi chưa có nguồn nào.
class _TipitakaLookupResolution {
  const _TipitakaLookupResolution({
    required this.kind,
    required this.name,
    this.dictionaries = 0,
  });

  final TipitakaLookupSource kind;
  final String name;

  /// Số bộ từ điển ĐÃ CÀI phù hợp ngôn ngữ (`0` khi không có/không tra được).
  final int dictionaries;
}

/// TPI-LEARN-002 F9 (#23) — vùng token đang chọn để đánh giá CỤM nhiều từ:
/// long-press đặt neo, chạm token khác đặt focus; `lo..hi` là dải token sẽ
/// gộp thành cụm (phrase-key qua `normalizeTipitakaWord`). Sống trong state
/// của reader nên sống qua rebuild từng khối.
class _PhraseSelection {
  const _PhraseSelection({
    required this.segmentId,
    required this.language,
    required this.anchor,
    required this.focus,
  });

  final int segmentId;
  final String language;
  final int anchor;
  final int focus;

  int get lo => anchor <= focus ? anchor : focus;
  int get hi => anchor <= focus ? focus : anchor;
}
