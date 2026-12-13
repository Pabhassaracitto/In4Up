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
// `DisplayFeature` là kiểu của `dart:ui`, KHÔNG được `package:flutter/material.dart`
// xuất lại ⇒ phải import tường minh, chỉ lấy đúng 3 tên (tránh đụng `Rect`/`Size`).
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/utils/system_insets.dart';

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
    /// Đọc file và cắt hết comment dạng `//` để chỉ quét CODE THẬT — nếu không,
    /// chính comment giải thích cũng sẽ làm test "pass" một cách giả tạo.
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

    testWidgets('viewInset đọc viewPadding, không bị padding=0 che mất',
        (tester) async {
      late double viewInset;
      late double padded;
      await tester.pumpWidget(host(
        const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: 0),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        Builder(builder: (context) {
          viewInset = systemBottomViewInset(context);
          padded = systemBottomInset(context);
          return const SizedBox.shrink();
        }),
      ));
      expect(viewInset, 34,
          reason: 'overlay root/route toàn màn hình vẫn phải thấy thanh cử chỉ');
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

  // ── Quét nguồn: các điểm neo đáy đã sửa KHÔNG được quay lại số cứng ──────
  group('SAFE-EDGE-001 — quét nguồn (neo đáy không hardcode)', () {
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

    test('main: đặt style thanh hệ thống (nền trong suốt, icon sáng)', () {
      final code = codeOnly('lib/main.dart');
      expect(code.contains('SystemChrome.setSystemUIOverlayStyle'), isTrue,
          reason: 'không đặt thì Android 15 tự tô nền đen + icon tự đoán');
      expect(code.contains('systemNavigationBarContrastEnforced'), isTrue,
          reason: 'lớp phủ tương phản mặc định tạo dải xám dưới 3 nút điều hướng');
      expect(code.contains('systemStatusBarContrastEnforced'), isTrue);
      expect(RegExp(r'statusBarIconBrightness:\s*Brightness\.light')
          .hasMatch(code), isTrue);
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
}
