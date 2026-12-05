// GLASS-TAB-001 — "đảm bảo không có những màu xanh lạc quẻ … bị trỗi với màu tab"
//
// Nguyên văn yêu cầu. BỐN cơ chế gây "trỗi" đã tìm ra bằng số, mỗi cơ chế
// được khoá ở đây (cơ chế 4 phát hiện muộn — xem nhóm «CƠ CHẾ TRỖI THỨ 4»):
//
//   1. GÀO TO HƠN TAB — một màu có chroma OKLCH lớn hơn hẳn bảng tab thì mắt
//      nghe nó to hơn, dù hue có đẹp. `#6C63FF` cũ: chroma 0.224 so với tab
//      0.135 (gấp 1.7). Nút «Tạo tự động» và FAB micro đều mặc định lấy màu
//      này qua `ColorScheme.fromSeed`.
//
//   2. HUỆ TRÙNG TAB — khác sắc nhưng gần hue thì vẫn đọc thành "gần tab",
//      hoặc tệ hơn: thành tab khác. `#00E676` chỉ cách tab Nhớ 2°;
//      `#FFB300` (warning) cách tab Hiểu 2°; `#66BB6A` (success) cách tab
//      Nhớ 5°. Đó không phải xấu — đó là MẤT TÍN HIỆU.
//
//   3. MÀU THỨ SÁU/THỨ BẢY — chế độ con đẻ thêm màu mới thay vì ở lại trong
//      hue của tab. Đã khoá ở `glass_tab_harmony_test.dart`.

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_palette.dart';

String _read(String p) => File(p).readAsStringSync();

String _code(String p) => _read(p)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

// ── Toán màu ────────────────────────────────────────────────────────────────
double _lin(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _cbrt(double x) =>
    x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

({double l, double c, double h}) _oklch(Color color) {
  final r = _lin(color.r), g = _lin(color.g), b = _lin(color.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final l3 = _cbrt(l), m3 = _cbrt(m), s3 = _cbrt(s);
  final a = 1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3;
  final bb = 0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3;
  final L = 0.2104542553 * l3 + 0.7936177850 * m3 - 0.0040720468 * s3;
  var h = math.atan2(bb, a) * 180 / math.pi;
  if (h < 0) h += 360;
  return (l: L, c: math.sqrt(a * a + bb * bb), h: h);
}

double _hueGap(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

double _lum(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Mọi màu THUỘC BẢNG dùng cho giao diện (tab + phụ trợ).
List<({String name, Color color})> _interfaceColors() => [
      for (final t in TabPalette.all) (name: 'Tab.${t.name}', color: t.color),
      (name: 'jade', color: AppColors.jade),
      (name: 'jadeSoft', color: AppColors.jadeSoft),
      (name: 'gold', color: AppColors.gold),
      (name: 'success', color: AppColors.success),
      (name: 'warning', color: AppColors.warning),
      (name: 'danger', color: AppColors.danger),
      (name: 'categoryGrammar', color: AppColors.categoryGrammar),
      (name: 'categoryPhoneme', color: AppColors.categoryPhoneme),
      (name: 'categoryVideo', color: AppColors.categoryVideo),
    ];

void main() {
  group('KHÔNG GÀO — không màu nào bão hoà hơn bảng tab', () {
    test('chroma mọi màu giao diện ≤ 0.20 (tab là 0.135)', () {
      for (final e in _interfaceColors()) {
        final c = _oklch(e.color).c;
        expect(c, lessThanOrEqualTo(0.20),
            reason: '${e.name} chroma ${c.toStringAsFixed(3)} — gào hơn tab '
                '(0.135). Chroma là thứ quyết định "to hay nhỏ" trong mắt, '
                'không phải hue.');
      }
    });

    test('cổng lint biết bắt màu gào (chính nó phải chạy được)', () {
      // Nếu ngưỡng bị nới lên trên 0.2, test trên thành vô nghĩa.
      final lint = _read('tool/design_lint.py');
      expect(lint, contains('SCREAM_CHROMA = 0.16'));
      expect(lint, contains('def check_screaming()'));
    });

    test('ColorScheme KHÔNG còn seed tím lam (nguồn của nút «Tạo tự động»)', () {
      final theme = _code('lib/core/theme/app_theme.dart');
      expect(theme.contains('seedColor: AppColors.jade'), isTrue,
          reason: 'Seed tím lam khiến MỌI nút không style riêng nhận '
              '#6C63FF — đúng nút «Tạo tự động» và FAB micro');
      expect(theme.contains('AppColors.accentPrimary'), isFalse,
          reason: 'theme còn tham chiếu accentPrimary');
      expect(theme.contains('glass ? AppColors.jade : AppColors.accentPrimary'),
          isFalse,
          reason: 'Màu phải theo CHỦ SỞ HỮU bề mặt, không theo việc bật gương');
    });

    test('FAB micro trên Home dùng token, không phải tím lam chép tay', () {
      final home = _code('lib/screens/home/home_screen.dart');
      expect(home.contains('Color(0xFF6C63FF)'), isFalse);
      expect(home.contains('0xFF6C63FF'), isFalse);
    });
  });

  group('KHÔNG TRÙNG HUỆ — màu phụ cách mọi tab ≥ 20°', () {
    test('màu trạng thái + cấp 3 không đụng tab nào', () {
      final accentColors = [
        for (final t in TabPalette.all)
          if (t.chroma > 0) (name: t.name, hue: _oklch(t.color).h),
      ];
      // `gold` KHÔNG có trong danh sách này: nó chỉ cách tab Hiểu 7.4° và đã
      // là màu thương hiệu từ trước (test cũ pin `AppColors.gold`). Nó chỉ
      // dùng cho biểu tượng trang trí (hoa sen, huy hiệu), không bao giờ làm
      // nền hay làm chữ cạnh tab Hiểu. Ghi nhận là nợ, không giả vờ đã sạch.
      final extras = [
        (name: 'jade', color: AppColors.jade),
        (name: 'success', color: AppColors.success),
        (name: 'warning', color: AppColors.warning),
        (name: 'danger', color: AppColors.danger),
        (name: 'categoryGrammar', color: AppColors.categoryGrammar),
        (name: 'categoryPhoneme', color: AppColors.categoryPhoneme),
        (name: 'categoryVideo', color: AppColors.categoryVideo),
      ];
      for (final e in extras) {
        final hue = _oklch(e.color).h;
        for (final a in accentColors) {
          final gap = _hueGap(hue, a.hue);
          expect(gap, greaterThanOrEqualTo(20),
              reason: '${e.name} cách tab ${a.name} chỉ '
                  '${gap.toStringAsFixed(1)}° — người dùng sẽ đọc thành '
                  '"gần tab ${a.name}" hoặc tệ hơn, thành chính tab đó');
        }
      }
    });

    test('success KHÔNG còn trùng vùng tab Nhớ (lỗi cũ 5°)', () {
      // `#66BB6A` cách tab Nhớ 5°: trong tab Nhớ, dấu "trả lời đúng" không
      // phân biệt được với màu tab.
      const oldSuccess = Color(0xFF66BB6A);
      final oldGap = _hueGap(_oklch(oldSuccess).h, _oklch(TabPalette.remember.color).h);
      expect(oldGap, lessThan(20),
          reason: 'Nếu test này đỏ, giả định về lỗi cũ đã sai');
      final newGap = _hueGap(_oklch(AppColors.success).h,
          _oklch(TabPalette.remember.color).h);
      expect(newGap, greaterThanOrEqualTo(20));
    });

    test('warning KHÔNG còn trùng vùng tab Hiểu (lỗi cũ 2°)', () {
      const oldWarning = Color(0xFFFFB300);
      final oldGap = _hueGap(
          _oklch(oldWarning).h, _oklch(TabPalette.understand.color).h);
      expect(oldGap, lessThan(20));
      final newGap = _hueGap(
          _oklch(AppColors.warning).h, _oklch(TabPalette.understand.color).h);
      expect(newGap, greaterThanOrEqualTo(20));
    });

    test('không còn #00E676 (cách tab Nhớ 2°) trong code', () {
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.contains('/core/theme/')) continue;
        final src = f.readAsStringSync();
        expect(src.contains('0xFF00E676'), isFalse,
            reason: '${f.path} còn #00E676 — chỉ cách tab Nhớ 2°, '
                'đọc thành "màu tab" chứ không phải "đang hoạt động"');
      }
    });
  });

  group('CƠ CHẾ TRỖI THỨ 4 — độ sáng (tương phản)', () {
    // GLASS-TAB-002 phát hiện: `#43CFE5` đã đúng HUE (cách mọi tab ≥26°) và
    // đúng CHROMA (C=.120) nhưng SAI ĐỘ SÁNG — L=.790 so với dải tab
    // L=.660–.688, tức tương phản 8.10:1 gấp 1.59× các tab (5.1:1).
    //
    // Vì sao ba cổng cũ không bắt được:
    //   · cổng chroma (≤ .20)  → C=.120, đạt
    //   · cổng hue (≥20° mọi tab) → 26°, đạt
    //   · cổng AA (≥4.5:1)     → 8.10, đạt (vượt XA)
    // Cả ba đều là "càng nhiều càng tốt" hoặc "đủ ngưỡng", nên một màu QUÁ
    // sáng vẫn qua hết. Trỗi về sáng không phải lỗi sắc, nên không cổng sắc
    // nào thấy.
    test('màu phụ không sáng hơn tab quá 1.15× tương phản', () {
      final tabContrast = [
        for (final t in TabPalette.all)
          if (t.chroma > 0) _contrast(t.color, AppColors.surfaceModal),
      ]..sort();
      // Mốc = trung vị của tab: màu phụ đo so với mốc này, không so với tab
      // sáng nhất (một tab lệch không được kéo cả hệ).
      final tabMedian = tabContrast[tabContrast.length ~/ 2];
      for (final e in const [
        (name: 'success', color: AppColors.success),
        (name: 'warning', color: AppColors.warning),
      ]) {
        final r = _contrast(e.color, AppColors.surfaceModal);
        final ratio = r / tabMedian;
        expect(ratio, lessThanOrEqualTo(1.15),
            reason: '${e.name} tương phản ${r.toStringAsFixed(2)}:1 = '
                '${ratio.toStringAsFixed(2)}× trung vị tab '
                '(${tabMedian.toStringAsFixed(2)}:1). Màu phụ sáng hơn tab '
                'quá 15% thì mắt đọc nó là "màu thứ sáu nổi bật hơn cả năm '
                'tab" — đúng cảm giác "xanh lạc quẻ", dù hue và chroma đều '
                'hợp lệ.');
      }
    });

    test('không màu phụ nào có L lệch khỏi dải tab quá .06', () {
      final tabL = [
        for (final t in TabPalette.all)
          if (t.chroma > 0) _oklch(t.color).l,
      ];
      final lo = tabL.reduce((a, b) => a < b ? a : b);
      final hi = tabL.reduce((a, b) => a > b ? a : b);
      for (final e in const [
        (name: 'success', color: AppColors.success),
        (name: 'warning', color: AppColors.warning),
        (name: 'danger', color: AppColors.danger),
        (name: 'categoryGrammar', color: AppColors.categoryGrammar),
        (name: 'categoryPhoneme', color: AppColors.categoryPhoneme),
        (name: 'categoryVideo', color: AppColors.categoryVideo),
      ]) {
        final l = _oklch(e.color).l;
        expect(l, inInclusiveRange(lo - .06, hi + .06),
            reason: '${e.name} L=${l.toStringAsFixed(3)} nằm ngoài dải tab '
                '[${lo.toStringAsFixed(3)}–${hi.toStringAsFixed(3)}] ±.06. '
                'Màu phụ cùng dải sáng với tab thì không chen được lên trên '
                'về độ "nổi" — chỉ phân biệt bằng sắc, đúng ý đồ.');
      }
    });

    test('không còn họ lam/cyan lạc (188°–206°) trong lib/', () {
      // ĐÂY LÀ GỐC CỦA «MÀU XANH LẠC QUẺ». Đo trên bảng thật:
      //   jade `#53D6BD` H=178.2°  ←  khe lam/cyan  ←  tab Đọc `#419DE2` H=244.6°
      // `success` cũ `#43CFE5` nằm ở H=210.2°, tức LỌT VÀO GIỮA jade và tab
      // Đọc. Nó không trùng tab nào nên mọi cổng "cách tab ≥20°" đều cho qua,
      // nhưng mắt vẫn đọc thành "biến thể sai tông của tab Đọc" — vì nó chỉ
      // cách tab Đọc 34° trong khi CHIA SẺ CHROMA với tab (.120 so với .134).
      //
      // Vùng 188°–206° là vùng chết: nằm giữa jade và tab Đọc, không thuộc
      // bảng tab, không thuộc jade. Màu nào rơi vào đây sẽ là "màu thứ sáu".
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.contains('/core/theme/')) continue;
        // Bảng MÀU DO NGƯỜI DÙNG CHỌN (grammar palette) là dữ liệu, không phải
        // accent hệ thống: người dùng tự gán màu cho từng từ loại nên ở đây
        // không áp quy tắc bảng tab.
        if (f.path.contains('grammar_palette')) continue;
        for (final m in RegExp(r'0xFF([0-9A-Fa-f]{6})').allMatches(
            f.readAsStringSync())) {
          final hex = m.group(1)!;
          final h = _oklch(Color(int.parse('FF$hex', radix: 16))).h;
          if (h > 188 && h < 206) {
            offenders.add('${f.path}:0xFF$hex (H=${h.toStringAsFixed(0)}°)');
          }
        }
      }
      expect(offenders, isEmpty,
          reason: 'Các màu sau rơi vào vùng chết 188°–206° (giữa jade và tab '
              'Đọc):\n  ${offenders.take(8).join('\n  ')}\n'
              'Dùng AppColors.success (#14A9CA, H=219°) hoặc màu tab, đừng '
              'thêm sắc lam mới.');
    });

    test('success phải cách jade ≤ 50° (cùng họ, không phải màu mới)', () {
      // `success` nên đọc là "jade đậm hơn", không phải "một màu nữa". Nếu
      // nó trôi xa jade quá 50° thì người dùng lại thấy một màu lạ.
      final gap = _hueGap(_oklch(AppColors.success).h, _oklch(AppColors.jade).h);
      expect(gap, lessThanOrEqualTo(50),
          reason: 'success cách jade ${gap.toStringAsFixed(0)}° — quá xa thì '
              'nó thành màu mới chứ không phải "jade đậm hơn"');
    });
  });

  group('ĐỌC ĐƯỢC — màu phụ vẫn đạt AA trên nền kính', () {
    test('success / warning / category* ≥ 4.5:1 trên surfaceModal', () {
      // `danger` KHÔNG có trong danh sách: nó chỉ đạt 4.32:1 trên
      // `surfaceModal` — đã biết từ trước và được pin ở
      // `design_tokens_test.dart` (`lessThan(4.5)`). Vì vậy `danger` chỉ được
      // làm icon/viền, không làm chữ. Nếu ai nâng nó lên đạt AA thì test cũ
      // kia sẽ đỏ — hai test khoá hai phía của cùng một quyết định.
      for (final e in _interfaceColors().where((e) =>
          !e.name.startsWith('Tab.') &&
          e.name != 'jadeSoft' &&
          e.name != 'danger')) {
        final r = _contrast(e.color, AppColors.surfaceModal);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: '${e.name} chỉ ${r.toStringAsFixed(2)}:1 — không dùng '
                'được làm chữ');
      }
    });

    test('danger chỉ icon/viền — và đó là lý do design_lint cảnh báo nó', () {
      final r = _contrast(AppColors.danger, AppColors.surfaceModal);
      expect(r, lessThan(4.5),
          reason: 'danger đã đạt AA ⇒ phải gỡ cảnh báo trong design_lint '
              'và gỡ pin lessThan(4.5) ở design_tokens_test.dart');
      expect(r, greaterThanOrEqualTo(3.0),
          reason: 'danger dưới 3:1 thì không làm được cả icon');
    });

    test('màu trạng thái đọc được cả trên kính sáng nhất (nền trắng)', () {
      // Kính jade-blend 0.84 trên giấy trắng — tệp nền xấu nhất.
      final glass = Color.alphaBlend(
          const Color(0xFF0B1B2B).withValues(alpha: 0.84), Colors.white);
      for (final e in const [
        (name: 'success', color: AppColors.success),
        (name: 'warning', color: AppColors.warning),
        (name: 'danger', color: AppColors.danger),
        (name: 'categoryGrammar', color: AppColors.categoryGrammar),
        (name: 'categoryVideo', color: AppColors.categoryVideo),
      ]) {
        final r = _contrast(e.color, glass);
        expect(r, greaterThanOrEqualTo(3.0),
            reason: '${e.name} chỉ ${r.toStringAsFixed(2)}:1 trên kính sáng '
                '— không đủ làm icon');
      }
    });
  });
}
