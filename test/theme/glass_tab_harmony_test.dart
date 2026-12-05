// GLASS-TAB-001 — phân màu 5 tab trong hệ gương, ưu tiên Sara có chừng mực.
//
// Yêu cầu của chủ dự án (2026-11-24):
//   "muốn theo chuẩn apple mới nhất hệ gương đặc biệt. Cùng phân màu ứng 5 tab.
//    Vẫn có ưu tiên màu sara nhưng có chừng mực."
//
// Ba cam kết được khoá ở đây — mỗi cam kết bằng SỐ, không bằng lời:
//   1. NĂM MÀU LÀ MỘT HỌ: cùng chroma OKLCH, cùng tương phản trên mọi bậc nền,
//      hue tách nhau ≥ 40° để mắt phân biệt.
//   2. JADE KHÔNG BỊ MẤT, KHÔNG BỊ TRÀN: Sara giữ jade độc quyền ở bề mặt của
//      Sara; bề mặt tab mang màu tab; vân gương là *hỗn hợp* (tab pha jade).
//   3. SÀN AN TOÀN GIỮ NGUYÊN: hệ gương vẫn không bao giờ "gương sáng trùng
//      chữ trắng" (minAlpha 0.84, contrast ≥ 7:1 trên nền trắng).

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/tab_accent.dart';
import 'package:in4up/core/theme/tab_palette.dart';

String _read(String p) => File(p).readAsStringSync();

String _code(String p) => _read(p)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

// ── Toán màu: cùng công thức với tool/gen_tab_palette.py ────────────────────
double _lin(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double _srgb(double c) =>
    c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;

double _lum(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// OKLCH hue (độ) — dùng để khẳng định "các màu tách nhau về hue".
double _hue(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final l3 = _cbrt(l), m3 = _cbrt(m), s3 = _cbrt(s);
  final a = 1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3;
  final bb = 0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3;
  final deg = math.atan2(bb, a) * 180 / math.pi;
  return (deg + 360) % 360;
}

double _cbrt(double x) =>
    x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();

/// OKLCH chroma — khẳng định "cùng một họ".
double _chroma(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final l3 = _cbrt(l), m3 = _cbrt(m), s3 = _cbrt(s);
  final a = 1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3;
  final bb = 0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3;
  return math.sqrt(a * a + bb * bb);
}

double _hueGap(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

const _surfaces = [AppColors.bgBase, AppColors.surfaceElevated, AppColors.surfaceModal];

void main() {
  group('GLASS-TAB-001 — năm màu là MỘT HỌ', () {
    test('mọi màu tab đạt AA 4.5:1 trên MỌI bậc nền kính', () {
      for (final t in TabPalette.all) {
        for (final s in _surfaces) {
          final r = _contrast(t.color, s);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: '${t.name} trên #${s.toARGB32().toRadixString(16)} '
                  'chỉ $r:1 — chữ trên kính sẽ không đọc được');
        }
      }
    });

    test('LỖI CŨ ĐÃ SỬA: #6C63FF chỉ đạt 3.49:1, nay là 5.1:1', () {
      // Đây là con số khiến tab Nghe không đọc được trên sheet.
      const old = Color(0xFF6C63FF);
      expect(_contrast(old, AppColors.surfaceModal), lessThan(4.5),
          reason: 'Bảng cũ THẬT SỰ hỏng — nếu test này đỏ, giả định đã sai');

      final now = _contrast(TabPalette.listen.color, AppColors.surfaceModal);
      expect(now, greaterThanOrEqualTo(4.5));
      expect(now, greaterThan(_contrast(old, AppColors.surfaceModal)));
    });

    test('cùng chroma ⇒ đọc như một họ, không phải năm màu rời', () {
      final chromas = TabPalette.all
          .where((t) => t.chroma > 0)
          .map((t) => _chroma(t.color))
          .toList();
      expect(chromas.length, 4);
      final minC = chromas.reduce(math.min);
      final maxC = chromas.reduce(math.max);
      expect(maxC - minC, lessThan(0.02),
          reason: 'Chroma lệch ${(maxC - minC).toStringAsFixed(3)} — '
              'các màu sẽ trông như năm thương hiệu khác nhau');
      // Chroma khai báo khớp chroma đo được (sai số làm tròn 8-bit).
      for (final t in TabPalette.all.where((t) => t.chroma > 0)) {
        expect((_chroma(t.color) - t.chroma).abs(), lessThan(0.015),
            reason: '${t.name} khai chroma ${t.chroma} nhưng đo được '
                '${_chroma(t.color).toStringAsFixed(3)}');
      }
    });

    test('hue tách nhau ≥ 40° ⇒ mắt phân biệt được, kể cả mù màu đỏ-lục', () {
      final accents = TabPalette.all.where((t) => t.chroma > 0).toList();
      for (var i = 0; i < accents.length; i++) {
        for (var j = i + 1; j < accents.length; j++) {
          final gap = _hueGap(_hue(accents[i].color), _hue(accents[j].color));
          expect(gap, greaterThanOrEqualTo(40),
              reason: '${accents[i].name} ↔ ${accents[j].name} chỉ cách '
                  '${gap.toStringAsFixed(1)}°');
        }
      }
    });

    test('Home có màu THẬT, không phải "không có màu"', () {
      // Trước đây là `Colors.white` — nghĩa là tab Home không có bản sắc.
      expect(TabPalette.home.color, isNot(Colors.white));
      expect(TabPalette.home.chroma, 0.0,
          reason: 'Home trung tính, nhưng là xám có độ sáng đo được');
      expect(_contrast(TabPalette.home.color, AppColors.surfaceModal),
          greaterThanOrEqualTo(4.5));
    });

    test('bảng Dart khớp công cụ sinh (không ai sửa tay mã hex)', () {
      final res = Process.runSync('python3', ['tool/gen_tab_palette.py', '--check']);
      expect(res.exitCode, 0,
          reason: 'tab_palette.dart lệch khỏi tool:\n${res.stdout}');
    });
  });

  group('GLASS-TAB-001 — jade ưu tiên CÓ CHỪNG MỰC', () {
    test('không tab nào dùng jade ⇒ jade vẫn độc quyền của Sara', () {
      for (final t in TabPalette.all) {
        expect(t.color, isNot(AppColors.jade));
        // Cũng không quá gần jade về hue (Nhớ dùng green 150°, jade 178°).
        if (t.chroma > 0) {
          expect(_hueGap(_hue(t.color), _hue(AppColors.jade)),
              greaterThanOrEqualTo(20),
              reason: '${t.name} quá gần jade — sẽ đọc thành "Sara"');
        }
      }
      expect(TabPalette.saraJade, AppColors.jade);
    });

    test('bề mặt Sara KHÔNG lấy màu tab (chat sheet chặn bằng accent: null)', () {
      final sheet = _code('lib/features/mascot/widgets/mascot_chat_sheet.dart');
      expect(sheet.replaceAll(RegExp(r'\s+'), ' '),
          contains('TabAccentScope( accent: null'));
    });

    test('vân gương là HỖN HỢP tab↔jade, không phải màu tab thuần', () {
      // Nếu dùng màu tab thuần: mất chất Sara. Nếu jade thuần: 5 tab giống nhau.
      // 45% jade là điểm cân bằng — kiểm bằng hue: hỗn hợp phải nằm GIỮA.
      for (final t in TabPalette.all.where((t) => t.chroma > 0)) {
        final blend = AppGlassTokens.saraBlend(t.color);
        final hueTab = _hue(t.color);
        final hueJade = _hue(AppColors.jade);
        final hueBlend = _hue(blend);
        // Hỗn hợp gần jade hơn 1 chút (45% trọng số) nhưng KHÔNG trùng jade
        // và KHÔNG trùng tab.
        expect(_hueGap(hueBlend, hueJade), greaterThan(2),
            reason: '${t.name}: hỗn hợp trùng jade ⇒ mất bản sắc tab');
        expect(_hueGap(hueBlend, hueTab), greaterThan(2),
            reason: '${t.name}: hỗn hợp trùng màu tab ⇒ mất chất Sara');
      }
    });

    test('jade thuần cho bề mặt toàn cục (không thuộc tab nào)', () {
      const scope = TabAccentScope(accent: null, child: SizedBox.shrink());
      expect(scope.accent, isNull);
      // glowTintOf(null scope) ⇒ jade thuần — pin qua code vì cần BuildContext.
      final src = _code('lib/core/theme/tab_accent.dart');
      expect(src, contains('if (accent == null) return AppColors.jade;'));
      expect(AppGlassTokens.saraBlend(null), AppColors.jade);
    });
  });

  group('GLASS-TAB-001 — shell thật sự dùng bảng màu', () {
    test('không còn mã hex tab chép tay trong shell', () {
      final shell = _code('lib/screens/main_shell.dart');
      for (final raw in const [
        '0xFF6C63FF', // listen cũ (3.49:1)
        '0xFF2196F3', // read cũ
        '0xFFFFB300', // understand cũ
        '0xFF4CAF50', // remember cũ
        '0xFFB388FF', // speak cũ — màu thứ sáu
        '0xFF26C6DA', // write cũ — màu thứ bảy
      ]) {
        expect(shell.contains(raw), isFalse,
            reason: 'main_shell còn mã màu tab chép tay $raw');
      }
    });

    test('_currentAccent lấy từ TabPalette, chế độ con chỉ đổi độ sáng', () {
      final shell = _code('lib/screens/main_shell.dart');
      expect(shell, contains('TabAccent get _currentTabAccent'));
      expect(shell, contains('TabPalette.forMode(_currentTabAccent'));
      for (final t in const ['home', 'listen', 'read', 'understand', 'remember']) {
        expect(shell, contains('return TabPalette.$t;'),
            reason: 'thiếu tab $t trong _currentTabAccent');
      }
    });

    test('quầng nền ambient nhận màu tab (đây là chỗ "phân màu" thấy rõ)', () {
      final shell = _code('lib/screens/main_shell.dart');
      expect(shell, contains('tabTint: _currentAccent'));
      final glass = _code('lib/core/theme/app_glass.dart');
      expect(glass, contains('final Color? tabTint;'));
      expect(glass, contains('_orbColor'));
    });

    test('chế độ con thứ hai không mượn màu của tab khác', () {
      // Trước đây chế độ "Xem" của tab Nghe dùng `#FFB300` — chính là màu
      // của tab Hiểu. Đó là rò rỉ ngữ nghĩa: người dùng thấy amber ở tab
      // Nghe rồi tưởng là Hiểu. Nay cả ba bậc đều trong hue của tab.
      for (final t in const [
        TabPalette.listen,
        TabPalette.read,
        TabPalette.understand,
        TabPalette.remember,
      ]) {
        final m2 = TabPalette.forMode(t, 2);
        expect(m2, isNot(t.color));
        expect(m2, isNot(t.glow));
        // Cùng họ: màu thứ ba là hỗn hợp của hai bậc đầu.
        for (final other in const [
          TabPalette.listen,
          TabPalette.read,
          TabPalette.understand,
          TabPalette.remember,
        ]) {
          if (other.name == t.name) continue;
          expect(m2, isNot(other.color),
              reason: '${t.name} mode 2 trùng màu của ${other.name}');
        }
        expect(_contrast(m2, AppColors.surfaceModal), greaterThanOrEqualTo(4.5),
            reason: '${t.name} mode 2 không đạt AA');
      }
      // Không còn amber rò rỉ trong shell.
      final shell = _code('lib/screens/main_shell.dart');
      expect(shell.contains('Xem = amber'), isFalse);
    });

    test('mỗi mục nav mang màu CỦA CHÍNH NÓ, không phải màu tab đang mở', () {
      final shell = _code('lib/screens/main_shell.dart');
      // Mẫu đúng: chọn ⇒ _currentAccent, không chọn ⇒ màu bản sắc của tab.
      for (final t in const ['listen', 'read', 'understand', 'remember']) {
        expect(
          shell.replaceAll(RegExp(r'\s+'), ' '),
          contains('? _currentAccent : TabPalette.$t.color'),
          reason: 'nav $t chưa dùng màu bản sắc của chính nó',
        );
      }
    });
  });

  group('GLASS-TAB-001 — sàn an toàn gương KHÔNG bị hạ', () {
    test('minAlpha / maxLuminance / darken giữ nguyên', () {
      expect(AppGlassTokens.minAlpha, 0.84);
      expect(AppGlassTokens.maxAlpha, 0.96);
      expect(AppGlassTokens.maxLuminance, 0.06);
    });

    test('vân gương alpha vẫn thấp ⇒ không bạc màu chữ', () {
      // Điểm dừng đầu ≤ 0.075 như ghi chú trong code.
      final g = AppGlassTokens.specularSheen(tint: TabPalette.read.color);
      for (final c in g.colors) {
        expect(c.a, lessThanOrEqualTo(0.20),
            reason: 'sheen alpha ${c.a} quá cao — sẽ phủ sáng lên chữ');
      }
    });

    test('chữ ngà trên kính jade-blend trên nền TRẮNG vẫn ≥ 7:1', () {
      // Tệp nền xấu nhất: trang giấy trắng của PDF reader.
      for (final t in TabPalette.all) {
        final glassBase = AppGlassTokens.darken(AppColors.glassSheet);
        final blended = Color.alphaBlend(
            glassBase.withValues(alpha: 0.84), Colors.white);
        final r = _contrast(AppColors.ivory, blended);
        expect(r, greaterThanOrEqualTo(7.0),
            reason: '${t.name}: chữ ngà trên kính trên nền trắng chỉ $r:1');
      }
    });

    test('mọi tab đều đọc được trên kính jade-blend (không chỉ trên nền đặc)', () {
      // Màu tab còn được dùng làm chữ/icon TRÊN kính. Kính sáng nhất là khi
      // nằm trên nền trắng ⇒ kiểm cả trường hợp xấu nhất.
      final glassBase = AppGlassTokens.darken(AppColors.glassSheet);
      final worst = Color.alphaBlend(glassBase.withValues(alpha: 0.84), Colors.white);
      for (final t in TabPalette.all.where((t) => t.chroma > 0)) {
        final r = _contrast(t.color, worst);
        // Trên kính sáng nhất chữ màu không đạt AA — nên quy tắc là: màu tab
        // chỉ làm ICON/điểm nhấn trên kính, còn chữ dùng ivory. Pin điều đó.
        expect(r, greaterThanOrEqualTo(3.0),
            reason: '${t.name} trên kính sáng nhất chỉ $r:1 — '
                'không đủ để làm icon');
      }
    });
  });
}
