import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:pdfrx/pdfrx.dart' hide PdfAnnotation;
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/grammar/models/grammar_category.dart';
import '../../features/grammar/models/grammar_highlight_preset.dart';
import '../../features/grammar/models/grammar_highlight_settings.dart';
import '../../features/grammar/models/grammar_highlight_style.dart';
import '../../features/grammar/models/grammar_palette.dart';
import '../../features/grammar/services/grammar_preset_library_service.dart';
import '../../features/grammar/services/grammar_settings_service.dart';
import '../../features/ocr/ocr_service.dart';
import '../../features/tts/tts_service.dart';
import '../../features/translation/translation_service.dart';
import '../../models/color_mode.dart';
import '../../models/vocab_context.dart';
import '../../models/vocabulary_type.dart';
import '../../providers/vocabulary_bridge.dart';
import '../../screens/memory_mode/memory_provider.dart';
import '../../services/reader_display_settings.dart';
import 'models/pdf_annotation.dart';
import 'models/pdf_page_translation.dart';
import 'models/pdf_sentence_cue.dart';
import 'models/pdf_word_info.dart';
import 'services/pdf_annotation_storage.dart';
import 'services/pdf_annotation_sidecar.dart' show mergeSidecarAnnotations;
import 'services/pdf_file_identity.dart';
import 'services/pdf_page_ocr.dart';
import 'services/pdf_page_translate.dart';
import 'services/pdf_tts_language.dart';
import 'services/pdf_text_extractor.dart';
import 'services/pdf_text_layer_probe.dart';
import 'services/pdf_tts_machine.dart';
import 'services/pdf_reading_pages.dart';
import 'services/reader_follow_policy.dart';
import 'services/reader_speed.dart';
import '../../core/theme/app_colors.dart';

// `PdfTtsState` nay sống trong `services/pdf_tts_machine.dart` cùng máy trạng
// thái đọc to (I4U18-PDF-OCR-TTS-001 F3). Re-export để mọi widget đang
// `import '../pdf_reader_controller.dart'` không phải đổi import.
export 'services/pdf_tts_machine.dart'
    show PdfTtsState, PdfTtsCommand, PdfTtsMachine;
export 'services/pdf_text_layer_probe.dart' show PdfTextLayerKind;

enum PdfViewMode { pdfView, textMode }

/// Loại nguồn của vùng chữ đang chọn — quyết định cách tạo annotation sao cho
/// reopen đúng chỗ (quy tắc vàng #3).
enum PdfSelectionSource { none, viewer, textMode }

/// Mảnh chọn trên một trang cụ thể (offset trong `fullText` thô + rect PDF).
class PdfSelectionFragment {
  const PdfSelectionFragment({
    required this.pageIndex,
    required this.startOffset,
    required this.endOffset,
    required this.bounds,
  });

  final int pageIndex;
  final int startOffset;
  final int endOffset;

  /// Rect trong không gian trang PDF (gốc dưới-trái) — cùng hệ với
  /// `PdfWordInfo.bounds` và `PdfAnnotation.bounds`.
  final Rect bounds;
}

/// Những gì controller cần ở PdfViewer nhưng không được import pdfrx vào UI
/// tree của logic. Màn hình gán các callback này một lần khi build.
class PdfReaderViewerCommands {
  /// Cuộn tới trang (0-based).
  void Function(int pageIndex)? goToPage;

  /// Cuộn để nhìn thấy một rect trên trang (0-based).
  void Function(int pageIndex, Rect rect)? revealRect;
}

class PdfReaderController extends ChangeNotifier {
  final String pdfPath;
  bool _isDisposed = false;
  bool get isDisposed => _isDisposed;
  final PdfAnnotationStorage _storage = PdfAnnotationStorage();
  final PdfTextExtractor _extractor = PdfTextExtractor();
  final TtsService _tts = TtsService();

  static final Uuid _uuid = Uuid();

  // ─── Document ───────────────────────────────────────────
  PdfDocument? _document;
  PdfDocument? get document => _document;
  bool get isDocumentLoaded => _document != null;

  int _currentPage = 0;
  int get currentPage => _currentPage;
  int get totalPages => _document?.pages.length ?? 0;

  /// Tên file (basename, chấp nhận cả `\` của Windows) — dùng làm
  /// `VocabContext.fileName`/`sourceFile` để panel "từ đã lưu của file này"
  /// khớp được với annotation của mọi nền tảng.
  late final String fileName = pdfBaseName(pdfPath);

  /// Tên ngắn cho title/snackbar.
  String get displayTitle => pdfDisplayName(pdfPath);

  /// Định danh bền của file (xem PdfFileIdentity).
  PdfFileIdentity? _identity;
  PdfFileIdentity? get identity => _identity;

  final Completer<void> _storageReady = Completer<void>();

  /// Hoàn tất khi đã đọc xong annotation + trang đọc cuối (để PdfViewer không
  /// nhảy trang trước khi biết nơi cần trở lại).
  Future<void> get storageReady => _storageReady.future;

  /// Trang mà phiên đọc trước để lại (0 nếu chưa có dữ liệu).
  int get restoredPageIndex => _restoredPageIndex;
  int _restoredPageIndex = 0;

  /// Có true nếu dữ liệu đọc vừa được dời từ khoá cũ sang khoá mới.
  bool get didMigrateStorage => _didMigrateStorage;
  bool _didMigrateStorage = false;

  // ─── View Mode ───────────────────────────────────────────
  PdfViewMode _viewMode = PdfViewMode.pdfView;
  PdfViewMode get viewMode => _viewMode;

  // ─── Color Mode ─────────────────────────────────────────
  ColorMode _colorMode = ColorMode.none;
  GrammarHighlightSettings _grammarSettings = GrammarHighlightSettings.defaults();
  List<GrammarHighlightPreset> _availableGrammarPresets =
      GrammarHighlightPresets.defaults();
  ColorMode get colorMode => _colorMode;
  GrammarHighlightSettings get grammarSettings => _grammarSettings;
  List<GrammarHighlightPreset> get availableGrammarPresets =>
      List.unmodifiable(_availableGrammarPresets);
  GrammarPalette get activeGrammarPalette =>
      GrammarPalettes.byId(_grammarSettings.paletteId);
  GrammarHighlightPreset get activeGrammarPreset =>
      _findGrammarPresetById(_grammarSettings.activePresetId);

  // ─── Words overlay ───────────────────────────────────────
  /// Cache: pageIndex → words với positions
  final Map<int, List<PdfWordInfo>> _pageWords = {};
  final Map<int, Future<List<PdfWordInfo>>> _wordLoads = {};
  final Map<int, int> _wordLoadGenerations = {};
  final Set<int> _loadingWordPages = {};
  bool get isLoadingWords => _loadingWordPages.isNotEmpty;

  bool hasWordDataForPage(int pageIndex) => _pageWords.containsKey(pageIndex);

  List<PdfWordInfo> getWordsForPage(int pageIndex) =>
      _pageWords[pageIndex] ?? const [];

  // ─── Recall markers (READ-630-03) ────────────────────────
  /// Marker bao quanh từ đã lưu (green/amber/red). MẶC ĐỊNH TẮT —
  /// chỉ hiện khi người dùng bật (đọc sạch khi không cần).
  bool _showRecallMarkers = ReaderDisplaySettings().showRecallMarkers;
  bool get showRecallMarkers => _showRecallMarkers;

  PdfReaderController({required this.pdfPath}) {
    _ttsSpeed = readerSpeed(_tts.speed);
    _tts.addListener(_onTtsSettingsChanged);
    _init();
    ReaderDisplaySettings().addListener(_onDisplaySettingsChanged);
  }

  void _onDisplaySettingsChanged() {
    final next = ReaderDisplaySettings().showRecallMarkers;
    if (next == _showRecallMarkers) return;
    _showRecallMarkers = next;
    // Recall marker đọc `analyzed`, nên bật/tắt nó phải làm mới phân tích của
    // những trang đang thấy (cache key trong extractor đã tính tới việc này).
    _reloadVisiblePages();
    notifyListeners();
  }

  void toggleRecallMarkers() {
    ReaderDisplaySettings().setShowRecallMarkers(!_showRecallMarkers);
  }

  // ─── TTS ────────────────────────────────────────────────
  /// Trọng tài Play/Pause/Stop/Next: số phiên + guard double-tap
  /// (xem `services/pdf_tts_machine.dart` — F3).
  final ReaderFollowPolicy followPolicy = ReaderFollowPolicy();
  void toggleKaraoke() {
    followPolicy.karaoke = !followPolicy.karaoke;
    notifyListeners();
  }
  void toggleFollow() {
    followPolicy.autoScroll = !followPolicy.autoScroll;
    notifyListeners();
  }

  final PdfTtsMachine _ttsMachine = PdfTtsMachine();
  PdfTtsState get ttsState => _ttsMachine.state;
  String? _currentSpeakingWord;
  String? get currentSpeakingWord => _currentSpeakingWord;

  /// Cue đang được đọc — overlay tô theo TỪNG DÒNG nên câu dài 3 dòng nhìn
  /// vẫn "sạch".
  List<PdfSentenceCue> _readingCues = const [];
  int _readingCueIndex = -1;
  int _readingPageIndex = 0;
  bool _ttsAutoAdvance = true;

  /// Phiên đọc gần nhất chết vì nạp chữ thất bại (quá hạn/lỗi `loadText`,
  /// xem `PdfSentenceLoadException`) — KHÁC trang rỗng thật. Thanh đọc hiện
  /// lỗi này thay vì im lặng bỏ trang (PDF-SPEECH-AUDIT-001); trang lỗi
  /// không bị cache rỗng nên bấm Phát lần nữa là nạp lại thật. Xoá khi mở
  /// phiên mới, khi dừng hẳn, và khi nạp được câu đầu của một phiên.
  bool _ttsLoadFailed = false;
  bool get ttsLoadFailed => _ttsLoadFailed;

  /// `true` khi lần đọc gần nhất dừng vì trang không có lớp chữ (PDF scan).
  bool get pageHasNoTextLayer => _pageHasNoTextLayer;
  bool _pageHasNoTextLayer = false;

  /// Kết luận lớp chữ của CẢ tài liệu (F2) — `unknown` cho tới khi dò xong.
  PdfTextLayerKind _textLayerKind = PdfTextLayerKind.unknown;
  PdfTextLayerKind get textLayerKind => _textLayerKind;

  /// True khi tài liệu gần như chắc chắn là bản scan (mọi trang mẫu trống chữ).
  bool get isScannedDocument => _textLayerKind == PdfTextLayerKind.scanned;

  /// True khi đã dò và thấy CÓ lớp chữ → không mời OCR vô cớ.
  bool get hasTextLayer => _textLayerKind == PdfTextLayerKind.textLayer;

  List<PdfSentenceCue> get readingCues => _readingCues;
  int get readingCueIndex => _readingCueIndex;
  bool get isReadingActive => _ttsMachine.isActive;

  /// Đang phát thật (tạm dừng ⇒ false).
  bool get isReadingPlaying => _ttsMachine.isPlaying;
  bool get ttsAutoAdvance => _ttsAutoAdvance;
  int get totalCues => _readingCues.length;
  bool get hasReadingContent => _readingCues.isNotEmpty;

  PdfSentenceCue? get currentCue {
    if (_readingCueIndex < 0 || _readingCueIndex >= _readingCues.length) {
      return null;
    }
    return _readingCues[_readingCueIndex];
  }

  /// Rect đang được đọc cho overlay (null khi không đọc).
  List<Rect> get ttsCueRects => followPolicy.karaoke && isReadingActive
      ? currentCue?.lineRects ?? const [] : const [];
  int? get ttsCuePageIndex => _ttsMachine.isActive ? _readingPageIndex : null;

  /// "câu 3/12 · trang 5" cho thanh TTS.
  /// '0.9x · EN' cho nhãn phụ ở thanh TTS.
  String get ttsSpeedLabel =>
      '${readerSpeedLabel(_ttsSpeed)} · ${_ttsLanguage.split('-').first.toUpperCase()}';

  String get readingProgressLabel {
    if (_readingCues.isEmpty) return '';
    final n = (_readingCueIndex + 1).clamp(1, _readingCues.length);
    return '$n/${_readingCues.length}';
  }

  void setTtsAutoAdvance(bool value) {
    if (_ttsAutoAdvance == value) return;
    _ttsAutoAdvance = value;
    notifyListeners();
  }

  /// Cho phép controller điều khiển PdfViewer (lật trang khi đọc, cua tới vùng).
  final PdfReaderViewerCommands viewerCommands = PdfReaderViewerCommands();

  String? _focusWordCue;
  String? get focusWordCue => _focusWordCue;
  Rect? _focusRectCue;
  Rect? get focusRectCue => _focusRectCue;
  int? _focusPageIndexCue;
  int? get focusPageIndexCue => _focusPageIndexCue;
  int? _focusTextStartOffsetCue;
  int? get focusTextStartOffsetCue => _focusTextStartOffsetCue;
  int? _focusTextEndOffsetCue;
  int? get focusTextEndOffsetCue => _focusTextEndOffsetCue;
  int _focusCueVersion = 0;
  int get focusCueVersion => _focusCueVersion;

  String _ttsLanguage = 'auto';
  String get ttsLanguage => _ttsLanguage;

  /// Bản dịch từng câu cho chế độ song ngữ chưa được nối trong reader, nên
  /// không mời người dùng chọn nó (xem docs/pdf_reader_readera_upgrade.md P0-4).
  ///
  /// AUDIT v1.30.1 (mục 1): giá trị vẫn là `false` — nhưng nay KHÔNG còn là
  /// lý do duy nhất để bảng chỉ có 2 ngôn ngữ. Danh sách ngôn ngữ đọc lấy từ
  /// `AppLanguageCatalog` (26 ngôn ngữ + «Tự động») — xem
  /// `services/pdf_tts_language.dart` và `_TtsLanguageSelector`.
  bool get isBilingualTtsAvailable => false;

  double _ttsSpeed = 0.9;
  double get ttsSpeed => _ttsSpeed;

  // ─── Annotations ────────────────────────────────────────
  List<PdfAnnotation> _annotations = [];
  List<PdfAnnotation> get annotations => List.unmodifiable(_annotations);
  List<PdfAnnotation> annotationsForPage(int pageIndex) =>
      _annotations.where((a) => a.pageIndex == pageIndex).toList();
  bool hasBookmarkOnPage(int pageIndex) => _annotations.any(
        (a) => a.pageIndex == pageIndex && a.type == AnnotationType.bookmark,
      );

  // ─── Selected Text ───────────────────────────────────────
  String? _selectedText;
  String? get selectedText => _selectedText;
  Rect? _selectionRect;
  Rect? get selectionRect => _selectionRect;
  List<PdfSelectionFragment> _selectionFragments = const [];
  List<PdfSelectionFragment> get selectionFragments => _selectionFragments;
  PdfSelectionSource _selectionSource = PdfSelectionSource.none;
  PdfSelectionSource get selectionSource => _selectionSource;
  bool get hasSelection => (_selectedText?.trim().isNotEmpty ?? false);

  /// Số trang mà vùng chọn phủ tới (để hiện "3 trang" trong selection bar).
  int get selectionPageCount =>
      _selectionFragments.map((f) => f.pageIndex).toSet().length;

  // ─── Loading ─────────────────────────────────────────────
  bool _isLoading = true;
  bool get isLoading => _isLoading;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // ─── Text Mode ───────────────────────────────────────────
  String _extractedFullText = '';
  String get extractedFullText => _extractedFullText;
  bool _isExtractingText = false;
  bool get isExtractingText => _isExtractingText;

  /// 0..1 — cho phép Text Mode hiện "trang 40/312" thay vì spinner vô hồn.
  double _extractProgress = 0;
  double get extractProgress => _extractProgress;
  String _extractProgressLabel = '';
  String get extractProgressLabel => _extractProgressLabel;

  // ─── Init ────────────────────────────────────────────────
  GrammarHighlightPreset _findGrammarPresetById(String? presetId) {
    for (final preset in _availableGrammarPresets) {
      if (preset.id == presetId) return preset;
    }
    return GrammarHighlightPresets.byId(presetId);
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(kPdfTtsLocalePrefKey);
      if (saved != null && saved.trim().isNotEmpty) {
        // AUDIT v1.30.1 (mục 1): trước đây chỉ nhận đúng 'en-US'/'vi-VN' nên
        // mọi lựa chọn khác bị nuốt khi mở lại file. Nay nhận mọi mã trong
        // catalog ngôn ngữ dùng chung (26 ngôn ngữ) + 'auto'.
        _ttsLanguage = normalizePdfTtsLanguage(saved);
      }
    } catch (e) {
      debugPrint('PDF TTS locale: $e');
    }
    try {
      await _storage.initialize();
      final identity = await PdfFileIdentity.resolve(pdfPath);
      _identity = identity;
      final bundle = await _storage.load(identity);
      _annotations = bundle.annotations;
      _restoredPageIndex = bundle.lastPageIndex;
      _didMigrateStorage = bundle.migrated;
      _currentPage = _restoredPageIndex;
    } catch (e) {
      debugPrint('PdfReaderController: storage init error: $e');
    }
    try {
      _availableGrammarPresets =
          await GrammarPresetLibraryService.loadAllPresets();
      _grammarSettings = await GrammarSettingsService.load();
    } catch (e) {
      debugPrint('PdfReaderController: grammar settings load error: $e');
    }
    if (!_storageReady.isCompleted) _storageReady.complete();
    notifyListeners();
  }

  /// Gọi từ PdfViewer khi document load xong. Đây là `Future` để màn hình chờ
  /// `_storageReady` trước khi quyết định nhảy trang — tránh cuộc đua
  /// "viewer vẽ trang 1 trong khi dữ liệu cũ nói phải về trang 87".
  Future<void> onDocumentLoaded(PdfDocument doc) async {
    _document = doc;
    _isLoading = false;
    _errorMessage = null;
    _textLayerKind = PdfTextLayerKind.unknown;
    notifyListeners();

    await _storageReady.future;
    _clampRestoredPage();
    unawaited(_loadWordsForPage(_currentPage));
    unawaited(_probeTextLayer());
  }

  /// F2 — dò xem tài liệu có lớp chữ hay là bản scan.
  ///
  /// Chạy nền, lấy mẫu vài trang (xem `services/pdf_text_layer_probe.dart`).
  /// KHÔNG chặn mở file, KHÔNG đụng identity/geometry (ADR-0003/0004): chỉ
  /// đọc text của vài trang qua đúng extractor đang dùng.
  Future<void> _probeTextLayer() async {
    final doc = _document;
    if (doc == null) return;
    final pages = pdfTextLayerProbePages(
      doc.pages.length,
      startPage: _currentPage,
    );
    if (pages.isEmpty) return;
    final samples = <String>[];
    for (final index in pages) {
      if (_document != doc) return; // đã đổi tài liệu giữa chừng
      try {
        samples.add(await _extractor.extractPageText(doc.pages[index], index));
      } catch (e) {
        debugPrint('PdfReaderController: probe page $index error: $e');
      }
    }
    if (_document != doc) return;
    final kind = classifyPdfTextLayer(samples);
    if (kind == _textLayerKind) return;
    _textLayerKind = kind;
    notifyListeners();
  }

  /// Trang [pageIndex] có chữ trích được không (dùng để quyết định CÓ mời
  /// OCR hay không — F2: "không bật OCR khi không cần").
  Future<bool> pageHasExtractableText(int pageIndex) async {
    final doc = _document;
    if (doc == null) return false;
    if (pageIndex < 0 || pageIndex >= doc.pages.length) return false;
    try {
      final text = await _extractor.extractPageText(doc.pages[pageIndex], pageIndex);
      return pdfTextLayerCharCount(text) >= kPdfTextLayerMinChars;
    } catch (e) {
      debugPrint('PdfReaderController: pageHasExtractableText error: $e');
      return false;
    }
  }

  void _clampRestoredPage() {
    final doc = _document;
    if (doc == null) return;
    if (_restoredPageIndex > 0 && _restoredPageIndex < doc.pages.length) {
      _currentPage = _restoredPageIndex;
    } else {
      _currentPage = 0;
    }
  }

  /// Trang cần viewer nhảy tới ngay khi mở (null = ở nguyên trang 0).
  int? get initialPageToRestore {
    final doc = _document;
    if (_restoredPageIndex <= 0) return null;
    if (doc != null && _restoredPageIndex >= doc.pages.length) return null;
    return _restoredPageIndex;
  }

  void onDocumentError(Object error) {
    _isLoading = false;
    _errorMessage = error.toString();
    notifyListeners();
  }

  // ─── Navigation ──────────────────────────────────────────
  void onPageChanged(int pageIndex) {
    if (pageIndex == _currentPage) return;
    _currentPage = pageIndex;
    // Cùng một phiên vẫn có thể khiến viewer rebuild (rotation, host layout,
    // hot restart trên debug). Giữ `_restoredPageIndex` bám trang hiện tại để
    // mọi lần mount lại trong session đều trở đúng chỗ mới nhất, không quay về
    // snapshot lúc mở màn hình.
    _restoredPageIndex = pageIndex;
    final identity = _identity;
    if (identity != null) {
      unawaited(_storage.persistLastPage(identity, pageIndex));
    }
    notifyListeners();

    unawaited(_loadWordsForPage(pageIndex));
    if (pageIndex + 1 < totalPages) {
      unawaited(_loadWordsForPage(pageIndex + 1));
    }

    // Panel "Dịch màn hình" đang mở → theo kịp trang mới. Trang đã cache thì
    // hiển thị ngay; trang mới thì dịch lại (TranslationCache ăn phần lớn).
    if (_pageTranslatePanelVisible) {
      unawaited(translateCurrentPage());
    }
  }

  /// Điều khiển bằng nút ngoài (TTS bar, phím tắt).
  void goToPage(int pageIndex) {
    if (pageIndex < 0 || pageIndex >= totalPages) return;
    viewerCommands.goToPage?.call(pageIndex);
    onPageChanged(pageIndex);
  }

  void nextPage() => goToPage(_currentPage + 1);
  void previousPage() => goToPage(_currentPage - 1);

  void _clearFocusCueData() {
    _focusWordCue = null;
    _focusRectCue = null;
    _focusPageIndexCue = null;
    _focusTextStartOffsetCue = null;
    _focusTextEndOffsetCue = null;
  }

  void showFocusCueForWord(String word,
      {Duration duration = const Duration(seconds: 3)}) {
    final normalized = word.trim().toLowerCase();
    if (normalized.isEmpty) return;
    _clearFocusCueData();
    _focusWordCue = normalized;
    _focusCueVersion++;
    notifyListeners();

    final version = _focusCueVersion;
    Future.delayed(duration, () {
      if (_focusCueVersion != version) return;
      _clearFocusCueData();
      notifyListeners();
    });
  }

  void showFocusCueForContext(
    VocabContext context, {
    String? fallbackWord,
    Duration duration = const Duration(seconds: 4),
  }) {
    _clearFocusCueData();
    final anchor =
        (context.anchorText ?? fallbackWord ?? '').trim().toLowerCase();
    _focusWordCue = anchor.isEmpty ? null : anchor;
    _focusRectCue = context.rectHint;
    _focusPageIndexCue = context.pageIndexHint;
    _focusTextStartOffsetCue = context.textStartOffset;
    _focusTextEndOffsetCue = context.textEndOffset;
    _focusCueVersion++;
    notifyListeners();

    final version = _focusCueVersion;
    Future.delayed(duration, () {
      if (_focusCueVersion != version) return;
      _clearFocusCueData();
      notifyListeners();
    });
  }

  void revealAnnotation(PdfAnnotation annotation) {
    goToPage(annotation.pageIndex);
    if (annotation.hasValidBounds) {
      viewerCommands.revealRect?.call(annotation.pageIndex, annotation.bounds);
    }
  }

  /// Đưa người đọc về đúng chỗ một annotation/word đã lưu.
  void revealContext(VocabContext context) {
    final page = context.pageIndexHint;
    final rect = context.rectHint;
    if (page == null) return;
    goToPage(page);
    if (rect != null && rect != Rect.zero) {
      viewerCommands.revealRect?.call(page, rect);
    }
  }

  // ─── Color Mode ──────────────────────────────────────────
  Future<void> _saveGrammarSettings() async {
    try {
      await GrammarSettingsService.save(_grammarSettings);
    } catch (e) {
      debugPrint('PdfReaderController: grammar settings save error: $e');
    }
  }

  Future<void> refreshGrammarPresetLibrary() async {
    _availableGrammarPresets =
        await GrammarPresetLibraryService.loadAllPresets();
    notifyListeners();
  }

  Future<void> setGrammarSettings(GrammarHighlightSettings settings) async {
    _grammarSettings = settings;
    refreshVocabularySignals();
    await _saveGrammarSettings();
  }

  Future<void> setGrammarHighlightEnabled(bool enabled) {
    return setGrammarSettings(_grammarSettings.copyWith(enabled: enabled));
  }

  Future<void> applyGrammarPreset(String presetId) {
    final preset = _findGrammarPresetById(presetId);
    return setGrammarSettings(_grammarSettings.applyPreset(preset));
  }

  Future<void> restorePreviousGrammarPreset() {
    final preset =
        _findGrammarPresetById(_grammarSettings.lastNonCustomPresetId);
    return setGrammarSettings(_grammarSettings.applyPreset(preset));
  }

  Future<GrammarHighlightPreset> saveCurrentGrammarPreset({
    required String name,
    String description = '',
  }) async {
    final saved = await GrammarPresetLibraryService.savePreset(
      name: name,
      description: description,
      settings: _grammarSettings,
    );
    _availableGrammarPresets =
        await GrammarPresetLibraryService.loadAllPresets();
    notifyListeners();
    await setGrammarSettings(_grammarSettings.applyPreset(saved));
    return saved;
  }

  Future<void> setGrammarAdvancedControls(bool value) {
    return setGrammarSettings(
      _grammarSettings.copyWith(showAdvancedControls: value),
    );
  }

  Future<void> setGrammarPalette(String paletteId) {
    return setGrammarSettings(_grammarSettings.copyWith(paletteId: paletteId));
  }

  Future<void> setGrammarHighlightStyle(GrammarHighlightStyle style) {
    return setGrammarSettings(
        _grammarSettings.copyWith(highlightStyle: style));
  }

  Future<void> toggleGrammarCategory(GrammarCategory category) {
    final next = Set<GrammarCategory>.from(_grammarSettings.visibleCategories);
    if (next.contains(category)) {
      next.remove(category);
    } else {
      next.add(category);
    }
    return setGrammarSettings(_grammarSettings.copyWith(
      activePresetId: 'custom',
      visibleCategories: next,
    ));
  }

  Future<void> showAllGrammarCategories() {
    return setGrammarSettings(_grammarSettings.copyWith(
      activePresetId: 'custom',
      visibleCategories: Set<GrammarCategory>.from(GrammarCategory.values),
    ));
  }

  Future<void> setGrammarLegendVisible(bool visible) {
    return setGrammarSettings(_grammarSettings.copyWith(showLegend: visible));
  }

  void setColorMode(ColorMode mode) {
    if (_colorMode == mode) return;
    _colorMode = mode;
    // Cache đã mang key theo colorMode → chỉ cần nạp lại trang đang thấy.
    _reloadVisiblePages();
  }

  void cycleColorMode() => setColorMode(_colorMode.next);

  void _reloadVisiblePages() {
    final pages = <int>{
      _currentPage,
      if (_currentPage + 1 < totalPages) _currentPage + 1,
    };
    _extractor.invalidatePages(pages);
    for (final p in pages) {
      _pageWords.remove(p);
      _wordLoadGenerations[p] = (_wordLoadGenerations[p] ?? 0) + 1;
      _wordLoads.remove(p);
    }
    for (final p in pages) {
      unawaited(ensureWordsForPage(p));
    }
    notifyListeners();
  }

  // ─── Word Loading ────────────────────────────────────────
  Future<void> _loadWordsForPage(int pageIndex) async {
    await ensureWordsForPage(pageIndex);
  }

  /// Loads the page's positioned words on demand and coalesces concurrent taps
  /// with page-change/color-mode extraction. Tap handling uses this to avoid
  /// treating a word as empty while its overlay data is still being prepared.
  Future<List<PdfWordInfo>> ensureWordsForPage(int pageIndex) async {
    if (_isDisposed) return const <PdfWordInfo>[];
    final cached = _pageWords[pageIndex];
    if (cached != null) return cached;
    final pending = _wordLoads[pageIndex];
    if (pending != null) return pending;

    final doc = _document;
    if (doc == null || pageIndex < 0 || pageIndex >= doc.pages.length) {
      return const <PdfWordInfo>[];
    }
    final generation = _wordLoadGenerations[pageIndex] ?? 0;
    final mode = _colorMode;
    final needsAnalysis = mode != ColorMode.none || _showRecallMarkers;
    _loadingWordPages.add(pageIndex);
    notifyListeners();

    late final Future<List<PdfWordInfo>> load;
    load = () async {
      try {
        final words = await _extractor.extractWordsWithPositions(
          doc.pages[pageIndex],
          pageIndex,
          mode,
          needsAnalysis: needsAnalysis,
        );
        if (!_isDisposed && identical(_document, doc) &&
            (_wordLoadGenerations[pageIndex] ?? 0) == generation) {
          _pageWords[pageIndex] = words;
        }
        return words;
      } catch (e) {
        debugPrint('PdfReaderController: _loadWordsForPage error: $e');
        return const <PdfWordInfo>[];
      } finally {
        if (identical(_wordLoads[pageIndex], load)) {
          _wordLoads.remove(pageIndex);
          _loadingWordPages.remove(pageIndex);
          if (!_isDisposed) notifyListeners();
        }
      }
    }();
    _wordLoads[pageIndex] = load;
    return load;
  }

  // ─── View Mode ───────────────────────────────────────────
  Future<void> switchToTextMode() async {
    if (_document == null) return;
    _viewMode = PdfViewMode.textMode;
    // Panel "Dịch màn hình" chỉ có nghĩa ở chế độ xem trang; để panel "mở vô
    // hình" trong Text Mode thì onPageChanged còn tự dịch ngầm hao pin.
    if (_pageTranslatePanelVisible) {
      _pageTranslateRunId++;
      _isTranslatingPage = false;
      _pageTranslatePanelVisible = false;
    }
    notifyListeners();

    if (!_isExtractingText) {
      _isExtractingText = true;
      _extractProgress = 0;
      _extractProgressLabel = '';
      _extractor.clearEmptyTextCache();
      notifyListeners();
      try {
        var extracted = await _extractor.extractFullText(
          _document!,
          onProgress: (i, total) {
            _extractProgress = total == 0 ? 1 : (i + 1) / total;
            _extractProgressLabel = '${i + 1}';
            notifyListeners();
          },
        );
        // PSRC-208: nếu tài liệu gắn với viewer bị giải phóng tạm thời khiến
        // trích xuất rỗng hoặc hụt trang, mở trực tiếp từ pdfPath để lấy đủ mọi trang.
        if (extracted.trim().isEmpty && pdfPath.isNotEmpty) {
          PdfDocument? fallbackDoc;
          try {
            fallbackDoc = await PdfDocument.openFile(pdfPath);
            extracted = await _extractor.extractFullText(
              fallbackDoc,
              onProgress: (i, total) {
                _extractProgress = total == 0 ? 1 : (i + 1) / total;
                _extractProgressLabel = '${i + 1}';
                notifyListeners();
              },
            );
          } catch (e) {
            debugPrint('PdfReaderController.switchToTextMode fallback open error: $e');
          } finally {
            await fallbackDoc?.dispose();
          }
        }
        _extractedFullText = extracted;
      } finally {
        _isExtractingText = false;
        notifyListeners();
      }
    }
  }

  /// Đọc lớp chữ có sẵn của 1 trang (kèm fallback mở file nếu handle viewer cũ).
  Future<String> extractPageTextByIndex(
    int pageIndex, {
    PdfDocument? fallbackDocument,
  }) async {
    final activeDoc = _document;
    if (activeDoc != null &&
        pageIndex >= 0 &&
        pageIndex < activeDoc.pages.length) {
      final text = await _extractor.extractPageText(
        activeDoc.pages[pageIndex],
        pageIndex,
      );
      if (text.trim().isNotEmpty) return text;
    }
    if (fallbackDocument != null &&
        pageIndex >= 0 &&
        pageIndex < fallbackDocument.pages.length) {
      return _extractor.extractPageText(
        fallbackDocument.pages[pageIndex],
        pageIndex,
      );
    }
    return '';
  }

  /// Cập nhật nội dung Chế độ văn bản (TT) ngay sau khi quét OCR nhiều trang.
  void applyMergedOcrText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _extractedFullText = trimmed;
    notifyListeners();
  }

  void switchToPdfMode() {
    _viewMode = PdfViewMode.pdfView;
    notifyListeners();
  }

  // ─── TTS: đọc theo trang, highlight theo câu ────────────
  //
  // F3 (I4U18-PDF-OCR-TTS-001): mọi tác dụng phụ đều mang theo SỐ PHIÊN của
  // `_ttsMachine`. Phiên cũ không được đổi trạng thái, không được đẩy chỉ số
  // câu, không được phát tiếp — đó là gốc của cả ba lỗi "Pause không dừng
  // âm", "Stop xong vẫn phát", "Next lướt nhiều dòng".

  /// Nút Play/Pause/Stop chính trên thanh đọc.
  Future<void> speakCurrentPage() async {
    switch (_ttsMachine.onPlayPressed()) {
      case PdfTtsCommand.start:
        await startReading(fromPage: _currentPage);
      case PdfTtsCommand.pause:
        await pauseReading();
      case PdfTtsCommand.resume:
        await resumeReading();
      case PdfTtsCommand.stop:
        await stopReading();
      case PdfTtsCommand.restartAtCue:
      case PdfTtsCommand.none:
        break;
    }
  }

  Future<void> startReading({int? fromPage, int? fromCue}) async {
    final doc = _document;
    if (doc == null) return;
    // Guard double-tap/reentrant: hai lần bấm sát nhau không được mở hai phiên.
    if (!_ttsMachine.beginTransition()) return;
    var session = 0;
    var startPage = 0;
    try {
      startPage = (fromPage ?? _currentPage).clamp(0, doc.pages.length - 1);
      session = _ttsMachine.beginSession();
      _readingPageIndex = startPage;
      _readingCues = const [];
      _readingCueIndex = -1;
      _currentSpeakingWord = null;
      _ttsLoadFailed = false;
      notifyListeners();
    } finally {
      // Cửa sổ "bận" chỉ bao phần dựng phiên; vòng đọc sau đó chạy dài và
      // vẫn phải bấm Pause/Stop được.
      _ttsMachine.endTransition();
    }
    await _runReadingLoop(doc, session, startPage, fromCue ?? 0);
  }

  Future<void> _runReadingLoop(
    PdfDocument doc,
    int session,
    int startPage,
    int firstCue,
  ) async {
    try {
      var pageIndex = startPage;
      var cueIndex = firstCue;

      while (_ttsMachine.isCurrent(session) && pageIndex < doc.pages.length) {
        _pageHasNoTextLayer = false;
        final next = await nextPdfReadingPage<PdfSentenceCue>(
          from: pageIndex,
          pageCount: doc.pages.length,
          load: (page) => _extractor.extractSentences(doc.pages[page], page),
          isCurrent: () => _ttsMachine.isCurrent(session),
          skipEmpty: _ttsAutoAdvance,
          onEmpty: () => _pageHasNoTextLayer = true,
        );
        if (next == null || !_ttsMachine.isCurrent(session)) break;
        if (next.page != pageIndex) cueIndex = 0;
        pageIndex = next.page;
        final cues = next.cues;
        _readingCues = cues;
        _readingPageIndex = pageIndex;

        if (cueIndex >= cues.length) {
          cueIndex = 0;
          pageIndex += 1;
          continue;
        }

        // Nạp được chữ rồi: lỗi nạp của lần trước (nếu có) không còn đúng.
        _ttsLoadFailed = false;
        _ttsMachine.markPlaying(session);
        notifyListeners();

        // `speakLines` không có tham số "bắt đầu từ dòng n" -> cắt danh sách,
        // và giữ `cueOffset` để chỉ số báo ra UI vẫn là chỉ số của CẢ TRANG
        // (overlay tô sáng theo `_readingCueIndex`).
        final allTexts = cues.map((c) => c.speakText).toList(growable: false);
        final cueOffset = (cueIndex > 0 && cueIndex < allTexts.length)
            ? cueIndex
            : 0;
        final texts = cueOffset == 0 ? allTexts : allTexts.sublist(cueOffset);
        await _tts.speakLines(
          texts,
          reader: TtsReader.pdf,
          language: _ttsLanguage,
          pauseBetween: const Duration(milliseconds: 140),
          onLineChanged: (i) {
            // Callback của phiên đã chết = nguồn gốc "lướt nhiều dòng".
            if (!_ttsMachine.isCurrent(session)) return;
            final index = cueOffset + i;
            if (index < 0 || index >= cues.length) return;
            debugPrint('PdfReader: page ${pageIndex + 1}/${doc.pages.length}, cue ${index + 1}/${cues.length}');
            _readingCueIndex = index;
            _currentSpeakingWord = _firstWordOf(cues[index].speakText);
            _maybeJumpToCue(cues[index]);
            notifyListeners();
          },
        );
        if (!_ttsMachine.isCurrent(session)) return;
        if (_tts.error != null) break;
        _readingCueIndex = cues.length - 1;
        notifyListeners();

        // Auto-advance trang (đặc trưng reader chuyên nghiệp: nghe liên tục).
        if (_ttsAutoAdvance && pageIndex + 1 < doc.pages.length) {
          pageIndex += 1;
          cueIndex = 0;
          continue;
        }
        break;
      }
    } catch (e) {
      debugPrint('PdfReaderController: TTS error: $e');
      // Nạp chữ thất bại (quá hạn/lỗi loadText) ≠ trang rỗng: đánh dấu để
      // thanh đọc hiện lỗi và người dùng bấm Phát thử lại (PDF-SPEECH-AUDIT-001).
      // Chỉ khi phiên này còn là phiên hiện tại — lỗi của phiên đã bị Stop/
      // thay thế (kể cả loadText về muộn rồi ném lỗi sau khi người dùng đã
      // dừng) phải im lặng, không được hiện lên đè phiên mới. Khối finally
      // ngay dưới sẽ hạ phiên hiện tại về idle như trước.
      if (e is PdfSentenceLoadException && _ttsMachine.isCurrent(session)) {
        _ttsLoadFailed = true;
      }
    } finally {
      // CHỈ phiên hiện tại mới được hạ trạng thái. Trước đây khối này của
      // phiên cũ chạy sau khi phiên mới đã bắt đầu và tắt luôn phiên mới.
      if (_ttsMachine.isCurrent(session)) {
        _ttsMachine.markFinished(session);
        _currentSpeakingWord = null;
        notifyListeners();
      }
    }
  }

  /// Tạm dừng — phải dừng ÂM ĐANG PHÁT, không chỉ đổi nhãn nút.
  Future<void> pauseReading() async {
    if (!_ttsMachine.isPlaying) return;
    if (!_ttsMachine.beginTransition()) return;
    final session = _ttsMachine.session;
    try {
      await _tts.pause();
      _ttsMachine.markPaused(session);
      notifyListeners();
    } finally {
      _ttsMachine.endTransition();
    }
  }

  Future<void> resumeReading() async {
    if (!_ttsMachine.isPaused) return;
    if (_rateChangedWhilePaused) {
      _rateChangedWhilePaused = false;
      await _restartAtCurrentRate();
      return;
    }
    if (!_ttsMachine.beginTransition()) return;
    final session = _ttsMachine.session;
    try {
      await _tts.resume();
      _ttsMachine.markResumed(session);
      notifyListeners();
    } finally {
      _ttsMachine.endTransition();
    }
  }

  /// Dừng hẳn. Đổi số phiên NGAY (trước cả khi await) để mọi callback đang
  /// bay không còn quyền phát tiếp.
  Future<void> stopReading() async {
    _ttsMachine.markStopped();
    _currentSpeakingWord = null;
    _readingCueIndex = -1;
    _ttsLoadFailed = false;
    notifyListeners();
    await _tts.stop();
    notifyListeners();
  }

  /// Lùi/tới một câu. Đang dừng thì giữ nguyên trạng thái dừng.
  ///
  /// Đang phát: dừng phiên cũ rồi mở phiên mới ĐÚNG tại câu mục tiêu — một
  /// câu, không lướt. `delta` lớn hơn 1 câu là do người dùng bấm nhiều lần,
  /// không phải do callback cũ đẩy.
  Future<void> stepSentence(int delta) async {
    if (_readingCues.isEmpty) return;
    if (!_ttsMachine.beginTransition()) return;
    var target = -1;
    PdfSentenceCue? cue;
    var restart = false;
    try {
      target = (_readingCueIndex + delta).clamp(0, _readingCues.length - 1);
      if (target == _readingCueIndex && _ttsMachine.isPlaying) return;
      restart = _ttsMachine.onStepPressed() == PdfTtsCommand.restartAtCue;
      cue = _readingCues[target];
      _readingCueIndex = target;
      _currentSpeakingWord = _firstWordOf(cue.speakText);
      _maybeJumpToCue(cue);
      notifyListeners();
    } finally {
      _ttsMachine.endTransition();
    }
    final targetCue = cue;
    if (!restart || targetCue == null) return;
    await stopReading();
    _readingCueIndex = target; // stopReading xoá con trỏ — trả lại đúng câu
    await startReading(fromPage: targetCue.pageIndex, fromCue: target);
  }

  void _maybeJumpToCue(PdfSentenceCue cue) {
    if (!followPolicy.shouldReveal(now: DateTime.now(), visible: false)) return;
    viewerCommands.revealRect?.call(cue.pageIndex, cue.bounds);
  }

  static String? _firstWordOf(String text) {
    final match = RegExp(r'[\p{L}\p{N}]+').firstMatch(text);
    return match?.group(0)?.toLowerCase();
  }

  Future<void> speakSelectedText() async {
    final text = _selectedText?.trim() ?? '';
    if (text.isEmpty) return;
    final fragment = _selectionFragments.isNotEmpty ? _selectionFragments.first : null;
    final doc = _document;
    if (doc == null) return;
    int page;
    int offset;
    if (_selectionSource == PdfSelectionSource.textMode && fragment != null) {
      final position = await pdfTextModePosition(
        offset: fragment.startOffset,
        pageCount: doc.pages.length,
        load: (page) => _extractor.extractPageText(doc.pages[page], page),
      );
      if (position == null) return;
      page = position.page;
      offset = position.offset;
    } else if (fragment != null) {
      page = fragment.pageIndex;
      offset = fragment.startOffset;
    } else {
      final resolved = await resolveTextModeSelectionToPage(text);
      page = resolved.pageIndex;
      offset = resolved.startOffset ?? 0;
    }
    // Nạp chữ thất bại: báo lỗi trên thanh đọc + dừng ở đây (trang không bị
    // cache rỗng nên lần bấm sau nạp lại). Trước đây lỗi bị nuốt thành []
    // rồi phiên đọc mở ra trên trang rỗng — người dùng không biết vì sao.
    final List<PdfSentenceCue> cues;
    try {
      cues = await _extractor.extractSentences(doc.pages[page], page);
    } on PdfSentenceLoadException catch (e) {
      debugPrint('PdfReaderController: speakSelectedText load error: $e');
      _ttsLoadFailed = true;
      notifyListeners();
      return;
    }
    final index = cues.indexWhere((cue) => cue.endOffset > offset);
    await stopReading();
    await startReading(fromPage: page, fromCue: index < 0 ? 0 : index);
  }

  /// Đọc một đoạn rời (chạm từ, đọc vùng chọn).
  ///
  /// KHÔNG đụng vào máy trạng thái của thanh đọc: một lần chạm từ không được
  /// biến nút Play thành Pause, và cũng không được cướp phiên đang đọc —
  /// nếu đang đọc thì dừng phiên đó trước cho rõ ràng (F3).
  Future<void> speakText(String text) async {
    if (text.trim().isEmpty) return;
    if (_ttsMachine.isActive) await stopReading();

    await _tts.speak(text, reader: TtsReader.pdf, language: _ttsLanguage, matchVoiceLanguage: true);
  }

  Future<void> stopTts() => stopReading();

  /// AUDIT v1.30.1 (mục 1 + 3): đổi ngôn ngữ/giọng đọc phải NGHE ĐƯỢC NGAY.
  ///
  /// Trước đây hàm này chỉ gán field + ghi SharedPreferences; phiên TTS đang
  /// chạy vẫn giữ voice cũ tới hết CÂU hiện tại (có khi vài chục giây với câu
  /// dài) ⇒ thử nhanh nhiều giọng gần như không làm được. Nay dùng đúng
  /// đường của đổi tốc độ (`_restartAtCurrentRate`): dừng phiên, mở lại từ
  /// đúng câu đang đọc với voice mới.
  ///
  /// Không restart khi đang PAUSE: người dùng đang dừng để nghe lại; phát lại
  /// ngay sẽ cướp trạng thái dừng. Lần Play kế tiếp dùng voice mới.
  Future<void> setTtsLanguage(String lang) async {
    final normalized = normalizePdfTtsLanguage(lang);
    final changed = normalized != _ttsLanguage;
    _ttsLanguage = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kPdfTtsLocalePrefKey, normalized);
    if (!changed) return;
    if (_ttsMachine.isPlaying) {
      // Cùng nhịp debounce với thanh tốc độ: kéo/ bấm liên tiếp nhiều giọng
      // chỉ tạo đúng một lượt phát lại (tránh nhấp nháy âm thanh).
      _speedRestart?.cancel();
      _speedRestart = Timer(const Duration(milliseconds: 100), () {
        if (_ttsMachine.isPlaying) unawaited(_restartAtCurrentRate());
      });
    }
  }

  Timer? _speedRestart;
  bool _rateChangedWhilePaused = false;

  void _onTtsSettingsChanged() {
    final next = readerSpeed(_tts.speed);
    if (next == _ttsSpeed) return;
    _ttsSpeed = next;
    _rateChangedWhilePaused = _ttsMachine.isPaused;
    if (_ttsMachine.isPlaying) {
      _speedRestart?.cancel();
      _speedRestart = Timer(const Duration(milliseconds: 100), () {
        if (_ttsMachine.isPlaying) unawaited(_restartAtCurrentRate());
      });
    }
    notifyListeners();
  }

  Future<void> _restartAtCurrentRate() async {
    final page = _readingPageIndex;
    final cue = _readingCueIndex < 0 ? 0 : _readingCueIndex;
    await stopReading();
    await startReading(fromPage: page, fromCue: cue);
  }

  void setTtsSpeed(double speed) {
    // The service notifies this controller and any open settings panel.
    _tts.configure(speed: readerSpeed(speed));
  }

  /// Trích text trang hiện tại (dùng cho TTS + lưu hàng loạt).
  Future<String> extractCurrentPageText() async {
    final doc = _document;
    if (doc == null) return '';
    final page = doc.pages[_currentPage];
    try {
      return await _extractor.extractPageText(page, _currentPage);
    } catch (e) {
      debugPrint('PdfReaderController: extractCurrentPageText error: $e');
      return '';
    }
  }

  // ─── Dịch màn hình: bản dịch trang hiện tại (PLAN-035 · XLAT-SCR-001) ──
  //
  // Vì sao làm theo TRANG thay vì overlay từng dòng ngay bản đầu: controller
  // đã có `extractSentences` (câu + rect) và TranslationService đã có cache +
  // glossary pipeline — ghép hai thứ đó là 95% giá trị "dịch màn hình" với
  // rủi ro thấp nhất. Overlay đè lên dòng gốc (CustomPainter theo rect) là
  // bước nâng cấp sau (ADR-0010) — schema đã giữ sẵn `bounds`.

  /// Bản dịch theo câu, cache ~6 trang gần nhất. Key = pageIndex 0-based.
  final Map<int, List<PdfPageSentenceTranslation>> _pageTranslations = {};
  static const int _kPageTranslationCacheLimit = 6;

  /// Ngôn ngữ đích của MỌI trang trong [_pageTranslations].
  String? _pageTranslationsTarget;

  bool _pageTranslatePanelVisible = false;
  bool _isTranslatingPage = false;
  double _pageTranslateProgress = 0;
  String? _pageTranslateError;
  int _pageTranslateRunId = 0;

  List<PdfPageSentenceTranslation> get pageTranslations =>
      _pageTranslations[_currentPage] ?? const <PdfPageSentenceTranslation>[];
  bool get pageTranslatePanelVisible => _pageTranslatePanelVisible;
  bool get isTranslatingPage => _isTranslatingPage;
  double get pageTranslateProgress => _pageTranslateProgress;

  /// 'page_no_text' = trang không có chữ (scan + không OCR được);
  /// 'translate_failed' = engine dịch fail (mạng / cấu hình).
  String? get pageTranslateError => _pageTranslateError;

  int get pageTranslatedCount =>
      pageTranslations.where((t) => t.hasTranslation).length;

  void togglePageTranslatePanel() {
    if (_pageTranslatePanelVisible) {
      hidePageTranslatePanel();
    } else {
      showPageTranslatePanel();
    }
  }

  /// XLAT-CACHE-AUDIT-001: bản đệm trang chỉ khoá theo số trang. Đổi đích (ở
  /// đây hay ở Tab Đọc) mà chỉ xoá trang đang xem thì lật sang trang khác vẫn
  /// hiện bản dịch của ngôn ngữ cũ ⇒ bỏ hết; TranslationCache bên dưới vẫn giữ
  /// từng câu theo ngôn ngữ nên đổi lại không phải gọi engine.
  void _dropPageTranslationsOfOtherTarget() {
    final target = TranslationService().targetLang;
    if (_pageTranslationsTarget != target) _pageTranslations.clear();
    _pageTranslationsTarget = target;
  }

  void showPageTranslatePanel() {
    _dropPageTranslationsOfOtherTarget();
    _pageTranslatePanelVisible = true;
    _pageTranslateError = null;
    notifyListeners();
    if (_pageTranslations[_currentPage] == null) {
      unawaited(translateCurrentPage());
    }
  }

  /// AUDIT v1.30.1 (mục 2): ngôn ngữ ĐÍCH vừa đổi ⇒ bản dịch của trang đang
  /// hiện là của ngôn ngữ cũ. Xoá cache trang và dịch lại NGAY (chỉ khi
  /// panel đang mở — đóng panel thì lần mở sau `showPageTranslatePanel` tự dịch
  /// bằng ngôn ngữ mới).
  Future<void> retranslateCurrentPage() async {
    final doc = _document;
    if (doc == null) return;
    if (_currentPage < 0 || _currentPage >= doc.pages.length) return;
    _dropPageTranslationsOfOtherTarget();
    _pageTranslations.remove(_currentPage);
    notifyListeners();
    if (_pageTranslatePanelVisible) {
      await translateCurrentPage(force: true);
    }
  }

  void hidePageTranslatePanel() {
    _pageTranslatePanelVisible = false;
    // Hủy phiên đang chạy: đóng panel là người dùng không còn xem trang đó.
    _pageTranslateRunId++;
    _isTranslatingPage = false;
    notifyListeners();
  }

  /// Dịch trang hiện tại: câu từ lớp chữ; trang scan thì OCR 1 trang (chỉ
  /// Android/iOS) rồi dịch theo đoạn. Lật lại trang đã cache là gần như miễn
  /// phí nhờ TranslationCache bên dưới TranslationService.
  ///
  /// Không có guard "đang bận" kiểu return-ngay: đổi trang giữa chừng cần HỦY
  /// phiên cũ và bắt đầu phiên mới ngay — phiên cũ tự thành no-op qua các
  /// checkpoint `runId != _pageTranslateRunId` (cùng pattern session của
  /// `_ttsMachine` và `_translationRunId` của TranslationMixin).
  Future<void> translateCurrentPage({bool force = false}) async {
    final doc = _document;
    if (doc == null) return;
    final pageIndex = _currentPage.clamp(0, doc.pages.length - 1);
    _dropPageTranslationsOfOtherTarget();
    if (!force &&
        (_pageTranslations[pageIndex]?.isNotEmpty ?? false)) {
      return;
    }

    final runId = ++_pageTranslateRunId;
    _isTranslatingPage = true;
    _pageTranslateProgress = 0;
    _pageTranslateError = null;
    notifyListeners();

    try {
      // 1) Lấy seed: câu từ lớp chữ → trống thì OCR 1 trang (trang scan).
      var seeds =
          cuesToTranslationSeeds(pageIndex, await _extractor.extractSentences(
        doc.pages[pageIndex],
        pageIndex,
      ));
      if (runId != _pageTranslateRunId) return;

      if (seeds.isEmpty && OcrService.instance.isAvailable) {
        final raster = await rasterizePdfPage(doc, pageIndex);
        if (runId != _pageTranslateRunId) return;
        if (raster != null) {
          final ocr = await OcrService.instance.recognizeBitmap(
            pixels: raster.pixels,
            width: raster.width,
            height: raster.height,
          );
          if (runId != _pageTranslateRunId) return;
          if (ocr.isSuccess && ocr.text.trim().isNotEmpty) {
            seeds = ocrTextToTranslationSeeds(pageIndex, ocr.text);
          }
        }
      }

      if (seeds.isEmpty) {
        _pageTranslations.remove(pageIndex);
        _pageTranslateError = 'page_no_text';
        return; // finally sẽ notify + tắt spinner
      }

      // 2) Dịch tuần tự qua TranslationService (cache → online → offline,
      // glossary protect-tokens đã ở trong pipeline của translateText).
      final service = TranslationService();
      // Chốt đích cho cả trang: đổi ngôn ngữ giữa chừng không được cho ra một
      // trang nửa tiếng này nửa tiếng kia.
      final target = service.targetLang;
      var usedEngine = true;
      final report = await translatePdfPageUnits(
        pageIndex: pageIndex,
        seeds: seeds,
        usedEngine: () => usedEngine,
        translate: (text) async {
          final result =
              await service.translateText(text, targetLang: target);
          usedEngine = result.usedEngine;
          return (result.isSuccess && result.translatedText.trim().isNotEmpty)
              ? result.translatedText
              : null;
        },
        onProgress: (done, total) {
          if (runId != _pageTranslateRunId) return;
          _pageTranslateProgress = total <= 0 ? 1 : done / total;
          notifyListeners();
        },
        shouldStop: () =>
            runId != _pageTranslateRunId || service.targetLang != target,
      );
      if (runId != _pageTranslateRunId) return;
      if (service.targetLang != target) {
        // Đích đổi từ nơi khác (Tab Đọc, YouTube) nên không ai gọi
        // retranslateCurrentPage(): tự dịch lại thay vì để panel trống.
        await translateCurrentPage(force: true);
        return;
      }

      _dropPageTranslationsOfOtherTarget();
      _pageTranslations[pageIndex] = report.translations;
      _trimPageTranslationCache(pageIndex);
      if (report.translations.every((t) => !t.hasTranslation)) {
        _pageTranslateError = 'translate_failed';
      }
    } catch (e) {
      debugPrint('PdfReaderController: translateCurrentPage error: $e');
      if (runId == _pageTranslateRunId) {
        _pageTranslateError = 'translate_failed';
      }
    } finally {
      if (runId == _pageTranslateRunId) {
        _isTranslatingPage = false;
        _pageTranslateProgress = 1;
        notifyListeners();
      }
    }
  }

  /// Giữ cache nhỏ: xóa các trang XA trang hiện tại nhất trước — lật qua lại
  /// 1-2 trang (thói quen đọc song ngữ) không bị mất cache.
  void _trimPageTranslationCache(int keepPageIndex) {
    while (_pageTranslations.length > _kPageTranslationCacheLimit) {
      int? farthest;
      var farthestDistance = -1;
      for (final key in _pageTranslations.keys) {
        final distance = (key - keepPageIndex).abs();
        if (distance > farthestDistance) {
          farthestDistance = distance;
          farthest = key;
        }
      }
      _pageTranslations.remove(farthest);
    }
  }

  // ─── Text Selection ──────────────────────────────────────
  /// Vùng chọn ĐÃ được viewer xác nhận: nối từ `textSelectionParams.onTextSelectionChange`.
  /// Đây là chỗ code cũ bị hở — `_SelectionBar` chờ `setSelection` mà chẳng ai
  /// gọi ở chế độ PDF, nên 6 hành động học tập không bao giờ hiện.
  void applyViewerSelection({
    required String text,
    required List<PdfSelectionFragment> fragments,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || fragments.isEmpty ||
        fragments.any((fragment) => fragment.startOffset < 0 ||
            fragment.endOffset <= fragment.startOffset)) {
      clearSelection(notify: true);
      return;
    }
    _selectedText = text;
    _selectionFragments = fragments;
    _selectionSource = PdfSelectionSource.viewer;
    _selectionRect = _unionOf(fragments.map((f) => f.bounds));
    notifyListeners();
  }

  /// Vùng chọn từ Text Mode (`SelectableText`) — chỉ có offset toàn văn bản,
  /// nên ta tự quy về trang + rect để annotation vẫn reopen được.
  void applyTextModeSelection({required String text, int? startOffset, int? endOffset}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty ||
        (startOffset != null && startOffset < 0) ||
        (endOffset != null && endOffset < 0) ||
        (endOffset != null && startOffset != null && endOffset <= startOffset)) {
      clearSelection(notify: true);
      return;
    }
    _selectedText = text;
    _selectionSource = PdfSelectionSource.textMode;
    _selectionFragments = [
      PdfSelectionFragment(
        pageIndex: _currentPage,
        startOffset: startOffset ?? 0,
        endOffset: endOffset ?? (text.length),
        bounds: Rect.zero,
      ),
    ];
    _selectionRect = null;
    notifyListeners();
  }

  static Rect? _unionOf(Iterable<Rect> rects) {
    Rect? out;
    for (final r in rects) {
      if (r == Rect.zero) continue;
      out = out == null ? r : out.expandToInclude(r);
    }
    return out;
  }

  /// `viewerSelectionCleared` để màn hình biết cần gọi
  /// `textSelectionDelegate.clearTextSelection()`.
  bool viewerSelectionShouldBeCleared = false;

  void clearSelection({bool notify = true, bool alsoClearViewer = true}) {
    if (_selectedText == null && _selectionRect == null) return;
    _selectedText = null;
    _selectionRect = null;
    _selectionFragments = const [];
    _selectionSource = PdfSelectionSource.none;
    viewerSelectionShouldBeCleared = alsoClearViewer;
    if (notify) notifyListeners();
  }

  void setSelection(String text, Rect rect) => applyTextModeSelection(
        text: text,
        startOffset: null,
        endOffset: null,
      );

  // ─── Annotations ────────────────────────────────────────
  Future<PdfAnnotation> addAnnotation({
    required int pageIndex,
    required Rect bounds,
    required String text,
    Color color = AppColors.warning,
    String? note,
    AnnotationType type = AnnotationType.highlight,
    List<Rect> lineRects = const [],
    int? textStartOffset,
    int? textEndOffset,
  }) async {
    final annotation = PdfAnnotation(
      // uuid: id theo millisecond từng va chạm khi lưu nhanh hai cái một lúc,
      // và `indexWhere((a) => a.id == id)` thì sửa/xoá nhầm sang cái kia.
      id: _uuid.v4(),
      pageIndex: pageIndex,
      bounds: bounds,
      lineRects: lineRects,
      selectedText: text,
      note: note,
      color: color,
      type: type,
      textStartOffset: textStartOffset,
      textEndOffset: textEndOffset,
      createdAt: DateTime.now(),
    );
    _annotations.add(annotation);
    await _persistAnnotations();
    notifyListeners();
    return annotation;
  }

  /// Nhập hàng loạt annotation từ tệp sidecar (`.in4up.json`).
  ///
  /// Là MERGE, không phải REPLACE: bấm nhầm tệp cũng không mất công đang có, và
  /// nhập lại cùng một tệp hai lần không nhân đôi (gộp theo vị trí, xem
  /// `mergeSidecarAnnotations`). Id được cấp lại cho phần nhập vì id trong tệp
  /// đến từ máy khác; việc nhận dạng "đã có chưa" chạy theo vị trí chứ không
  /// theo id.
  ///
  /// Trả về số annotation THỰC SỰ tăng thêm (0 = tệp không mang gì mới).
  Future<int> importAnnotations(List<PdfAnnotation> imported) async {
    if (imported.isEmpty) return 0;
    final fresh = imported
        .map((a) => PdfAnnotation(
              id: _uuid.v4(),
              pageIndex: a.pageIndex,
              bounds: a.bounds,
              lineRects: a.lineRects,
              selectedText: a.selectedText,
              note: a.note,
              color: a.color,
              type: a.type,
              createdAt: a.createdAt,
              textStartOffset: a.textStartOffset,
              textEndOffset: a.textEndOffset,
            ))
        .toList(growable: false);
    final merged =
        mergeSidecarAnnotations(local: _annotations, imported: fresh);
    // Luôn ghi lại, kể cả khi số lượng không đổi: một annotation có thể vừa được
    // THAY bằng bản mới hơn từ tệp (same count, khác nội dung). Import là hành
    // động hiếm ⇒ một lần ghi Hive thừa chẳng đáng gì.
    final added = merged.length - _annotations.length;
    _annotations = merged;
    await _persistAnnotations();
    notifyListeners();
    return added;
  }

  /// Bookmark trang hiện tại — một chạm, đúng kiểu ReadEra.
  Future<PdfAnnotation> toggleBookmark([int? pageIndex]) async {
    final page = pageIndex ?? _currentPage;
    final existing = _annotations
        .where((a) => a.pageIndex == page && a.type == AnnotationType.bookmark)
        .toList();
    if (existing.isNotEmpty) {
      _annotations.removeWhere(
          (a) => a.pageIndex == page && a.type == AnnotationType.bookmark);
      await _persistAnnotations();
      notifyListeners();
      return existing.first;
    }
    return addAnnotation(
      pageIndex: page,
      bounds: Rect.zero,
      text: '',
      type: AnnotationType.bookmark,
      color: const Color(0xFF64B5F6),
    );
  }

  Future<void> _persistAnnotations() async {
    final identity = _identity;
    if (identity == null) return;
    await _storage.persist(identity, _annotations);
  }

  Future<void> updateAnnotationNote(String id, String note) async {
    final idx = _annotations.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    _annotations[idx] = _annotations[idx].copyWith(note: note);
    await _persistAnnotations();
    notifyListeners();
  }

  Future<void> updateAnnotationColor(String id, Color color) async {
    final idx = _annotations.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    _annotations[idx] = _annotations[idx].copyWith(color: color);
    await _persistAnnotations();
    notifyListeners();
  }

  Future<void> deleteAnnotation(String id) async {
    _annotations.removeWhere((a) => a.id == id);
    await _persistAnnotations();
    notifyListeners();
  }

  Future<void> clearAnnotations() async {
    _annotations = <PdfAnnotation>[];
    final identity = _identity;
    if (identity != null) await _storage.clear(identity);
    notifyListeners();
  }

  // ─── Save to Memory Garden ───────────────────────────────
  VocabContext buildWordContext(
    PdfWordInfo wordInfo, {
    String? surroundingText,
    String? anchorText,
  }) {
    final displayText = wordInfo.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final snippet = ((surroundingText ?? '').trim().isNotEmpty
            ? surroundingText!.trim()
            : (wordInfo.contextSnippet ?? '').trim().isNotEmpty
                ? wordInfo.contextSnippet!.trim()
                : displayText)
        .trim();

    return VocabContext.fromPdf(
      fileName: fileName,
      page: wordInfo.pageIndex + 1,
      pageIndexHint: wordInfo.pageIndex,
      surroundingText: snippet,
      pdfPath: pdfPath,
      anchorText: (anchorText ?? displayText).trim(),
      textStartOffset: wordInfo.startOffset,
      textEndOffset: wordInfo.endOffset,
      rectHint: wordInfo.bounds,
    );
  }

  VocabContext buildSelectionContext(String selectedText) {
    final text = selectedText;
    final first = _selectionFragments.isNotEmpty ? _selectionFragments.first : null;
    final page = first?.pageIndex ?? _currentPage;
    return VocabContext.fromPdf(
      fileName: fileName,
      page: page + 1,
      pageIndexHint: page,
      surroundingText: text,
      pdfPath: pdfPath,
      anchorText: text,
      textStartOffset: first?.startOffset,
      textEndOffset: first?.endOffset,
      rectHint: first?.bounds != null && first!.bounds != Rect.zero
          ? first.bounds
          : _selectionRect,
      sourceSpans: _selectionFragments.map((fragment) => VocabSourceSpan(
        pageIndexHint: fragment.pageIndex,
        startOffset: fragment.startOffset,
        endOffset: fragment.endOffset,
        rectHint: fragment.bounds == Rect.zero ? null : fragment.bounds,
      )).toList(growable: false),
    );
  }

  /// Lưu từ vào Vườn Nhớ.
  ///
  /// WORD-INSIGHT-001: [meaning]/[phonetic]/[phoneticSource] là dữ liệu đã tra
  /// (mạng → từ điển → offline) ở sheet tap; ưu tiên hơn lexicon nội bộ để thẻ
  /// lưu không bị trống nghĩa/IPA.
  void saveWordToMemory(
    PdfWordInfo wordInfo, {
    String? meaning,
    String? phonetic,
    String? phoneticSource,
  }) {
    final word = wordInfo.text.replaceAll(RegExp(r'[^\w]'), '').toLowerCase();
    if (word.isEmpty) return;

    final resolvedMeaning = (meaning ?? '').trim().isNotEmpty
        ? meaning!.trim()
        : wordInfo.analyzed?.meaning;
    final resolvedPhonetic = (phonetic ?? '').trim().isNotEmpty
        ? phonetic!.trim()
        : wordInfo.analyzed?.phonetic;

    VocabularyBridge.addFromAnalyzed(
      word: word,
      meaning: resolvedMeaning,
      phonetic: resolvedPhonetic,
      phoneticSource: (phonetic ?? '').trim().isNotEmpty
          ? phoneticSource
          : null,
      wordTypeName: wordInfo.analyzed?.wordType.name,
      cefrLevelName: wordInfo.analyzed?.cefrLevel.name,
      sourceFile: fileName,
    );

    final memoryContext = (wordInfo.contextSnippet ?? '').trim().isNotEmpty
        ? wordInfo.contextSnippet!.trim()
        : word;
    MemoryProvider.addWord(
      word: word,
      wordType: wordInfo.analyzed?.wordType.name,
      cefrLevel: wordInfo.analyzed?.cefrLevel.name,
      meaning: resolvedMeaning,
      phonetic: resolvedPhonetic,
      sourceFile: fileName,
      sourceLine: wordInfo.pageIndex,
      context: memoryContext,
      example: memoryContext,
    );

    // THU-30 (MEMORY-REVIEW-AUDIT-001, quan sát 1): trước đây từ lưu bằng
    // nút «Lưu vào Vườn Nhớ» KHÔNG có `VocabContext` ở WordEntry và
    // `MemoryItem.sourceFile` chỉ là basename → lúc ôn SRS,
    // `resolveMemorySourceDescriptor` không dựng được descriptor PDF
    // (basename không qua `_looksLikeFilePathOrUrl`) nên không thể mở lại
    // đúng trang/từ. Gắn context PDF đầy đủ (pdfPath + trang + anchor) vào
    // WordEntry để luồng descriptor chính (entry.contexts) hoạt động.
    // `addContext` đã khử trùng lặp (isLikelyDuplicateOf + merge).
    try {
      final entry = VocabularyBridge.findByWord(word);
      if (entry != null) {
        VocabularyBridge.provider?.addContextToWord(
          entry.id,
          buildWordContext(wordInfo, surroundingText: memoryContext),
        );
      }
    } catch (error) {
      debugPrint('saveWordToMemory: attach PDF context failed ($error)');
    }

    refreshVocabularySignals(invalidate: [wordInfo.pageIndex]);
  }

  bool saveSelectedTextToWordList() {
    final text = _selectedText?.trim() ?? '';
    if (text.isEmpty) return false;

    final context = buildSelectionContext(text);

    final existed = VocabularyBridge.hasWord(text);
    VocabularyBridge.addContextual(
      text: text,
      meaning: '',
      example: text,
      context: context,
      forceType: text.contains(' ')
          ? VocabularyType.phrase
          : VocabularyType.word,
    );
    refreshVocabularySignals();
    return !existed;
  }

  void saveSelectedTextToMemory() {
    if (_selectedText == null || _selectedText!.isEmpty) return;
    MemoryProvider.addWord(
      word: _selectedText!.trim(),
      sourceFile: fileName,
      sourceLine: _currentPage,
      context: _selectedText!.trim(),
      example: _selectedText!.trim(),
      tags: const ['pdf_reader'],
    );
  }

  /// Tạo highlight/ghi chú từ vùng chọn, giữ ĐỦ ngữ cảnh reopen:
  ///  • viewer selection → rect PDF thật + offset trong trang;
  ///  • text-mode selection → rect suy lại từ charRects của trang chứa nó.
  Future<PdfAnnotation?> addAnnotationFromSelection({
    required String note,
    Color color = AppColors.warning,
    AnnotationType type = AnnotationType.highlight,
  }) async {
    final text = _selectedText?.trim() ?? '';
    if (text.isEmpty) return null;

    if (_selectionSource == PdfSelectionSource.viewer &&
        _selectionFragments.isNotEmpty) {
      final first = _selectionFragments.first;
      return addAnnotation(
        pageIndex: first.pageIndex,
        bounds: _unionOf(_selectionFragments.map((f) => f.bounds)) ?? Rect.zero,
        lineRects: _selectionFragments
            .map((f) => f.bounds)
            .where((r) => r != Rect.zero)
            .toList(growable: false),
        text: text,
        color: color,
        type: type,
        note: note.trim().isEmpty ? null : note.trim(),
        textStartOffset: first.startOffset,
        textEndOffset: _selectionFragments.last.endOffset,
      );
    }

    final resolved = await resolveTextModeSelectionToPage(text);
    return addAnnotation(
      pageIndex: resolved.pageIndex,
      bounds: resolved.rect ?? Rect.zero,
      text: text,
      color: color,
      type: type,
      note: note.trim().isEmpty ? null : note.trim(),
      textStartOffset: resolved.startOffset,
      textEndOffset: resolved.endOffset,
    );
  }

  /// Text Mode chọn trên một chuỗi gộp cả tài liệu → phải tìm lại xem đoạn đó
  /// rơi vào trang nào và rect ra sao, nếu không highlight sẽ mở về Rect.zero
  /// và mất tác dụng reopen.
  Future<({int pageIndex, int? startOffset, int? endOffset, Rect? rect})>
      resolveTextModeSelectionToPage(String text) async {
    final needle = _normalizeForSearch(text);
    final doc = _document;
    if (doc == null || needle.isEmpty) {
      return (pageIndex: _currentPage, startOffset: null, endOffset: null, rect: null);
    }
    for (int i = 0; i < doc.pages.length; i++) {
      final pageText = await _extractor.extractPageText(doc.pages[i], i);
      if (pageText.isEmpty) continue;
      final hay = _normalizeForSearch(pageText);
      final at = hay.indexOf(needle);
      if (at < 0) continue;
      return (
        pageIndex: i,
        startOffset: at,
        endOffset: at + needle.length,
        rect: null,
      );
    }
    return (
      pageIndex: _currentPage,
      startOffset: null,
      endOffset: null,
      rect: null
    );
  }

  static String _normalizeForSearch(String s) =>
      s.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

  bool markWordDifficulty(PdfWordInfo wordInfo, DifficultyLevel difficulty) {
    // Khoá chuẩn hoá dùng chung (in4up_core) — đồng bộ với tab Đọc/Web/
    // YouTube; bản cũ `[^\w\s]` (ASCII) cắt mất dấu tiếng Việt/Pāli nên màu
    // ghi hôm nay không tìm lại được ngày mai.
    final word = normalizeVocabKey(wordInfo.text);
    if (word.isEmpty) return false;

    final context = buildWordContext(
      wordInfo,
      surroundingText: (wordInfo.contextSnippet ?? '').trim().isNotEmpty
          ? wordInfo.contextSnippet!.trim()
          : (wordInfo.analyzed?.example?.trim().isNotEmpty ?? false)
              ? wordInfo.analyzed!.example!.trim()
              : word,
      anchorText: word,
    );

    VocabularyBridge.upsertDifficulty(
      text: word,
      difficulty: difficulty,
      meaning: wordInfo.analyzed?.meaning ?? '',
      phonetic: wordInfo.analyzed?.phonetic,
      // Phân loại theo chữ GỐC (khoá chuẩn hoá đã bỏ khoảng trắng).
      forceType: wordInfo.text.trim().contains(' ')
          ? VocabularyType.phrase
          : VocabularyType.word,
      context: context,
    );

    refreshVocabularySignals();
    return true;
  }

  /// Làm mới các tín hiệu "từ đã lưu". Mặc định chỉ huỷ cache những trang đang
  /// thấy — `clear()` toàn bộ từng khiến mỗi lần lưu 1 từ phải re-extract cả
  /// tài liệu (giật khi đang bật tô màu).
  void refreshVocabularySignals({List<int>? invalidate}) {
    final pages = invalidate ??
        <int>{
          _currentPage,
          if (_currentPage + 1 < totalPages) _currentPage + 1,
        }.toList();
    _extractor.invalidatePages(pages);
    for (final p in pages) {
      _pageWords.remove(p);
      _wordLoadGenerations[p] = (_wordLoadGenerations[p] ?? 0) + 1;
      _wordLoads.remove(p);
    }
    for (final p in pages) {
      unawaited(ensureWordsForPage(p));
    }
    notifyListeners();
  }

  // ─── Dispose ─────────────────────────────────────────────
  @override
  void dispose() {
    _isDisposed = true;
    // Bản dịch trang về muộn cũng vậy, và câu còn lại không gọi engine nữa.
    _pageTranslateRunId++;
    // Đổi phiên trước khi tháo: callback TTS đến muộn không được đụng vào
    // controller đã dispose (notifyListeners sau dispose = crash).
    _speedRestart?.cancel();
    _tts.removeListener(_onTtsSettingsChanged);
    _ttsMachine.markStopped();
    ReaderDisplaySettings().removeListener(_onDisplaySettingsChanged);
    _tts.stop();
    _extractor.clearCache();
    super.dispose();
  }
}
