// lib/screens/read_mode/read_mode_screen.dart
// Thêm tracking tiến độ đọc vào code hiện tại
import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../features/grammar/grammar.dart';
import '../../features/ocr/ocr_flow.dart';
import '../../features/tipitaka/services/db_service.dart';
import '../../features/translation/role_swap_controls.dart';
import '../../features/translation/translation_toolbar.dart';
import '../../models/color_mode.dart';
import '../../models/ipa_display_mode.dart';
import '../../models/learning_activity.dart';
import '../../models/read_chrome_layout.dart';
import '../../models/read_content_source.dart';
import '../../providers/player_provider.dart';
import '../../providers/text_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../../services/learning_activity_service.dart';
import '../../services/read_chrome_layout_store.dart';
import '../../services/storage_service.dart';
import 'controllers/read_mode_controller.dart';
import 'models/recent_file.dart';
import 'services/read_line_hint_service.dart';
import 'services/playback_controller.dart';
import 'services/read_auto_scroll_policy.dart';
import 'services/read_background_resolver.dart';
import 'services/recent_files_service.dart';
import 'services/word_range_selection.dart';
import 'widgets/read_line_hint.dart';
import 'widgets/collapsible_bottom_controls.dart';
import 'widgets/empty_state_widget.dart';
import 'widgets/ipa_legend_strip.dart';
import 'widgets/read_bottom_bar.dart';
import 'widgets/read_bottom_dock.dart';
import 'widgets/read_focus_view.dart';
import 'widgets/read_source_picker.dart';
import 'widgets/read_text_action_hooks.dart';
import 'widgets/read_top_bar.dart';
import 'widgets/smart_playback_bar.dart';
import 'widgets/text_line_widget.dart';
import 'widgets/word_mini_pop.dart';
import '../../features/docx_reader/docx_layout_backends.dart';
import '../../features/docx_reader/docx_layout_settings.dart';
import '../../features/docx_reader/docx_open_seam.dart';
import '../../core/theme/tab_palette.dart';
import '../../utils/system_insets.dart';
class ReadModeScreen extends StatefulWidget {
  final RecentFile? currentFile;

  /// Nguồn nội dung được chọn sẵn cho source picker (I4U-READ-UX-001).
  ///
  /// Mặc định [ReadContentSource.document] để giữ hành vi hiện có: màn hình
  /// vẫn hiển thị tài liệu đang mở (`currentFile`/`TextProvider`) như trước
  /// khi chưa có tham số này.
  final ReadContentSource initialSource;

  /// Gọi mỗi khi người dùng đổi nguồn trong source picker. Optional — nơi
  /// gọi có thể bỏ qua nếu chưa cần theo dõi lựa chọn nguồn.
  final ValueChanged<ReadContentSource>? onSourceChanged;

  /// Hợp đồng điều hướng tới `TextLibraryDrawer` / `WebReaderScreen` /
  /// `TipitakaLibraryScreen` cho integration agent nối dây. Để trống an
  /// toàn: source picker vẫn đổi trạng thái hiển thị, chỉ là chưa mở được
  /// màn hình nguồn thật.
  final ReadSourceCallbacks sourceCallbacks;

  /// Điểm móc cho 4 hành động theo ngữ cảnh khi có text được chọn: Dịch /
  /// Ngữ pháp / Phát âm / Từ điển. Để trống an toàn: không hành động nào
  /// được nối thì thanh hành động không hiển thị gì (không đổi UI hiện có).
  final ReadTextActionCallbacks textActionCallbacks;

  /// Shell mới có thể đặt source picker trong header chung; default vẫn true
  /// để caller cũ giữ nguyên hành vi.
  final bool showSourcePicker;

  /// READ-UI-120: cấu hình chrome theo NHÓM. Mặc định `defaults` (dock đáy,
  /// gộp 1 hàng). `main_shell` truyền giá trị từ [ReadChromeLayoutStore] để
  /// đổi trong «Giao diện shell» có hiệu lực ngay.
  final ReadChromeLayout chromeLayout;

  /// Seam test: nếu có, dock gọi callback này thay vì ghi thẳng vào store.
  final ValueChanged<ReadChromeLayout>? onChromeLayoutChanged;

  /// `false` trong luồng shell (Hiển thị / Cài đặt chuyển lên cạnh nút ⚡).
  /// Caller standalone giữ `true` để không mất chức năng.
  final bool showTopBar;

  /// PSRC-246 — lối VỀ `ReadLibraryScreen` (3 tab Gần đây/Cloud/Thiết bị).
  /// Shell truyền vào để panel «Công cụ đọc» có chỗ quay lại thư viện đọc
  /// thật, thay vì lặp lại «Mở nguồn» đã có ở góc trái trên.
  final VoidCallback? onOpenReadLibrary;

  const ReadModeScreen({
    super.key,
    this.currentFile,
    this.initialSource = ReadContentSource.document,
    this.onSourceChanged,
    this.sourceCallbacks = const ReadSourceCallbacks(),
    this.textActionCallbacks = const ReadTextActionCallbacks(),
    this.showSourcePicker = true,
    this.chromeLayout = ReadChromeLayout.defaults,
    this.onChromeLayoutChanged,
    this.showTopBar = true,
    this.onOpenReadLibrary,
  });

  @override
  State<ReadModeScreen> createState() => _ReadModeScreenState();
}

class _ReadModeScreenState extends State<ReadModeScreen> {
  final ScrollController _scrollController = ScrollController();
  late ReadModeController _controller;
  bool _controllerInitialized = false;
  int _lastHandledFocusCueVersion = 0;
  VoidCallback? _playerListener;
  PlaybackController? _playbackRef;
  VoidCallback? _playbackLineListener;
  /// PSRC-233: nghe `TextProvider` để bám dòng khi đọc CẢ BÀI bằng TTS
  /// (`speakAllLines`) — trước đây chỉ có listener của `PlaybackController`
  /// nên đường này đọc mà màn hình đứng im ở dòng cũ.
  VoidCallback? _ttsLineListener;
  TextProvider? _textProviderRef;
  int _lastAutoFollowedLine = -1;
  Duration _lastPos = Duration.zero;
  bool _showWordlistPanel = false;

  // I4U-READ-UX-001 — nguồn nội dung đang chọn trong source picker riêng
  // của tab Đọc. Tách biệt khỏi Mode (Đọc/Viết, do main_shell sở hữu) và
  // khỏi Tool (Dịch/Ngữ pháp/Phát âm/Từ điển, xem _textActionCallbacks).
  late ReadContentSource _source;

  PlayerProvider? _playerProviderRef;

  final _recentService = RecentFilesService();
  int _lastSavedLine = 0;

  // HOME-STREAK-001 — nhịp đếm phút đọc thật (1 phút/lần, có khoá chống trùng).
  Timer? _readingHeartbeat;
  String? _readingSessionFileId;

  // Smart-hide all reader chrome together; start compact and keep a reveal affordance.
  bool _readerChromeVisible = false;

  /// IN4-30 (READ-FOCUS-002): vị trí phần TIÊU ĐỀ khi ở chế độ Focus —
  /// 'hidden' (mặc định) | 'top' | 'bottom'.
  String _focusTitlePosition = StorageService.readFocusTitleHidden;
  double _lastScrollOffset = 0;

  /// READ-UI-121: sau một cú kéo tay, nhường quyền cuộn cho người dùng trong
  /// [readAutoScrollManualPause] rồi tự nối lại dòng đang đọc. `null` = không
  /// có cú kéo tay nào đang hiệu lực.
  DateTime? _manualScrollUntil;

  // I4U18-READ-IPA-001 (F1.2) — chống lên lịch gợi ý nhiều lần trong khi
  // đang chờ đọc cờ prefs (build có thể chạy lại vài lần liên tiếp).
  bool _lineHintScheduled = false;

  @override
  void initState() {
    super.initState();
    _source = widget.initialSource;
    // IN4-30: đọc lựa chọn "chỉ giữ phần tiêu đề" khi ở chế độ Focus.
    _focusTitlePosition = StorageService().getReadFocusTitlePosition();
    // TIPI-PERF-01: làm ấm Tipiṭaka khi người dùng vừa vào tab Đọc — mở/kiểm
    // tra DB + cache mục lục + ngôn ngữ chạy sau frame đầu, nên bấm "Tam Tạng"
    // là mở ngay. Lỗi (chưa cài DB, thiếu plugin trong test) bị nuốt trong
    // prewarm và sẽ thử lại ở lần mở tab sau.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(TipitakaDb.prewarm());
    });
  }

  void _handleSourceChanged(ReadContentSource source) {
    if (_source == source) return;
    setState(() => _source = source);
    widget.onSourceChanged?.call(source);
  }

  /// READ-UI-120: một điểm ghi cấu hình chrome. Có seam test riêng để test
  /// không phải dựng Hive; production ghi qua [ReadChromeLayoutStore] ⇒
  /// app bar shell và dock cùng rebuild tức thì.
  void _updateChromeLayout(ReadChromeLayout next) {
    final callback = widget.onChromeLayoutChanged;
    if (callback != null) {
      callback(next);
      return;
    }
    unawaited(ReadChromeLayoutStore.instance.update(next));
  }

  void _toggleWordlist() {
    setState(() => _showWordlistPanel = !_showWordlistPanel);
    SafeHaptics.lightImpact();
  }

  /// «Mở nguồn» trong panel Công cụ dùng chung hợp đồng điều hướng đã có
  /// của source picker — không tạo lối vào nguồn thứ hai.
  VoidCallback? get _openSourceCallback {
    final open = widget.sourceCallbacks.forSource(_source);
    if (open == null) return null;
    return () => open.call();
  }

  /// AUDIT-2026-10-20 (mục 1): controller đổi ⇒ màn rebuild + đọc lại cấu
  /// hình "vị trí phần TIÊU ĐỀ khi ở chế độ Focus" (Ẩn / Trên / Dưới) từ
  /// storage, để lựa chọn trong Cài đặt có hiệu lực ngay.
  void _onControllerChanged() {
    if (!mounted) return;
    final next = StorageService().getReadFocusTitlePosition();
    if (next == _focusTitlePosition) {
      setState(() {});
      return;
    }
    setState(() => _focusTitlePosition = next);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controllerInitialized) {
      final tp = context.read<TextProvider>();
      final pp = context.read<PlayerProvider>();

      _playerProviderRef = pp;
      _textProviderRef = tp;

      _controller = ReadModeController(textProvider: tp, playerProvider: pp);
      // AUDIT-2026-10-20 (mục 1): màn Đọc PHẢI rebuild khi controller đổi.
      // Trước đây screen chỉ watch TextProvider ⇒ `toggleFocusMode()` gọi
      // notifyListeners() nhưng KHÔNG ai nghe ⇒ bấm nút Focus (và chọn
      // Ẩn/Trên/Dưới trong Cài đặt) không hề thay đổi gì trên màn.
      _controller.addListener(_onControllerChanged);
      final playback = context.read<PlaybackController>();
      _playbackRef = playback;
      _playbackLineListener = () {
        if (!mounted) return;
        final index = playback.activeLineNotifier.value;
        if (index < 0 || index >= tp.lines.length) return;
        if (!playback.isRunning) return;
        // 1) Highlight dòng đang đọc ở CẢ HAI chế độ (trước đây chỉ có ở
        //    «Một dòng» ⇒ danh sách thường đọc mà không báo dòng nào).
        //    PSRC-233: highlight KHÔNG được phụ thuộc «Đồng bộ tự động» —
        //    công tắc đó chỉ nói về việc TỰ CUỘN. Trước đây tắt tự cuộn là
        //    câu đang phát không được tô gì cả.
        if (index != tp.currentLineIndex) tp.setCurrentLine(index);
        _lastAutoFollowedLine = index;
        // 2) READ-UI-121: tự cuộn màn hình theo dòng TTS, có thể tắt bằng
        //    «Đồng bộ tự động» và tự nhường 5s sau mỗi cú kéo tay.
        final manualScrollActive = _manualScrollUntil != null &&
            DateTime.now().isBefore(_manualScrollUntil!);
        final follow = shouldAutoFollowPlayback(
          autoSyncEnabled: _controller.autoSyncEnabled,
          isRunning: playback.isRunning,
          singleLineMode: _controller.singleLineMode,
          manualScrollActive: manualScrollActive,
          wordLookupActive: _controller.isWordLookupActive,
          lineIndex: index,
          lineCount: tp.lines.length,
        );
        if (follow && _scrollController.hasClients) {
          _controller.scrollToLine(_scrollController, index);
        }
      };
      playback.activeLineNotifier.addListener(_playbackLineListener!);
      // PSRC-233 — đồng bộ theo AUDIO (file nhạc + LRC/SRT).
      //
      // Bản cũ không kiểm tra audio có đang phát hay không: `position` còn
      // đổi cả khi TẠM DỪNG / ĐANG KÉO THANH THỜI GIAN, và trong lúc TTS
      // đọc cả bài thì `PlayerProvider` vẫn giữ vị trí cũ ⇒ hai nguồn giành
      // nhau tô dòng (nhảy về câu của bản nhạc, «sai đoạn đang phát»).
      _playerListener = () {
        if (!mounted) return;
        if (!pp.isPlaying) return;
        if (_playbackRef?.isRunning ?? false) return; // TTS đang là nguồn
        final pos = pp.state.position;
        if (pos == _lastPos) return;
        _lastPos = pos;
        final targetLine = _controller.checkAudioSync(pos);
        if (targetLine < 0 || _controller.singleLineMode) return;
        if (targetLine == _lastAutoFollowedLine) return;
        _lastAutoFollowedLine = targetLine;
        final manualScrollActive = _manualScrollUntil != null &&
            DateTime.now().isBefore(_manualScrollUntil!);
        final follow = shouldAutoFollowPlayback(
          autoSyncEnabled: _controller.autoSyncEnabled,
          isRunning: true,
          singleLineMode: _controller.singleLineMode,
          manualScrollActive: manualScrollActive,
          wordLookupActive: _controller.isWordLookupActive,
          lineIndex: targetLine,
          lineCount: tp.lines.length,
        );
        if (!follow || !_scrollController.hasClients) return;
        _controller.scrollToLine(_scrollController, targetLine);
      };
      pp.addListener(_playerListener!);

      // PSRC-233 — đường «đọc cả bài» bằng TTS (`TextProvider.speakAllLines`,
      // gọi từ sheet Cài đặt và từ cú vuốt phải trên dòng) cập nhật
      // `currentLineIndex` chứ không đi qua `PlaybackController` ⇒ trước đây
      // màn hình không cuộn theo. Nghe ở đây, chỉ khi ĐANG đọc cả bài.
      _ttsLineListener = () {
        if (!mounted) return;
        if (!tp.isSpeaking) return;
        final index = tp.currentLineIndex;
        if (index < 0 || index >= tp.lines.length) return;
        if (index == _lastAutoFollowedLine) return;
        _lastAutoFollowedLine = index;
        final manualScrollActive = _manualScrollUntil != null &&
            DateTime.now().isBefore(_manualScrollUntil!);
        final follow = shouldAutoFollowPlayback(
          autoSyncEnabled: _controller.autoSyncEnabled,
          isRunning: true,
          singleLineMode: _controller.singleLineMode,
          manualScrollActive: manualScrollActive,
          wordLookupActive: _controller.isWordLookupActive,
          lineIndex: index,
          lineCount: tp.lines.length,
        );
        if (!follow) return;
        // Không cuộn trong build/notify: chờ frame để item dòng kịp dựng
        // (GlobalKey của dòng chỉ có context sau khi build xong).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          _controller.scrollToLine(_scrollController, index);
        });
      };
      tp.addListener(_ttsLineListener!);
      _controllerInitialized = true;
    }

    _startReadingSession();
  }

  /// Bắt đầu đếm phút đọc cho tài liệu đang mở (HOME-STREAK-001).
  ///
  /// Gọi trong `didChangeDependencies` — an toàn khi rebuild vì có chốt theo
  /// id tài liệu; event được ghi ngoài build().
  void _startReadingSession() {
    final file = widget.currentFile;
    if (file == null || _readingSessionFileId == file.id) return;
    _readingSessionFileId = file.id;
    _readingHeartbeat?.cancel();
    _readingHeartbeat = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _recordReadingMinute(),
    );
  }

  void _recordReadingMinute() {
    final file = widget.currentFile;
    if (file == null) return;

    // Khoá theo phút đồng hồ: dựng lại widget / mở lại app trong cùng một phút
    // không đếm trùng, nhưng đọc tiếp phút sau vẫn cộng thêm.
    final now = DateTime.now();
    final minuteBucket = '${now.year}-${now.month}-${now.day}'
        'T${now.hour}:${now.minute}';
    unawaited(LearningActivityService.instance.record(
      LearningActivityKind.readingMinutes,
      sourceKey: '${file.id}|$minuteBucket',
    ));
  }

  /// I4U18-READ-IPA-001 (F1.2) — nhắc "chạm dòng/chạm từ" khi mở nguồn chữ
  /// theo dòng (Word/DOCX, md, txt…).
  ///
  /// Gọi từ `build` nhưng CHỈ lên lịch sau frame: showSnackBar trong build là
  /// lỗi "setState during build". Khoá theo documentId + cờ "đừng nhắc lại"
  /// nằm trong ReadLineHintService (logic thuần ở `shouldAutoShowLineHint`).
  void _maybeShowLineHint(TextProvider tp) {
    if (_lineHintScheduled) return;
    final documentId = tp.currentDocument?.id;
    final path = tp.currentTextPath;
    final service = ReadLineHintService.instance;
    if (!shouldAutoShowLineHint(
      path: path,
      documentId: documentId,
      dismissedForever: service.dismissedForever,
      lastShownDocumentId: service.lastShownDocumentId,
      hasLines: tp.lines.isNotEmpty,
    )) {
      return;
    }
    _lineHintScheduled = true;
    unawaited(() async {
      await service.ensureLoaded();
      if (!mounted) return;
      _lineHintScheduled = false;
      if (!shouldAutoShowLineHint(
        path: path,
        documentId: documentId,
        dismissedForever: service.dismissedForever,
        lastShownDocumentId: service.lastShownDocumentId,
        hasLines: tp.lines.isNotEmpty,
      )) {
        return;
      }
      service.markShown(documentId!);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ReadLineHint.showSnackBar(context, wordSource: isWordSource(path));
      });
    }());
  }

  void _onScrollEnd(TextProvider tp) {
    if (widget.currentFile == null || _controller.singleLineMode) return;
    if (tp.lines.isEmpty) return;

    final offset = _scrollController.offset;
    final maxOffset = _scrollController.position.maxScrollExtent;
    final approxLine =
        maxOffset > 0 ? ((offset / maxOffset) * tp.lines.length).round() : 0;

    if ((approxLine - _lastSavedLine).abs() >= 3) {
      _lastSavedLine = approxLine;
      _recentService.updateProgress(
        widget.currentFile!.id,
        currentLine: approxLine,
        totalLines: tp.lines.length,
      );
    }
  }

  @override
  void deactivate() {
    _controller.removeFloatingMenu();
    super.deactivate();
  }

  @override
  void dispose() {
    // READ-POP-003: pop tra từ nhanh là OVERLAY (không tự đóng cùng màn hình)
    // ⇒ phải dọn tay, nếu không nó sẽ nổi trên màn khác sau khi rời tab Đọc.
    WordMiniPop.dismiss();
    if (_playerListener != null && _playerProviderRef != null) {
      _playerProviderRef!.removeListener(_playerListener!);
    }
    _readingHeartbeat?.cancel();
    _readingHeartbeat = null;
    _scrollController.dispose();
    // AUDIT-2026-10-20 (mục 1): bỏ listener trước khi dispose controller.
    _controller.removeListener(_onControllerChanged);
    if (_playbackRef != null && _playbackLineListener != null) {
      _playbackRef!.activeLineNotifier.removeListener(_playbackLineListener!);
    }
    if (_textProviderRef != null && _ttsLineListener != null) {
      _textProviderRef!.removeListener(_ttsLineListener!);
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _controller,
      child: Consumer<TextProvider>(
        builder: (context, textProvider, _) {
          if (textProvider.focusCueVersion != _lastHandledFocusCueVersion &&
              textProvider.focusCueLineIndex != null) {
            _lastHandledFocusCueVersion = textProvider.focusCueVersion;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !_scrollController.hasClients || _controller.singleLineMode) return;
              _controller.scrollToLine(
                _scrollController,
                textProvider.focusCueLineIndex!,
                animated: true,
              );
            });
          }

          if (!textProvider.hasLyrics) {
            return const ReadEmptyState();
          }
          _maybeShowLineHint(textProvider);
          final showGrammarLegend =
              textProvider.colorMode == ColorMode.wordType &&
                  textProvider.grammarSettings.enabled &&
                  (textProvider.grammarSettings.showLegend ||
                      textProvider.showColorModeDetails);

          final hasTranslation = textProvider.translatedLineCount > 0;
          final isFocusMode = _controller.isFocusMode;
          final isSmallScreen = MediaQuery.of(context).size.height < 700 ||
              MediaQuery.of(context).size.width < 380;
          // READ-UI-120: bố cục mặc định = dock đáy 1 hàng. `top` giữ nguyên
          // toàn bộ chrome cũ cho người dùng đã quen (opt-in trong Cài đặt).
          final layout = widget.chromeLayout;
          final useDock = layout.useBottomDock;
          // READ-EDGE-AUDIT-001 (THƯ 25): đáy màn Đọc nằm SAU cụm đáy của
          // shell (`extendBody`) — chrome đáy tự chừa bằng SafeArea, nhưng khi
          // KHÔNG có chrome nào bên dưới (mặc định ẩn chrome, ẩn Công cụ, chế
          // độ Focus) thì chính vùng nội dung phải tự chừa; nếu không, dòng
          // cuối và nút nằm dưới thanh điều hướng. Chừa ĐÚNG MỘT lần: có
          // chrome bên dưới ⇒ chrome đã chừa, vùng nội dung không cộng thêm.
          final focusTitleAtBottom =
              isFocusMode && _focusTitlePosition == 'bottom';
          final bottomChromePresent = focusTitleAtBottom ||
              (!isFocusMode &&
                  (useDock ? !layout.toolsHidden : _readerChromeVisible));

          // READ-IPA-006: panel màu IPA — dải thông tin tương tác ngay dưới
          // TopBar, ẩn được (yêu cầu mục 2). Chỉ có nghĩa khi có IPA + tô màu.
          final showIpaLegend = textProvider.ipaLegendVisible &&
              textProvider.ipaColorByType &&
              textProvider.ipaDisplayMode != IpaDisplayMode.hidden;

          // READ-ACT-001 (audit 1.a — phương án 1): KHÔNG dựng lại
          // `ReadTextActionBar` ở đây nữa. Bốn hành động Dịch/Ngữ pháp/
          // Phát âm/Từ điển chỉ còn MỘT chỗ duy nhất: hàng nút có nhãn ở
          // header workspace (main_shell). Thanh nổi cũ lặp đúng 4 hành
          // động đó nên vừa thừa vừa che mất chữ đang đọc.
          // Widget `ReadTextActionBar` vẫn giữ nguyên (còn test + còn dùng
          // được cho màn hình khác), chỉ bỏ chỗ dựng trùng này.

          return Stack(
            children: [
              Column(
                children: [
                  // Giữ nguyên biểu thức `if (!isFocusMode &&
                  // _readerChromeVisible)` của AUDIT-2026-10-20 (mục 1) —
                  // điều kiện showTopBar được lồng bên trong.
                  if (!isFocusMode && _readerChromeVisible) ...[
                    if (widget.showTopBar) const ReadTopBar(),
                  ],
                  // IN4-30 (READ-FOCUS-002): ở chế độ Focus, người dùng có
                  // thể chọn "chỉ giữ phần tiêu đề" — TRÊN hoặc DƯỚI vùng
                  // đọc (mặc định: ẩn hẳn, hành vi cũ).
                  if (isFocusMode && _focusTitlePosition == 'top')
                    ReadFocusTitleBar(
                      tp: textProvider,
                      controller: _controller,
                    ),
                  // I4U-READ-UX-001 — Source picker riêng (Tài liệu / Web /
                  // Tam tạng), tách biệt khỏi Mode (Đọc/Viết) và Tool.
                  // READ-UI-120: nhóm Nguồn bung ⇒ hiện đủ 3 nguồn
                  // (Tài liệu / Web / Tam tạng). Gộp ⇒ chỉ 2 icon web /
                  // tipitaka ở app bar shell như owner đã chốt.
                  if (!isFocusMode &&
                      widget.showSourcePicker &&
                      layout.sourceExpanded)
                    ReadSourcePicker(
                      selectedSource: _source,
                      onSourceChanged: _handleSourceChanged,
                      callbacks: widget.sourceCallbacks,
                    ),
                  if (!isFocusMode &&
                      _readerChromeVisible &&
                      !layout.displayHidden &&
                      showIpaLegend)
                    IpaLegendStrip(tp: textProvider),
                  if (!isFocusMode &&
                      _readerChromeVisible &&
                      !layout.displayHidden &&
                      showGrammarLegend)
                    _GrammarLegendStrip(textProvider: textProvider),
                  if (!useDock &&
                      !isFocusMode &&
                      _readerChromeVisible &&
                      (textProvider.showTranslation || hasTranslation))
                    const TranslationToolbar(),
                  // PSRC-237 / ADR-0031: ghi rõ «đang đọc bản dịch máy» +
                  // «Đổi lại»; hoặc gợi ý «Đổi vai» khi bật IPA / tô màu
                  // trên văn bản không phải tiếng Anh. Tự ẩn khi không có
                  // gì để nói; không phụ thuộc bố cục dock / thanh trên.
                  if (!isFocusMode) const RoleSwapStatusStrip(),
                  // THƯ-42 · WORD-READ-EXPORT-001 — tệp .docx đang đọc: lối
                  // sang bố cục Word (gần nguyên bản). Chế độ chữ ở đây vẫn
                  // là pipeline cũ (tra từ / đọc to / chọn câu) — người dùng
                  // chuyển qua lại rõ ràng, không mất vị trí đọc.
                  // HUB 02/01/2027: cửa vào bố cục CHỈ hiện khi cờ build
                  // `DOCX_LAYOUT_POC` bật. Cờ tắt ⇒ không có lối thứ hai,
                  // người dùng chỉ đọc ở chế độ văn bản như trước THƯ-42.
                  if (!isFocusMode &&
                      (DocxLayoutBackends.engineAvailable ||
                          DocxLayoutSettings.layoutPocEnabled) &&
                      (textProvider.docxSourcePath?.isNotEmpty ?? false))
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('read-docx-open-layout'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () {
                          final path = textProvider.docxSourcePath;
                          if (path == null || path.isEmpty) return;
                          // Cùng thứ tự ưu tiên với cổng import: engine đã cài
                          // → PoC (nếu bật cờ) → không có thì không đẩy route
                          // nào (nút chỉ hiện khi có ít nhất một backend).
                          final route = DocxOpenSeam.layoutRouteFor(path);
                          if (route == null) return;
                          Navigator.of(context).push(route);
                        },
                        icon: const Icon(Icons.description_outlined),
                        label: Text(context.uiText('Xem gần nguyên bản')),
                      ),
                    ),
                  if (!isFocusMode &&
                      textProvider.currentContextSourceRefType == 'ocrDocument')
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('read-ocr-page-source'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () =>
                            OcrFlow.openCurrentPageSource(context),
                        icon: const Icon(Icons.image_outlined),
                        label: Text(context.uiText('Mở nguồn trang')),
                      ),
                    ),
                  Expanded(
                    child: _showWordlistPanel
                        ? _buildSplitView(textProvider,
                            bottomChromePresent: bottomChromePresent)
                        : GestureDetector(
                            onTap: () {
                              if (isFocusMode) {
                                _controller.setFocusMode(false);
                                setState(() => _readerChromeVisible = true);
                              } else {
                                // READ-SELECT-002: đang chọn nhiều từ ở ô chữ
                                // ⇒ chạm ra vùng trống cũng là BỎ CHỌN.
                                if (WordSelectionState.isActive) {
                                  textProvider.clearSelection();
                                  _controller.removeFloatingMenu();
                                  return;
                                }
                                _controller.removeFloatingMenu();
                                // Giống PDF Reader: chạm nền bật/tắt chrome;
                                // khi ẩn, FAB nhỏ ở góc dưới luôn là lối gọi lại.
                                setState(() => _readerChromeVisible =
                                    !_readerChromeVisible);
                              }
                            },
                            onDoubleTap: () {
                              // AUDIT-2026-10-20 (mục 1): đọc TRẠNG THÁI MỚI
                              // sau khi toggle (trước đây dùng giá trị cũ
                              // ⇒ thanh dưới bị hiện/ẩn ngược).
                              _controller.toggleFocusMode();
                              setState(
                                () => _readerChromeVisible =
                                    !_controller.isFocusMode,
                              );
                            },
                            child: _buildTextList(textProvider, isFocusMode,
                                bottomChromePresent: bottomChromePresent),
                          ),
                  ),
                  // READ-UI-120: dock đáy LUÔN có 1 hàng (kể cả lúc cuộn).
                  // Đường cũ vẫn được giữ nguyên cho lựa chọn «Công cụ ở
                  // trên», nên `visible: _readerChromeVisible` và
                  // `CollapsibleBottomControls` không mất đi (test pin).
                  if (useDock) ...[
                    if (!isFocusMode)
                      ReadBottomDock(
                        layout: layout,
                        onLayoutChanged: _updateChromeLayout,
                        textActionCallbacks: widget.textActionCallbacks,
                        showWordlistPanel: _showWordlistPanel,
                        onToggleWordlist: _toggleWordlist,
                        onOpenSource: _openSourceCallback,
                        onOpenReadLibrary:
                            _source == ReadContentSource.document
                                ? widget.onOpenReadLibrary
                                : null,
                      ),
                  ] else
                    CollapsibleBottomControls(
                      visible: _readerChromeVisible,
                      collapsed: isFocusMode,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SmartPlaybackBar(layout: layout),
                          ReadBottomBar(
                            showWordlistPanel: _showWordlistPanel,
                            onToggleWordlist: _toggleWordlist,
                          ),
                        ],
                      ),
                    ),
                  // IN4-30: thanh tiêu đề tối giản đặt DƯỚI vùng đọc.
                  if (isFocusMode && _focusTitlePosition == 'bottom')
                    ReadFocusTitleBar(
                      tp: textProvider,
                      controller: _controller,
                      // READ-EDGE-AUDIT-001: thanh tiêu đề nằm CUỐI cột khi
                      // chọn «Dưới» ⇒ tự chừa cụm đáy + thanh điều hướng.
                      applyBottomInset: true,
                    ),
                  // IN4-31: cụm đáy đã gập hẳn khi ẩn (chiều cao 0) ⇒
                  // không cần spacer 8px nữa (trước đó để chừa chỗ cho
                  // nền đen vẫn còn).
                ],
              ),
              // Focus mode exit FAB (≥44×44dp WCAG 2.2 / Apple HIG)
              if (isFocusMode)
                Positioned(
                  // SAFE-EDGE-001: chip "Thoát Focus" là vùng CHẠM ở mép đáy.
                  // Số cứng 24 nằm dưới thanh điều hướng/gesture bar trên máy
                  // có nav bar ⇒ nút bấm không được (hoặc chạm nhầm ra ngoài
                  // app). Cộng inset thật của từng thiết bị.
                  bottom: keyboardAwareBottomOffset(context, 24),
                  right: 16,
                  child: GestureDetector(
                    key: const Key('read-focus-exit-button'),
                    onTap: () {
                      _controller.setFocusMode(false);
                      setState(() => _readerChromeVisible = true);
                    },
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A2235),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                            color: TabPalette.read.color.withValues(alpha: 0.4)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fullscreen_exit,
                              size: 16, color: TabPalette.read.color),
                          const SizedBox(width: 6),
                          Text(
                            context.uiText('Thoát Focus'),
                            style: TextStyle(
                                color: TabPalette.read.color
                                    .withValues(alpha: 0.9),
                                fontSize: 12,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Smart chrome is collapsed by default; this compact affordance
              // is the persistent, no-guesswork way to bring the controls back.
              if (((!useDock && !_readerChromeVisible) || layout.toolsHidden) &&
                  !isFocusMode)
                Positioned(
                  bottom: MediaQuery.of(context).padding.bottom + 12,
                  right: 12,
                  child: Tooltip(
                    message: context.uiText('Mở công cụ đọc'),
                    child: Material(
                      color: const Color(0xFF1A2235),
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        // Nhóm Công cụ đang ẨN ⇒ FAB phải mở lại chính nhóm
                        // đó, không chỉ đổi cờ chrome phía trên.
                        if (layout.toolsHidden) {
                          _updateChromeLayout(layout.copyWith(
                            toolsState: ReadChromeGroupState.collapsed,
                          ));
                        }
                        setState(() => _readerChromeVisible = true);
                      },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.tune_rounded,
                                size: 17,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                context.uiText('Công cụ đọc'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Focus entry pill for small screens
              if (isSmallScreen && !isFocusMode && _readerChromeVisible)
                Positioned(
                  // SAFE-EDGE-001: pill "Focus" neo theo dock đáy ⇒ cộng inset
                  // thật; số cứng 98 chỉ đúng trên máy không có nav bar.
                  bottom: keyboardAwareBottomOffset(context, 98),
                  right: 16,
                  child: GestureDetector(
                    onTap: () {
                      _controller.setFocusMode(true);
                      setState(() => _readerChromeVisible = false);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: TabPalette.read.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: TabPalette.read.color.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fullscreen,
                              size: 14, color: TabPalette.read.color),
                          SizedBox(width: 4),
                          Text(
                            'Focus',
                            style: TextStyle(
                                color: TabPalette.read.color,
                                fontSize: 11,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSplitView(TextProvider tp, {required bool bottomChromePresent}) {
    final title = tp.currentDocument?.title ?? 'Text Studio';
    return Row(
      children: [
        Expanded(
          flex: 65,
          child: GestureDetector(
            onTap: () => _controller.removeFloatingMenu(),
            child: _buildTextList(tp, false,
                bottomChromePresent: bottomChromePresent),
          ),
        ),
        Expanded(
          flex: 35,
          child: _StoryWordlistPanel(
            storyTitle: title,
            bottomChromePresent: bottomChromePresent,
          ),
        ),
      ],
    );
  }

  Widget _buildTextList(TextProvider textProvider, bool isFocusMode,
      {required bool bottomChromePresent}) {
    if (_controller.singleLineMode) {
      // READ-FOCUS-003 — «Một dòng» nay là chế độ TẬP TRUNG thật: dòng đang
      // đọc 1.6× + nền/viền đậm; dòng phụ giữ tương phản (không phủ alpha);
      // dòng chính luôn ở giữa, nút chuyển câu xuống đáy vùng đọc (56 dp). Trước đây nhánh này
      // chỉ dựng đúng một dòng kèm hai IconButton ở TRÊN — không khác gì
      // danh sách thường ngoài việc ngừng tự cuộn.
      //
      // READ-EDGE-AUDIT-001 (THƯ 25): khi KHÔNG có chrome đáy bên dưới, cả
      // khối Focus tự chừa — dải chừa nằm TRONG nền đọc nên không lộ màu khác.
      return bottomChromePresent
          ? const ReadFocusView()
          : const ReadFocusView(bottomChromePresent: false);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          _controller.setScrolling(true);
          // READ-UI-121: `dragDetails != null` = cú kéo TAY (cuộn chương
          // trình do auto-follow không có dragDetails). Nhường quyền 5s để
          // người dùng đọc lén các dòng khác mà không bị kéo ngược lại.
          if (notification.dragDetails != null) {
            _manualScrollUntil =
                DateTime.now().add(readAutoScrollManualPause);
          }
          _lastScrollOffset = notification.metrics.pixels;
        } else if (notification is ScrollUpdateNotification) {
          if (notification.dragDetails != null) {
            _manualScrollUntil =
                DateTime.now().add(readAutoScrollManualPause);
          }
          // Smart hide: scroll down hides reader chrome, scroll up restores it.
          // READ-UI-120: dock đáy KHÔNG chịu smart-hide. Khi dùng bố cục
          // mới, bỏ qua hoàn toàn để không rebuild vô ích mỗi cú cuộn.
          if (!isFocusMode && !widget.chromeLayout.useBottomDock) {
            final diff = notification.metrics.pixels - _lastScrollOffset;
            if (diff > 12 && _readerChromeVisible) {
              setState(() => _readerChromeVisible = false);
            } else if (diff < -12 && !_readerChromeVisible) {
              setState(() => _readerChromeVisible = true);
            }
          }
          _lastScrollOffset = notification.metrics.pixels;
        } else if (notification is ScrollEndNotification) {
          _controller.setScrolling(false);
          _onScrollEnd(textProvider);
        }
        return false;
      },
      child: Container(
        color: readBackgroundPalette(context)?.surface ?? AppSurfaceTone.base,
        child: ListView.builder(
          controller: _scrollController,
          // READ-EDGE-AUDIT-001 (THƯ 25): không có chrome đáy bên dưới ⇒ dòng
          // cuối phải nằm TRÊN cụm đáy + thanh điều hướng (dải chừa nằm trong
          // nền đọc, cuộn tới đâu cũng thấy đủ khoảng trống).
          padding: bottomChromePresent
              ? const EdgeInsets.all(16)
              : bottomInsetExtra(context, const EdgeInsets.all(16)),
          itemCount: textProvider.lines.length,
          cacheExtent: 300,
          itemBuilder: (context, index) {
            return TextLineWidget(
              // PSRC-233: key ổn định để `ReadModeController` cuộn tới ĐÚNG
              // item (đo `RenderObject` thật) thay vì `index * 85.0`.
              key: _controller.lineKey(index),
              index: index,
              scrollController: _scrollController,
            );
          },
        ),
      ),
    );
  }
}

class _GrammarLegendStrip extends StatelessWidget {
  final TextProvider textProvider;

  const _GrammarLegendStrip({required this.textProvider});

  @override
  Widget build(BuildContext context) {
    final settings = textProvider.grammarSettings;
    final palette = textProvider.activeGrammarPalette;
    final visibleCategories = settings.visibleCategories.toList()
      ..sort((a, b) => a.referenceStyleIndex.compareTo(b.referenceStyleIndex));
    final hiddenCount =
        GrammarCategory.values.length - settings.visibleCategories.length;
    final previousPreset = textProvider.availableGrammarPresets.firstWhere(
      (preset) => preset.id == settings.lastNonCustomPresetId,
      orElse: () => GrammarHighlightPresets.byId(settings.lastNonCustomPresetId),
    );
    final activePreset = textProvider.activeGrammarPreset;
    final activePresetName = activePreset.isBuiltIn
        ? context.uiText(activePreset.name)
        : activePreset.name;
    final previousPresetName = previousPreset.isBuiltIn
        ? context.uiText(previousPreset.name)
        : previousPreset.name;
    final grammarTitle = settings.isCustomPreset
        ? context.uiText('Grammar Highlight · Tùy chỉnh')
        : settings.legendCollapsed
            ? activePresetName
            : 'Grammar Highlight · $activePresetName';

    void handleMenuAction(String value) {
      if (value == 'restore') {
        textProvider.restorePreviousGrammarPreset();
      } else if (value == 'showAll') {
        textProvider.showAllGrammarCategories();
      }
    }

    Widget overflowMenu() {
      if (!settings.isCustomPreset && hiddenCount <= 0) {
        return const SizedBox.shrink();
      }
      return PopupMenuButton<String>(
        tooltip: context.uiText('Cài đặt từ loại chuyên sâu'),
        color: AppSurfaceTone.modal,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Icon(
              Icons.more_horiz_rounded,
              color: Colors.white70,
              size: 19,
            ),
          ),
        ),
        onSelected: handleMenuAction,
        itemBuilder: (context) => [
          if (settings.isCustomPreset)
            PopupMenuItem<String>(
              value: 'restore',
              child: Text(context.uiText('Khôi phục $previousPresetName')),
            ),
          if (hiddenCount > 0)
            PopupMenuItem<String>(
              value: 'showAll',
              child: Text(context.uiText('Bật lại tất cả')),
            ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF111827).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_motion,
                size: 14,
                color: Color(0xFF8E83FF),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  grammarTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (settings.legendCollapsed && visibleCategories.isNotEmpty) ...[
                const SizedBox(width: 4),
                Flexible(child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final category in visibleCategories)
                      Tooltip(message: context.uiText(category.labelVi),
                        child: Padding(padding: const EdgeInsets.only(left: 8),
                          child: Text(category.shortCode, style: TextStyle(
                            color: palette.styleFor(category).color, fontSize: 11,
                          )),
                        ),
                      ),
                  ]),
                )),
              ],
              overflowMenu(),
              IconButton(
                tooltip: context.uiText('Ẩn chú giải'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  textProvider.setGrammarLegendVisible(false);
                  textProvider.setShowColorModeDetails(false);
                },
              ),
              IconButton(
                tooltip: context.uiText(
                  settings.legendCollapsed ? 'Mở rộng' : 'Thu gọn',
                ),
                onPressed: () => textProvider.setGrammarLegendCollapsed(
                  !settings.legendCollapsed,
                ),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(
                  settings.legendCollapsed
                      ? Icons.expand_more_rounded
                      : Icons.expand_less_rounded,
                  size: 20,
                  color: const Color(0xFFB8B5FF),
                ),
              ),
            ],
          ),
          if (!settings.legendCollapsed) ...[
            const SizedBox(height: 4),
            GrammarLegendBar(
              settings: settings,
              palette: palette,
              toolbarStyle: true,
              compact: false,
              horizontalScroll: true,
              showHandle: false,
              onToggleCategory: textProvider.toggleGrammarCategory,
            ),
          ],
        ],
      ),
    );
  }
}

class _StoryWordlistPanel extends StatelessWidget {
  final String storyTitle;

  /// READ-EDGE-AUDIT-001 (THƯ 25): panel nằm cuối cột màn Đọc — khi không
  /// có chrome đáy bên dưới thì danh sách từ phải tự chừa cụm đáy.
  final bool bottomChromePresent;

  const _StoryWordlistPanel({
    required this.storyTitle,
    required this.bottomChromePresent,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<VocabularyProvider>(
      builder: (_, provider, __) {
        final words = provider.allWords
            .where((w) => w.contexts.any(
                  (c) => c.sourceName == storyTitle,
                ))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        return Container(
          decoration: BoxDecoration(
            color: AppSurfaceTone.base,
            border: Border(
              left: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                color: AppSurfaceTone.elevated,
                child: Row(
                  children: [
                    Icon(Icons.library_books,
                        size: 13, color: TabPalette.read.color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.uiText('Từ đã lưu (${words.length})'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: words.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bookmark_border,
                                size: 28, color: AppColors.textMuted),
                            const SizedBox(height: 6),
                            Text(
                              'Chưa lưu từ nào\ntừ story này',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        // READ-EDGE-AUDIT-001: dòng từ cuối không được nằm
                        // dưới thanh điều hướng khi chrome đáy đang ẩn.
                        padding: bottomChromePresent
                            ? const EdgeInsets.symmetric(vertical: 4)
                            : bottomInsetExtra(
                                context, const EdgeInsets.symmetric(vertical: 4)),
                        itemCount: words.length,
                        itemBuilder: (_, i) {
                          final w = words[i];
                          return Container(
                            margin: const EdgeInsets.fromLTRB(6, 2, 6, 2),
                            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.025),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      constraints: const BoxConstraints(
                                          minWidth: 18, minHeight: 18),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      decoration: BoxDecoration(
                                        color: w.vocabType.color
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        w.vocabType.badge,
                                        style: TextStyle(
                                          color: w.vocabType.color,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        w.word,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => provider.removeWord(w.id),
                                      child: Icon(Icons.close,
                                          size: 11, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                                if (w.meaning.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    w.meaning,
                                    style: TextStyle(
                                        color: AppColors.textMuted, fontSize: 11),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                const SizedBox(height: 3),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(1),
                                  child: LinearProgressIndicator(
                                    value: w.mastery,
                                    minHeight: 2,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.06),
                                    valueColor: AlwaysStoppedAnimation(
                                      w.zone.color.withValues(alpha: 0.6),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
