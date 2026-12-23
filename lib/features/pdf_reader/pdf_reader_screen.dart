import 'diagnostics/pdf_diagnostics.dart';
// lid/features/pdf_reader/pdf_reader_screen.dart
// Màn hình đọc PDF:
//  - Render PDF gốc (pdfrx) + selection của viewer nối thẳng vào hành động học
//  - Overlay highlight theo CEFR / WordType / Difficulty + recall marker
//  - TTS đọc theo CÂU, tô sáng câu đang đọc, tự lật trang
//  - Chạm một từ → sheet tra/lưu; giữ (long-press) → chọn từ rồi hành động trên
//    vùng chọn (Ghi chú / WordList / TTS / Text Studio / Vườn Nhớ)
//  - Text Mode: extract toàn bộ text → load vào Read Mode cũ

import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart' hide PdfAnnotation;
import 'package:provider/provider.dart';

import '../../features/dictionary/widgets/dictionary_selection_action.dart';
import '../../features/grammar/grammar.dart';
import '../../features/ocr/ocr_service.dart';
import '../../features/writing/models/writing_source_request.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/mascot_bubble_visibility.dart';
import '../mascot/mascot_context_builder.dart';
import '../mascot/mascot_live_document.dart';
import '../mascot/widgets/mascot_chat_sheet.dart';
import '../mascot/widgets/reader_mascot_dock.dart';
import 'services/reader_chrome_auto_hide.dart';
import '../translation/translation_service.dart';
import '../ocr/ocr_cancel_token.dart';
import '../../screens/ai_chat/ai_chat_screen.dart';
import 'services/pdf_page_ocr.dart';
import '../../models/color_mode.dart';
import '../../models/vocab_context.dart';
import '../../models/word_entry.dart';
import '../../providers/text_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../../widgets/selection_save_sheet.dart';
import '../../widgets/unified_knowledge_sheet.dart';
import 'models/pdf_annotation.dart';
import 'models/pdf_word_info.dart';
import 'pdf_reader_controller.dart';
import 'services/pdf_initial_page.dart';
import 'services/pdf_batch_ocr.dart';
import 'services/pdf_file_identity.dart';
import 'services/pdf_geometry.dart';
import 'services/pdf_open_preflight.dart';
import 'services/pdf_outline_index.dart';
import 'services/pdf_reader_theme.dart';
import 'services/pdf_search_query.dart';
import 'services/pdf_shortcuts.dart';
import 'services/pdf_word_hit_test.dart';
import '../../utils/system_insets.dart';
import '../../utils/system_bars.dart';
import 'widgets/pdf_annotation_layer.dart';
import 'widgets/pdf_annotation_sheet.dart';
import 'widgets/pdf_export_row.dart';
import 'widgets/pdf_jump_to_page_dialog.dart';
import 'widgets/pdf_ocr_sheet.dart';
import 'widgets/pdf_page_translate_panel.dart';
import 'widgets/pdf_page_veils.dart';
import 'widgets/pdf_reader_theme_sheet.dart';
import 'widgets/pdf_reader_viewport_shell.dart';
import 'widgets/pdf_search_panel.dart';
import 'widgets/pdf_toc_panel.dart';
import 'widgets/pdf_toolbar.dart';
import 'widgets/pdf_tts_bar.dart';
import 'widgets/pdf_word_overlay.dart';
import 'widgets/pdf_word_tap_sheet.dart';
import 'widgets/pdf_open_messages.dart';
import 'widgets/pdf_wordlist_panel.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import '../../widgets/ipa_source_chip.dart';
import '../../core/theme/tab_palette.dart';
typedef _PdfWordTapTarget = ({
  int pageIndex,
  PdfPage page,
  Size pageViewSize,
  Offset localPoint,
});

class PdfReaderScreen extends StatefulWidget {
  final String pdfPath;
  final int? initialPageIndex;
  final String? initialFocusWord;
  final VocabContext? initialFocusContext;

  /// Biến PDF Reader thành màn hình chọn nguồn cho Writing Studio.
  final bool writingMode;

  /// READ-IMPORT-001 (ADR-0054): mở thẳng bảng quét OCR hàng loạt ngay khi
  /// tài liệu tải xong (khi người dùng chọn «Quét OCR sang Văn bản học sâu»
  /// từ bảng hỏi ý định mở PDF scan).
  final bool autoPromptOcrOnLoad;

  const PdfReaderScreen({
    super.key,
    required this.pdfPath,
    this.initialPageIndex,
    this.initialFocusWord,
    this.initialFocusContext,
    this.writingMode = false,
    this.autoPromptOcrOnLoad = false,
  });

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  late final PdfReaderController _controller;
  final PdfViewerController _pdfViewerController = PdfViewerController();
  MascotLiveDocument? _saraHost;
  bool _showWordlistPanel = false;
  bool _chromeVisible = true;

  /// Thanh hệ thống phải đổi style khi chrome ẩn/hiện hoặc khi controller báo
  /// trạng thái mới (đổi chủ đề đọc, chọn từ, vào/ra Text Mode). `setState`
  /// KHÔNG đủ: `AnimatedBuilder` ở `build` nghe notifier này.
  final ValueNotifier<int> _chromeListenable = ValueNotifier<int>(0);

  /// AUDIT-1.21.0 #4: preflight file TRƯỚC khi `PdfViewer.file` chạm PDFium.
  /// Che MỌI cửa vào PDF Reader (Gần đây, quick sheet, Thiết bị, empty state).
  PdfOpenIssue? _preflightIssue;

  // ── Wave 1: mục lục + tìm kiếm trong file ─────────────────
  List<PdfOutlineEntry> _outlineEntries = const [];
  bool _outlineLoading = true;
  bool _hasOutline = true;
  PdfTextSearcher? _searcher;
  // Wave 1.5: chủ đề đọc = nền quanh trang + lớp phủ màu trang + độ sáng. Đây là
  // cài đặt TOÀN CỤC của tính năng (không theo từng file), mặc định giữ nguyên
  // hình dạng cũ của app ⇒ nâng cấp không đổi giao diện người dùng đang quen.
  PdfReaderThemeState _readerTheme = PdfReaderThemeState.defaults;
  bool _searchOpen = false;
  String _searchQuery = '';
  bool _searchIgnoreTones = false;
  bool _autoPromptedOcr = false;

  @override
  void initState() {
    super.initState();
    PdfDiagnostics.enterReader();
    final check = inspectPdfForOpen(widget.pdfPath);
    _preflightIssue = check.canOpen ? null : check.issue;
    _controller = PdfReaderController(pdfPath: widget.pdfPath);
    _controller.addListener(_onControllerUpdate);

    // Controller không import pdfrx → nó lái viewer qua cầu nối này
    // (lật trang khi TTS đọc sang trang khác, cua tới vùng đã lưu).
    _controller.viewerCommands
      ..goToPage = _goToPage
      ..revealRect = _revealRect;

    // Đọc trước khi trang kịp render: màu sai trong 1 khung hình là nhấp nháy.
    unawaited(_loadReaderThemeState());
  }

  Future<void> _openSara() async {
    final document = _controller.document;
    if (document == null || _saraHost != null) return;
    final sara = context.read<MascotController>();
    final selected = _controller.selectedText?.trim() ?? '';
    final snapshot = selected.isNotEmpty &&
            _controller.selectionSource == PdfSelectionSource.viewer &&
            _controller.selectionFragments.isNotEmpty
        ? MascotDocumentSelection(selected, _controller.buildSelectionContext(selected))
        : null;
    OcrCancelToken? ocrToken;
    bool sourceAlive() => mounted && !_controller.isDisposed &&
        identical(_controller.document, document);
    final host = MascotLiveDocument(
      path: widget.pdfPath,
      title: _title,
      selection: snapshot,
      isSourceAlive: sourceAlive,
      pageCount: () => _controller.totalPages,
      currentPage: () => _controller.currentPage,
      onCancel: () => ocrToken?.cancel(),
      canOcr: () => OcrService.instance.isAvailable &&
          _controller.viewMode == PdfViewMode.pdfView,
      goToPage: (index, current) async {
        if (!current() || !_pdfViewerController.isReady ||
            _controller.viewMode != PdfViewMode.pdfView) return false;
        await _pdfViewerController.goToPage(
          pageNumber: index + 1, duration: const Duration(milliseconds: 220));
        return current() && _pdfViewerController.isReady &&
            _pdfViewerController.pageNumber == index + 1;
      },
      revealSource: (selection, current) async {
        if (!current() || !_pdfViewerController.isReady ||
            _controller.viewMode != PdfViewMode.pdfView) return false;
        final source = selection.context;
        final page = source.pageIndexHint!;
        final rect = source.rectHint;
        if (rect == null || !isPaintablePdfRect(rect)) return false;
        await _pdfViewerController.goToRectInsidePage(
          pageNumber: page + 1,
          rect: PdfRect(rect.left, rect.top > rect.bottom ? rect.top : rect.bottom,
            rect.right, rect.top < rect.bottom ? rect.top : rect.bottom));
        if (!current() || !_pdfViewerController.isReady ||
            _pdfViewerController.pageNumber != page + 1) return false;
        _controller.showFocusCueForContext(source, fallbackWord: selection.text);
        return true;
      },
      translate: (selection, current) async {
        if (!current()) return null;
        final service = TranslationService();
        final target = service.targetLang;
        final result = await service.translateText(selection.text,
          targetLang: target, recordActivity: false);
        return current() && result.isSuccess ? result.translatedText : null;
      },
      ocr: (page, current) async {
        if (!current()) return null;
        final token = OcrCancelToken();
        ocrToken = token;
        final raster = await rasterizePdfPage(document, page);
        if (!current() || token.isCancelled || raster == null ||
            !raster.isConsistent || raster.isVisuallyBlank) return null;
        final result = await OcrService.instance.recognizeBitmap(
          pixels: raster.pixels, width: raster.width, height: raster.height,
          cancelToken: token);
        return current() && result.isSuccess ? result.text : null;
      },
      save: (selection, current) async {
        if (!current()) return null;
        return captureMascotSaveReceipt((accepted) => SelectionSaveSheet.show(context,
          text: selection.text, sourceLabel: _title,
          sourceDetail: '${selection.context.pageIndexHint! + 1}',
          contextBuilder: (_) => selection.context,
          canCommit: current, onSaved: accepted));
      },
    );
    _saraHost = host;
    sara.beginDocumentSession(MascotContextData(
      surface: 'PDF Reader', documentTitle: _title,
      documentExcerpt: snapshot?.text), host);
    try {
      await showMascotChatSheet(context,
        onOpenPalette: () {},
        onOpenFullChat: () {
          if (mounted) {
            Navigator.of(context).push(
              MaterialPageRoute(
                // SAFE-EDGE-001: route TỐI phủ lên PDF (canvas có thể SÁNG ở
                // chủ đề ngày). Không khai báo thì registry còn giữ bề mặt PDF
                // cho tới khi PDF dispose ⇒ icon tối nằm trên nền tối của màn
                // chat. Bọc scope quanh route là đủ: nó đăng ký SAU nên thắng,
                // và `dispose` khi pop tự trả style về PDF (HUB nghiệm thu
                // lượt 2 nêu đúng ca này).
                builder: (_) => SystemBarStyleScope(
                  backgroundArgb: AppSurfaceTone.base.toARGB32(),
                  child: const AiChatScreen(),
                ),
              ),
            );
          }
        },
        onHideBubble: () { unawaited(MascotBubbleVisibility.instance.setVisible(false)); });
    } finally {
      sara.endDocumentSession(host);
      host.dispose();
      _saraHost = null;
    }
  }

  void _goToPage(int pageIndex) {
    if (!_pdfViewerController.isReady) return;
    final total = _pdfViewerController.pageCount;
    if (total == 0) return;
    unawaited(
      _pdfViewerController.goToPage(
        pageNumber: (pageIndex + 1).clamp(1, total),
        duration: const Duration(milliseconds: 220),
      ),
    );
  }

  void _revealRect(int pageIndex, Rect rect) {
    if (!_pdfViewerController.isReady || !isPaintablePdfRect(rect)) return;
    final total = _pdfViewerController.pageCount;
    if (_controller.isReadingActive && pageIndex < _controller.totalPages) {
      final page = _controller.document!.pages[pageIndex];
      final layout = _pdfViewerController.layout.pageLayouts[pageIndex];
      final sx = layout.width / page.width;
      final sy = layout.height / page.height;
      final target = Rect.fromLTRB(
        layout.left + rect.left * sx,
        layout.top + (page.height - (rect.top > rect.bottom ? rect.top : rect.bottom)) * sy,
        layout.left + rect.right * sx,
        layout.top + (page.height - (rect.top < rect.bottom ? rect.top : rect.bottom)) * sy,
      );
      final viewport = _pdfViewerController.visibleRect;
      if (viewport.contains(target.topLeft) && viewport.contains(target.bottomRight)) return;
    }
    // `PdfRect` của engine assert left <= right && top >= bottom (quy ước PDF
    // y-up). Dữ liệu lưu cũ có thể bị đảo chiều y → đưa về đúng thứ tự trước
    // khi gọi, nếu không là một vụ ném exception khi mở lại ghi chú.
    final yTop = rect.top > rect.bottom ? rect.top : rect.bottom;
    final yBottom = rect.top > rect.bottom ? rect.bottom : rect.top;
    final xLeft = rect.left < rect.right ? rect.left : rect.right;
    final xRight = rect.left < rect.right ? rect.right : rect.left;
    unawaited(
      _pdfViewerController.goToRectInsidePage(
        pageNumber: (pageIndex + 1).clamp(1, total),
        rect: PdfRect(xLeft, yTop, xRight, yBottom),
      ),
    );
  }

  // ── Chrome (toolbar + thanh TTS) ──────────────────────────
  //
  // Trước đây chrome tự ẩn sau 3 giây bằng timer, kể cả lúc đang gõ ghi chú
  // hay đang nghe TTS. Reader thật ẩn/hiện theo Ý ĐỊNH của người dùng: một chạm
  // vào nền tắt, chạm tiếp mở — nên ở đây bỏ hẳn timer.
  bool get _showTopChrome =>
      _controller.viewMode != PdfViewMode.pdfView ||
      _chromeVisible ||
      // Ô tìm kiếm là nhập liệu: ẩn nó theo timer/theo chạm nền là mất nội dung
      // người dùng vừa gõ ⇒ đang tìm thì chrome phải ở lại.
      _searchOpen ||
      _controller.hasSelection;

  bool get _showBottomChrome => _showTopChrome;

  // SARA-CHAT-AUDIT-001: chỉ khi TTS đang phát và không bận việc gì khác thì
  // thanh mới tự ẩn; chạm nền để hiện lại. Lúc gõ/ghi chú/tạm dừng: giữ nguyên.
  late final ReaderChromeAutoHide _chromeAutoHide =
      ReaderChromeAutoHide(onHide: _autoHideChrome);

  void _syncChromeAutoHide() {
    _chromeAutoHide.update(
      armed: _chromeVisible &&
          _controller.viewMode == PdfViewMode.pdfView &&
          _controller.isReadingPlaying &&
          !_controller.hasSelection &&
          !_controller.pageTranslatePanelVisible &&
          !_searchOpen &&
          !_showWordlistPanel &&
          !widget.writingMode &&
          !MediaQuery.accessibleNavigationOf(context),
    );
  }

  void _autoHideChrome() {
    if (!mounted) return;
    // Sheet/menu/dialog đang mở trên reader ⇒ chờ thêm một nhịp.
    if (ModalRoute.of(context)?.isCurrent == false) {
      _chromeAutoHide.poke();
      return;
    }
    setState(() => _chromeVisible = false);
    _bumpChrome();
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    if (_controller.viewerSelectionShouldBeCleared) {
      _controller.viewerSelectionShouldBeCleared = false;
      _clearViewerSelection();
    }
    final mustShowChrome = _controller.hasSelection ||
        _controller.viewMode == PdfViewMode.textMode;
    if (mustShowChrome && !_chromeVisible) _chromeVisible = true;
    _bumpChrome();
    setState(() {});
  }

  /// Báo "bề mặt thanh hệ thống có thể đã đổi" (chrome ẩn/hiện, chủ đề đọc,
  /// chế độ xem). Tách khỏi `setState` để `AnimatedBuilder` ở `build` chỉ dựng
  /// lại ĐÚNG lớp scope, không dựng lại viewer/Scaffold.
  void _bumpChrome() => _chromeListenable.value++;

  void _showChrome() {
    if (!mounted) return;
    _chromeAutoHide.poke();
    if (_chromeVisible) return;
    setState(() => _chromeVisible = true);
    _bumpChrome();
  }

  void _clearViewerSelection() {
    if (!_pdfViewerController.isReady) return;
    try {
      unawaited(_pdfViewerController.textSelectionDelegate.clearTextSelection());
    } catch (_) {
      // viewer chưa attach xong — selection vốn đã không còn
    }
  }

  void _toggleChromeVisibility() {
    if (_controller.viewMode != PdfViewMode.pdfView) return;
    if (_controller.hasSelection) {
      _controller.clearSelection();
      return;
    }
    setState(() => _chromeVisible = !_chromeVisible);
    _bumpChrome();
  }

  @override
  void dispose() {
    PdfDiagnostics.leaveReader();
    _chromeAutoHide.dispose();
    _chromeListenable.dispose();
    _saraHost?.dispose();
    _searcher?.dispose();
    _searcher = null;
    _controller.removeListener(_onControllerUpdate);
    _controller.dispose();
    super.dispose();
  }

  // ── Mục lục / tìm kiếm / nhảy trang ───────────────────────
  int get _activeOutlineIndex =>
      findActiveOutlineIndex(_outlineEntries, _controller.currentPage);

  /// `PdfTextSearcher` đọc `controller.document` ngay trong constructor ⇒ chỉ
  /// được tạo ở `onViewerReady` (viewer đã chắc chắn có document), không phải
  /// `onDocumentChanged`.
  Future<void> _onViewerReady(
    PdfDocument document,
    PdfViewerController controller,
  ) async {
    try {
      _searcher ??= PdfTextSearcher(controller);
    } catch (_) {
      _searcher = null;
    }
    await _loadOutline(document);
    if (widget.autoPromptOcrOnLoad && !_autoPromptedOcr && mounted) {
      _autoPromptedOcr = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_openOcrSheet(initialScope: PdfOcrScope.all));
      });
    }
  }

  Future<void> _loadOutline(PdfDocument document) async {
    try {
      final nodes = await document.loadOutline();
      if (!mounted) return;
      setState(() {
        _outlineEntries = flattenPdfOutline(nodes);
        _hasOutline = nodes.isNotEmpty;
        _outlineLoading = false;
      });
    } catch (_) {
      // Outline hỏng/missing là chuyện bình thường với file scan hoặc file ghi
      // cẩu thả: coi như không có mục lục, tuyệt đối không làm trắng màn đọc.
      if (!mounted) return;
      setState(() {
        _outlineLoading = false;
        _hasOutline = false;
        _outlineEntries = const [];
      });
    }
  }

  /// Document cho lưới thumbnail. `controller.document` là getter `!` ⇒ chỉ an
  /// toàn khi `isReady`; fallback về bản mà reader controller đang giữ.
  PdfDocument? get _safeDocument {
    try {
      if (_pdfViewerController.isReady) return _pdfViewerController.document;
    } catch (_) {
      // fallthrough
    }
    return _controller.document;
  }

  void _openTocNavigator() {
    _showChrome();
    unawaited(
      showPdfReadingNavigator(
        context: context,
        entries: _outlineEntries,
        activeIndex: _activeOutlineIndex,
        isLoadingOutline: _outlineLoading,
        hasOutline: _hasOutline,
        currentPage: _controller.currentPage,
        totalPages: _controller.totalPages,
        document: _safeDocument,
        onSelectEntry: _goToOutlineEntry,
        onSelectPage: _goToPageIndex,
      ),
    );
  }

  void _goToOutlineEntry(PdfOutlineEntry entry) {
    final dest = entry.dest;
    if (dest == null || !_pdfViewerController.isReady) return;
    unawaited(_pdfViewerController.goToDest(dest));
    final page = entry.pageNumber;
    // Đồng bộ trang cho controller NGAY, không chờ viewer báo lại: highlight
    // chương đang đọc trong panel phải đúng ngay khi panel đóng.
    if (page != null && page >= 1) _controller.onPageChanged(page - 1);
  }

  void _goToPageIndex(int pageIndex) {
    _controller.onPageChanged(pageIndex);
    _goToPage(pageIndex);
  }

  void _toggleSearch() {
    setState(() => _searchOpen = !_searchOpen);
    if (_searchOpen) _showChrome();
  }

  void _closeSearch() {
    setState(() {
      _searchOpen = false;
      _searchQuery = '';
    });
    _searcher?.resetTextSearch();
  }

  void _runSearch(String query, bool ignoreTones) {
    if (query != _searchQuery || ignoreTones != _searchIgnoreTones) {
      setState(() {
        _searchQuery = query;
        _searchIgnoreTones = ignoreTones;
      });
    }
    final searcher = _searcher;
    if (searcher == null) return;
    if (!isPdfSearchQueryMeaningful(query)) {
      searcher.resetTextSearch();
      return;
    }
    final pattern = buildPdfSearchPattern(query, ignoreTones: ignoreTones);
    if (pattern == null) {
      searcher.resetTextSearch();
      return;
    }
    // `goToFirstMatch: false` — người dùng đang gõ, nhảy liên tục mỗi ký tự là
    // chóng mặt; để họ bấm mũi tên/danh sách.
    searcher.startTextSearch(
      pattern,
      caseInsensitive: true,
      goToFirstMatch: false,
    );
  }

  // ── Phím tắt desktop (Wave 1.9) ───────────────────────────
  KeyEventResult _handleShortcutKey(FocusNode node, KeyEvent event) {
    // KeyUp để ngỏ: xử lý cả Down lẫn Repeat để giữ phím lật trang liền mạch.
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final action = resolvePdfReaderShortcut(
      key: event.logicalKey,
      isPdfView: _controller.viewMode == PdfViewMode.pdfView,
      searchOpen: _searchOpen,
      hasModifier: HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed ||
          HardwareKeyboard.instance.isAltPressed,
    );
    if (action == null) return KeyEventResult.ignored;
    _applyShortcut(action);
    return KeyEventResult.handled;
  }

  void _applyShortcut(PdfReaderShortcut action) {
    // Switch EXPRESSION (không phải statement): khỏi phải lo case cuối "completes
    // normally" và khỏi break thừa — enum đã đủ exhaustive.
    switch (action) {
      case PdfReaderShortcut.nextPage:
        _goToPage(_controller.currentPage + 1);
        break;
      case PdfReaderShortcut.previousPage:
        _goToPage(_controller.currentPage - 1);
        break;
      case PdfReaderShortcut.firstPage:
        _goToPage(0);
        break;
      case PdfReaderShortcut.lastPage:
        _goToPage(_controller.totalPages - 1);
        break;
      case PdfReaderShortcut.toggleChrome:
        _toggleChromeVisibility();
        break;
      case PdfReaderShortcut.openSearch:
        if (!_searchOpen) _toggleSearch();
        break;
      case PdfReaderShortcut.openToc:
        _openTocNavigator();
        break;
      case PdfReaderShortcut.toggleBookmark:
        unawaited(_controller.toggleBookmark());
        break;
      case PdfReaderShortcut.zoomIn:
        _zoom(byUp: true);
        break;
      case PdfReaderShortcut.zoomOut:
        _zoom(byUp: false);
        break;
      case PdfReaderShortcut.closeSearchOrScreen:
        if (_searchOpen) {
          _closeSearch();
        } else {
          Navigator.of(context).maybePop();
        }
        break;
    }
  }

  void _zoom({required bool byUp}) {
    if (!_pdfViewerController.isReady) return;
    unawaited(
      byUp
          ? _pdfViewerController.zoomUp()
          : _pdfViewerController.zoomDown(),
    );
  }

  /// Painter cho vùng trang, đã trộn đúng thứ tự: phủ màu chủ đề đọc TRƯỚC, rồi
  /// mới tới tô sáng kết quả tìm ⇒ highlight luôn giữ đúng màu của nó. Trả về
  /// null khi không có gì phải vẽ để pdfrx đi đường tắt của nó.
  List<PdfViewerPagePaintCallback>? _pagePaintCallbacks() {
    final painters = pdfPageVeilPainters(_readerTheme.pageVeils);
    final match = _searcher?.pageTextMatchPaintCallback;
    if (painters.isEmpty && match == null) return null;
    return <PdfViewerPagePaintCallback>[
      ...painters,
      if (match != null) match,
    ];
  }

  Future<void> _loadReaderThemeState() async {
    final state = await loadPdfReaderThemeState();
    if (!mounted || state == _readerTheme) return;
    setState(() => _readerTheme = state);
    _invalidateViewerPaint();
  }

  void _applyReaderTheme(PdfReaderThemeState state) {
    if (state == _readerTheme) return;
    setState(() => _readerTheme = state);
    _invalidateViewerPaint();
    unawaited(savePdfReaderThemeState(state));
  }

  /// Bắt buộc sau khi đổi theme: `pagePaintCallbacks` KHÔNG nằm trong
  /// `doChangesRequireReload` của pdfrx 2.2.24 ⇒ không tự vẽ lại trang đã render.
  void _invalidateViewerPaint() {
    if (!_pdfViewerController.isReady) return;
    _pdfViewerController.invalidate();
  }

  void _showReaderThemeSheet() {
    showAppGlassModalSheet<void>(
      context: context,
      // Sheet tự bọc SafeArea (xem pdf_reader_theme_sheet.dart) ⇒ không bật
      // useSafeArea ở đây, kẻo cộng dồn padding hai lần.
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      // Sheet nằm ở overlay riêng nên setState của màn đọc KHÔNG rebuild nó;
      // StatefulBuilder giữ cho ô đang chọn + % độ sáng cập nhật khi tinh chỉnh.
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) => PdfReaderThemeSheet(
          state: _readerTheme,
          onChanged: (state) {
            setSheetState(() {});
            _applyReaderTheme(state);
          },
        ),
      ),
    );
  }

  void _showShortcutHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppSurfaceTone.modal,
          title: Text(
            dialogContext.uiText('Phím tắt'),
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in pdfReaderShortcutHelp)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            row.keys.join('  '),
                            style: const TextStyle(
                              color: Color(0xFF64B5F6),
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            dialogContext
                                .uiText(pdfShortcutHelpLabelKey(row.action)),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.uiText('Đóng')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showJumpToPageDialog() async {
    final total = _controller.totalPages;
    if (total <= 0) return;
    final page = await showPdfJumpToPageDialog(
      context: context,
      currentPage: _controller.currentPage,
      totalPages: total,
    );
    if (!mounted || page == null) return;
    // Chỉ nhảy sau khi dialog đã pop XONG và sang khung hình kế tiếp; tránh
    // race giữa dispose của route/dialog focus với relayout của PdfViewer.
    final pageIndex = page.clamp(1, total).toInt() - 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _goToPageIndex(pageIndex);
    });
  }

  String get _title => pdfDisplayName(widget.pdfPath);

  @override
  Widget build(BuildContext context) {
    // SAFE-EDGE-001 — BỀ MẶT THẬT của TỪNG thanh, không phải "một màu cho cả
    // route" (HUB nghiệm thu lượt 2 nêu đúng chỗ này):
    //
    //  • ĐỈNH: khi chrome hiện, `PdfToolbar` nằm `Positioned(top: 0)` và tô
    //    `AppSurfaceTone.elevated` (`#0B1B2B` ở mức mặc định) *gồm cả*
    //    `systemTopInset` ⇒ pixel sau status bar là TOOLBAR, không phải canvas.
    //    Chỉ khi chrome ẩn mới thật sự là canvas (`surroundColorArgb`).
    //  • ĐÁY: ngược lại — `PdfTtsBar` cũng dùng `elevated`, nhưng khi chrome ẩn
    //    nó trượt xuống dưới màn hình và `BottomSafeArea` chỉ còn chừa khoảng
    //    trống ⇒ pixel sau thanh điều hướng là canvas.
    //
    // Nhờ vậy PDF chủ đề NGÀY (canvas `#E6E6E9`) vẫn ra icon TỐI khi chrome ẩn,
    // nhưng ra icon SÁNG khi toolbar tối hiện — không còn icon tối trên nền tối.
    return AnimatedBuilder(
      animation: _chromeListenable,
      builder: (context, child) {
        final chrome = _showTopChrome;
        final canvas = _readerTheme.surroundColorArgb;
        return SystemBarStyleScope(
          backgroundArgb: canvas,
          topBackgroundArgb:
              chrome ? AppSurfaceTone.elevated.toARGB32() : canvas,
          // ĐÁY: dải inset đáy do `ColoredBox` tô màu CANVAS (không phải
          // `elevated`), nên cả khi chrome hiện hay ẩn, pixel sau thanh điều
          // hướng vẫn là canvas — HUB rà đúng chỗ này.
          bottomBackgroundArgb: canvas,
          child: child!,
        );
      },
      // Scaffold dựng MỘT lần: đổi chrome chỉ đổi scope, không dựng lại viewer.
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    _syncChromeAutoHide();
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      body: Focus(
        // Phím tắt desktop (Wave 1.9). Đặt TRÊN viewer: TextField/Sheet
        // nhận key trước (chúng là nút focus sâu hơn) nên gõ chữ không bị
        // phím tắt nuốt — xem services/pdf_shortcuts.dart.
        autofocus: true,
        onKeyEvent: _handleShortcutKey,
        child:   Stack(
          children: [
            // PSRC-208: giữ PdfViewer sống dưới Offstage khi bật chế độ TT
            // để PdfDocument không bị dispose giữa chừng (tránh chỉ lấy được
            // 1 trang đã cache hoặc hỏng render khi quét OCR từ chế độ TT).
            Positioned.fill(
              child: Listener(
                onPointerMove: (_) => _controller.followPolicy.manualScroll(DateTime.now()),
                onPointerSignal: (_) => _controller.followPolicy.manualScroll(DateTime.now()),
                child: Offstage(
                  offstage: _controller.viewMode == PdfViewMode.textMode,
                  child: _buildSplitOrPdf(),
                ),
              ),
            ),
            if (_controller.viewMode == PdfViewMode.textMode)
              Positioned.fill(
                child: Listener(
                  onPointerMove: (_) => _controller.followPolicy.manualScroll(DateTime.now()),
                  onPointerSignal: (_) => _controller.followPolicy.manualScroll(DateTime.now()),
                  child: _buildTextMode(),
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showTopChrome,
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  offset: _showTopChrome ? Offset.zero : const Offset(0, -1.05),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: _showTopChrome ? 1 : 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PdfToolbar(
                          controller: _controller,
                          title: _title,
                          onUserInteraction: () => _showChrome(),
                          onShowAnnotations: _showAnnotationManager,
                          onOpenGrammarSettings: _openGrammarSettings,
                          writingMode: widget.writingMode,
                          onSendToWriting: _sendPdfToWriting,
                          onBatchSavePage: _openBatchSaveFromPage,
                          onOpenOcrSheet: () => _openOcrSheet(
                            initialScope:
                                _controller.viewMode == PdfViewMode.textMode
                                    ? PdfOcrScope.all
                                    : PdfOcrScope.currentPage,
                          ),
                          onSearch: _toggleSearch,
                          onShowToc: _openTocNavigator,
                          onJumpToPage: _showJumpToPageDialog,
                          onShowShortcuts: _showShortcutHelp,
                          onAskSara: _openSara,
                          readerThemeState: _readerTheme,
                          onShowReaderTheme: _showReaderThemeSheet,
                        ),
                        if (_searchOpen)
                          PdfSearchPanel(
                            searcher: _searcher,
                            initialQuery: _searchQuery,
                            initialIgnoreTones: _searchIgnoreTones,
                            onSearch: _runSearch,
                            onClose: _closeSearch,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              // SAFE-INSET-001: PDF reader là route toàn màn hình (KHÔNG có
              // bottomNavigationBar của shell) ⇒ phải tự chừa vùng thanh điều
              // hướng hệ thống, nếu không thanh TTS bị chìm dưới gesture bar.
              //
              // SAFE-EDGE-001 (HUB rà 2026-12-13): `BottomSafeArea` chỉ trả
              // `Padding` — nó KHÔNG tô nền. Trước đây dải inset đáy để lộ
              // viewer (trang PDF trắng) trong khi scope vẫn khai bề mặt đáy là
              // `elevated` ⇒ icon SÁNG trên nền trang TRẮNG = kém tương phản.
              // Nay dải đó được TÔ đúng màu canvas của chủ đề đọc ⇒ bề mặt khai
              // báo và bề mặt thật là một.
              child: ColoredBox(
                color: Color(_readerTheme.surroundColorArgb),
                child: BottomSafeArea(
                  child: Listener(
                    onPointerDown: (_) => _chromeAutoHide.poke(),
                    child: IgnorePointer(
                      ignoring: !_showBottomChrome,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 220),
                        offset:
                            _showBottomChrome ? Offset.zero : const Offset(0, 1.1),
                        curve: Curves.easeOutCubic,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: _showBottomChrome ? 1 : 0,
                          // Panel "Dịch màn hình" ghép TRÊN thanh TTS: cùng ẩn/hiện
                          // với chrome để không che nội dung khi đọc toàn màn hình.
                          // Chỉ ở chế độ xem trang — Text Mode có đường Read Mode
                          // đầy đủ hơn (PLAN-035 · XLAT-SCR-001).
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_controller.pageTranslatePanelVisible &&
                                  _controller.viewMode == PdfViewMode.pdfView)
                                PdfPageTranslatePanel(
                                  controller: _controller,
                                  onOpenInReadMode: _loadCurrentPageIntoReadMode,
                                ),
                              PdfTtsBar(
                                controller: _controller,
                                // SAFE-EDGE-001: dock ngoài ĐÃ là `BottomSafeArea`
                                // ⇒ thanh không được cộng `padding.bottom` lần nữa.
                                insetBottom: false,
                                onUserInteraction: () => _showChrome(),
                                showWordlistPanel: _showWordlistPanel,
                                onToggleWordlist: () {
                                  _showChrome();
                                  setState(
                                    () => _showWordlistPanel = !_showWordlistPanel,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_controller.hasSelection)
              Positioned(
                // Neo vào safe area + chiều cao thật của thanh chrome thay vì
                // số đo cứng 92/20 (khi chrome ẩn, thanh chọn đè lên FAB).
                // SAFE-EDGE-001: dùng helper để nhất quán (nav bar + clamp,
                // và không cộng đúp nếu sau này dock đổi cách chừa).
                bottom: bottomInsetOffset(
                  context,
                  _showBottomChrome ? 84 : 16,
                ),
                left: 16,
                right: 16,
                child: _SelectionBar(
                  controller: _controller,
                  onSaveNote: _saveSelectionAsAnnotation,
                  onHighlight: _highlightSelection,
                  onOpenTextStudio: _openSelectedInTextStudio,
                  onAskSara: _openSara,
                  writingMode: widget.writingMode,
                ),
              ),
            ReaderMascotDock(
              // Selection and translation get priority over the companion.
              obscured: MediaQuery.viewInsetsOf(context).bottom > 0 ||
                  _controller.hasSelection ||
                  _controller.pageTranslatePanelVisible || _searchOpen ||
                  _showWordlistPanel || widget.writingMode,
              bottom: _showBottomChrome ? 112 : 12,
              top: _showTopChrome ? 112 : 12,
              onTap: _openSara,
            ),
            // Legend marker "từ đã lưu" — chỉ khi BẬT (READ-630-03)
            if (_controller.showRecallMarkers &&
                _controller.viewMode == PdfViewMode.pdfView)
              Positioned(
                left: 12,
                bottom: bottomInsetOffset(context, 88),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RecallLegendSwatch(color: AppColors.success, label: 'đã lưu'),
                      _RecallLegendSwatch(color: AppColors.warning, label: 'ghi chú'),
                      _RecallLegendSwatch(color: AppColors.danger, label: 'đến kỳ ôn'),
                    ],
                  ),
                ),
              ),
          ],
        )
      ),

      floatingActionButton: null,
    );
  }

  // ── PDF View Mode ──────────────────────────────────────

  Widget _buildSplitOrPdf() {
    return PdfReaderViewportShell(
      showSidePanel: _showWordlistPanel,
      viewer: _buildPdfMode(),
      sidePanel: PdfWordlistPanel(pdfFileName: pdfBaseName(widget.pdfPath)),
    );
  }

  Widget _buildPdfMode() {
    // AUDIT-1.21.0 #4: file mất/hỏng ⇒ nói rõ, KHÔNG dựng viewer để PDFium
    // ném `FPDF_ER_FILE:2` (màn đỏ / văng app khi mở từ «Gần đây»).
    final issue = _preflightIssue;
    if (issue != null && issue != PdfOpenIssue.none) {
      return _buildError(pdfOpenIssueMessage(context, issue));
    }
    final error = _controller.errorMessage;
    if (error != null) {
      return _buildError(pdfFriendlyError(context, error));
    }

    return PdfViewer.file(
      widget.pdfPath,
      controller: _pdfViewerController,
      params: PdfViewerParams(
        // Chủ đề đọc đổi NỀN QUANH TRANG (canvas của viewer). `backgroundColor`
        // nằm trong doChangesRequireReload của pdfrx nên đây là phần tự vẽ lại.
        backgroundColor: Color(_readerTheme.surroundColorArgb),
        // BÔI ĐEN CHỮ: trước đây selection của viewer KHÔNG hề được nối vào
        // controller (`setSelection` chỉ được gọi ở Text Mode) → 6 hành động
        // trên SelectionBar vô dụng ở chế độ PDF. Nay lấy trực tiếp từ pdfrx;
        // callback đã được viewer debounce 300 ms nên kéo handle không gây bão
        // rebuild.
        textSelectionParams: PdfTextSelectionParams(
          onTextSelectionChange: _onViewerTextSelection,
        ),
        // CHẠM: một chạm = tra từ, giữ (long-press) = chọn từ. Không còn
        // GestureDetector phủ kín trang chặn pan/zoom/selection của viewer.
        onGeneralTap: _onViewerTap,
        // TÌM KIẾM + MỤC LỤC (Wave 1). `onViewerReady` mới là lúc document chắc
        // chắn đã attach vào controller ⇒ tạo searcher và đọc outline ở đây.
        onViewerReady: _onViewerReady,
        // pdfrx tự tô sáng kết quả khớp qua paint callback: không cần overlay
        // riêng, và vùng khớp nằm ĐÚNG theo charRects của structured text.
        pagePaintCallbacks: _pagePaintCallbacks(),
        matchTextColor: AppColors.warning.withValues(alpha: 0.35),
        activeMatchTextColor: AppColors.warning.withValues(alpha: 0.60),
        loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(TabPalette.read.color),
                ),
                SizedBox(height: 16),
                Text('Đang mở PDF...', style: TextStyle(color: Colors.white70)),
              ],
            ),
          );
        },

        // Callback khi document load xong. `onDocumentLoaded` là Future: phải
        // chờ nó đọc xong trang-của-phiên-trước (Hive) rồi mới quyết định nhảy
        // trang, nếu không viewer vẽ trang 1 trong khi dữ liệu nói trang 87.
        onDocumentChanged: (document) async {
          if (document == null) return;
          await _controller.onDocumentLoaded(document);
          if (!mounted) return;
          final pageCount = document.pages.length;
          final targetPage = resolvePdfInitialPage([
            widget.initialPageIndex,
            widget.initialFocusContext?.pageIndexHint,
            _controller.initialPageToRestore,
          ], pageCount);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (targetPage != null && targetPage != _controller.currentPage) {
                _pdfViewerController.goToPage(
                  pageNumber: targetPage + 1,
                  duration: Duration.zero,
                );
                _controller.onPageChanged(targetPage);
              }
              if (widget.initialFocusContext != null) {
                _controller.showFocusCueForContext(
                  widget.initialFocusContext!,
                  fallbackWord: widget.initialFocusWord,
                );
              } else if (widget.initialFocusWord != null &&
                  widget.initialFocusWord!.trim().isNotEmpty) {
                _controller.showFocusCueForWord(widget.initialFocusWord!);
              }
            });
          _showChrome();
        },

        // Per-page overlay builder
        pageOverlaysBuilder: (context, pageRect, page) {
          final pageIndex = page.pageNumber - 1;
          final words = _controller.getWordsForPage(pageIndex);
          final annotations = _controller.annotationsForPage(pageIndex);
          final cuePage = _controller.ttsCuePageIndex;
          final ttsRects = (cuePage == null || cuePage == pageIndex)
              ? _controller.ttsCueRects
              : const <Rect>[];

          return [
            // Layer 1: Word highlight / recall / focus cue / câu đang đọc
            if ((_controller.colorMode != ColorMode.none ||
                    _controller.focusWordCue != null ||
                    _controller.focusRectCue != null ||
                    _controller.focusTextStartOffsetCue != null ||
                    _controller.showRecallMarkers ||
                    ttsRects.isNotEmpty) &&
                (words.isNotEmpty ||
                    _controller.focusRectCue != null ||
                    ttsRects.isNotEmpty))
              Positioned.fill(
                child: IgnorePointer(
                  child: PdfWordOverlay(
                    words: words,
                    pageIndex: pageIndex,
                    colorMode: _controller.colorMode,
                    grammarSettings: _controller.grammarSettings,
                    grammarPalette: _controller.activeGrammarPalette,
                    page: page,
                    speakingWord: _controller.currentSpeakingWord,
                    focusWordCue: _controller.focusWordCue,
                    focusRectCue: _controller.focusRectCue,
                    focusPageIndexCue: _controller.focusPageIndexCue,
                    focusTextStartOffsetCue:
                        _controller.focusTextStartOffsetCue,
                    focusTextEndOffsetCue:
                        _controller.focusTextEndOffsetCue,
                    showRecallMarkers: _controller.showRecallMarkers,
                    ttsCueRects: ttsRects,
                  ),
                ),
              ),

            // Layer 2: Annotations
            if (annotations.isNotEmpty)
              Positioned.fill(
                child: PdfAnnotationLayer(
                  annotations: annotations,
                  page: page,
                  onAnnotationTap: (ann) =>
                      PdfAnnotationSheet.show(context, ann, _controller),
                ),
              ),

          ];
        },

        // Page changed callback
        onPageChanged: (pageNumber) {
          if (pageNumber != null) {
            _controller.onPageChanged(pageNumber - 1);
          }
        },

        // Viewer layout
        layoutPages: (pages, params) {
          // Single page scroll (vertical)
          final height = pages.fold(
            0.0,
            (prev, page) => prev + page.height + params.margin,
          );
          return PdfPageLayout(
            pageLayouts: pages.mapIndexed((i, page) {
              final y = pages
                  .take(i)
                  .fold(0.0, (prev, p) => prev + p.height + params.margin);
              return Rect.fromLTWH(0, y, page.width, page.height);
            }).toList(),
            documentSize: Size(pages.first.width, height),
          );
        },
      ),
    );
  }

  // ── Text Mode ──────────────────────────────────────────

  Widget _buildTextMode() {
    if (_controller.isExtractingText) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation(TabPalette.read.color),
            ),
            SizedBox(height: 16),
            Text('Đang trích xuất văn bản...',
                style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    if (_controller.extractedFullText.isEmpty) {
      // PDF scan: extract-by-code trả rỗng — trước đây là ngõ cụt. Giờ có nút
      // quét OCR (mặc định TOÀN BỘ tài liệu) ngay tại chỗ (PLAN-035 ·
      // PDF-OCR-002). Desktop/web không có ML Kit → ẩn nút, giữ nguyên thông
      // báo (cùng rule với mọi nút OCR khác).
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Không thể trích xuất text từ PDF này.\nCó thể là PDF scan (hình ảnh).',
              style: TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            if (OcrService.instance.isAvailable) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () =>
                    _openOcrSheet(initialScope: PdfOcrScope.all),
                style: FilledButton.styleFrom(
                  backgroundColor: TabPalette.read.color,
                  foregroundColor: const Color(0xFF06222A),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
                icon: const Icon(Icons.document_scanner_outlined, size: 18),
                label: Text(
                  context.uiText('Quét OCR tài liệu này'),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        // SAFE-EDGE-001: dùng `systemTopInset` (viewPadding) — `padding.top` ở
        // route toàn màn hình có thể = 0 khi thanh trạng thái đang ẩn, và 116
        // là số cứng của tầng dưới; một nguồn duy nhất cho inset đỉnh.
        top: widget.writingMode ? systemTopInset(context) + 116 : 64,
        // SAFE-INSET-001: 84 là chiều cao dock; cộng thêm inset hệ thống để
        // nội dung không bị thanh điều hướng che ở route toàn màn hình.
        bottom: bottomInsetOffset(context, 84),
      ),
      child: Column(
        children: [
          // Banner thông báo Text Mode
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFF1A237E),
            child: Row(
              children: [
                Icon(
                  widget.writingMode ? Icons.edit_square : Icons.text_fields,
                  color: widget.writingMode
                      ? const Color(0xFF80DEEA)
                      : Colors.blue,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.writingMode
                        ? 'Nguồn cho Viết — bôi chọn một đoạn hoặc dùng toàn bộ PDF'
                        : 'Chế độ văn bản — toàn bộ tính năng highlight & TTS',
                    style: TextStyle(
                      color: widget.writingMode
                          ? const Color(0xFF80DEEA)
                          : Colors.blue,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (OcrService.instance.isAvailable)
                  TextButton.icon(
                    onPressed: () =>
                        _openOcrSheet(initialScope: PdfOcrScope.all),
                    icon: const Icon(Icons.document_scanner_outlined, size: 14),
                    label: Text(
                      context.uiText('Quét OCR'),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                TextButton(
                  onPressed: widget.writingMode
                      ? _sendExtractedPdfToWriting
                      : _loadIntoReadMode,
                  child: Text(
                    widget.writingMode
                        ? 'Đưa toàn bộ vào Viết →'
                        : 'Mở trong Read Mode →',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),

          // Text content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: SelectableText(
                _controller.extractedFullText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  height: 1.7,
                  letterSpacing: 0.2,
                ),
                onSelectionChanged: (selection, cause) {
                  if (selection.baseOffset == selection.extentOffset) return;
                  final base = selection.baseOffset < selection.extentOffset
                      ? selection.baseOffset
                      : selection.extentOffset;
                  final extent = selection.baseOffset < selection.extentOffset
                      ? selection.extentOffset
                      : selection.baseOffset;
                  final text = _controller.extractedFullText
                      .substring(base, extent);
                  if (text.trim().isNotEmpty) {
                    // Rect.zero ở đây từng là nguồn gốc highlight "mở ra không
                    // thấy gì": Text Mode chỉ có offset trong chuỗi gộp, nên
                    // controller phải tự dò lại trang + rect (xem
                    // resolveTextModeSelectionToPage).
                    _controller.applyTextModeSelection(
                      text: text,
                      startOffset: base,
                      endOffset: extent,
                    );
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tô sáng nhanh: một chạm, không dialog — rồi mới bật menu ghi chú nếu
  /// người dùng muốn thêm lời bình (đúng thứ tự thao tác của ReadEra).
  Future<void> _highlightSelection() async {
    final annotation = await _controller.addAnnotationFromSelection(note: '');
    if (!mounted || annotation == null) return;
    HapticFeedback.lightImpact();
    _controller.clearSelection();
    _showChrome();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('🖍 Đã tô sáng · chạm để ghi chú thêm')),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: context.uiText('Ghi chú'),
          onPressed: () => PdfAnnotationSheet.show(context, annotation, _controller),
        ),
      ),
    );
  }

  Future<void> _saveSelectionAsAnnotation() async {
    final selectedText = _controller.selectedText?.trim() ?? '';
    if (selectedText.isEmpty) return;

    final noteCtrl = TextEditingController();
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppSurfaceTone.modal,
          title: const Text('Ghi chú cho đoạn chọn'),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText('"$selectedText"'),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontStyle: FontStyle.italic,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 4,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: context.uiText('Nhập ghi chú / bản dịch / insight...'),
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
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
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Lưu ghi chú'),
            ),
          ],
        );
      },
    );

    if (shouldSave != true || !mounted) return;
    await _controller.addAnnotationFromSelection(note: noteCtrl.text);
    if (!mounted) return;
    _controller.clearSelection();
    _showChrome();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📝 Đã lưu ghi chú cho đoạn chọn'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openSelectedInTextStudio() {
    final selectedText = _controller.selectedText?.trim() ?? '';
    if (selectedText.isEmpty) return;

    if (widget.writingMode) {
      context.read<TextProvider>().loadWritingSource(
            selectedText,
            title: 'PDF đoạn chọn · ${_title.replaceAll('.pdf', '')}',
            task: WritingTaskType.rewrite,
            kind: WritingSourceKind.pdf,
            sourceLabel: _title,
            isExcerpt: true,
          );
      Navigator.of(context).pop();
      return;
    }

    context.read<TextProvider>().loadFromString(
          selectedText,
          title: context.uiText(
            'PDF đoạn chọn · ${_title.replaceAll('.pdf', '')}',
          ),
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Đã mở đoạn chọn trong Text Studio'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _sendPdfToWriting() async {
    _showChrome();
    await _controller.switchToTextMode();
    if (!mounted) return;
    _sendExtractedPdfToWriting();
  }

  void _sendExtractedPdfToWriting() {
    final text = _controller.extractedFullText.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể lấy chữ từ PDF này. File có thể chỉ chứa ảnh scan.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    context.read<TextProvider>().loadWritingSource(
          text,
          title: _title.replaceAll('.pdf', ''),
          task: WritingTaskType.summary,
          kind: WritingSourceKind.pdf,
          sourceLabel: _title,
        );
    Navigator.of(context).pop();
  }

  void _showAnnotationManager() {
    showAppGlassModalSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (context) => SafeArea(
        top: false,
        child: _PdfAnnotationManager(
          controller: _controller,
          title: _title,
        ),
      ),
    );
  }

  /// READ-630-04: lưu hàng loạt từ trang hiện tại
  Future<void> _openBatchSaveFromPage() async {
    _showChrome();
    final text = await _controller.extractCurrentPageText();
    if (!mounted) return;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không trích xuất được text từ trang này.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await SelectionSaveSheet.show(
      context,
      text: text,
      sourceLabel: _title,
      sourceDetail: 'trang ${_controller.currentPage + 1}',
      contextBuilder: (sample) => VocabContext.fromPdf(
        fileName: pdfBaseName(widget.pdfPath),
        page: _controller.currentPage + 1,
        pageIndexHint: _controller.currentPage,
        surroundingText: sample,
        pdfPath: widget.pdfPath,
        anchorText: sample,
      ),
    );
  }

  Future<void> _openGrammarSettings() async {
    await _controller.refreshGrammarPresetLibrary();
    await GrammarQuickSettingsSheet.show(
      context,
      title: 'PDF Reader · Từ loại chuyên sâu',
      settings: _controller.grammarSettings,
      palette: _controller.activeGrammarPalette,
      activePreset: _controller.activeGrammarPreset,
      presets: _controller.availableGrammarPresets,
      onToggleEnabled: (value) => _controller.setGrammarHighlightEnabled(value),
      onSelectPreset: (id) => _controller.applyGrammarPreset(id),
      onSaveCurrentAsPreset: (name, description) =>
          _controller.saveCurrentGrammarPreset(
        name: name,
        description: description,
      ),
      onRestorePreviousPreset: () => _controller.restorePreviousGrammarPreset(),
      onToggleAdvancedMode: (value) => _controller.setGrammarAdvancedControls(value),
      onSelectPalette: (id) => _controller.setGrammarPalette(id),
      onSelectStyle: (style) => _controller.setGrammarHighlightStyle(style),
      onToggleCategory: (category) => _controller.toggleGrammarCategory(category),
      onToggleLegend: (visible) => _controller.setGrammarLegendVisible(visible),
      onShowAllCategories: () => _controller.showAllGrammarCategories(),
    );
  }

  /// Load toàn bộ text vào TextProvider → navigate to Read Mode
  void _loadIntoReadMode() {
    if (_controller.extractedFullText.isEmpty) return;

    final textProvider = context.read<TextProvider>();
    textProvider.loadFromString(
      _controller.extractedFullText,
      title: _title.replaceAll('.pdf', ''),
    );

    // Pop back → Read Mode tab sẽ hiển thị nội dung
    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('✅ Đã load "$_title" vào Text Studio')),
        backgroundColor: TabPalette.read.color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// Panel "Dịch màn hình" → mở TRANG HIỆN TẠI trong Read Mode để dùng trọn
  /// bộ translateAll + display mode đã có (khác `_loadIntoReadMode` là toàn
  /// tài liệu — trang đang đọc thường là thứ user vừa xem bản dịch).
  Future<void> _loadCurrentPageIntoReadMode() async {
    _showChrome();
    final text = await _controller.extractCurrentPageText();
    if (!mounted) return;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Không trích xuất được text từ trang này.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    context.read<TextProvider>().loadFromString(
          text,
          title: context.uiText(
            '$_title · trang ${_controller.currentPage + 1}',
          ),
        );
    Navigator.pop(context);
  }

  /// Mở sheet chọn phạm vi quét OCR (PLAN-035 · PDF-OCR-002).
  Future<void> _openOcrSheet({
    PdfOcrScope initialScope = PdfOcrScope.currentPage,
  }) async {
    _showChrome();
    if (!OcrService.instance.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('OCR chỉ chạy trên Android/iOS')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final request = await PdfOcrSheet.show(
      context,
      controller: _controller,
      initialScope: initialScope,
    );
    if (!mounted || request == null) return;
    await runPdfOcrBatchFlow(
      context: context,
      controller: _controller,
      request: request,
    );
  }

  // ── Viewer tương tác: chạm & chọn chữ ───────────────────
  //
  // Trước đây mọi tương tác đi qua một `GestureDetector` phủ kín TỪNG TRANG
  // (layer 3 trong pageOverlaysBuilder). Hệ quả: nó ăn mất long-press mà pdfrx
  // dùng để BẮT ĐẦU selection trên màn cảm ứng, và nó nằm trên viewer nên
  // pan/zoom cũng nặng tay. pdfrx có `onGeneralTap` đúng cho việc này —
  // chạm thì mình giữ, còn lại trả `false` để viewer xử lý như thiết kế.

  /// Một chạm: vào từ → sheet tra cứu; vào nền → bật/tắt chrome; vào vùng đang
  /// chọn → giữ nguyên menu để người dùng kịp bấm hành động.
  bool _onViewerTap(
    BuildContext context,
    PdfViewerController controller,
    PdfViewerGeneralTapHandlerDetails details,
  ) {
    if (details.type != PdfViewerGeneralTapType.tap) {
      // double tap = zoom, long press = chọn từ: mặc cho viewer làm.
      return false;
    }
    if (details.tapOn == PdfViewerPart.selectedText) return true;

    final target = _wordTapTargetAt(details.documentPosition);
    if (target != null) {
      if (!_controller.hasWordDataForPage(target.pageIndex)) {
        // Page extraction and a fast tap can race. Queue the tap behind the
        // word-position load instead of dropping it as a background tap.
        unawaited(_loadAndOpenWordAt(context, target));
        return true;
      }
      final hit = _hitTestWordAt(target, _controller.getWordsForPage(target.pageIndex));
      if (_openWordHit(context, hit)) return true;
    }
    if (_controller.hasSelection) {
      _controller.clearSelection();
      return true;
    }
    _toggleChromeVisibility();
    return true;
  }

  /// Converts a document-space tap into the local coordinates used by
  /// `PdfWordInfo.bounds`. Capture the page-local point before async loading so
  /// scrolling/zooming cannot redirect the pending tap to a different word.
  _PdfWordTapTarget? _wordTapTargetAt(Offset documentPoint) {
    final doc = _controller.document;
    if (doc == null || !_pdfViewerController.isReady) return null;
    PdfPageLayout layout;
    try {
      layout = _pdfViewerController.layout;
    } catch (_) {
      return null;
    }
    final count = layout.pageLayouts.length < doc.pages.length
        ? layout.pageLayouts.length
        : doc.pages.length;
    for (var index = 0; index < count; index++) {
      final pageRect = layout.pageLayouts[index];
      if (!pageRect.contains(documentPoint)) continue;
      return (
        pageIndex: index,
        page: doc.pages[index],
        pageViewSize: pageRect.size,
        localPoint: documentPoint - pageRect.topLeft,
      );
    }
    return null;
  }

  PdfWordHit? _hitTestWordAt(
    _PdfWordTapTarget target,
    List<PdfWordInfo> words,
  ) => hitTestWord(
        words,
        point: target.localPoint,
        pageWidth: target.page.width,
        pageHeight: target.page.height,
        pageViewSize: target.pageViewSize,
      );

  Future<void> _loadAndOpenWordAt(
    BuildContext context,
    _PdfWordTapTarget target,
  ) async {
    final document = _controller.document;
    final words = await _controller.ensureWordsForPage(target.pageIndex);
    if (!mounted || !context.mounted ||
        !identical(document, _controller.document)) {
      return;
    }
    _openWordHit(context, _hitTestWordAt(target, words));
  }

  bool _openWordHit(BuildContext context, PdfWordHit? hit) {
    if (hit == null || hit.word.text.trim().length <= 1) return false;
    _showChrome();
    HapticFeedback.selectionClick();
    PdfWordTapSheet.show(context, hit.word, _controller);
    return true;
  }

  void _onViewerTextSelection(PdfTextSelection selection) {
    if (!selection.hasSelectedText) {
      if (_controller.selectionSource == PdfSelectionSource.viewer) {
        _controller.clearSelection(alsoClearViewer: false);
      }
      return;
    }
    unawaited(_syncViewerSelection(selection));
  }

  Future<void> _syncViewerSelection(PdfTextSelection selection) async {
    try {
      final text = await selection.getSelectedText();
      final ranges = await selection.getSelectedTextRanges();
      if (!mounted) return;
      if (text.trim().isEmpty || ranges.isEmpty) {
        _controller.clearSelection(alsoClearViewer: false);
        return;
      }
      _controller.applyViewerSelection(
        text: text,
        fragments: [
          for (final range in ranges)
            if (range.text.trim().isNotEmpty)
              PdfSelectionFragment(
                pageIndex: range.pageNumber - 1,
                startOffset: range.start,
                endOffset: range.end,
                // `PdfRect` (top > bottom) chép nguyên vào `Rect` — đúng quy
                // ước dùng chung với `PdfWordInfo.bounds` và
                // `VocabContext.rectHint`; việc lật trục chỉ xảy ra lúc vẽ.
                bounds: Rect.fromLTRB(
                  range.bounds.left,
                  range.bounds.top,
                  range.bounds.right,
                  range.bounds.bottom,
                ),
              ),
        ],
      );
      _showChrome();
    } catch (e) {
      debugPrint('PdfReaderScreen: selection sync error: $e');
    }
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text('Không thể mở PDF',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(message,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: TabPalette.read.color,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Quay lại'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Selection Action Bar ──────────────────────────────────

class _SelectionBar extends StatelessWidget {
  final PdfReaderController controller;
  final VoidCallback onSaveNote;
  final VoidCallback onHighlight;
  final VoidCallback onOpenTextStudio;
  final VoidCallback onAskSara;
  final bool writingMode;

  const _SelectionBar({
    required this.controller,
    required this.onSaveNote,
    required this.onHighlight,
    required this.onOpenTextStudio,
    required this.onAskSara,
    required this.writingMode,
  });

  @override
  Widget build(BuildContext context) {
    final existing = context.watch<VocabularyProvider>().findByWord(
          controller.selectedText?.trim() ?? '',
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFF1A237E),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.uiText('"${controller.selectedText}"'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SelectionIconButton(
                    icon: Icons.chat_bubble_outline,
                    color: AppColors.textSecondary,
                    tooltip: 'Sara',
                    onTap: onAskSara,
                  ),
                  _SelectionIconButton(
                    icon: Icons.menu_book,
                    color: Colors.lightBlueAccent,
                    tooltip: context.uiText('Tra từ điển'),
                    onTap: () => openDictionarySelection(context,
                        controller.selectedText ?? '', source: 'pdf'),
                  ),
                  if (existing != null)
                    _SelectionIconButton(
                      icon: Icons.history_edu_outlined,
                      color: const Color(0xFFB9F6CA),
                      tooltip: context.uiText('Xem ghi chú đã lưu trước đó'),
                      onTap: () => showAppGlassModalSheet<void>(
                            context: context,
                            backgroundColor: AppSurfaceTone.modal,
                            // isScrollControlled = TẮT: sheet tự co theo nội dung,
                            // không trôi lấp toàn màn hình và không che nội dung sách.
                            isScrollControlled: false,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                            ),
                            builder: (_) => SafeArea(
                              top: false,
                              child: _SavedWordRecallSheet(entry: existing),
                            ),
                          ),
                    ),
                  if (existing != null) const SizedBox(width: 2),
                  _SelectionIconButton(
                    icon: Icons.format_paint,
                    color: AppColors.warning,
                    tooltip: context.uiText('Tô sáng đoạn chọn'),
                    onTap: onHighlight,
                  ),
                  _SelectionIconButton(
                    icon: Icons.note_add_outlined,
                    color: Colors.amber,
                    tooltip: context.uiText('Ghi chú đoạn chọn'),
                    onTap: onSaveNote,
                  ),
                  _SelectionIconButton(
                    icon: writingMode ? Icons.edit_square : Icons.text_snippet_outlined,
                    color: Colors.cyan,
                    tooltip: writingMode
                        ? 'Dùng đoạn này cho bài Viết lại ý'
                        : 'Mở trong Text Studio',
                    onTap: onOpenTextStudio,
                  ),
                  _SelectionIconButton(
                    icon: Icons.bookmark_add,
                    color: AppColors.success,
                    tooltip: context.uiText('Lưu vào WordList (chủ đề + ngôn ngữ)'),
                    onTap: () {
                      final text = controller.selectedText?.trim() ?? '';
                      if (text.isEmpty) return;
                      SelectionSaveSheet.show(
                        context,
                        text: text,
                        sourceLabel: pdfBaseName(controller.pdfPath),
                        sourceDetail: 'trang ${controller.currentPage + 1}',
                        contextBuilder: (sample) =>
                            controller.buildSelectionContext(sample),
                      );
                    },
                  ),
                  _SelectionIconButton(
                    icon: Icons.volume_up,
                    color: Colors.blue,
                    tooltip: context.uiText('Đọc'),
                    onTap: controller.speakSelectedText,
                  ),
                  _SelectionIconButton(
                    icon: Icons.psychology,
                    color: Colors.purple,
                    tooltip: context.uiText('Lưu vào Vườn Nhớ'),
                    onTap: () {
                      controller.saveSelectedTextToMemory();
                      controller.clearSelection();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('✅ Đã lưu vào Vườn Nhớ'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          _SelectionIconButton(
            icon: Icons.close,
            color: Colors.grey,
            tooltip: context.uiText('Đóng'),
            onTap: controller.clearSelection,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class _SelectionIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  const _SelectionIconButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: color, size: size),
      onPressed: onTap,
      tooltip: context.uiText(tooltip),
      constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
      padding: EdgeInsets.zero,
    );
  }
}

class _SavedWordRecallSheet extends StatefulWidget {
  final WordEntry entry;

  const _SavedWordRecallSheet({required this.entry});

  @override
  State<_SavedWordRecallSheet> createState() => _SavedWordRecallSheetState();
}

class _SavedWordRecallSheetState extends State<_SavedWordRecallSheet> {
  bool _expanded = false;

  DifficultyLevel? get _difficulty => widget.entry.userDifficulty;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final latestContext = entry.latestContext;
    final phonetic = (entry.phonetic ?? '').trim();
    final meaning = (entry.meaning ?? '').trim();
    final note = (entry.personalNotes ?? '').trim();
    final hasDetail = note.isNotEmpty || latestContext != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Header: từ + phát âm ────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.word,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (phonetic.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            phonetic,
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          if ((entry.phoneticSource ?? '').isNotEmpty) ...[
                            const SizedBox(width: 6),
                            IpaSourceChip(source: entry.phoneticSource!),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    // Tags: loại từ + độ khó
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _RecallTag(
                          label: entry.vocabType.label(context),
                          color: entry.vocabType.color,
                        ),
                        if (_difficulty != null)
                          _RecallTag(
                            label: _difficulty!.label,
                            color: _difficulty!.color,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Nghĩa (compact, maxLines 2, expand/collapse) ───
          if (meaning.isNotEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                meaning,
                maxLines: _expanded ? null : 2,
                overflow: _expanded ? null : TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  context.uiText(_expanded ? 'Thu gọn' : 'Xem thêm'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: const Color(0xFF64B5F6),
                  ),
                ),
              ),
            ),
          ],

          // ── Ghi chú (collapse) ──────────────────────────────
          if (note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              note,
              maxLines: _expanded ? null : 2,
              overflow: _expanded ? null : TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFFB9F6CA),
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          // ── Ngữ cảnh gần nhất (collapse) ────────────────────
          if (latestContext != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.history_edu_outlined,
                    size: 14, color: Colors.grey[400]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText('Ngữ cảnh gần nhất'),
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              latestContext.surroundingText,
              maxLines: _expanded ? null : 3,
              overflow: _expanded ? null : TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.grey[400],
                fontStyle: FontStyle.italic,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],

          const SizedBox(height: 16),

          // ── Hành động ───────────────────────────────────────
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                UnifiedKnowledgeSheet.show(context, word: entry);
              },
              icon: const Icon(Icons.hub_outlined, size: 18),
              label: const Text('Mở hồ sơ tri thức hợp nhất'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF64B5F6),
                side: BorderSide(
                  color: const Color(0xFF64B5F6).withValues(alpha: 0.35),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip nhỏ cho thẻ recall (loại từ / độ khó).
class _RecallTag extends StatelessWidget {
  final String label;
  final Color color;

  const _RecallTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MiniRecallBadge extends StatelessWidget {
  final String label;

  const _MiniRecallBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.uiText(label),
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _PdfAnnotationManager extends StatelessWidget {
  final PdfReaderController controller;
  final String title;

  const _PdfAnnotationManager({
    required this.controller,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final annotations = List<PdfAnnotation>.from(controller.annotations)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Ghi chú PDF',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey[400], height: 1.45),
            ),
            const SizedBox(height: 12),
            Text(
              context.uiText('${annotations.length} ghi chú đã lưu'),
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
            const SizedBox(height: 12),
            // B1+B2 (Wave 2): công sức đánh dấu phải ra khỏi được cái máy này,
            // và phải nhập lại được ở máy khác — nên để ngay trong bảng quản lý,
            // không giấu sau menu.
            PdfReaderExportRow(controller: controller),
            const SizedBox(height: 12),
            Expanded(
              child: annotations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.note_alt_outlined,
                              size: 42, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            'Chưa có ghi chú nào',
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Long-press một từ trên PDF hoặc ghi chú từ đoạn chọn ở Text Mode.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey[600],
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: annotations.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                      itemBuilder: (context, index) {
                        final ann = annotations[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          leading: ann.type == AnnotationType.bookmark
                              ? const Icon(Icons.bookmark,
                                  color: Color(0xFF64B5F6), size: 18)
                              : Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: ann.color,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                          title: Text(
                            context.uiText('Trang ${ann.pageIndex + 1}'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                ann.selectedText.isEmpty
                                    ? context.uiText('Đánh dấu trang')
                                    : ann.selectedText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey[300],
                                  fontStyle: FontStyle.italic,
                                  height: 1.4,
                                ),
                              ),
                              if ((ann.note ?? '').trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  ann.note!.trim(),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.amber[100],
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_note_rounded,
                                color: Colors.white54),
                            tooltip: context.uiText('Sửa / xoá'),
                            onPressed: () {
                              Navigator.pop(context);
                              PdfAnnotationSheet.show(context, ann, controller);
                            },
                          ),
                          // Chạm vào dòng = ĐẾN CHỖ NÓ (reader chuẩn: danh sách
                          // ghi chú là mục lục để nhảy, không phải hộp thoại).
                          onTap: () {
                            Navigator.pop(context);
                            controller.revealAnnotation(ann);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Recall legend (READ-630-03) ───────────────────────────
class _RecallLegendSwatch extends StatelessWidget {
  final Color color;
  final String label;

  const _RecallLegendSwatch({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: color, width: 1.2),
            ),
          ),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

// Iterable extension
extension _IterableIndexed<T> on Iterable<T> {
  Iterable<R> mapIndexed<R>(R Function(int index, T item) f) sync* {
    int i = 0;
    for (final item in this) {
      yield f(i++, item);
    }
  }
}
