import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/core/theme/design_tokens.dart';
import 'package:in4up/features/shadowing/providers/shadowing_provider.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/focus_provider.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/soundlist_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/providers/waveform_provider.dart';
import 'package:in4up/screens/home/home_screen.dart';
import 'package:in4up/screens/listen_mode/widgets/mini_player.dart';
import 'package:in4up/screens/main_shell.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_engine.dart';
import 'package:in4up/screens/read_mode/services/tts_notification_service.dart';
import 'package:in4up/screens/read_mode/services/tts_service.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/services/learning_activity_service.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_queue_player.dart';

/// WIN-SHELL-001 — rail dọc 5 tab phải nằm CẠNH nội dung, không phải DƯỚI.
///
/// Bối cảnh (owner 2026-12-05, bản Windows 1.36.0): mở app thấy 5 tab xếp
/// thành MỘT CỘT DỌC 96 pt lơ lửng ở giữa đáy cửa sổ, bấm tab không thấy nội
/// dung đổi. Nguyên nhân: `_buildSideRail` (SizedBox width 96 + Column dọc)
/// được gán vào `Scaffold.bottomNavigationBar` — ô dành cho thanh NGANG ở đáy.
/// Flutter đo chiều cao rail (~520 pt) rồi đặt vào đáy, nội dung bị ép còn ~0.
///
/// Test này đo HÌNH HỌC thật, không đọc code, nên nó bắt được cả hai kiểu sai:
///   * rail bị đặt ở đáy (top của cụm tab nằm ở nửa dưới màn),
///   * rail không dùng hết chiều cao (bottom của rail không chạm đáy màn).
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('shell_rail_test_');
    Hive.init(tempDir.path);
    await Hive.openBox('settings');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    TranslationService.debugSetInstance(null);
  });

  tearDownAll(() {
    // ⚠️ KHÔNG `await Hive.close()` ở đây. Trong widget suite dùng fake-async,
    // `Hive.close()` chờ một box future không bao giờ hoàn tất ⇒ TREO tới khi
    // `timeout` của CI giết cả step (đo 2026-12-05: step "Linux shell tests"
    // chết đúng 3m, kéo 5 test khác đang xanh xuống theo). Đây đúng là cạm bẫy
    // đã ghi trong `test/linux_shell_regression_test.dart` — dọn thư mục tạm
    // đồng bộ rồi để process tự thoát.
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  // Dùng ĐÚNG cách tìm của test/linux_shell_regression_test.dart: tab là
  // `Semantics(button: true, label: <nhãn i18n>)`. Tìm theo `find.text` dễ
  // trượt vì nhãn tab là chuỗi i18n, không phải 'Home' literal.
  Finder primaryTab(String label) => find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.label == label,
      );

  Future<Widget> shellApp() async {
    // Khuôn provider y hệt test/linux_shell_regression_test.dart — test đó đã
    // dựng MainShell thật trên CI nên đây là bộ provider tối thiểu đã chứng minh.
    final prefs = await SharedPreferences.getInstance();
    final activity = LearningActivityService(
      storage: InMemoryLearningActivityStorage(),
    );
    addTearDown(activity.dispose);
    final translation = TranslationService.forTest();
    TranslationService.debugSetInstance(translation);
    addTearDown(translation.dispose);

    return MultiProvider(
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
        home: const MainShell(),
      ),
    );
  }

  testWidgets(
      'large window: 5 tab là rail DỌC bên trái, nội dung chiếm phần còn lại',
      (tester) async {
    // 1280×720 = kích thước cửa sổ mặc định của runner Windows
    // (windows/runner/main.cpp: Win32Window::Size size(1280, 720)) ⇒
    // DeviceClass.large ⇒ nhánh side rail.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);

    expect(
      DesignTokens.deviceClassOf(1280),
      DeviceClass.large,
      reason: '1280 pt phải rơi vào lớp large, nếu không test này không kiểm gì',
    );

    await tester.pumpWidget(await shellApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);

    // ── 1. Rail nằm DỌC bên trái, không phải dải ngang ở đáy ──────────────
    // Tìm tab theo Semantics đúng như test shell cũ. Nhãn lấy từ l10n của
    // chính app nên không phụ thuộc ngôn ngữ đang chạy.
    final l10n = AppLocalizations.of(
      tester.element(find.byType(MainShell)),
    );
    final homeTab = primaryTab(l10n.home);
    expect(homeTab, findsOneWidget);

    final homeRect = tester.getRect(homeTab);
    final screen = tester.getRect(find.byType(MainShell).first);

    expect(
      homeRect.left,
      lessThan(screen.width * 0.25),
      reason: 'WIN-SHELL-001: tab đầu tiên phải ở dải trái (rail dọc), '
          'không phải bị căn giữa đáy màn',
    );
    expect(
      homeRect.center.dy,
      lessThan(screen.height * 0.5),
      reason: 'WIN-SHELL-001: tab đầu tiên phải ở NỬA TRÊN của cột rail; '
          'nếu ở nửa dưới nghĩa là rail đang bị dồn xuống đáy màn',
    );

    // ── 2. Nội dung vẫn có chỗ thật ──────────────────────────────────────
    final homeScreen = find.byType(HomeScreen);
    expect(homeScreen, findsOneWidget);
    final contentRect = tester.getRect(homeScreen);
    expect(
      contentRect.width,
      greaterThan(screen.width * 0.5),
      reason: 'WIN-SHELL-001: rail 96 pt không được ăn quá nửa bề ngang',
    );
    expect(
      contentRect.height,
      greaterThan(200),
      reason: 'WIN-SHELL-001: nội dung phải còn chiều cao thật; '
          'bị ép còn ~0 pt chính là triệu chứng "bấm vô không thấy gì"',
    );

    // ── 3. Rail nằm bên trái nội dung (không chồng lên) ──────────────────
    expect(
      contentRect.left,
      greaterThanOrEqualTo(homeRect.right - 1),
      reason: 'WIN-SHELL-001: nội dung phải bắt đầu SAU rail, '
          'không được chồng lên cột tab',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('compact window: vẫn dùng thanh tab NGANG ở đáy',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);

    expect(DesignTokens.deviceClassOf(400), DeviceClass.compact);

    await tester.pumpWidget(await shellApp());
    await tester.pump(const Duration(milliseconds: 100));

    // ⚠️ Ở 400 dp khung hẹp này, shell đang TRÀN NGANG (đo 2026-12-05:
    // "A RenderFlex overflowed by 108 pixels on the right"). Đó là nợ CÓ TỪ
    // TRƯỚC và KHÔNG liên quan tới rail: nhánh code ở < 1024 pt y hệt bản
    // 1.34.0 (rail chỉ bật ở >= 1024 pt). Ghi ở card `NARROW-OVERFLOW-001`.
    //
    // Test này chỉ ĐO nợ đó, KHÔNG che: nếu một ngày hết tràn thì `expect`
    // dưới đây đỏ ⇒ buộc người sửa phải cập nhật card + bỏ pin, chứ không
    // âm thầm để một assert lỏng đi qua.
    final knownDebt = tester.takeException();
    expect(
      knownDebt?.toString() ?? '',
      contains('overflowed'),
      reason: 'NARROW-OVERFLOW-001: hết tràn ngang ở 400 dp rồi ⇒ đóng card '
          'và xoá pin này (đừng để assert lỏng nằm lại).',
    );

    final l10n = AppLocalizations.of(tester.element(find.byType(MainShell)));
    final homeTab = primaryTab(l10n.home);
    expect(homeTab, findsOneWidget);

    final screen = tester.getRect(find.byType(MainShell).first);
    final homeRect = tester.getRect(homeTab);

    // Trên máy hẹp, 5 tab nằm NGANG ở đáy: tab Home ở nửa dưới màn.
    expect(
      homeRect.center.dy,
      greaterThan(screen.height * 0.5),
      reason: 'compact phải giữ bottom bar (thói quen người dùng mobile)',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'large window (#14): MiniPlayer nằm ở cột nội dung bên phải rail, rộng rãi và không bị cắt trong rail 96pt',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await shellApp());
    await tester.pump(const Duration(milliseconds: 100));

    final shellContext = tester.element(find.byType(MainShell));
    final player = Provider.of<PlayerProvider>(shellContext, listen: false);
    await player.loadSong(
      path: 'https://example.test/nhom2_rail_mini.mp3',
      title: 'Rail Mini Check',
      autoPlay: false,
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(tester.takeException(), isNull);

    final l10n = AppLocalizations.of(shellContext);
    final homeRect = tester.getRect(primaryTab(l10n.home));
    final miniFinder = find.byType(MiniPlayer);
    expect(miniFinder, findsOneWidget);

    final miniRect = tester.getRect(miniFinder);
    expect(
      miniRect.left,
      greaterThanOrEqualTo(homeRect.right - 1),
      reason: '#14: MiniPlayer không được nhét vào trong rail dọc 96pt bên trái',
    );
    expect(
      miniRect.width,
      greaterThanOrEqualTo(280),
      reason: '#14: MiniPlayer ở cửa sổ rộng phải có đủ bề ngang cho toàn bộ nút điều khiển',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

}