import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/utils/system_bars.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/features/media_tools/services/ffmpeg_runtime_bootstrap.dart';
import 'package:in4up/features/media_tools/services/whisper_runtime_bootstrap.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:in4up/services/read_chrome_layout_store.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/stt_service_facade.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/files/incoming_file_router.dart';
import 'core/responsive/app_responsive.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/surface_tone.dart';
import 'features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'features/mascot/mascot_controller.dart';
import 'features/pdf_reader/diagnostics/pdf_diagnostics.dart';
import 'features/mascot/mascot_proactive_service.dart';
import 'features/shadowing/providers/shadowing_provider.dart';
import 'firebase_options.dart';
import 'providers/audio_library_provider.dart';
import 'providers/text_device_provider.dart';
import 'providers/focus_provider.dart';
import 'providers/karaoke_settings_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/player_provider.dart';
import 'providers/soundlist_provider.dart';
import 'providers/text_provider.dart';
import 'providers/vocabulary_provider.dart';
import 'providers/waveform_provider.dart';
import 'screens/main_shell.dart';
import 'screens/memory_mode/memory_provider.dart';
import 'screens/read_mode/services/playback_controller.dart';
import 'screens/read_mode/services/playback_engine.dart';
import 'screens/read_mode/services/tts_notification_service.dart';
import 'screens/read_mode/services/tts_service.dart';
import 'features/updates/auto_update_prompt.dart';
import 'services/ai_settings_cloud_sync.dart';
import 'services/auth_service.dart';
import 'services/firebase_rest_auth.dart';
import 'services/linux_media_backends.dart';
import 'services/image_cache_policy.dart';
import 'services/model_idle_watchdog.dart';
import 'screens/read_mode/services/tts_service_impl.dart';
import 'services/reader_display_settings.dart';
import 'services/sync_account_guard.dart';
import 'widgets/sync_account_notice.dart';
import 'services/whisper_service.dart';

// IN4-17 (XLAT-SCR-003): thư viện entrypoint của ENGINE NỀN
// (ScreenTranslateService khởi engine phụ qua
// `package:in4up/features/screen_translate/screen_translate_entrypoint.dart`).
// MUST import ở đây để thư viện được biên dịch VÀO snapshot (AOT release/profile
// và cả app.dill của debug): không có import này, engine phụ báo
// "library ... not found → Could not create root isolate" dù file tồn tại.
// (Flutter multiple-flutters: engine phụ resolve entrypoint từ CÙNG snapshot.)
// ignore: unused_import
import 'features/screen_translate/screen_translate_entrypoint.dart';

// PSRC-221: entrypoint của engine nền cho "in4up làm giọng đọc hệ thống"
// (In4UpTtsService tra `in4upSystemTtsMain` bằng chuỗi) — cùng lý do bắt buộc
// import như dòng trên.
// ignore: unused_import
import 'core/platform/system_tts/system_tts_entrypoint.dart';

// Android dictionary overlay's read-only background entrypoint must be retained
// in the AOT snapshot, even though it is invoked by name from the service.
// ignore: unused_import
import 'features/dictionary/services/dict_bubble_entrypoint.dart';

// ADR-0018 (P1) — link/tệp từ ngoài app (in4up://dict?w=…, "Mở bằng In4Up").
import 'features/dictionary/services/dict_deep_link_router.dart';
import 'features/dictionary/services/process_text_router.dart';
import 'features/dharma/services/dharma_provider.dart';
import 'core/theme/app_colors.dart';
bool isFirebaseAvailable = false;

/// Handover SECTION 1 — Fix HttpException: Connection closed
/// Rule 2: Disable Auto-Download hoàn toàn để tránh HuggingFace CDN timeout
/// trên Android Tablet do Battery Saver.
/// Trước đây sai filePath -> fallback tự động gọi HTTP GET -> HttpException
/// Giờ ép app chỉ nạp file đã chép sẵn tại absolute path (Rule 1).
/// Nếu model chưa có, SttModelManager sẽ báo lỗi thân thiện thay vì tải.
final Map<WhisperModelLevel, List<String>> _sttModelUrls = {
  WhisperModelLevel.tiny: [],
  WhisperModelLevel.base: [],
  WhisperModelLevel.small: [],
  WhisperModelLevel.medium: [],
  WhisperModelLevel.large: [],
  // WHISPER-VARIANT-001 — dòng English-only (.en) dùng URL mặc định của
  // từng level (HuggingFace ggerganov/whisper.cpp) nên để rỗng ở đây.
  WhisperModelLevel.tinyEn: [],
  WhisperModelLevel.baseEn: [],
  WhisperModelLevel.smallEn: [],
  WhisperModelLevel.mediumEn: [],
};

/// Tên file được chấp nhận khi:
/// - build có sẵn trong assets
/// - bạn copy/import file .bin từ nguồn khác
final Map<WhisperModelLevel, List<String>> _acceptedModelNames = {
  WhisperModelLevel.tiny: [
    'ggml-tiny.bin',
  ],
  WhisperModelLevel.base: [
    'ggml-base.bin',
  ],
  WhisperModelLevel.small: [
    'ggml-small.bin',
  ],
  WhisperModelLevel.medium: [
    'ggml-medium.bin',
  ],
  WhisperModelLevel.large: [
    'ggml-large-v2.bin',
  ],
  WhisperModelLevel.tinyEn: [
    'ggml-tiny.en.bin',
  ],
  WhisperModelLevel.baseEn: [
    'ggml-base.en.bin',
  ],
  WhisperModelLevel.smallEn: [
    'ggml-small.en.bin',
  ],
  WhisperModelLevel.mediumEn: [
    'ggml-medium.en.bin',
  ],
};

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  PdfDiagnostics.install();

  // P1-1 (OPT-001) — khởi động chia phase (lazy-init):
  //  * Phase 0 (blocking, trước runApp): binding, media backend, Firebase,
  //    StorageService (Hive), box sync — những thứ app shell cần ngay.
  //  * Phase 1 (sau UI): local services (SharedPreferences, chrome layout).
  //  * Phase 2 (lazy, khi dùng): TextDevice/Soundlist/Dharma scan+load,
  //    AI init + OCR probe, STT/whisper bootstrap (đã background). Xem comment
  //    tại từng provider trong `_buildApp` và trigger ở màn hình tương ứng.

  // PSRC-219/220 (beta 1.29.0, L2) — Linux không có plugin âm thanh/video của
  // Flutter. Cắm backend media_kit (libmpv) TRƯỚC khi tạo AudioPlayer/
  // VideoPlayerController đầu tiên. Không có libmpv ⇒ hàm trả false và app
  // giữ nguyên hành vi cũ (báo đúng nguyên nhân + mở bằng trình phát hệ thống).
  LinuxMediaBackends.install();

  // PERF-001-A: đặt hạn mức ảnh tường minh (mặc định Flutter = 1000 ảnh /
  // 100 MB và không tự giảm khi rời màn — xem lib/services/image_cache_policy.dart).
  ImageCachePolicy.apply();

  // PERF-001-B: watchdog "nhả model khi rảnh". Công tắc ở Settings được đọc
  // sau (không block startup) nhưng đăng ký AI engine phải có TRƯỚC lượt
  // analyze đầu tiên.
  _wireModelIdleWatchdog();
  unawaited(_restoreModelIdleWatchdogSetting());

  // ★ Chỉ Firebase là bắt buộc trước runApp
  await _initializeFirebaseSafely();

  // Khởi tạo StorageService quản lý Hive
  final storage = StorageService();
  await storage.initialize();

  // AVTOOL-002 (PLAN-047 P1) — nối FFmpeg tải về (nếu có) vào đường tìm
  // binary. Không await phần dò (chỉ stat file): khởi động không bị chậm.
  unawaited(FfmpegRuntimeBootstrap.init());

  // WHISPER-CLI-WIN-001 (audit 1.29.0-Beta) — nối "bộ chạy Whisper" (nếu
  // người dùng đã cài bằng nút trong Cài đặt) vào đường tìm binary của
  // `in4up_stt`. Trước đây `whisper-cli.exe` chỉ được dò cạnh .exe/PATH nên
  // báo "Khong tim thay whisper binary" dù file đã có trong documents.
  unawaited(WhisperRuntimeBootstrap.init());

  // Mở box chứa hàng đợi các tác vụ đồng bộ dở dang khi mất mạng
  if (!Hive.isBoxOpen('vocab_sync_pending')) {
    await Hive.openBox<String>('vocab_sync_pending');
  }

  // Issue #391: chưa biết dữ liệu trên máy thuộc tài khoản nào thì đồng bộ tạm
  // dừng và hỏi. Phải nối TRƯỚC khi các provider nghe auth và bắt đầu đồng bộ.
  installSyncAccountPrompt(DictDeepLinkRouter.instance.navigatorKey);
  await SyncAccountGuard.instance
      .noteRestoredSession(AuthService().currentUserInfo?.uid);

  // Linux: FlutterFire không có plugin native → khôi phục phiên đăng nhập qua
  // REST fallback (chạy nền, không block startup; authStateChanges sẽ phát
  // user khi khôi phục xong, sync tự bật theo).
  if (!isFirebaseAvailable) {
    unawaited(FirebaseRestAuth().restoreSession());
  }

  // ★ runApp ngay - không block
  runApp(const MyApp());

  // PSRC-UPDATE-001 — báo bản mới. KHÔNG await, KHÔNG chặn khởi động: mạng
  // chậm hay GitHub sập cũng không được làm app mở chậm một giây nào.
  // Bên trong tự giãn cách 6 giờ và tự bỏ qua nếu người dùng đã chọn «Bỏ
  // qua bản này», nên gọi ở đây là an toàn mỗi lần mở app.
  //
  // Dùng CHUNG navigatorKey với deep link: MaterialApp chỉ nhận một key, và
  // tạo key thứ hai sẽ không bao giờ có Navigator gắn vào ⇒ sheet không mở
  // được. Đây là lỗi dễ mắc nên test `auto_update_prompt_test` khoá lại.
  AutoUpdatePrompt.install(DictDeepLinkRouter.instance.navigatorKey);
  unawaited(AutoUpdatePrompt.scheduleIfDue());

  // ADR-0018 P1 — link/tệp từ ngoài app. KHÔNG await: link đến muộn (app đã
  // chạy) đi qua `onLink` của MethodChannel, còn link khởi động chỉ xếp hàng
  // tới khi `navigatorKey` có Navigator. `args` là `argv` trên Windows/Linux
  // (`in4up.exe "C:\a.mdx"`); Android/iOS để trống.
  unawaited(DictDeepLinkRouter.instance.start(args));
  // ADR-0018 P2 — chữ bôi chọn từ app khác (ACTION_PROCESS_TEXT: Chrome,
  // đọc PDF…): một từ → mở Từ điển, cụm/câu → hiện bảng dịch (smart split).
  // Dùng chung `navigatorKey` với deep link (MaterialApp chỉ nhận một key).
  unawaited(ProcessTextRouter.instance.start());
  if (!kIsWeb) {
    DictDeepLinkRouter.instance.attachFileOpenHandler(
      IncomingFileRouter.instance.handleOpenPathLink,
    );
    unawaited(IncomingFileRouter.instance.start(args));
  }

  // IN4-15 (LOGIN-CRASH-002): chẩn đoán lúc khởi động — logcat trả lời
  // ngay: bản nào đang chạy (flavor), phiên đã khôi phục được chưa, và
  // auth có lỗi gì không (đăng nhập MỚI vs KHÔI PHỤC PHIÊN là 2 việc
  // khác nhau — không được suy từ avatar debug sang release).
  unawaited(AuthService().logAuthState('startup'));
  // Theo dõi MỌI thay đổi trạng thái auth (khôi phục phiên / đăng nhập xong
  // / sign-out) — phân biệt được "đăng nhập mới" với "khôi phục phiên".
  final authService = AuthService();
  authService.authStateChanges.listen(
    (_) => authService.logAuthState('change'),
    onError: (Object e) => authService.logAuthState('change-error', e),
  );

  // API-SYNC-001 (owner 2026-10-26): cấu hình "Server & API" (provider + key
  // + routing) đồng bộ lên `users/{uid}/ai_settings/current`. Gắn ở đây để
  // phiên đăng nhập nào cũng pull về trước khi user mở cài đặt — máy mới
  // không phải nhập lại key. Không block startup (chạy nền).
  unawaited(AiProviderStore.instance.ensureLoaded());
  AiSettingsCloudSync.instance.attach(store: AiProviderStore.instance);

  // ★ STT init chạy background sau khi UI đã show
  _bootstrapSttInBackground();
}

// ── PERF-001-B — watchdog "nhả model khi rảnh" ──────────────────────────────
//
// Chỉ ĐĂNG KÝ hàm nhả đã có sẵn của engine (không đổi logic engine):
//   • Gemma/AI  → `AiEngineGemma.dispose()` (packages/in4up_ai/…:275). Facade
//     tự dựng lại engine ở lượt sau vì `_ensureEngineReady()` coi state
//     `disposed` là "cần restart" (ai_service_facade.dart:742-752).
//   • Hy-MT / VieNeu tự đăng ký trong chính file engine (cùng package).
//   • STT/Sherpa: KHÔNG nối — xem ghi chú trong docs/project/PERF_001_MEASUREMENT.md
//     (recognizer đã được free sau MỖI lần transcribe; `SherpaModelManager
//     .dispose()` là teardown singleton, gọi lúc app đang chạy sẽ làm hỏng
//     Settings đang subscribe asrState/piperState).
///
/// ⚠ **CHƯA NỐI** trên thực tế: `ModelIdleWatchdog.engineWiringEnabled = false`
/// (rà PR #422 — engine chưa có khoá vòng đời chung). Hàm này vẫn tiêm hook để
/// lúc bật lại chỉ cần đổi một hằng số, nhưng `register()`/`touch()` bên trong
/// là no-op ⇒ không có lệnh nhả model nào chạy trong bản này.
void _wireModelIdleWatchdog() {
  final watchdog = ModelIdleWatchdog.instance;
  AiEngineGemma.onReadyHook = (engine) {
    watchdog.register('ai_gemma', engine.dispose, isBusy: () => engine.isBusy);
  };
  AiEngineGemma.onActivityHook = () => watchdog.touch('ai_gemma');
}

/// Đọc công tắc "Nhả model khi rảnh" đã lưu (mặc định TẮT) — chạy nền, không
/// block `runApp`.
Future<void> _restoreModelIdleWatchdogSetting() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    // `effectiveEnabled` ⇒ pref cũ lưu `true` vẫn thành `false` khi chưa nối.
    final enabled = ModelIdleWatchdog.effectiveEnabled(
      prefs.getBool(ModelIdleWatchdog.prefEnabledKey),
    );
    ModelIdleWatchdog.instance.setEnabled(enabled);
  } catch (e) {
    debugPrint('[in4up-perf] không đọc được công tắc watchdog: $e');
  }
}

void _bootstrapSttInBackground() {
  SttServiceFacade()
      .initialize(
    config: SttConfig.balanced,
    modelUrls: _sttModelUrls,
    acceptedModelNames: _acceptedModelNames,
  )
      .catchError((e) {
    debugPrint('⚠️ STT background init error: $e');
  });

  // Initialize Native FFI Whisper if on Windows
  WhisperService().initNativeContext().catchError((e) {
    debugPrint('⚠️ STT background init error: $e');
  });
}

Future<FirebaseApp?> _initializeFirebaseSafely() async {
  try {
    if (Firebase.apps.isNotEmpty) {
      isFirebaseAvailable = true;
      return Firebase.app();
    }

    late final FirebaseApp app;
    if (kIsWeb) {
      app = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } else if (Platform.isAndroid) {
      // Android: dùng google-services.json native để hỗ trợ flavors
      // File này đã chứa nhiều clients cho com.in4up, com.in4up.dev, com.in4up.beta...
      // Nếu dùng DefaultFirebaseOptions, chỉ có 1 appId và sẽ fail cho beta/dev
      // nên để Firebase tự đọc google-services.json
      try {
        app = await Firebase.initializeApp();
      } catch (e) {
        debugPrint('⚠️ Android native init failed, fallback to options: $e');
        // Fallback: dùng options theo flavor (androidForFlavor nằm trong
        // currentPlatform của bản đầy đủ). Lưu ý: CI workflow GHI ĐÈ
        // lib/firebase_options.dart bằng bản tối giản chỉ có currentPlatform
        // nên KHÔNG được gọi androidForFlavor trực tiếp ở đây — sẽ lỗi
        // "Member not found" và đỏ cả 3 nền tảng build.
        app = await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } else if (Platform.isIOS || Platform.isMacOS) {
      // iOS/macOS: dùng GoogleService-Info.plist (native)
      app = await Firebase.initializeApp();
    } else {
      // Windows / Linux: bắt buộc dùng options
      app = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    isFirebaseAvailable = true;
    debugPrint(
        '✅ Firebase initialized: ${app.options.projectId} flavor=${const String.fromEnvironment('FLAVOR', defaultValue: 'stable')}');
    // IN4-79/LOGIN-CRASH-002: in context đăng nhập ra logcat (tag
    // `in4up-auth`) để đối chiếu SHA-1:
    //   apksigner verify --print-certs <apk>  →  SHA-1 của APK đã ký
    //   google-services.json (client com.in4up → certificate_hash)
    // Hai SHA-1 phải giống nhau; khác ⇒ báo owner cập nhật secret CI.
    debugPrint(
        '[in4up-auth] firebase appId=${app.options.appId} project=${app.options.projectId}');
    return app;
  } on FirebaseException catch (e) {
    if (e.code == 'duplicate-app') {
      isFirebaseAvailable = true;
      return Firebase.app();
    }

    isFirebaseAvailable = false;
    debugPrint('⚠️ Firebase init failed: ${e.code} - ${e.message}');
    // Thử fallback không options cho Android
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final fallback = await Firebase.initializeApp();
        isFirebaseAvailable = true;
        return fallback;
      } catch (e2) {
        debugPrint('⚠️ Firebase fallback also failed: $e2');
      }
    }
    return null;
  } catch (e, st) {
    isFirebaseAvailable = false;
    debugPrint('⚠️ Firebase init failed: $e\n$st');
    return null;
  }
}

class _AppLocalServices {
  final SharedPreferences prefs;

  const _AppLocalServices({
    required this.prefs,
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final Future<_AppLocalServices> _localInitFuture;

  /// GLASS-SYNC-001: cầu nối `AppGlassSettings.enabled` → Provider để
  /// `MaterialApp` dựng lại ThemeData (Sara Jade) ngay khi bật/tắt gương.
  late final _GlassFlagNotifier _glassFlag;

  @override
  void initState() {
    super.initState();
    _glassFlag = _GlassFlagNotifier();
    _localInitFuture = _initializeLocalServices();
  }

  @override
  void dispose() {
    _glassFlag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AppLocalServices>(
      future: _localInitFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _AppLoadingScreen();
        }

        if (snapshot.hasError) {
          return _AppErrorScreen(error: snapshot.error);
        }

        final localServices = snapshot.data!;
        return AnimatedBuilder(
          animation: _glassFlag,
          builder: (context, _) => _buildApp(localServices),
        );
      },
    );
  }

  Future<_AppLocalServices> _initializeLocalServices() async {
    final prefs = await SharedPreferences.getInstance();

    // READ-UI-120 (audit v1.20.0):
    //  * nạp cấu hình chrome tab Đọc TRƯỚC khi dựng widget tree;
    //  * migrate tốc độ từ `playback_recipe` (SharedPreferences) sang
    //    `tts_speed` (Hive) — từ nay chỉ còn MỘT nguồn sự thật về tốc độ TTS.
    //    Chạy trước khi TextProvider._restoreFromStorage() đọc `tts_speed`.
    ReadChromeLayoutStore.instance.load();
    await _migrateLegacyPlaybackSpeed(prefs);

    return _AppLocalServices(prefs: prefs);
  }

  Future<void> _migrateLegacyPlaybackSpeed(SharedPreferences prefs) async {
    final raw = prefs.getString('playback_recipe');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['speed'] is num) {
        await StorageService().migrateLegacyPlaybackSpeed(
          (decoded['speed'] as num).toDouble(),
        );
      }
    } catch (_) {
      // Preference hỏng ⇒ bỏ qua, giữ tốc độ hiện tại.
    }
  }

  Widget _buildApp(_AppLocalServices localServices) {
    // GLASS-SYNC-001: theme đổi theo công tắc «hiệu ứng gương» (xem
    // `_glassFlag` / `AnimatedBuilder` ở `build`).
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
            create: (_) => LocaleProvider(localServices.prefs)),
        ChangeNotifierProvider(create: (_) => UnderstandProvider()),
        // The queue can mark each successfully loaded library item as played.
        ChangeNotifierProvider(create: (_) => AudioLibraryProvider()),
        ChangeNotifierProvider(
          create: (context) => PlayerProvider(
            understandProvider: context.read<UnderstandProvider>(),
            audioLibraryProvider: context.read<AudioLibraryProvider>(),
          ),
        ),
        // Âm mục (Soundlist): điểm, mục lục, đoạn âm thanh + theo dõi thói quen lặp
        // P1-1 (OPT-001): KHÔNG load eager — soundlist_panel initState và
        // `_saveMark` đã gọi `load()` (guard `isLoaded`) khi panel/âm mục mở.
        ChangeNotifierProvider(
          create: (ctx) => SoundlistProvider()
            ..attachPlayer(ctx.read<PlayerProvider>()),
        ),
        // Pháp thoại (PLAN-042 / DHRM-001): catalog + tiến độ nghe theo
        // `episodeKey`. Attach SAU PlayerProvider để bắt được vị trí phát.
        // P1-1 (OPT-001): KHÔNG load eager — dharma_library_screen initState
        // kích hoạt `load()` (guard `_loaded`) khi màn Pháp thoại mở; UI đã có
        // spinner cho trạng thái !isLoaded.
        ChangeNotifierProvider(
          create: (ctx) => DharmaProvider()
            ..attachPlayer(ctx.read<PlayerProvider>()),
        ),
        // Thư viện đọc (tab Thiết bị): quét thư mục trên máy (SAF tree, Android)
        // P1-1 (OPT-001): KHÔNG init eager — library_screen initState đã gọi
        // `ensureScanned()` (gồm init) khi tab Thiết bị mở. Khởi động không
        // phải trả chi phí quét thư mục nếu người dùng không dùng tab này.
        ChangeNotifierProvider(create: (_) => TextDeviceProvider()),
        ChangeNotifierProvider(create: (_) => TextProvider()),
        ChangeNotifierProvider(create: (_) => WaveformProvider()),
        ChangeNotifierProvider(
          create: (_) {
            final prov = VocabularyProvider();
            prov.loadData(); // Nạp danh sách từ cục bộ từ Hive
            unawaited(ReaderDisplaySettings().init()); // READ-630-03

            // Tự động kích hoạt sync khi có User đăng nhập — dùng stream thống
            // nhất của AuthService: Firebase plugin (Android/Win/macOS) hoặc
            // REST fallback (Linux — fix "không có nút đăng nhập trên Linux")
            AuthService().authStateChanges.listen((user) {
              if (user != null) {
                debugPrint('☁️ Sync Enabled for user: ${user.uid}');
                unawaited(prov.enableSync(user.uid));
              } else {
                prov.disableSync();
              }
            });

            return prov;
          },
        ),
        ChangeNotifierProvider(create: (_) => ShadowingProvider()),
        ChangeNotifierProvider(create: (_) => FocusProvider()),
        // MASCOT-006 (PLAN-053): quản gia chủ động — singleton attach 4
        // provider học tập; chip UI tự lắng nghe qua AnimatedBuilder
        // (không phụ thuộc Provider — linux_shell_regression).
        ChangeNotifierProvider<MascotProactiveService>(
          create: (context) {
            final service = MascotProactiveService.instance;
            service.attach(
              text: context.read<TextProvider>(),
              player: context.read<PlayerProvider>(),
              vocab: context.read<VocabularyProvider>(),
              focus: context.read<FocusProvider>(),
            );
            return service;
          },
        ),
        ChangeNotifierProvider(
            create: (_) => KaraokeSettingsProvider()..load()),
        ChangeNotifierProvider(
          create: (_) {
            final lhb = LearnByHeartProvider();
            unawaited(lhb.loadData()); // Nạp bài cục bộ (SharedPreferences)

            // LHB-006 — tự bật đồng bộ Thuộc Lòng khi có user đăng nhập, dùng
            // chung stream thống nhất của AuthService (plugin hoặc REST/Linux)
            // giống VocabularyProvider ⇒ cloud về đúng tài khoản.
            AuthService().authStateChanges.listen((user) {
              if (user != null) {
                unawaited(lhb.enableSync(user.uid));
              } else {
                lhb.disableSync();
              }
            });

            return lhb;
          },
        ),

        // Nếu đây là singleton/global controller thì dùng .value an toàn hơn
        ChangeNotifierProvider<MemoryController>.value(
          value: MemoryProvider.controller,
        ),

        Provider<SharedPreferences>.value(
          value: localServices.prefs,
        ),

        Provider<TtsService>(
          create: (_) => FlutterTtsServiceImpl(),
          dispose: (_, service) => service.dispose(),
        ),

        Provider<TtsNotificationService>(
          create: (_) => TtsNotificationService(),
        ),

        Provider<PlaybackEngine>(
          create: (ctx) => PlaybackEngine(ctx.read<TtsService>()),
          dispose: (_, engine) => engine.stop(),
        ),

        ChangeNotifierProvider<PlaybackController>(
          create: (ctx) => PlaybackController(
            ctx.read<PlaybackEngine>(),
            ctx.read<SharedPreferences>(),
            ctx.read<TtsNotificationService>(),
            () => ctx.read<LocaleProvider>().locale?.toLanguageTag() ??
                WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag(),
          ),
        ),

        // P1-1 (OPT-001): KHÔNG initializeAsync eager — facade tự init lazy ở
        // các entry method (sendMessage/analyze*/importModel*... — idempotent).
        // OCR probe (PSRC-253: đo RAM) cũng chuyển sang trigger khi mở bảng
        // model AI (ai_model_options_sheet) — không probe ML Kit lúc khởi động.
        ChangeNotifierProvider<AiServiceFacade>(
          create: (_) => AiServiceFacade(),
        ),
        // MASCOT-003 (PLAN-053/ADR-0041): bộ não phiên chat của linh vật
        // Sara — ĐẶT SAU facade (create đọc facade qua context.read).
        ChangeNotifierProvider<MascotController>(
          create: (context) => MascotController(
            facade: context.read<AiServiceFacade>(),
          ),
        ),
      ],
      child: Consumer<LocaleProvider>(
        builder: (context, localeProvider, child) {
          // GLASS-TAB-003 — nền đọc theo MỨC ĐẬM người dùng chọn, nên theme
          // phải dựng lại khi mức đổi. Đặt ValueListenableBuilder ở đây (gốc)
          // thay vì InheritedWidget: nền được đọc ở hàng trăm getter không có
          // BuildContext (custom painter, service), nên nguồn sự thật phải là
          // một notifier toàn cục đọc được ở mọi nơi.
          return ValueListenableBuilder<BackgroundDarkness>(
            valueListenable: AppSurfaceTone.level,
            builder: (context, tone, _) => MaterialApp(
              title: 'In4Up',
              debugShowCheckedModeBanner: false,
              // ADR-0018 P1: mở màn Từ điển từ ngoài widget tree (deep link).
              navigatorKey: DictDeepLinkRouter.instance.navigatorKey,
              locale: localeProvider.locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              localeResolutionCallback: (deviceLocale, supportedLocales) {
                if (deviceLocale != null) {
                  for (var locale in supportedLocales) {
                    if (locale.languageCode == deviceLocale.languageCode) {
                      return deviceLocale;
                    }
                  }
                }
                // Fallback to English if device locale is not supported
                return const Locale('en', '');
              },
              supportedLocales: AppLocalizations.supportedLocales,
              theme: _buildTheme(_glassFlag.glassOn),
              builder: (context, child) => _appBuilder(context, child),
              // KHÔNG key lại shell: MainShell sở hữu LazyIndexedStack (state
              // từng tab, vị trí phát, bản nháp). Đổi key = mất hết. Vì shell
              // là `const`, cây bên dưới không dựng lại khi mức nền đổi — nên
              // những bề mặt đọc AppSurfaceTone phải TỰ nghe (xem
              // `_ShellToneReload` bọc ngoài MainShell).
              home: const _ShellToneReload(),
            ),
          );
        },
      ),
    );
  }

  ThemeData _buildTheme([bool glass = false]) {
    return AppTheme.dark(glass: glass);
  }
}

/// GLASS-TAB-003 — làm mới cây shell khi mức đậm nền đổi, KHÔNG đổi `key`.
///
/// `MainShell` là `const` nên `MaterialApp` dựng lại không chạm tới cây con:
/// Flutter so sánh widget và bỏ qua vì cùng instance. Đổi `key` thì có tác
/// dụng nhưng xoá state của `LazyIndexedStack` (tab đang mở, vị trí phát).
///
/// Cách đúng là giống hệt thứ repo đã dùng cho hiệu ứng gương: cắm một
/// `ValueListenableBuilder` ở nơi cần vẽ lại, và để nó gọi lại builder. Ở đây
/// `builder` KHÔNG trả `child` mà trả một widget MỚI mỗi lần — `_ShellFrame`
/// giữ `const MainShell` bên trong, nên `MainShell` không dựng lại (state
/// sống), chỉ gradient/nền đọc `AppSurfaceTone` được vẽ lại.
class _ShellToneReload extends StatelessWidget {
  const _ShellToneReload();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<BackgroundDarkness>(
      valueListenable: AppSurfaceTone.level,
      // `ValueKey(tone)` trên khung ngoài: khung này không sở hữu state nào,
      // nên tạo mới nó mỗi mức là vô hại — còn `MainShell` bên trong là hằng.
      builder: (context, tone, _) => _ShellFrame(key: ValueKey(tone)),
    );
  }
}

class _ShellFrame extends StatelessWidget {
  const _ShellFrame({super.key});

  @override
  Widget build(BuildContext context) => const MainShell();
}

/// Cầu nối `AppGlassSettings.enabled` → `Provider`, để `MaterialApp` dựng lại
/// `ThemeData` (Sara Jade) ngay khi bật/tắt hiệu ứng gương.
class _GlassFlagNotifier extends ChangeNotifier {
  _GlassFlagNotifier() {
    AppGlassSettings.load();
    AppGlassSettings.enabled.addListener(_onGlassChanged);
    // GLASS-TAB-003 — khôi phục mức đậm nền đã lưu. Đặt cùng chỗ với gương vì
    // cả hai đều cần StorageService đã init, và cả hai đều dựng lại ThemeData.
    _restoreBackgroundDarkness();
  }

  /// Đọc tên enum đã lưu; tên lạ (bản cũ/đổi tên) thì rơi về `standard` thay vì
  /// ném — lựa chọn giao diện không được làm app không khởi động được.
  void _restoreBackgroundDarkness() {
    try {
      final name = StorageService().getBackgroundDarknessName();
      for (final tone in BackgroundDarkness.values) {
        if (tone.name == name) {
          AppSurfaceTone.set(tone);
          return;
        }
      }
    } catch (_) {
      AppSurfaceTone.set(BackgroundDarkness.standard);
    }
  }

  bool get glassOn => AppGlassSettings.enabled.value;

  void _onGlassChanged() => notifyListeners();

  @override
  void dispose() {
    AppGlassSettings.enabled.removeListener(_onGlassChanged);
    super.dispose();
  }
}

Widget _appBuilder(BuildContext context, Widget? child) {
  applySystemBarsStyle();
  return PdfDiagnosticOverlay(child: _clampedMediaQuery(context, child!));
}

Widget _clampedMediaQuery(BuildContext context, Widget? child) {
  final mediaQuery = MediaQuery.maybeOf(context);
  if (mediaQuery == null) return child ?? const SizedBox.shrink();

  return MediaQuery(
    data: mediaQuery.copyWith(
      textScaler: AppResponsive.clampTextScaler(mediaQuery.textScaler),
    ),
    child: child ?? const SizedBox.shrink(),
  );
}

class _AppLoadingScreen extends StatelessWidget {
  const _AppLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'In4Up',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.dark(),
      builder: (context, child) => _appBuilder(context, child),
      home: Scaffold(
        backgroundColor: AppSurfaceTone.base,
        body: SafeArea(
          child: Builder(
            builder: (innerContext) => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Brand mark
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/icons/app_icon.png',
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                      semanticLabel: 'In4Up logo',
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'In4Up',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    innerContext.uiText('Đang khởi động...'),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 40),
                  const SizedBox(
                    width: 200,
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF53D6BD),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppErrorScreen extends StatelessWidget {
  final Object? error;

  const _AppErrorScreen({this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'In4Up',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.dark(),
      builder: (context, child) => _appBuilder(context, child),
      home: Scaffold(
        backgroundColor: AppSurfaceTone.elevated,
        body: SafeArea(
          child: Builder(
            builder: (innerContext) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error, color: AppColors.danger, size: 64),
                    const SizedBox(height: 20),
                    Text(
                      '${innerContext.uiText('Lỗi khởi tạo ứng dụng')}:\n$error',
                      style: const TextStyle(color: AppColors.textPrimary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

