// GLASS-SYNC-001 (owner 2026-11-24) — Hợp nhất hiệu ứng gương Sara.
//
// Bộ test này khoá 4 cam kết của owner:
//   1. ĐỒNG BỘ: khung chat Sara là nguồn chuẩn màu; mọi bề mặt kính trong app
//      lấy cùng token `AppColors.glassSheet/glassCard/jade`.
//   2. ĐỦ CHỖ: mọi `showModalBottomSheet` của UI đã đi qua
//      `showAppGlassModalSheet` (drawer, sheet, overlay, bubble, mini player,
//      header, AppBar, trang cài đặt).
//   3. KHÔNG "GƯƠNG SÁNG TRÙNG CHỮ TRẮNG": có sàn tối `AppGlassTokens.minAlpha`
//      + hàm hạ sáng `AppGlassTokens.darken` và vân sheen nằm DƯỚI `child`
//      (không còn `foregroundDecoration` phủ trắng lên chữ).
//   4. AN TOÀN GPU: không blur trong `ReadBottomDock` (READ-TOOLBAR-001) hay
//      trên `yt_player_screen`; MiniPlayer tắt blur khi app ẩn.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// Bỏ dòng comment để khẳng định trên mã thật.
String _code(String path) => _read(path)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

double _luminance(int argb) {
  double channel(int v) {
    final c = v / 255.0;
    if (c <= 0.03928) return c / 12.92;
    final t = (c + 0.055) / 1.055;
    return t * t * t; // gamma 2.4
  }

  final r = channel((argb >> 16) & 0xFF);
  final g = channel((argb >> 8) & 0xFF);
  final b = channel(argb & 0xFF);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrast(int fg, int bg) {
  final l1 = _luminance(fg);
  final l2 = _luminance(bg);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

/// Mô phỏng đúng công thức vẽ của `AppleGlassSurface`:
/// gradient từ `base.withValues(alpha: a)` ⇒ kết quả là alpha-blend với nền
/// phía sau (tệp nhất = trang giấy trắng).
int _composite(int baseRgb, double alpha, int backdrop) {
  int mix(int fg, int bg) => (fg * alpha + bg * (1 - alpha)).round();
  final r = mix((baseRgb >> 16) & 0xFF, (backdrop >> 16) & 0xFF);
  final g = mix((baseRgb >> 8) & 0xFF, (backdrop >> 8) & 0xFF);
  final b = mix(baseRgb & 0xFF, backdrop & 0xFF);
  return 0xFF000000 | (r << 16) | (g << 8) | b;
}

void main() {
  group('Sara Jade — một nguồn màu duy nhất', () {
    final colors = _read('lib/core/theme/app_colors.dart');

    test('token Sara tồn tại đúng mã màu chủ nhân đã chốt', () {
      expect(colors, contains('bgBase = Color(0xFF06121E)'));
      expect(colors, contains('surfaceElevated = Color(0xFF0B1B2B)'));
      expect(colors, contains('surfaceModal = Color(0xFF12283C)'));
      expect(colors, contains('jade = Color(0xFF53D6BD)'));
      expect(colors, contains('ivory = Color(0xFFF8F4EA)'));
      expect(colors, contains('gold = Color(0xFFF4C95D)'));
      expect(colors, contains('glassOceanMid = Color(0xFF163148)'));
    });

    test('khung chat Sara alias về AppColors — không còn mã màu chép tay', () {
      final chat = _code('lib/features/mascot/widgets/mascot_chat_sheet.dart');
      expect(chat, contains('_kSheetBg = AppColors.glassSheet'));
      expect(chat, contains('_kCardBg = AppColors.glassCard'));
      expect(chat, contains('_kJade = AppColors.jade'));
      expect(chat, contains('_kIvory = AppColors.ivory'));
      expect(chat, contains('_kGold = AppColors.gold'));
      // Năm mã màu gốc chỉ còn được phép xuất hiện trong CHÚ THÍCH đối chiếu
      // (`// 0xFF0B1B2B`) và trong các điểm nhấn jade alpha thấp
      // (nền badge 0.08, viền 0.35, nút gửi đặc) — đúng hue `#53D6BD`.
      for (final raw in [
        '0xFF0B1B2B',
        '0xFF12283C',
        '0xFFF8F4EA',
        '0xFFF4C95D',
      ]) {
        final usedInCode = chat
            .split('\n')
            .where((l) => l.contains(raw) && !l.contains('//'))
            .toList();
        expect(usedInCode, isEmpty,
            reason: 'Khung chat Sara còn mã màu chép tay $raw: $usedInCode');
      }
      expect(chat.contains('0xFF53D6BD'), isTrue,
          reason: 'Điểm nhấn jade trực tiếp trong Sara phải giữ đúng #53D6BD');
    });
  });

  group('Chống "gương sáng trùng chữ trắng"', () {
    final glass = _code('lib/core/theme/app_glass.dart');

    test('có sàn tối + trần alpha + hạ sáng nền', () {
      expect(glass, contains('static const double minAlpha = 0.84'));
      expect(glass, contains('static const double maxAlpha = 0.96'));
      expect(glass, contains('static const double maxLuminance = 0.06'));
      expect(glass, contains('static Color darken(Color color)'));
      expect(glass, contains('static double clampAlpha(double? requested)'));
      expect(glass, contains('.clamp(minAlpha, maxAlpha)'));
    });

    test('vân gương KHÔNG còn vẽ đè lên chữ (không foregroundDecoration)', () {
      expect(glass.contains('foregroundDecoration'), isFalse,
          reason: 'Sheen phải nằm dưới `child`, không phủ lên chữ');
      // Sheen nằm trong Stack TRƯỚC phần Padding(child).
      final idxSheen = glass.indexOf('showSpecularSheen');
      final idxChild = glass.indexOf('child: child');
      expect(idxSheen, greaterThan(-1));
      expect(idxChild, greaterThan(idxSheen),
          reason: 'Sheen phải được khai báo trước child trong Stack');
    });

    test('alpha mọi tầng đều >= sàn tối', () {
      final alphas = RegExp(r'AppGlassLayer\.\w+ => (0\.\d+)')
          .allMatches(glass)
          .map((m) => double.parse(m.group(1)!))
          .toList();
      expect(alphas, isNotEmpty);
      for (final a in alphas) {
        expect(a, greaterThanOrEqualTo(0.84),
            reason: 'Alpha $a thấp hơn sàn tối — chữ trắng sẽ chọi nền sáng');
      }
    });

    test('tương phản thực: chữ ngà trên kính đại dương trên nền TRẮNG >= 4.5:1',
        () {
      // Đây là phép chứng minh bằng số học cho tệp nền xấu nhất: trang giấy
      // trắng của trình đọc PDF. `AppGlassSurface` blend base (0.84 alpha)
      // với nền trắng ⇒ nền hiệu dụng; chữ ngà #F8F4EA vẽ lên trên.
      const ivory = 0xFFF8F4EA;
      // WCAG AA cần 4.5:1 cho chữ thường; đo thực tế đạt 8.3–13.3:1 —
      // khẳng định ở ngưỡng 7:1 (AAA) để có biên an toàn cho mọi accent.
      for (final base in const [0xFF0B1B2B, 0xFF12283C, 0xFF06121E]) {
        final effective = _composite(base, 0.84, 0xFFFFFFFF);
        final ratio = _contrast(ivory, effective);
        expect(ratio, greaterThanOrEqualTo(7.0),
            reason: 'base ${base.toRadixString(16)} trên nền trắng chỉ đạt '
                '${ratio.toStringAsFixed(2)}:1 (< 7:1)');
      }
    });

    test('nền trắng tinh không còn là base của bất kỳ lớp kính nào', () {
      for (final path in const [
        'lib/screens/home/widgets/focus_streak_card.dart',
        'lib/screens/home/widgets/continue_learning_section.dart',
        'lib/screens/home/widgets/knowledge_graph_preview.dart',
        'lib/screens/home/widgets/memory_garden_card.dart',
      ]) {
        final src = _code(path);
        expect(src.contains('solidColor: Colors.white.withValues(alpha: 0.05)'),
            isFalse,
            reason: '$path còn nền trắng mờ làm base kính');
        // Từ GLASS-TAB-003 lớp kính có thể đọc bản TĨNH (`AppColors.glassCard`,
        // cho chỗ const) hoặc bản ĐỘNG (`AppSurfaceTone.glassCard`, theo mức
        // nền người dùng chọn). Điều cần khoá là "base kính đến từ hệ token",
        // không phải một chuỗi cụ thể.
        expect(
            src.contains('AppColors.glassCard') ||
                src.contains('AppSurfaceTone.glassCard'),
            isTrue,
            reason: '$path phải lấy base kính từ hệ token');
      }
    });
  });

  group('Đồng bộ bề mặt — mọi bottom sheet dùng khung kính Sara', () {
    test('không còn showModalBottomSheet thô trong lib (ngoài lớp hạ tầng)', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path;
        if (path.startsWith('lib/core/theme/')) continue;
        final src = entity.readAsStringSync();
        // Bỏ dòng comment: một số tài liệu nhắc tên API gốc khi giải thích.
        final code = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        if (code.contains('showModalBottomSheet(') &&
            !src.contains('import \'package:in4up/core/language/localized_material.dart\'')) {
          offenders.add(path);
        }
      }
      expect(offenders, isEmpty,
          reason: 'Còn sheet mở bằng API thô: ${offenders.join(', ')}');
    });

    test('showAppGlassModalSheet có nhánh TẮT gương trả về nền đặc như cũ', () {
      final sheet = _code('lib/core/theme/glass_modal.dart');
      expect(sheet, contains('Future<T?> showAppGlassModalSheet<T>'));
      expect(sheet, contains('AppColors.surfaceModal'));
      expect(sheet, contains('backgroundColor: Colors.transparent'));
      expect(sheet, contains('AppleGlassSurface('));
      expect(sheet, contains('AppGlassLayer.sheet'));
    });

    test('mọi sheet đi qua lớp kính KHÔNG còn nền hex chép tay', () {
      // `showAppGlassModalSheet` tự lo nền khi bật gương; `backgroundColor`
      // của call-site chỉ dùng cho nhánh TẮT. Để hex chép tay ở đây nghĩa là
      // mỗi sheet một sắc xám riêng — đúng cái owner muốn dẹp.
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.startsWith('lib/core/theme/')) continue;
        final raw = entity.readAsStringSync();
        final lines = raw.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (!lines[i].contains('showAppGlassModalSheet')) continue;
          // Xét 6 dòng kế tiếp: đủ để thấy backgroundColor của lời gọi.
          for (var j = i; j < i + 6 && j < lines.length; j++) {
            if (lines[j].trimLeft().startsWith('//')) continue;
            if (RegExp(r'backgroundColor:\s*(const\s+)?Color\(0x')
                .hasMatch(lines[j])) {
              offenders.add('${entity.path}:${j + 1} ${lines[j].trim()}');
            }
          }
        }
      }
      expect(offenders, isEmpty,
          reason: 'Sheet còn nền hex chép tay: ${offenders.join(' | ')}');
    });

    test('tooltip KHÔNG dùng nền sáng mặc định (bẫy "gương sáng trùng chữ trắng")', () {
      // Tooltip mặc định của Material là nền xám SÁNG + chữ trắng. Với 324
      // chỗ `tooltip:` trong app, đây đúng là kiểu tương phản kém owner muốn
      // dẹp — nên phải theme ở tầng ThemeData.
      final theme = _code('lib/core/theme/app_theme.dart');
      expect(theme, contains('tooltipTheme: TooltipThemeData('));
      // ThemeData dựng lại mỗi lần đổi mức nền, nên đọc bản ĐỘNG.
      expect(
          theme.contains('AppSurfaceTone.glassCard') ||
              theme.contains('AppColors.glassCard'),
          isTrue,
          reason: 'tooltip phải lấy base kính từ hệ token');
      expect(theme, contains('AppColors.ivory'));
    });

    test('menu ngữ cảnh (PopupMenu) theo bảng Sara', () {
      final theme = _code('lib/core/theme/app_theme.dart');
      expect(theme, contains('popupMenuTheme'));
      expect(
          theme.contains('AppSurfaceTone.glassCard') ||
              theme.contains('AppColors.glassCard'),
          isTrue,
          reason: 'popup menu phải lấy base kính từ hệ token');
    });

    test('hộp thoại: showAppGlassDialog có nhánh bật/tắt, KHÔNG nền trong suốt trần', () {
      final modal = _code('lib/core/theme/glass_modal.dart');
      expect(modal, contains('Future<T?> showAppGlassDialog<T>'));
      // Tắt gương ⇒ showDialog nguyên bản.
      expect(modal, contains('if (!glassOn) {'));
      // Bật gương ⇒ nền đặc theo bảng Sara + viền ngọc bích.
      expect(modal, contains('AppColors.glassCard'));
      expect(modal, contains('AppColors.borderJade'));
      // Bẫy đã gặp: transparent mà không có kính ở dưới ⇒ hộp thoại VÔ HÌNH.
      // Chỉ xét phần `showAppGlassDialog` (sheet dùng trong suốt là ĐÚNG vì
      // bên dưới nó là `_GlassModalHost` vẽ kính).
      final dialogPart = modal.substring(
          modal.indexOf('Future<T?> showAppGlassDialog<T>'));
      expect(dialogPart.contains('backgroundColor: Colors.transparent'),
          isFalse,
          reason: 'Dialog trong suốt mà không bọc kính ⇒ chữ nằm trên '
              'nội dung mờ phía sau, không đọc được');

      // Re-export để mọi file UI chỉ cần đổi tên hàm.
      expect(_read('lib/core/language/localized_material.dart'),
          contains('showAppGlassDialog'));
    });

    test('AppBar, BottomNav, mode switch, header workspace đều là kính', () {
      final shell = _code('lib/screens/main_shell.dart');
      expect(shell, contains('AppGlassLayer.bar'));
      // Đúng 2 chỗ: `return AppleGlassSurface(` + khai báo kiểu
      // `AppleGlassSurface.sized(`, mã nguồn hiện có 3 (AppBar, mode switch,
      // BottomNav).
      expect('AppleGlassSurface('.allMatches(shell).length,
          greaterThanOrEqualTo(3));
      expect(shell, contains('AppColors.borderJade'));

      final header = _code('lib/screens/main_shell_workspace_widgets.dart');
      expect(header, contains('AppGlassWorkspaceHeader'));
      expect(header.contains('Color(0xFF101827)'), isFalse);
    });

    test('Drawer thư viện, Tools overlay, MiniPlayer, bubble nổi đều có kính', () {
      for (final path in const [
        'lib/screens/text_library_drawer.dart',
        'lib/screens/listen_mode/widgets/audio_library_drawer.dart',
      ]) {
        final src = _code(path);
        expect(src, contains('AppGlassDrawerSurface'));
        expect(src, contains('backgroundColor: Colors.transparent'));
      }

      expect(_code('lib/screens/tools/tools_overlay_v2.dart'),
          contains('AppGlassOverlaySurface'));

      final mini = _code('lib/screens/listen_mode/widgets/mini_player.dart');
      expect(mini, contains('MiniPlayerGlassBackdrop'));
      expect(mini, contains('_isAppVisible'));
      expect(mini, contains('AppGlassSettings.enabled'));

      expect(_code('lib/screens/tools/word_list/wordlist_bubble.dart'),
          contains('AppGlassBubbleSurface'));
      expect(_code('lib/features/cabin/widgets/live_caption_bubble.dart'),
          contains('AppGlassBubbleSurface'));
    });

    test('màn nội dung lớn: AppBar kính + nền thủy triều theo công tắc', () {
      // Các màn này trước đây TỰ đặt `backgroundColor: Color(0xFF…)` cho cả
      // Scaffold lẫn AppBar ⇒ bật gương cũng không thấy gì (đúng phàn nàn của
      // owner: "nhiều chỗ chưa được áp dụng"). Nay phải theo công tắc.
      for (final path in const [
        'lib/features/media_tools/screens/media_tools_screen.dart',
        'lib/features/cabin/screens/cabin_sessions_screen.dart',
        'lib/features/dictionary/widgets/dictionary_screen.dart',
        'lib/features/learn_by_heart/screens/active_recall_screen.dart',
        'lib/screens/ai_chat/ai_chat_screen.dart',
      ]) {
        final src = _code(path);
        expect(src, contains('AppGlassPageBackdrop'),
            reason: '$path chưa có nền thủy triều khi bật gương');
        expect(src, contains('AppGlassSettings.activeIn(context)'),
            reason: '$path chưa đọc công tắc gương');
        // AppBar phải có nhánh kính (flexibleSpace) — nếu thiếu, bật gương
        // vẫn thấy thanh đặc.
        expect(src, contains('AppGlassLayer.bar'),
            reason: '$path chưa có AppBar kính');
        // Nhánh TẮT gương phải giữ màu đặc cũ (không để trong suốt vô điều
        // kiện ⇒ tắt gương sẽ thấy nền đen/thiếu nền).
        expect(src, contains('glassOn ?'),
            reason: '$path không phân nhánh bật/tắt gương');
      }
    });

    test('trang cài đặt lớn có AppBar kính + nền thủy triều', () {
      for (final path in const [
        'lib/screens/read_mode/sheets/read_voice_settings_page.dart',
        'lib/screens/settings/ai_providers_screen.dart',
        'lib/screens/settings/stt_model_settings_screen.dart',
      ]) {
        final src = _code(path);
        expect(src, contains('AppleGlassSurface('),
            reason: '$path chưa có AppBar kính');
        expect(src, contains('AppGlassSettings.activeIn(context)'),
            reason: '$path chưa đọc công tắc gương');
      }
      expect(
          _code('lib/screens/read_mode/sheets/read_voice_settings_page.dart'),
          contains('AppGlassPageBackdrop'));
    });

    test('ThemeData có nhánh gương: sheet/dialog/card/appbar đồng bộ Sara', () {
      final theme = _code('lib/core/theme/app_theme.dart');
      expect(theme, contains('static ThemeData dark({bool glass = false})'));
      expect(theme, contains('AppColors.borderJade'));
      expect(theme, contains('dragHandleColor: AppColors.jade'));
      expect(theme, contains('AppColors.ivory'));
      // main.dart nối công tắc vào theme.
      final main = _code('lib/main.dart');
      expect(main, contains('AppTheme.dark(glass: glass)'));
      expect(main, contains('_GlassFlagNotifier'));
    });

    test('i18n: hai câu của bảng chọn gương có đủ 8 ngôn ngữ ưu tiên', () {
      final pack = jsonDecode(
              File('tool/priority_native_pack.json').readAsStringSync())
          as Map<String, dynamic>;
      const locales = ['en', 'zh', 'zh_TW', 'hi', 'si', 'my', 'th', 'ja'];
      const sentences = [
        'Hiệu ứng gương Sara (Liquid Glass)',
        'Áp dụng ĐỒNG BỘ chất gương xanh ngọc của khung chat Sara: thanh điều '
            'hướng, thư viện, bảng trượt, hộp thoại, card và bong bóng nổi. '
            'Nền luôn tối đủ để chữ trắng không bị chói. Không tăng dung lượng '
            'app; tắt được trên máy yếu.',
      ];
      for (final sentence in sentences) {
        final entry = pack[sentence] as Map<String, dynamic>?;
        expect(entry, isNotNull, reason: 'Thiếu khoá i18n: $sentence');
        for (final locale in locales) {
          expect((entry![locale] as String?)?.trim().isNotEmpty, isTrue,
              reason: 'Thiếu bản dịch $locale cho: $sentence');
        }
      }
      // Câu mô tả trong UI phải KHỚP CHÍNH XÁC khoá trong pack.
      final settings =
          _read('lib/screens/settings/shell_ui_settings_screen.dart');
      final joined = sentences[1].replaceAll(RegExp(r'\s+'), ' ');
      expect(
        settings.replaceAll(RegExp(r"'\s*\n\s*'"), '').replaceAll(
            RegExp(r"\s+"), ' '),
        contains(joined),
        reason: 'Chuỗi UI và khoá i18n bị lệch nhau',
      );
    });

    test('bảng chọn hiệu ứng gương mô tả đúng Sara + màu jade', () {
      final settings = _code('lib/screens/settings/shell_ui_settings_screen.dart');
      expect(settings, contains('Hiệu ứng gương Sara (Liquid Glass)'));
      expect(settings, contains('const sky = AppColors.jade;'));
      expect(settings, contains('AppGlassLayer.bar'));
      expect(settings.contains('0xFF7DD3FC'), isFalse);
    });
  });

  group('An toàn GPU / READ-TOOLBAR-001', () {
    test('ReadBottomDock không có BackdropFilter', () {
      for (final path in const [
        'lib/screens/read_mode/widgets/read_bottom_dock.dart',
        'lib/screens/read_mode/widgets/collapsible_bottom_controls.dart',
      ]) {
        final src = _code(path);
        expect(src.contains('BackdropFilter'), isFalse,
            reason: '$path vi phạm READ-TOOLBAR-001 (Mali/Adreno)');
        expect(src.contains('ImageFilter.blur'), isFalse);
      }
    });

    test('MiniPlayer tắt blur khi app ẩn (EGL/GPU guard giữ nguyên)', () {
      final mini = _code('lib/screens/listen_mode/widgets/mini_player.dart');
      expect(mini, contains('if (!_isAppVisible) return child;'));
      expect(mini, contains('MiniPlayerGlassBackdrop'));
      expect(mini, contains('visible: _isAppVisible'));
    });

    test('không blur trong yt_player_screen (Android platform view)', () {
      final yt = _code('lib/features/youtube/yt_player_screen.dart');
      expect(yt.contains('BackdropFilter'), isFalse);
      // Dòng duy nhất còn nhắc tới ImageFilter.blur là ghi chú cấm dùng
      // (`///`), không phải mã vẽ.
      final codeLines = yt
          .split('\n')
          .where((l) => l.contains('ImageFilter.blur'))
          .toList();
      expect(codeLines, isEmpty,
          reason: 'yt_player_screen còn dùng blur trong mã: $codeLines');
    });

    test('gương tôn trọng chế độ giảm chuyển động của hệ điều hành', () {
      final glass = _code('lib/core/theme/app_glass.dart');
      expect(glass, contains('MediaQuery.disableAnimationsOf(context)'));
      expect(glass, contains('static bool activeIn(BuildContext context)'));
    });
  });
}
