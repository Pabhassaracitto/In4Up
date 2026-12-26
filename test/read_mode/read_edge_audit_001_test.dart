// READ-EDGE-AUDIT-001 (THƯ 25) — Đọc: nội dung chìm dưới thanh điều hướng.
//
// Bối cảnh: shell dùng `extendBody: glassOn` ⇒ đáy màn Đọc nằm SAU cụm đáy
// (mini player + nav + thanh điều hướng). Chrome đáy (dock/toolbar) tự chừa
// bằng `SafeArea`, nhưng khi KHÔNG có chrome nào bên dưới — mặc định ẩn
// chrome, ẩn «Công cụ», chế độ Focus / «Một dòng» — thì trước khi sửa, vùng
// nội dung chỉ có đệm 8–24 px và nằm sau thanh điều hướng.
//
// Test này (theo nghiệm thu THƯ-25):
//   1. VỊ TRÍ THẬT với system insets khác nhau (0 / 34 / 92) — đo `getRect`
//      của nút/thanh, không suy luận từ màu tự khai;
//   2. TEXT SCALING 1.0 ↔ 1.3 — không tràn exception, nút vẫn ≥ 48 dp và
//      vẫn bấm được (thao tác giữ nguyên);
//   3. Chống cộng đúp: khi chrome đáy ĐÃ có bên dưới thì KHÔNG thêm dải;
//   4. Source-scan khóa wiring trong màn Đọc (dùng chung helper SAFE-EDGE).
//
// ⚠️ PHÂN BIỆT MOCK ↔ MÁY THẬT: `MediaQuery.padding` trong các ca này MÔ
// PHỎNG đúng số liệu mà shell (`_BodyBuilder` với `extendBody`) ghi vào body
// (`max(systemInset, chiều cao cụm đáy)`). Đo trên máy Android thật (ảnh /
// logcat, mẫu thiết bị/OS/build) vẫn là phần QA của HUB — sandbox không có
// Flutter SDK nên CI là oracle.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in4up/features/translation/glossary/translation_glossary.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/models/playback_state.dart';
import 'package:in4up/models/read_chrome_layout.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/read_mode_screen.dart';
import 'package:in4up/screens/read_mode/controllers/read_mode_controller.dart';
import 'package:in4up/screens/read_mode/models/playback_recipe.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/widgets/read_focus_sentence_nav.dart';
import 'package:in4up/screens/read_mode/widgets/read_focus_view.dart';
import 'package:in4up/screens/read_mode/widgets/read_top_bar.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';
import 'package:in4up/utils/system_insets.dart';

import '../translation/support/translation_fakes.dart';

const _lines = <String>[
  'Câu tiếng Việt đầu tiên để kiểm tra vùng đọc dưới thanh điều hướng.',
  'Dòng thứ hai giữ nguyên tương phản khi chế độ tập trung được bật.',
  'Câu cuối cùng phải nằm trên cụm đáy chứ không bị chìm xuống dưới.',
];

class _Tts implements TtsService {
  // Mirror `_ControlledTts` của read_focus_playback_regression_suite: các
  // thành viên hay được gọi phải có thật — noSuchMethod chỉ là lưới an toàn.
  @override
  String? get error => null;

  @override
  Future<void> stop() async {}

  @override
  Future<void> speak(
    String text, {
    String? language,
    TtsReader? reader,
    bool matchVoiceLanguage = false,
  }) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  void configure({
    String? language,
    double? speed,
    double? pitch,
    String? voiceId,
    String? fptApiKey,
    String? zaloApiKey,
    bool? autoDetect,
    TtsPriority? priority,
  }) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Player extends ChangeNotifier implements PlayerProvider {
  @override
  PlaybackState get state => const PlaybackState();

  @override
  bool get isPlaying => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playback extends ChangeNotifier implements PlaybackController {
  @override
  final ValueNotifier<int> activeLineNotifier = ValueNotifier<int>(-1);

  @override
  final ValueNotifier<bool> isSourceNotifier = ValueNotifier<bool>(true);

  @override
  bool get isRunning => false;

  @override
  PlaybackRecipe get recipe => PlaybackRecipe.enOnly;

  // `skip` KHÔNG được khai ở đây: thật trả `Future<void>` — khai `void` là
  // override sai kiểu. Các ca này không bấm nút trong ReadFocusView nên
  // noSuchMethod không bao giờ được gọi.

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  void dispose() {
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    super.dispose();
  }
}

class _ReadCtrl extends ChangeNotifier implements ReadModeController {
  final Map<int, GlobalKey> _keys = {};

  @override
  bool get autoSyncEnabled => true;

  @override
  GlobalKey lineKey(int index) => _keys.putIfAbsent(
        index,
        () => GlobalKey(debugLabel: 'read_edge_$index'),
      );

  @override
  String get readingProgressText => '1 / 3';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bọc [child] trong MaterialApp + MediaQuery MÔ PHỎNG insets/độ phóng chữ.
///
/// `setSurfaceSize` phải chạy trước để View thật khớp [size] — nếu không,
/// `getRect` đo theo View 800×600 còn MediaQuery khai 400×800 ⇒ số sai.
Future<void> _setSurface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Widget _wrap({
  required Widget child,
  required Size size,
  double bottomInset = 0,
  double textScale = 1.0,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: EdgeInsets.only(bottom: bottomInset),
        viewPadding: EdgeInsets.only(bottom: bottomInset),
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

const _shellTestSize = Size(400, 800);
const _shellTestChromeHeight = 64.0;
const _shellTestSlotKey = Key('read-edge-shell-bottom-slot');
const _shellTestInternalChromeKey = Key('read-edge-internal-chrome');
const _shellTestInternalChromeContentKey =
    Key('read-edge-internal-chrome-content');

/// Dựng đúng hai nhánh slot của MainShell: thanh ngang ở đáy (compact) hoặc
/// không có `bottomNavigationBar` (side rail). `SafeArea` trong slot là thật;
/// MediaQuery ở builder mô phỏng inset hệ thống trước khi Flutter xử lý.
Widget _shellLike({
  required Widget body,
  required double systemInset,
  bool hasBottomNavigationBar = true,
  double textScale = 1.0,
  Size size = _shellTestSize,
}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: EdgeInsets.only(bottom: systemInset),
        viewPadding: EdgeInsets.only(bottom: systemInset),
        textScaler: TextScaler.linear(textScale),
      ),
      child: child ?? const SizedBox.shrink(),
    ),
    home: Scaffold(
      extendBody: true,
      body: SafeArea(
        top: false,
        bottom: false,
        child: body,
      ),
      bottomNavigationBar: hasBottomNavigationBar
          ? Container(
              key: _shellTestSlotKey,
              child: SafeArea(
                top: false,
                child: const SizedBox(height: _shellTestChromeHeight),
              ),
            )
          : null,
    ),
  );
}

/// Dựng ReadFocusView thật với provider — cùng dây như
/// `read_focus_playback_regression_suite` nhưng tối giản cho đo vị trí.
TextProvider _makeDocument(TranslationService service) {
  final provider = TextProvider(ttsService: _Tts())..toggleAutoSplit(false);
  // ReadBottomDock dựng TranslationToolbar. Tiêm trực tiếp vào document để
  // toolbar không fallback sang singleton thật sau khi global test service reset.
  provider.translationServiceForTest = service;
  provider.loadText(_lines.join('\n'), title: 'READ-EDGE-AUDIT-001');
  provider.setAnalyzedLines([
    for (final line in provider.lines)
      [
        for (final word in SyntaxHighlighterService.tokenizeText(line.content))
          AnalyzedWord(word: word),
      ],
  ]);
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  registerReadEdgeAudit001Tests();
}

/// Đăng ký riêng để file có thể chạy độc lập hoặc được import vào một cổng CI
/// đã có danh sách test cứng (workflow là file nam châm, không được sửa).
void registerReadEdgeAudit001Tests() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('READ-EDGE-AUDIT-001', () {
    late TranslationService translationService;
    late Directory storageDir;

    // ReadModeScreen đọc read_focus_title_position qua StorageService ngay ở
    // initState. Mở box thật trong temp dir để bốn trường hợp màn hình thật
    // không phụ thuộc Hive do một test file khác khởi tạo.
    setUpAll(() async {
      storageDir = await Directory.systemTemp.createTemp('read_edge_audit_');
      Hive.init(storageDir.path);
      await Hive.openBox('settings');
      // Không xoá/đóng Hive trong fake-async tearDownAll: box vẫn mở và
      // closing future có thể treo toàn bộ suite. Thư mục temp thuộc runner CI.
    });

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      translationService = translationTestService(
        google: RecordingTranslationEngine('google_free'),
        // Không tạo GlossaryStore/Hive ngầm trong mỗi setUp của widget test.
        glossary: const Glossary(const <GlossaryEntry>[]),
      );
      TranslationService.debugSetInstance(translationService);
    });

    tearDown(() {
      TranslationService.debugSetInstance(null);
      translationService.dispose();
    });

  group('READ-EDGE-AUDIT-001 — vị trí thật theo system inset (mô phỏng shell)',
      () {
    const size = Size(400, 800);

    Future<void> pumpNav(
      WidgetTester tester, {
      required double bottomInset,
      double textScale = 1.0,
    }) async {
      await _setSurface(tester, size);
      var taps = 0;
      await tester.pumpWidget(_wrap(
        size: size,
        bottomInset: bottomInset,
        textScale: textScale,
        child: Scaffold(
          body: Column(
            children: [
              const Expanded(
                child: SizedBox.expand(
                  child: Text('vùng đọc'),
                ),
              ),
              // ĐÚNG cách màn Đọc bọc khối Focus khi chrome đáy đang ẩn.
              BottomSafeArea(
                child: ReadFocusSentenceNav(
                  index: 0,
                  lineCount: 3,
                  onPrevious: () {},
                  onNext: () => taps++,
                ),
              ),
            ],
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull,
          reason: 'không được tràn layout khi phóng chữ hệ thống');
      // Nút vẫn bấm được (thao tác giữ nguyên sau khi chừa inset).
      await tester.tap(find.byKey(ReadFocusSentenceNav.nextKey));
      expect(taps, 1);
    }

    Future<Rect> navRect(WidgetTester tester) async {
      final rect =
          tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      expect(rect.height, greaterThanOrEqualTo(48),
          reason: 'vùng chạm nút chuyển câu phải ≥ 48 dp');
      return rect;
    }

    testWidgets('inset 92 (mô phỏng cụm đáy + nav bar): nút nằm TRÊN dải',
        (tester) async {
      await pumpNav(tester, bottomInset: 92);
      final rect = await navRect(tester);
      expect(rect.bottom, lessThanOrEqualTo(800 - 92 + 0.5),
          reason: 'nút «Câu sau» không được nằm sau thanh điều hướng');
      expect(rect.bottom, greaterThan(800 - 92 - 60),
          reason: 'chừa đúng MỘT lần — không tạo khoảng trống vô lý');
    });

    testWidgets('inset 34 (gesture bar): nút nằm TRÊN dải', (tester) async {
      await pumpNav(tester, bottomInset: 34);
      final rect = await navRect(tester);
      expect(rect.bottom, lessThanOrEqualTo(800 - 34 + 0.5));
    });

    testWidgets('inset 48 (3 nút điều hướng): nút nằm TRÊN dải', (tester) async {
      await pumpNav(tester, bottomInset: 48);
      final rect = await navRect(tester);
      expect(rect.bottom, lessThanOrEqualTo(800 - 48 + 0.5),
          reason: 'ba nút điều hướng cao 48 dp không được che nút chuyển câu');
      expect(rect.height, greaterThanOrEqualTo(48));
    });

    testWidgets('inset 0 (máy không có thanh điều hướng): không thêm dải',
        (tester) async {
      await pumpNav(tester, bottomInset: 0);
      final rect = await navRect(tester);
      expect(rect.bottom, greaterThan(800 - 60),
          reason: 'không có inset ⇒ nút vẫn ở đáy, không hở khoảng trống');
      expect(rect.bottom, lessThanOrEqualTo(800.5));
    });

    testWidgets('phóng chữ 1.3: không tràn, nút vẫn đủ 48 dp và bấm được',
        (tester) async {
      await pumpNav(tester, bottomInset: 92, textScale: 1.3);
      final rect = await navRect(tester);
      expect(rect.bottom, lessThanOrEqualTo(800 - 92 + 0.5));
      expect(tester.takeException(), isNull);
    });
  });

  group('READ-EDGE-AUDIT-001 — ReadFocusTitleBar (vị trí «Dưới»)', () {
    const size = Size(400, 800);

    Future<void> pumpTitle(
      WidgetTester tester, {
      required bool applyBottomInset,
      required double bottomInset,
    }) async {
      await _setSurface(tester, size);
      final tp = TextProvider(ttsService: _Tts());
      final ctrl = _ReadCtrl();
      addTearDown(tp.dispose);
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(_wrap(
        size: size,
        bottomInset: bottomInset,
        child: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox.expand()),
              ReadFocusTitleBar(
                tp: tp,
                controller: ctrl,
                applyBottomInset: applyBottomInset,
              ),
            ],
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    // Đo ICON (nội dung tương tác), không đo cả Container — dải chừa nằm
    // TRONG container màu nên đáy container luôn = 800.
    testWidgets('applyBottomInset=true: nội dung kết thúc TRÊN dải 92',
        (tester) async {
      await pumpTitle(tester, applyBottomInset: true, bottomInset: 92);
      final rect = tester.getRect(find.byIcon(Icons.article_outlined));
      expect(rect.bottom, lessThanOrEqualTo(800 - 92 + 0.5),
          reason: 'thanh tiêu đề «Dưới» không được nằm sau thanh điều hướng');
    });

    testWidgets('applyBottomInset=false (vị trí «Trên»): KHÔNG thêm dải',
        (tester) async {
      await pumpTitle(tester, applyBottomInset: false, bottomInset: 92);
      final rect = tester.getRect(find.byIcon(Icons.article_outlined));
      expect(rect.bottom, greaterThan(800 - 92),
          reason: 'chỉ chừa khi ở vị trí đáy — tránh cộng đúp với chrome khác');
    });
  });

  group('READ-EDGE-AUDIT-001 — ReadFocusView thật (nút cuối + cờ)', () {
    const size = Size(400, 800);

    Future<Rect> pumpFocus(
      WidgetTester tester, {
      required bool bottomChromePresent,
      required double bottomInset,
    }) async {
      await _setSurface(tester, size);
      final text = _makeDocument(translationService);
      final playback = _Playback();
      final readCtrl = _ReadCtrl();
      final player = _Player();
      addTearDown(() {
        readCtrl.dispose();
        playback.dispose();
        player.dispose();
        text.dispose();
      });
      text.setCurrentLine(0);

      await tester.pumpWidget(_wrap(
        size: size,
        bottomInset: bottomInset,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: text),
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<PlaybackController>.value(
              value: playback,
            ),
            ChangeNotifierProvider<ReadModeController>.value(
              value: readCtrl,
            ),
          ],
          child: Scaffold(
            body: ReadFocusView(
              bottomChromePresent: bottomChromePresent,
            ),
          ),
        ),
      ));
      await tester.pump();
      // Đủ frame cho ensureVisible (220 ms) của _scheduleCenter chạy xong.
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull,
          reason: 'dựng ReadFocusView thật không được ném (mô phỏng inset 92)');
      return tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
    }

    testWidgets('chrome ẩn (bottomChromePresent=false): nút TRÊN dải 92',
        (tester) async {
      final rect = await pumpFocus(
        tester,
        bottomChromePresent: false,
        bottomInset: 92,
      );
      expect(rect.bottom, lessThanOrEqualTo(800 - 92 + 0.5),
          reason: 'đúng lỗi THƯ-25: nút chuyển câu phải nằm trên nav bar');
      expect(rect.height, greaterThanOrEqualTo(48));
    });

    testWidgets('chrome có bên dưới (true): KHÔNG thêm dải (chống cộng đúp)',
        (tester) async {
      final rect = await pumpFocus(
        tester,
        bottomChromePresent: true,
        bottomInset: 92,
      );
      expect(rect.bottom, greaterThan(800 - 92),
          reason: 'chrome đã chừa rồi — chừa lần nữa là hở khoảng trống');
      expect(rect.bottom, greaterThanOrEqualTo(800 - 16));
    });
  });

  group('READ-EDGE-AUDIT-001 — Scaffold thật và padding runtime', () {
    Future<void> pumpFocusShell(
      WidgetTester tester, {
      required bool bottomChromePresent,
      required double systemInset,
      bool hasBottomNavigationBar = true,
      bool withInternalChrome = false,
      double textScale = 1.0,
    }) async {
      await _setSurface(tester, _shellTestSize);
      final text = _makeDocument(translationService);
      final playback = _Playback();
      final readCtrl = _ReadCtrl();
      final player = _Player();
      addTearDown(() {
        readCtrl.dispose();
        playback.dispose();
        player.dispose();
        text.dispose();
      });
      text.setCurrentLine(0);

      Widget withProviders(Widget child) => MultiProvider(
            providers: [
              ChangeNotifierProvider<TextProvider>.value(value: text),
              ChangeNotifierProvider<PlayerProvider>.value(value: player),
              ChangeNotifierProvider<PlaybackController>.value(value: playback),
              ChangeNotifierProvider<ReadModeController>.value(value: readCtrl),
            ],
            child: child,
          );
      final focus = ReadFocusView(
        bottomChromePresent: bottomChromePresent,
      );
      final body = withInternalChrome
          ? withProviders(Column(
              children: [
                Expanded(child: focus),
                Container(
                  key: _shellTestInternalChromeKey,
                  child: SafeArea(
                    top: false,
                    child: const SizedBox(
                      key: _shellTestInternalChromeContentKey,
                      height: _shellTestChromeHeight,
                    ),
                  ),
                ),
              ],
            ))
          : withProviders(focus);

      await tester.pumpWidget(_shellLike(
        body: body,
        systemInset: systemInset,
        hasBottomNavigationBar: hasBottomNavigationBar,
        textScale: textScale,
      ));
      await tester.pump();
      // Cho ensureVisible/220 ms của ReadFocusView chạy xong.
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull,
          reason: 'Scaffold thật + ReadFocusView không được tràn layout');
    }

    testWidgets('bottom slot: body đọc đúng chiều cao cụm đo được (3 nút 48)',
        (tester) async {
      await _setSurface(tester, _shellTestSize);
      late double bodyPadding;
      await tester.pumpWidget(_shellLike(
        systemInset: 48,
        body: Builder(
          builder: (context) {
            bodyPadding = MediaQuery.paddingOf(context).bottom;
            return const SizedBox.expand();
          },
        ),
      ));
      await tester.pump();
      final slot = tester.getRect(find.byKey(_shellTestSlotKey));
      expect(slot.height, 112, reason: '64 dp chrome + 48 dp ba nút');
      expect(bodyPadding, slot.height,
          reason: 'Flutter thay padding đáy của body bằng bottomWidgetsHeight');
    });

    testWidgets('side rail không có bottom slot: body giữ inset hệ thống 34',
        (tester) async {
      await _setSurface(tester, _shellTestSize);
      late double bodyPadding;
      await tester.pumpWidget(_shellLike(
        systemInset: 34,
        hasBottomNavigationBar: false,
        body: Builder(
          builder: (context) {
            bodyPadding = MediaQuery.paddingOf(context).bottom;
            return const SizedBox.expand();
          },
        ),
      ));
      await tester.pump();
      expect(find.byKey(_shellTestSlotKey), findsNothing);
      expect(bodyPadding, 34);
    });

    testWidgets('chrome ẩn + 3 nút 48: nút Focus nằm ngay trên cụm shell',
        (tester) async {
      await pumpFocusShell(
        tester,
        bottomChromePresent: false,
        systemInset: 48,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final slot = tester.getRect(find.byKey(_shellTestSlotKey));
      expect(nav.height, greaterThanOrEqualTo(48));
      expect(nav.bottom, lessThanOrEqualTo(slot.top + 0.5));
      expect(slot.top - nav.bottom, closeTo(8, 0.6),
          reason: 'chỉ còn padding 8 của hàng nút, không cộng đúp inset');
    });

    testWidgets('chrome ẩn + gesture: nút Focus nằm ngay trên cụm shell',
        (tester) async {
      await pumpFocusShell(
        tester,
        bottomChromePresent: false,
        systemInset: 34,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final slot = tester.getRect(find.byKey(_shellTestSlotKey));
      expect(nav.bottom, lessThanOrEqualTo(slot.top + 0.5));
      expect(slot.top - nav.bottom, closeTo(8, 0.6));
    });

    testWidgets('side rail + chrome ẩn: inset 34 chỉ bị chừa một lần',
        (tester) async {
      await pumpFocusShell(
        tester,
        bottomChromePresent: false,
        systemInset: 34,
        hasBottomNavigationBar: false,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final screen = tester.getRect(find.byType(Scaffold));
      expect(nav.bottom, lessThanOrEqualTo(screen.bottom - 34 + 0.5));
      expect(screen.bottom - nav.bottom, closeTo(42, 0.6),
          reason: '34 dp system inset + 8 dp padding hàng nút');
    });

    testWidgets('chrome hiện: không thêm BottomSafeArea thứ hai trong Focus',
        (tester) async {
      await pumpFocusShell(
        tester,
        bottomChromePresent: true,
        systemInset: 48,
        withInternalChrome: true,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final chrome = tester.getRect(find.byKey(_shellTestInternalChromeKey));
      final chromeContent = tester.getRect(
        find.byKey(_shellTestInternalChromeContentKey),
      );
      final shellSlot = tester.getRect(find.byKey(_shellTestSlotKey));
      expect(nav.bottom, lessThanOrEqualTo(chrome.top + 0.5));
      expect(chrome.top - nav.bottom, closeTo(8, 0.6),
          reason: 'chrome đã chừa; Focus không được cộng thêm 112 dp');
      expect(chromeContent.bottom, closeTo(shellSlot.top, 0.6),
          reason: 'chrome nội bộ nằm đúng trên cụm shell, không chồng');
    });

    testWidgets('3 nút 48 + text scale 1.3: không overflow, vẫn bấm được',
        (tester) async {
      await pumpFocusShell(
        tester,
        bottomChromePresent: false,
        systemInset: 48,
        textScale: 1.3,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final slot = tester.getRect(find.byKey(_shellTestSlotKey));
      expect(nav.height, greaterThanOrEqualTo(48));
      expect(nav.bottom, lessThanOrEqualTo(slot.top + 0.5));
      await tester.tap(find.byKey(ReadFocusSentenceNav.nextKey));
      expect(tester.takeException(), isNull);
    });
  });

  group('READ-EDGE-AUDIT-001 — ReadModeScreen runtime', () {
    Future<void> pumpReadScreen(
      WidgetTester tester, {
      required ReadChromeLayout layout,
      double systemInset = 48,
      bool focus = false,
      bool singleLine = false,
      double textScale = 1.0,
      Size size = _shellTestSize,
    }) async {
      await _setSurface(tester, size);
      final text = _makeDocument(translationService);
      final playback = _Playback();
      final player = _Player();
      addTearDown(() {
        playback.dispose();
        player.dispose();
        text.dispose();
      });

      await tester.pumpWidget(_shellLike(
        systemInset: systemInset,
        size: size,
        textScale: textScale,
        body: MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: text),
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<PlaybackController>.value(value: playback),
          ],
          child: ReadModeScreen(
            chromeLayout: layout,
            showTopBar: false,
            showSourcePicker: false,
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull,
          reason: 'ReadModeScreen thật phải dựng được trong shell harness');

      if (focus || singleLine) {
        final dock = find.byKey(const Key('read-bottom-dock'));
        expect(dock, findsOneWidget,
            reason: 'cần dock đang hiện để lấy controller thật của màn');
        final controller = tester.element(dock).read<ReadModeController>();
        if (focus) controller.setFocusMode(true);
        if (singleLine) controller.setSingleLineMode(true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull,
            reason: 'Focus/Một dòng thật không được tràn layout');
      }
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    Finder readList() => find.descendant(
          of: find.byType(ReadModeScreen),
          matching: find.byType(ListView),
        );

    testWidgets('chrome ẩn: danh sách cộng đúng 48 dp một lần', (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults.copyWith(
          toolsState: ReadChromeGroupState.hidden,
        ),
        systemInset: 48,
      );
      final list = tester.widget<ListView>(readList());
      final padding = list.padding as EdgeInsets;
      final dockHidden = find.byKey(const Key('read-bottom-dock')).evaluate().isEmpty;
      await unmount(tester);
      expect(dockHidden, isTrue);
      expect(padding.bottom, 16 + 112,
          reason: '64 dp cụm shell + 48 dp ba nút + 16 dp đệm đọc');
    });

    testWidgets('chrome hiện: danh sách giữ 16 dp, không cộng đúp', (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults,
        systemInset: 48,
      );
      final list = tester.widget<ListView>(readList());
      final padding = list.padding as EdgeInsets;
      final dockVisible = find.byKey(const Key('read-bottom-dock')).evaluate().isNotEmpty;
      await unmount(tester);
      expect(dockVisible, isTrue);
      expect(padding.bottom, 16,
          reason: 'dock đã SafeArea; danh sách không được cộng inset lần hai');
    });

    testWidgets('dock hiện + text scale 1.3: không overflow', (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults,
        systemInset: 48,
        textScale: 1.3,
      );
      final dock = tester.getRect(find.byKey(const Key('read-bottom-dock')));
      final screen = tester.getRect(find.byType(Scaffold));
      await unmount(tester);
      expect(dock.left, greaterThanOrEqualTo(screen.left));
      expect(dock.right, lessThanOrEqualTo(screen.right + 0.5));
    });

    testWidgets('dock hiện ở 320dp + text scale 1.3: không overflow',
        (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults,
        systemInset: 48,
        textScale: 1.3,
        size: const Size(320, 800),
      );
      final dock = tester.getRect(find.byKey(const Key('read-bottom-dock')));
      final screen = tester.getRect(find.byType(Scaffold));
      await unmount(tester);
      expect(dock.left, greaterThanOrEqualTo(screen.left));
      expect(dock.right, lessThanOrEqualTo(screen.right + 0.5));
    });

    testWidgets('Một dòng + chrome hiện: nút nằm trên dock, không cộng đúp',
        (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults,
        systemInset: 48,
        singleLine: true,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final dock = tester.getRect(find.byKey(const Key('read-bottom-dock')));
      await unmount(tester);
      expect(nav.bottom, lessThanOrEqualTo(dock.top + 0.5));
      expect(dock.top - nav.bottom, closeTo(8, 0.6));
    });

    testWidgets('Focus + Một dòng + chrome ẩn: nút nằm trên cụm shell',
        (tester) async {
      await pumpReadScreen(
        tester,
        layout: ReadChromeLayout.defaults,
        systemInset: 48,
        focus: true,
        singleLine: true,
      );
      final nav = tester.getRect(find.byKey(ReadFocusSentenceNav.nextKey));
      final slot = tester.getRect(find.byKey(_shellTestSlotKey));
      final focusVisible = find.byType(ReadFocusView).evaluate().isNotEmpty;
      await unmount(tester);
      expect(focusVisible, isTrue);
      expect(nav.height, greaterThanOrEqualTo(48));
      expect(nav.bottom, lessThanOrEqualTo(slot.top + 0.5));
      expect(slot.top - nav.bottom, closeTo(8, 0.6));
    });
  });

  group('READ-EDGE-AUDIT-001 — source-scan (khóa wiring, chống lùi)', () {
    String code(String path) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: 'Thiếu file: $path');
      return file.readAsStringSync();
    }

    test('màn Đọc: cờ bottomChromePresent + cộng inset cho vùng nội dung', () {
      final screen = code('lib/screens/read_mode/read_mode_screen.dart');
      expect(screen.contains('final bottomChromePresent'), isTrue,
          reason: 'phải tính chrome đáy trước khi dựng vùng nội dung');
      expect(
        screen.contains(
            'bottomInsetExtra(context, const EdgeInsets.all(16))'),
        isTrue,
        reason: 'danh sách dòng phải cộng inset đáy khi chrome ẩn',
      );
      expect(screen.contains('? const EdgeInsets.all(16)'), isTrue,
          reason: 'giữ nguyên 16 px khi chrome bên dưới đã chừa');
      expect(screen.contains('applyBottomInset: true'), isTrue,
          reason: 'thanh tiêu đề vị trí «Dưới» phải tự chừa');
      expect(
        screen.contains('bottomChromePresent: bottomChromePresent'),
        isTrue,
        reason: 'split view / panel từ đã lưu phải nhận cùng cờ',
      );
    });

    test('khối Focus: BottomSafeArea nằm TRONG nền đọc', () {
      final view = code('lib/screens/read_mode/widgets/read_focus_view.dart');
      expect(view.contains('BottomSafeArea'), isTrue);
      expect(view.contains('widget.bottomChromePresent'), isTrue);
      expect(view.contains('BottomSafeArea(child: column)'), isTrue,
          reason: 'chừa phải nằm trong ColoredBox, không bọc ngoài (lộ màu)');
    });

    test('ReadFocusTitleBar: chừa nằm trong Container màu', () {
      final topBar = code('lib/screens/read_mode/widgets/read_top_bar.dart');
      expect(
        topBar.contains('applyBottomInset ? BottomSafeArea(child: row) : row'),
        isTrue,
      );
      expect(topBar.contains('this.applyBottomInset = false'), isTrue,
          reason: 'mặc định KHÔNG chừa — chỉ chừa ở vị trí đáy');
    });

    test('dùng helper SAFE-EDGE, không tự cộng padding thô', () {
      final screen = code('lib/screens/read_mode/read_mode_screen.dart');
      expect(screen.contains('bottomInsetExtra(context,'), isTrue);
      expect(RegExp(r'padding:\s*EdgeInsets\.all\(\s*16\s*\+\s*')
          .hasMatch(screen),
          isFalse,
          reason: 'không tự cộng tay — một nguồn sự thật là system_insets');
    });
  });
  });
}
