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
// không phân biệt "mở nguội" với "dựng lại": nó khôi phục đúng một lần trong
// `initState` của mỗi State. Vì vậy ca (b) — lưu `read` rồi dựng shell lại ⇒
// Đọc — chính là ca thật của người dùng (mở lại app), và dựng lại shell trong
// CÙNG State (đổi ngôn ngữ/nền) thì tab đang mở được giữ nguyên vì `main.dart`
// không key lại `MainShell`.
//
// Yêu cầu đến từ ngoài (`IncomingFileRouter`, `WidgetActionRouter`,
// `ShellNavigationRequest`) được xếp vào hàng đợi TRƯỚC khi shell mount và chỉ
// xả ở post-frame đầu tiên, tức SAU khi khôi phục xong ⇒ ý định thắng tab lưu.
// Test gọi đúng thứ tự native (`enqueue` trước, `pumpWidget` sau).
//
// Chạy trong CI: bước riêng `SHELL-LANDING-001 — hành vi thật (widget)` trong
// `.github/workflows/app_analyze.yml` (job `analyze-and-locale-test`),
// `flutter test --concurrency=1 --reporter=expanded --timeout=15s
// test/shell/shell_landing_restore_test.dart`. Tách bước riêng để một tệp đỏ ở
// đây không bị đọc thành "shell flaky" của bước `Linux shell tests` (bước đó
// chạy các tệp khác). Bước này là GATE thật: exit code của suite truyền thẳng
// ra job (không cờ bỏ qua lỗi, không ép exit 0) — HUB yêu cầu 2026-12-14/25.
//
// TRẠNG THÁI THẬT (đo, không đoán lại bằng run 49232705004):
//   • Suite CÓ chạy: ca 1–3 đạt; các ca sau từng đỏ/treo vì lỗi CỦA TEST chứ
//     không phải treo mù — (i) thiếu `closeApp` ở 14 ca nên
//     `debugDefaultTargetPlatformOverride` còn nguyên khi binding kiểm invariant
//     foundation; (ii) ca plain `test` và ca "khóa bị xoá" `await` IO đĩa thật
//     (Hive put/delete) trong vùng fake-async ⇒ treo tới timeout; (iii) các ca
//     share cần IO tệp thật của router ở vùng real-async.
//   • Các ca này đã sửa theo đúng ba nguyên nhân trên (xem chú thích từng
//     helper). Số ca chạy/đạt của SHA cuối xem HQ-004 + thân PR.
// Nghiệm thu THU-22 trên MÁY THẬT (intent/share của hệ điều hành) vẫn cần.

import 'dart:async';
import 'dart:convert';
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

/// Router RIÊNG cho mỗi ca: cùng code thật (`IncomingFileRouter`), nhưng đăng
/// ký trên kênh riêng và tự chuyển yêu cầu sang `IncomingFileRouter.instance` —
/// chính singleton mà `MainShell` gắn host.
///
/// Vì sao cần một router thay vì đẩy thẳng vào singleton: kênh `in4up/files`
/// của singleton có thể đã bị ca khác/plugin khác gắn handler trong cùng tiến
/// trình test. Kênh riêng cho mỗi ca là cách duy nhất không phụ thuộc thứ tự.
///
/// Vì sao phải dựng router này TRƯỚC `pumpWidget`: lúc shell `initState` chạy,
/// `IncomingFileRouter.instance` chưa có host; yêu cầu relay sang đó sẽ nằm
/// trong hàng đợi của nó cho tới post-frame đầu tiên — đúng thứ tự native khi
/// người dùng bấm «Chia sẻ → in4up» từ app khác rồi app mới mở.
class _ShareHarness implements IncomingFileOpenHost {
  _ShareHarness({required this.docsDir, required this.onUnsupported}) {
    _router = IncomingFileRouter(
      channel: MethodChannel('in4up_test/shell_landing_share'),
      appDocumentsDirProvider: () async => docsDir,
      audioPersister: ({required sourcePath, required displayName}) async =>
          sourcePath,
    );
    // Gắn host của router RIÊNG ngay: nhờ vậy `enqueue` xử lý được cả khi
    // shell chưa tồn tại, đúng lúc native gửi intent lúc khởi động lạnh.
    unawaited(_router.attachHost(this));
  }

  final Directory docsDir;
  final void Function(IncomingUnsupportedReason reason) onUnsupported;
  late final IncomingFileRouter _router;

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
    // Mồi hàng ghi của Hive NGAY tại đây (vùng THẬT của setUpAll): vòng lặp
    // ghi của Hive khởi tạo ở lần ghi đầu tiên và neo vào zone của lần ghi
    // đó. Nếu lần ghi đầu tiên là `put` trong thân `testWidgets` (fake zone),
    // completer của nó bị bỏ rơi khi FakeAsync của ca kết thúc — mọi lần ghi
    // xếp sau đều chờ một future không bao giờ hoàn tất. Đo được: chuỗi
    // `_persistLandingTab` kẹt ở lượt ghi thứ hai (ca bấm nhanh giữ nguyên
    // `listen`, run 51773693756) và `clear()` ở setUp không áp vào map.
    // Ghi-rồi-xoá một khoá thử ở đây neo vòng ghi vào vùng thật; các future
    // ghi tạo từ fake zone sau này hoàn tất vào hàng đợi của fake zone và
    // được `pump`/`settleRealIo` xả bình thường.
    final primer = Hive.box<dynamic>('settings');
    await primer.put(_kLandingKey, 'home');
    await primer.delete(_kLandingKey);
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
    // Trả lại trong `closeApp` (cuối thân ca) — KHÔNG dựa vào tearDown, vì invariant
    // của flutter_test chạy trước tearDown.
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
    // Xả các Timer một lần (hint 900ms, SnackBar 4s...) còn sót sau khi cây bị
    // tháo: không xả thì binding ném "A Timer is still pending even after the
    // widget tree was disposed" ở invariant cuối ca (đo ở ca điều hướng shell,
    // run 51768236876). Shell đã dispose nên các timer của nó đều đã cancel;
    // phần còn lại là timer của messenger/hint phía trên route.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    // `debugDefaultTargetPlatformOverride` phải trả lại TRƯỚC khi thân ca kết thúc:
    // `TestWidgetsFlutterBinding._verifyInvariants` chạy ngay sau thân ca (trước
    // tearDown) và ném "The value of a foundation debug variable was changed by the
    // test" (đo được ở run 49230109829, ca 1).
    debugDefaultTargetPlatformOverride = null;
  }

  /// Cho các ca `test(...)` THUẦN (không có `tester`, không có fake-async):
  /// ở đó `await` IO thật là hợp lệ.
  Future<void> setStoredTabPlain(Object? value) =>
      Hive.box<dynamic>('settings').put(_kLandingKey, value);

  /// Ghi vào Hive **không chờ đĩa**: `Box.put` cập nhật map trong bộ nhớ NGAY (đồng
  /// bộ) rồi mới ghi đĩa ở nền; `StorageService.getSetting` đọc map đó ⇒ giá trị
  /// mới thấy được ngay sau `pump()`. Đây là điều test cần (khôi phục đọc lúc
  /// `initState`), không phải chờ đĩa.
  ///
  /// Vì sao KHÔNG bọc `tester.runAsync`: đã ĐO (run 49230109829) — ca 2, ca ĐẦU TIÊN
  /// dùng `runAsync`, treo 3m50s và bị cắt; trong khi ca 1 (không `runAsync`) chạy
  /// xong. `runAsync` treo ở đây vì future hoàn tất của box được tạo trong
  /// `setUpAll` (vùng đồng hồ của test), không phải vì `put` chậm.
  Future<void> setStoredTab(WidgetTester tester, Object? value) async {
    unawaited(Hive.box<dynamic>('settings').put(_kLandingKey, value));
    await tester.pump();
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

  /// Đảo lượt real/fake để IO thật ở phía shell hoàn tất mà không treo:
  /// `runAsync` cho event loop THẬT chạy (IO hoàn tất được đưa vào hàng đợi
  /// microtask của fake zone), `pump` ngay sau xả hàng đợi đó và dựng frame.
  /// Lặp vài vòng vì mỗi `await` IO của shell là một chặng riêng.
  ///
  /// KHÔNG `await` trực tiếp một future do fake zone tạo ra từ vùng thật — đó
  /// là lỗi đã đo của `runAsync` + Hive put lượt trước (run 49230109829). Ở đây
  /// chỉ chờ một `Future.delayed` thật tự tạo nên không thể xếp hàng sau
  /// completer của fake zone.
  Future<void> settleRealIo(WidgetTester tester, {int turns = 14}) async {
    for (var i = 0; i < turns; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    // CƯỚI VÒNG phải là lượt THẬT rồi mới pump: pump cuối của vòng lặp có thể
    // mới KÍCH HOẠT chặng IO cuối (vd chuỗi ghi của `_persistLandingTab` ở ca
    // bấm nhanh) — không có lượt thật sau đó thì IO ấy chưa hoàn tất khi ca
    // kiểm tra (đo: Actual 'listen' thay vì 'home', run 51768236876).
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 40));
  }

  /// Như `settleRealIo` nhưng dừng ngay khi [done] thành thật (tối đa
  /// [maxTurns] vòng). Chuỗi IO của shell/router gồm nhiều chặng tuần tự, mỗi
  /// chặng cần một lượt thật riêng; số vòng cố định dễ hụt hoặc thừa tuỳ tốc
  /// đĩa của máy chạy — chờ theo điều kiện đích là cách duy nhất ổn định.
  Future<void> settleUntil(
    WidgetTester tester,
    bool Function() done, {
    int maxTurns = 48,
  }) async {
    if (!done()) {
      for (var i = 0; i < maxTurns; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 60));
        if (done()) break;
      }
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 40));
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    final finder = primaryTab(label);
    expect(finder, findsOneWidget, reason: 'không thấy tab "$label"');
    await tester.tap(finder);
    // Chạm tab kéo theo chuỗi ghi Hive của shell (`_persistLandingTab` await
    // put): đảo lượt thật/fake để chuỗi ấy kịp chép giá trị vào map trước khi
    // ca kiểm `storedTab()`.
    await settleRealIo(tester, turns: 6);
    expect(tester.takeException(), isNull);
  }

  /// Đẩy một tệp share ĐÚNG thứ tự native: shell CHƯA được dựng.
  ///
  /// Router riêng của ca chạy code thật (phân loại theo đuôi + chữ ký byte,
  /// chép bền vững vào `in4up_pdfs/`, khử trùng lặp) rồi chuyển yêu cầu sang
  /// `IncomingFileRouter.instance`; singleton chưa có host nên giữ yêu cầu
  /// trong hàng đợi của nó cho tới post-frame đầu tiên của shell.
  /// Tệp staged được tạo **đồng bộ** ở đây nên chắc chắn tồn tại khi router đọc.
  /// `tester` vẫn nhận để đồng nhất với `setStoredTab` và để `pump()` sau khi xếp
  /// hàng (không `runAsync` — xem chú thích `setStoredTab`).
  Future<void> shareFile(
    WidgetTester tester,
    String fileName,
    List<int> bytes, {
    required String mimeType,
    void Function(IncomingUnsupportedReason reason)? onUnsupported,
    bool shellReady = false,
  }) async {
    final stageDir = Directory('${docsDir.path}/in4up_incoming')
      ..createSync(recursive: true);
    final staged = File('${stageDir.path}/$fileName')
      ..writeAsBytesSync(bytes, flush: true);

    final harness = _ShareHarness(
      docsDir: docsDir,
      onUnsupported: onUnsupported ?? (reason) {
        debugPrint('[test] unsupported: $reason');
      },
    );
    // Giai đoạn 1 của router (đọc header, phân loại, chép bền vững vào
    // `in4up_pdfs/`, relay sang singleton) là IO THẬT. Khi shell CHƯA dựng
    // (cold start) chạy nó trong `runAsync`: mọi future được tạo trong vùng
    // thật nên hoàn tất thật, singleton chưa có host nên chỉ xếp hàng — giữ
    // nguyên thứ tự native "intent đến trước khi UI sẵn sàng".
    //
    // Khi shell ĐÃ dựng (`shellReady`), shell sẽ `setState` ngay trong lúc xả
    // hàng; để việc dựng/khởi khung ở yên vùng fake-async, chỉ xếp hàng rồi để
    // ca tự đảo lượt bằng `settleRealIo` sau đó.
    //
    // Lưu ý phân biệt với lần đo treo cũ: `runAsync` bọc `enqueue` ở đây KHÁC
    // `runAsync` bọc Hive `put` (đã đo treo, run 49230109829) — enqueue không
    // chạm hàng đợi ghi của Hive nên không xếp sau completer của fake zone.
    final payload = IncomingFilePayload(
      localPath: staged.path,
      displayName: fileName,
      mimeType: mimeType,
      originalUri: 'content://share/$fileName',
      source: 'android_view',
    );
    if (shellReady) {
      unawaited(harness._router.enqueue(payload));
    } else {
      await tester.runAsync(() => harness._router.enqueue(payload));
    }
    await tester.pump();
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
      await setStoredTab(tester, 'khong-phai-tab');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('giá trị rỗng ⇒ Home', (tester) async {
      await setStoredTab(tester, '');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('giá trị đúng tên nhưng SAI HOA/thường ⇒ Home (khớp chính xác)',
        (tester) async {
      await setStoredTab(tester, 'READ');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
      await closeApp(tester);
    });

    test('sai kiểu (số) ⇒ `getSetting<String>` ném TypeError (shell bắt ⇒ Home)', () {
      // KHÔNG `await` put: future-hoàn-tất của Hive xếp hàng sau các completer đã
      // tạo trong vùng fake-async của ca widget trước ⇒ treo đúng 15 s timeout
      // (run 49232705004). Map trong bộ nhớ cập nhật ĐỒNG BỘ ngay khi gọi put
      // nên kiểm tra đồng bộ ngay sau đó là đủ (xem chú thích `setStoredTab`).
      unawaited(setStoredTabPlain(7));
      // Hợp đồng THẬT của `getSetting<T>` (`as T?`): giá trị sai kiểu NÉM
      // TypeError chứ không trả null (đo ở run 51762817974). Shell bắt lỗi này
      // và rơi về Home — ca widget ngay sau kiểm đúng đầu ra đó.
      expect(
        () => StorageService().getSetting<String>(_kLandingKey),
        throwsA(isA<TypeError>()),
      );
      expect(_kLandingKey.endsWith('_v1'), isTrue);
      // Chỉ MỘT khóa mới, đúng hậu tố `_v1` theo THU-22.
      expect(_kLandingKey, 'shell_landing_tab_v1');
    });

    testWidgets('sai kiểu (số) ⇒ shell dựng ra Home, không ném lỗi',
        (tester) async {
      await setStoredTab(tester, 7);
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('giá trị có khoảng trắng thừa ⇒ vẫn về đúng tab',
        (tester) async {
      await setStoredTab(tester, '  read  ');
      await pumpShell(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('khóa bị xoá giữa hai phiên ⇒ Home', (tester) async {
      await setStoredTab(tester, 'read');
      await pumpShell(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);
      await closeApp(tester);

      // Người dùng 「xoá dữ liệu」 / box được dựng lại: mở app lần nữa.
      // Xoá cũng là IO đĩa: không `await` (xem chú thích `setStoredTab`); map trong
      // bộ nhớ mất khoá NGAY nên `storedTab()` đã trả null.
      unawaited(Hive.box<dynamic>('settings').delete(_kLandingKey));
      await tester.pump();
      // delete của Hive cũng xếp sau hàng ghi của box: đảo lượt thật/fake để
      // thao tác xoá kịp áp vào map (đo ở run 51761281541: chỉ pump() là chưa đủ).
      await settleRealIo(tester, turns: 4);
      expect(storedTab(), isNull);
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
      await closeApp(tester);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // (b) Lưu + khôi phục tab
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — lưu và khôi phục tab', () {
    testWidgets('chọn tab Đọc ⇒ lưu `read` (không phải lưu `home`)',
        (tester) async {
      // Seed tường minh điểm khởi đầu Home thay vì dựa vào `clear()` ở setUp
      // (clear của Hive xếp sau hàng ghi — xem chú thích ở setUpAll).
      await setStoredTab(tester, 'home');
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tapTab(tester, labels['read']!);
      expect(find.byType(ReadModeScreen), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'read');
      await closeApp(tester);
    });

    testWidgets('lưu `read` ⇒ shell dựng ra ở Đọc, không phải Home',
        (tester) async {
      await setStoredTab(tester, 'read');
      await pumpShell(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('lưu `listen` ⇒ mở vào tab Nghe, 5 tab giữ nguyên',
        (tester) async {
      await setStoredTab(tester, 'listen');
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
      await setStoredTab(tester, 'understand');
      await pumpShell(tester);
      expect(find.byType(UnderstandWorkspaceScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('lưu `remember` ⇒ mở tab Nhớ, không mở Home/Đọc/Hiểu',
        (tester) async {
      await setStoredTab(tester, 'remember');
      await pumpShell(tester);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(ReadModeScreen), findsNothing);
      expect(find.byType(UnderstandWorkspaceScreen), findsNothing);
      await tester.pump(const Duration(milliseconds: 80));
      final l10n = AppLocalizations.of(tester.element(find.byType(MainShell)));
      expect(tester.widget<Semantics>(primaryTab(l10n.remember)).properties.selected,
          isTrue);
      await closeApp(tester);
    });

    testWidgets('chọn Home cũng được lưu (lần sau vẫn Home)', (tester) async {
      await setStoredTab(tester, 'read');
      await pumpShell(tester);
      final labels = shellLabels(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);

      await tapTab(tester, labels['home']!);
      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'home');
      await closeApp(tester);
    });

    testWidgets('cùng State dựng lại ⇒ giữ tab đang mở, không đọc lại prefs',
        (tester) async {
      await setStoredTab(tester, 'read');
      await pumpShell(tester);
      expect(find.byType(ReadModeScreen), findsOneWidget);
      final labels = shellLabels(tester);

      // Người dùng chuyển sang Nghe TRONG phiên này.
      await tapTab(tester, labels['listen']!);
      expect(find.byType(ListenModeScreen), findsOneWidget);

      // Dựng lại cây (đổi nền/ngôn ngữ ở app thật) nhưng GIỮ State: màn Nghe
      // phải còn nguyên, không nhảy về `read` đã lưu.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
      expect(storedTab(), 'listen');
      await closeApp(tester);
    });

    testWidgets('mở nguội rồi đổi tab: giá trị cũ KHÔNG quay lại',
        (tester) async {
      await setStoredTab(tester, 'remember');
      await pumpShell(tester);
      final labels = shellLabels(tester);

      await tapTab(tester, labels['read']!);
      await tester.pump(const Duration(milliseconds: 60));
      expect(storedTab(), 'read');
      expect(storedTab(), isNot('remember'));
      await closeApp(tester);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // (c) + Ý định tường minh thắng khôi phục
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — intent thắng tab đã lưu', () {
    testWidgets(
        'cold start: lưu `listen` + share PDF ⇒ mở ĐÚNG file ở tab Đọc',
        (tester) async {
      await setStoredTab(tester, 'listen');
      // Thứ tự native: yêu cầu mở tệp đến TRƯỚC khi UI sẵn sàng.
      await shareFile(tester, 'giao_trinh.pdf', _pdfBytes('cold start'),
          mimeType: 'application/pdf');
      await pumpShell(tester);
      // Phía shell còn vài chặng IO thật (persistImportedFile/RecentFiles): đảo
      // lượt thật/fake cho tới khi route Đọc dựng xong.
      await settleRealIo(tester, turns: 20);

      // 1. ĐÚNG route: màn đọc PDF được mở. Không dựng viewer pdfrx trong
      //    widget test (engine native vắng mặt) — mốc đo là route + tham số.
      //    Kiểm tra route TRƯỚC và đóng nó: (a) route đang phủ lên shell làm
      //    các màn tab ở dưới thành offstage với finder mặc định; (b)
      //    `_openIncomingPdf` đang await future của route — không đóng thì
      //    hàng đợi của IncomingFileRouter kẹt ở trạng thái đang xả
      //    (_draining) sang các ca share phía sau (đo ở run 51769774831).
      expect(find.byType(PdfReaderScreen), findsOneWidget,
          reason: 'share PDF cold start phải mở đúng màn đọc PDF');
      final reader =
          tester.widget<PdfReaderScreen>(find.byType(PdfReaderScreen));
      final reopened = File(reader.pdfPath);
      expect(reopened.existsSync(), isTrue, reason: reader.pdfPath);
      expect(reopened.path, contains('in4up_pdfs'));
      expect(reopened.path, contains('giao_trinh.pdf'));
      expect(reopened.lengthSync(), _pdfBytes('cold start').length);

      Navigator.of(tester.element(find.byType(PdfReaderScreen))).pop();
      await tester.pump(const Duration(milliseconds: 400));

      // 2. ĐÚNG tab sau khi đóng route.
      expect(find.byType(ReadModeScreen), findsOneWidget,
          reason: 'tab phải là Đọc, không phải tab đã lưu (listen)');
      expect(find.byType(ListenModeScreen), findsNothing);

      // 3. Preference chuyển sang `read` — lần mở sau đáp ở Đọc.
      await tester.pump(const Duration(milliseconds: 40));
      expect(storedTab(), 'read');
      await closeApp(tester);
    });

    testWidgets('share tệp văn bản ⇒ tab Đọc, tệp được nạp', (tester) async {
      await setStoredTab(tester, 'listen');
      await shareFile(
        tester, 'ghi_chu.txt', utf8.encode('Dòng một\nDòng hai\n'),
        mimeType: 'text/plain');
      await pumpShell(tester);
      await settleRealIo(tester, turns: 20);

      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(find.byType(ListenModeScreen), findsNothing);
      expect(find.byType(PdfReaderScreen), findsNothing);

      // ĐÚNG nội dung: đúng tệp người dùng chia sẻ đã được nạp vào workspace
      // Đọc (không phải mở một tab trống).
      final text = Provider.of<TextProvider>(
        tester.element(find.byType(ReadModeScreen)),
        listen: false,
      );
      expect(
        text.lines.map((line) => line.content).join('\n'),
        contains('Dòng một'),
      );

      await tester.pump(const Duration(milliseconds: 40));
      expect(storedTab(), 'read');
      await closeApp(tester);
    });

    testWidgets('share âm thanh ⇒ tab Nghe dù đã lưu `read`', (tester) async {
      await setStoredTab(tester, 'read');
      await shareFile(tester, 'bai_nghe.mp3', List<int>.filled(256, 3),
          mimeType: 'audio/mpeg');
      await pumpShell(tester);
      await settleUntil(
        tester,
        () => find.byType(ListenModeScreen).evaluate().isNotEmpty,
      );

      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(find.byType(ReadModeScreen), findsNothing);
      await closeApp(tester);
    });

    testWidgets('share định dạng KHÔNG hỗ trợ ⇒ giữ tab đã lưu + báo',
        (tester) async {
      await setStoredTab(tester, 'listen');
      IncomingUnsupportedReason? reported;
      await shareFile(tester, 'cai_dat.apk', List<int>.filled(64, 0),
          mimeType: 'text/plain', // giả mạo text/plain: vẫn phải bị chặn
          onUnsupported: (reason) => reported = reason);

      // Tệp bị chặn ngay ở cổng phân loại ⇒ KHÔNG có gì chờ shell ⇒ không phải
      // intent, người dùng được báo chứ không im lặng.
      expect(reported, IncomingUnsupportedReason.blockedExecutable);

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 200));

      // Tệp độc hại không được "cướp" tab: vẫn đáp đúng tab đã lưu.
      expect(find.byType(ListenModeScreen), findsOneWidget);
      expect(storedTab(), 'listen');
      await closeApp(tester);
    });

    testWidgets('intent đến SAU khi shell dựng ⇒ thắng tab đang mở',
        (tester) async {
      await setStoredTab(tester, 'listen');
      await pumpShell(tester);
      expect(find.byType(ListenModeScreen), findsOneWidget);

      await shareFile(tester, 'sau_khi_mo.pdf', _pdfBytes('sau khi shell dựng'),
          mimeType: 'application/pdf', shellReady: true);
      await settleUntil(
        tester,
        () => find.byType(PdfReaderScreen).evaluate().isNotEmpty,
      );

      expect(find.byType(PdfReaderScreen), findsOneWidget);
      final reader =
          tester.widget<PdfReaderScreen>(find.byType(PdfReaderScreen));
      expect(File(reader.pdfPath).path, contains('sau_khi_mo.pdf'));

      // Đóng route PDF trước khi hết ca (không để viewer pdfrx sống sang ca sau).
      Navigator.of(tester.element(find.byType(PdfReaderScreen))).pop();
      await tester.pump(const Duration(milliseconds: 150));
      await closeApp(tester);
    });

    testWidgets('điều hướng shell từ màn khác thắng tab đã lưu',
        (tester) async {
      await setStoredTab(tester, 'listen');
      await pumpShell(tester);
      expect(find.byType(ListenModeScreen), findsOneWidget);

      // CABIN-SAVE-001 / YT-MEDIA-LIB-001.
      ShellNavigationRequest.openRead();
      await tester.pump(const Duration(milliseconds: 60));

      expect(find.byType(ReadModeScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 20));
      expect(storedTab(), 'read');
      await closeApp(tester);
    });

    testWidgets('cold start: `ShellNavigationRequest` đến TRƯỚC khi shell mount',
        (tester) async {
      await setStoredTab(tester, 'remember');
      // Cầu Cabin/YouTube/Mascot phát yêu cầu khi shell chưa dựng.
      ShellNavigationRequest.openRead();
      expect(ShellNavigationRequest.pending.value,
          isNotNull);

      await pumpShell(tester);
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(ReadModeScreen), findsOneWidget);
      expect(storedTab(), 'read');
      await closeApp(tester);
    });

    testWidgets('widget `in4up://nav/studio?target=read` thắng tab đã lưu',
        (tester) async {
      await setStoredTab(tester, 'listen');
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
      await closeApp(tester);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Ghi preference: nhanh, dispose
  // ───────────────────────────────────────────────────────────────────────
  group('SHELL-LANDING-001 — ghi preference an toàn', () {
    testWidgets('bấm nhanh nhiều tab ⇒ lưu giá trị MỚI NHẤT', (tester) async {
      await setStoredTab(tester, 'home');
      await pumpShell(tester);
      final labels = shellLabels(tester);

      // Ba lần chạm trong CÙNG một frame: mỗi lần một số thứ tự, chỉ lần cuối
      // được ghi; `put` không chồng nhau.
      await tester.tap(primaryTab(labels['read']!));
      await tester.tap(primaryTab(labels['listen']!));
      await tester.tap(primaryTab(labels['home']!));
      debugPrint('[rapid-poll] ngay sau tap3 storedTab=${storedTab()}'); // TEMP-DEBUG
      for (var i = 0; i < 16; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 60));
        debugPrint('[rapid-poll] turn $i storedTab=${storedTab()}'); // TEMP-DEBUG
        if (storedTab() == 'home') break;
      }

      expect(storedTab(), 'home');
      expect(find.byType(HomeScreen), findsOneWidget);

      // Ngược lại: dừng ở Nghe ⇒ `listen` thắng, không bị `home` ghi đè.
      await tester.tap(primaryTab(labels['listen']!));
      await settleUntil(tester, () => storedTab() == 'listen');
      expect(storedTab(), 'listen');
      expect(find.byType(ListenModeScreen), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('dispose ngay sau khi chạm tab ⇒ không lỗi, vẫn lưu',
        (tester) async {
      await setStoredTab(tester, 'home');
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
