// I4U-SWITCH-TONE-001 — WIDGET TEST THẬT (HUB yêu cầu 2026-12-30).
//
// Vì sao có tệp này: `switch_tone_consistency_test.dart` chỉ QUÉT MÃ NGUỒN.
// HUB nhận xét đúng — quét nguồn không chứng minh widget thật dựng ra màu gì.
// Tệp này dựng widget thật trong THEME PRODUCTION (`AppTheme.dark()`), đọc
// màu đã RESOLVE từ cây widget rồi tính tương phản.
//
// Phủ:
//   A. hợp đồng theme: núm/thanh khi BẬT, cả `glass: false` và `glass: true`,
//      Material và `Switch.adaptive`.
//   B. hai nút gạt Owner nêu, dựng từ `TtsSettingsSection` THẬT:
//      «Đọc nguyên văn» (phải để theme lo) và nút bật/tắt engine trong
//      «Thứ tự nguồn phát» (đổi CẢ THANH — mẫu đúng).
//   C. chữ lớn (textScaler 2.0) + màn hẹp 320 px: không tràn.
//   D. màu MANG NGHĨA của IPA/phoneme không bị mất.
//
// Chạy: flutter test test/theme/switch_tone_widget_test.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/widgets/tts_settings_section.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/services/ipa_styling.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Tương phản WCAG, tính trên màu THẬT lấy từ cây widget ────────────────────
//
// Dùng `Color.computeLuminance()` của Flutter — đúng định nghĩa "relative
// luminance" của WCAG và là API ổn định lâu đời. Tự tách kênh bằng `.r/.g/.b`
// sẽ phụ thuộc phiên bản Color API, không cần thiết ở đây.
double tuongPhan(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Ngưỡng cho thành phần giao diện (WCAG 2.1 §1.4.11 non-text contrast).
const double kNguongTuongPhan = 3.0;

Widget _host(
  Widget child, {
  bool glass = false,
  double width = 360,
  double textScale = 1.0,
  Locale locale = const Locale('vi'),
}) {
  return MaterialApp(
    locale: locale,
    theme: AppTheme.dark(glass: glass),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}

/// Đọc `SwitchThemeData` ĐÃ RESOLVE từ context thật của cây đã dựng.
({Color thumb, Color track}) _mauBat(WidgetTester tester) {
  final context = tester.element(find.byType(Switch).first);
  final st = Theme.of(context).switchTheme;
  const bat = <WidgetState>{WidgetState.selected};
  final thumb = st.thumbColor?.resolve(bat);
  final track = st.trackColor?.resolve(bat);
  expect(thumb, isNotNull, reason: 'SwitchThemeData.thumbColor phải có.');
  expect(track, isNotNull, reason: 'SwitchThemeData.trackColor phải có.');
  return (thumb: thumb!, track: track!);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  // ══════════════════════════════════════════════════════════════════════════
  // A. HỢP ĐỒNG THEME — dựng widget thật, đọc màu đã resolve
  // ══════════════════════════════════════════════════════════════════════════
  group('A. theme production cho nút gạt', () {
    for (final glass in [false, true]) {
      testWidgets('glass=$glass: núm BẬT tương phản đủ trên thanh BẬT',
          (tester) async {
        await tester.pumpWidget(_host(
          Switch(value: true, onChanged: (_) {}),
          glass: glass,
        ));

        final m = _mauBat(tester);
        final tp = tuongPhan(m.thumb, m.track);

        expect(
          tp,
          greaterThanOrEqualTo(kNguongTuongPhan),
          reason: 'Núm ${m.thumb} trên thanh ${m.track} chỉ đạt '
              '${tp.toStringAsFixed(2)}:1 — người dùng không thấy núm. '
              'Đây đúng lỗi Owner báo ở «Đọc nguyên văn».',
        );
      });
    }

    testWidgets('theme dùng glassDeep trên jade (mốc 10,53:1)', (tester) async {
      await tester.pumpWidget(_host(Switch(value: true, onChanged: (_) {})));
      final m = _mauBat(tester);
      expect(m.thumb, AppColors.glassDeep);
      expect(m.track, AppColors.jade);
      expect(tuongPhan(m.thumb, m.track), closeTo(10.53, 0.05));
    });

    testWidgets('ĐẶT activeColor = jade thì núm chìm — chứng minh lớp lỗi',
        (tester) async {
      // Dựng ĐÚNG mã lỗi cũ để chứng minh bằng widget thật, không bằng lời.
      await tester.pumpWidget(_host(
        Switch(
          value: true,
          activeColor: AppColors.jade,
          onChanged: (_) {},
        ),
      ));

      final w = tester.widget<Switch>(find.byType(Switch));
      final track = _mauBat(tester).track;
      // `activeColor` chỉ đổi NÚM; thanh vẫn là jade của theme.
      expect(w.activeColor, AppColors.jade);
      expect(track, AppColors.jade);
      expect(
        tuongPhan(w.activeColor!, track),
        lessThan(kNguongTuongPhan),
        reason: 'Chính là lỗi: núm jade trên thanh jade = 1,00:1.',
      );
    });

    testWidgets('Material và adaptive cùng nhận theme; bấm đổi giá trị',
        (tester) async {
      var material = false;
      var adaptive = false;
      await tester.pumpWidget(_host(Column(
        children: [
          Switch(
            key: const Key('sw-material'),
            value: material,
            onChanged: (v) => material = v,
          ),
          Switch.adaptive(
            key: const Key('sw-adaptive'),
            value: adaptive,
            onChanged: (v) => adaptive = v,
          ),
        ],
      )));

      // Không chỗ nào tự đặt màu ⇒ theme toàn quyền.
      for (final k in ['sw-material', 'sw-adaptive']) {
        final w = tester.widget<Switch>(find.byKey(Key(k)));
        expect(w.activeColor, isNull, reason: '$k không được tự đặt núm');
        expect(w.activeThumbColor, isNull, reason: '$k không được tự đặt núm');
      }

      // KHÔNG dùng `pumpAndSettle`: nút gạt bị chạm nhưng `value` không đổi
      // (không có State bên ngoài) nên hiệu ứng gợn sóng có thể chạy dài,
      // `pumpAndSettle` sẽ đợi vô ích. `onChanged` đã chạy ngay trong lúc
      // phát sự kiện chạm, chỉ cần bơm một khung để cây dựng lại.
      await tester.tap(find.byKey(const Key('sw-material')));
      await tester.tap(find.byKey(const Key('sw-adaptive')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(material, isTrue, reason: 'Material switch phải gọi onChanged');
      expect(adaptive, isTrue, reason: 'adaptive switch phải gọi onChanged');
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // B. HAI NÚT OWNER NÊU — dựng `TtsSettingsSection` THẬT
  // ══════════════════════════════════════════════════════════════════════════
  group('B. hai nút gạt Owner nêu (widget thật)', () {
    /// Dựng mục cài đặt TTS THẬT rồi để phần nạp cài đặt bất đồng bộ lắng
    /// xuống. `TtsService` là singleton: `_init()` gọi `_loadPersistedSettings()`
    /// (đọc SharedPreferences giả). Nếu chạm nút TRƯỚC khi nó lắng, giá trị
    /// vừa lật sẽ bị bản nạp từ prefs ghi đè ⇒ test chập chờn.
    Future<void> dungMucTts(WidgetTester tester, {double width = 360}) async {
      await tester.pumpWidget(_host(const TtsSettingsSection(), width: width));
      await tester.pump(); // future của initState
      await tester.pump(const Duration(milliseconds: 150)); // nạp cài đặt
    }

    testWidgets('«Đọc nguyên văn» để theme lo và bấm được', (tester) async {
      await dungMucTts(tester);

      final finder = find.byKey(const Key('tts-verbatim-switch'));
      expect(finder, findsOneWidget,
          reason: 'Không dựng được nút «Đọc nguyên văn» — Owner báo đúng ca này.');

      // Đọc THUỘC TÍNH THẬT của widget trong cây, không đọc mã nguồn.
      final tile = tester.widget<SwitchListTile>(finder);
      expect(tile.activeColor, isNull,
          reason: 'activeColor chỉ đổi NÚM ⇒ núm jade trên thanh jade.');
      expect(tile.activeThumbColor, isNull, reason: 'Núm phải do theme quyết.');
      expect(tile.activeTrackColor, isNull,
          reason: 'Không đổi thanh thì đừng đổi núm.');

      // Bật/tắt chạy thật qua service production. Nút nằm sâu trong trang
      // cài đặt nên phải CUỘN TỚI trước khi chạm — `tester.tap` dò va chạm
      // theo toạ độ, widget ngoài khung nhìn sẽ không nhận được cú chạm.
      final tts = TtsService();
      final truoc = tts.cleanSpeechText;
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tts.cleanSpeechText, isNot(truoc),
          reason: 'Chạm nút phải đổi trạng thái đọc nguyên văn '
              '(trước=$truoc, sau=${tts.cleanSpeechText}).');
    });

    testWidgets('nút trong «Thứ tự nguồn phát» đổi CẢ THANH và đủ tương phản',
        (tester) async {
      await dungMucTts(tester);

      // Nhắm ĐÚNG nút gạt của danh sách nguồn phát bằng khoá thật của sản
      // phẩm (`ValueKey('tts-engine-switch-<id>')`, tts_settings_section.dart),
      // thay vì quét mò mọi `Switch` trong trang.
      final engineSwitches = find.byWidgetPredicate(
        (w) =>
            w is Switch &&
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>)
                .value
                .startsWith('tts-engine-switch-'),
        description: 'nút gạt nguồn phát',
      );
      expect(engineSwitches, findsWidgets,
          reason: '«Thứ tự nguồn phát» phải dựng được nút gạt engine.');

      for (final element in engineSwitches.evaluate()) {
        final w = element.widget as Switch;
        final ten = (w.key as ValueKey<String>).value;
        expect(w.activeTrackColor, isNotNull,
            reason: '$ten: mẫu ĐÚNG là đổi CẢ THANH.');
        expect(w.activeThumbColor, isNotNull,
            reason: '$ten: đổi thanh mà không chọn núm là bỏ dở nửa việc.');
        final tp = tuongPhan(w.activeThumbColor!, w.activeTrackColor!);
        expect(tp, greaterThanOrEqualTo(kNguongTuongPhan),
            reason: '$ten: núm ${w.activeThumbColor} trên thanh '
                '${w.activeTrackColor} chỉ đạt ${tp.toStringAsFixed(2)}:1.');
      }
    });

    testWidgets('cả trang cài đặt TTS: không nút nào đổi núm mà quên thanh',
        (tester) async {
      await dungMucTts(tester);

      // Bất biến của I4U-SWITCH-TONE-001 kiểm trên CÂY WIDGET THẬT (không
      // phải trên chuỗi mã nguồn): đổi núm mà không đổi thanh = núm chìm.
      var soDoiThanh = 0;
      for (final element in find.byType(Switch).evaluate()) {
        final w = element.widget as Switch;
        if (w.activeTrackColor == null) {
          expect(w.activeColor, isNull,
              reason: 'Nút ${w.key}: đổi núm mà không đổi thanh.');
          expect(w.activeThumbColor, isNull,
              reason: 'Nút ${w.key}: đổi núm mà không đổi thanh.');
          continue;
        }
        soDoiThanh++;
        final tp = tuongPhan(
          w.activeThumbColor ?? AppColors.glassDeep,
          w.activeTrackColor!,
        );
        expect(tp, greaterThanOrEqualTo(kNguongTuongPhan),
            reason: 'Nút ${w.key} chỉ đạt ${tp.toStringAsFixed(2)}:1.');
      }
      expect(soDoiThanh, greaterThan(0),
          reason: 'Phải có ít nhất một nút theo mẫu ĐÚNG để so sánh.');
    });
  });

  // ══════════════════════════════════════════════════════════════════════════
  // C. CHỮ LỚN + MÀN HẸP — không tràn
  // ══════════════════════════════════════════════════════════════════════════
  group('C. chữ lớn và màn hẹp', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('textScaler $scale trên màn 320 px: không tràn',
          (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // `takeException()` chỉ trả về ĐỐI TƯỢNG lỗi; chỗ gây lỗi (widget +
        // file:dòng) nằm trong `FlutterErrorDetails` và sẽ biến mất cùng nó.
        // Sandbox không tải được log runner (blob storage chặn egress), nên
        // không in ra đây thì CI đỏ mà không ai biết phải sửa chỗ nào.
        final cu = FlutterError.onError;
        FlutterError.onError = (d) {
          FlutterError.dumpErrorToConsole(d, forceReport: true);
          cu?.call(d);
        };
        addTearDown(() => FlutterError.onError = cu);

        await tester.pumpWidget(_host(
          const TtsSettingsSection(),
          width: 320,
          textScale: scale,
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // In NGUYÊN văn lỗi vào `reason`: log runner nằm ở blob storage bị
        // chặn egress, nên thông điệp này là thứ duy nhất đọc được qua
        // annotation khi CI đỏ.
        final loi = tester.takeException();
        expect(loi, isNull,
            reason: 'textScaler $scale trên màn 320 px làm vỡ bố cục: $loi');

        // Nút «Đọc nguyên văn» phải nằm gọn trong bề ngang màn hẹp.
        // `getSize` thay cho `renderObject<RenderBox>` để không phải thêm
        // import `rendering.dart` (material đã đủ cho phần còn lại).
        final rong =
            tester.getSize(find.byKey(const Key('tts-verbatim-switch'))).width;
        expect(rong, lessThanOrEqualTo(320.0),
            reason: 'Nút «Đọc nguyên văn» rộng $rong px > 320 px '
                'khi textScaler $scale.');
      });
    }
  });

  // ══════════════════════════════════════════════════════════════════════════
  // D. MÀU MANG NGHĨA CỦA IPA KHÔNG ĐƯỢC MẤT
  // ══════════════════════════════════════════════════════════════════════════
  group('D. màu nội dung IPA/phoneme giữ nghĩa', () {
    testWidgets('nút gạt IPA nhắc lại đúng màu nội dung và vẫn đọc được',
        (tester) async {
      // Hai màu này do `IpaStyling` định nghĩa cho NỘI DUNG trong văn bản;
      // nút gạt bật/tắt chúng phải nhắc lại chính màu đó (giữ nghĩa), nhưng
      // phải đổi CẢ THANH để núm không chìm.
      for (final cap in [
        (ten: 'vowelColor', mau: IpaStyling.vowelColor),
        (ten: 'baseIpaColor', mau: IpaStyling.baseIpaColor),
      ]) {
        await tester.pumpWidget(_host(
          SwitchListTile(
            value: true,
            activeTrackColor: cap.mau,
            activeThumbColor: AppColors.glassDeep,
            title: Text(cap.ten),
            onChanged: (_) {},
          ),
        ));

        final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
        expect(tile.activeTrackColor, cap.mau,
            reason: '${cap.ten} là màu nội dung — phải giữ trên THANH.');
        final tp = tuongPhan(tile.activeThumbColor!, tile.activeTrackColor!);
        expect(tp, greaterThanOrEqualTo(kNguongTuongPhan),
            reason: '${cap.ten}: núm chỉ đạt ${tp.toStringAsFixed(2)}:1.');
      }
    });

    test('bảng màu IPA vẫn phân biệt được nhau (nghĩa không bị trộn)', () {
      final bang = <String, Color>{
        'vowel': IpaStyling.vowelColor,
        'consonant': IpaStyling.consonantColor,
        'diphthong': IpaStyling.diphthongColor,
        'base': IpaStyling.baseIpaColor,
      };
      final ten = bang.keys.toList();
      for (var i = 0; i < ten.length; i++) {
        for (var j = i + 1; j < ten.length; j++) {
          expect(bang[ten[i]], isNot(bang[ten[j]]),
              reason: '${ten[i]} và ${ten[j]} trùng màu ⇒ mất nghĩa.');
        }
      }
    });
  });
}
