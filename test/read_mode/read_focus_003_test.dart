// test/read_mode/read_focus_003_test.dart
//
// READ-FOCUS-003 — «Một dòng» phải là chế độ TẬP TRUNG thật + nút chuyển câu
// xuống 1/3 dưới màn hình.
//
// Trước khi sửa (số đo trong thư giao việc):
//   * `singleLineMode` chỉ làm `shouldAutoFollowPlayback` trả `false` — không
//     đổi cỡ chữ, không đổi tương phản;
//   * dòng hiện tại: nền alpha 0.08, viền 0.25;
//   * hai `IconButton` «Trước / Sau» nằm TRÊN dòng đang đọc (xa ngón cái trên
//     tablet).
//
// Test này giữ 4 thứ khỏi bị lùi:
//   1. SỐ ĐO (thuần Dart): dòng đang đọc 1.6× cỡ chữ; dòng phụ không bị alpha
//      toàn hàng làm mất tương phản; nền ≥0.18, viền ≥0.5; ngoài Focus không đổi.
//   2. VỊ TRÍ / KÍCH THƯỚC THẬT (widget test): hai nút cao 56 dp (≥48) và nằm
//      trong 1/3 dưới màn hình khi dải nút ở đáy vùng đọc.
//   3. NÚT BẤM ĐƯỢC: bấm «Câu sau» gọi callback; ở đầu/cuối thì nút khoá.
//   4. DÂY NỐI (source-scan): màn Đọc dùng `ReadFocusView` cho nhánh «Một
//      dòng», và tầng dòng vẫn đi qua `WordTapPlainText` (chạm từ để tra không
//      bị mất khi thêm chế độ tập trung).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/services/ipa_styling.dart';
import 'package:in4up/screens/read_mode/services/read_focus_policy.dart';
import 'package:in4up/screens/read_mode/widgets/read_focus_sentence_nav.dart';

import 'read_focus_playback_regression_suite.dart'
    as playback_regression;

void main() {
  // Bắt buộc: file này TRỘN `test()` thuần với `testWidgets()`. Thiếu binding thì
  // `setSurfaceSize`/`pumpWidget` ném "Binding has not yet been initialized" — đúng
  // lỗi làm Agent F tests đỏ ở CI lần đầu 2 test này được chạy.
  TestWidgetsFlutterBinding.ensureInitialized();
  group('readFocusTextSpec — số đo dòng đang đọc vs dòng khác', () {
    const base = 18.0;

    test('dòng đang đọc ≥ 1.6× cỡ chữ người dùng đặt', () {
      final spec = readFocusTextSpec(
        baseFontSize: base,
        focusMode: true,
        isCurrent: true,
      );
      expect(spec.fontSize, greaterThanOrEqualTo(base * 1.6));
      expect(spec.opacity, 1, reason: 'dòng chính không được mờ');
    });

    test('dòng phụ giữ opacity 1 và cỡ thường để bảo toàn tương phản', () {
      final spec = readFocusTextSpec(
        baseFontSize: base,
        focusMode: true,
        isCurrent: false,
      );
      expect(spec.fontSize, base);
      expect(
        spec.opacity,
        1,
        reason: 'alpha toàn hàng hạ chữ đã cân màu xuống dưới WCAG AA',
      );
    });

    test('dòng chính phải TO HƠN HẲN dòng khác (đây là điều owner phàn nàn)',
        () {
      final current = readFocusTextSpec(
        baseFontSize: base,
        focusMode: true,
        isCurrent: true,
      );
      final other = readFocusTextSpec(
        baseFontSize: base,
        focusMode: true,
        isCurrent: false,
      );
      expect(current.fontSize / other.fontSize, greaterThanOrEqualTo(1.6));
    });

    test('NGOÀI chế độ tập trung: cỡ chữ và độ mờ y như cũ (không hồi quy)',
        () {
      for (final isCurrent in <bool>[true, false]) {
        final spec = readFocusTextSpec(
          baseFontSize: base,
          focusMode: false,
          isCurrent: isCurrent,
        );
        expect(spec.fontSize, base, reason: 'danh sách thường không được đổi');
        expect(spec.opacity, 1);
      }
    });

    test('cỡ chữ lớn của người dùng vẫn được nhân đúng tỉ lệ (không bị trần)',
        () {
      final spec = readFocusTextSpec(
        baseFontSize: 40,
        focusMode: true,
        isCurrent: true,
      );
      expect(spec.fontSize, closeTo(64, 1e-9));
    });
  });

  group('Focus opacity — giữ tương phản trên nền đọc', () {
    for (final background in ReadBackground.values) {
      for (final brightness in Brightness.values) {
        test('${background.name}/${brightness.name} keeps AA after focus style',
            () {
          final palette = ReadBackgroundPalette.resolve(
            background,
            systemBrightness: brightness,
            seed: Colors.blue,
          )!;
          for (final isCurrent in <bool>[false, true]) {
            final spec = readFocusTextSpec(
              baseFontSize: 18,
              focusMode: true,
              isCurrent: isCurrent,
            );
            final surface = isCurrent
                ? Color.alphaBlend(
                    TabPalette.read.color.withValues(
                      alpha: readFocusEmphasis.backgroundAlpha,
                    ),
                    palette.surface,
                  )
                : palette.surface;
            for (final foreground in <Color>[
              palette.text,
              Colors.white,
              Colors.grey[400]!,
              TabPalette.read.color,
              IpaStyling.baseIpaColor.withValues(alpha: 0.8),
            ]) {
              final paletteSafe = palette.readable(foreground, on: surface);
              final rendered = Color.alphaBlend(
                paletteSafe.withValues(alpha: spec.opacity),
                surface,
              );
              expect(
                ReadBackgroundPalette.contrast(rendered, surface),
                greaterThanOrEqualTo(4.5),
                reason: 'focus opacity must not attenuate palette-safe text '
                    'on ${background.name}/${brightness.name}',
              );
            }
          }
        });
      }
    }
  });

  group('readFocusEmphasis — nền/viền dòng chính phải rõ hơn hẳn bản cũ', () {
    test('nền alpha ≥ 0.18 (bản cũ 0.08)', () {
      expect(readFocusEmphasis.backgroundAlpha, greaterThanOrEqualTo(0.18));
    });

    test('viền alpha ≥ 0.5 (bản cũ 0.25) và dày hơn dòng thường', () {
      expect(readFocusEmphasis.borderAlpha, greaterThanOrEqualTo(0.5));
      expect(readFocusEmphasis.borderWidth, greaterThan(1.0));
    });
  });

  group('vùng chạm nút chuyển câu', () {
    test('cạnh nút ≥ 48 dp (Material) và ≥ 48 dp cả hai chiều', () {
      expect(readFocusNavButtonSize, greaterThanOrEqualTo(48));
      expect(readFocusMinTouchTarget, greaterThanOrEqualTo(48));
    });

    test('isInBottomThird: đỉnh nút phải nằm dưới mốc 2/3', () {
      expect(isInBottomThird(top: 700, height: 900), isTrue);
      expect(isInBottomThird(top: 500, height: 900), isFalse);
      expect(isInBottomThird(top: 0, height: 0), isFalse);
    });

    test('isVerticallyCentered: dòng chính ở giữa, không sát đáy', () {
      expect(
        isVerticallyCentered(lineCenter: 450, viewportHeight: 900),
        isTrue,
      );
      expect(
        isVerticallyCentered(lineCenter: 820, viewportHeight: 900),
        isFalse,
        reason: 'dòng sát đáy là đúng lỗi cũ',
      );
    });
  });

  group('ReadFocusSentenceNav — widget thật', () {
    Future<void> pumpNav(
      WidgetTester tester, {
      required int index,
      required int lineCount,
      VoidCallback? onPrevious,
      VoidCallback? onNext,
    }) async {
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                // Giữ chỗ cho vùng đọc — dải nút nằm ở ĐÁY, đúng như
                // `ReadFocusView` dựng.
                const Expanded(child: SizedBox.shrink()),
                ReadFocusSentenceNav(
                  index: index,
                  lineCount: lineCount,
                  onPrevious: onPrevious,
                  onNext: onNext,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hai nút nằm trong 1/3 dưới màn hình', (tester) async {
      await pumpNav(tester, index: 3, lineCount: 10);
      final screen = tester.getSize(find.byType(Scaffold));
      for (final key in <Key>[
        ReadFocusSentenceNav.previousKey,
        ReadFocusSentenceNav.nextKey,
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(
          isInBottomThird(top: rect.top, height: screen.height),
          isTrue,
          reason: 'nút $key ở top=${rect.top} / ${screen.height} — '
              'phải nằm dưới mốc ${screen.height * 2 / 3}',
        );
      }
    });

    testWidgets('mỗi nút cao ≥ 48 dp', (tester) async {
      await pumpNav(tester, index: 3, lineCount: 10);
      for (final key in <Key>[
        ReadFocusSentenceNav.previousKey,
        ReadFocusSentenceNav.nextKey,
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.height, greaterThanOrEqualTo(readFocusMinTouchTarget));
      }
    });

    testWidgets('bấm «Câu sau» gọi callback, «Câu trước» cũng vậy',
        (tester) async {
      var prev = 0;
      var next = 0;
      await pumpNav(
        tester,
        index: 3,
        lineCount: 10,
        onPrevious: () => prev++,
        onNext: () => next++,
      );
      await tester.tap(find.byKey(ReadFocusSentenceNav.nextKey));
      await tester.tap(find.byKey(ReadFocusSentenceNav.previousKey));
      await tester.pump();
      expect(next, 1);
      expect(prev, 1);
    });

    testWidgets('nút khoá theo callback bên gọi truyền — null ⇒ khoá',
        (tester) async {
      // `ReadFocusSentenceNav` KHÔNG tự suy ra khoá từ `index`/`lineCount`:
      // `onPrevious`/`onNext` là `VoidCallback?` do bên gọi (ReadFocusView) quyết
      // định. Vì vậy ca này phải nói RÕ callback, không thể chỉ truyền index.
      //
      // ⚠️ Bản đầu của test này gọi `pumpNav(index: 0)` rồi kỳ vọng
      // `onNext isNotNull` — SAI: `pumpNav` mặc định truyền `null` cho cả hai
      // callback, nên `onPressed` là null và assert đỏ
      // (`Expected: not null / Actual: <null>`, CI 2026-12-10).
      // Test sai, code đúng — sửa test, giữ nguyên widget.
      await pumpNav(
        tester,
        index: 0,
        lineCount: 10,
        onPrevious: null,          // đầu dòng ⇒ khoá «Câu trước»
        onNext: () {},             // còn câu sau ⇒ bấm được
      );
      TextButton buttonOf(Key key) => tester.widget<TextButton>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(TextButton),
            ),
          );
      expect(buttonOf(ReadFocusSentenceNav.previousKey).onPressed, isNull);
      expect(buttonOf(ReadFocusSentenceNav.nextKey).onPressed, isNotNull);

      // Ca ngược: ở dòng CUỐI thì «Câu sau» khoá.
      await pumpNav(
        tester,
        index: 9,
        lineCount: 10,
        onPrevious: () {},
        onNext: null,
      );
      expect(buttonOf(ReadFocusSentenceNav.previousKey).onPressed, isNotNull);
      expect(buttonOf(ReadFocusSentenceNav.nextKey).onPressed, isNull);
    });

    testWidgets('chỉ số «dòng / tổng» hiện đúng', (tester) async {
      await pumpNav(tester, index: 2, lineCount: 7);
      expect(find.text('3 / 7'), findsOneWidget);
    });
  });

  group('dây nối — source-scan (chống lùi khi ai đó sửa tay)', () {
    String read(String path) => File(path).readAsStringSync();

    test('nhánh «Một dòng» của màn Đọc dùng ReadFocusView', () {
      final screen = read('lib/screens/read_mode/read_mode_screen.dart');
      expect(screen.contains("import 'widgets/read_focus_view.dart';"), isTrue);
      final start = screen.indexOf('if (_controller.singleLineMode) {');
      final end = screen.indexOf('return NotificationListener<ScrollNotification>(');
      expect(start, greaterThan(0));
      final branch = screen.substring(start, end);
      expect(branch.contains('ReadFocusView()'), isTrue);
      expect(branch.contains('IconButton('),
          isFalse,
          reason: 'nút chuyển câu cũ (IconButton ở TRÊN) phải biến mất');
    });

    test('tầng dòng dùng số đo tập trung + vẫn đi qua WordTapPlainText', () {
      final line = read('lib/screens/read_mode/widgets/text_line_widget.dart');
      expect(line.contains('readFocusTextSpec('), isTrue);
      expect(line.contains('readFocusEmphasis.backgroundAlpha'), isTrue);
      expect(line.contains('readFocusEmphasis.borderAlpha'), isTrue);
      expect(line.contains('WordTapPlainText('), isTrue,
          reason: 'chạm từ để tra KHÔNG được mất khi thêm chế độ tập trung');
      expect(line.contains('this.focusMode = false'), isTrue,
          reason: 'mặc định phải tắt ⇒ danh sách thường không hồi quy');
    });

    test('chế độ tập trung đưa dòng chính về giữa (alignment 0.5)', () {
      final view = read('lib/screens/read_mode/widgets/read_focus_view.dart');
      expect(view.contains('alignment: 0.5'), isTrue);
      expect(view.contains('Opacity'), isFalse,
          reason: 'Opacity nằm ở tầng dòng (text_line_widget), không ở đây');
    });
  });

  // This file is already executed by the focused Agent F CI lane, so register
  // the playback/cursor regression here as well.
  group('READ-FOCUS-FIX-001 playback regression', () {
    playback_regression.registerReadFocusPlaybackRegressionTests();
  });
}
