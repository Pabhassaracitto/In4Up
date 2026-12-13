// test/shell/shell_landing_restore_test.dart — SHELL-LANDING-001 (THU-22)
//
// Máy bắt cho "mở app nguội đáp về tab cấp 1 cuối phiên trước, ưu tiên intent".
//
// Vì sao test này dựng `MainShell` THẬT chứ không gọi helper: các lane trước
// trong repo viết đúng ở helper nhưng bị đường khác ghi đè (xem
// `test/files/incoming_file_open_test.dart` — chỉ kiểm router + host giả). Ở
// đây mỗi ca đi qua đúng cây widget, đúng `IncomingFileRouter`, đúng
// `WidgetActionRouter` của app; chỉ plugin ngoài (path_provider) được thay bằng
// seam `PathProviderPlatform` sẵn có.
//
// Nghiệm thu THU-22 §Nghiệm thu:
//   (a) thiếu dữ liệu ⇒ Home;
//   (b) chọn/lưu `read`, dựng lại shell ⇒ Đọc;
//   (c) lưu `listen`, cold start nhận share PDF ⇒ Đọc dù dữ liệu lưu là Listen,
//       kiểm đúng file/route;
//   + thứ tự bất đồng bộ (share đến trước / trong / sau restore), thao tác
//     người dùng thắng restore, giá trị lỗi & không hỗ trợ, thay tab nhanh,
//     dispose, các điểm điều hướng thực có trong app (shell, widget).
//
// "Mở app nguội" ở đây = dựng shell với một `GlobalKey` MỚI. Bản thân shell
// không cần biết chuyện đó: cờ chỉ-khôi-phục-một-lần tách theo
// `WidgetsBinding.instance`. Ca "dựng lại shell trong CÙNG tiến trình" (đổi
// ngôn ngữ/theme ⇒ không nhảy tab) KHÔNG kiểm được bằng widget test vì
// `flutter_test` giữ một `WidgetsBinding` cho cả file; đường đó khoá bằng mã ở
// nhánh `_landingClaimedBindingId` + QA máy thật.
//
// Chạy trong CI: file nằm trong bước "Linux shell tests" của
// `.github/workflows/app_analyze.yml` (cùng nhóm `main_shell.dart`).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/core/files/incoming_file_classifier.dart';
import 'package:in4up/core/files/incoming_file_router.dart';
import 'package:in4up/core/navigation/shell_navigation_request.dart';
import 'package:in4up/features/home_widgets/services/widget_action_router.dart';
import 'package:in4up/features/pdf_reader/pdf_reader_screen.dart';
import 'package:in4up/features/shadowing/providers/shadowing_provider.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/focus_provider.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/soundlist_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/providers/waveform_provider.dart';
import 'package:in4up/screens/home/home_screen.dart';
import 'package:in4up/screens/listen_mode/listen_mode_screen.dart';
import 'package:in4up/screens/main_shell.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/read_mode/read_mode_screen.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_engine.dart';
import 'package:in4up/screens/read_mode/services/tts_notification_service.dart';
import 'package:in4up/screens/read_mode/services/tts_service.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/screens/understand_mode/understand_workspace_screen.dart';
import 'package:in4up/services/learning_activity_service.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_queue_player.dart';

/// Khóa lưu tab — PHẢI khớp `kLandingTabPreferenceKey` của shell.
const String _kLandingKey = 'shell_landing_tab_v1';

/// Cờ onboarding của linh vật — chỉ để tắt tour lần đầu trong test.
const String _kMascotOnboardingKey = 'mascot_onboarding_done_v1';

class _NoopTtsService implements TtsService {
  @override
  Future<void> dispose() async {}
  @override
  set onComplete(VoidCallback? callback) {}
  @override
  set onError(void Function(String error)? callback) {}
  @override
  set onStart(VoidCallback? callback) {}
  @override
  Future<void> setLanguage(String locale) async {}
  @override
  Future<void> setSpeechRate(double rate) async {}
  @override
  Future<void> speak(String text) async {}
  @override
  void stop() {}
}

/// `path_provider` giả: trả thư mục tài liệu của app.
///
/// Vì sao cần: cold start nhận share PDF ⇒ `_openIncomingPdf` ⇒
/// `UnifiedReadImportService.persistImportedFile` ⇒
/// `getApplicationDocumentsDirectory()`. Thiếu seam này thì plugin vắng mặt và
/// tệp không bao giờ được nhập — test sẽ "xanh giả".
class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.documentsPath);

  final String documentsPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => documentsPath;

  @override
  Future<String?> getTemporaryPath() async => documentsPath;

  @override
  Future<String?> getApplicationSupportPath() async => documentsPath;
}

/// Host trung chuyển: router RIÊNG của test phân loại tệp + chép vào bộ nhớ bền
/// vững (code thật), rồi chuyền payload đã chuẩn hoá sang
/// `IncomingFileRouter.instance` — chính instance mà `MainShell` gắn vào. Nhờ
/// vậy đường mở vẫn là đường thật (`_openIncomingPdf` → `PdfReaderScreen`) mà
/// không phụ thuộc host mà test khác trong cùng tiến trình đã gắn.
class _OpenRelayHost implements IncomingFileOpenHost {
  _OpenRelayHost(this.onUnsupported);

  final void Function(IncomingUnsupportedReason reason) onUnsupported;

  @override
  bool get isReady => true;

  Future<void> _relay(String localPath, String displayName) =>
      IncomingFileRouter.instance.enqueue(
        IncomingFilePayload(
          localPath: localPath,
          displayName: displayName,
          source: 'test_relay',
        ),
      );

  @override
  Future<void> openPdf(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  Future<void> openTextDocument(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  Future<void> openAudio(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  Future<void> openVideo(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  Future<void> openDictionary(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  Future<void> openWebBundle(
          {required String localPath, required String displayName}) =>
      _relay(localPath, displayName);
  @override
  void showUnsupportedMessage({
    required IncomingUnsupportedReason reason,
    required String displayName,
  }) =>
      onUnsupported(reason);
  @override
  void showOpenError({required String displayName}) {
    // Router thật sẽ báo qua shell; test không cần thêm hành vi.
  }
}

void main() {
  // Nhóm shell cần engine thật (Hive đọc/ghi đĩa, Router của ShellRouter).
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Directory docsDir;
  late PathProviderPlatform previousPaths;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('shell_landing_');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings');
  });

  setUp(() {
    // Test này KIỂM chính preference nên phải xoá sạch giữa các ca.
    Hive.box<dynamic>('settings').clear();
    // Tour onboarding lần đầu (MASCOT-008) không liên quan SHELL-LANDING-001 và
    // sẽ hẹn 1,8 s bằng `Timer` — tắt hẳn để fake-async không phải chờ nó.
    Hive.box<dynamic>('settings').put(_kMascotOnboardingKey, true);
    docsDir = Directory('${tempDir.path}/docs')..createSync(recursive: true);
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProvider(docsDir.path);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TranslationService.debugSetInstance(TranslationService.forTest());
    WidgetActionRouter.instance.resetForTest();
    ShellNavigationRequest.pending.value = null;
  });

  tearDown(() {
    ShellNavigationRequest.pending.value = null;
    TranslationService.debugSetInstance(null);
    PathProviderPlatform.instance = previousPaths;
    WidgetActionRouter.instance.resetForTest();
    debugDefaultTargetPlatformOverride = null;
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  // ───────────────────────────────────────────────────────────────────────
  // Hạ tầng
  // ───────────────────────────────────────────────────────────────────────

  /// Dựng shell thật với bộ provider tối thiểu đã chứng minh chạy trên CI
  /// (`test/linux_shell_regression_test.dart`, `test/theme/shell_side_rail_layout_test.dart`).
  Future<void> pumpShell(WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);

    final activity = LearningActivityService(
      storage: InMemoryLearningActivityStorage(),
    );
    addTearDown(activity.dispose);
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => UnderstandProvider()),
          ChangeNotifierProvider<PlayerProvider>(
            create: (context) => PlayerProvider(
              understandProvider: context.read<UnderstandProvider>(),
              audioService: FakeQueueAudio(),
              storage: FakeQueueStorage(),
              initializeSttService: false,
              loadCachedLrc: false,
            ),
          ),
          ChangeNotifierProvider(create: (_) => SoundlistProvider()),
          ChangeNotifierProvider(create: (_) => TextProvider()),
          ChangeNotifierProvider(create: (_) => WaveformProvider()),
          ChangeNotifierProvider(create: (_) => ShadowingProvider()),
          ChangeNotifierProvider(create: (_) => VocabularyProvider()),
          ChangeNotifierProvider(create: (_) => FocusProvider(service: activity)),
          ChangeNotifierProvider(create: (_) => MemoryController()),
          Provider<SharedPreferences>.value(value: prefs),
          Provider<TtsService>(create: (_) => _NoopTtsService()),
          Provider<TtsNotificationService>(
              create: (_) => TtsNotificationService()),
          Provider<PlaybackEngine>(
            create: (context) => PlaybackEngine(context.read<TtsService>()),
          ),
          ChangeNotifierProvider<PlaybackController>(
            create: (context) => PlaybackController(
              context.read<PlaybackEngine>(),
              context.read<SharedPreferences>(),
              context.read<TtsNotificationService>(),
              () => 'vi',
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: MainShell(key: GlobalKey()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    // Nhịp ngắn nữa để future đọc/ghi prefs chạy xong trong fake-async.
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  }

  /// "Tắt app": State bị dispose (một widget test không mở lại được sau đó —
  /// xem cảnh báo ở đầu file).
  ///
  /// Các router singleton gỡ host ở `dispose()` của shell, và mỗi ca dựng shell
  /// một lần, nên phần đóng này là bắt buộc chứ không phải trang trí: thiếu nó
  /// thì host cũ (đã chết) còn nằm trong `IncomingFileRouter` và ca sau sẽ
  /// "không thấy tệp mở" dù code đúng.
  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<void> setStoredTab(Object? value) async {
    await Hive.box<dynamic>('settings').put(_kLandingKey, value);
  }

  Object? storedTab() => Hive.box<dynamic>('settings').get(_kLandingKey);

  Finder primaryTab(String label) => find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == label,
      );

  Map<String, String> shellLabels(WidgetTester tester) {
    final l10n = AppLocalizations.of(tester.element(find.byType(MainShell)));
    return {'home': l10n.home, 'read': l10n.read, 'listen': l10n.listen};
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    final finder = primaryTab(label);
    expect(finder, findsOneWidget, reason: 'không thấy tab "$label"');
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.takeException(), isNull);
  }

  /// Đẩy một tệp share qua `IncomingFileRouter` THẬT bằng router riêng — cùng
  /// mẫu với `test/files/incoming_file_open_test.dart`, nên phân loại, chép
  /// bền vững và khử trùng lặp đều là code thật.
  Future<void> shareFile(
    String fileName,
    List<int> bytes, {
    required String mimeType,
    void Function(IncomingUnsupportedReason reason)? onUnsupported,
  }) async {
    final channelName = 'in4up_test/shell_landing_$fileName';
    final channel = MethodChannel(channelName);
    final stageDir = Directory('${docsDir.path}/in4up_incoming')
      ..createSync(recursive: true);
    final staged = File('${stageDir.path}/$fileName')
      ..writeAsBytesSync(bytes, flush: true);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final router = IncomingFileRouter(
      channel: channel,
      appDocumentsDirProvider: () async => docsDir,
      audioPersister: ({required sourcePath, required displayName}) async =>
          sourcePath,
    );
    await router.attachHost(
      _OpenRelayHost(onUnsupported ?? (reason) {
        debugPrint('[test] unsupported: $reason');
      }),
    );
    await router.start(const <String>[]);
    await router.enqueue(
      IncomingFilePayload(
        localPath: staged.path,
        displayName: fileName,
        mimeType: mimeType,
        originalUri: 'content://share/$fileName',
        source: 'android_view',
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // (a) Thiếu dữ liệu / dữ liệu không dùng được ⇒ Home
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — Home khi không có dữ liệu dùng được', () {
    testWidgets('prefs trống ⇒ mở app đáp ở Home', (tester) async {
      expect(storedTab(), isNull);
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
      expect(find.byType(ListenModeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('giá trị lạ ⇒ Home, không ném lỗi', (tester) async {
      await setStoredTab('khong-phai-tab');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('giá trị rỗng ⇒ Home', (tester) async {
      await setStoredTab('');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('giá trị đúng tên nhưng SAI HOA/thường ⇒ Home (khớp chính xác)',
        (tester) async {
      await setStoredTab('READ');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
    });

    test('sai kiểu (số) ⇒ `getSetting<String>` trả null ⇒ Home', () async {
      await setStoredTab(7);
      expect(StorageService().getSetting<String>(_kLandingKey), isNull);
      expect(_kLandingKey.endsWith('_v1'), isTrue);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // (b) Lưu + khôi phục tab
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — lưu và khôi phục tab', () {
    testWidgets('chọn tab Đọc ⇒ lưu `read` (không phải lưu `home`)',
        (tester) async {
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tapTab(tester, labels['read']!);
      expect(find.byType(ReadModeScreen), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'read');
    });

    testWidgets('lưu `read` ⇒ shell dựng ra ở Đọc, không phải Home',
        (tester) async {
      await setStoredTab('read');
      await pumpShell(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('lưu `listen` ⇒ mở vào tab Nghe, 5 tab giữ nguyên',
        (tester) async {
      await setStoredTab('listen');
      await pumpShell(tester);

      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      final l10n = AppLocalizations.of(tester.element(find.byType(MainShell)));
      expect(primaryTab(l10n.home), findsOneWidget);
      expect(primaryTab(l10n.read), findsOneWidget);
      expect(primaryTab(l10n.listen), findsOneWidget);
      expect(primaryTab(l10n.understand), findsOneWidget);
      expect(primaryTab(l10n.remember), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('lưu `understand` ⇒ mở tab Hiểu', (tester) async {
      await setStoredTab('understand');
      await pumpShell(tester);
      expect(find.byType(UnderstandWorkspaceScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('lưu `remember` ⇒ không mở Home/Đọc/Hiểu', (tester) async {
      await setStoredTab('remember');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(ReadModeScreen), findsNothing);
      expect(find.byType(UnderstandWorkspaceScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('chọn Home cũng được lưu (lần sau vẫn Home)', (tester) async {
      await setStoredTab('read');
      await pumpShell(tester);
      final labels = shellLabels(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);

      await tapTab(tester, labels['home']!);
      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'home');
    });

    testWidgets('mở nguội rồi đổi tab: giá trị cũ KHÔNG quay lại',
        (tester) async {
      await setStoredTab('remember');
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tapTab(tester, labels['read']!);
      await tester.pump(const Duration(milliseconds: 60));
      expect(storedTab(), 'read');
      expect(storedTab(), isNot('remember'));
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // (c) + Ý định tường minh thắng khôi phục
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — intent thắng tab đã lưu', () {
    testWidgets(
        'cold start: lưu `listen` + share PDF ⇒ mở ĐÚNG file ở tab Đọc',
        (tester) async {
      await setStoredTab('listen');
      // Thứ tự native: intent vào hàng đợi TRƯỚC khi UI sẵn sàng.
      await shareFile('giao_trinh.pdf', _pdfBytes('cold start'),
          mimeType: 'application/pdf');

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 400));

      // 1. ĐÚNG tab.
      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(ListenModeScreen), findsNothing);

      // 2. ĐÚNG route: màn đọc PDF được mở. Không dựng viewer pdfrx trong
      //    widget test (engine native vắng mặt) — mốc đo là route + tham số.
      expect(find.byType(PdfReaderScreen), findsOneWidget);
      final reader =
          tester.widget<PdfReaderScreen>(find.byType(PdfReaderScreen));
      final reopened = File(reader.pdfPath);
      expect(reopened.existsSync(), isTrue, reason: reader.pdfPath);
      expect(reopened.path, contains('in4up_pdfs'));
      expect(reopened.path, contains('giao_trinh.pdf'));
      expect(reopened.lengthSync(), _pdfBytes('cold start').length);

      // 3. Preference chuyển sang `read` — lần mở sau đáp ở Đọc.
      await tester.pump(const Duration(milliseconds: 40));
      expect(storedTab(), 'read');
    });

    testWidgets('share tệp văn bản ⇒ tab Đọc, tệp được nạp', (tester) async {
      await setStoredTab('listen');
      await shareFile('ghi_chu.txt', 'Dòng một\nDòng hai\n'.codeUnits,
          mimeType: 'text/plain');

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(ListenModeScreen), findsNothing);
      expect(find.byType(PdfReaderScreen), findsNothing);
      await tester.pump(const Duration(milliseconds: 40));
      expect(storedTab(), 'read');
    });

    testWidgets('share âm thanh ⇒ tab Nghe dù đã lưu `read`', (tester) async {
      await setStoredTab('read');
      await shareFile('bai_nghe.mp3', List<int>.filled(256, 3),
          mimeType: 'audio/mpeg');

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
    });

    testWidgets('share định dạng KHÔNG hỗ trợ ⇒ giữ tab đã lưu + báo',
        (tester) async {
      await setStoredTab('listen');
      IncomingUnsupportedReason? reported;
      await shareFile('cai_dat.apk', List<int>.filled(64, 0),
          mimeType: 'text/plain', // giả mạo text/plain: vẫn phải bị chặn
          onUnsupported: (reason) => reported = reason);

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 400));

      // Không có tab nào bị "cướp" và người dùng được báo (không im lặng).
      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(reported, IncomingUnsupportedReason.blockedExecutable);
      expect(storedTab(), 'listen');
    });

    testWidgets('intent đến SAU khi shell dựng ⇒ thắng tab đang mở',
        (tester) async {
      await setStoredTab('listen');
      await pumpShell(tester);
      expect(find.byType(ListenModeScreen), findsOneWidget);

      await shareFile('sau_khi_mo.pdf', _pdfBytes('sau khi shell dựng'),
          mimeType: 'application/pdf');
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(PdfReaderScreen), findsOneWidget);
      final reader =
          tester.widget<PdfReaderScreen>(find.byType(PdfReaderScreen));
      expect(File(reader.pdfPath).path, contains('sau_khi_mo.pdf'));

      // Đóng route PDF trước khi hết ca (không để viewer pdfrx sống sang ca sau).
      Navigator.of(tester.element(find.byType(PdfReaderScreen))).pop();
      await tester.pump(const Duration(milliseconds: 150));
    });

    testWidgets('điều hướng shell từ màn khác thắng tab đã lưu',
        (tester) async {
      await setStoredTab('listen');
      await pumpShell(tester);
      expect(find.byType(ListenModeScreen), findsOneWidget);

      // CABIN-SAVE-001 / YT-MEDIA-LIB-001.
      ShellNavigationRequest.openRead();
      await tester.pump(const Duration(milliseconds: 60));

      expect(find.byType(ReadModeScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'read');
    });

    testWidgets('widget `in4up://nav/studio?target=read` thắng tab đã lưu',
        (tester) async {
      await setStoredTab('listen');
      // Cold start từ Home Screen Widget: router nhận URI trước khi shell mount.
      expect(
        WidgetActionRouter.instance
            .tryHandleRawUri('in4up://nav/studio?target=read'),
        isTrue,
      );

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(ListenModeScreen), findsNothing);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Ghi preference: nhanh, dispose
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — ghi preference an toàn', () {
    testWidgets('bấm nhanh nhiều tab ⇒ lưu giá trị MỚI NHẤT', (tester) async {
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tester.tap(primaryTab(labels['read']!));
      await tester.tap(primaryTab(labels['listen']!));
      await tester.tap(primaryTab(labels['home']!));
      await tester.pump(const Duration(milliseconds: 120));

      expect(storedTab(), 'home');
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('dispose ngay sau khi chạm tab ⇒ không lỗi, vẫn lưu',
        (tester) async {
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tester.tap(primaryTab(labels['read']!));
      await closeApp(tester); // tắt app trước khi future ghi xong
      await tester.pump(const Duration(milliseconds: 80));

      expect(tester.takeException(), isNull);
      expect(storedTab(), 'read');
    });
  });
}

/// PDF tối thiểu nhưng ĐỦ hợp lệ theo `inspectPdfForOpen` (header `%PDF-` +
/// ≥ 128 byte) để `PdfReaderScreen` đi tiếp thay vì báo lỗi trước khi mở.
List<int> _pdfBytes(String marker) {
  final head = '%PDF-1.7\n% $marker\n';
  final body = '1 0 obj << /Type /Catalog >> endobj\n';
  final pad = 'X' * 256;
  return '${head}${body}${pad}'.codeUnits;
}
