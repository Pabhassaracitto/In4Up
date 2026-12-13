// test/system/bottom_nav_inset_test.dart
//
// SAFE-INSET-001 — chống "thanh nội dung / bottom bar chìm dưới thanh điều
// hướng hệ thống" (Android gesture bar / 3-button nav, iOS home indicator).
//
// Bối cảnh: `targetSdk = 35` (android/app/build.gradle.kts) ⇒ Android 15 ép
// edge-to-edge, cửa sổ app vẽ TRÀN xuống dưới thanh điều hướng. Flutter tự chừa
// cho `Scaffold.bottomNavigationBar`, nhưng **KHÔNG** tự chừa cho thanh neo đáy
// tự dựng trong `Stack`/`Positioned`.
//
// Test này gồm 3 lớp:
//   1. Đơn vị: `systemBottomInset` / `bottomInsetOffset` / `bottomInsetExtra`.
//   2. Widget: `BottomSafeArea` chừa đúng inset, tôn trọng `minimum`, và trả về
//      nguyên vẹn widget con khi inset = 0 (không thêm layout layer).
//   3. Quét nguồn (source-scan): những surface đã biết là route toàn màn hình
//      PHẢI dùng helper — nếu ai đó xoá, test đỏ ngay.

import 'dart:io';
import 'dart:math' as math;
// `DisplayFeature` là kiểu của `dart:ui`, KHÔNG được `package:flutter/material.dart`
// xuất lại ⇒ phải import tường minh, chỉ lấy đúng 3 tên (tránh đụng `Rect`/`Size`).
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

// Nhóm bắt payload cần `debugDefaultTargetPlatformOverride`/`TargetPlatform`:
// trên Linux CI `defaultTargetPlatform` = `linux` nên helper `return` sớm. Import
// tường minh thay vì dựa vào re-export của `material.dart`.
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/utils/system_insets.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/features/pdf_reader/services/pdf_reader_theme.dart';
import 'package:in4up/utils/surface_brightness.dart';
import 'package:in4up/utils/system_bars.dart';

/// Bọc [child] trong MediaQuery có inset đáy [bottom] (giả lập thanh điều hướng).
Widget _withBottomInset(double bottom, Widget child) {
  return MediaQuery(
    data: MediaQueryData(padding: EdgeInsets.only(bottom: bottom)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: child,
    ),
  );
}

/// Đọc file và cắt hết comment dạng `//` để chỉ quét CODE THẬT — nếu không,
/// chính comment giải thích cũng làm test "pass" giả tạo. Dùng chung cho mọi
/// group (khai báo ở cấp cao nhất để không phải khai lại trong từng group).
String codeOnly(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'Thiếu file: $path');
  return file
      .readAsLinesSync()
      .map((line) {
        final index = line.indexOf('//');
        return index >= 0 ? line.substring(0, index) : line;
      })
      .join('\n');
}

void main() {
  group('SAFE-INSET-001 — đơn vị', () {
    testWidgets('systemBottomInset đọc đúng padding hệ thống',
        (tester) async {
      late double inside34;
      late double inside0;
      await tester.pumpWidget(_withBottomInset(
        34,
        Builder(builder: (context) {
          inside34 = systemBottomInset(context);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpWidget(_withBottomInset(
        0,
        Builder(builder: (context) {
          inside0 = systemBottomInset(context);
          return const SizedBox.shrink();
        }),
      ));
      expect(inside34, 34);
      expect(inside0, 0);
    });

    testWidgets('bottomInsetOffset = base + inset, clamp >= 0', (tester) async {
      late double noInset;
      late double withInset;
      late double negative;
      await tester.pumpWidget(_withBottomInset(
        0,
        Builder(builder: (context) {
          noInset = bottomInsetOffset(context, 16);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpWidget(_withBottomInset(
        34,
        Builder(builder: (context) {
          withInset = bottomInsetOffset(context, 16);
          negative = bottomInsetOffset(context, -100);
          return const SizedBox.shrink();
        }),
      ));
      expect(noInset, 16, reason: 'không có thanh điều hướng ⇒ giữ nguyên');
      expect(withInset, 50, reason: '16 + 34');
      expect(negative, 0, reason: 'clamp: base âm không được ra số âm');
    });

    testWidgets('bottomInsetExtra chỉ cộng cạnh đáy', (tester) async {
      late EdgeInsets result;
      await tester.pumpWidget(_withBottomInset(
        34,
        Builder(builder: (context) {
          result = bottomInsetExtra(context, const EdgeInsets.all(8));
          return const SizedBox.shrink();
        }),
      ));
      expect(result.left, 8);
      expect(result.top, 8);
      expect(result.right, 8);
      expect(result.bottom, 42, reason: '8 + 34');
    });
  });

  group('SAFE-INSET-001 — BottomSafeArea', () {
    testWidgets('chừa đúng inset hệ thống', (tester) async {
      await tester.pumpWidget(_withBottomInset(
        34,
        const BottomSafeArea(child: SizedBox(height: 50, width: 10)),
      ));
      final padding = tester.widget<Padding>(find.byType(Padding).first);
      expect((padding.padding as EdgeInsets).bottom, 34);
    });

    testWidgets('tôn trọng minimum khi inset nhỏ hơn', (tester) async {
      await tester.pumpWidget(_withBottomInset(
        4,
        const BottomSafeArea(minimum: 12, child: SizedBox(height: 50)),
      ));
      final padding = tester.widget<Padding>(find.byType(Padding).first);
      expect((padding.padding as EdgeInsets).bottom, 12);
    });

    testWidgets('inset = 0 và minimum = 0 ⇒ KHÔNG tạo Padding', (tester) async {
      await tester.pumpWidget(_withBottomInset(
        0,
        const BottomSafeArea(child: SizedBox(height: 40, key: Key('kid'))),
      ));
      expect(find.byType(Padding), findsNothing,
          reason: 'máy không có thanh điều hướng ⇒ chi phí layout phải = 0');
      expect(find.byKey(const Key('kid')), findsOneWidget);
    });
  });

  group('SAFE-INSET-001 — quét nguồn (surface route toàn màn hình)', () {
    test('PDF reader: thanh TTS neo đáy phải nằm trong BottomSafeArea', () {
      final code = codeOnly('lib/features/pdf_reader/pdf_reader_screen.dart');
      expect(code.contains('BottomSafeArea'), isTrue,
          reason: 'PDF reader là route toàn màn hình — thanh TTS neo '
              '`Positioned(bottom: 0)` sẽ chìm dưới thanh điều hướng nếu '
              'không bọc BottomSafeArea');
    });

    test('PDF reader: chú giải + padding Text Mode phải cộng inset', () {
      final code = codeOnly('lib/features/pdf_reader/pdf_reader_screen.dart');
      final rawBottomLiterals = RegExp(r'bottom:\s*(88|84)\s*,')
          .allMatches(code)
          .map((m) => m.group(0))
          .toList();
      expect(rawBottomLiterals, isEmpty,
          reason: 'Còn neo đáy bằng số cứng (${rawBottomLiterals.join(", ")}) '
              '⇒ phải đổi sang bottomInsetOffset(context, N)');
      expect(code.contains('bottomInsetOffset'), isTrue);
    });

    test('Web reader: chú giải phải cộng inset', () {
      final code = codeOnly('lib/features/web_reader/web_reader_screen.dart');
      final raw = RegExp(r'bottom:\s*16\s*,').allMatches(code).length;
      expect(raw, 0,
          reason: 'Còn $raw neo đáy số cứng 16 ⇒ phải dùng bottomInsetOffset');
      expect(code.contains('bottomInsetOffset'), isTrue);
    });

    test('Shell: bottomNavigationBar phải được chừa safe area', () {
      final code = codeOnly('lib/screens/main_shell.dart');
      expect(RegExp(r'SafeArea\([\s\S]{0,80}?bottom:\s*false').hasMatch(code) ||
              code.contains('SafeArea'), isTrue,
          reason: 'Bottom nav của shell phải chừa vùng thanh điều hướng');
      // Bottom nav là thanh neo đáy DUY NHẤT được Flutter tự chừa (Scaffold),
      // nhưng chỉ khi bên trong nó có SafeArea — repo đang có, pin lại.
      final navBlock = RegExp(r'Widget _buildBottomNav[\s\S]*?\n  \}')
          .firstMatch(code);
      expect(navBlock, isNotNull, reason: 'Không tìm thấy _buildBottomNav');
      expect(navBlock!.group(0)!.contains('SafeArea'), isTrue,
          reason: '_buildBottomNav phải bọc SafeArea');
    });

    test('Video player: phụ đề phải cộng inset (toàn màn hình)', () {
      final code =
          codeOnly('lib/features/video/widgets/video_player_screen.dart');
      final raw = RegExp(r'bottom:\s*16\s*,').allMatches(code).length;
      expect(raw, 0,
          reason: 'Phụ đề neo `bottom: 16` cứng sẽ chìm dưới thanh điều hướng '
              'khi xem toàn màn hình ⇒ phải dùng bottomInsetOffset');
      expect(code.contains('bottomInsetOffset'), isTrue);
    });

    test('Bottom sheet / dialog dạng kéo lên do framework chừa (không pin)', () {
      // Ghi chú có chủ đích: `showModalBottomSheet` / `Scaffold.bottomSheet`
      // do Flutter tự chừa inset ⇒ KHÔNG cần BottomSafeArea, tránh cộng 2 lần.
      expect(true, isTrue);
    });
  });
  // ══════════════════════════════════════════════════════════════════════════
  // SAFE-EDGE-001 (THƯ 19) — phần nối tiếp của SAFE-INSET-001.
  //
  // Ba lỗ hổng mà bộ test cũ KHÔNG bắt được, nay pin bằng số:
  //   1. `padding` = 0 trong khi `viewPadding` ≠ 0 (thanh hệ thống ẩn / bị ô
  //      đáy của Scaffold ăn mất) ⇒ phải có helper đọc viewPadding cho overlay
  //      root, ngăn kéo, route toàn màn hình.
  //   2. Bàn phím: `base + nav + keyboard` là cộng đúp; đúng là
  //      `base + max(nav, keyboard)`.
  //   3. Cutout NGANG nằm ở `displayFeatures` chứ không ở `padding`.
  // ══════════════════════════════════════════════════════════════════════════
  group('SAFE-EDGE-001 — viewPadding / bàn phím / cutout ngang', () {
    Widget host(MediaQueryData data, Widget child) => MediaQuery(
          data: data,
          child: Directionality(textDirection: TextDirection.ltr, child: child),
        );

    testWidgets('đáy: MỘT nguồn duy nhất — không có biến thể viewPadding',
        (tester) async {
      // HUB review (2026-12-13): một API `*ViewInset` cho cạnh đáy là cái bẫy
      // cộng đúp — ai gọi nó trong `Scaffold.body` (nơi padding đã bị cắt) sẽ
      // chừa thêm lần nữa. Đã XOÁ khỏi helper; test này giữ cho nó không quay
      // lại và khoá ngữ nghĩa "đáy đọc padding".
      final code = codeOnly('lib/utils/system_insets.dart');
      expect(code.contains('systemBottomViewInset'), isFalse,
          reason: 'đáy chỉ có systemBottomInset (padding) — viewPadding đáy = '
              'cộng đúp dưới SafeArea/Scaffold');
      late double padded;
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 0),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        Builder(builder: (context) {
          padded = systemBottomInset(context);
          return const SizedBox.shrink();
        }),
      ));
      expect(padded, 0,
          reason: 'trong Scaffold.body, padding đã trừ phần cụm đáy đã ăn');
    });

    testWidgets('bàn phím: base + max(nav, keyboard) — KHÔNG cộng dồn',
        (tester) async {
      late double withKeyboard;
      late double withoutKeyboard;
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 34),
          viewPadding: EdgeInsets.only(bottom: 34),
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        Builder(builder: (context) {
          withKeyboard = keyboardAwareBottomOffset(context, 16);
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 34),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        Builder(builder: (context) {
          withoutKeyboard = keyboardAwareBottomOffset(context, 16);
          return const SizedBox.shrink();
        }),
      ));
      expect(withKeyboard, 316, reason: '16 + max(34, 300) — không phải 350');
      expect(withoutKeyboard, 50, reason: '16 + 34');
    });

    testWidgets('BottomSafeArea keyboardAware nâng lên trên bàn phím',
        (tester) async {
      await tester.pumpWidget(host(
        // Máy Android: nav bar 34, bàn phím 300 — `padding.bottom` về 0 khi
        // bàn phím phủ vùng thanh điều hướng (đúng dữ liệu thật của Flutter).
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 0),
          viewPadding: EdgeInsets.only(bottom: 34),
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        const BottomSafeArea(
          keyboardAware: true,
          child: SizedBox(height: 50, key: Key('dock')),
        ),
      ));
      final padding = tester.widget<Padding>(find.byType(Padding).first);
      expect((padding.padding as EdgeInsets).bottom, 300,
          reason: 'dock có ô nhập phải nằm trên bàn phím, không phải 300+34');
    });

    testWidgets('BottomSafeArea mặc định KHÔNG đổi hành vi cũ', (tester) async {
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 24),
          viewPadding: EdgeInsets.only(bottom: 34),
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        const BottomSafeArea(child: SizedBox(height: 50)),
      ));
      final padding = tester.widget<Padding>(find.byType(Padding).first);
      expect((padding.padding as EdgeInsets).bottom, 24,
          reason: 'thanh không có ô nhập: không bị đẩy lên khi bàn phím mở');
    });

    testWidgets('cutout NGANG: chỉ tính displayFeature lọt vào cửa sổ',
        (tester) async {
      late double left;
      late double right;
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(800, 400),
          padding: EdgeInsets.zero,
          viewPadding: EdgeInsets.zero,
          displayFeatures: <DisplayFeature>[
            // Tai thỏ dọc bên trái, lọt vào cửa sổ 30 px.
            DisplayFeature(
              bounds: Rect.fromLTWH(0, 0, 30, 400),
              type: DisplayFeatureType.cutout,
              state: DisplayFeatureState.unknown,
            ),
            // Feature nằm NGOÀI cửa sổ (toạ độ màn hình khác) — phải bị bỏ qua.
            DisplayFeature(
              bounds: Rect.fromLTWH(2000, 0, 40, 400),
              type: DisplayFeatureType.cutout,
              state: DisplayFeatureState.unknown,
            ),
          ],
        ),
        Builder(builder: (context) {
          left = systemHorizontalInset(context, left: true);
          right = systemHorizontalInset(context, left: false);
          return const SizedBox.shrink();
        }),
      ));
      expect(left, 30, reason: 'cạnh trái phải chừa tai thỏ');
      expect(right, 0, reason: 'feature ngoài cửa sổ KHÔNG được tạo khoảng trống');
    });
  });

  // ── Scaffold THẬT: bàn phím + SafeArea cha không được cộng hai lần ────────
  //
  // HUB review 2026-12-13 yêu cầu đúng hai phép này, và cả hai từng là chỗ
  // hiểu sai phổ biến:
  //   • `Scaffold.resizeToAvoidBottomInset` (mặc định true) đã TỰ co body lại
  //     và gỡ `viewInsets.bottom` khỏi `MediaQuery` của body. Nếu body lại cộng
  //     `viewInsets` nữa thì sheet/panel bị đẩy lên **hai lần** chiều cao bàn
  //     phím (một khoảng trống đúng bằng bàn phím).
  //   • `SafeArea` KHÔNG chỉ deflate constraints: nó gọi
  //     `MediaQuery.removePadding` (`safe_area.dart` dòng 128) và hàm đó
  //     (`media_query.dart` dòng 1096) TRỪ CẢ `viewPadding` theo phần đã chừa.
  //     Vậy con bên trong đọc `padding` hay `viewPadding` đều = 0 ở cạnh đã
  //     chừa ⇒ an toàn. Cái bẫy thật nằm ở chiều NGƯỢC: một thanh tự dựng nằm
  //     trong `Scaffold.body` (chưa qua `SafeArea`) mà đọc `padding` thì thấy
  //     0 dù vẫn bị status bar che — phải dùng `systemTopInset`.
  group('SAFE-EDGE-001 — Scaffold thật: bàn phím & SafeArea cha', () {
    // Scaffold thật cần khung app (Directionality + MediaQuery). Dùng
    // `MaterialApp.builder` để ÁP `MediaQueryData` giả lập — chính là
    // `MediaQuery` mà `Scaffold` đọc khi quyết định cắt `viewInsets`/`padding`.
    Future<void> pumpWith(
            WidgetTester tester, MediaQueryData data, Widget home) =>
        tester.pumpWidget(MaterialApp(
          builder: (context, _) => MediaQuery(data: data, child: home),
          home: const SizedBox.shrink(),
        ));

    // Bàn phím thật của Flutter: `viewInsets.bottom = 300` và `padding.bottom`
    // về 0 (bàn phím đã phủ vùng nav bar) — đây là dữ liệu ĐO ĐƯỢC, không phải
    // giả định cho tiện.
    const keyboardOpen = MediaQueryData(
      size: Size(400, 800),
      padding: EdgeInsets.only(top: 24),
      viewPadding: EdgeInsets.only(top: 24, bottom: 34),
      viewInsets: EdgeInsets.only(bottom: 300),
    );

    testWidgets('resize mặc định: body KHÔNG còn viewInsets ⇒ cộng thêm = 0',
        (tester) async {
      late double extraOffset;
      late double keyboardSeen;
      await pumpWith(
        tester,
        keyboardOpen,
        Scaffold(
          body: Builder(builder: (context) {
            // Đo TRONG body của Scaffold.
            keyboardSeen = systemKeyboardInset(context);
            extraOffset = keyboardAwareBottomOffset(context, 16);
            return const SizedBox.expand();
          }),
        ),
      );
      expect(keyboardSeen, 0,
          reason: 'Scaffold đã resize + gỡ viewInsets khỏi body (removeBottomInset)');
      expect(extraOffset, 16,
          reason: 'cộng viewInsets trong body đã resize = đẩy lên hai lần');
    });

    testWidgets('resizeToAvoidBottomInset=false: body VẪN thấy viewInsets',
        (tester) async {
      late double keyboardSeen;
      await pumpWith(
        tester,
        keyboardOpen,
        Scaffold(
          resizeToAvoidBottomInset: false,
          body: Builder(builder: (context) {
            keyboardSeen = systemKeyboardInset(context);
            return const SizedBox.expand();
          }),
        ),
      );
      // Ngược lại ca trên: tắt resize thì body KHÔNG bị co, nên ai cần né bàn
      // phím phải tự cộng — helper vẫn phải trả đúng số cho trường hợp này.
      expect(keyboardSeen, 300);
    });

    testWidgets('dưới SafeArea cha: cả padding LẪN viewPadding đều bị gỡ',
        (tester) async {
      late double paddingInSafeArea;
      late double paddingSeenByViewPadding;
      await pumpWith(
        tester,
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 34),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        Scaffold(
          body: SafeArea(
            child: Builder(builder: (context) {
              // `SafeArea` → `MediaQuery.removePadding` gỡ `padding` và TRỪ
              // luôn `viewPadding` theo phần vừa chừa ⇒ cả hai đều 0 ở cạnh
              // đáy. Đo cả hai để khoá hành vi này bằng số, không bằng câu chữ.
              paddingInSafeArea = systemBottomInset(context);
              paddingSeenByViewPadding = MediaQuery.viewPaddingOf(context).bottom;
              return const Align(
                alignment: Alignment.bottomCenter,
                child: BottomSafeArea(
                  child: SizedBox(key: Key('kid'), height: 40, width: 100),
                ),
              );
            }),
          ),
        ),
      );
      expect(paddingInSafeArea, 0,
          reason: 'SafeArea đã removePadding cạnh đáy ⇒ con KHÔNG cộng lại lần nữa');
      expect(paddingSeenByViewPadding, 0,
          reason: 'removePadding TRỪ luôn viewPadding (media_query.dart:1096)');

      // Đo khoảng chừa THẬT. Mốc phải là `Scaffold` ĐANG DỰNG (không phải
      // `MediaQueryData.size` mình tự khai: bề mặt test mặc định là 800×600,
      // lấy 800 làm mốc sẽ ra 234 — đúng cái sai đã mắc). SafeArea đã chừa 34,
      // con đọc cả padding lẫn viewPadding = 0 nên BottomSafeArea cộng thêm 0
      // ⇒ tổng 34, KHÔNG phải 68: lồng dưới SafeArea không cộng đúp.
      final scaffoldBottom = tester.getRect(find.byType(Scaffold)).bottom;
      final gap = scaffoldBottom -
          tester.getRect(find.byKey(const Key('kid'))).bottom;
      expect(gap, 34,
          reason: 'chừa ĐÚNG MỘT lần 34 — nếu ra 68 là đã cộng đúp');
    });
  });

  // ── Quét nguồn: các điểm neo đáy đã sửa KHÔNG được quay lại số cứng ──────
  group('SAFE-EDGE-001 — quét nguồn (neo đáy không hardcode)', () {

    test('Read mode: chip Thoát Focus + pill Focus cộng inset thật', () {
      final code = codeOnly('lib/screens/read_mode/read_mode_screen.dart');
      expect(RegExp(r'bottom:\s*24\s*,').hasMatch(code), isFalse,
          reason: 'chip "Thoát Focus" neo đáy 24 cứng ⇒ nằm sau gesture bar');
      expect(RegExp(r'bottom:\s*98\s*,').hasMatch(code), isFalse,
          reason: 'pill "Focus" neo đáy 98 cứng ⇒ sai trên máy có nav bar');
      expect(code.contains('keyboardAwareBottomOffset'), isTrue);
    });

    test('Overlay root (thanh chọn từ) cộng inset', () {
      final code =
          codeOnly('lib/screens/read_mode/widgets/floating_text_actions.dart');
      expect(RegExp(r'bottom:\s*100\s*,').hasMatch(code), isFalse,
          reason: 'overlay gắn root nên padding KHÔNG bị Scaffold cắt');
      expect(code.contains('keyboardAwareBottomOffset'), isTrue);
    });

    test('Tour linh vật: card không nằm sau thanh điều hướng', () {
      final code =
          codeOnly('lib/features/mascot/widgets/mascot_tour_overlay.dart');
      expect(RegExp(r'bottom:\s*24\s*,').hasMatch(code), isFalse,
          reason: 'card tour neo đáy 24 cứng trong OverlayEntry root');
      expect(code.contains('keyboardAwareBottomOffset'), isTrue);
    });

    test('PDF: thanh TTS không cộng đúp inset với BottomSafeArea', () {
      final screen = codeOnly('lib/features/pdf_reader/pdf_reader_screen.dart');
      expect(screen.contains('insetBottom: false'), isTrue,
          reason: 'dock đã bọc BottomSafeArea ⇒ thanh phải tắt inset riêng');
      final bar = codeOnly('lib/features/pdf_reader/widgets/pdf_tts_bar.dart');
      expect(bar.contains('insetBottom'), isTrue);
    });

    test('PDF: sheet ghi chú không cộng nav + bàn phím', () {
      final code =
          codeOnly('lib/features/pdf_reader/widgets/pdf_annotation_sheet.dart');
      expect(
          RegExp(r'viewInsets[^;]*padding\.bottom').hasMatch(code), isFalse,
          reason: 'viewInsets.bottom + padding.bottom là cộng đúp');
      expect(code.contains('keyboardAwareBottomOffset'), isTrue);
    });

    test('Shell: thanh trên tự dựng chừa status bar/cutout đúng MỘT lần', () {
      // `Scaffold` chỉ cộng inset đỉnh cho `appBar:` — shell KHÔNG dùng `appBar:`
      // (thanh trên là hàng tự dựng trong body). Trước đây `SafeArea` của body
      // chừa đỉnh mà thanh trên thì không ⇒ dải nền trống phía trên + nội dung
      // bị đẩy xuống; thanh đo được nằm ngay dưới mép (dưới vùng giờ/pin).
      final code = codeOnly('lib/screens/main_shell.dart');
      expect(
          RegExp(r'SafeArea\(\s*top:\s*false,\s*bottom:\s*false,')
              .hasMatch(code),
          isTrue,
          reason: 'body không chừa đỉnh — việc đó thuộc về thanh trên cùng');
      expect(code.contains('systemTopInset'), isTrue,
          reason: 'thanh trên phải cộng inset đỉnh thật (viewPadding.top)');
    });

    test('thanh trên các route toàn màn hình dùng inset đỉnh thật', () {
      // PDF + web reader là route toàn màn hình: thanh trên tự dựng nên phải đọc
      // `viewPadding.top`, không đọc `padding.top` (có thể = 0 khi thanh trạng
      // thái đang ẩn ⇒ hàng nút chui xuống dưới tai thỏ).
      for (final path in const [
        'lib/features/pdf_reader/widgets/pdf_toolbar.dart',
        'lib/features/web_reader/widgets/web_reader_toolbar.dart',
      ]) {
        final code = codeOnly(path);
        expect(code.contains('systemTopInset(context)'), isTrue,
            reason: '$path: thiếu inset đỉnh thật');
        expect(RegExp(r'padding\.top\s*\+').hasMatch(code), isFalse,
            reason: '$path: còn cộng `padding.top` thô');
      }
    });

    test('thanh hệ thống đi theo BỀ MẶT THẬT, không hardcode icon sáng', () {
      // HUB review 2026-12-13: bản đầu đặt icon SÁNG cố định + contrastEnforced
      // = false cho cả app, nhưng PDF ngày (#E6E6E9) và sepia (#C9B48F) là nền
      // SÁNG ⇒ icon trắng chỉ 1.25:1. Test này khoá thiết kế mới:
      //   • `main.dart` chỉ gọi helper, KHÔNG tự dựng SystemUiOverlayStyle;
      //   • helper suy icon/bảo vệ từ màu nền (có `SystemBarSurface`);
      //   • KHÔNG còn literal "luôn sáng" trong nhánh style.
      final main = codeOnly('lib/main.dart');
      expect(main.contains('applySystemBarsStyle'), isTrue);
      expect(main.contains('SystemUiOverlayStyle('), isFalse,
          reason: 'style phải ở lib/utils/system_bars.dart (một nguồn, có test)');
      expect(RegExp(r'Brightness\.light').hasMatch(main), isFalse,
          reason: 'main.dart không được tự chọn icon sáng cho cả app');

      final bars = codeOnly('lib/utils/system_bars.dart');
      expect(bars.contains('SystemChrome.setSystemUIOverlayStyle'), isTrue,
          reason: 'không đặt thì Android 15 tự tô nền đen + icon tự đoán');
      expect(bars.contains('SystemBarSurface.forBackground'), isTrue,
          reason: 'icon/bảo vệ phải suy từ màu nền thật');
      expect(bars.contains('systemNavigationBarContrastEnforced'), isTrue,
          reason: 'lớp phủ tương phản mặc định tạo dải xám dưới 3 nút');
      expect(bars.contains('systemStatusBarContrastEnforced'), isTrue);
      expect(RegExp(r'statusBarIconBrightness:\s*Brightness\.light')
          .hasMatch(bars), isFalse,
          reason: 'còn đặt cứng icon sáng = quay lại lỗi HUB nêu');
    });

    test('màn PDF khai báo BỀ MẶT THẬT cho TỪNG thanh theo trạng thái chrome', () {
      // HUB nghiệm thu lượt 2: khai màu CANVAS cho cả route là SAI — khi chrome
      // hiện, `PdfToolbar` tô `elevated` gồm cả `systemTopInset` nên pixel sau
      // status bar là toolbar, còn thanh đáy (chrome ẩn) mới đúng là canvas.
      // Test khoá cả BA mảnh: màu canvas, bề mặt riêng từng cạnh, và điều kiện
      // theo trạng thái chrome.
      final code = codeOnly('lib/features/pdf_reader/pdf_reader_screen.dart');
      expect(code.contains('SystemBarStyleScope'), isTrue);
      expect(code.contains('surroundColorArgb'), isTrue,
          reason: 'phải dùng màu canvas THẬT của chủ đề đọc');
      expect(code.contains('topBackgroundArgb'), isTrue,
          reason: 'đỉnh có thể là toolbar tối khác canvas sáng');
      expect(code.contains('bottomBackgroundArgb'), isTrue,
          reason: 'đáy là canvas khi thanh TTS ẩn — khác bề mặt đỉnh');
      expect(code.contains('_showTopChrome'), isTrue,
          reason: 'bề mặt phải theo TRẠNG THÁI chrome, không phải hằng số');
      // Route tối phủ lên PDF cũng phải tự khai báo (AiChatScreen từ _openSara).
      expect(code.contains('AiChatScreen'), isTrue);
      expect(
          RegExp(r'SystemBarStyleScope[\s\S]{0,200}AiChatScreen')
              .hasMatch(code),
          isTrue,
          reason: 'push màn chat tối phải bọc scope, nếu không registry giữ '
              'bề mặt PDF ⇒ icon tối trên nền tối');
    });

    test('sheet: useSafeArea=true thì SafeArea bên trong PHẢI top:false', () {
      // Framework (`bottom_sheet.dart`) với `useSafeArea: true` đã bọc
      // `SafeArea(bottom: false)` quanh nội dung ⇒ nó ĐÃ chừa vùng đỉnh.
      // Ai viết thêm `SafeArea()` (mặc định top:true) bên trong builder là
      // chừa đỉnh HAI lần: một dải trống đúng bằng status bar ở đầu mọi sheet.
      // Quét toàn `lib/` để bắt cả call-site mới (hiện 25/25 đều đúng).
      final dir = Directory('lib');
      final offenders = <String>[];
      var checked = 0;
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final code = codeOnly(entity.path);
        for (final match in RegExp(r'useSafeArea:\s*true').allMatches(code)) {
          final tail = code.substring(
              match.end, math.min(code.length, match.end + 800));
          final inner = RegExp(
                  r'builder:\s*\([^)]*\)\s*=>\s*(?:\n\s*)?SafeArea\(([^)]*)')
              .firstMatch(tail);
          if (inner == null) continue;
          checked++;
          if (!inner.group(1)!.contains('top: false')) {
            offenders.add('${entity.path}: ${inner.group(1)!.trim()}');
          }
        }
      }
      expect(offenders, isEmpty,
          reason: 'SafeArea lồng trong sheet useSafeArea:true phải có top:false '
              '⇒ nếu không: ${offenders.join(' | ')}');
      expect(checked, greaterThan(0),
          reason: 'phép quét phải thật sự tìm thấy call-site (đừng pass rỗng)');
    });

    test('Thư viện văn bản + Thư viện nghe: có SafeArea ở body', () {
      // Hai màn này KHÔNG có AppBar (header tự dựng) ⇒ nếu không bọc SafeArea
      // thì tiêu đề/nút Quay lại nằm dưới status bar.
      for (final path in const [
        'lib/screens/read_mode/widgets/library_screen.dart',
        'lib/screens/listen_mode/widgets/listen_library_screen.dart',
      ]) {
        final code = codeOnly(path);
        expect(RegExp(r'body:\s*SafeArea\(').hasMatch(code), isTrue,
            reason: '$path: body là Column tự dựng header ⇒ phải bọc SafeArea');
      }
    });
  });

  group('SAFE-EDGE-001 — độ sáng / tương phản (WCAG)', () {
    test('đen = 0, trắng = 1, đúng công thức khử gamma', () {
      expect(relativeLuminance(0xFF000000), closeTo(0.0, 1e-9));
      expect(relativeLuminance(0xFFFFFFFF), closeTo(1.0, 1e-9));
      // 0x80 xám giữa: (128/255 = 0.502) → ((0.502+0.055)/1.055)^2.4 ≈ 0.2159
      expect(relativeLuminance(0xFF808080), closeTo(0.2159, 0.001));
    });

    test('tương phản trắng-đen = 21:1 (chặn sai hệ số)', () {
      expect(contrastRatio(0xFFFFFFFF, 0xFF000000), closeTo(21.0, 1e-6));
      expect(contrastRatio(0xFF123456, 0xFF123456), closeTo(1.0, 1e-9));
    });

    test('nền thật của app: icon SÁNG đạt AA, icon TỐI thì không', () {
      final bg = AppColors.bgBase.toARGB32();
      final white = contrastRatio(0xFFFFFFFF, bg);
      final black = contrastRatio(0xFF000000, bg);
      expect(white, greaterThan(4.5), reason: 'nền #06121E: icon trắng phải AA');
      expect(black, lessThan(white), reason: 'icon tối trên nền tối là sai phía');
    });

    test('PDF chủ đề NGÀY (#E6E6E9): icon trắng VÔ HÌNH — phải dùng icon tối', () {
      final day = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      final white = contrastRatio(0xFFFFFFFF, day);
      final black = contrastRatio(0xFF000000, day);
      // Đây là con số chứng minh lỗi HUB nêu: bản đầu đặt icon sáng cố định.
      expect(white, lessThan(1.5),
          reason: 'icon trắng trên #E6E6E9 = 1.25:1 — không đọc được');
      expect(black, greaterThan(4.5), reason: 'icon đen trên #E6E6E9 phải AA');
    });

    test('PDF chủ đề SEPIA (#C9B48F): icon trắng cũng không đạt, icon tối đạt', () {
      final sepia = pdfReaderSurroundColorArgb(PdfReaderTheme.sepia);
      expect(contrastRatio(0xFFFFFFFF, sepia), lessThan(3.0));
      expect(contrastRatio(0xFF000000, sepia), greaterThan(4.5));
    });

    test('PDF chủ đề TỐI/ĐÊM: giữ icon sáng', () {
      for (final theme in [PdfReaderTheme.dark, PdfReaderTheme.night]) {
        final bg = pdfReaderSurroundColorArgb(theme);
        expect(surfaceLuminanceOf(bg), SurfaceLuminance.dark, reason: '$theme');
        expect(contrastRatio(0xFFFFFFFF, bg), greaterThan(4.5),
            reason: '$theme: icon trắng phải đọc được');
      }
    });
  });

  group('SAFE-EDGE-001 — SystemBarSurface', () {
    test('nền mặc định trong helper KHỚP bảng màu app (không trôi lệch)', () {
      // `kDefaultSystemBarBackground` cố ý là hằng số (tệp chỉ phụ thuộc
      // Flutter core) ⇒ phải có phép so để đổi bảng màu mà quên nó thì ĐỎ.
      expect(kDefaultSystemBarBackground, AppColors.bgBase.toARGB32());
    });

    test('null ⇒ nền tối mặc định (không lật sang icon tối)', () {
      final surface = SystemBarSurface.forBackground(null);
      expect(surface.luminance, SurfaceLuminance.dark);
      expect(surface.iconIsLight, isTrue);
    });

    test('ngưỡng 0.179 là điểm trắng/đen tương phản BẰNG nhau', () {
      // Chọn màu có độ sáng đúng ngưỡng ⇒ hai phía xấp xỉ nhau; lệch ngưỡng
      // một chút là đổi phía. Nếu ai đổi ngưỡng thành 0.5, ca này đỏ.
      expect(kSurfaceLightThreshold, closeTo(0.179, 1e-9));
      final dark = surfaceLuminanceOf(0xFF06121E); // L ≈ 0.006
      final light = surfaceLuminanceOf(0xFFE6E6E9); // L ≈ 0.79
      expect(dark, SurfaceLuminance.dark);
      expect(light, SurfaceLuminance.light);
    });

    test('cờ bảo vệ hệ thống: BẬT cho nền sáng, TẮT cho nền tối', () {
      final onLight = SystemBarSurface.forBackground(
          pdfReaderSurroundColorArgb(PdfReaderTheme.day));
      final onDark = SystemBarSurface.forBackground(
          pdfReaderSurroundColorArgb(PdfReaderTheme.dark));
      expect(onLight.contrastEnforced, isTrue,
          reason: 'nền sáng ⇒ không tắt lớp bảo vệ của hệ thống');
      expect(onDark.contrastEnforced, isFalse,
          reason: 'nền tối tự vẽ ⇒ tắt để không có dải xám dưới 3 nút');
      expect(onLight.iconIsLight, isFalse);
      expect(onDark.iconIsLight, isTrue);
    });
  });

  group('SAFE-EDGE-001 — SystemBarsRegistry (hai cạnh ĐỘC LẬP)', () {
    setUp(SystemBarsRegistry.reset);
    tearDown(SystemBarsRegistry.reset);

    test('rỗng ⇒ nền mặc định của app cho CẢ hai thanh', () {
      expect(SystemBarsRegistry.resolvedTop, kDefaultSystemBarBackground);
      expect(SystemBarsRegistry.resolvedBottom, kDefaultSystemBarBackground);
    });

    test('lớp đăng ký SAU CÙNG thắng (route phủ lên route)', () {
      SystemBarsRegistry.add(const SystemBarLayer.uniform(
          kDefaultSystemBarBackground));
      SystemBarsRegistry.add(SystemBarLayer.uniform(
          pdfReaderSurroundColorArgb(PdfReaderTheme.day)));
      expect(SystemBarsRegistry.resolvedTop,
          pdfReaderSurroundColorArgb(PdfReaderTheme.day));
      expect(SystemBarsRegistry.resolvedBottom,
          pdfReaderSurroundColorArgb(PdfReaderTheme.day));
    });

    // ── Ba ca dưới đây là đúng ba điểm HUB nghiệm thu lượt 2 nêu. ──────────
    test('ĐỈNH và ĐÁY khác nhau: toolbar tối ở đỉnh, canvas sáng ở đáy', () {
      // PDF chủ đề NGÀY + chrome hiện: `PdfToolbar` tô `elevated` (#0B1B2B)
      // gồm cả status bar ⇒ đỉnh TỐI; còn đáy, khi thanh TTS ẩn, là canvas
      // SÁNG (#E6E6E9). Một màu cho cả hai thanh là SAI (lỗi HUB chỉ ra).
      const toolbarArgb = 0xFF0B1B2B;
      final canvasArgb = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      // KHÔNG `const`: `canvasArgb` lấy từ helper (không phải hằng compile-time).
      SystemBarsRegistry
          .add(SystemBarLayer(top: toolbarArgb, bottom: canvasArgb));
      expect(SystemBarsRegistry.resolvedTop, toolbarArgb);
      expect(SystemBarsRegistry.resolvedBottom, canvasArgb);
      // Hệ quả về icon: hai thanh phải chọn HAI phía khác nhau.
      expect(SystemBarSurface.forBackground(SystemBarsRegistry.resolvedTop)
          .iconIsLight, isTrue);
      expect(SystemBarSurface.forBackground(SystemBarsRegistry.resolvedBottom)
          .iconIsLight, isFalse);
    });

    test('cạnh `null` ⇒ kế thừa lớp DƯỚI (không rơi về nền app)', () {
      final canvasArgb = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      SystemBarsRegistry.add(SystemBarLayer.uniform(canvasArgb));
      // Lớp trên chỉ biết bề mặt đỉnh (toolbar); đáy `null` ⇒ lấy canvas.
      SystemBarsRegistry.add(const SystemBarLayer(top: 0xFF0B1B2B, bottom: null));
      expect(SystemBarsRegistry.resolvedTop, 0xFF0B1B2B);
      expect(SystemBarsRegistry.resolvedBottom, canvasArgb);
    });

    test('route TỐI phủ lên PDF SÁNG: cả hai thanh tối; pop ⇒ trả lại PDF', () {
      // `AiChatScreen` push từ `_openSara` (nền `AppSurfaceTone.base` #06121E)
      // trong khi PDF đang ở chủ đề ngày ⇒ trước bản sửa này registry vẫn giữ
      // bề mặt PDF cho tới khi PDF dispose = icon tối trên nền tối.
      final pdfArgb = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      const chatArgb = 0xFF06121E;
      final pdfLayer = SystemBarLayer.uniform(pdfArgb);
      final chatLayer = SystemBarLayer.uniform(chatArgb);
      SystemBarsRegistry.add(pdfLayer);
      SystemBarsRegistry.add(chatLayer);
      expect(SystemBarsRegistry.resolvedTop, chatArgb);
      expect(SystemBarsRegistry.resolvedBottom, chatArgb);
      SystemBarsRegistry.remove(chatLayer); // pop
      expect(SystemBarsRegistry.resolvedTop, pdfArgb,
          reason: 'pop xong phải quay lại bề mặt PDF, không kẹt nền chat');
      expect(SystemBarsRegistry.resolvedBottom, pdfArgb);
    });

    test('rời màn sáng ⇒ quay lại nền tối của shell', () {
      SystemBarsRegistry.add(const SystemBarLayer.uniform(
          kDefaultSystemBarBackground));
      final pdf = SystemBarLayer.uniform(
          pdfReaderSurroundColorArgb(PdfReaderTheme.day));
      SystemBarsRegistry.add(pdf);
      SystemBarsRegistry.remove(pdf);
      expect(SystemBarsRegistry.resolvedTop, kDefaultSystemBarBackground);
      expect(SystemBarsRegistry.depth, 1);
    });

    test('đăng ký TRÙNG màu vẫn đếm riêng (dispose lệch thứ tự không hỏng)', () {
      const bg = kDefaultSystemBarBackground;
      const layer = SystemBarLayer.uniform(bg);
      SystemBarsRegistry.add(layer);
      SystemBarsRegistry.add(layer);
      expect(SystemBarsRegistry.depth, 2);
      SystemBarsRegistry.remove(layer);
      expect(SystemBarsRegistry.resolvedTop, bg,
          reason: 'còn một lớp ⇒ vẫn là nền đó, không rơi về "không có gì"');
      expect(SystemBarsRegistry.depth, 1);
    });

    test('remove lớp không có ⇒ không ném, không đổi trạng thái', () {
      SystemBarsRegistry.add(const SystemBarLayer.uniform(
          kDefaultSystemBarBackground));
      SystemBarsRegistry.remove(const SystemBarLayer.uniform(0xFFE6E6E9));
      expect(SystemBarsRegistry.depth, 1);
    });
  });

  // ── Dải inset ĐÁY: bề mặt THẬT, không phải bề mặt giả định ─────────────────
  //
  // HUB rà 2026-12-13 nêu đúng: `BottomSafeArea` chỉ trả `Padding`, KHÔNG tô
  // nền. Ảnh chụp stack thật của `pdf_reader_screen` là:
  //
  //   Positioned(bottom: 0) → ColoredBox(canvas) → BottomSafeArea(Padding)
  //     → PdfTtsBar(Container màu `elevated`)
  //
  // ⇒ dải `padding.bottom` (vùng thanh điều hướng) nằm DƯỚI thanh TTS nên
  // KHÔNG mang màu `elevated`; nó là **canvas** (trước khi vá còn là viewer =
  // trang PDF trắng). Vì vậy `bottomBackgroundArgb` phải là canvas ở cả hai
  // trạng thái chrome, còn icon thanh đáy phải theo canvas, không theo TTS.
  //
  // Test dựng ĐÚNG chuỗi widget đó với inset đáy giả lập (34) và ĐO hình học
  // thật: dải `padding.bottom` nằm dưới thanh TTS, và widget tô dải đó là
  // canvas — không suy từ màu tự khai.
  group('SAFE-EDGE-001 — dải inset ĐÁY: bề mặt thật (Stack + BottomSafeArea)', () {
    const dayCanvas = 0xFFE6E6E9;
    const toolbarArgb = 0xFF0B1B2B;

    /// Dựng đúng cấu trúc của `pdf_reader_screen`: viewer phủ toàn màn, chrome
    /// đáy neo `bottom: 0` bọc `ColoredBox(canvas)` + `BottomSafeArea`, thanh
    /// TTS tô `elevated`. `chrome` = thanh đang hiện (slide offset 0) hay ẩn.
    Future<void> pumpBottomStack(WidgetTester tester, {required bool chrome}) {
      return tester.pumpWidget(
        MaterialApp(
          builder: (context, _) => MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              padding: EdgeInsets.only(bottom: 34),
              viewPadding: EdgeInsets.only(bottom: 34),
            ),
            child: Scaffold(
              body: Stack(
                children: [
                  // viewer: nền trang PDF trắng (bề mặt THẬT khi không bị che)
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0xFFFFFFFF)),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ColoredBox(
                      color: const Color(dayCanvas),
                      child: BottomSafeArea(
                        child: IgnorePointer(
                          ignoring: !chrome,
                          child: AnimatedSlide(
                            duration: Duration.zero,
                            offset:
                                chrome ? Offset.zero : const Offset(0, 1.1),
                            child: Container(
                              key: const Key('tts'),
                              height: 64,
                              color: const Color(toolbarArgb),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('dải nav nằm DƯỚI thanh TTS và dải đó tô màu CANVAS',
        (tester) async {
      await pumpBottomStack(tester, chrome: true);

      final barRect = tester.getRect(find.byKey(const Key('tts')));
      final scaffoldRect = tester.getRect(find.byType(Scaffold));
      // Dải thanh điều hướng = 34 px cuối của khung.
      final navStripTop = scaffoldRect.bottom - 34;
      expect(barRect.bottom, lessThanOrEqualTo(navStripTop + 0.5),
          reason: 'thanh TTS phải nằm TRÊN vùng nav; dải nav ở dưới nó');

      // Widget tô dải nav là `ColoredBox` bọc ngoài `BottomSafeArea`, màu của
      // nó là canvas chủ đề đọc — KHÔNG phải màu thanh TTS.
      final box = tester.widget<ColoredBox>(find
          .ancestor(
            of: find.byType(BottomSafeArea),
            matching: find.byType(ColoredBox),
          )
          .first);
      expect(box.color.toARGB32(), dayCanvas,
          reason: 'dải nav phải là canvas; nếu là trang PDF trắng thì icon '
              'sáng sẽ kém tương phản (HUB rà)');

      // Hệ quả: bề mặt ĐÁY phải chọn theo canvas (icon TỐI trên #E6E6E9),
      // không theo thanh TTS tối.
      expect(SystemBarSurface.forBackground(dayCanvas).iconIsLight, isFalse);
      expect(SystemBarSurface.forBackground(toolbarArgb).iconIsLight, isTrue);
    });

    testWidgets('chrome ẨN: dải nav vẫn là canvas (không lộ trang PDF trắng)',
        (tester) async {
      await pumpBottomStack(tester, chrome: false);
      final box = tester.widget<ColoredBox>(find
          .ancestor(
            of: find.byType(BottomSafeArea),
            matching: find.byType(ColoredBox),
          )
          .first);
      expect(box.color.toARGB32(), dayCanvas,
          reason: 'ẩn chrome không được để lộ viewer ở dải nav');
      // Thanh TTS đã trượt xuống dưới khung ⇒ pixel sau nav bar là canvas.
      final barRect = tester.getRect(find.byKey(const Key('tts')));
      final scaffoldRect = tester.getRect(find.byType(Scaffold));
      expect(barRect.top, greaterThan(scaffoldRect.bottom - 34),
          reason: 'chrome ẩn ⇒ thanh TTS ra khỏi vùng nav, chỉ còn canvas');
    });
  });

  // ── Payload THẬT đi ra platform channel ────────────────────────────────────
  //
  // HAI cái bẫy của chính phép đo này (đã làm CI đỏ 2 lần, ghi lại để không
  // lặp):
  //  1. `SystemChrome.setSystemUIOverlayStyle` KHÔNG gọi channel ngay — nó
  //     `scheduleMicrotask` rồi mới `invokeMethod` (`system_chrome.dart`). Đọc
  //     `calls` ngay sau khi gọi hàm là LUÔN rỗng.
  //  2. Nó bỏ qua khi `style == _latestStyle`, và `_latestStyle` là static SỐNG
  //     QUA các test ⇒ phải "xả" bằng một style mồi khác hẳn trước mỗi ca, rồi
  //     xoá danh sách gọi, nếu không ca sau không gửi gì và ta tưởng mã sai.
  group('SAFE-EDGE-001 — bắt style GỬI XUỐNG HỆ THỐNG (không chỉ tính toán)', () {
    late List<Map<Object?, Object?>> calls;

    // `applySystemBarsStyle` chỉ nói với Android/iOS — trên Linux CI
    // `defaultTargetPlatform` là `linux` và hàm `return` sớm (đúng thiết kế:
    // desktop không có thanh hệ thống kiểu mobile). Giả lập Android ở TỪNG ca,
    // KHÔNG ở `setUp`: `flutter_test` kiểm `debugDefaultTargetPlatformOverride`
    // đã về `null` ngay khi thân ca kết thúc ("The value of a foundation debug
    // variable was changed by the test") — đặt trong `setUp` là đỏ.
    void useAndroid() =>
        debugDefaultTargetPlatformOverride = TargetPlatform.android;

    setUp(() async {
      calls = <Map<Object?, Object?>>[];
      SystemBarsRegistry.reset();
      SystemBarsDebug.resetStyleCacheForTest();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setSystemUIOverlayStyle') {
          calls.add(call.arguments as Map<Object?, Object?>);
        }
        return null;
      });
      // Style mồi: màu thanh 0xFF010203 mà mã sản phẩm KHÔNG BAO GIỜ dùng
      // (luôn trong suốt 0x00000000) ⇒ chắc chắn khác `_latestStyle` còn sót,
      // nên lần gửi kế tiếp không bị dedup nuốt.
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF010203),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ));
      await Future<void>.delayed(Duration.zero);
      calls.clear();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      debugDefaultTargetPlatformOverride = null;
      SystemBarsRegistry.reset();
      SystemBarsDebug.resetStyleCacheForTest();
    });

    /// Gọi helper rồi nhường microtask để `SystemChrome` thật sự gửi đi.
    /// `backgroundArgb` = tiện cho ca hai thanh cùng màu.
    Future<void> send(
        {int? backgroundArgb, int? topArgb, int? bottomArgb}) async {
      applySystemBarsStyle(
        topBackgroundArgb: topArgb ?? backgroundArgb,
        bottomBackgroundArgb: bottomArgb ?? backgroundArgb,
      );
      await Future<void>.delayed(Duration.zero);
    }

    Map<Object?, Object?> lastOf() {
      expect(calls, isNotEmpty, reason: 'phải thật sự gọi platform channel');
      return calls.last;
    }

    test('nền TỐI (mặc định): icon sáng, thanh trong suốt, tắt bảo vệ', () async {
      useAndroid();
      await send();
      final sent = lastOf();
      expect(sent['statusBarIconBrightness'], 'Brightness.light');
      expect(sent['systemNavigationBarIconBrightness'], 'Brightness.light');
      expect(sent['statusBarColor'], 0x00000000);
      expect(sent['systemNavigationBarColor'], 0x00000000);
      expect(sent['systemStatusBarContrastEnforced'], false);
      expect(sent['systemNavigationBarContrastEnforced'], false);
      debugDefaultTargetPlatformOverride = null;
    });

    test('nền SÁNG (PDF ngày): icon TỐI, BẬT bảo vệ hệ thống', () async {
      useAndroid();
      await send(backgroundArgb: pdfReaderSurroundColorArgb(PdfReaderTheme.day));
      final sent = lastOf();
      expect(sent['statusBarIconBrightness'], 'Brightness.dark',
          reason: 'icon trắng trên #E6E6E9 là vô hình');
      expect(sent['systemNavigationBarIconBrightness'], 'Brightness.dark');
      expect(sent['statusBarBrightness'], 'Brightness.light',
          reason: 'iOS đọc trường này ngược nghĩa ⇒ light = icon tối');
      expect(sent['systemStatusBarContrastEnforced'], true,
          reason: 'không tắt bảo vệ hệ thống trên bề mặt sáng');
      expect(sent['systemNavigationBarContrastEnforced'], true);
      expect(sent['statusBarColor'], 0x00000000, reason: 'vẫn tràn màn hình');
      debugDefaultTargetPlatformOverride = null;
    });

    test('PDF ngày + toolbar: ĐỈNH icon sáng (toolbar tối), ĐÁY icon tối '
        '(canvas sáng) — hai thanh độc lập', () async {
      // Đúng ca HUB nghiệm thu lượt 2: `PdfToolbar` tô `elevated` (#0B1B2B)
      // gồm cả status bar, còn đáy là canvas #E6E6E9. Bản trước gửi icon TỐI
      // cho cả hai ⇒ icon tối trên nền toolbar tối = không đọc được.
      useAndroid();
      final canvas = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      await send(topArgb: 0xFF0B1B2B, bottomArgb: canvas);
      final sent = lastOf();
      expect(sent['statusBarIconBrightness'], 'Brightness.light',
          reason: 'sau status bar là TOOLBAR tối, không phải canvas ngày');
      expect(sent['systemNavigationBarIconBrightness'], 'Brightness.dark',
          reason: 'sau thanh điều hướng là canvas ngày (sáng)');
      expect(sent['systemStatusBarContrastEnforced'], false,
          reason: 'nền tối do app tự vẽ ⇒ tắt lớp phủ xám');
      expect(sent['systemNavigationBarContrastEnforced'], true,
          reason: 'nền sáng ⇒ để hệ thống tự bảo vệ');
      expect(sent['statusBarBrightness'], 'Brightness.dark',
          reason: 'iOS nghĩa ngược: dark = icon SÁNG');
      debugDefaultTargetPlatformOverride = null;
    });

    test('đổi tối → sáng → tối: mỗi bề mặt đều tới hệ thống', () async {
      useAndroid();
      await send();
      await send(
          backgroundArgb: pdfReaderSurroundColorArgb(PdfReaderTheme.sepia));
      await send();
      expect(calls.length, 3, reason: 'cùng style thì bỏ, KHÁC style thì gửi');
      expect(calls[1]['statusBarIconBrightness'], 'Brightness.dark');
      expect(calls[2]['statusBarIconBrightness'], 'Brightness.light');
      debugDefaultTargetPlatformOverride = null;
    });

    test('desktop: KHÔNG gọi platform channel (không có thanh hệ thống)',
        () async {
      // Ngược lại ca trên: `kIsWeb`/desktop phải im lặng — gọi
      // `SystemChrome.setSystemUIOverlayStyle` trên Linux chỉ tạo nhiễu trong
      // log và không có tác dụng. Khoá bằng số để không ai "sửa" thành gọi bừa.
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      SystemBarsDebug.resetStyleCacheForTest();
      applySystemBarsStyle();
      await Future<void>.delayed(Duration.zero);
      expect(calls, isEmpty);
      debugDefaultTargetPlatformOverride = null;
    });

    test('cùng bề mặt gọi lại ⇒ KHÔNG gửi trùng (builder rebuild liên tục)',
        () async {
      useAndroid();
      await send();
      await send();
      await send();
      expect(calls.length, 1);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('SystemBarStyleScope: mở màn sáng rồi đóng ⇒ quay về nền tối',
        (tester) async {
      useAndroid();
      SystemBarsRegistry
          .add(const SystemBarLayer.uniform(kDefaultSystemBarBackground));
      applySystemBarsStyle();
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.light');

      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: SystemBarStyleScope(
          backgroundArgb: pdfReaderSurroundColorArgb(PdfReaderTheme.day),
          child: const SizedBox(),
        ),
      ));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark',
          reason: 'màn PDF ngày phải đổi icon sang tối ngay khi vào');
      expect(SystemBarsRegistry.depth, 2);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.light',
          reason: 'rời màn sáng mà không trả style = icon tối trên nền tối');
      expect(SystemBarsRegistry.depth, 1);
      // `testWidgets` kiểm biến debug foundation đã về null ngay sau thân ca.
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('PDF ngày: chrome HIỆN ⇒ cả hai thanh theo toolbar; ẨN ⇒ theo canvas',
        (tester) async {
      // Dựng ĐÚNG cặp widget thật của màn PDF: scope khai báo bề mặt theo
      // trạng thái chrome, rồi `ValueNotifier` đổi trạng thái như `_bumpChrome`.
      useAndroid();
      const toolbarArgb = 0xFF0B1B2B;
      final canvas = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      final chromeVisible = ValueNotifier<bool>(true);
      addTearDown(chromeVisible.dispose);

      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder<bool>(
          valueListenable: chromeVisible,
          builder: (context, chrome, _) => SystemBarStyleScope(
            backgroundArgb: canvas,
            topBackgroundArgb: chrome ? toolbarArgb : canvas,
            bottomBackgroundArgb: chrome ? toolbarArgb : canvas,
            child: const SizedBox(),
          ),
        ),
      ));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.light',
          reason: 'chrome hiện ⇒ đỉnh là toolbar tối');
      expect(lastOf()['systemNavigationBarIconBrightness'], 'Brightness.light');
      expect(SystemBarsRegistry.depth, 1, reason: 'đổi trạng thái = THAY lớp');

      chromeVisible.value = false; // chạm nền để ẩn chrome
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark',
          reason: 'chrome ẩn ⇒ đỉnh là canvas ngày (sáng) ⇒ icon tối');
      expect(lastOf()['systemNavigationBarIconBrightness'], 'Brightness.dark');
      expect(SystemBarsRegistry.depth, 1, reason: 'vẫn MỘT lớp, không cộng dồn');
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('route TỐI phủ lên PDF SÁNG rồi pop ⇒ trả lại đúng bề mặt PDF',
        (tester) async {
      // `AiChatScreen` (nền `base` #06121E) push từ `_openSara`: đăng ký lớp
      // thứ hai ⇒ cả hai thanh tối. Pop ⇒ `dispose` gỡ lớp ⇒ quay lại PDF.
      useAndroid();
      final pdfArgb = pdfReaderSurroundColorArgb(PdfReaderTheme.day);
      final chatOpen = ValueNotifier<bool>(false);
      addTearDown(chatOpen.dispose);

      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: SystemBarStyleScope(
          backgroundArgb: pdfArgb,
          child: ValueListenableBuilder<bool>(
            valueListenable: chatOpen,
            builder: (context, open, _) => open
                ? const SystemBarStyleScope(
                    backgroundArgb: 0xFF06121E,
                    child: SizedBox(),
                  )
                : const SizedBox(),
          ),
        ),
      ));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark',
          reason: 'canvas PDF ngày ⇒ icon tối');

      chatOpen.value = true; // push màn chat tối
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.light',
          reason: 'route tối phủ lên ⇒ icon SÁNG, không giữ icon tối của PDF');
      expect(SystemBarsRegistry.depth, 2);

      chatOpen.value = false; // pop
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark',
          reason: 'pop ⇒ quay lại bề mặt PDF, không kẹt nền chat');
      expect(SystemBarsRegistry.depth, 1);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('đổi chủ đề đọc tại chỗ: icon đổi, độ sâu KHÔNG tăng',
        (tester) async {
      // PDF cho đổi theme (day ⇄ sepia ⇄ dark) mà không rời màn. Nếu
      // `didUpdateWidget` quên gỡ đăng ký cũ thì mỗi lần đổi lại chồng thêm
      // một lớp ⇒ rời màn vẫn còn icon tối trên nền tối.
      useAndroid();
      Widget build(PdfReaderTheme theme) => Directionality(
            textDirection: TextDirection.ltr,
            child: SystemBarStyleScope(
              backgroundArgb: pdfReaderSurroundColorArgb(theme),
              child: const SizedBox(),
            ),
          );
      await tester.pumpWidget(build(PdfReaderTheme.day));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark');
      expect(SystemBarsRegistry.depth, 1);

      await tester.pumpWidget(build(PdfReaderTheme.dark));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.light');
      expect(SystemBarsRegistry.depth, 1,
          reason: 'thay đăng ký, không cộng thêm');

      await tester.pumpWidget(build(PdfReaderTheme.sepia));
      await tester.pump();
      expect(lastOf()['statusBarIconBrightness'], 'Brightness.dark');
      expect(SystemBarsRegistry.depth, 1);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
