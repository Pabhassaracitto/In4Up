import '../pdf_reader/services/reader_speed.dart';
import 'js/reader_follow_js.dart';
// ignore_for_file: use_build_context_synchronously
//
// ★ FIX WINDOWS: dùng webview_win_floating (như YouGlishWidget)
//   thay vì placeholder text "đang được phát triển"
// Android: giữ nguyên webview_flutter

import 'dart:async';

import 'package:in4up/features/tts/widgets/reader_voice_tile.dart';
import 'package:in4up/features/tts/reader_voice_preference.dart';
import 'dart:convert';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_win_floating/webview_win_floating.dart';

import '../../features/dictionary/widgets/dictionary_selection_action.dart';
import '../../features/grammar/grammar.dart';
import '../../features/writing/models/writing_source_request.dart';
import '../../screens/read_mode/sheets/read_selection_sheets.dart';
import '../../models/color_mode.dart';
import '../../models/vocab_context.dart';
import '../../providers/player_provider.dart';
import '../../providers/text_provider.dart';
import '../../widgets/selection_save_sheet.dart';
import '../mascot/widgets/reader_mascot_dock.dart';
import '../web_core/linux_external_browser_screen.dart';
import 'js/web_reader_js.dart';
import 'services/web_auth_handoff.dart';
import 'services/web_inapp_login.dart';
import 'services/web_popup_bridge.dart';
import 'services/web_bundle.dart';
import 'services/web_bundle_server.dart';
import 'web_reader_controller.dart';
import 'widgets/web_extraction_batch_sheet.dart';
import 'widgets/web_page_translate_sheet.dart';
import 'widgets/web_reader_home_view.dart';
import '../../utils/system_insets.dart';
import 'widgets/web_reader_toolbar.dart';
import 'widgets/web_word_tap_sheet.dart';
import '../../core/theme/tab_palette.dart';
class WebReaderScreen extends StatelessWidget {
  final String? initialUrl;
  final String? initialFocusTerm;
  final VocabContext? initialFocusContext;

  /// Khi true, reader trở thành màn hình chọn nguồn cho Writing Studio thay vì
  /// chỉ là một trình đọc độc lập.
  final bool writingMode;

  /// PLAN-064 — Thư mục bundle offline (đã giải nén, có manifest.json).
  /// Khi có giá trị, reader khởi động local HTTP server (127.0.0.1) và
  /// render nội dung offline thay vì load URL online.
  final String? initialBundleDir;

  const WebReaderScreen({
    super.key,
    this.initialUrl,
    this.initialFocusTerm,
    this.initialFocusContext,
    this.writingMode = false,
    this.initialBundleDir,
  });

  @override
  Widget build(BuildContext context) {
    if (Platform.isLinux) {
      return LinuxExternalBrowserScreen(
        initialInput: initialUrl ?? '',
        normalizeInput: WebReaderController.normalizeUrl,
      );
    }
    return _EmbeddedWebReaderScreen(
      initialUrl: initialUrl,
      initialFocusTerm: initialFocusTerm,
      initialFocusContext: initialFocusContext,
      writingMode: writingMode,
      initialBundleDir: initialBundleDir,
    );
  }
}

class _EmbeddedWebReaderScreen extends StatefulWidget {
  final String? initialUrl;
  final String? initialFocusTerm;
  final VocabContext? initialFocusContext;
  final bool writingMode;
  final String? initialBundleDir;

  const _EmbeddedWebReaderScreen({
    this.initialUrl,
    this.initialFocusTerm,
    this.initialFocusContext,
    required this.writingMode,
    this.initialBundleDir,
  });

  @override
  State<_EmbeddedWebReaderScreen> createState() => _WebReaderScreenState();
}

class _WebReaderScreenState extends State<_EmbeddedWebReaderScreen>
    with WidgetsBindingObserver
    implements WebPopupHost {
  late final WebReaderController _controller;

  WebViewController? _mobileCtrl;
  WinWebViewController? _winCtrl;

  bool _showSelectionBar = false;
  String _selectionText = '';
  DateTime? _lastSnackbar;
  bool _showDashboard = false;
  bool _lastSpeaking = false;
  bool _lastPaused = false;

  /// PLAN-064 — Local HTTP server phục vụ bundle offline.
  WebBundleServer? _bundleServer;
  String? _bundleEntry;
  bool _bundleMode = false;

  @override
  void initState() {
    super.initState();
    _bundleMode = widget.initialBundleDir != null &&
        widget.initialBundleDir!.trim().isNotEmpty;
    _showDashboard =
        !_bundleMode &&
            (widget.initialUrl == null || widget.initialUrl!.trim().isEmpty);
    _controller = WebReaderController();
    _controller.addListener(_onStateChanged);
    // WEB-AUTH-HANDOFF-001: nạp sẵn danh sách "luôn mở bằng trình duyệt" để
    // `onNavigationRequest` (đồng bộ) kiểm tra được ngay.
    unawaited(WebExternalSitesStore.instance.load());
    // WEB-LOGIN-INAPP-001: cài đặt đăng nhập trong app (chế độ tương thích
    // Google mặc định TẮT + tên miền đã chọn đăng nhập trong app).
    unawaited(WebInAppLoginStore.instance.load());
    // WEB-AUTH-HANDOFF-002: quay về từ trình duyệt ⇒ nạp lại trang để site
    // không đứng mãi ở "Đang chuyển sang trang Google…".
    WidgetsBinding.instance.addObserver(this);

    if (Platform.isWindows) {
      _initWindows();
    } else {
      _initMobile();
    }

    if (_bundleMode) {
      _startBundleServer();
    }
  }

  Future<void> _startBundleServer() async {
    final dir = widget.initialBundleDir!;
    try {
      final manifest = WebBundleStore.readManifestFromDir(dir);
      _bundleEntry = manifest.entry;
      _bundleServer = await WebBundleServer.start(
        root: dir,
        entry: manifest.entry,
      );
      _bundleMode = true;
      final url = _bundleServer!.entryUrl(manifest.entry);
      if (mounted) {
        setState(() => _showDashboard = false);
      }
      if (Platform.isWindows) {
        await _winCtrl?.loadRequest(Uri.parse(url));
      } else {
        await _mobileCtrl?.loadRequest(Uri.parse(url));
      }
    } catch (e) {
      debugPrint('WebReader bundle server error: $e');
      _bundleMode = false;
      _showSnack('Không khởi động được gói web offline');
    }
  }

  int? _selectionReadingOffset;
  ColorMode _lastColorMode = ColorMode.none;
  int _lastHighlightVersion = 0;

  void _onStateChanged() {
    if (!mounted) {
      return;
    }

    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? false;
    if (!isCurrentRoute) return;

    final colorModeChanged = _controller.colorMode != _lastColorMode;
    final highlightChanged =
        _controller.highlightVersion != _lastHighlightVersion;
    unawaited(_runJS(readerFollowScript(
      _controller.articleCues.map((cue) => cue.text).toList(),
      _controller.articleCueIndex,
      karaoke: _controller.followPolicy.karaoke,
      autoScroll: _controller.followPolicy.autoScroll,
    )));
    setState(() {});
    final audioChanged = _controller.isSpeaking != _lastSpeaking ||
        _controller.isPaused != _lastPaused;
    if (audioChanged) {
      _lastSpeaking = _controller.isSpeaking;
      _lastPaused = _controller.isPaused;
      setState(() {});
    }

    if (colorModeChanged || highlightChanged) {
      _lastColorMode = _controller.colorMode;
      _lastHighlightVersion = _controller.highlightVersion;
      // READ-630-03: recall markers bật cũng cần inject script (marker + tap)
      final shouldApply =
          _controller.colorMode != ColorMode.none || _controller.showRecallMarkers;
      if (shouldApply) {
        _applyHighlight();
      } else {
        _removeHighlight();
      }
      _updateFab();
      // READ-630-03: rebuild toolbar + legend khi toggle recall markers
      // (highlightVersion tăng khi bật/tắt marker)
      if (mounted) setState(() {});
    }
  }

  void _initMobile() {
    _mobileCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0D1117))
      ..addJavaScriptChannel(
        'in4upChannel',
        onMessageReceived: _onJsMessage,
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (url) {
          _rememberSitePage(url);
          _controller.onPageStarted(url);
          if (mounted) {
            setState(() {
              _showDashboard = false;
              _showSelectionBar = false;
              _selectionText = '';
            });
          }
        },
        onProgress: (p) => _controller.onProgress(p),
        onPageFinished: _onPageFinished,
        onWebResourceError: (err) {
          if (err.isForMainFrame == true) {
            debugPrint('WebReader error: ${err.description}');
            // WEB-THUA-TU-PHAP-001 (THƯ-58 mục 3): trang chính tải lỗi
            // (mất mạng…) ⇒ hiện overlay "Không thể tải trang / Thử lại"
            // sẵn có thay vì để spinner tắt bằng watchdog rồi đứng ở trang
            // trống như thể đã tải. Chỉ khi đang loading (lỗi phụ tới muộn
            // không che trang đã đọc xong), và không áp trong bundle offline.
            if (!_bundleMode &&
                _controller.state == WebReaderState.loading) {
              _controller.onError(err.description);
            }
          }
        },
        onNavigationRequest: (req) =>
            _decideNavigation(req.url, isMainFrame: req.isMainFrame),
      ));
    // WEB-LOGIN-INAPP-001: gắn popup đăng nhập thật sau frame đầu (nhãn cần
    // Localizations — không đọc được trong initState).
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(_attachPopupBridge()));

    if (_bundleMode && _bundleServer != null) {
      final url = _bundleServer!.entryUrl(_bundleEntry ?? 'index.html');
      _mobileCtrl!.loadRequest(Uri.parse(url));
      return;
    }
    final url = widget.initialUrl == null
        ? ''
        : WebReaderController.normalizeUrl(widget.initialUrl!);
    if (url.isNotEmpty) {
      unawaited(_loadOrHandoff(Uri.parse(url)));
    }
  }

  /// PLAN-064 — Chỉ cho phép navigation vào origin localhost của bundle
  /// server (chặn link ra ngoài — CHM cũ có thể chứa script gọi ra ngoài).
  bool _isBundleOrigin(Uri uri) {
    final server = _bundleServer;
    if (server == null) return false;
    return uri.scheme == 'http' &&
        uri.host == '127.0.0.1' &&
        uri.port == server.port;
  }

  void _initWindows() {
    _winCtrl = WinWebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0D1117))
      ..addJavaScriptChannel(
        'in4upChannel',
        onMessageReceived: _onJsMessage,
      )
      ..setNavigationDelegate(WinNavigationDelegate(
        onPageStarted: (url) {
          _rememberSitePage(url);
          _controller.onPageStarted(url);
          if (mounted) {
            setState(() {
              _showDashboard = false;
              _showSelectionBar = false;
              _selectionText = '';
            });
          }
        },
        onProgress: (p) => _controller.onProgress(p),
        onPageFinished: _onPageFinishedWin,
        onWebResourceError: (err) {
          debugPrint('WebReader Windows error: ${err.description}');
        },
        onNavigationRequest: (req) =>
            _decideNavigation(req.url, isMainFrame: req.isMainFrame),
      ));

    if (_bundleMode && _bundleServer != null) {
      final url = _bundleServer!.entryUrl(_bundleEntry ?? 'index.html');
      _winCtrl!.loadRequest(Uri.parse(url));
      return;
    }
    final url = widget.initialUrl == null
        ? ''
        : WebReaderController.normalizeUrl(widget.initialUrl!);
    if (url.isNotEmpty) {
      unawaited(_loadOrHandoff(Uri.parse(url)));
    }
  }

  Future<void> _navigate(String urlOrCommand) async {
    // Không để giọng của bài cũ tiếp tục khi người dùng chuyển trang.
    if (_controller.isSpeaking || _controller.isPaused) {
      await _controller.stopTts();
    }
    if (urlOrCommand.isEmpty) {
      if (mounted) {
        setState(() {
          _showDashboard = true;
          _showSelectionBar = false;
          _selectionText = '';
        });
      }
      return;
    }

    if (urlOrCommand == '__back__') {
      await _mobileCtrl?.goBack();
      await _winCtrl?.goBack();
      return;
    }

    if (urlOrCommand == '__forward__') {
      await _mobileCtrl?.goForward();
      await _winCtrl?.goForward();
      return;
    }

    if (_bundleMode && _bundleServer != null) {
      // Bundle mode: chỉ cho phép navigation vào origin localhost.
      final uri = Uri.tryParse(urlOrCommand);
      if (uri != null && _isBundleOrigin(uri)) {
        if (mounted) {
          setState(() {
            _showDashboard = false;
          });
        }
        await _mobileCtrl?.loadRequest(uri);
        await _winCtrl?.loadRequest(uri);
      }
      return;
    }

    final normalized = WebReaderController.normalizeUrl(urlOrCommand);
    if (normalized.isEmpty) return;

    final uri = Uri.parse(normalized);
    // WEB-AUTH-HANDOFF-001: tên miền đã chọn "Luôn mở bằng trình duyệt".
    if (await WebExternalSitesStore.instance.contains(uri.host)) {
      await _openRememberedSite(uri);
      return;
    }

    if (mounted) {
      setState(() {
        _showDashboard = false;
      });
    }

    await _mobileCtrl?.loadRequest(uri);
    await _winCtrl?.loadRequest(uri);
  }

  // ─── WEB-AUTH-HANDOFF-001: đăng nhập Google/Firebase ─────────
  //
  // Xem giải thích nguyên nhân gốc ở `services/web_auth_handoff.dart`.
  // Tóm tắt: WebView nhúng làm mất sessionStorage giữa các lần chuyển hướng
  // đăng nhập (lỗi "missing initial state") và Google chặn OAuth trong WebView.
  // ⇒ chặn bước đăng nhập, mở lại TRANG GỐC bằng trình duyệt hệ thống trong app
  // (Custom Tabs / SFSafariViewController) — dùng chung cookie với trình duyệt máy.

  bool _authSheetOpen = false;

  /// Trang SITE gần nhất (không phải trang Google/IdP). Popup đăng nhập nạp đè
  /// vào reader làm `currentUrl` thành trang Google — handoff phải mở lại
  /// trang này chứ không phải trang Google (WEB-AUTH-HANDOFF-002).
  String? _lastSiteUrl;

  /// Đã chuyển sang trình duyệt để đăng nhập ⇒ khi app quay lại thì nạp lại
  /// trang (site đang đứng ở trạng thái "đang chuyển hướng").
  bool _reloadOnResume = false;

  void _rememberSitePage(String url) {
    if (_bundleMode) return;
    if (WebAuthHandoff.isSitePage(Uri.tryParse(url))) _lastSiteUrl = url;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_reloadOnResume) return;
    _reloadOnResume = false;
    unawaited(_recoverStuckPage());
  }

  String? _lastRecoverUrl;
  DateTime? _lastRecoverAt;

  /// Nạp lại trang site gần nhất trong khung đọc — gỡ trạng thái treo sau khi
  /// bước đăng nhập / mở trình duyệt bị chặn khỏi WebView.
  ///
  /// Mỗi URL tối đa một lần / 15 giây: trang TỰ chuyển sang đăng nhập ngay khi
  /// nạp sẽ không thành vòng lặp nạp lại → sheet → nạp lại.
  Future<void> _recoverStuckPage() async {
    if (!mounted || _bundleMode) return;
    final url = _lastSiteUrl ?? _controller.currentUrl;
    final uri = Uri.tryParse(url);
    if (!WebAuthHandoff.isSitePage(uri)) return;
    final now = DateTime.now();
    final last = _lastRecoverAt;
    if (_lastRecoverUrl == url &&
        last != null &&
        now.difference(last) < const Duration(seconds: 15)) {
      return;
    }
    _lastRecoverUrl = url;
    _lastRecoverAt = now;
    // Tên miền "luôn mở bằng trình duyệt" thì đừng bật trình duyệt lần nữa.
    if (WebAuthHandoff.hostMatches(
      uri!.host,
      WebExternalSitesStore.instance.cached,
    )) {
      return;
    }
    await _mobileCtrl?.loadRequest(uri);
    await _winCtrl?.loadRequest(uri);
  }

  NavigationDecision _decideNavigation(String url, {required bool isMainFrame}) {
    final uri = Uri.tryParse(url);
    if (_bundleMode) {
      return isMainFrame && uri != null && _isBundleOrigin(uri)
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    // WEB-AUTH-HANDOFF-002: `intent://`, `googlechrome://`, `mailto:`, … —
    // WebView không nạp được ⇒ trước đây lỗi im lặng, trang đứng mãi.
    final schemeAction = WebAuthHandoff.classifyNonWebScheme(url);
    if (schemeAction != null) {
      if (isMainFrame) unawaited(_handleSchemeAction(schemeAction));
      return NavigationDecision.prevent;
    }
    if (uri == null) {
      return isMainFrame
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    if (isMainFrame) {
      if (WebAuthHandoff.isLoginNavigation(uri)) {
        // WEB-LOGIN-INAPP-001: người dùng đã chọn đăng nhập trong app.
        if (_loginAllowedInApp()) return _navigateWithCompat(uri);
        unawaited(_offerAuthHandoff(uri));
        return NavigationDecision.prevent;
      }
      if (WebAuthHandoff.hostMatches(
        uri.host,
        WebExternalSitesStore.instance.cached,
      )) {
        unawaited(_openRememberedSite(uri));
        return NavigationDecision.prevent;
      }
      return _navigateWithCompat(uri);
    }
    // Subframe: vẫn chặn mặc định (quảng cáo/tracker), chỉ mở cho iframe hỗ
    // trợ đăng nhập (Firebase `/__/auth/iframe`, reCAPTCHA, Google Sign-In).
    return WebAuthHandoff.isAuthSupportFrame(uri)
        ? NavigationDecision.navigate
        : NavigationDecision.prevent;
  }

  Future<void> _handleSchemeAction(WebSchemeAction action) async {
    switch (action.kind) {
      case WebSchemeActionKind.openInBrowser:
        // Trang tự yêu cầu rời WebView (thường để đăng nhập Google).
        await _offerAuthHandoff(action.target, siteRequested: true);
      case WebSchemeActionKind.loadFallback:
        await _loadOrHandoff(action.target);
      case WebSchemeActionKind.launchExternal:
        var opened = false;
        try {
          opened = await launchUrl(
            action.target,
            mode: LaunchMode.externalApplication,
          );
        } catch (e) {
          debugPrint('WebReader external scheme error: $e');
        }
        if (opened) return;
        final fallback = action.fallback;
        if (fallback != null) {
          await _loadOrHandoff(fallback);
        } else {
          _showSnack('Không mở được liên kết này');
        }
    }
  }

  /// Nạp URL vào WebView, trừ khi tên miền đã được ghi nhớ "mở bằng trình duyệt".
  Future<void> _loadOrHandoff(Uri uri) async {
    if (await WebExternalSitesStore.instance.contains(uri.host)) {
      await _openRememberedSite(uri);
      return;
    }
    // WEB-LOGIN-INAPP-001: vào tên miền "đăng nhập trong app" (chế độ tương
    // thích bật) ⇒ đặt UA trước khi nạp.
    if (_inAppLoginAvailable) {
      final store = WebInAppLoginStore.instance;
      final want = WebInAppLogin.wantsCompat(
        uri: uri,
        enabled: store.compatEnabled,
        hosts: store.hosts,
        siteHost: _siteHost,
      );
      _lastMainHost = uri.host;
      if (want != _mainCompatActive) {
        await _switchMainCompat(want, uri);
        return;
      }
    }
    await _mobileCtrl?.loadRequest(uri);
    await _winCtrl?.loadRequest(uri);
  }

  /// Mở bằng trình duyệt hệ thống trong app; lùi về app trình duyệt ngoài.
  Future<bool> _openInBrowser(Uri uri) async {
    final preferInApp = Platform.isAndroid || Platform.isIOS;
    try {
      // Android: Custom Tabs chỉ dùng được khi máy có trình duyệt hỗ trợ
      // (cần `<queries>` CustomTabsService trong manifest). Không hỗ trợ thì
      // url_launcher sẽ lùi về WebView riêng — chính là thứ gây lỗi — nên
      // kiểm tra trước và dùng trình duyệt ngoài thay thế.
      if (preferInApp &&
          await supportsLaunchMode(LaunchMode.inAppBrowserView) &&
          await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) {
        return true;
      }
    } catch (e) {
      debugPrint('WebReader inAppBrowserView error: $e');
    }
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (e) {
      debugPrint('WebReader externalApplication error: $e');
    }
    _showSnack('Không mở được trình duyệt');
    return false;
  }

  Future<void> _openCurrentPageInBrowser() async {
    final uri = Uri.tryParse(_controller.currentUrl);
    if (uri == null || uri.host.isEmpty) return;
    await _openInBrowser(uri);
  }

  Future<void> _openRememberedSite(Uri uri) async {
    final opened = await _openInBrowser(uri);
    if (!mounted) return;
    if (_controller.currentUrl.isEmpty && !_showDashboard) {
      setState(() => _showDashboard = true);
    }
    if (!opened) return;
    final host = WebAuthHandoff.normalizeHost(uri.host);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context
              .uiText('Đã mở {value0} bằng trình duyệt (trang cần đăng nhập)')
              .replaceAll('{value0}', host),
        ),
        backgroundColor: const Color(0xFF1A237E),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        action: SnackBarAction(
          label: context.uiText('Bỏ ghi nhớ'),
          onPressed: () async {
            await WebExternalSitesStore.instance.remove(host);
            if (!mounted) return;
            _showSnack(
              context
                  .uiText('Đã bỏ ghi nhớ — {value0} sẽ mở lại trong khung đọc')
                  .replaceAll('{value0}', host),
            );
          },
        ),
      ),
    );
  }

  // ── WEB-LOGIN-INAPP-001: đăng nhập ngay trong khung đọc (ADR-0094) ──────

  /// Định danh native của WebView Android (null ⇒ không hỗ trợ / chưa gắn).
  int? _popupWebViewId;

  /// Đã bọc WebChromeClient (popup đăng nhập thật) thành công.
  bool _popupAttached = false;
  bool _popupAttaching = false;

  /// User-Agent mặc định của WebView — gốc để dựng UA tương thích.
  String? _defaultUserAgent;

  /// Khung chính đang dùng UA tương thích.
  bool _mainCompatActive = false;

  /// Host khung chính gần nhất (đổi UA chỉ khi VÀO / RA tên miền).
  String? _lastMainHost;

  /// Đăng nhập một lần trong app (chế độ tương thích tắt) — cho phép điều
  /// hướng đăng nhập khung chính tới hạn này.
  DateTime? _allowLoginUntil;

  bool get _inAppLoginAvailable =>
      Platform.isAndroid &&
      !_bundleMode &&
      _popupAttached &&
      _popupWebViewId != null;

  String? get _siteHost {
    final site = Uri.tryParse(_lastSiteUrl ?? _controller.currentUrl);
    return WebAuthHandoff.isSitePage(site) ? site!.host : null;
  }

  Future<void> _attachPopupBridge() async {
    final ctrl = _mobileCtrl;
    if (!mounted || ctrl == null || _popupAttached || _popupAttaching) return;
    if (!WebPopupBridge.isSupported || _bundleMode) return;
    final id = WebPopupBridge.webViewIdOf(ctrl);
    if (id == null) return;
    _popupWebViewId = id;
    final labels = <String, String>{
      'close': context.uiText('Đóng'),
      'openInBrowser': context.uiText('Mở trong trình duyệt'),
    };
    _popupAttaching = true;
    try {
      if (!_mainCompatActive) {
        _defaultUserAgent ??= await ctrl.getUserAgent().catchError((_) => null);
      }
      _popupAttached = await WebPopupBridge.attach(id, this, labels: labels);
    } finally {
      _popupAttaching = false;
    }
  }

  bool _loginAllowedInApp() {
    if (!_inAppLoginAvailable) return false;
    final until = _allowLoginUntil;
    if (until != null && DateTime.now().isBefore(until)) return true;
    final store = WebInAppLoginStore.instance;
    return WebInAppLogin.skipPrompt(
      siteHost: _siteHost,
      enabled: store.compatEnabled,
      hosts: store.hosts,
    );
  }

  /// Cho điều hướng khung chính đi tiếp; khi cần ĐỔI User-Agent (vào / ra tên
  /// miền đăng nhập trong app, hoặc bước đăng nhập) thì chặn, đổi UA rồi nạp
  /// lại đúng URL đó — UA phải đổi TRƯỚC khi request đi.
  NavigationDecision _navigateWithCompat(Uri uri) {
    final previousHost = _lastMainHost;
    _lastMainHost = uri.host;
    if (!_inAppLoginAvailable) return NavigationDecision.navigate;
    final store = WebInAppLoginStore.instance;
    final want = WebInAppLogin.wantsCompat(
      uri: uri,
      enabled: store.compatEnabled,
      hosts: store.hosts,
      siteHost: _siteHost,
    );
    if (want == _mainCompatActive) return NavigationDecision.navigate;
    final crossing = WebAuthHandoff.isLoginNavigation(uri) ||
        previousHost == null ||
        WebAuthHandoff.normalizeHost(previousHost) !=
            WebAuthHandoff.normalizeHost(uri.host);
    if (!crossing) return NavigationDecision.navigate;
    unawaited(_switchMainCompat(want, uri));
    return NavigationDecision.prevent;
  }

  Future<void> _switchMainCompat(bool want, Uri target) async {
    final id = _popupWebViewId;
    _mainCompatActive = want;
    if (id != null) {
      final ua =
          want ? WebInAppLogin.chromeLikeUserAgent(_defaultUserAgent) : null;
      await WebPopupBridge.setMainCompat(id, ua);
    }
    await _mobileCtrl?.loadRequest(target);
  }

  @override
  String? get compatUserAgent =>
      WebInAppLogin.chromeLikeUserAgent(_defaultUserAgent);

  @override
  Future<WebPopupMode> onAuthPopup(Uri url) async {
    if (!mounted) return WebPopupMode.cancel;
    final store = WebInAppLoginStore.instance;
    await store.load();
    if (_loginAllowedInApp()) {
      return WebInAppLogin.popupModeFor(compatEnabled: store.compatEnabled);
    }
    final target = WebAuthHandoff.originToReopen(
          currentUrl: _controller.currentUrl,
          loginUri: url,
          lastSiteUrl: _lastSiteUrl,
        ) ??
        url;
    final choice = await _showLoginSheet(
      host: WebAuthHandoff.normalizeHost(target.host),
      siteRequested: false,
    );
    if (!mounted) return WebPopupMode.cancel;
    switch (choice) {
      case 'inapp':
        await _rememberInAppChoice(target.host);
        return WebInAppLogin.popupModeFor(
          compatEnabled: WebInAppLoginStore.instance.compatEnabled,
        );
      case 'open':
      case 'always':
        await _handoffToBrowser(target, remember: choice == 'always');
        return WebPopupMode.browser;
    }
    return WebPopupMode.cancel;
  }

  @override
  Future<void> onPopupFallback(Uri? url) async {
    if (!mounted) return;
    final target = WebAuthHandoff.originToReopen(
          currentUrl: _controller.currentUrl,
          loginUri: url ?? Uri(),
          lastSiteUrl: _lastSiteUrl,
        ) ??
        url;
    if (target == null || target.host.isEmpty) return;
    await _handoffToBrowser(target, remember: false);
  }

  /// Ghi nhớ lựa chọn "đăng nhập trong app" cho [host].
  ///
  /// Chế độ tương thích BẬT ⇒ lần sau đăng nhập thẳng, không hỏi. TẮT ⇒ chỉ
  /// cho phép lần này (Google có thể chặn — lần sau vẫn hỏi để người dùng
  /// chọn trình duyệt hoặc bật chế độ tương thích).
  Future<void> _rememberInAppChoice(String host) async {
    final store = WebInAppLoginStore.instance;
    if (store.compatEnabled && host.isNotEmpty) {
      await store.addHost(host);
    }
    _allowLoginUntil = DateTime.now().add(const Duration(minutes: 3));
  }

  Future<void> _handoffToBrowser(Uri target, {required bool remember}) async {
    final host = WebAuthHandoff.normalizeHost(target.host);
    if (remember && host.isNotEmpty) {
      await WebExternalSitesStore.instance.add(host);
    }
    if (host.isNotEmpty) await WebInAppLoginStore.instance.removeHost(host);
    if (await _openInBrowser(target)) _reloadOnResume = true;
  }

  /// Đăng nhập trong khung đọc sau khi người dùng chọn ở sheet.
  Future<void> _startInAppLogin(
    Uri loginUri, {
    required Uri siteTarget,
    required bool siteRequested,
  }) async {
    await _rememberInAppChoice(siteTarget.host);
    if (!mounted) return;
    // Trang tự đòi rời WebView (`intent://…`): nạp lại trang site — với chế độ
    // tương thích, site không còn thấy WebView nên đi tiếp luồng đăng nhập.
    final target = siteRequested ? siteTarget : loginUri;
    final store = WebInAppLoginStore.instance;
    final want = WebInAppLogin.wantsCompat(
      uri: target,
      enabled: store.compatEnabled,
      hosts: store.hosts,
      siteHost: siteTarget.host,
    );
    _lastMainHost = target.host;
    if (want != _mainCompatActive) {
      await _switchMainCompat(want, target);
    } else {
      await _mobileCtrl?.loadRequest(target);
    }
  }

  /// [siteRequested]: trang tự đòi mở bằng trình duyệt (`intent://…`) — mở
  /// đúng [loginUri] trang đưa ra thay vì đoán trang gốc.
  Future<void> _offerAuthHandoff(
    Uri loginUri, {
    bool siteRequested = false,
  }) async {
    if (_authSheetOpen || !mounted) return;
    final target = siteRequested
        ? loginUri
        : WebAuthHandoff.originToReopen(
              currentUrl: _controller.currentUrl,
              loginUri: loginUri,
              lastSiteUrl: _lastSiteUrl,
            ) ??
            loginUri;
    final host = WebAuthHandoff.normalizeHost(target.host);
    final choice = await _showLoginSheet(
      host: host,
      siteRequested: siteRequested,
    );
    if (!mounted) return;
    if (choice == 'inapp') {
      await _startInAppLogin(
        loginUri,
        siteTarget: target,
        siteRequested: siteRequested,
      );
      return;
    }
    if (choice == null || choice == 'stay') {
      // Bước đăng nhập đã bị chặn ⇒ site đang đứng ở "đang chuyển hướng".
      // Nạp lại để người dùng dùng tiếp phần không cần đăng nhập.
      await _recoverStuckPage();
      return;
    }
    await _handoffToBrowser(target, remember: choice == 'always');
  }

  Widget _alwaysBrowserButton(
    BuildContext sheetContext, {
    required String host,
    required bool outlined,
  }) {
    final label = Text(
      sheetContext
          .uiText('Luôn mở {value0} bằng trình duyệt')
          .replaceAll('{value0}', host),
      textAlign: TextAlign.center,
    );
    void onPressed() => Navigator.of(sheetContext).pop('always');
    if (outlined) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        onPressed: onPressed,
        child: label,
      );
    }
    return TextButton(
      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
      onPressed: onPressed,
      child: label,
    );
  }

  /// Sheet hỏi cách đăng nhập. Trả `inapp` / `open` / `always` / `stay`
  /// (hoặc `null` khi đóng sheet).
  ///
  /// WEB-LOGIN-INAPP-001: Android có thêm "Đăng nhập ngay trong app" (giữ phiên
  /// trong khung đọc) và công tắc "Chế độ tương thích đăng nhập Google" —
  /// MẶC ĐỊNH TẮT, ghi rõ rủi ro, người dùng tự quyết.
  Future<String?> _showLoginSheet({
    required String host,
    required bool siteRequested,
  }) async {
    if (_authSheetOpen || !mounted) return null;
    final inApp = _inAppLoginAvailable;
    final store = WebInAppLoginStore.instance;
    await store.load();
    if (!mounted) return null;
    var compat = store.compatEnabled;
    _authSheetOpen = true;
    try {
      return await showAppGlassModalSheet<String>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: AppColors.surfaceModal,
        builder: (sheetContext) => SafeArea(
          top: false,
          child: StatefulBuilder(
            builder: (sheetContext, setSheetState) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lock_person_outlined,
                          color: AppColors.accentRead, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          siteRequested
                              ? 'Trang muốn mở bằng trình duyệt'
                              : 'Trang này cần đăng nhập',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    host,
                    style: const TextStyle(
                      color: AppColors.accentRead,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    inApp
                        ? 'Đăng nhập ngay trong app để giữ phiên trong khung đọc — tra từ điển, đọc to, lưu từ vẫn dùng được trên trang đã đăng nhập.'
                        : siteRequested
                            ? 'Trang này yêu cầu mở bằng trình duyệt — thường là để đăng nhập bằng Google, việc khung đọc nhúng không làm được. Mở bằng trình duyệt trong app để tiếp tục.'
                            : 'Google không cho đăng nhập bên trong khung đọc nhúng của ứng dụng. Hãy mở trang bằng trình duyệt trong app để đăng nhập — phiên đăng nhập được giữ cho lần sau.',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                  if (inApp) ...[
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SwitchListTile(
                        value: compat,
                        // I4U-SWITCH-TONE-001: bỏ màu núm riêng — chỉ đổi NÚM mà không
                        // đổi thanh thì núm chìm vào nền jade (1.0–1.8:1).
                        // Để SwitchThemeData lo: glassDeep trên jade = 10.53:1.
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        title: const Text(
                          'Chế độ tương thích đăng nhập Google',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Google thường chặn đăng nhập trong ứng dụng (lỗi 403 disallowed_useragent). Bật để app tự nhận là trình duyệt Chrome trên trang đăng nhập. Trái chính sách của Google — có thể bị chặn bất cứ lúc nào.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        onChanged: (v) {
                          setSheetState(() => compat = v);
                          unawaited(store.setCompatEnabled(v));
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.accentRead,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop('inapp'),
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('Đăng nhập ngay trong app'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop('open'),
                      icon: const Icon(Icons.open_in_browser_rounded),
                      label: const Text('Mở trong trình duyệt'),
                    ),
                  ] else ...[
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.accentRead,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop('open'),
                      icon: const Icon(Icons.open_in_browser_rounded),
                      label: const Text('Mở trong trình duyệt'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _alwaysBrowserButton(
                    sheetContext,
                    host: host,
                    outlined: !inApp,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: () => Navigator.of(sheetContext).pop('stay'),
                    child: const Text('Ở lại khung đọc'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      _authSheetOpen = false;
    }
  }

  Future<void> _runJS(String script) async {
    try {
      await _mobileCtrl?.runJavaScript(script);
      await _winCtrl?.runJavaScript(script);
    } catch (e) {
      debugPrint('WebReader runJS error: $e');
    }
  }

  Future<dynamic> _runJSReturning(String script) async {
    try {
      if (Platform.isWindows && _winCtrl != null) {
        return await _winCtrl!.runJavaScriptReturningResult(script);
      } else if (_mobileCtrl != null) {
        return await _mobileCtrl!.runJavaScriptReturningResult(script);
      }
    } catch (e) {
      debugPrint('WebReader runJSReturning error: $e');
    }
    return null;
  }

  Future<void> _onPageFinished(String url) async {
    if (!_popupAttached) unawaited(_attachPopupBridge());
    final title = await _mobileCtrl
        ?.runJavaScriptReturningResult(WebReaderJS.getTitleScript)
        .then((v) => v.toString().replaceAll('"', ''))
        .catchError((_) => '');

    _controller.onPageFinished(url, title ?? '');

    final canBack =
        await _mobileCtrl?.canGoBack().catchError((_) => false) ?? false;
    final canFwd =
        await _mobileCtrl?.canGoForward().catchError((_) => false) ?? false;
    _controller.onNavigationStateChange(
        canGoBack: canBack, canGoForward: canFwd);

    await _runJS(WebReaderJS.setupSelectionListenerScript);
    await _runJS(WebReaderJS.setupReadingProgressListenerScript);
    await _restoreReadingProgress(url);

    if (_controller.colorMode != ColorMode.none ||
        _controller.showRecallMarkers) await _applyHighlight();
    await _updateFab();
    await _applyFocusCue();
  }

  Future<void> _onPageFinishedWin(String url) async {
    final title = await _winCtrl
        ?.runJavaScriptReturningResult(WebReaderJS.getTitleScript)
        .then((v) => v.toString().replaceAll('"', ''))
        .catchError((_) => '');

    _controller.onPageFinished(url, title ?? '');

    final canBack =
        await _winCtrl?.canGoBack().catchError((_) => false) ?? false;
    final canFwd =
        await _winCtrl?.canGoForward().catchError((_) => false) ?? false;
    _controller.onNavigationStateChange(
        canGoBack: canBack, canGoForward: canFwd);

    await _runJS(WebReaderJS.setupSelectionListenerScript);
    await _runJS(WebReaderJS.setupReadingProgressListenerScript);
    await _restoreReadingProgress(url);

    if (_controller.colorMode != ColorMode.none ||
        _controller.showRecallMarkers) await _applyHighlight();
    await _updateFab();
    await _applyFocusCue();
  }

  void _onJsMessage(JavaScriptMessage message) {
    try {
      final data = jsonDecode(message.message) as Map<String, dynamic>;
      final type = data['type'] as String?;

      switch (type) {
        case 'wordTap':
          final word = data['word'] as String? ?? '';
          if (word.isEmpty) return;
          _controller.onWordTapped(
            word,
            contextText: (data['contextText'] ?? '').toString(),
            scrollProgress: (data['scrollProgress'] as num?)?.toDouble(),
          );
          if (mounted) {
            WebWordTapSheet.show(
              context,
              word,
              _controller.tappedWord,
              _controller,
            );
          }
          break;

        case 'textSelected':
          final text = data['text'] as String? ?? '';
          if (text.isEmpty) return;
          _controller.onTextSelected(
            text,
            contextText: (data['contextText'] ?? '').toString(),
            scrollProgress: (data['scrollProgress'] as num?)?.toDouble(),
          );
          if (mounted) {
            setState(() {
              _showSelectionBar = true;
              _selectionText = text;
              _selectionReadingOffset = (data['readingOffset'] as num?)?.toInt();
            });
          }
          break;

        case 'fabTap':
          _controller.cycleColorMode();
          _applyHighlight();
          _updateFab();
          break;

        case 'readingProgress':
          final progress = ((data['progress'] as num?) ?? 0).toDouble();
          final preview = (data['preview'] ?? '').toString();
          _controller.updateReadingProgress(
            url: _controller.currentUrl,
            title: _controller.pageTitle,
            progress: progress,
            preview: preview,
          );
          break;
      }
    } catch (e) {
      debugPrint('WebReaderScreen: JS message parse error: $e');
    }
  }

  Future<void> _restoreReadingProgress(String url) async {
    if (_showDashboard) return;
    if (widget.initialFocusContext?.scrollProgressHint != null) return;
    final progress = _controller.progressForUrl(url);
    if (progress <= 0.01) return;
    try {
      await _runJS(WebReaderJS.buildRestoreScrollScript(progress));
    } catch (e) {
      debugPrint('WebReader: _restoreReadingProgress error: $e');
    }
  }

  Future<void> _applyFocusCue() async {
    final term = widget.initialFocusTerm?.trim() ?? '';
    final focusContext = widget.initialFocusContext;
    final hasPreciseContext = focusContext != null &&
        (focusContext.hasPreciseAnchor || focusContext.surroundingText.trim().isNotEmpty);
    if (_showDashboard || (term.isEmpty && !hasPreciseContext)) return;
    try {
      await _runJS(
        WebReaderJS.buildPreciseFocusCueScript(
          term: term,
          anchorText: focusContext?.anchorText,
          surroundingText: focusContext?.surroundingText,
          scrollProgress: focusContext?.scrollProgressHint,
        ),
      );
    } catch (e) {
      debugPrint('WebReader: _applyFocusCue error: $e');
    }
  }

  Future<void> _applyHighlight() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;
    try {
      final config = _controller.buildHighlightConfig();
      final script = WebReaderJS.buildHighlightScript(config);
      await _runJS(script);
    } catch (e) {
      debugPrint('WebReader: _applyHighlight error: $e');
    }
  }

  Future<void> _removeHighlight() async {
    try {
      await _runJS(WebReaderJS.removeHighlightScript);
    } catch (_) {}
  }

  Future<void> _updateFab() async {
    if (_showDashboard) return;
    try {
      final config = _controller.buildHighlightConfig();
      await _runJS(WebReaderJS.buildFabScript(config));
    } catch (_) {}
  }

  Future<String?> _extractMainArticleText() async {
    try {
      final raw = await _runJSReturning(WebReaderJS.extractMainTextScript);
      if (raw == null) return null;
      var text = raw.toString();
      try {
        final decoded = jsonDecode(text);
        if (decoded is String) text = decoded;
      } catch (_) {
        // Desktop adapters may already return an unquoted string.
      }
      text = text.trim();
      return text.isEmpty ? null : text;
    } catch (e) {
      debugPrint('WebReaderScreen: extract error: $e');
      return null;
    }
  }

  Future<String?> _extractPageText() async {
    try {
      final raw = await _runJSReturning(WebReaderJS.extractPageTextScript);
      if (raw == null) return null;

      var text = raw.toString();
      try {
        final decoded = jsonDecode(text);
        if (decoded is String) text = decoded;
      } catch (_) {
        // Some WebView implementations return an already-unquoted string.
      }
      final paragraphs = text
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .split(RegExp(r'\n\s*\n+'))
          .map((paragraph) => paragraph
              .replaceAll(RegExp(r'\n+'), ' ')
              .replaceAll(RegExp(r' +'), ' ')
              .trim())
          .where((paragraph) => paragraph.isNotEmpty)
          .toList();
      text = paragraphs.join('\n\n');
      return text.isEmpty ? null : text;
    } catch (e) {
      debugPrint('WebReaderScreen: page text extract error: $e');
      return null;
    }
  }

  Future<void> _translatePage() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;

    final text = await _extractPageText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _showSnack(context.uiText('Không tìm thấy văn bản trong trang.'));
      return;
    }

    final textProvider = context.read<TextProvider>();
    await WebPageTranslateSheet.show(
      context,
      text: text,
      targetCode: textProvider.translationTargetLanguage.translationCode,
      sourceCode: textProvider.translationSourceIsPinned
          ? textProvider.translationSourceLanguage.translationCode
          : null,
      sourceTitle: _controller.pageTitle,
    );
  }

  Future<void> _listenToArticle({bool fromSelection = false}) async {
    if (!fromSelection && (_controller.isSpeaking || _controller.isPaused)) {
      if (mounted) setState(() {});
      return;
    }
    if (_controller.state != WebReaderState.ready || _showDashboard) return;
    _showSnack('Đang chuẩn bị chế độ nghe...', duration: 1);
    final text = await _extractMainArticleText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _showSnack('Không tìm thấy nội dung bài để đọc');
      return;
    }
    await _controller.speakArticle(text, startOffset: fromSelection
        ? (_selectionReadingOffset ?? text.indexOf(_selectionText)).clamp(0, text.length) : 0);
  }

  Future<void> _extractTextToStudio() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;

    _showSnack('Đang trích xuất văn bản...', duration: 1);
    final text = await _extractMainArticleText();
    if (text == null || text.isEmpty) {
      _showSnack('Không thể extract text từ trang này');
      return;
    }

    if (mounted) {
      context.read<TextProvider>().loadFromString(
            text,
            title: _controller.pageTitle,
          );
      _showSnack(
        'Đã load vào Text Studio — ${text.split('\n').length} dòng',
      );
    }
  }

  Future<void> _sendArticleToWriting() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;

    _showSnack('Đang chuẩn bị nguồn luyện viết...', duration: 1);
    final text = await _extractMainArticleText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _showSnack('Không thể trích xuất nội dung từ trang này');
      return;
    }

    final sourceLabel = _controller.pageTitle.trim().isEmpty
        ? _controller.currentUrl
        : _controller.pageTitle.trim();
    context.read<TextProvider>().loadWritingSource(
          text,
          title: sourceLabel,
          task: WritingTaskType.summary,
          kind: WritingSourceKind.web,
          sourceLabel: sourceLabel,
        );
    Navigator.of(context).pop();
  }

  void _sendSelectionToWriting() {
    final selection = _selectionText.trim();
    if (selection.isEmpty) return;

    final sourceLabel = _controller.pageTitle.trim().isEmpty
        ? _controller.currentUrl
        : _controller.pageTitle.trim();
    context.read<TextProvider>().loadWritingSource(
          selection,
          title: 'Trích đoạn · $sourceLabel',
          task: WritingTaskType.rewrite,
          kind: WritingSourceKind.web,
          sourceLabel: sourceLabel,
          isExcerpt: true,
        );
    Navigator.of(context).pop();
  }

  Future<void> _openBatchFromCurrentPage() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;
    _showSnack('Đang chuẩn bị batch từ bài hiện tại...', duration: 1);
    final text = await _extractMainArticleText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _showSnack('Không thể lấy nội dung bài để tạo batch');
      return;
    }
    await WebExtractionBatchSheet.show(
      context,
      controller: _controller,
      sourceLabel: _controller.pageTitle.isEmpty
          ? _controller.currentUrl
          : _controller.pageTitle,
      sourceText: text,
      fromSelection: false,
    );
  }

  Future<void> _openBatchFromSelection() async {
    if (_showDashboard) return;
    final selection = _selectionText.trim();
    if (selection.isEmpty) {
      _showSnack('Bạn cần bôi chọn một đoạn trước');
      return;
    }
    await WebExtractionBatchSheet.show(
      context,
      controller: _controller,
      sourceLabel: _controller.pageTitle.isEmpty
          ? _controller.currentUrl
          : _controller.pageTitle,
      sourceText: selection,
      fromSelection: true,
    );
  }

  Future<void> _openGrammarSettings() async {
    await _controller.refreshGrammarPresetLibrary();
    await GrammarQuickSettingsSheet.show(
      context,
      title: 'Web Reader · Từ loại chuyên sâu',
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
    if (_controller.colorMode == ColorMode.wordType) {
      await _applyHighlight();
    }
  }

  Future<void> _saveCurrentPageToCollection() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;

    if (!_controller.hasUserCollections) {
      final newCollectionId = await _showCreateCollectionDialog(
        suggestedTitle: 'Nguồn đọc của tôi',
      );
      if (newCollectionId == null) return;
      final added = await _controller.addCurrentPageToUserCollection(newCollectionId);
      _showSnack(
        added
            ? 'Đã tạo nhóm và lưu trang hiện tại'
            : 'Trang này đã có sẵn trong nhóm vừa tạo',
      );
      return;
    }

    if (!mounted) return;
    await showAppGlassModalSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (sheetContext) {
        final collections = _controller.userCollections;
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Lưu trang hiện tại vào nhóm',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _controller.pageTitle.isEmpty
                    ? _controller.currentUrl
                    : _controller.pageTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey[300], height: 1.45),
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: collections.length + 1,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x33419DE2),
                          child: Icon(Icons.create_new_folder_outlined,
                              color: Colors.white),
                        ),
                        title: const Text(
                          'Tạo nhóm mới rồi lưu luôn',
                          style: TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          'Dùng khi bạn muốn gom bài đang đọc vào một nhóm mới.',
                          style: TextStyle(color: Colors.grey[400]),
                        ),
                        onTap: () async {
                          final collectionId = await _showCreateCollectionDialog();
                          if (collectionId == null) return;
                          final added = await _controller
                              .addCurrentPageToUserCollection(collectionId);
                          if (!mounted) return;
                          Navigator.pop(sheetContext);
                          _showSnack(
                            added
                                ? 'Đã tạo nhóm mới và lưu trang hiện tại'
                                : 'Trang này đã có sẵn trong nhóm đó rồi',
                          );
                        },
                      );
                    }

                    final collection = collections[index - 1];
                    final isPinned =
                        _controller.isCollectionPinned(collection.id);
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.white12,
                        child: Text(collection.emoji),
                      ),
                      title: Text(
                        collection.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        collection.description.isEmpty
                            ? context.uiText(
                                '${collection.linkCount} liên kết',
                              )
                            : collection.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.grey[400]),
                      ),
                      trailing: isPinned
                          ? const Icon(Icons.push_pin,
                              color: Colors.amber, size: 18)
                          : null,
                      onTap: () async {
                        final added = await _controller
                            .addCurrentPageToUserCollection(collection.id);
                        if (!mounted) return;
                        Navigator.pop(sheetContext);
                        _showSnack(
                          added
                              ? 'Đã lưu vào nhóm "${collection.title}"'
                              : 'Trang này đã có sẵn trong nhóm "${collection.title}"',
                        );
                      },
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

  Future<String?> _showCreateCollectionDialog({String? suggestedTitle}) async {
    final titleCtrl = TextEditingController(text: suggestedTitle ?? '');
    final descCtrl = TextEditingController();
    final emojiCtrl = TextEditingController(text: '📁');

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151B26),
          title: const Text('Tạo nhóm mới'),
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
                TextField(
                  controller: titleCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dialogInputDecoration(
                    label: 'Tên nhóm',
                    hint: 'Ví dụ: Bài đọc hôm nay',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dialogInputDecoration(
                    label: 'Mô tả',
                    hint: 'Ghi chú ngắn cho nhóm này',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emojiCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dialogInputDecoration(
                    label: 'Emoji',
                    hint: '📁 hoặc 🪷 hoặc 🇬🇧',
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
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tên nhóm không được để trống')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Tạo & lưu'),
            ),
          ],
        );
      },
    );

    if (shouldSave != true) return null;

    return _controller.createOrUpdateUserCollection(
      title: titleCtrl.text,
      description: descCtrl.text,
      emoji: emojiCtrl.text,
    );
  }

  InputDecoration _dialogInputDecoration({
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: context.uiText(label),
      hintText: context.uiText(hint),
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

  Future<void> _toggleCurrentArticlePin() async {
    final url = _controller.currentUrl.trim();
    if (url.isEmpty || _showDashboard) return;
    final wasPinned = _controller.isArticlePinned(url);
    await _controller.toggleArticlePin(
      url,
      title: _controller.pageTitle,
    );
    _showSnack(
      wasPinned ? 'Đã bỏ ghim bài hiện tại' : 'Đã ghim bài hiện tại',
    );
  }

  Future<void> _toggleCurrentArticleCompleted() async {
    final url = _controller.currentUrl.trim();
    if (url.isEmpty || _showDashboard) return;
    final wasCompleted = _controller.isArticleCompleted(url);
    if (wasCompleted) {
      await _controller.resetArticleProgress(
        url,
        title: _controller.pageTitle,
      );
      _showSnack('Đã chuyển bài hiện tại về trạng thái chưa đọc xong');
    } else {
      await _controller.markArticleCompleted(
        url,
        title: _controller.pageTitle,
      );
      _showSnack('Đã đánh dấu bài hiện tại là đọc xong');
    }
  }

  Future<void> _editCurrentArticleNote() async {
    final url = _controller.currentUrl.trim();
    if (url.isEmpty || _showDashboard) return;

    final noteCtrl = TextEditingController(text: _controller.articleNote(url));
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
                  _controller.pageTitle.isEmpty
                      ? _controller.currentUrl
                      : _controller.pageTitle,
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
                  decoration: _dialogInputDecoration(
                    label: 'Ghi chú của bạn',
                    hint: 'Tóm tắt bài, insight, câu hay, hoặc kế hoạch ôn lại...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (_controller.hasArticleNote(url))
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

    if (!mounted || action == null) return;

    if (action == 'delete') {
      await _controller.saveArticleNote(url, '', title: _controller.pageTitle);
      _showSnack('Đã xoá ghi chú bài hiện tại');
      return;
    }

    if (action == 'studio') {
      final noteText = noteCtrl.text.trim().isEmpty
          ? _controller.articleNote(url)
          : noteCtrl.text.trim();
      if (noteText.isEmpty) {
        _showSnack('Bài này chưa có ghi chú để mở');
        return;
      }
      context.read<TextProvider>().loadFromString(
            noteText,
            title: context.uiText(
              'Ghi chú · ${_controller.pageTitle.isEmpty ? _controller.currentUrl : _controller.pageTitle}',
            ),
          );
      _showSnack('Đã mở ghi chú trong Text Studio');
      return;
    }

    await _controller.saveArticleNote(
      url,
      noteCtrl.text,
      title: _controller.pageTitle,
    );
    _showSnack(
      noteCtrl.text.trim().isEmpty
          ? 'Đã xoá ghi chú bài hiện tại'
          : 'Đã lưu ghi chú cho bài hiện tại',
    );
  }

  Future<void> _appendSelectionToNote() async {
    final url = _controller.currentUrl.trim();
    final selection = _selectionText.trim();
    if (url.isEmpty || selection.isEmpty || _showDashboard) return;
    await _controller.appendSelectionToArticleNote(
      url,
      selection,
      title: _controller.pageTitle,
      preview: selection,
    );
    _showSnack('Đã thêm đoạn chọn vào ghi chú bài đọc');
  }

  void _saveSelectionToWordList() {
    final selection = _selectionText.trim();
    if (selection.isEmpty || _showDashboard) return;
    // READ-630-01/04: sheet chung — lưu nguyên cụm HOẶC lưu thông minh
    // (hàng loạt), kèm chọn/tạo chủ đề + ngôn ngữ
    SelectionSaveSheet.show(
      context,
      text: selection,
      sourceLabel: _controller.pageTitle.isEmpty
          ? _controller.currentUrl
          : _controller.pageTitle,
      contextBuilder: (sample) => _controller.buildSelectionContext(sample),
    );
  }

  void _saveSelectionToMemory() {
    final selection = _selectionText.trim();
    if (selection.isEmpty || _showDashboard) return;
    final saved = _controller.saveSelectionToMemory(selection);
    _showSnack(
      saved
          ? 'Đã lưu đoạn chọn vào Vườn Nhớ'
          : 'Đoạn chọn này chưa thể lưu vào Vườn Nhớ',
    );
  }

  /// Dịch cụm đang bôi chọn, dùng chung cặp ngôn ngữ và sheet dịch của tab Đọc.
  Future<void> _translateSelection() async {
    final selection = _selectionText.trim();
    if (selection.isEmpty || _showDashboard) return;

    final textProvider = context.read<TextProvider>();
    await ReadSelectionTranslateSheet.show(
      context,
      text: selection,
      targetCode: textProvider.translationTargetLanguage.translationCode,
      sourceCode: textProvider.translationSourceIsPinned
          ? textProvider.translationSourceLanguage.translationCode
          : null,
    );
  }

  /// THƯ-43 — chọn định dạng file âm thanh trước khi lưu bài đọc tại Web
  /// Reader: 'mp3' (khuyến nghị, nhỏ, mở được ở mọi máy nghe nhạc) hoặc
  /// 'wav' (không mất dữ liệu, file lớn). Null = người dùng huỷ.
  Future<String?> _askAudioFormat() {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Lưu bài đọc thành âm thanh')),
        content: Text(
          dialogContext.uiText(
              'Chọn định dạng file âm thanh. MP3 nhỏ và mở được ở mọi nơi.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('wav'),
            child: Text(dialogContext.uiText('WAV · không mất dữ liệu')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('mp3'),
            child: Text(dialogContext.uiText('MP3 (khuyến nghị)')),
          ),
        ],
      ),
    );
  }

  /// THƯ-43 vòng 2 — bài vượt giới hạn lưu trực tiếp: hỏi rõ trước khi tạo
  /// rằng chỉ phần đầu sẽ được lưu. True = người dùng đồng ý lưu một phần.
  Future<bool?> _confirmPartialAudioSave(int totalChars) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Lưu bài đọc thành âm thanh')),
        content: Text(
          dialogContext
              .uiText(
                  'Bài có {value0} ký tự — vượt giới hạn lưu trực tiếp {value1} ký tự. Chỉ phần đầu của bài sẽ được lưu thành âm thanh.')
              .replaceAll('{value0}', '$totalChars')
              .replaceAll('{value1}', '$kWebReaderDirectAudioCharLimit'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.uiText('Lưu phần đầu')),
          ),
        ],
      ),
    );
  }

  /// Lưu cả bài đọc hiện tại thành file âm thanh (TTS → file, không phát),
  /// rồi có thể mở trong tab Nghe để học với tốc độ chậm / A-B loop.
  Future<void> _saveArticleAsAudio() async {
    if (_controller.state != WebReaderState.ready || _showDashboard) return;
    _showSnack(context.uiText('Đang tạo file âm thanh…'), duration: 1);
    final text = await _extractMainArticleText();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      _showSnack(context.uiText('Không thể lấy nội dung bài để tạo âm thanh'));
      return;
    }
    final dir = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/web_reader_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    final title = _controller.pageTitle.trim().isEmpty
        ? _controller.currentUrl
        : _controller.pageTitle.trim();
    // Piper/Edge có giới hạn độ dài của một lần tổng hợp trực tiếp. Bài dài
    // hơn giới hạn: hỏi rõ TRƯỚC khi tạo và chỉ lưu phần đầu khi người dùng
    // đồng ý (THƯ-43 vòng 2) — không cắt ngầm rồi báo đã lưu cả bài. Muốn
    // lưu trọn bài dài, lối đúng là «Tạo bản đọc» (chia đoạn/ghép ở tab Đọc).
    final isPartial = text.length > kWebReaderDirectAudioCharLimit;
    if (isPartial) {
      final confirmed = await _confirmPartialAudioSave(text.length);
      if (!mounted || confirmed != true) return;
    }
    final capped = capArticleTextForDirectAudio(text);
    // THƯ-43: người dùng chủ động chọn MP3/WAV. synthesizeToFile chỉ trả
    // file đúng định dạng đã chọn (chuyển đổi thật khi engine gốc khác
    // định dạng) và null khi không chuyển được — không bao giờ báo MP3 cho
    // file WAV.
    final format = await _askAudioFormat();
    if (!mounted || format == null) return;
    final path = await _controller.synthesizeTextToFile(
      capped,
      pathWithoutExtension: '${dir.path}/${_sanitizeFileName(title)}',
      outputExtension: format,
    );
    if (!mounted) return;
    if (path == null) {
      _showSnack(context.uiText('Không lưu được file âm thanh'));
      return;
    }
    final ext = path.contains('.') ? '.${path.split('.').last}' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isPartial
            ? context
                .uiText('Đã lưu một phần bài đọc ({value0})')
                .replaceAll('{value0}', ext)
            : context
                .uiText('Đã lưu âm thanh bài đọc ({value0})')
                .replaceAll('{value0}', ext)),
        action: SnackBarAction(
          label: context.uiText('Mở trong tab Nghe'),
          onPressed: () {
            context.read<PlayerProvider>().loadSong(
                  path: path,
                  title: title,
                  autoPlay: true,
                );
          },
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  static String _sanitizeFileName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[<>:\"/\\|?*]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.substring(0, cleaned.length.clamp(0, 80));
  }

  void _openSelectionInTextStudio() {
    if (widget.writingMode) {
      _sendSelectionToWriting();
      return;
    }

    final selection = _selectionText.trim();
    if (selection.isEmpty) return;
    context.read<TextProvider>().loadFromString(
          selection,
          title: context.uiText(
            'Trích đoạn · ${_controller.pageTitle.isEmpty ? _controller.currentUrl : _controller.pageTitle}',
          ),
        );
    _showSnack('Đã mở đoạn chọn trong Text Studio');
  }

  void _handlePageAction(String value) {
    switch (value) {
      case 'pinArticle':
        _toggleCurrentArticlePin();
        break;
      case 'toggleCompleted':
        _toggleCurrentArticleCompleted();
        break;
      case 'editNote':
        _editCurrentArticleNote();
        break;
      case 'batchPage':
        _openBatchFromCurrentPage();
        break;
      case 'saveToCollection':
        _saveCurrentPageToCollection();
        break;
      case 'extractText':
        if (widget.writingMode) {
          _sendArticleToWriting();
        } else {
          _extractTextToStudio();
        }
        break;
      case 'saveAudio':
        _saveArticleAsAudio();
        break;
      case 'openInBrowser':
        _openCurrentPageInBrowser();
        break;
    }
  }

  void _showSnack(String msg, {int duration = 3}) {
    final now = DateTime.now();
    if (_lastSnackbar != null && now.difference(_lastSnackbar!).inSeconds < 1) {
      return;
    }
    _lastSnackbar = now;
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(msg)),
        backgroundColor: const Color(0xFF1A237E),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: duration),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final popupId = _popupWebViewId;
    if (popupId != null) WebPopupBridge.detach(popupId);
    _controller.removeListener(_onStateChanged);
    _controller.dispose();
    final server = _bundleServer;
    if (server != null) {
      unawaited(server.stop());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: Column(
        children: [
          WebReaderToolbar(
            controller: _controller,
            onExit: () => Navigator.pop(context),
            onNavigate: _navigate,
            onRefresh: () {
              final url = _controller.currentUrl;
              if (url.isNotEmpty) _navigate(url);
            },
            onTranslatePage: _translatePage,
            onExtractText: widget.writingMode
                ? _sendArticleToWriting
                : _extractTextToStudio,
            onSavePageToCollection: _saveCurrentPageToCollection,
            onOpenGrammarSettings: _openGrammarSettings,
            onListenArticle: _listenToArticle,
            onPageAction: _handlePageAction,
            showingDashboard: _showDashboard,
            writingMode: widget.writingMode,
          ),
          if (widget.writingMode)
            _WritingSourceBanner(
              canUseArticle: !_showDashboard &&
                  _controller.state == WebReaderState.ready,
              onUseArticle: _sendArticleToWriting,
            ),
          Expanded(
            child: _showDashboard
                ? WebReaderHomeView(
                    controller: _controller,
                    onNavigate: _navigate,
                    onOpenBundle: (directory) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              WebReaderScreen(initialBundleDir: directory),
                        ),
                      );
                    },
                  )
                : Stack(
                    children: [
                      Positioned.fill(
                        child: Platform.isWindows
                            ? (_winCtrl != null
                                ? WinWebViewWidget(controller: _winCtrl!)
                                : const SizedBox())
                            : (_mobileCtrl != null
                                ? WebViewWidget(controller: _mobileCtrl!)
                                : const SizedBox()),
                      ),
                      ReaderMascotDock(
                        obscured: MediaQuery.viewInsetsOf(context).bottom > 0 ||
                            widget.writingMode || _showSelectionBar ||
                            _controller.state != WebReaderState.ready,
                      ),
                      if (_controller.state == WebReaderState.loading)
                        Center(
                          child: CircularProgressIndicator(
                            valueColor:
                                AlwaysStoppedAnimation(TabPalette.read.color),
                          ),
                        ),
                      if (_controller.state == WebReaderState.error)
                        _buildErrorOverlay(),
                      if (_controller.isHighlightActive) _buildColorLegend(),
                      if (_controller.showRecallMarkers) _buildRecallLegend(),
                    ],
                  ),
          ),
          if (_showSelectionBar && _selectionText.isNotEmpty && !_showDashboard)
            _buildSelectionBar(),
          if ((_controller.isSpeaking || _controller.isPaused) && !_showDashboard)
            _buildListenBar(),
        ],
      ),
    );
  }

  Widget _buildErrorOverlay() {
    return Container(
      color: const Color(0xFF0D1117),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 52, color: Colors.grey[600]),
            const SizedBox(height: 16),
            Text(
              'Không thể tải trang',
              style: TextStyle(color: Colors.grey[400], fontSize: 16),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
              onPressed: () {
                final url = _controller.currentUrl;
                if (url.isNotEmpty) _navigate(url);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: TabPalette.read.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorLegend() {
    return Positioned(
      // SAFE-INSET-001: route toàn màn hình ⇒ cộng inset thanh điều hướng.
      bottom: bottomInsetOffset(context, 16),
      left: 16,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.87),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          context.uiText(
            _controller.colorMode == ColorMode.cefrLevel
                ? 'CEFR: A1 A2 B1 B2 C1 C2'
                : _controller.colorMode == ColorMode.difficulty
                    ? 'Độ khó: Dễ · TB · Khó · Rất khó'
                    : 'Loại từ: N V Adj Adv',
          ),
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ),
    );
  }

  /// Legend marker "từ đã lưu" — chỉ hiện khi BẬT (READ-630-03).
  Widget _buildRecallLegend() {
    return Positioned(
      // SAFE-INSET-001: route toàn màn hình ⇒ cộng inset thanh điều hướng.
      bottom: bottomInsetOffset(context, _controller.isHighlightActive ? 48 : 16),
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.87),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _RecallLegendDot(color: AppColors.success, label: 'đã lưu'),
            _RecallLegendDot(color: AppColors.warning, label: 'ghi chú'),
            _RecallLegendDot(color: AppColors.danger, label: 'đến kỳ ôn'),
          ],
        ),
      ),
    );
  }

  Widget _buildListenBar() {
    final paused = _controller.isPaused;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFF172033),
      child: Row(
        children: [
          IconButton(
            tooltip: context.uiText('Đánh dấu câu đang đọc'),
            icon: Icon(Icons.highlight, color: _controller.followPolicy.karaoke ? Colors.amber : Colors.grey),
            onPressed: _controller.toggleKaraoke,
          ),
          IconButton(
            tooltip: context.uiText('Tự cuộn theo câu đọc'),
            icon: Icon(Icons.unfold_more, color: _controller.followPolicy.autoScroll ? Colors.amber : Colors.grey),
            onPressed: _controller.toggleFollow,
          ),
          Icon(Icons.headphones, color: AppColors.warning, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: InkWell(
              onTap: () => showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal, context: context,
                  builder: (_) => const SafeArea(child: ReaderVoiceTile(TtsReader.web))),
              child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(paused ? 'Đã tạm dừng bài đọc' : 'Đang đọc bài web',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12)),
                  const ReaderPlaybackLabel(TtsReader.web),
                ]),
            ),
          ),
          Text(readerSpeedLabel(_controller.ttsSpeed), style: const TextStyle(color: Colors.white60, fontSize: 11)),
          IconButton(
            tooltip: paused ? 'Tiếp tục' : 'Tạm dừng',
            icon: Icon(paused ? Icons.play_arrow : Icons.pause, color: Colors.white, size: 21),
            onPressed: paused ? _controller.resumeTts : _controller.pauseTts,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            tooltip: context.uiText('Tốc độ đọc'),
            icon: const Icon(Icons.speed, color: Colors.white70, size: 19),
            onPressed: () {
              final next = nextReaderSpeed(_controller.ttsSpeed);
              _controller.setTtsSpeed(next);
            },
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            tooltip: context.uiText('Dừng đọc'),
            icon: const Icon(Icons.stop, color: Colors.redAccent, size: 20),
            onPressed: _controller.stopTts,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFF1A237E),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.uiText('"$_selectionText"'),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          _SelectionActionButton(
            icon: Icons.sticky_note_2_outlined,
            tooltip: context.uiText('Thêm vào ghi chú bài này'),
            onTap: _appendSelectionToNote,
          ),
          const SizedBox(width: 6),
          _SelectionActionButton(
            icon: widget.writingMode
                ? Icons.edit_square
                : Icons.text_snippet_outlined,
            tooltip: widget.writingMode
                ? 'Dùng đoạn này cho bài Viết lại ý'
                : 'Mở đoạn chọn trong Text Studio',
            onTap: _openSelectionInTextStudio,
          ),
          const SizedBox(width: 6),
          _SelectionActionButton(
            icon: Icons.volume_up,
            tooltip: context.uiText('Đọc đoạn chọn'),
            onTap: () => _listenToArticle(fromSelection: true),
          ),
          const SizedBox(width: 6),
          _SelectionActionButton(
            icon: Icons.translate_rounded,
            tooltip: context.uiText('Dịch đoạn đang chọn'),
            onTap: _translateSelection,
          ),
          const SizedBox(width: 6),
          _SelectionMoreButton(
            onLookupDictionary: () => openDictionarySelection(
                context, _selectionText, source: 'web'),
            onSaveToWordList: _saveSelectionToWordList,
            onSaveToMemory: _saveSelectionToMemory,
            onCreateBatch: _openBatchFromSelection,
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              _controller.clearSelection();
              setState(() {
                _showSelectionBar = false;
                _selectionText = '';
              });
            },
            child: const Icon(Icons.close, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}

class _WritingSourceBanner extends StatelessWidget {
  final bool canUseArticle;
  final VoidCallback onUseArticle;

  const _WritingSourceBanner({
    required this.canUseArticle,
    required this.onUseArticle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
      decoration: BoxDecoration(
        color: TabPalette.read.color.withValues(alpha: 0.1),
        border: Border(
          bottom: BorderSide(
            color: TabPalette.read.color.withValues(alpha: 0.24),
          ),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.edit_note_rounded,
              color: Color(0xFF80DEEA), size: 20),
          const SizedBox(width: 9),
          const Expanded(
            child: Text(
              'Mở một bài rồi dùng toàn bài để tóm tắt, hoặc bôi chọn một đoạn để viết lại.',
              style: TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: canUseArticle ? onUseArticle : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00838F),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: Text(canUseArticle ? 'Dùng cả bài' : 'Chọn bài web'),
          ),
        ],
      ),
    );
  }
}

class _SelectionMoreButton extends StatelessWidget {
  final VoidCallback onLookupDictionary;
  final VoidCallback onSaveToWordList;
  final VoidCallback onSaveToMemory;
  final VoidCallback onCreateBatch;

  const _SelectionMoreButton({
    required this.onLookupDictionary,
    required this.onSaveToWordList,
    required this.onSaveToMemory,
    required this.onCreateBatch,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.uiText('Thao tác học tập'),
      child: PopupMenuButton<String>(
        tooltip: context.uiText('Thao tác học tập'),
        color: const Color(0xFF151B26),
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Icon(Icons.more_horiz, color: Colors.white, size: 18),
        ),
        onSelected: (value) {
          switch (value) {
            case 'dictionary':
              onLookupDictionary();
              break;
            case 'wordlist':
              onSaveToWordList();
              break;
            case 'memory':
              onSaveToMemory();
              break;
            case 'batch':
              onCreateBatch();
              break;
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'dictionary',
            child: Text('Tra từ điển'),
          ),
          PopupMenuItem(
            value: 'wordlist',
            child: Text('Lưu đoạn chọn vào WordList'),
          ),
          PopupMenuItem(
            value: 'memory',
            child: Text('Lưu đoạn chọn vào Vườn Nhớ'),
          ),
          PopupMenuItem(
            value: 'batch',
            child: Text('Tạo batch WordList từ đoạn chọn'),
          ),
        ],
      ),
    );
  }
}

class _RecallLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _RecallLegendDot({required this.color, required this.label});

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

class _SelectionActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _SelectionActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.uiText(tooltip),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
