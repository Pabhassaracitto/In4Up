import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'package:in4up/l10n/app_localizations.dart';

import '../core/files/incoming_file_classifier.dart';
import '../core/files/incoming_file_router.dart';
import '../core/background/background_task_tray.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/surface_tone.dart';
import '../core/theme/app_glass.dart';
import '../core/theme/tab_accent.dart';
import '../core/theme/app_spacing.dart';
import '../core/theme/design_tokens.dart';
import '../core/theme/tab_palette.dart';
import 'main_shell_workspace_widgets.dart';
import '../features/learn_by_heart/screens/learn_by_heart_hub_screen.dart';
import '../features/home_widgets/models/widget_action_link.dart';
import '../features/home_widgets/screens/home_widgets_settings_screen.dart';
import '../features/home_widgets/services/home_widget_sync_coordinator.dart';
import '../features/home_widgets/services/widget_action_router.dart';
import '../features/ocr/ocr_flow.dart';
import '../features/screen_translate/screen_translate_channel.dart';
import '../features/screen_translate/screen_translate_permission.dart';
import '../features/screen_translate/screen_translate_prefs.dart';
import '../features/cabin/screens/live_cabin_screen.dart';
import '../features/dictionary/widgets/dict_manager_screen.dart';
import '../features/dictionary/widgets/dictionary_screen.dart';
import '../features/dictionary/widgets/dict_pack_screen.dart';
import '../features/video/models/video_info.dart';
import '../features/video/services/video_library_logic.dart';
import '../features/video/services/video_library_service.dart';
import '../features/video/widgets/video_player_screen.dart';
import '../features/video/widgets/video_library_screen.dart';
import '../features/media_tools/screens/media_tools_screen.dart';
import '../features/great_library/ui/great_library_screen.dart';
import '../core/navigation/shell_navigation_request.dart';
import '../features/mascot/mascot_bubble_visibility.dart';
import '../features/mascot/mascot_skin_preference.dart';
import '../features/mascot/mascot_stage_preference.dart';
import '../features/mascot/lipsync/services/mascot_lip_sync_settings.dart';
import '../features/mascot/mascot_context_builder.dart';
import '../features/mascot/mascot_controller.dart';
import '../features/mascot/mascot_intent_registry.dart';
import '../features/mascot/mascot_proactive_rules.dart';
import '../features/mascot/mascot_proactive_service.dart';
import '../features/mascot/mascot_search_index.dart';
import '../features/mascot/mascot_tour_registry.dart';
import '../features/mascot/shell_action_hub.dart';
import '../features/mascot/mascot_pdf_action.dart';
import '../features/mascot/mascot_recent_pdf_action.dart';
import '../features/mascot/mascot_named_pdf_action.dart';
import '../features/mascot/mascot_pdf_request.dart';
import '../features/mascot/widgets/mascot_pdf_choice_sheet.dart';
import '../features/mascot/mascot_playback_action.dart';
import '../features/mascot/widgets/mascot_bubble.dart';
import '../features/mascot/widgets/mascot_chat_sheet.dart';
import '../features/mascot/widgets/mascot_palette.dart';
import '../features/mascot/widgets/mascot_proactive_chip.dart';
import '../features/mascot/widgets/mascot_tour_overlay.dart';
import '../models/audio_library_entry.dart';
import '../providers/audio_library_provider.dart';
import '../providers/focus_provider.dart';
import '../features/cabin/widgets/live_caption_bubble.dart';
import '../features/pdf_reader/pdf_reader_screen.dart';
import '../features/slides/slides_viewer_screen.dart';
import '../features/web_reader/web_reader_screen.dart';
import '../features/web_reader/services/web_bundle.dart';
import '../features/tipitaka/tipitaka.dart';
import '../features/understand_ai/understand_ai_context.dart';
import '../features/youtube/youtube_explorer_screen.dart';
import '../models/read_chrome_layout.dart';
import '../models/read_content_source.dart';
import '../models/shell_content_order.dart';
import '../providers/player_provider.dart';
import '../providers/text_provider.dart';
import '../providers/vocabulary_bridge.dart';
import '../providers/vocabulary_provider.dart';
import '../services/audio_import_service.dart';
import '../services/battery_optimization_service.dart';
import '../services/read_chrome_layout_store.dart';
import '../services/storage_service.dart';
import 'ai_chat/ai_chat_screen.dart';
import 'home/home_screen.dart';
import 'home/quick_capture/quick_capture_sheet.dart';
import 'listen_mode/listen_mode_screen.dart';
import 'listen_mode/services/recent_audio_service.dart';
import 'listen_mode/speak_mode_screen.dart';
import 'listen_mode/widgets/audio_library_drawer.dart';
import 'listen_mode/widgets/listen_library_screen.dart';
import 'listen_mode/widgets/mini_player.dart';
import 'memory_mode/memory_provider.dart';
import 'memory_mode/models/memory_vocab_sync_logic.dart';
import 'memory_mode/remember_workspace_screen.dart';
import 'read_mode/read_mode_screen.dart';
import 'read_mode/models/recent_file.dart';
import 'read_mode/services/recent_files_service.dart';
import 'read_mode/services/unified_read_import_service.dart';
import 'read_mode/sheets/read_settings_sheet.dart';
import 'read_mode/services/read_text_action_runner.dart';
import 'read_mode/widgets/read_source_picker.dart';
import 'read_mode/widgets/read_text_action_hooks.dart';
import 'read_mode/widgets/library_screen.dart';
import 'read_mode/write_studio_screen.dart';
import 'settings/shell_ui_settings_screen.dart';
import 'text_library_drawer.dart';
import 'tools/quick_add_word_sheet.dart';
import 'tools/review_tab.dart';
import 'tools/stats_tab.dart';
import 'tools/tools_overlay_v2.dart' as tools;
import 'tools/vocab_mastery_atlas_screen.dart';
import 'tools/sound_list/sound_list_screen.dart';
import 'tools/word_list/stats_dashboard.dart';
import 'tools/word_list/timeline_view.dart';
import 'tools/word_list/word_list_screen.dart';
import 'tools/word_list/wordlist_bubble.dart';
import '../widgets/collapsible_action_bar.dart';
import '../widgets/floating_bubble_dismiss_zone.dart';
import '../widgets/lazy_indexed_stack.dart';
import '../widgets/workspace_navigation/workspace_navigation.dart';
import '../utils/system_insets.dart';
import 'tools/youglish/youglish_screen.dart';
import 'understand_mode/services/understand_ai_coach_launcher.dart';
import 'understand_mode/understand_workspace_screen.dart';


enum _PrimaryTab { home, listen, read, understand, remember }

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final StorageService _storage = StorageService();

  /// MASCOT-001: cầu thực thi cho palette «Mở nhanh»/linh vật Sara — gắn ở
  /// initState, gỡ ở dispose (xem `ShellActionHub`). Callbacks là các hàm
  /// có sẵn của shell, không đổi hành vi.
  late final ShellActionCallbacks _shellActionCallbacks = ShellActionCallbacks(
    onSetListenMode: _setListenMode,
    onSetReadMode: _setReadMode,
    onHandleTool: _handleTool,
    onExecuteTool: _executeSaraTool,
    onPlayback: _executeSaraPlayback,
    onPdfRequest: _executeSaraPdfRequest,
  );

  /// MASCOT-004: bong bóng Sara hiển thị hay không (Cài đặt qua sheet «Ẩn
  /// linh vật» — prefs sync `getSetting`, mặc định HIỆN).
  bool _mascotBubbleVisible = true;
  bool _mascotPaletteOpen = false;

  // ===== MASCOT-008 — Tour GlobalKeys: widget thật mà tour tô sáng. =====
  // Tên key trùng `targetKey` trong mascot_tour_registry.dart.
  final GlobalKey _tourKeyTabHome = GlobalKey(debugLabel: 'tour-tab-home');
  final GlobalKey _tourKeyTabListen = GlobalKey(debugLabel: 'tour-tab-listen');
  final GlobalKey _tourKeyTabRead = GlobalKey(debugLabel: 'tour-tab-read');
  final GlobalKey _tourKeyTabUnderstand =
      GlobalKey(debugLabel: 'tour-tab-understand');
  final GlobalKey _tourKeyTabRemember =
      GlobalKey(debugLabel: 'tour-tab-remember');
  final GlobalKey _tourKeyQuickActions =
      GlobalKey(debugLabel: 'tour-quick-actions');
  final GlobalKey _tourKeyMascotBubble =
      GlobalKey(debugLabel: 'tour-mascot-bubble');

  /// Map targetKey → GlobalKey cho overlay tour tìm đích.
  Map<String, GlobalKey> get _tourTargets => {
        kTourKeyTabHome: _tourKeyTabHome,
        kTourKeyTabListen: _tourKeyTabListen,
        kTourKeyTabRead: _tourKeyTabRead,
        kTourKeyTabUnderstand: _tourKeyTabUnderstand,
        kTourKeyTabRemember: _tourKeyTabRemember,
        kTourKeyQuickActions: _tourKeyQuickActions,
        kTourKeyMascotBubble: _tourKeyMascotBubble,
      };

  /// Tìm rect của đích tour — null khi widget chưa mount (bước bị bỏ qua).
  Rect? _resolveTourTarget(String targetKey) {
    final context = _tourTargets[targetKey]?.currentContext;
    if (context == null) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    if (!renderObject.attached) return null;
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  /// MASCOT-008: chạy tour + đánh dấu onboarding đã chạy (prefs
  /// `mascot_onboarding_done_v1` — chỉ 1 lần).
  Future<void> _startMascotTour(String tourId) async {
    final tour = mascotTourById(tourId);
    if (tour == null || !mounted) return;
    await showMascotTour(
      context,
      tour: tour,
      resolveTarget: _resolveTourTarget,
    );
  }

  /// Onboarding lần đầu mở app — 3 bước, bỏ qua được, KHÔNG lặp lại.
  Future<void> _maybeStartOnboardingTour() async {
    final done = _storage.getSetting<bool>('mascot_onboarding_done_v1',
        defaultValue: false) ??
        false;
    if (done) return;
    await _storage.saveSetting('mascot_onboarding_done_v1', true);
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (!mounted || !_mascotBubbleVisible) return;
    await _startMascotTour('onboarding');
  }

  /// MASCOT-006: chạm chip gợi ý — hành động nhanh theo loại gợi ý.
  void _onMascotHintTap(MascotProactiveHint hint) {
    switch (hint.kind) {
      case MascotProactiveKind.reviewDue:
        _setPrimaryTab(_PrimaryTab.remember);
        break;
      case MascotProactiveKind.resumeReading:
        _setPrimaryTab(_PrimaryTab.read);
        break;
      case MascotProactiveKind.resumeListening:
        _setPrimaryTab(_PrimaryTab.listen);
        break;
      case MascotProactiveKind.streakNudge:
      case MascotProactiveKind.dailySummary:
        unawaited(_openMascotChatSheet());
        break;
    }
  }

  /// MASCOT-006: chạm chip tổng kết — mở sheet và gửi câu tổng kết ngay.
  Future<void> _onMascotSummaryTap() async {
    await _openMascotChatSheet();
    if (!mounted) return;
    unawaited(context
        .read<MascotController>()
        .send(context.uiText('Tổng kết hôm nay giúp mình với')));
  }


  // ===== SHELL-GEAR-001: logging seam (CHỈ debug — không đổi hành vi) =====
  // Owner long-press nút gear → sọc vàng-đen (phải + đáy) + assertion
  // overlay.dart. Chưa tái hiện được ngoài máy owner → seam này để logcat
  // (`adb logcat | grep SHELL-GEAR-001`) chứng minh TRÌNH TỰ: cầm giữ nút
  // nào → mode/tab/route đổi giữa chừng như thế nào → đối chứng hypothesis
  // orphaned Ink TRƯỚC khi thay InkWell bằng highlight tự vẽ (theo lane A4:
  // chưa có log xác nhận thì không thay InkWell).
  void _shellGearLog(String event) {
    if (kDebugMode) debugPrint('[SHELL-GEAR-001] $event');
  }

  _PrimaryTab _currentTab = _PrimaryTab.home;

  // ===== SHELL-LANDING-001 — tab cấp 1 của phiên trước =====
  // Mở app nguội đáp về tab cấp 1 cuối phiên trước. Chỉ một khóa mới
  // `shell_landing_tab_v1` (giá trị = tên `_PrimaryTab`), đọc/ghi qua
  // `StorageService` sẵn có — không thêm service/package.
  //
  // Bốn bất biến giữ cho tính năng không phá hành vi cũ:
  //  1. Khôi phục chỉ chạy MỘT lần cho mỗi State, ngay trong `initState` của
  //     lượt dựng ĐẦU của shell. Không đọc lại prefs ở bất kỳ chỗ nào khác:
  //     shell dựng lại vì lý do khác (đổi ngôn ngữ/nền, xoay màn, mở lại
  //     route) mang theo CÙNG State/`_currentTab` ⇒ tab người dùng đang mở
  //     không bị nhảy sau lưng. (`main.dart` cố ý không key lại `MainShell`.)
  //  2. `_tabIntentDeclared` — đã có ý định tường minh (người dùng chạm tab,
  //     share/mở tệp, điều hướng shell, widget, deep link). Từ đó restore
  //     KHÔNG bao giờ ghi đè nữa. Ý định được khai TRƯỚC `await` đầu tiên của
  //     luồng nhập tệp, nên intent đến trong lúc restore còn chờ đọc vẫn thắng.
  //  3. Ghi preference là fire-and-forget có kiểm thứ tự: mỗi lần ghi mang số
  //     thứ tự, lần ghi cũ về muộn KHÔNG được ghi đè giá trị mới hơn.
  //  4. Đọc preference lỗi/giá trị lạ ⇒ Home. Không có dữ liệu ⇒ Home.
  //  5. Mọi yêu cầu đến từ ngoài (share/mở tệp, widget/deep link,
  //     `ShellNavigationRequest`) đều được xử lý SAU frame đầu — router gắn
  //     host ở post-frame. Vì restore chạy đồng bộ trong `initState`, nó luôn
  //     xong trước, nên không có cửa sổ nào để nó ghi đè intent.

  /// Đã khôi phục tab trong lượt dựng này chưa (chỉ một lần cho mỗi State).
  bool _landingRestoreDone = false;
  bool _tabIntentDeclared = false;
  int _landingWriteSeq = 0;
  int _landingWriteAcked = 0;

  /// Chuỗi ghi tuần tự cho khóa tab cấp 1 (xem `_persistLandingTab`).
  Future<void> _landingWriteChain = Future<void>.value();

  int _listenModeIndex = 0;
  int _readModeIndex = 0;
  // Mặc định: Đọc trước Nghe (yêu cầu 2026-10-25) — đồng bộ với shell_content_order.dart
  ShellContentOrder _contentOrder = ShellContentOrder.readListen;
  ReadContentSource _readSource = ReadContentSource.document;
  ListenContentSource _listenSource = ListenContentSource.audioLibrary;
  UnderstandWorkspaceMode _understandMode = UnderstandWorkspaceMode.sync;

  bool _compactModeSwitch = false;
  bool _autoHideModeSwitch = false;
  bool _enableLongPressModeSwitch = false;
  bool _rememberLastSubMode = true;
  bool _listenToolsExpanded = true;
  bool _modeSwitchExpanded = false;
  Timer? _modeSwitchHideTimer;
  Timer? _shellHintTimer;
  late final _MainShellIncomingFileHost _incomingFileHost =
      _MainShellIncomingFileHost(this);
  late final _MainShellWidgetActionHost _widgetActionHost =
      _MainShellWidgetActionHost(this);
  final HomeWidgetSyncCoordinator _homeWidgetSync = HomeWidgetSyncCoordinator();

  @override
  void initState() {
    super.initState();
    _loadShellUiSettings();
    // SHELL-LANDING-001: khôi phục tab cấp 1 của phiên trước, ngay sau khi đã
    // nạp cấu hình shell (chế độ con/source phải sẵn trước khi tab đổi).
    _restoreLandingTab();
    // MASCOT-004 nâng cấp: khôi phục hiển thị bong bóng Sara qua SINGLETON
    // (nguồn duy nhất — Cài đặt → «Hiện linh vật Sara» ghi lại được khi đã
    // ẩn từ sheet; prefs key `mascot_bubble_visible_v1` giữ nguyên).
    MascotBubbleVisibility.instance.load();
    MascotSkinPreference.instance.load();
    MascotStagePreference.instance.load();
    _mascotBubbleVisible = MascotBubbleVisibility.instance.visible;
    MascotBubbleVisibility.instance.addListener(_onMascotVisibilityChanged);
    MascotLipSyncSettings.instance.load();
    // READ-UI-120: cùng một nguồn cấu hình cho app bar, workspace header và
    // dock đáy. Đổi trong «Giao diện shell» ⇒ setState tức thì, không cần
    // restart app.
    ReadChromeLayoutStore.instance.load();
    // READ-DOCK-GHOST-001: mở panel là việc TRONG phiên đọc. Đọc lại lúc
    // khởi động thì vẫn đọc (giữ vị trí công cụ / tuỳ biến), nhưng KHÔNG dựng
    // lại panel đang mở dở từ hôm trước — đó chính là "đoạn trống" người dùng
    // thấy giữa dock và thanh điều hướng.
    unawaited(ReadChromeLayoutStore.instance.collapseToolsForSession());
    ReadChromeLayoutStore.instance.layout.addListener(_onReadChromeLayoutChanged);
    ShellNavigationRequest.pending.addListener(_onShellNavigationRequest);
    // MASCOT-001: gắn cầu thực thi cho registry linh vật (palette/giọng).
    ShellActionHub.instance.attach(_shellActionCallbacks);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // SHELL-LANDING-001: yêu cầu điều hướng đến TRƯỚC khi shell mount (cầu
      // Cabin/YouTube/Mascot phát lúc cold start) không listener nào nhận vì
      // listener của ValueNotifier chỉ gắn từ initState và không phát lại giá
      // trị cũ. Xả yêu cầu đang chờ ngay ở post-frame đầu tiên: ý định tường
      // minh thắng tab khôi phục, đúng thứ tự ưu tiên của THƯ-22. Khi không có
      // yêu cầu chờ, handler tự trả về.
      _onShellNavigationRequest();
      final vocabProvider = context.read<VocabularyProvider>();
      VocabularyBridge.init(vocabProvider);
      unawaited(IncomingFileRouter.instance.attachHost(_incomingFileHost));
      WidgetActionRouter.instance.attachHost(_widgetActionHost);
      _homeWidgetSync.attach(context);
      _scheduleShellHintIfNeeded();
      // MASCOT-006: kiểm tra «Tổng kết hôm nay» sau frame đầu (một lần/ngày).
      unawaited(MascotProactiveService.instance.onAppReady());
      // MASCOT-008: onboarding 3 bước lần đầu mở app (prefs — không lặp).
      unawaited(_maybeStartOnboardingTour());
      // BATTERY-OPT-001: xin miễn tối ưu pin (models STT/AI chạy ngầm).
      unawaited(BatteryOptimizationService.maybeRequestOnStartup(context));
    });
  }

  void _onReadChromeLayoutChanged() {
    if (mounted) setState(() {});
  }

  /// MASCOT-004 nâng cấp: «Hiện linh vật Sara» trong Cài đặt đổi singleton
  /// ⇒ bong bóng bung lại NGAY, không cần restart.
  void _onMascotVisibilityChanged() {
    if (!mounted) return;
    setState(
        () => _mascotBubbleVisible = MascotBubbleVisibility.instance.visible);
  }

  @override
  void dispose() {
    MascotBubbleVisibility.instance
        .removeListener(_onMascotVisibilityChanged);
    _homeWidgetSync.dispose();
    WidgetActionRouter.instance.detachHost(_widgetActionHost);
    IncomingFileRouter.instance.detachHost(_incomingFileHost);
    ReadChromeLayoutStore.instance.layout
        .removeListener(_onReadChromeLayoutChanged);
    ShellNavigationRequest.pending.removeListener(_onShellNavigationRequest);
    ShellActionHub.instance.detach(_shellActionCallbacks);
    _modeSwitchHideTimer?.cancel();
    _shellHintTimer?.cancel();
    super.dispose();
  }

  /// READ-UI-120: đọc giá trị hiện tại của cấu hình chrome tab Đọc.
  ReadChromeLayout get _readChromeLayout =>
      ReadChromeLayoutStore.instance.layout.value;

  bool get _isHome => _currentTab == _PrimaryTab.home;
  bool get _listenFirst => _contentOrder.isListenFirst;
  bool get _showListenModes => _currentTab == _PrimaryTab.listen;
  bool get _showReadModes => _currentTab == _PrimaryTab.read;
  bool get _hasSecondaryModes => _showListenModes || _showReadModes;
  bool get _showModeChip =>
      _hasSecondaryModes && (_compactModeSwitch || _autoHideModeSwitch);
  bool get _showModeSwitch {
    if (!_hasSecondaryModes) return false;
    if (!_compactModeSwitch && !_autoHideModeSwitch) return true;
    return _modeSwitchExpanded;
  }

  String get _currentModeLabel {
    if (_showListenModes) {
      if (_listenModeIndex == 0) return 'Nghe';
      if (_listenModeIndex == 1) return 'Nói';
      return 'Xem';
    }
    if (_showReadModes) {
      return _readModeIndex == 0 ? 'Đọc' : 'Viết';
    }
    return '';
  }

  String get _alternateModeLabel {
    if (_showListenModes) {
      if (_listenModeIndex == 0) return 'Nói';
      if (_listenModeIndex == 1) return 'Xem';
      return 'Nghe';
    }
    if (_showReadModes) {
      return _readModeIndex == 0 ? 'Viết' : 'Đọc';
    }
    return '';
  }

  void _loadShellUiSettings({bool preserveWorkspaceState = false}) {
    _compactModeSwitch = _storage.getShellCompactMode();
    _autoHideModeSwitch = _storage.getShellAutoHideModeSwitch();
    _enableLongPressModeSwitch = _storage.getShellLongPressModeSwitch();
    _rememberLastSubMode = _storage.getShellRememberLastSubMode();
    _contentOrder = _storage.getShellContentOrder();
    _listenToolsExpanded =
        _storage.getSetting<bool>('listen_workspace_tools_expanded_v1', defaultValue: true) ?? true;

    if (!preserveWorkspaceState) {
      _listenModeIndex =
          ((_rememberLastSubMode ? _storage.getShellListenSubMode() : 0)
                  .clamp(0, 2))
              .toInt();
      _readModeIndex =
          ((_rememberLastSubMode ? _storage.getShellReadSubMode() : 0)
                  .clamp(0, 1))
              .toInt();
      _readSource = _rememberLastSubMode
          ? _storage.getReadContentSource()
          : _storage.getDefaultReadContentSource();
      _listenSource = _rememberLastSubMode
          ? _storage.getListenContentSource()
          : _storage.getDefaultListenContentSource();
      _understandMode = _rememberLastSubMode
          ? _storage.getUnderstandWorkspaceMode()
          : _storage.getDefaultUnderstandWorkspaceMode();
    } else {
      _listenModeIndex = _listenModeIndex.clamp(0, 2).toInt();
      _readModeIndex = _readModeIndex.clamp(0, 1).toInt();
    }

    _syncModeSwitchVisibility();
  }

  void _syncModeSwitchVisibility() {
    _modeSwitchHideTimer?.cancel();
    if (!_hasSecondaryModes) {
      _modeSwitchExpanded = false;
      return;
    }

    if (_compactModeSwitch) {
      _modeSwitchExpanded = false;
      return;
    }

    if (_autoHideModeSwitch) {
      _modeSwitchExpanded = true;
      _scheduleModeSwitchAutoHide();
      return;
    }

    _modeSwitchExpanded = true;
  }

  /// IN4-31: KHÔNG tự ẩn thanh mode sau vài giây nữa.
  ///
  /// Trước đây thanh mode (Đọc/Viết…) tự ẩn sau 4s ⇒ người dùng chưa kịp
  /// chọn là mất, mỗi lần tìm lại để mở thì không thấy đâu. Nay thanh **giữ
  /// nguyên** (mặc định hiện); ai muốn ẩn thì bấm **dấu X** trên thanh →
  /// tắt luôn chế độ tự ẩn (lưu vào setting).
  void _scheduleModeSwitchAutoHide() {
    // Không còn timer ẩn tự động — giữ chỗ cho tương thích, không làm gì.
    _modeSwitchHideTimer?.cancel();
  }

  /// Tắt chế độ tự ẩn thanh mode (nút X trên thanh mode).
  Future<void> _disableAutoHideModeSwitch() async {
    _modeSwitchHideTimer?.cancel();
    setState(() {
      _autoHideModeSwitch = false;
      _modeSwitchExpanded = true;
    });
    await _storage.saveShellAutoHideModeSwitch(false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã tắt tự ẩn thanh chế độ'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _scheduleShellHintIfNeeded() {
    _shellHintTimer?.cancel();
    if (!_hasSecondaryModes || !mounted) return;

    final shouldShowLongPressHint =
        _enableLongPressModeSwitch && !_storage.getShellLongPressHintSeen();
    final shouldShowModeChipHint =
        (_compactModeSwitch || _autoHideModeSwitch) &&
            !_storage.getShellModeChipHintSeen();

    if (!shouldShowLongPressHint && !shouldShowModeChipHint) return;

    _shellHintTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || !_hasSecondaryModes) return;

      final parts = <String>[];
      if (shouldShowLongPressHint) {
        parts.add(_showListenModes
            ? 'Giữ tab Nghe để vào Nói.'
            : 'Giữ tab Đọc để vào Viết.');
      }
      if (shouldShowModeChipHint) {
        parts.add(
            'Chạm chip mode dưới tiêu đề để hiện hoặc ẩn nhanh thanh mode.');
      }

      if (parts.isEmpty) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(parts.join(' ')),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );

      if (shouldShowLongPressHint) {
        _storage.saveShellLongPressHintSeen(true);
      }
      if (shouldShowModeChipHint) {
        _storage.saveShellModeChipHintSeen(true);
      }
    });
  }

  void _toggleCurrentSecondaryMode() {
    // SHELL-GEAR-001: log trình tự long-press đổi mode (ứng viên trùng với
    // long-press gear → swap screen giữa ink splash).
    _shellGearLog('title-long-press: toggle secondary mode '
        '(${_showListenModes ? 'listen $_listenModeIndex→${(_listenModeIndex + 1) % 3}' : 'read $_readModeIndex→${_readModeIndex == 0 ? 1 : 0}'})');
    HapticFeedback.selectionClick();
    if (_showListenModes) {
      _setListenMode((_listenModeIndex + 1) % 3); // Cycle: 0→1→2→0
    } else if (_showReadModes) {
      _setReadMode(_readModeIndex == 0 ? 1 : 0);
    }
  }

  void _handleModeChipTap() {
    if (!_hasSecondaryModes) return;
    if (!_compactModeSwitch && !_autoHideModeSwitch) return;
    setState(() {
      _modeSwitchExpanded = !_modeSwitchExpanded;
    });
    if (_modeSwitchExpanded) {
      _scheduleModeSwitchAutoHide();
    } else {
      _modeSwitchHideTimer?.cancel();
    }
  }

  Future<void> _openShellUiSettings() async {
    // SHELL-GEAR-001: ứng viên gear #1 (drawer "Giao diện shell",
    // Icons.tune_rounded) — log cầm giữ/tap gear + route push + drawer close
    // (surface đổi giữa splash là kịch bản orphaned Ink chính).
    _shellGearLog('drawer-gear: open ShellUiSettings (route push + drawer close)');
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ShellUiSettingsScreen()),
    );
    if (!mounted) return;
    setState(() {
      _loadShellUiSettings(preserveWorkspaceState: true);
    });
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scheduleShellHintIfNeeded());
  }

  /// GLASS-TAB-001 — accent của tab đang mở, lấy từ bảng [TabPalette].
  ///
  /// Bảng màu cũ có ba lỗi: `#6C63FF` của tab Nghe chỉ đạt 3.49:1 trên
  /// surfaceModal (dưới AA); Home dùng `Colors.white` (không phải màu, mà là
  /// "không có màu"); và mỗi chế độ con lại sinh thêm một màu thứ sáu, thứ
  /// bảy (`#B388FF`, `#26C6DA`). Nay năm tab = năm hue cùng chroma, cùng
  /// tương phản; chế độ con chỉ đổi độ sáng trong cùng hue.
  TabAccent get _currentTabAccent {
    switch (_currentTab) {
      case _PrimaryTab.home:
        return TabPalette.home;
      case _PrimaryTab.listen:
        return TabPalette.listen;
      case _PrimaryTab.read:
        return TabPalette.read;
      case _PrimaryTab.understand:
        return TabPalette.understand;
      case _PrimaryTab.remember:
        return TabPalette.remember;
    }
  }

  /// Chỉ số chế độ con của tab đang mở (0 nếu tab không có chế độ).
  int get _currentModeIndex {
    switch (_currentTab) {
      case _PrimaryTab.listen:
        return _listenModeIndex;
      case _PrimaryTab.read:
        return _readModeIndex;
      default:
        return 0;
    }
  }

  Color get _currentAccent =>
      TabPalette.forMode(_currentTabAccent, _currentModeIndex);

  String get _titleText {
    switch (_currentTab) {
      case _PrimaryTab.home:
        return 'In4Up';
      case _PrimaryTab.listen:
        if (_listenModeIndex == 0) return 'Nghe';
        if (_listenModeIndex == 1) return 'Nói';
        return 'Xem';
      case _PrimaryTab.read:
        return _readModeIndex == 0 ? 'Đọc' : 'Viết';
      case _PrimaryTab.understand:
        return 'Hiểu';
      case _PrimaryTab.remember:
        return 'Nhớ';
    }
  }

  IconData? get _titleIcon {
    switch (_currentTab) {
      case _PrimaryTab.home:
        return null;
      case _PrimaryTab.listen:
        if (_listenModeIndex == 0) return Icons.headphones_rounded;
        if (_listenModeIndex == 1) return Icons.mic_rounded;
        return Icons.smart_display_rounded;
      case _PrimaryTab.read:
        return _readModeIndex == 0
            ? Icons.menu_book_rounded
            : Icons.edit_note_rounded;
      case _PrimaryTab.understand:
        return Icons.lightbulb_outline_rounded;
      case _PrimaryTab.remember:
        return Icons.psychology_outlined;
    }
  }

  bool get _shouldShowShellMiniPlayer {
    if (_currentTab == _PrimaryTab.listen && _listenModeIndex == 0) {
      return false;
    }
    // ADR-0069 (D1): Tab Hiểu đã có thanh phát 5 điểm chạm nội bộ ở đáy ⇒ không
    // chồng thêm ShellMiniPlayer lần thứ 2 bên dưới.
    if (_currentTab == _PrimaryTab.understand) {
      return false;
    }
    return true;
  }

  // PSRC-247 — ô góc trái trên KHÔNG đổi nghĩa theo tab nữa: luôn là thư viện
  // (văn bản/âm thanh) như các tab Đọc/Nghe/Xem. Robot «Quản lý Model AI»
  // chuyển về header của Home (cạnh nút Đăng nhập) để mỗi nơi một công dụng.
  IconData get _leadingIcon {
    if (_currentTab == _PrimaryTab.remember) return Icons.format_list_bulleted;
    return _leftLibraryIcon;
  }

  Color get _leadingColor {
    if (_currentTab == _PrimaryTab.remember) return TabPalette.remember.color;
    return _leftLibraryIsAudio
        ? TabPalette.listen.color
        : TabPalette.read.color;
  }

  String get _leadingTooltip {
    if (_currentTab == _PrimaryTab.remember) return 'Danh sách từ';
    return _leftLibraryTooltip;
  }

  // ═════════════════════════════════════════════════════════════════════════
  // SHELL-LANDING-001 — khôi phục tab cấp 1 của phiên trước
  // ═════════════════════════════════════════════════════════════════════════

  /// Khóa lưu tab cấp 1 cuối phiên (`_v1` theo yêu cầu THU-22). Giá trị là tên
  /// của [_PrimaryTab]; `home` cũng được lưu để lần sau mở nguội vẫn về Home.
  static const String kLandingTabPreferenceKey = 'shell_landing_tab_v1';

  /// Cờ đã khai ý định tường minh — nhận diện được từ test qua
  /// `_tabIntentDeclared`; restore chỉ được chạy khi cờ còn `false`.
  void _declareTabIntent() {
    _tabIntentDeclared = true;
  }

  /// Khôi phục tab cấp 1 của phiên trước.
  ///
  /// Chạy MỘT lần trong `initState` của mỗi State, đọc ĐỒNG BỘ từ
  /// `StorageService` (Hive box đã mở trước `runApp`) nên không thêm frame và
  /// không chặn frame đầu.
  ///
  /// Vì sao đồng bộ là quan trọng (chứ không phải "cho nhanh"): mọi ý định
  /// tường minh đều đến SAU `initState` — người dùng chạm tab ở frame sau,
  /// còn tệp chia sẻ / widget / điều hướng shell được xử lý ở post-frame đầu
  /// tiên (router chỉ gắn host ở đó). Restore xong trước mọi đường đó ⇒ không
  /// có cửa sổ nào để một tab cũ ghi đè lên ý định của người dùng. Vẫn kiểm
  /// lại `_tabIntentDeclared` sau khi đọc để phòng đường nào đó khai intent
  /// đồng bộ trong lúc đọc (bản dựng web/plugin lạ).
  void _restoreLandingTab() {
    if (_landingRestoreDone || _tabIntentDeclared) return;
    _landingRestoreDone = true;
    final restored = _readLandingTab();
    // Đọc xong: nếu trong lúc đó đã có intent thì intent thắng.
    if (_tabIntentDeclared) return;
    if (!mounted) return;
    if (restored == _currentTab) return;
    setState(() {
      _currentTab = restored;
      // Tab Đọc cần nguồn đúng với nội dung đang có; chế độ con giữ nguyên
      // theo prefs sẵn có (`_loadShellUiSettings` đã nạp trước đó).
      _syncModeSwitchVisibility();
    });
  }

  /// Đọc tab đã lưu. Mọi bất thường (thiếu khóa, giá trị lạ, box chưa mở,
  /// ngoại lệ) đều rơi về Home — không đoán, không ném lỗi ra UI.
  _PrimaryTab _readLandingTab() {
    try {
      final raw = _storage.getSetting<String>(kLandingTabPreferenceKey);
      return _primaryTabFromPreference(raw) ?? _PrimaryTab.home;
    } catch (e) {
      debugPrint('[SHELL-LANDING-001] đọc tab đã lưu lỗi ($e) ⇒ Home');
      return _PrimaryTab.home;
    }
  }

  /// Chỉ nhận đúng tên của tab cấp 1; mọi chuỗi khác (kể cả rỗng) ⇒ `null`.
  static _PrimaryTab? _primaryTabFromPreference(Object? raw) {
    if (raw is! String) return null;
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    for (final tab in _PrimaryTab.values) {
      if (tab.name == clean) return tab;
    }
    return null;
  }

  /// Ghi tab cấp 1 vừa chọn — fire-and-forget, KHÔNG chặn frame đầu.
  ///
  /// Thứ tự ghi:
  ///  * Mỗi lần gọi nhận một số thứ tự tăng dần (`_landingWriteSeq`).
  ///  * Các callback ghi xếp thành MỘT chuỗi (`_landingWriteChain`) — mỗi
  ///    callback chỉ GỌI `put` rồi trả về ngay (không await ghi đĩa) ⇒ các
  ///    lần gọi `put` không chồng nhau và không nghẽn sau một lần ghi chậm;
  ///    thứ tự trên đĩa do hàng đợi FIFO của Hive giữ.
  ///  * Lần ghi đã bị lựa chọn mới hơn vượt qua (seq < seq hiện tại) thì BỎ
  ///    hẳn, nên chuỗi luôn kết thúc bằng giá trị mới nhất: bấm nhanh
  ///    Home → Đọc → Nghe trong cùng một frame vẫn lưu `listen`.
  ///
  /// Lỗi (Hive đóng/đầy đĩa) chỉ đếm + log; không ném ra UI, không chặn điều
  /// hướng. Chuỗi không `setState` và không chạm `context` ⇒ chạy tiếp sau khi
  /// State bị `dispose()` vẫn an toàn.
  void _persistLandingTab(_PrimaryTab tab) {
    final seq = ++_landingWriteSeq;
    _landingWriteChain = _landingWriteChain.then((_) {
      if (seq < _landingWriteSeq) return; // đã có lựa chọn mới hơn xếp sau
      // KHÔNG await `put`: Hive đã xếp hàng ghi FIFO đúng thứ tự gọi `put`, và
      // `put` cập nhật map trong bộ nhớ ĐỒNG BỘ trước khi chờ ghi đĩa — nên
      // giá trị mới nhất thấy ngay trong phiên và thứ tự trên đĩa vẫn đúng.
      // Await future hoàn tất của `put` chỉ tạo nghẽn đầu hàng: một lần ghi
      // đĩa chậm sẽ chặn mọi callback sau không được gọi `put` (đo trong
      // widget test: future hoàn tất của Hive không bao giờ về nếu việc ghi
      // bắt đầu trong fake zone, run 51777245448 — chuỗi kẹt ở lượt đầu).
      // Lỗi ghi (Hive đóng/đầy đĩa) chỉ log qua catchError, không ném ra UI.
      unawaited(
        _storage.saveSetting(kLandingTabPreferenceKey, tab.name).then((_) {
          if (seq > _landingWriteAcked) _landingWriteAcked = seq;
        }).catchError((Object e) {
          debugPrint('[SHELL-LANDING-001] ghi tab lỗi ($e)');
        }),
      );
    });
  }

  void _setPrimaryTab(_PrimaryTab tab) {
    _declareTabIntent();
    if (_currentTab == tab) {
      if ((tab == _PrimaryTab.listen || tab == _PrimaryTab.read) &&
          (_compactModeSwitch || _autoHideModeSwitch)) {
        _handleModeChipTap();
      }
      return;
    }

    // SHELL-GEAR-001: log swap surface (đối chứng orphaned Ink).
    _shellGearLog('set-tab: ${_currentTab.name}→${tab.name}');
    setState(() {
      _currentTab = tab;
      if (!_rememberLastSubMode) {
        if (tab == _PrimaryTab.listen) {
          _listenModeIndex = 0;
          _listenSource = _storage.getDefaultListenContentSource();
          _storage.saveShellListenSubMode(0);
        } else if (tab == _PrimaryTab.read) {
          _readModeIndex = 0;
          _readSource = _storage.getDefaultReadContentSource();
          _storage.saveShellReadSubMode(0);
        } else if (tab == _PrimaryTab.understand) {
          _understandMode = _storage.getDefaultUnderstandWorkspaceMode();
          _storage.saveUnderstandWorkspaceMode(_understandMode);
        }
      }
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(tab);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scheduleShellHintIfNeeded());
  }

  Future<bool> _openVideoExportInListen(String path, String title) async {
    final loaded = await context.read<PlayerProvider>().loadSong(
          path: path,
          title: title,
          autoPlay: true,
        );
    if (!mounted || !loaded) return false;
    _setListenMode(0);
    return true;
  }

  void _popOverlaysToShellRoot() {
    final nav = Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openIncomingPdf(String localPath) async {
    if (!mounted) return;
    // SHELL-LANDING-001: khai ý định NGAY, trước `await` đầu tiên — share PDF
    // trong lúc restore còn đang chờ phải thắng tab đã lưu, kể cả khi restore
    // hoàn tất sau intent.
    _declareTabIntent();
    final persisted =
        await UnifiedReadImportService.instance.persistImportedFile(
      localPath,
      forcePdfDir: true,
    );
    await RecentFilesService().addOrUpdate(RecentFile.fromLocalPdf(persisted));
    if (!mounted) return;
    _popOverlaysToShellRoot();
    setState(() {
      _currentTab = _PrimaryTab.read;
      _readModeIndex = 0;
      _readSource = ReadContentSource.document;
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.read);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(pdfPath: persisted),
      ),
    );
  }

  /// PLAN-065 S3 — mở bản trình chiếu đã bền hoá bởi router
  /// (`in4up_slides/`): push SlidesViewerScreen. KHÔNG qua
  /// `persistImportedFile` (nó chỉ biết pdf/text và sẽ đổi đuôi lạ
  /// thành .docx) và không đăng ký RecentFile (chưa có loại recent cho
  /// slides — lát S5 sẽ nối điểm mở trong thư viện Đọc).
  Future<void> _openIncomingSlides(String localPath) async {
    if (!mounted) return;
    _declareTabIntent(); // SHELL-LANDING-001 — xem `_openIncomingPdf`.
    _popOverlaysToShellRoot();
    setState(() {
      _currentTab = _PrimaryTab.read;
      _readModeIndex = 0;
      _readSource = ReadContentSource.document;
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.read);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlidesViewerScreen(pptxPath: localPath),
      ),
    );
  }

  Future<void> _openIncomingTextDocument(
    String localPath,
    String displayName,
  ) async {
    if (!mounted) return;
    _declareTabIntent(); // SHELL-LANDING-001 — xem `_openIncomingPdf`.
    final persisted =
        await UnifiedReadImportService.instance.persistImportedFile(
      localPath,
      preferredName: displayName,
      forcePdfDir: false,
    );
    if (!mounted) return;
    _popOverlaysToShellRoot();
    setState(() {
      _currentTab = _PrimaryTab.read;
      _readModeIndex = 0;
      _readSource = ReadContentSource.document;
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.read);
    final textProvider = context.read<TextProvider>();
    final loaded = await textProvider.loadTextFile(persisted);
    if (!mounted) return;
    if (!loaded) {
      _showIncomingSnack('Không mở được tệp: $displayName');
      return;
    }
    await RecentFilesService().addOrUpdate(
      RecentFile.fromLocalText(persisted).copyWith(
        totalLines: textProvider.lines.length,
      ),
    );
  }

  Future<void> _openIncomingAudio(String localPath, String displayName) async {
    if (!mounted) return;
    _declareTabIntent(); // SHELL-LANDING-001 — xem `_openIncomingPdf`.
    var resolvedPath = localPath;
    try {
      final imported = await AudioImportService.instance.ensurePersistent(
        sourcePath: localPath,
        displayName: displayName,
      );
      resolvedPath = imported.path;
    } catch (_) {
      resolvedPath = localPath;
    }
    if (!mounted) return;
    _popOverlaysToShellRoot();
    final title = p.basenameWithoutExtension(displayName).trim();
    // SHELL-LANDING-001: chuyển tab Nghe TRƯỚC khi nạp bài. `LazyIndexedStack`
    // của tab Nghe chỉ dựng con đang hiện; nạp bài khi tab Nghe chưa hiện thì
    // thanh phát không có chỗ để hiện và tệp người dùng vừa share trông như
    // "không mở". Đổi tab là đồng bộ nên frame kế tiếp đã có màn Nghe.
    _setListenMode(0);
    final loaded = await context.read<PlayerProvider>().loadSong(
          path: resolvedPath,
          title: title.isEmpty ? displayName : title,
          autoPlay: true,
        );
    if (!mounted) return;
    if (!loaded) {
      _showIncomingSnack('Không mở được tệp: $displayName');
    }
  }

  Future<void> _openIncomingVideo(String localPath, String displayName) async {
    if (!mounted) return;
    _declareTabIntent(); // SHELL-LANDING-001 — xem `_openIncomingPdf`.
    final stat = await File(localPath).stat();
    final rawTitle = p.basenameWithoutExtension(displayName).trim();
    final title = rawTitle.isEmpty ? displayName : rawTitle;
    final id = md5
        .convert(
          utf8.encode('$localPath:${stat.modified.millisecondsSinceEpoch}'),
        )
        .toString();
    final video = VideoInfo(
      id: id,
      title: title,
      filePath: VideoLibraryLogic.normalizeUri(localPath),
      duration: Duration.zero,
      addedAt: DateTime.now(),
      sizeBytes: stat.size,
      folder: VideoLibraryLogic.folderLabel(localPath),
      source: VideoSource.picked,
    );
    await VideoLibraryService.instance.addVideo(video);
    if (!mounted) return;
    _popOverlaysToShellRoot();
    _setListenMode(2);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoPlayerScreen(
          video: video,
          onOpenAudioInListen: _openVideoExportInListen,
        ),
      ),
    );
  }

  Future<void> _openIncomingDictionary() async {
    if (!mounted) return;
    _popOverlaysToShellRoot();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DictManagerScreen(),
      ),
    );
  }

  /// PLAN-064 — Mở gói web offline (.i4ubnd / .zip có manifest) từ
  /// «Mở bằng in4up». .chm được nhận vào classifier nhưng báo cần
  /// chuyển đổi bằng tool P0 trước.
  Future<void> _openIncomingWebBundle(String localPath, String displayName) async {
    if (!mounted) return;
    final ext = displayName.toLowerCase().split('.').last;
    if (ext == 'chm') {
      _showIncomingSnack(
        'Định dạng .chm cần chuyển đổi bằng tool trước khi mở — hãy tạo gói .i4ubnd/.zip rồi import.',
      );
      return;
    }
    _popOverlaysToShellRoot();
    try {
      final info =
          await WebBundleStore.instance.installFromZip(File(localPath));
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WebReaderScreen(initialBundleDir: info.directory),
        ),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      _showIncomingSnack('Gói web không hợp lệ (thiếu manifest hoặc checksum sai).');
    } on Object catch (e) {
      if (!mounted) return;
      _showIncomingSnack('Không mở được gói web: $displayName');
    }
  }

  /// PLAN-050 · ADR-0036: thực thi hành động 1-chạm từ Home Screen Widget,
  /// App Icon Shortcut hoặc Quick Settings Tile.
  Future<void> _executeWidgetAction(WidgetActionRequest request) async {
    if (!mounted) return;
    _declareTabIntent(); // SHELL-LANDING-001 — widget/shortcut thắng tab lưu.
    switch (request.kind) {
      case WidgetActionKind.dictSearch:
        _popOverlaysToShellRoot();
        await Navigator.of(context).push(
          DictionaryScreen.route(source: request.source),
        );
        return;
      case WidgetActionKind.voiceCapture:
        _popOverlaysToShellRoot();
        await QuickCaptureSheet.show(context);
        return;
      case WidgetActionKind.addWord:
        // §6 — «+ Từ» trên Home Screen Widget. Ô nhập bật sẵn để gõ ngay;
        // `wordHint` (nếu có) điền trước, ví dụ khi đến từ "Chia sẻ tới
        // In4Up". IPA do `VocabularyProvider` tự điền sau khi lưu.
        _popOverlaysToShellRoot();
        await QuickAddWordSheet.show(
          context,
          initialWord: request.wordHint,
        );
        return;
      case WidgetActionKind.ocrScan:
        _popOverlaysToShellRoot();
        _setReadMode(0);
        await OcrFlow.start(context);
        return;
      case WidgetActionKind.screenTranslate:
        await _handleWidgetScreenTranslate();
        return;
      case WidgetActionKind.aiChat:
        _popOverlaysToShellRoot();
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AiChatScreen(),
          ),
        );
        return;
      case WidgetActionKind.reviewDue:
        _popOverlaysToShellRoot();
        if (request.reviewMode == WidgetReviewMode.learnByHeart) {
          await _handleTool('learn_by_heart');
        } else {
          await _handleTool('review');
        }
        return;
      case WidgetActionKind.resumeRead:
        await _handleWidgetResumeRead(resourceId: request.resourceId);
        return;
      case WidgetActionKind.resumeListen:
        await _handleWidgetResumeListen(
          autoPlay: request.autoPlay,
          resourceId: request.resourceId,
        );
        return;
      case WidgetActionKind.widgetSettings:
        _popOverlaysToShellRoot();
        await Navigator.of(context).push(HomeWidgetsSettingsScreen.route());
        return;
      case WidgetActionKind.openStudio:
        _handleWidgetOpenStudio(request.studioTarget ?? WidgetStudioTarget.home);
        return;
      case WidgetActionKind.openTool:
        final toolId = request.toolId;
        if (toolId != null && toolId.isNotEmpty) {
          _popOverlaysToShellRoot();
          await _handleTool(toolId);
        }
        return;
      case WidgetActionKind.quickGrade:
        final outcome = request.quickOutcome;
        if (outcome != null) {
          final vocab = Provider.of<VocabularyProvider>(context, listen: false);
          final applied = vocab.applyWidgetQuickOutcome(
            request.resourceId ?? '',
            fallbackWord: request.wordHint,
            outcome: outcome,
          );
          final wordText = request.wordHint ??
              (request.resourceId != null
                  ? vocab.findById(request.resourceId!)?.word
                  : null);
          if (wordText != null && wordText.isNotEmpty) {
            await MemoryProvider.controller
                .applyWidgetOutcomeByWord(wordText, outcome);
          }
          if (applied) {
            _showIncomingSnack('Đã cập nhật trạng thái ôn tập từ vựng');
          }
        }
        return;
    }
  }

  Future<void> _handleWidgetScreenTranslate() async {
    if (!ScreenTranslateChannel.platformSupported) {
      _showIncomingSnack('Dịch màn hình hiện chỉ hỗ trợ trên Android');
      return;
    }
    final channel = ScreenTranslateChannel();
    final status = await channel.status();
    if (!mounted) return;
    if (status.running) {
      await channel.stop();
      if (!mounted) return;
      _showIncomingSnack('Đã tắt bong bóng dịch màn hình');
      return;
    }

    const resolver = ScreenTranslatePermissionResolver();
    final permState = resolver.resolve(status);
    if (permState.state ==
        ScreenTranslatePermissionState.needsOverlayPermission) {
      _showIncomingSnack(
        'Hãy cấp quyền hiển thị trên ứng dụng khác rồi chạm lại nút Dịch màn hình',
      );
      await channel.requestOverlayPermission();
      return;
    }

    final localeTag =
        Localizations.maybeLocaleOf(context)?.toLanguageTag() ??
            WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag();
    final target = await loadScreenTranslateTarget(
      fallback: defaultScreenTranslateTargetForLocale(localeTag),
    );
    final source = await loadScreenTranslateSource();
    final selectRegion = await loadScreenTranslateSelectRegion();
    if (!mounted) return;

    final started = await channel.start(
      targetLanguage: target,
      sourceLanguage: source,
      selectRegion: selectRegion,
      locale: localeTag,
    );
    if (!mounted) return;
    _showIncomingSnack(
      started
          ? 'Đã bật bong bóng dịch màn hình'
          : 'Không bật được bong bóng. Kiểm tra quyền hiển thị trên ứng dụng khác.',
    );
  }

  Future<void> _handleWidgetResumeRead({String? resourceId}) async {
    if (!mounted) return;
    _popOverlaysToShellRoot();
    final recents = await RecentFilesService().getAll();
    if (!mounted) return;

    if (resourceId != null && resourceId.isNotEmpty) {
      for (final item in recents) {
        if (item.id != resourceId) continue;
        final path = item.localPath;
        if (path != null && path.isNotEmpty && File(path).existsSync()) {
          if (item.type == RecentFileType.localPdf) {
            await _openIncomingPdf(path);
            return;
          }
          if (item.type == RecentFileType.localText) {
            await _openIncomingTextDocument(path, item.title);
            return;
          }
        }
        break;
      }
    }

    if (recents.isNotEmpty) {
      final latest = recents.first;
      final latestPath = latest.localPath;
      if (latest.type == RecentFileType.localPdf &&
          latestPath != null &&
          latestPath.isNotEmpty &&
          File(latestPath).existsSync()) {
        await _openIncomingPdf(latestPath);
        return;
      }
    }

    final textProvider = context.read<TextProvider>();
    if (textProvider.lines.isNotEmpty) {
      _setReadMode(0);
      return;
    }

    if (recents.isNotEmpty) {
      final latest = recents.first;
      final latestPath = latest.localPath;
      if (latest.type == RecentFileType.localText &&
          latestPath != null &&
          latestPath.isNotEmpty &&
          File(latestPath).existsSync()) {
        await _openIncomingTextDocument(latestPath, latest.title);
        return;
      }
    }

    _setReadMode(0);
  }

  Future<void> _handleWidgetResumeListen({
    required bool autoPlay,
    String? resourceId,
  }) async {
    if (!mounted) return;
    _popOverlaysToShellRoot();
    _setListenMode(0);

    final player = context.read<PlayerProvider>();
    if (resourceId == null || resourceId.isEmpty) {
      if (player.currentSongPath != null &&
          player.currentSongPath!.isNotEmpty) {
        if (autoPlay && !player.isPlaying) {
          await player.togglePlayPause();
        }
        return;
      }
    }

    final recents = await RecentAudioService().getAll();
    if (!mounted || recents.isEmpty) return;

    var target = recents.first;
    if (resourceId != null && resourceId.isNotEmpty) {
      for (final item in recents) {
        if (item.id == resourceId) {
          target = item;
          break;
        }
      }
    }

    final path = target.localPath ?? target.youtubeUrl;
    if (path == null || path.isEmpty) return;
    if (player.currentSongPath == path) {
      if (autoPlay && !player.isPlaying) {
        await player.togglePlayPause();
      }
      return;
    }

    final isRemote = path.startsWith('http://') || path.startsWith('https://');
    if (!isRemote && !File(path).existsSync()) {
      return;
    }

    await player.loadSong(
      path: path,
      title: target.title,
      artist: target.artist,
      autoPlay: autoPlay,
      initialPosition:
          target.lastPosition > Duration.zero ? target.lastPosition : null,
    );
  }

  void _handleWidgetOpenStudio(WidgetStudioTarget target) {
    if (!mounted) return;
    _popOverlaysToShellRoot();
    switch (target) {
      case WidgetStudioTarget.home:
        _setPrimaryTab(_PrimaryTab.home);
        return;
      case WidgetStudioTarget.read:
        _setReadMode(0);
        return;
      case WidgetStudioTarget.write:
        _setReadMode(1);
        return;
      case WidgetStudioTarget.listen:
        _setListenMode(0);
        return;
      case WidgetStudioTarget.speak:
        _setListenMode(1);
        return;
      case WidgetStudioTarget.watch:
        _setListenMode(2);
        return;
      case WidgetStudioTarget.understand:
        _setPrimaryTab(_PrimaryTab.understand);
        return;
      case WidgetStudioTarget.remember:
        _setPrimaryTab(_PrimaryTab.remember);
        return;
      case WidgetStudioTarget.cabin:
        unawaited(_handleTool('live_cabin'));
        return;
      case WidgetStudioTarget.tipitaka:
        unawaited(_handleTool('tipitaka'));
        return;
      case WidgetStudioTarget.youtube:
        unawaited(_handleTool('youtube_downloader'));
        return;
    }
  }

  void _showIncomingSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(message)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _setListenMode(int index) {
    // SHELL-GEAR-001: log swap screen Nghe/Nói/Xem (IndexedStack index đổi).
    _shellGearLog('set-listen-mode: $_listenModeIndex→$index (surface swap)');
    _declareTabIntent();
    setState(() {
      _currentTab = _PrimaryTab.listen;
      _listenModeIndex = index;
      _storage.saveShellListenSubMode(index);
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.listen);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scheduleShellHintIfNeeded());
  }

  /// CABIN-SAVE-001: màn phía trên (Cabin) yêu cầu mở Tab Đọc.
  void _onShellNavigationRequest() {
    final target = ShellNavigationRequest.pending.value;
    if (target == null || !mounted) return;
    // SHELL-LANDING-001: điều hướng shell là ý định tường minh của người dùng
    // hoặc màn đang mở — phải thắng tab lưu của phiên trước.
    _declareTabIntent();
    ShellNavigationRequest.pending.value = null;
    switch (target) {
      case ShellNavigationTarget.read:
        _setReadMode(0);
      case ShellNavigationTarget.listen:
        // YT-MEDIA-LIB-001: màn "Kho media YouTube" mở tab Nghe (chế độ Nghe
        // = 0). File âm thanh đã được màn gọi nạp vào `PlayerProvider` trước.
        _setListenMode(0);
      case ShellNavigationTarget.home:
        _setPrimaryTab(_PrimaryTab.home);
      case ShellNavigationTarget.understand:
        _setPrimaryTab(_PrimaryTab.understand);
      case ShellNavigationTarget.remember:
        _setPrimaryTab(_PrimaryTab.remember);
      case ShellNavigationTarget.tool:
        // MASCOT-001: mở tool qua cùng dispatcher quick actions.
        final toolId = ShellNavigationRequest.pendingToolId.value;
        ShellNavigationRequest.pendingToolId.value = null;
        if (toolId != null && toolId.isNotEmpty) {
          unawaited(_handleTool(toolId));
        }
    }
  }

  void _setReadMode(int index) {
    // SHELL-GEAR-001: log swap screen Đọc/Viết.
    _shellGearLog('set-read-mode: $_readModeIndex→$index (surface swap)');
    _declareTabIntent();
    setState(() {
      _currentTab = _PrimaryTab.read;
      _readModeIndex = index;
      _storage.saveShellReadSubMode(index);
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.read);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scheduleShellHintIfNeeded());
  }

  void _setReadSource(ReadContentSource source, {bool openSource = false}) {
    _declareTabIntent();
    setState(() {
      _currentTab = _PrimaryTab.read;
      _readSource = source;
      _storage.saveReadContentSource(source);
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.read);
    if (openSource) _openReadSource(source);
  }

  void _openReadSource(ReadContentSource source) {
    switch (source) {
      case ReadContentSource.document:
        _openTextLibrary();
        return;
      case ReadContentSource.web:
        unawaited(_handleTool('web_reader'));
        return;
      case ReadContentSource.tipitaka:
        unawaited(_handleTool('tipitaka'));
        return;
    }
  }

  void _setListenSource(
    ListenContentSource source, {
    bool openSource = false,
  }) {
    _declareTabIntent();
    setState(() {
      _currentTab = _PrimaryTab.listen;
      _listenSource = source;
      _storage.saveListenContentSource(source);
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.listen);
    if (openSource) _openListenSource(source);
  }

  void _openListenSource(ListenContentSource source) {
    switch (source) {
      case ListenContentSource.audioLibrary:
        _openAudioLibrary();
        return;
      case ListenContentSource.youtube:
        unawaited(_handleTool('youtube_downloader'));
        return;
      case ListenContentSource.videoLibrary:
        _setListenMode(2);
        unawaited(_handleTool('video_library'));
        return;
    }
  }

  void _setUnderstandMode(UnderstandWorkspaceMode mode) {
    if (_understandMode == mode && _currentTab == _PrimaryTab.understand) {
      return;
    }
    _declareTabIntent();
    setState(() {
      _currentTab = _PrimaryTab.understand;
      _understandMode = mode;
      _storage.saveUnderstandWorkspaceMode(mode);
      _syncModeSwitchVisibility();
    });
    _persistLandingTab(_PrimaryTab.understand);
  }

  UnderstandLearningMode get _understandLearningMode {
    return _understandMode == UnderstandWorkspaceMode.shadowing
        ? UnderstandLearningMode.shadowing
        : UnderstandLearningMode.sync;
  }

  void _handleUnderstandModeChanged(UnderstandLearningMode mode) {
    final next = mode == UnderstandLearningMode.shadowing
        ? UnderstandWorkspaceMode.shadowing
        : UnderstandWorkspaceMode.sync;
    if (_understandMode == next) return;
    _understandMode = next;
    _storage.saveUnderstandWorkspaceMode(next);
  }

  Future<void> _openQuickActions() async {
    // SHELL-GEAR-001: rule-out — nút bolt mở tools overlay (OverlayEntry).
    _shellGearLog('quick-actions: open tools overlay');
    final primaryTools = _buildQuickActions(context);
    final primaryIds = {for (final item in primaryTools) item.id};
    final otherTools = _buildOtherTabQuickActions(context, primaryIds);
    final toolId = await tools.showToolsOverlayV2(
      context,
      tools: primaryTools,
      otherTools: otherTools,
    );

    if (!mounted || toolId == null) return;
    if (toolId == 'mascot_palette') {
      // Ghi thống kê không được giữ bảng tìm kiếm chờ I/O của storage.
      unawaited(_storage.recordQuickActionUsage(toolId).catchError((Object e) {
        debugPrint('MASCOT-002: ghi thống kê lỗi ($e)');
      }));
    } else {
      await _storage.recordQuickActionUsage(toolId);
    }
    // MASCOT-002 nâng cấp (máy thật 2026-11-29): đợi route overlay tools gỡ
    // bỏ hẳn (frame hiện tại flush xong) rồi mới mở màn đích — push ngay
    // khi pop có thể treo route mới trên Android («Mở nhanh» bị đơ).
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _handleTool(toolId);
  }

  /// MASCOT-001/002: bản đồ ToolItem dùng chung cho quick actions và palette
  /// «Mở nhanh» (Sara) — tách method để tái dùng, nội dung giữ nguyên.
  Map<String, tools.ToolItem> _buildToolById(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final toolById = <String, tools.ToolItem>{
      // MASCOT-002: palette «Mở nhanh» cũng là một tool — xuất hiện trong
      // quick actions (mọi tab) và tự mở lại được từ _handleTool.
      'mascot_palette': tools.ToolItem(
        id: 'mascot_palette',
        title: context.uiText('Mở nhanh'),
        subtitle: context.uiText('Tìm chức năng, tệp hoặc lệnh…'),
        icon: Icons.manage_search_rounded,
        color: const Color(0xFF53D6BD),
      ),
      'shell_ui_settings': tools.ToolItem(
        id: 'shell_ui_settings',
        title: context.uiText('Giao diện shell'),
        subtitle: context.uiText('Mặc định workspace, nguồn và mode'),
        icon: Icons.tune_rounded,
        color: const Color(0xFF90CAF9),
      ),
      'live_cabin': tools.ToolItem(
        id: 'live_cabin',
        title: context.uiText('Dịch Live Cabin'),
        subtitle: context.uiText('Dịch cabin song song trực tiếp từ giọng nói'),
        icon: Icons.interpreter_mode_rounded,
        color: AppColors.success,
      ),
      'youtube_downloader': tools.ToolItem(
        id: 'youtube_downloader',
        title: l10n.youtube,
        subtitle: l10n.youtubeSubtitle,
        icon: Icons.play_circle_filled,
        color: AppColors.danger,
      ),
      'web_reader': tools.ToolItem(
        id: 'web_reader',
        title: l10n.webReader,
        subtitle: l10n.webReaderSubtitle,
        icon: Icons.language,
        color: const Color(0xFF26A69A),
      ),
      'read_library': tools.ToolItem(
        id: 'read_library',
        title: context.uiText('Thư viện đọc'),
        subtitle: context.uiText('Gần đây · Cloud · Thiết bị'),
        icon: Icons.local_library_rounded,
        color: const Color(0xFF42A5F5),
      ),
      'listen_library': tools.ToolItem(
        id: 'listen_library',
        title: context.uiText('Thư viện nghe'),
        subtitle: context.uiText('Gần đây · Thiết bị · Drive · Pháp thoại'),
        icon: Icons.library_music_rounded,
        color: TabPalette.listen.color,
      ),
      'pdf_reader': tools.ToolItem(
        id: 'pdf_reader',
        title: l10n.pdfReader,
        subtitle: l10n.pdfReaderSubtitle,
        icon: Icons.picture_as_pdf,
        color: AppColors.danger,
      ),
      'tipitaka': tools.ToolItem(
        id: 'tipitaka',
        title: context.uiText('Tipiṭaka'),
        subtitle: context.uiText('Đọc Tam Tạng, tra cứu kinh điển'),
        icon: Icons.menu_book_rounded,
        color: AppColors.warning,
      ),
      'video_library': tools.ToolItem(
        id: 'video_library',
        title: context.uiText('Thư viện video'),
        subtitle: context.uiText('Quản lý & phát video học tập'),
        icon: Icons.video_library_outlined,
        color: const Color(0xFFE91E63),
      ),
      'video_player': tools.ToolItem(
        id: 'video_player',
        title: context.uiText('Video'),
        subtitle: context.uiText('Xem video local + phụ đề'),
        icon: Icons.videocam,
        color: TabPalette.understand.color,
      ),
      // AVTOOL-002 (PLAN-047 P1) — công cụ media: chuyển định dạng/cắt/tách,
      // kèm màn tự chẩn đoán FFmpeg (desktop tải khi cần — không đóng gói sẵn).
      'media_tools': tools.ToolItem(
        id: 'media_tools',
        title: context.uiText('Công cụ media'),
        subtitle: context.uiText('Chuyển đổi, cắt, tách âm thanh khỏi video'),
        icon: Icons.content_cut,
        color: TabPalette.read.color,
      ),
      // DICT-HUB-001 (owner 2026-11-09): Tools chỉ có MỘT mục "Từ điển".
      // Tra từ → nút "Bộ từ điển" mở hub có 2 tab Đã cài / Tải & cài; không
      // còn ba mục rời rạc dễ bấm nhầm. `dict_manager`/`dict_packs` vẫn là id
      // hợp lệ cho deep link, widget và Sara, nhưng không xuất hiện trong Tools.
      'dictionary': tools.ToolItem(
        id: 'dictionary',
        title: context.uiText('Từ điển'),
        subtitle: context.uiText('Tra từ · Quản lý · Tải bộ từ điển'),
        icon: Icons.auto_stories_rounded,
        color: TabPalette.read.color,
      ),
      // GLIB-004 (PLAN-049): Thư Viện Chung I4U — thư viện cộng đồng.
      'great_library': tools.ToolItem(
        id: 'great_library',
        title: l10n.glLibraryTitle,
        subtitle: l10n.glLibrarySubtitle,
        icon: Icons.local_library_rounded,
        color: const Color(0xFFF4C95D),
      ),
      'speak_mode': tools.ToolItem(
        id: 'speak_mode',
        title: context.uiText('Nói'),
        subtitle: context.uiText('Luyện shadowing và phát âm'),
        icon: Icons.mic_rounded,
        color: TabPalette.listen.color,
      ),
      'write_mode': tools.ToolItem(
        id: 'write_mode',
        title: context.uiText('Viết'),
        subtitle: context.uiText('Bài tập chép và recall theo nội dung'),
        icon: Icons.edit_square,
        color: TabPalette.read.color,
      ),
      'understand_tab': tools.ToolItem(
        id: 'understand_tab',
        title: context.uiText('Hiểu'),
        subtitle: context.uiText('Không gian đồng bộ audio và text'),
        icon: Icons.lightbulb,
        color: TabPalette.understand.color,
      ),
      'understand_ai_coach': tools.ToolItem(
        id: 'understand_ai_coach',
        title: context.uiText('Hỏi AI'),
        subtitle: context.uiText('Trợ lý hiểu bài theo Audio + Text hiện tại'),
        icon: Icons.psychology_outlined,
        color: const Color(0xFF7DD3FC),
      ),
      'youglish': tools.ToolItem(
        id: 'youglish',
        title: l10n.youglish,
        subtitle: l10n.youglishSubtitle,
        icon: Icons.record_voice_over,
        color: const Color(0xFF00BCD4),
      ),
      'learn_by_heart': tools.ToolItem(
        id: 'learn_by_heart',
        title: context.uiText('Thuộc lòng'),
        subtitle: context.uiText('Kinh Pháp Cú, kinh tụng & đoạn kinh ý nghĩa'),
        icon: Icons.auto_stories_rounded,
        color: TabPalette.remember.color,
      ),
      'review': tools.ToolItem(
        id: 'review',
        title: l10n.review,
        subtitle: l10n.reviewSubtitle,
        icon: Icons.school,
        color: const Color(0xFF66BB6A),
      ),
      'word_list': tools.ToolItem(
        id: 'word_list',
        title: l10n.wordList,
        subtitle: l10n.wordListSubtitle,
        icon: Icons.format_list_bulleted,
        color: TabPalette.listen.color,
      ),
      'sound_list': tools.ToolItem(
        id: 'sound_list',
        title: context.uiText('Âm mục'),
        subtitle: context.uiText('Điểm, đoạn & mục lục âm thanh'),
        icon: Icons.menu_book_outlined,
        color: TabPalette.read.color,
      ),
      'timeline': tools.ToolItem(
        id: 'timeline',
        title: l10n.timeline,
        subtitle: l10n.timelineSubtitle,
        icon: Icons.timeline,
        color: TabPalette.understand.color,
      ),
      'wordlist_stats': tools.ToolItem(
        id: 'wordlist_stats',
        title: l10n.wordListStats,
        subtitle: l10n.wordListStatsSubtitle,
        icon: Icons.analytics_outlined,
        color: const Color(0xFF42A5F5),
      ),
      'stats': tools.ToolItem(
        id: 'stats',
        title: l10n.overview,
        subtitle: l10n.overviewSubtitle,
        icon: Icons.bar_chart_rounded,
        color: const Color(0xFF42A5F5),
      ),
      'word_map': tools.ToolItem(
        id: 'word_map',
        title: l10n.wordMap,
        subtitle: l10n.wordMapSubtitle,
        icon: Icons.map_outlined,
        color: TabPalette.read.color,
      ),
      'triangle': tools.ToolItem(
        id: 'triangle',
        title: l10n.triangle,
        subtitle: l10n.triangleSubtitle,
        icon: Icons.change_history_rounded,
        color: AppColors.warning,
      ),
      'venn': tools.ToolItem(
        id: 'venn',
        title: l10n.vennDiagram,
        subtitle: l10n.vennDiagramSubtitle,
        icon: Icons.hub_outlined,
        color: const Color(0xFFAB47BC),
      ),
      'home_widgets': tools.ToolItem(
        id: 'home_widgets',
        title: context.uiText('Widget màn hình chính'),
        subtitle: context.uiText('Thanh lệnh nhanh · Thẻ từ · Ghim 1 chạm'),
        icon: Icons.widgets_rounded,
        color: TabPalette.listen.color,
      ),
    };

    return toolById;
  }

  List<tools.ToolItem> _buildQuickActions(BuildContext context) {
    final toolById = _buildToolById(context);

    List<tools.ToolItem> take(List<String> ids) => [
          for (final id in ids)
            if (toolById[id] != null) toolById[id]!,
        ];

    final openContent = switch (_currentTab) {
      _PrimaryTab.home => take([
          'mascot_palette',
          'home_widgets',
          'shell_ui_settings',
          'great_library',
          'tipitaka',
          'youtube_downloader',
          'web_reader',
          'pdf_reader',
          'video_player',
          'video_library',
          'media_tools',
          'dictionary',
        ]),
      _PrimaryTab.listen => take([
          'mascot_palette',
          'listen_library',
          'media_tools',
          'youtube_downloader',
          'video_library',
          'pdf_reader',
          'shell_ui_settings',
        ]),
      _PrimaryTab.read => take([
          'mascot_palette',
          'read_library',
          'web_reader',
          'pdf_reader',
          'tipitaka',
          'dictionary',
          'shell_ui_settings',
        ]),
      _PrimaryTab.understand => take([
          'mascot_palette',
          'pdf_reader',
          'web_reader',
          'youtube_downloader',
          'shell_ui_settings',
        ]),
      _PrimaryTab.remember => take([
          'mascot_palette',
          'word_list',
          'learn_by_heart',
          'great_library',
          'shell_ui_settings',
        ]),
    };

    final learnFromContent = switch (_currentTab) {
      _PrimaryTab.home => take([
          'speak_mode',
          'write_mode',
          'understand_tab',
          'understand_ai_coach',
          'youglish',
          'live_cabin',
        ]),
      _PrimaryTab.listen => take([
          'speak_mode',
          'understand_tab',
          'understand_ai_coach',
          'youglish',
          'live_cabin',
        ]),
      _PrimaryTab.read => take([
          'write_mode',
          'understand_tab',
          'understand_ai_coach',
          'youglish',
        ]),
      _PrimaryTab.understand => take([
          'understand_ai_coach',
          'speak_mode',
          'youglish',
          'live_cabin',
        ]),
      _PrimaryTab.remember => take([
          'review',
          'learn_by_heart',
        ]),
    };

    final reviewAndAnalysis = switch (_currentTab) {
      _PrimaryTab.home => take([
          'review',
          'learn_by_heart',
          'word_list',
          'timeline',
          'stats',
          'word_map',
        ]),
      _PrimaryTab.listen => take([
          'sound_list',
          'review',
          'word_list',
          'timeline',
        ]),
      _PrimaryTab.read => take([
          'review',
          'word_list',
          'wordlist_stats',
          'word_map',
        ]),
      _PrimaryTab.understand => take([
          'review',
          'word_list',
          'timeline',
          'word_map',
        ]),
      _PrimaryTab.remember => take([
          'review',
          'learn_by_heart',
          'word_list',
          'sound_list',
          'timeline',
          'stats',
          'word_map',
          'wordlist_stats',
          'triangle',
          'venn',
        ]),
    };

    final allowedIds = <String>{
      ...openContent.map((tool) => tool.id),
      ...learnFromContent.map((tool) => tool.id),
      ...reviewAndAnalysis.map((tool) => tool.id),
    };
    final recent = toolById.values
        .where((tool) => allowedIds.contains(tool.id))
        .where((tool) => _storage.getQuickActionLastUsedMillis(tool.id) > 0)
        .toList()
      ..sort((a, b) => _storage
          .getQuickActionLastUsedMillis(b.id)
          .compareTo(_storage.getQuickActionLastUsedMillis(a.id)));

    return _dedupeQuickActionGroups([
      recent.take(4).toList(),
      _rankQuickActions(openContent),
      _rankQuickActions(learnFromContent),
      _rankQuickActions(reviewAndAnalysis),
    ]);
  }

  /// #27 — Danh sách công cụ thuộc các tab khác để hiển thị thu gọn ở cuối
  /// bảng Công Cụ: vừa ưu tiên công cụ tab hiện tại, vừa không ẩn mất tính năng.
  List<tools.ToolItem> _buildOtherTabQuickActions(
    BuildContext context,
    Set<String> primaryIds,
  ) {
    final toolById = _buildToolById(context);
    final remaining = [
      for (final entry in toolById.entries)
        if (!primaryIds.contains(entry.key)) entry.value,
    ];
    return _rankQuickActions(remaining);
  }

  List<tools.ToolItem> _dedupeQuickActionGroups(
    List<List<tools.ToolItem>> groups,
  ) {
    final seen = <String>{};
    final result = <tools.ToolItem>[];
    for (final group in groups) {
      for (final tool in group) {
        if (seen.add(tool.id)) result.add(tool);
      }
    }
    return result;
  }

  List<tools.ToolItem> _rankQuickActions(List<tools.ToolItem> items) {
    final ranked = [...items];
    ranked.sort((a, b) => _quickActionScore(b).compareTo(_quickActionScore(a)));
    return ranked;
  }

  int _quickActionScore(tools.ToolItem item) {
    final usage = _storage.getQuickActionUsageCount(item.id);
    final lastUsedMillis = _storage.getQuickActionLastUsedMillis(item.id);
    final now = DateTime.now().millisecondsSinceEpoch;
    final hoursSinceUse =
        lastUsedMillis <= 0 ? 9999 : ((now - lastUsedMillis) / 3600000).floor();
    final recencyBonus = hoursSinceUse >= 72 ? 0 : (72 - hoursSinceUse);

    return (_basePriorityForTool(item.id) * 1000) + (usage * 24) + recencyBonus;
  }

  int _basePriorityForTool(String id) {
    const home = {
      'speak_mode': 98,
      'write_mode': 97,
      'understand_tab': 96,
      'tipitaka': 94,
      'home_widgets': 93,
      'shell_ui_settings': 92,
      'youtube_downloader': 90,
      'web_reader': 88,
      'pdf_reader': 87,
      'dictionary': 89,
      'review': 86,
      'word_list': 85,
    };
    const listen = {
      'speak_mode': 100,
      'understand_tab': 98,
      'video_library': 97,
      'youtube_downloader': 96,
      'youglish': 95,
      'understand_ai_coach': 94,
      'sound_list': 92,
      'shell_ui_settings': 88,
    };
    const read = {
      'write_mode': 100,
      'web_reader': 98,
      'pdf_reader': 97,
      'tipitaka': 96,
      'dictionary': 95,
      'understand_ai_coach': 92,
      'word_list': 90,
      'shell_ui_settings': 88,
    };
    const understand = {
      'understand_ai_coach': 100,
      'speak_mode': 98,
      'youglish': 96,
      'review': 94,
      'word_list': 92,
      'shell_ui_settings': 88,
    };
    const remember = {
      'review': 100,
      'learn_by_heart': 99,
      'word_list': 98,
      'sound_list': 97,
      'timeline': 95,
      'stats': 94,
      'word_map': 93,
      'wordlist_stats': 92,
      'triangle': 90,
      'venn': 89,
      'shell_ui_settings': 86,
    };

    final map = switch (_currentTab) {
      _PrimaryTab.home => home,
      _PrimaryTab.listen => listen,
      _PrimaryTab.read => read,
      _PrimaryTab.understand => understand,
      _PrimaryTab.remember => remember,
    };
    return map[id] ?? 50;
  }

  Future<MascotActionStatus> _executeSaraPdfRequest(
      MascotPdfRequest request, bool Function() isCurrent) async {
    bool current() => mounted && isCurrent();
    final writing = _currentTab == _PrimaryTab.read && _readModeIndex == 1;
    return executeMascotNamedPdf(
      request: request,
      isCurrent: current,
      loadRecentFiles: RecentFilesService().getAll,
      choose: (candidates) async {
        if (!current()) return null;
        return showAppGlassModalSheet<RecentFile>(
          context: context, useSafeArea: true, isScrollControlled: true,
          builder: (sheetContext) => MascotPdfChoiceSheet(
            candidates: candidates,
            onSelected: (file) => Navigator.of(sheetContext).pop(file),
            onCancel: () => Navigator.of(sheetContext).pop(),
          ),
        );
      },
      loadPageCount: (path) async {
        final document = await pdfrx.PdfDocument.openFile(path);
        try { return document.pages.length; }
        finally { await document.dispose(); }
      },
      openViewer: (file, pageIndex) async {
        if (!current()) return;
        await RecentFilesService().addOrUpdate(file, requirePersistence: true);
        if (!current()) return;
        unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PdfReaderScreen(pdfPath: file.localPath!,
            initialPageIndex: pageIndex, writingMode: writing),
        )));
      },
    );
  }

  Future<MascotActionStatus> _executeSaraTool(String id, bool Function() isCurrent) async {
    bool current() => mounted && isCurrent();
    if (!current()) return MascotActionStatus.cancelled;
    if (id == 'pdf_reopen_recent') {
      final writing = _currentTab == _PrimaryTab.read && _readModeIndex == 1;
      return executeMascotRecentPdf(
        loadRecentFiles: RecentFilesService().getAll,
        isCurrent: current,
        openViewer: (file) async {
          if (!current()) return;
          await RecentFilesService().addOrUpdate(file, requirePersistence: true);
          if (!current()) return;
          // Reuse the real path and let the viewer restore its own bookmark.
          // RecentFile.lastReadLine is not a PDF page index.
          unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => PdfReaderScreen(pdfPath: file.localPath!, writingMode: writing),
          )));
        },
      );
    }
    if (id == 'pdf_reader') {
      final writing = _currentTab == _PrimaryTab.read && _readModeIndex == 1;
      return executeMascotPdf(
        isCurrent: current,
        pick: () async {
          final result = await FilePicker.pickFiles(type: FileType.custom,
            allowedExtensions: const ['pdf'], allowMultiple: false);
          if (result == null || result.files.isEmpty || result.files.single.path == null) return null;
          return (path: result.files.single.path!, name: result.files.single.name);
        },
        persist: (path, name) => UnifiedReadImportService.instance.persistImportedFile(
          path, preferredName: name, forcePdfDir: true, requireDurableCopy: true),
        openViewer: (path) async {
          if (!current()) return;
          await RecentFilesService().addOrUpdate(RecentFile.fromLocalPdf(path));
          if (!current()) return;
          // Do not await the route's lifetime: receipt acknowledges the push.
          unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
            PdfReaderScreen(pdfPath: path, writingMode: writing))));
        },
      );
    }
    if (id == 'mascot_palette') {
      await _openMascotPalette(isCurrent: current);
      return current() ? MascotActionStatus.dispatched : MascotActionStatus.cancelled;
    }
    if (id == 'understand_ai_coach') {
      _setPrimaryTab(_PrimaryTab.understand);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (current()) openUnderstandAiCoach(context);
      });
      return MascotActionStatus.dispatched;
    }
    await _handleTool(id);
    // Older tool dispatchers cannot attest to the result of nested pickers.
    return current() ? MascotActionStatus.dispatched : MascotActionStatus.cancelled;
  }

  Future<MascotActionStatus> _executeSaraPlayback(String id, bool Function() isCurrent) async {
    if (!mounted || !isCurrent()) return MascotActionStatus.cancelled;
    final player = context.read<PlayerProvider>();
    return MascotPlaybackHost(
      hasAudio: () => player.currentSongPath != null,
      isLoading: () => player.isQueueLoading,
      isPlaying: () => player.isPlaying,
      speed: () => player.state.speed,
      play: player.play, pause: player.pause,
      next: player.nextTrack, previous: player.previousTrack,
      faster: () => player.increaseSpeed(0.25),
      slower: () => player.decreaseSpeed(0.25),
    ).execute(id, () => mounted && isCurrent());
  }

  Future<void> _handleTool(String toolId) async {
    // Palette không phụ thuộc VocabularyProvider hoặc navigator của tool khác.
    if (toolId == 'mascot_palette') {
      await _openMascotPalette();
      return;
    }
    final nav = Navigator.of(context);
    final vocabProvider = context.read<VocabularyProvider>();
    final l10n = AppLocalizations.of(context);

    void pushVocab(String title, Color color, Widget child) {
      nav.push(
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<VocabularyProvider>.value(
            value: vocabProvider,
            child: ToolPage(title: title, color: color, child: child),
          ),
        ),
      );
    }

    void pushAtlas(VocabAtlasMode initialMode) {
      nav.push(
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<VocabularyProvider>.value(
            value: vocabProvider,
            child: VocabMasteryAtlasScreen(initialMode: initialMode),
          ),
        ),
      );
    }

    switch (toolId) {
      case 'live_cabin':
        nav.push(
          MaterialPageRoute(
            builder: (_) => const LiveCabinScreen(),
          ),
        );
        return;
      case 'learn_by_heart':
        nav.push(
          MaterialPageRoute(
            builder: (_) => const LearnByHeartHubScreen(),
          ),
        );
        return;
      case 'speak_mode':
        _setListenMode(1);
        return;
      case 'write_mode':
        _setReadMode(1);
        return;
      case 'understand_tab':
        _setPrimaryTab(_PrimaryTab.understand);
        return;
      case 'understand_ai_coach':
        _setPrimaryTab(_PrimaryTab.understand);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openUnderstandAiCoach(context);
        });
        return;
      case 'word_list':
        nav.push(MaterialPageRoute(builder: (_) => const WordListScreen()));
        return;
      case 'sound_list':
        nav.push(
          MaterialPageRoute(builder: (_) => const SoundListScreen()),
        );
        return;
      case 'timeline':
        nav.push(MaterialPageRoute(builder: (_) => const TimelineView()));
        return;
      case 'wordlist_stats':
        nav.push(MaterialPageRoute(builder: (_) => const StatsDashboard()));
        return;
      case 'web_reader':
        final openForWriting =
            _currentTab == _PrimaryTab.read && _readModeIndex == 1;
        nav.push(
          MaterialPageRoute(
            builder: (_) => WebReaderScreen(writingMode: openForWriting),
          ),
        );
        return;
      case 'youtube_downloader':
        // YT-LR-004 (IN4-94): bỏ hẳn "tầng 1 cũ" (bottom sheet CHỈ dán URL,
        // không search được) — vào THẲNG tầng 2 `YoutubeExplorerScreen`:
        // có ô tìm kiếm (chạy keyless, không cần Data API key) và vẫn dán
        // được URL. Các việc của tầng 1 cũ không bị mất: tải audio / tải
        // phụ đề / lịch sử xem nằm ở tab TẢI của màn player (tầng 3).
        nav.push(
          MaterialPageRoute(builder: (_) => const YoutubeExplorerScreen()),
        );
        return;
      case 'pdf_reader':
        final openForWriting =
            _currentTab == _PrimaryTab.read && _readModeIndex == 1;
        if (openForWriting) {
          final result = await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['pdf'],
          );
          if (!mounted) return;
          if (result != null && result.files.single.path != null) {
            final persisted = await UnifiedReadImportService.instance
                .persistImportedFile(
              result.files.single.path!,
              preferredName: result.files.single.name,
              forcePdfDir: true,
            );
            if (!mounted) return;
            nav.push(
              MaterialPageRoute(
                builder: (_) => PdfReaderScreen(
                  pdfPath: persisted,
                  writingMode: true,
                ),
              ),
            );
          }
          return;
        }
        await UnifiedReadImportService.instance.pickAndImportDocument(
          context,
          allowedExtensions: const ['pdf'],
          forceAskPdfIntent: true,
          onCompleted: () async {
            if (!mounted) return;
            if (context.read<TextProvider>().hasLyrics) {
              _setReadMode(0);
            }
          },
        );
        return;
      case 'youglish':
        nav.push(MaterialPageRoute(builder: (_) => const YouGlishScreen()));
        return;
      case 'stats':
        pushVocab(l10n.overview, const Color(0xFF42A5F5), const StatsTab());
        return;
      case 'word_map':
        pushAtlas(VocabAtlasMode.wordMap);
        return;
      case 'triangle':
        pushAtlas(VocabAtlasMode.triangle);
        return;
      case 'venn':
        pushAtlas(
          StorageService().getHexagonV1Flag()
              ? VocabAtlasMode.sixSkills
              : VocabAtlasMode.venn,
        );
        return;
      case 'review':
        pushVocab(l10n.review, const Color(0xFF66BB6A), const ReviewTab());
        return;
              case 'tipitaka':
        // The library resolves the bundled/installed DB and shows the data
        // manager when neither is available. Navigator.push itself cannot
        // catch an async database-open failure, so do not use try/catch here.
        nav.push(
          MaterialPageRoute(builder: (_) => const TipitakaLibraryScreen()),
        );
        return;
      case 'video_player':
        nav.push(
          MaterialPageRoute(
            builder: (_) => VideoLibraryScreen(
              onOpenAudioInListen: _openVideoExportInListen,
            ),
          ),
        );
        return;
      case 'media_tools':
        nav.push(
          MaterialPageRoute(builder: (_) => const MediaToolsScreen()),
        );
        return;
      case 'dictionary':
        nav.push(
          MaterialPageRoute(builder: (_) => const DictionaryScreen()),
        );
        return;
      case 'shell_ui_settings':
        await _openShellUiSettings();
        return;
      case 'home_widgets':
        await nav.push(HomeWidgetsSettingsScreen.route());
        return;
      case 'dict_manager':
        nav.push(
          MaterialPageRoute(builder: (_) => const DictManagerScreen()),
        );
        return;
      case 'dict_packs':
        nav.push(
          MaterialPageRoute(builder: (_) => const DictPackScreen()),
        );
        return;
      // GLIB-004 (PLAN-049): Thư Viện Chung I4U — pack cộng đồng.
      case 'great_library':
        nav.push(
          MaterialPageRoute(builder: (_) => const GreatLibraryScreen()),
        );
        return;
      case 'read_library':
        _openReadLibrary();
        return;
      case 'listen_library':
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => const ListenLibraryScreen(showBackButton: true),
          ),
        );
        return;
      case 'video_library':
        nav.push(
          MaterialPageRoute(
            builder: (_) => VideoLibraryScreen(
              onOpenAudioInListen: _openVideoExportInListen,
            ),
          ),
        );
        return;
    }
  }

  // ═══════════════ MASCOT-001/002 — Palette «Mở nhanh» (Sara) ═══════════════

  /// Mở palette «Mở nhanh»: tìm kiếm hợp nhất tab/mode/tool + tệp gần đây +
  /// âm thanh; thực thi qua cùng cơ chế quick actions (hub/_handleTool).
  ///
  /// Không chờ tệp/âm thanh trước khi hiện bảng; chúng được bổ sung sau
  /// frame đầu. Chặn nhiều lời gọi đồng thời từ tools và chat Sara.
  Future<void> _openMascotPalette({bool Function()? isCurrent}) async {
    bool current() => mounted && (isCurrent?.call() ?? true);
    if (!current() || _mascotPaletteOpen) return;
    _mascotPaletteOpen = true;
    String? actionId;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!current()) return;
      final entries = _buildPaletteEntries();
      actionId = await showMascotPalette(
        context,
        entries: entries,
        loadAdditionalEntries: _loadAdditionalPaletteEntries,
      );
    } catch (e) {
      debugPrint('MASCOT-002: mở palette lỗi ($e)');
      if (mounted) {
        _showWorkspaceSnack(context.uiText('Không mở được «Mở nhanh»'));
      }
      return;
    } finally {
      _mascotPaletteOpen = false;
    }
    if (!current() || actionId == null || actionId.isEmpty) return;
    await _executeMascotAction(actionId);
  }

  /// Mục palette — nhãn lấy từ cùng nguồn quick actions (ToolItem/l10n/uiText)
  /// nên đã i18n; boost theo usage + ngữ cảnh tab hiện tại (khuôn
  /// `_quickActionScore`). Tệp/âm thanh chỉ thêm khi có định danh nguồn thật
  /// (quy tắc vàng 3 — không chế tạo đường dẫn).
  List<MascotSearchEntry> _buildPaletteEntries() {
    final l10n = AppLocalizations.of(context);
    final toolById = _buildToolById(context);
    return <MascotSearchEntry>[
      // Tab chính — cùng nhãn bottom nav.
      MascotSearchEntry(
        id: 'tab_home',
        kind: MascotSearchKind.tab,
        title: l10n.home,
        boost: _currentTab == _PrimaryTab.home ? 0.5 : 0,
      ),
      MascotSearchEntry(
        id: 'tab_listen',
        kind: MascotSearchKind.tab,
        title: l10n.listen,
        boost: _currentTab == _PrimaryTab.listen ? 0.5 : 0,
      ),
      MascotSearchEntry(
        id: 'tab_read',
        kind: MascotSearchKind.tab,
        title: l10n.read,
        boost: _currentTab == _PrimaryTab.read ? 0.5 : 0,
      ),
      MascotSearchEntry(
        id: 'tab_understand',
        kind: MascotSearchKind.tab,
        title: l10n.understand,
        boost: _currentTab == _PrimaryTab.understand ? 0.5 : 0,
      ),
      MascotSearchEntry(
        id: 'tab_remember',
        kind: MascotSearchKind.tab,
        title: l10n.remember,
        boost: _currentTab == _PrimaryTab.remember ? 0.5 : 0,
      ),
      // Sub-mode — nhãn đã có sẵn trong catalog i18n.
      MascotSearchEntry(
        id: 'mode_listen',
        kind: MascotSearchKind.mode,
        title: context.uiText('Nghe'),
      ),
      MascotSearchEntry(
        id: 'mode_speak',
        kind: MascotSearchKind.mode,
        title: context.uiText('Nói'),
      ),
      MascotSearchEntry(
        id: 'mode_watch',
        kind: MascotSearchKind.mode,
        title: context.uiText('Xem'),
      ),
      MascotSearchEntry(
        id: 'mode_read',
        kind: MascotSearchKind.mode,
        title: context.uiText('Đọc'),
      ),
      MascotSearchEntry(
        id: 'mode_write',
        kind: MascotSearchKind.mode,
        title: context.uiText('Viết'),
      ),
      // Tools — trừ chính palette (đang mở rồi).
      for (final tool in toolById.values)
        if (tool.id != 'mascot_palette')
          MascotSearchEntry(
            id: tool.id,
            kind: MascotSearchKind.tool,
            title: tool.title,
            subtitle: tool.subtitle,
            boost: _paletteToolBoost(tool.id),
          ),
    ];
  }

  Future<List<MascotSearchEntry>> _loadAdditionalPaletteEntries() async {
    final entries = <MascotSearchEntry>[];
    // Chụp dữ liệu provider trước await, không dùng context khi đã dispose.
    try {
      final audioEntries = context.read<AudioLibraryProvider>().firstEntries(40);
      for (final audio in audioEntries) {
        if (audio.uri.isEmpty) continue;
        entries.add(MascotSearchEntry(
          id: 'audio:${audio.libraryId}',
          kind: MascotSearchKind.audio,
          title: audio.title,
          subtitle: audio.artist,
          boost: 0.25,
        ));
      }
    } catch (e) {
      debugPrint('MASCOT-002: nạp thư viện âm thanh lỗi ($e)');
    }

    // Tệp gần đây (tab Đọc) — chỉ dùng định danh và đường dẫn thật.
    // I/O lỗi hoặc chậm không ảnh hưởng các mục lõi đã hiển thị.
    try {
      final recents = await RecentFilesService()
          .getAll()
          .timeout(const Duration(milliseconds: 800));
      for (final file in recents.take(30)) {
        final path = file.localPath;
        if (path == null || path.isEmpty) continue;
        if (file.type != RecentFileType.localText &&
            file.type != RecentFileType.localPdf) {
          continue;
        }
        entries.add(MascotSearchEntry(
          id: 'file:${file.id}',
          kind: MascotSearchKind.file,
          title: file.title,
          subtitle: path,
          boost: 0.4,
        ));
      }
    } catch (e) {
      debugPrint('MASCOT-002: nạp tệp gần đây lỗi ($e)');
    }

    return entries;
  }

  /// Boost 0..1 cho tool: ưu tiên nền theo tab (khuôn `_basePriorityForTool`)
  /// + đã dùng bao giờ + dùng gần 72h.
  double _paletteToolBoost(String id) {
    var boost = (_basePriorityForTool(id) / 100) * 0.4;
    if (_storage.getQuickActionUsageCount(id) > 0) boost += 0.2;
    final lastUsed = _storage.getQuickActionLastUsedMillis(id);
    if (lastUsed > 0 &&
        DateTime.now().millisecondsSinceEpoch - lastUsed < 72 * 3600000) {
      boost += 0.2;
    }
    return boost.clamp(0.0, 1.0);
  }

  /// Thực thi lựa chọn palette: registry trước (tab/mode/tool qua hub);
  /// `file:`/`audio:` mở qua service hiện có; tool chưa kịp đăng ký đi thẳng
  /// `_handleTool` như quick actions cũ.
  Future<void> _executeMascotAction(String actionId) async {
    if (!mounted) return;
    final audioProvider = context.read<AudioLibraryProvider>();

    if (actionId.startsWith('file:')) {
      final recentId = actionId.substring('file:'.length);
      final file = await _findRecentFileById(recentId);
      if (!mounted) return;
      if (file != null) {
        await _openPaletteFile(file);
      } else {
        _showWorkspaceSnack(
            context.uiText('Không tìm thấy tệp trong danh sách gần đây'));
      }
      return;
    }

    if (actionId.startsWith('audio:')) {
      final libraryId = actionId.substring('audio:'.length);
      AudioLibraryEntry? audio;
      for (final entry in audioProvider.entries) {
        if (entry.libraryId == libraryId) {
          audio = entry;
          break;
        }
      }
      if (!mounted) return;
      if (audio != null) {
        await _openPaletteAudio(audio);
      } else {
        _showWorkspaceSnack(
            context.uiText('Không tìm thấy bài trong thư viện âm thanh'));
      }
      return;
    }

    final def = MascotIntentRegistry.byId(actionId);
    if (def != null) {
      final result = await ShellActionHub.instance.execute(def);
      if (result.executed && def.group == MascotActionGroup.tool) {
        await _storage.recordQuickActionUsage(def.id);
      }
      return;
    }
    await _storage.recordQuickActionUsage(actionId);
    await _handleTool(actionId);
  }

  Future<RecentFile?> _findRecentFileById(String id) async {
    try {
      final recents = await RecentFilesService().getAll();
      for (final file in recents) {
        if (file.id == id) return file;
      }
    } catch (e) {
      debugPrint('MASCOT-002: tra tệp gần đây lỗi ($e)');
    }
    return null;
  }

  /// Mở tệp gần đây bằng đúng đường mở hiện có: text →
  /// `TextProvider.loadTextFile` + tab Đọc; PDF → `PdfReaderScreen`
  /// (giống nhánh 'pdf_reader' của quick actions).
  Future<void> _openPaletteFile(RecentFile file) async {
    final path = file.localPath;
    if (path == null || path.isEmpty) return;
    if (file.type == RecentFileType.localPdf) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(pdfPath: path),
        ),
      );
      return;
    }
    final ok = await context.read<TextProvider>().loadTextFile(path);
    if (!mounted) return;
    if (ok) {
      _setReadMode(0);
    } else {
      _showWorkspaceSnack(context.uiText('Không mở được tệp'));
    }
  }

  /// Nạp bài vào `PlayerProvider` (autoPlay:false như luồng Kho media
  /// YouTube) rồi mở tab Nghe qua `ShellNavigationRequest`.
  Future<void> _openPaletteAudio(AudioLibraryEntry audio) async {
    final ok = await context
        .read<PlayerProvider>()
        .loadSong(path: audio.uri, title: audio.title, artist: audio.artist);
    if (!mounted) return;
    if (ok) {
      ShellNavigationRequest.openListen();
    } else {
      _showWorkspaceSnack(context.uiText('Không mở được tệp'));
    }
  }

  // ═════════════════════════════════════════════════════════════════════════

  // ═══════════════ MASCOT-003/004 — Sheet hội thoại Sara ═══════════════

  /// Mở sheet hội thoại: thu thập ngữ cảnh THẬT từ provider (surface, tài
  /// liệu đang mở, bài nghe, từ đến hạn, streak) → controller.beginSession.
  Future<void> _openMascotChatSheet() async {
    final l10n = AppLocalizations.of(context);
    final controller = context.read<MascotController>();
    final text = context.read<TextProvider>();
    final player = context.read<PlayerProvider>();
    final vocab = context.read<VocabularyProvider>();
    final focus = context.read<FocusProvider>();

    final surface = switch (_currentTab) {
      _PrimaryTab.home => l10n.home,
      _PrimaryTab.listen =>
        '${l10n.listen} · ${context.uiText(_listenModeIndex == 0 ? 'Nghe' : (_listenModeIndex == 1 ? 'Nói' : 'Xem'))}',
      _PrimaryTab.read =>
        '${l10n.read} · ${context.uiText(_readModeIndex == 0 ? 'Đọc' : 'Viết')}',
      _PrimaryTab.understand => l10n.understand,
      _PrimaryTab.remember => l10n.remember,
    };

    controller.beginSession(MascotContextData(
      surface: surface,
      documentTitle: text.currentDocument?.title,
      documentExcerpt: text.fullText.isEmpty ? null : text.fullText,
      audioTitle: player.currentSongTitle,
      dueWordCount: vocab.dueCount,
      streakDays: focus.streak,
      isPlaying: player.isPlaying,
    ));

    await showMascotChatSheet(
      context,
      onOpenPalette: _openMascotPalette,
      onOpenFullChat: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AiChatScreen()),
        );
      },
      onHideBubble: _hideMascotBubble,
      // MASCOT-008: card FAQ/tour picker mở overlay tour.
      onStartTour: _startMascotTour,
    );
  }

  /// «Ẩn linh vật» trong sheet: ghi qua singleton (prefs + notify) — Cài
  /// đặt → Giao diện shell đọc lại được để KHÔI PHỤC (bug máy thật
  /// 2026-11-29: ẩn xong không còn đường mở lại).
  void _hideMascotBubble() {
    unawaited(MascotBubbleVisibility.instance.setVisible(false));
  }

  // ═════════════════════════════════════════════════════════════════════════

  Widget _buildCurrentScreen() {
    switch (_currentTab) {
      case _PrimaryTab.home:
        return HomeScreen(
          onNavigateToListen: () => _setListenMode(0),
          onNavigateToSpeak: () => _setListenMode(1),
          onNavigateToWatch: () => _setListenMode(2),
          onNavigateToRead: () => _setReadMode(0),
          onNavigateToWrite: () => _setReadMode(1),
          onNavigateToUnderstand: () => _setPrimaryTab(_PrimaryTab.understand),
          onNavigateToMemory: () => _setPrimaryTab(_PrimaryTab.remember),
          onOpenAiChat: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AiChatScreen()),
            );
          },
          onOpenTextLibrary: _openTextLibrary,
        );
      case _PrimaryTab.listen:
        return LazyIndexedStack(
          key: const ValueKey('listen-modes'),
          index: _listenModeIndex,
          children: [
            (_) => const ListenModeScreen(),
            (_) => SpeakModeScreen(
              onOpenYouGlish: () => _handleTool('youglish'),
              onOpenQuickActions: _openQuickActions,
              onOpenUnderstand: () => _setPrimaryTab(_PrimaryTab.understand),
            ),
            // LISTEN-VIEW-001: embedded → no back button (nothing to pop;
            // popping here would pop the root route = black screen).
            (_) => VideoLibraryScreen(
              showBackButton: false,
              onOpenAudioInListen: _openVideoExportInListen,
            ),
          ],
        );
      case _PrimaryTab.read:
        return LazyIndexedStack(
          key: const ValueKey('read-modes'),
          index: _readModeIndex,
          children: [
            (_) => ReadModeScreen(
              initialSource: _readSource,
              onSourceChanged: (source) => _setReadSource(source),
              sourceCallbacks: ReadSourceCallbacks(
                onOpenDocumentLibrary: _openTextLibrary,
                onOpenWebReader: () => _handleTool('web_reader'),
                onOpenTipitakaLibrary: () => _handleTool('tipitaka'),
              ),
              textActionCallbacks: _readTextActionCallbacks,
              onOpenReadLibrary: _openReadLibrary,
              // READ-UI-120: picker chỉ dựng khi nhóm Nguồn được bung trong
              // «Giao diện shell». Mặc định gộp ⇒ vẫn chỉ 2 icon ở app bar.
              showSourcePicker: true,
              chromeLayout: _readChromeLayout,
              // READ-UI-121: mặc định dock đáy vẫn KHÔNG vẽ ReadTopBar (đúng
              // hợp đồng READ-UI-120, ≤2 hàng chrome). Người dùng chọn
              // «Vị trí công cụ: Trên» thì khôi phục luôn thanh cũ để các
              // nút tùy biến chữ trở về đúng chỗ quen tay.
              showTopBar: !_readChromeLayout.useBottomDock,
            ),
            (_) => WriteStudioScreen(
              onOpenWebReader: () => _handleTool('web_reader'),
              onOpenPdfReader: () => _handleTool('pdf_reader'),
              onOpenQuickActions: _openQuickActions,
            ),
          ],
        );
      case _PrimaryTab.understand:
        return UnderstandWorkspaceScreen(
          initialMode: _understandLearningMode,
          onModeChanged: _handleUnderstandModeChanged,
          showInternalModeTabs: false,
          showWorkspaceHeader: false,
          onOpenSpeakMode: () => _setListenMode(1),
          onOpenYouGlish: () {
            _handleTool('youglish');
          },
          onOpenReview: () {
            _handleTool('review');
          },
          onOpenQuickActions: _openQuickActions,
        );
      case _PrimaryTab.remember:
        return RememberWorkspaceScreen(
          onOpenLearnByHeart: () {
            _handleTool('learn_by_heart');
          },
          onOpenReview: () {
            _handleTool('review');
          },
          onOpenWordList: () {
            _handleTool('word_list');
          },
          onOpenTimeline: () {
            _handleTool('timeline');
          },
          onOpenStats: () {
            _handleTool('stats');
          },
          onOpenMap: () {
            _handleTool('word_map');
          },
          // NHỚ-WORKSPACE-010 — tool tab Nhớ từng "chôn sâu" giờ lộ trên
          // thanh công cụ: đi qua đúng `_handleTool` như Quick Actions.
          onOpenSoundList: () {
            _handleTool('sound_list');
          },
          onOpenWordListStats: () {
            _handleTool('wordlist_stats');
          },
          onOpenTriangle: () {
            _handleTool('triangle');
          },
          onOpenVenn: () {
            _handleTool('venn');
          },
          onOpenYouGlish: () {
            _handleTool('youglish');
          },
          onOpenQuickActions: _openQuickActions,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppGlassSettings.enabled,
      // TAB-ACCENT-001: phát accent của TAB đang mở xuống TOÀN BỘ cây con.
      // Mọi sheet/dialog/panel bên trong tự đọc được mà không phải truyền
      // `accent:` qua từng chỗ gọi (>100 chỗ — quên một chỗ là không có lỗi
      // biên dịch, chỉ lặng lẽ ra jade).
      builder: (context, glassOn, _) => TabAccentScope(
        accent: _currentAccent,
        child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppSurfaceTone.base,
        extendBody: glassOn,
      // Keep the physical drawer side paired with the content-tab side. The
      // same preference also controls the bottom navigation order.
      drawer: _listenFirst
          ? const AudioLibraryDrawer(isLeft: true)
          : const TextLibraryDrawer(isLeft: true),
      endDrawer: _listenFirst
          ? const TextLibraryDrawer(isLeft: false)
          : const AudioLibraryDrawer(isLeft: false),
      drawerEnableOpenDragGesture: !_isHome,
      endDrawerEnableOpenDragGesture: !_isHome,
      body: Stack(
        children: [
          Positioned.fill(
            // GLASS-TAB-001 — quầng nền mang màu tab (đã pha 45% jade):
            // mỗi tab có hướng sáng riêng, nhưng cả app vẫn trong "nước ngọc".
            // Đây là nơi duy nhất màu tab thấm ra toàn màn mà không phải tô
            // từng nút — nên màn nhiều nút (AB loop, đọc + tra từ điển) vẫn
            // giữ được "một điểm nhấn".
            child: AppleGlassAmbientBackdrop(
              accentColor: _currentAccent,
              tabTint: _currentAccent,
            ),
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Builder(
              builder: (bodyContext) {
                final usesSideRail = DesignTokens.deviceClassOf(
                      MediaQuery.sizeOf(bodyContext).width,
                    ) ==
                    DeviceClass.large;
                // Khi `extendBody: glassOn == true` (mặc định), `Scaffold` kéo
                // `body` xuống dưới `bottomNavigationBar` và ghi chiều cao thực
                // của cụm đáy (gồm cả `ShellMiniPlayer` + `_buildBottomNav` +
                // gesture bar) vào `MediaQuery.paddingOf(bodyContext).bottom`.
                final navClearance = usesSideRail
                    ? MediaQuery.viewPaddingOf(bodyContext).bottom
                    : MediaQuery.paddingOf(bodyContext).bottom;
                final mascotBottom =
                    navClearance + (_isHome ? 84.0 : 68.0);

                final content = Stack(
                  children: [
                    Column(
                      children: [
                        _buildAppBar(context),
                        _buildWorkspaceHeader(context),
                        Expanded(
                          child: ClipRect(
                            child: _buildCurrentScreen(),
                          ),
                        ),
                      ],
                    ),
                    // ★ BG-TASK-001 — chip nhiệm vụ chạy nền (import từ điển…):
                    // không chặn điều hướng, bấm vào xem danh sách nhiệm vụ.
                    const BackgroundTaskTray(),
                    // ★ Wordlist floating bubble – persistent TTS across tabs
                    const WordlistBubble(),
                    // ★ Live Cabin floating bubble – persistent STS across tabs
                    const LiveCaptionBubble(),
                    // ★ MASCOT-004 / PLAN-065 — linh vật Sara: bong bóng nổi &
                    // Khung Streamer Cam kéo hút 4 góc mọi tab (ẩn theo prefs;
                    // autohide & tự phóng khi nói bên trong widget), luôn nổi
                    // trên thanh điều hướng & thanh công cụ đáy từng tab.
                    if (_mascotBubbleVisible)
                      MascotStreamerDock(
                        bottom: mascotBottom,
                        dismissBottomInset: navClearance,
                        onDismissByDrag: () {
                          FloatingBubbleDismissController.instance.cancelDrag();
                          HapticFeedback.mediumImpact();
                          unawaited(
                            MascotBubbleVisibility.instance.setVisible(false),
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.uiText(
                                    'Đã ẩn bong bóng Sara · Bật lại trong Cài đặt giao diện shell',
                                  ),
                                ),
                                action: SnackBarAction(
                                  label: context.uiText('Hoàn tác'),
                                  onPressed: () {
                                    unawaited(
                                      MascotBubbleVisibility.instance
                                          .setVisible(true),
                                    );
                                  },
                                ),
                              ),
                            );
                          }
                        },
                        headerChip: MascotProactiveChip(
                          onHintTap: _onMascotHintTap,
                          onSummaryTap: () {
                            unawaited(_onMascotSummaryTap());
                          },
                        ),
                        child: KeyedSubtree(
                          key: _tourKeyMascotBubble,
                          child: MascotBubble(
                            onTap: _openMascotChatSheet,
                            showSagittalToggle:
                                _currentTab == _PrimaryTab.listen &&
                                    _listenModeIndex == 1,
                          ),
                        ),
                      ),
                    FloatingBubbleDismissZone(bottomOffset: navClearance + 14),
                  ],
                );

                // ★ WIN-SHELL-001 — rail dọc phải nằm CẠNH nội dung, không
                // phải DƯỚI nội dung.
                //
                // Bản trước gán `_buildSideRail` vào `Scaffold.bottomNavigationBar`.
                // Đó là ô dành cho thanh NGANG ở đáy: Flutter đo chiều cao của
                // rail (5 tab + mini player ≈ 520 pt) rồi đặt vào đáy màn, còn
                // bề rộng 96 pt thì căn giữa. Kết quả trên Windows/Linux
                // (cửa sổ 1280×720 ≥ 1024 pt ⇒ DeviceClass.large): 5 tab thành
                // MỘT CỘT DỌC 96 pt ở giữa đáy, nội dung bị ép còn ~0 pt nên
                // bấm tab không thấy gì đổi (ảnh owner 2026-12-05).
                //
                // Rail chỉ đúng khi là con của một `Row` có chiều cao đầy đủ.
                // ★ #14: Mini player là thanh NGANG (≥ 280pt), KHÔNG nhét vào
                // rail 96pt kẻo bị cắt mất tiêu đề & nút điều khiển — đặt ở
                // đáy cột nội dung bên phải rail.
                if (!usesSideRail) return content;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSideRail(bodyContext),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: content),
                          if (_shouldShowShellMiniPlayer)
                            SafeArea(
                              top: false,
                              left: false,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 720),
                                  child: _buildShellMiniPlayer(bodyContext),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      // SHELL-MINI-002: mini player nằm TRONG `bottomNavigationBar`, xếp
      // trên nav bằng Column — Flutter tự cộng chiều cao thật của cả cụm, nên
      // không còn 3 hằng số ma thuật (74 / 78 / 66) từng đè lên thanh nav.
      // DESIGN-TOKENS-001 — trên tablet ngang (>=1024pt) 5 tab ở đáy buộc ngón
      // cái đi xa nhất có thể. Đưa sang rail dọc: ngón cái nằm cạnh nội dung.
      // Dưới ngưỡng đó thì giữ nguyên bottom nav — đổi bố cục là thay đổi thói
      // quen, chỉ đáng làm khi có chỗ thật để đổi lấy.
      //
      // ★ WIN-SHELL-001 — rail KHÔNG được đặt ở đây. `bottomNavigationBar` là ô
      // dành cho thanh ngang ở đáy; đặt rail dọc vào đó thì nó thành một cột 96pt
      // lơ lửng giữa đáy màn và ăn hết chỗ của nội dung. Rail nay nằm trong
      // `body` (xem `Row` ở trên), nên ở lớp `large` ô này để `null`.
      bottomNavigationBar:
          DesignTokens.deviceClassOf(MediaQuery.sizeOf(context).width) ==
                  DeviceClass.large
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_shouldShowShellMiniPlayer)
                      _buildShellMiniPlayer(context),
                    _buildBottomNav(context),
                  ],
                ),
        ),
      ),
    );
  }

  void _openLeftLibrary() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openRightLibrary() {
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _openAudioLibrary() {
    if (_listenFirst) {
      _openLeftLibrary();
    } else {
      _openRightLibrary();
    }
  }

  /// PSRC-246 — mở Thư viện đọc THẬT (3 tab Gần đây / Cloud / Thiết bị) như
  /// một route có nút quay lại, thay vì lặp lại drawer «Mở nguồn».
  void _openReadLibrary() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ReadLibraryScreen(showBackButton: true),
      ),
    );
  }

  void _openTextLibrary() {
    if (_listenFirst) {
      _openRightLibrary();
    } else {
      _openLeftLibrary();
    }
  }

  bool get _leftLibraryIsAudio => _listenFirst;

  IconData get _leftLibraryIcon =>
      _leftLibraryIsAudio
          ? Icons.library_music_rounded
          : Icons.menu_book_rounded;

  String get _leftLibraryTooltip =>
      _leftLibraryIsAudio ? 'Thư viện âm thanh' : 'Thư viện văn bản';

  IconData get _rightLibraryIcon =>
      _leftLibraryIsAudio
          ? Icons.menu_book_rounded
          : Icons.library_music_rounded;

  String get _rightLibraryTooltip =>
      _leftLibraryIsAudio ? 'Thư viện văn bản' : 'Thư viện âm thanh';

  /// SAFE-EDGE-001: thanh trên là một hàng TỰ DỰNG trong `body` (shell không
  /// dùng `Scaffold.appBar:`), nên `Scaffold` không cộng inset đỉnh cho nó và
  /// nó nằm lọt dưới vùng giờ/pin/tai thỏ. Đọc `viewPadding.top` (không phải
  /// `padding.top`: `padding` đã bị `SafeArea`/`Scaffold` cắt nên dễ ra 0 =
  /// chừa đúp lần nữa) và chừa đúng MỘT lần tại đây — `SafeArea` của body đã
  /// đặt `top: false` để không cộng hai lần.
  Widget _buildAppBar(BuildContext context) {
    final hasMappedLibraryPair =
        _currentTab != _PrimaryTab.home &&
        _currentTab != _PrimaryTab.remember;
    final rightLibraryIsAudio =
        hasMappedLibraryPair ? !_leftLibraryIsAudio : true;
    final isWatch = _currentTab == _PrimaryTab.listen && _listenModeIndex == 2;
    final showCabin = _currentTab == _PrimaryTab.listen &&
        (_listenModeIndex == 0 || _listenModeIndex == 1);
    final isReader = _currentTab == _PrimaryTab.read && _readModeIndex == 0;

    final topInset = systemTopInset(context);

    return AppleGlassSurface(
      layer: AppGlassLayer.bar,
      solidColor: AppSurfaceTone.elevated,
      accentTint: _currentAccent,
      glassAlpha: 0.88,
      padding: EdgeInsets.fromLTRB(8, 8 + topInset, 8, 8),
      // Tắt gương: viền theo accent như cũ. Bật gương: mép ngọc bích Sara.
      border: Border(
        bottom: BorderSide(
          // Viền thanh: cùng một công thức cho cả 5 tab (Home trước đây
          // đặc cách "trắng 0.16" ⇒ thanh Home không mang bản sắc nào).
          color: _currentAccent.withValues(alpha: 0.28),
        ),
      ),
      glassBorder: Border(
        bottom: BorderSide(color: AppColors.borderJade),
      ),
      child: Row(
        children: [
          // YT-WATCH-QUICK-001 (#5 owner 2026-11-06): tab **Xem** trước đây ẩn
          // nút thư viện trái khi thư viện trái là âm thanh ⇒ góc trên bên
          // trái TRỐNG, còn icon YouTube nằm lẻ loi bên phải (trong header
          // "Video thiết bị"). Nay tab Xem mở đầu bằng 「Thư viện văn bản」
          // đúng như tab Đọc, rồi tới các lối tắt YouTube / Thư viện video.
          ShellActionButton(
            icon: (isReader || isWatch || showCabin)
                ? Icons.menu_book_rounded
                : _leadingIcon,
            color: (isReader || isWatch || showCabin)
                ? TabPalette.read.color
                : _leadingColor,
            tooltip: (isReader || isWatch || showCabin)
                ? context.uiText('Thư viện văn bản')
                : _leadingTooltip,
            onTap: () {
              if (isReader || isWatch) {
                if (isReader && context.read<TextProvider>().hasLyrics) {
                  _openReadLibrary();
                } else {
                  _openTextLibrary();
                }
              } else if (showCabin) {
                _openTextLibrary();
              } else if (_currentTab == _PrimaryTab.home) {
                // PSRC-247 — Home dùng CHUNG nghĩa với các tab khác: thư viện
                // văn bản (robot Model AI đã về header Home).
                _openTextLibrary();
              } else if (_currentTab == _PrimaryTab.remember) {
                _handleTool('word_list');
              } else {
                // The left app-bar slot follows the same left drawer as the
                // Listen/Read order; it never opens the opposite library.
                _openLeftLibrary();
              }
            },
          ),
          if (showCabin)
            ShellActionButton(
              icon: Icons.interpreter_mode_rounded,
              color: AppColors.success,
              tooltip: context.uiText('Dịch Live Cabin'),
              onTap: () => _handleTool('live_cabin'),
            ),
          if (isReader) ...[
            ShellActionButton(
              icon: Icons.public,
              color: TabPalette.read.color,
              tooltip: context.uiText('Web'),
              onTap: () => _setReadSource(ReadContentSource.web, openSource: true),
            ),
            ShellActionButton(
              icon: Icons.temple_buddhist_outlined,
              color: const Color(0xFFDAAD67),
              tooltip: context.uiText('Tam tạng'),
              onTap: () => _setReadSource(ReadContentSource.tipitaka, openSource: true),
            ),
          ],
          // YT-WATCH-QUICK-001: hai lối tắt của tab Xem — đặt SÁT nút thư viện
          // (góc trên trái) thay vì đẩy YouTube sang header bên dưới.
          if (isWatch) ...[
            ShellActionButton(
              icon: Icons.play_circle_filled,
              color: AppColors.danger,
              tooltip: context.uiText('YouTube'),
              onTap: () => _handleTool('youtube_downloader'),
            ),
            ShellActionButton(
              icon: Icons.video_library_outlined,
              color: const Color(0xFF53D6BD),
              tooltip: context.uiText('Thư viện video'),
              onTap: () => _handleTool('video_library'),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(child: _buildTitleSection()),
          const SizedBox(width: 8),
          // MASCOT-008: KeyedSubtree cho tour overlay (nút tia sét nằm trong
          // header theo tab — bước tour tự bỏ qua khi không mount).
          KeyedSubtree(
            key: _tourKeyQuickActions,
            child: ShellActionButton(
              icon: Icons.bolt_rounded,
              color: TabPalette.listen.color,
              tooltip: context.uiText('Công cụ nhanh'),
              onTap: _openQuickActions,
            ),
          ),
          // AUDIT v1.30.1 (mục 6) — «góc trên phải đang hiện 2 lựa chọn ⇒ nhấn
          // vào mở THẲNG bảng cài đặt».
          //
          // Trước: một menu popup bung ra 2 mục «Tùy biến» + «Cài đặt»
          // ⇒ 2 chạm mới tới cài đặt, và «Tùy biến» (panel dock) lại CHỨA
          // thêm 2 chip «Bố cục đọc» + «Cài đặt» (4 tầng cùng đích). Nay:
          //   • MỘT icon ⚙ mở thẳng `ReadSettingsSheet` (nơi duy nhất chứa
          //     cài đặt đọc);
          //   • «Bố cục đọc» (chọn preset, vị trí bản dịch, IPA, một dòng) —
          //     thứ người dùng đổi LIÊN TỤC — không còn nằm sau menu: nó là
          //     chip thường trực ngay cạnh, trong vùng đọc.
          if (isReader) ...[
            ShellActionButton(
              icon: Icons.settings_rounded,
              color: TabPalette.read.color,
              tooltip: context.uiText('Cài đặt'),
              onTap: () => ReadSettingsSheet.show(context),
            ),
            const SizedBox(width: 8),
          ],
          // Tab Xem đã có 「Thư viện văn bản」 ở bên trái ⇒ bỏ nút phải để
          // không có hai nút cùng mở một thư viện (và để tiết kiệm chỗ).
          if (!isReader && !isWatch)
            ShellActionButton(
              icon: !showCabin && hasMappedLibraryPair
                  ? _rightLibraryIcon
                  : Icons.library_music_rounded,
              color: (showCabin || rightLibraryIsAudio)
                  ? TabPalette.listen.color
                  : TabPalette.read.color,
              tooltip: context.uiText(
                !showCabin && hasMappedLibraryPair
                    ? _rightLibraryTooltip
                    : 'Thư viện âm thanh',
              ),
              onTap: !showCabin && hasMappedLibraryPair
                  ? _openRightLibrary
                  : _openAudioLibrary,
            ),
        ],
      ),
    );
  }

  Widget _buildTitleSection() {
    return GestureDetector(
      onTap: _showModeChip ? _handleModeChipTap : null,
      onLongPress: _hasSecondaryModes && _enableLongPressModeSwitch
          ? _toggleCurrentSecondaryMode
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_titleIcon != null) ...[
                Icon(_titleIcon, size: 16, color: _currentAccent),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  _titleText,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: _isHome ? 18 : 15,
                    fontWeight: FontWeight.bold,
                    // Home cũng có màu (xám trầm). Trước đây `Colors.white`
                    // khiến tiêu đề Home sáng hơn mọi thứ khác — mắt bị kéo
                    // lên thanh tiêu đề thay vì nội dung.
                    color: _currentAccent,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          Consumer<PlayerProvider>(
            builder: (_, player, __) {
              // PLAN-057 / ADR-0055: khi đang ở đúng màn phát Tab Nghe
              // (`_listenModeIndex == 0`), tiêu đề bài nghe đã hiển thị nổi bật
              // trên `_SongInfoBar` ngay bên dưới ⇒ không lặp lại lần thứ 2 trên
              // AppBar để giữ thanh tiêu đề thoáng sạch chuẩn Apple Podcasts.
              final showingListenPlayer =
                  _currentTab == _PrimaryTab.listen && _listenModeIndex == 0;
              final showingUnderstandPlayer =
                  _currentTab == _PrimaryTab.understand &&
                      player.currentSongPath != null;
              if (player.currentSongTitle == null ||
                  showingListenPlayer ||
                  showingUnderstandPlayer) {
                return const SizedBox(height: 2);
              }
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  player.currentSongTitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                  ),
                ),
              );
            },
          ),
          if (_hasSecondaryModes &&
              (_showModeChip || _enableLongPressModeSwitch))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ModeHintChip(
                label: _currentModeLabel,
                altLabel: _alternateModeLabel,
                color: _currentAccent,
                compactEnabled: _compactModeSwitch || _autoHideModeSwitch,
                longPressEnabled: _enableLongPressModeSwitch,
                expanded: _showModeSwitch,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceHeader(BuildContext context) {
    final children = <Widget>[];
    // Full-screen library states need their vertical space for content. Keep
    // the mode switch, but suppress the source/action chrome while no item is
    // open in the Listen or Read workspace.
    final listenLibraryFull = _currentTab == _PrimaryTab.listen &&
        _listenModeIndex == 0 &&
        context.watch<PlayerProvider>().currentSongPath == null;
    final readLibraryFull = _currentTab == _PrimaryTab.read &&
        _readModeIndex == 0 &&
        context.watch<TextProvider>().lines.isEmpty;

    if (_hasSecondaryModes) {
      children.add(_buildAnimatedModeSwitch(context));
    }

    switch (_currentTab) {
      case _PrimaryTab.listen:
        if (!listenLibraryFull) children.add(_buildListenContextHeader(context));
        break;
      case _PrimaryTab.read:
        // READ-UI-120: với bố cục dock đáy, 5 nút Công cụ nằm trong panel
        // «Công cụ đọc» của dock (kèm dòng «Áp dụng cho»). Chỉ giữ header
        // cũ khi người dùng chọn «Vị trí công cụ: Trên».
        // Giữ nguyên biểu thức `if (!readLibraryFull && _readModeIndex == 0)`
        // (pin của test owner); điều kiện bố cục dock được lồng bên trong.
        if (!readLibraryFull && _readModeIndex == 0) {
          if (!_readChromeLayout.useBottomDock) {
            children.add(_buildReadContextHeader(context));
          }
        }
        break;
      case _PrimaryTab.understand:
        children.add(_buildUnderstandContextHeader(context));
        break;
      case _PrimaryTab.home:
      case _PrimaryTab.remember:
        break;
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Column(mainAxisSize: MainAxisSize.min, children: children);
  }

  Widget _buildListenContextHeader(BuildContext context) {
    if (_listenModeIndex == 2) {
      // YT-WATCH-QUICK-001 (#5): icon YouTube ĐÃ chuyển lên app bar, sát nút
      // 「Thư viện văn bản」 — bỏ luôn hàng nhãn đơn lẻ «Video thiết bị» bên dưới
      // để tiết kiệm chiều cao cho danh sách video.
      return const SizedBox.shrink();
    }
    if (_listenModeIndex == 0 &&
        context.watch<PlayerProvider>().currentSongPath != null) {
      // PLAN-057 / ADR-0055: khi đang phát âm thanh ở Tab Nghe, trả lại ~48pt
      // chiều cao cho Sóng âm & Karaoke LRC; đổi bài/nguồn đi qua tiêu đề bài
      // hát (`QuickAudioSheet`) hoặc nút Thư viện âm thanh trên AppBar.
      return const SizedBox.shrink();
    }
    final actions = switch (_listenModeIndex) {
      0 => <WorkspaceHeaderAction>[
          WorkspaceHeaderAction(
            label: 'Mở âm thanh',
            icon: Icons.library_music_rounded,
            onPressed: () => _openListenSource(_listenSource),
          ),
        ],
      1 => <WorkspaceHeaderAction>[
          WorkspaceHeaderAction(
            label: 'YouGlish',
            icon: Icons.record_voice_over,
            onPressed: () => _handleTool('youglish'),
          ),
        ],
      _ => <WorkspaceHeaderAction>[],
    };

    return WorkspaceHeaderSurface(
      accent: _currentAccent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AUDIT-2026-10-20 (mục 5): nhãn + nguồn CHUNG MỘT HÀNG (chips
          // cuộn ngang) ⇒ một thanh gọn ≤ 44pt, bấm mũi tên để bung thêm action.
          Row(
            children: [
              WorkspaceHeaderLabel(
                icon: Icons.source_outlined,
                label: context.uiText('Nguồn'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: WorkspaceSourcePicker<ListenContentSource>(
                  items: _listenSourceItems(context),
                  selectedValue: _listenSource,
                  onChanged: (source) =>
                      _setListenSource(source, openSource: true),
                  presentation: WorkspaceNavigationPresentation.chips,
                  menuTooltip: context.uiText('Chọn nguồn'),
                ),
              ),
              IconButton(
                tooltip: context.uiText(_listenToolsExpanded ? 'Thu gọn công cụ' : 'Mở công cụ'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () {
                  final next = !_listenToolsExpanded;
                  setState(() => _listenToolsExpanded = next);
                  unawaited(_storage.saveSetting('listen_workspace_tools_expanded_v1', next));
                },
                icon: Icon(
                  _listenToolsExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          if (_listenToolsExpanded && actions.isNotEmpty) ...[
            const SizedBox(height: 6),
            WorkspaceHeaderActions(dense: true, actions: actions),
          ],
        ],
      ),
    );
  }

  List<WorkspaceNavigationItem<ListenContentSource>> _listenSourceItems(
    BuildContext context,
  ) {
    return [
      WorkspaceNavigationItem<ListenContentSource>(
        value: ListenContentSource.audioLibrary,
        label: context.uiText('Âm thanh'),
        icon: Icons.library_music_rounded,
      ),
      WorkspaceNavigationItem<ListenContentSource>(
        value: ListenContentSource.youtube,
        label: context.uiText('YouTube'),
        icon: Icons.play_circle_filled,
      ),
      WorkspaceNavigationItem<ListenContentSource>(
        value: ListenContentSource.videoLibrary,
        label: context.uiText('Video'),
        icon: Icons.video_library_outlined,
      ),
    ];
  }

  Widget _buildReadContextHeader(BuildContext context) {
    return WorkspaceHeaderSurface(
      accent: _currentAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // READ-ACT-001: cho biết 4 nút dưới đây đang áp dụng lên đoạn nào,
          // thay cho snackbar "Bạn cần bôi chọn một đoạn trước".
          Consumer<TextProvider>(
            builder: (context, textProvider, _) {
              final target = ReadTextActionRunner.targetFor(textProvider);
              if (target == null) return const SizedBox.shrink();
              final scope = target.fromSelection
                  ? context.uiText('đoạn đang chọn')
                  : context.uiText('dòng đang đọc');
              final preview = target.text.length > 42
                  ? '${target.text.substring(0, 42)}…'
                  : target.text;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${context.uiText('Áp dụng cho')}: $scope — $preview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.85),
                  ),
                ),
              );
            },
          ),
          WorkspaceHeaderActions(
            dense: true,
            actions: [
              WorkspaceHeaderAction(
                label: 'Mở nguồn',
                icon: Icons.open_in_new_rounded,
                onPressed: () => _openReadSource(_readSource),
              ),
              WorkspaceHeaderAction(
                label: 'Dịch',
                icon: Icons.translate,
                onPressed: () => _handleReadTextAction(ReadTextAction.translate),
              ),
              WorkspaceHeaderAction(
                label: 'Ngữ pháp',
                icon: Icons.auto_awesome_motion,
                onPressed: () => _handleReadTextAction(ReadTextAction.grammar),
              ),
              WorkspaceHeaderAction(
                label: 'Phát âm',
                icon: Icons.record_voice_over,
                onPressed: () => _handleReadTextAction(ReadTextAction.pronounce),
              ),
              WorkspaceHeaderAction(
                label: 'Từ điển',
                icon: Icons.menu_book,
                onPressed: () => _handleReadTextAction(ReadTextAction.dictionary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUnderstandContextHeader(BuildContext context) {
    return WorkspaceHeaderSurface(
      accent: _currentAccent,
      child: Row(
        children: [
          // AUDIT-2026-10-20 (mục 5): gộp chế độ + trạng thái Audio/Text + Hỏi AI
          // vào MỘT hàng duy nhất ≤ 44pt để không chồng nhiều tầng header.
          Expanded(
            child: WorkspaceModeBar<UnderstandWorkspaceMode>(
              items: _understandModeItems(context),
              selectedValue: _understandMode,
              onChanged: _setUnderstandMode,
              presentation: WorkspaceNavigationPresentation.chips,
              menuTooltip: context.uiText('Chọn chế độ'),
            ),
          ),
          const SizedBox(width: 8),
          Consumer2<PlayerProvider, TextProvider>(
            builder: (context, player, textProvider, _) {
              final hasAudio = player.currentSongPath != null;
              final hasText = textProvider.hasLyrics;
              final bothReady = hasAudio && hasText;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!bothReady) ...[
                    StatusPill(
                      icon: Icons.headphones,
                      label: 'Audio',
                      ready: hasAudio,
                    ),
                    const SizedBox(width: 6),
                    StatusPill(
                      icon: Icons.menu_book,
                      label: 'Text',
                      ready: hasText,
                    ),
                    const SizedBox(width: 6),
                  ],
                  WorkspaceHeaderActionButton(
                    action: WorkspaceHeaderAction(
                      label: 'Hỏi AI',
                      icon: Icons.psychology_outlined,
                      onPressed: () => openUnderstandAiCoach(context),
                    ),
                    compact: true,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<WorkspaceNavigationItem<UnderstandWorkspaceMode>> _understandModeItems(
    BuildContext context,
  ) {
    return [
      WorkspaceNavigationItem<UnderstandWorkspaceMode>(
        value: UnderstandWorkspaceMode.sync,
        label: context.uiText('Đồng bộ'),
        icon: Icons.sync_alt_rounded,
      ),
      WorkspaceNavigationItem<UnderstandWorkspaceMode>(
        value: UnderstandWorkspaceMode.shadowing,
        label: context.uiText('Shadowing'),
        icon: Icons.record_voice_over,
      ),
    ];
  }

  // READ-ACT-001: mọi hành động văn bản của tab Đọc đi qua một bộ chạy duy
  // nhất. Không còn chặn bằng "phải bôi chọn trước" — ReadTextActionRunner
  // tự lùi về dòng đang đọc khi chưa có selection (các chế độ hiển thị theo
  // ô/interlinear không tạo được selection, xem audit 0.10.3 mục 1.b).
  void _handleReadTextAction(ReadTextAction action, {String? selectedText}) {
    unawaited(
      ReadTextActionRunner.run(
        context,
        action,
        selectedText: selectedText,
        onOpenDictionaryManager: () => unawaited(_handleTool('dict_manager')),
      ),
    );
  }

  ReadTextActionCallbacks get _readTextActionCallbacks {
    return ReadTextActionCallbacks(
      onTranslate: (text) =>
          _handleReadTextAction(ReadTextAction.translate, selectedText: text),
      onGrammar: (text) =>
          _handleReadTextAction(ReadTextAction.grammar, selectedText: text),
      onPronounce: (text) =>
          _handleReadTextAction(ReadTextAction.pronounce, selectedText: text),
      onDictionary: (text) =>
          _handleReadTextAction(ReadTextAction.dictionary, selectedText: text),
    );
  }

  void _showWorkspaceSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(message)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildAnimatedModeSwitch(BuildContext context) {
    final show = _showModeSwitch;
    final child = show
        ? _buildModeSwitch(context)
        : const SizedBox(key: ValueKey('mode-switch-hidden'));

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: child,
      ),
    );
  }

  Widget _buildModeSwitch(BuildContext context) {
    final isListen = _showListenModes;
    final labels = isListen ? const ['Nghe', 'Nói', 'Xem'] : const ['Đọc', 'Viết'];
    final selectedIndex = isListen ? _listenModeIndex : _readModeIndex;
    final accent = _currentAccent;

    return AppleGlassSurface(
      key: ValueKey('mode-switch-${_currentTab.name}-$selectedIndex'),
      layer: AppGlassLayer.bar,
      solidColor: AppSurfaceTone.elevated,
      accentTint: accent,
      glassAlpha: 0.88,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 36,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                children: List.generate(labels.length, (index) {
                  final selected = index == selectedIndex;
                  return Expanded(
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (isListen) {
                          _setListenMode(index);
                        } else {
                          _setReadMode(index);
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? accent.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: selected
                              ? Border.all(color: accent.withValues(alpha: 0.35))
                              : null,
                        ),
                        child: Text(
                          context.uiText(labels[index]),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? accent : Colors.grey[400],
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          // IN4-31: dấu X để TẮT chế độ tự ẩn — thanh mode giữ hiện.
          if (_autoHideModeSwitch)
            IconButton(
              tooltip: context.uiText('Tắt tự ẩn thanh chế độ'),
              onPressed: _disableAutoHideModeSwitch,
              icon: const Icon(Icons.close, size: 18, color: Colors.white54),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            ),
        ],
      ),
    );
  }

  /// Widget THUẦN (không bọc `Expanded`): bottom nav tự bọc `Expanded`,
  /// còn rail dọc thì không có khái niệm "giãn ngang". Trước đây hàm này trả
  /// `Expanded` nên không tái dùng được cho thanh dọc.
  Widget _listenNavItem(AppLocalizations l10n) {
    return BottomNavItem(
        key: _tourKeyTabListen, // MASCOT-008 tour
        label: l10n.listen,
        selected: _currentTab == _PrimaryTab.listen,
        // Màu CỦA CHÍNH TAB NÀY, không phải của tab đang mở: mỗi mục nav
        // luôn giữ bản sắc của nó, chỉ đậm lên khi được chọn.
        color: _currentTab == _PrimaryTab.listen
            ? _currentAccent
            : TabPalette.listen.color,
        icon: Icons.headphones_outlined,
        selectedIcon: Icons.headphones,
        showLongPressHint: _enableLongPressModeSwitch,
        onTap: () {
          HapticFeedback.selectionClick();
          _setPrimaryTab(_PrimaryTab.listen);
        },
        onLongPress: _enableLongPressModeSwitch
            ? () {
                HapticFeedback.mediumImpact();
                _setListenMode(1);
              }
            : null,
    );
  }

  Widget _readNavItem(AppLocalizations l10n) {
    return BottomNavItem(
        key: _tourKeyTabRead, // MASCOT-008 tour
        label: l10n.read,
        selected: _currentTab == _PrimaryTab.read,
        color: _currentTab == _PrimaryTab.read
            ? _currentAccent
            : TabPalette.read.color,
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book,
        showLongPressHint: _enableLongPressModeSwitch,
        onTap: () {
          HapticFeedback.selectionClick();
          _setPrimaryTab(_PrimaryTab.read);
        },
        onLongPress: _enableLongPressModeSwitch
            ? () {
                HapticFeedback.mediumImpact();
                _setReadMode(1);
              }
            : null,
    );
  }

  /// SHELL-MINI-002 — mini player dạng "hàng trước nav" thay vì nhảy tự do
  /// trong `Stack`. Trước đây nó là `Positioned`/`margin` đáy với ba hằng số
  /// cứng (74, 78, 66) không đọc chiều cao thật của BottomNav ⇒ trên máy có
  /// tai thỏ / gesture bar nó bị nav che một nửa. Đặt trong `Column` của
  /// `bottomNavigationBar` thì chiều cao được Flutter tính, luôn xếp trên nav.
  Widget _buildShellMiniPlayer(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, player, _) {
        if (player.currentSongPath == null && !player.isQueueLoading) {
          return const SizedBox.shrink();
        }
        return Dismissible(
          key: const ValueKey('session-mini-player'),
          direction: DismissDirection.horizontal,
          background: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 24),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.close, color: Colors.redAccent, size: 18),
                SizedBox(width: 6),
                Text('Vuốt để ẩn',
                    style:
                        TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
            ),
          ),
          secondaryBackground: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Vuốt để ẩn',
                    style:
                        TextStyle(color: Colors.redAccent, fontSize: 12)),
                SizedBox(width: 6),
                Icon(Icons.close, color: Colors.redAccent, size: 18),
              ],
            ),
          ),
          onDismissed: (_) {
            HapticFeedback.mediumImpact();
            player.clearCurrentSong();
          },
          child: MiniPlayer(
            // Chỉ còn lề hai bên + đáy mảnh: khoảng cách tới nav do layout
            // Column quyết định, không phải hằng số ở đây.
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            onTap: () => _setListenMode(0),
          ),
        );
      },
    );
  }

  /// DESIGN-TOKENS-001 — rail dọc cho màn rộng (>=1024pt).
  ///
  /// ★ WIN-SHELL-001 — LUÔN gọi trong một `Row` (cạnh `Expanded` nội dung),
  /// KHÔNG BAO GIỜ truyền vào `Scaffold.bottomNavigationBar`. Widget này là
  /// `SizedBox(width: 96)` + `Column` dọc; đặt vào ô đáy thì Flutter đo chiều
  /// cao (~520pt) rồi vẽ thành dải ngang ở đáy, nội dung còn 0pt — đúng lỗi
  /// bản Windows/Linux 1.35.0–1.36.0. Test pin:
  /// `test/theme/shell_side_rail_layout_test.dart`.
  ///
  /// Vì sao không dùng `NavigationRail` của Material: nó tự vẽ nền/chỉ số theo
  /// Material 3, sẽ phá bảng màu kính của app. Ở đây tái dùng đúng các
  /// `BottomNavItem` đã có (cùng icon, cùng nhãn, cùng haptic, cùng tour key)
  /// để hai bố cục không bao giờ lệch nội dung.
  ///
  /// Mini player vẫn nằm dưới rail — nó thuộc về "đang phát", không thuộc
  /// điều hướng, nên đứng ngoài nhóm tab.
  Widget _buildSideRail(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = <Widget>[];

    void add(Widget Function() build) => items.add(build());

    add(() => BottomNavItem(
          key: _tourKeyTabHome,
          label: l10n.home,
          selected: _currentTab == _PrimaryTab.home,
          // Home không còn "không có màu": xám trầm L=0.676 đạt 5.16:1 trên
          // mọi bậc nền — đọc được như chữ, không chói như trắng tinh.
          color: TabPalette.home.color,
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          onTap: () {
            HapticFeedback.selectionClick();
            _setPrimaryTab(_PrimaryTab.home);
          },
        ));

    if (_listenFirst) {
      add(() => _listenNavItem(l10n));
      add(() => _readNavItem(l10n));
    } else {
      add(() => _readNavItem(l10n));
      add(() => _listenNavItem(l10n));
    }

    add(() => BottomNavItem(
          key: _tourKeyTabUnderstand,
          label: l10n.understand,
          selected: _currentTab == _PrimaryTab.understand,
          color: _currentTab == _PrimaryTab.understand
              ? _currentAccent
              : TabPalette.understand.color,
          icon: Icons.lightbulb_outline,
          selectedIcon: Icons.lightbulb,
          onTap: () {
            HapticFeedback.selectionClick();
            _setPrimaryTab(_PrimaryTab.understand);
          },
        ));

    add(() => BottomNavItem(
          key: _tourKeyTabRemember,
          label: l10n.remember,
          selected: _currentTab == _PrimaryTab.remember,
          color: _currentTab == _PrimaryTab.remember
              ? _currentAccent
              : TabPalette.remember.color,
          icon: Icons.psychology_outlined,
          selectedIcon: Icons.psychology,
          onTap: () {
            HapticFeedback.selectionClick();
            _setPrimaryTab(_PrimaryTab.remember);
          },
        ));

    return SizedBox(
      width: 96,
      child: AppleGlassSurface(
        layer: AppGlassLayer.bar,
        solidColor: AppSurfaceTone.elevated,
        accentTint: _currentAccent,
        glassAlpha: 0.88,
        glassBorder: const Border(
          right: BorderSide(color: AppColors.borderJade),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: item,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final orderedContentTabs = _listenFirst
        ? <Widget>[
            Expanded(child: _listenNavItem(l10n)),
            Expanded(child: _readNavItem(l10n)),
          ]
        : <Widget>[
            Expanded(child: _readNavItem(l10n)),
            Expanded(child: _listenNavItem(l10n)),
          ];

    return AppleGlassSurface(
      layer: AppGlassLayer.bar,
      solidColor: AppSurfaceTone.elevated,
      accentTint: _currentAccent,
      glassAlpha: 0.88,
      border: Border(
        top: BorderSide(
          // Viền thanh: cùng một công thức cho cả 5 tab (Home trước đây
          // đặc cách "trắng 0.16" ⇒ thanh Home không mang bản sắc nào).
          color: _currentAccent.withValues(alpha: 0.28),
        ),
      ),
      glassBorder: Border(
        top: BorderSide(color: AppColors.borderJade),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: BottomNavItem(
                  key: _tourKeyTabHome, // MASCOT-008 tour
                  label: l10n.home,
                  selected: _currentTab == _PrimaryTab.home,
                  color: TabPalette.home.color,
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _setPrimaryTab(_PrimaryTab.home);
                  },
                ),
              ),
              ...orderedContentTabs,
              Expanded(
                child: BottomNavItem(
                  key: _tourKeyTabUnderstand, // MASCOT-008 tour
                  label: l10n.understand,
                  selected: _currentTab == _PrimaryTab.understand,
                  color: _currentTab == _PrimaryTab.understand
                      ? _currentAccent
                      : TabPalette.understand.color,
                  icon: Icons.lightbulb_outline,
                  selectedIcon: Icons.lightbulb,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _setPrimaryTab(_PrimaryTab.understand);
                  },
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: MemoryProvider.controller,
                  builder: (_, __) => Consumer<VocabularyProvider>(
                    builder: (_, vocab, __) {
                      final unifiedDue = computeUnifiedRememberCounts(
                        vocabWords: vocab.allWords,
                        memoryItems: MemoryProvider.controller.allItems,
                      ).dueCount;
                      return BottomNavItem(
                        key: _tourKeyTabRemember, // MASCOT-008 tour
                        label: l10n.remember,
                        selected: _currentTab == _PrimaryTab.remember,
                        color: _currentTab == _PrimaryTab.remember
                            ? _currentAccent
                            : TabPalette.remember.color,
                        icon: Icons.psychology_outlined,
                        selectedIcon: Icons.psychology,
                        badgeText: unifiedDue > 0
                            ? (unifiedDue > 99 ? '99+' : '$unifiedDue')
                            : null,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _setPrimaryTab(_PrimaryTab.remember);
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),

            ),
          ),
    
    );
  }
}


/// PSRC-222: triển khai `IncomingFileOpenHost` gắn vào `_MainShellState` để
/// định tuyến tệp mở từ ngoài ứng dụng (cả khởi động lạnh lẫn `onNewIntent`).
class _MainShellIncomingFileHost implements IncomingFileOpenHost {
  const _MainShellIncomingFileHost(this._shell);

  final _MainShellState _shell;

  @override
  bool get isReady => _shell.mounted;

  @override
  Future<void> openPdf({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingPdf(localPath);

  @override
  Future<void> openTextDocument({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingTextDocument(localPath, displayName);

  @override
  Future<void> openAudio({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingAudio(localPath, displayName);

  @override
  Future<void> openVideo({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingVideo(localPath, displayName);

  @override
  Future<void> openDictionary({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingDictionary();

  @override
  Future<void> openWebBundle({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingWebBundle(localPath, displayName);

  @override
  Future<void> openSlides({
    required String localPath,
    required String displayName,
  }) =>
      _shell._openIncomingSlides(localPath);

  @override
  void showUnsupportedMessage({
    required IncomingUnsupportedReason reason,
    required String displayName,
  }) {
    if (reason == IncomingUnsupportedReason.legacyDoc) {
      _shell._showIncomingSnack(
        'Định dạng .doc (Word 97–2003) chưa hỗ trợ — hãy lưu lại thành .docx hoặc .txt.',
      );
      return;
    }
    _shell._showIncomingSnack(
      'Định dạng tệp này chưa được In4Up hỗ trợ ($displayName).',
    );
  }

  @override
  void showOpenError({required String displayName}) {
    _shell._showIncomingSnack('Không mở được tệp: $displayName');
  }
}

/// PLAN-050 · ADR-0036: triển khai `WidgetActionHost` gắn vào `_MainShellState`
/// để xử lý mọi hành động 1-chạm từ Widget / App Shortcut / Quick Settings Tile.
class _MainShellWidgetActionHost implements WidgetActionHost {
  const _MainShellWidgetActionHost(this._shell);

  final _MainShellState _shell;

  @override
  bool get isReady => _shell.mounted;

  @override
  Future<void> dispatchWidgetAction(WidgetActionRequest request) =>
      _shell._executeWidgetAction(request);
}
