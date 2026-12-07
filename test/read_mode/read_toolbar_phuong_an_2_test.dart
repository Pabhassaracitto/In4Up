// test/read_mode/read_toolbar_phuong_an_2_test.dart
//
// Kiểm thử toàn diện Phương án 2 (Hợp nhất Thực chiến) cho Thanh chức năng Tab Đọc:
//   1. Tạm dừng tự cuộn theo giọng đọc khi đang mở thẻ tra từ / popup từ (Council §4.2).
//   2. Cụm Chọn nhanh Giọng đọc & Thứ tự phương thức đọc ưu tiên (`ReadQuickVoiceBarView`)
//      với tay nắm kéo `≡` bên trái tách biệt hoàn toàn với công tắc Bật/Tắt bên phải (#31),
//      không tràn chữ ở khổ 320px × 9 ngôn ngữ × 3 mức phóng chữ.
//   3. Dock 5 ô `[▶ Đọc | ▴] · [Dịch] · [Từ vựng] · [Aa] · [•••]` (Bậc 2 tự gộp `Từ vựng`
//      vào đầu `•••` khi < 340dp & phóng chữ > 1.2×), điều kiện phụ thuộc rõ lý do (#5, #10),
//      nút thoát Focus >= 44×44dp, và đủ bản dịch 9 ngôn ngữ.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/features/tts/widgets/read_quick_voice_bar.dart';
import 'package:in4up/screens/read_mode/services/read_auto_scroll_policy.dart';

String _read(String path) => File(path).readAsStringSync();

String _code(String path) => _read(path)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

const _newStrings = <String>[
  'Giọng đọc & phương thức ưu tiên',
  'Thứ tự phương thức đọc ưu tiên',
  'Phương thức đọc ưu tiên',
  'Chọn nguồn phát riêng cho bài đọc hoặc tự động đi theo thứ tự ưu tiên.',
  'Tự động chọn nguồn bật đầu tiên, tự chuyển dự phòng khi mất mạng',
  'Kéo ≡ hoặc bấm ↑ ↓ để đổi thứ tự; tự chuyển sang nguồn kế tiếp khi mất mạng.',
  'Quản lý gói giọng & nhân bản giọng',
  'Cần bật Phiên âm (IPA) ở trên để mở tùy chọn Màu IPA.',
  'Cần tách dòng văn bản trước khi tạo bản đọc.',
  'Nút nhanh trên thanh Đọc',
  'Ẩn (4 ô gọn)',
];

const _supportedLocales = <Locale>[
  Locale('vi'),
  Locale('en'),
  Locale('hi'),
  Locale('zh'),
  Locale.fromSubtags(languageCode: 'zh', countryCode: 'TW'),
  Locale('si'),
  Locale('my'),
  Locale('th'),
  Locale('ja'),
];

const _sampleEngines = <TtsEngineInfo>[
  TtsEngineInfo(
    id: 'vieneu_tts',
    name: 'VieNeu (trên máy)',
    description: 'Giọng Việt tự nhiên chạy trực tiếp trên thiết bị',
    isOnline: false,
    isEnabled: true,
    priority: 0,
  ),
  TtsEngineInfo(
    id: 'piper_tts',
    name: 'Piper Neural (Offline)',
    description: 'Giọng neural đa ngôn ngữ offline',
    isOnline: false,
    isEnabled: true,
    priority: 1,
  ),
  TtsEngineInfo(
    id: 'edge_tts',
    name: 'Edge Neural (Online)',
    description: 'Giọng đọc tự nhiên Microsoft Edge',
    isOnline: true,
    isEnabled: true,
    priority: 2,
  ),
  TtsEngineInfo(
    id: 'offline_tts',
    name: 'Giọng máy hệ thống',
    description: 'Dự phòng sẵn có trên hệ điều hành',
    isOnline: false,
    isEnabled: false,
    priority: 3,
  ),
];

Widget _quickVoiceHost({
  required Widget child,
  Locale locale = const Locale('vi'),
  double textScale = 1.0,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: _supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData.dark(useMaterial3: true),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: inner!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10),
        child: child,
      ),
    ),
  );
}

void main() {
  group('Council §4.2 — Tra từ tại chỗ tạm dừng tự cuộn TTS', () {
    test('shouldAutoFollowPlayback trả false ngay khi đang mở tra từ', () {
      expect(
        shouldAutoFollowPlayback(
          autoSyncEnabled: true,
          isRunning: true,
          singleLineMode: false,
          manualScrollActive: false,
          lineIndex: 2,
          lineCount: 10,
          wordLookupActive: true,
        ),
        isFalse,
      );
    });

    test('shouldAutoFollowPlayback trả true lại khi đóng tra từ', () {
      expect(
        shouldAutoFollowPlayback(
          autoSyncEnabled: true,
          isRunning: true,
          singleLineMode: false,
          manualScrollActive: false,
          lineIndex: 2,
          lineCount: 10,
          wordLookupActive: false,
        ),
        isTrue,
      );
    });

    test('isWordLookupBlockingAutoScroll bao phủ cả popup nổi lẫn bảng nghĩa từ', () {
      expect(
        isWordLookupBlockingAutoScroll(
          hasFloatingMenu: false,
          isWordSheetOpen: false,
        ),
        isFalse,
      );
      expect(
        isWordLookupBlockingAutoScroll(
          hasFloatingMenu: true,
          isWordSheetOpen: false,
        ),
        isTrue,
      );
      expect(
        isWordLookupBlockingAutoScroll(
          hasFloatingMenu: false,
          isWordSheetOpen: true,
        ),
        isTrue,
      );
      final ctrlSrc =
          _code('lib/screens/read_mode/controllers/read_mode_controller.dart');
      expect(ctrlSrc.contains('isWordLookupBlockingAutoScroll('), isTrue);
      expect(ctrlSrc.contains('void setWordSheetOpen(bool open)'), isTrue);
    });
  });

  group('ReadQuickVoiceBarView — Chọn giọng & Thứ tự phương thức đọc ưu tiên', () {
    testWidgets('hiển thị nút nguồn đọc, nút chọn giọng và bung/gập thứ tự ưu tiên',
        (tester) async {
      var enginePickerTaps = 0;
      var voicePickerTaps = 0;
      var priorityOpen = false;
      var fullSettingsTaps = 0;
      final moves = <String>[];
      final toggles = <String>[];

      late StateSetter rebuildHost;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            rebuildHost = setState;
            return _quickVoiceHost(
              child: ReadQuickVoiceBarView(
                engines: _sampleEngines,
                overrideEngine: null,
                effectiveEngine: _sampleEngines.first,
                activeVoiceLabel: 'Ngọc Huyền',
                canPickVoice: true,
                priorityExpanded: priorityOpen,
                onTapEnginePicker: () => enginePickerTaps++,
                onTapVoicePicker: () => voicePickerTaps++,
                onTogglePriorityExpanded: () =>
                    setState(() => priorityOpen = !priorityOpen),
                onMoveEngine: (from, to) => moves.add('$from->$to'),
                onToggleEngineEnabled: (id, enabled) =>
                    toggles.add('$id:$enabled'),
                onOpenFullSettings: () => fullSettingsTaps++,
              ),
            );
          },
        ),
      );

      expect(find.byKey(const Key('read-quick-voice-bar')), findsOneWidget);
      expect(find.byKey(const Key('read-quick-tts-engine-picker')), findsOneWidget);
      expect(find.byKey(const Key('read-quick-tts-voice-picker')), findsOneWidget);
      expect(find.byKey(const Key('read-quick-tts-priority-list')), findsNothing);

      // Đảm bảo vùng chạm >= 44dp trên cả 2 nút chọn nhanh
      expect(
        tester.getSize(find.byKey(const Key('read-quick-tts-engine-picker'))).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.getSize(find.byKey(const Key('read-quick-tts-voice-picker'))).height,
        greaterThanOrEqualTo(44),
      );

      await tester.tap(find.byKey(const Key('read-quick-tts-engine-picker')));
      await tester.tap(find.byKey(const Key('read-quick-tts-voice-picker')));
      expect(enginePickerTaps, 1);
      expect(voicePickerTaps, 1);

      // Bung danh sách thứ tự ưu tiên
      await tester.tap(find.byKey(const Key('read-quick-tts-priority-toggle')));
      await tester.pump();
      expect(find.byKey(const Key('read-quick-tts-priority-list')), findsOneWidget);

      // Kiểm tra #31: tay nắm kéo bên trái tách biệt hoàn toàn với Switch bên phải
      final dragBox = tester.getRect(
        find.byKey(const ValueKey('read-quick-tts-drag-vieneu_tts')),
      );
      final switchBox = tester.getRect(
        find.byKey(const ValueKey('read-quick-tts-switch-vieneu_tts')),
      );
      expect(dragBox.right, lessThan(switchBox.left));

      // Bấm nút ↓ của dòng đầu tiên (0 -> 1) và ↑ của dòng thứ hai (1 -> 0)
      await tester.tap(
        find.byKey(const ValueKey('read-quick-tts-down-vieneu_tts')),
      );
      await tester.tap(
        find.byKey(const ValueKey('read-quick-tts-up-piper_tts')),
      );
      expect(moves, ['0->1', '1->0']);

      // Bật/tắt công tắc bên phải không chạm tới thứ tự kéo
      await tester.tap(
        find.byKey(const ValueKey('read-quick-tts-switch-edge_tts')),
      );
      expect(toggles, ['edge_tts:false']);

      await tester.tap(
        find.byKey(const Key('read-quick-tts-open-full-settings')),
      );
      expect(fullSettingsTaps, 1);

      // Gập lại tức thì
      rebuildHost(() => priorityOpen = false);
      await tester.pump();
      expect(find.byKey(const Key('read-quick-tts-priority-list')), findsNothing);
    });

    testWidgets('không tràn chữ ở 320/360/640px × 9 ngôn ngữ × phóng chữ 1.0/1.3×',
        (tester) async {
      for (final width in <double>[320, 360, 640]) {
        for (final scale in <double>[1.0, 1.3]) {
          await tester.binding.setSurfaceSize(Size(width, 900));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          for (final locale in _supportedLocales) {
            await tester.pumpWidget(
              _quickVoiceHost(
                locale: locale,
                textScale: scale,
                child: ReadQuickVoiceBarView(
                  engines: _sampleEngines,
                  overrideEngine: null,
                  effectiveEngine: _sampleEngines.first,
                  activeVoiceLabel: 'Default Voice',
                  canPickVoice: true,
                  priorityExpanded: true,
                  onTapEnginePicker: () {},
                  onTapVoicePicker: () {},
                  onTogglePriorityExpanded: () {},
                  onMoveEngine: (_, __) {},
                  onToggleEngineEnabled: (_, __) {},
                  onOpenFullSettings: () {},
                ),
              ),
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'Tràn ở width=$width scale=$scale locale=$locale',
            );
          }
        }
      }
    });
  });

  group('Hợp đồng Phương án 2 & Quy tắc 9 ngôn ngữ', () {
    final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');
    final voiceBar = _code('lib/features/tts/widgets/read_quick_voice_bar.dart');
    final displayControls =
        _code('lib/screens/read_mode/widgets/read_display_controls.dart');
    final playbackBar =
        _code('lib/screens/read_mode/widgets/smart_playback_bar.dart');
    final readScreen = _code('lib/screens/read_mode/read_mode_screen.dart');
    final wordSheet =
        _code('lib/screens/read_mode/sheets/word_actions_sheet.dart');
    final shellSettings =
        _code('lib/screens/settings/shell_ui_settings_screen.dart');

    test('dock 5 ô Phương án 2 + Hướng C cho chọn ô thứ 3 trong Tools Shell', () {
      expect(dock.contains("Key('read-bottom-dock-vocab')"), isTrue);
      expect(dock.contains("Key('read-bottom-dock-quick-ipa')"), isTrue);
      expect(dock.contains('layout.quickSlot == ReadQuickSlot.vocabulary'), isTrue);
      expect(dock.contains('layout.quickSlot == ReadQuickSlot.ipa'), isTrue);
      expect(dock.contains('showReadWordStatsSheet(context)'), isTrue);
      expect(dock.contains('screenWidth < 340 && textScale > 1.2'), isTrue);
      expect(dock.contains("Key('read-dock-word-stats')"), isTrue);
      expect(dock.contains("Key('read-dock-line-hint')"), isTrue);

      expect(shellSettings.contains("Key('shell-read-quick-slot-picker')"), isTrue);
      expect(
        shellSettings.contains("ValueKey('shell-read-quick-slot-\${slot.name}')"),
        isTrue,
      );
      expect(shellSettings.contains('value.copyWith(quickSlot: slot)'), isTrue);
    });

    test('ReadQuickVoiceBar có mặt ở cả dock đáy lẫn thanh phát của bố cục Trên', () {
      expect(dock.contains('ReadQuickVoiceBar('), isTrue);
      expect(playbackBar.contains('ReadQuickVoiceBar('), isTrue);
      for (final banned in [
        'AnimatedSize(',
        'AnimatedSlide(',
        'AnimatedOpacity(',
        'ClipRect(',
        'BackdropFilter(',
      ]) {
        expect(voiceBar.contains(banned), isFalse,
            reason: 'Cấm $banned trong ReadQuickVoiceBar');
      }
      expect(voiceBar.contains('buildDefaultDragHandles: false'), isTrue);
      expect(voiceBar.contains('ReorderableDragStartListener('), isTrue);
    });

    test('điều kiện phụ thuộc #5 (Màu IPA) & #10 (Tạo bản đọc) giải thích rõ lý do', () {
      expect(dock.contains("Key('read-dock-ipa-color-hint')"), isTrue);
      expect(
        dock.contains("'Cần bật Phiên âm (IPA) ở trên để mở tùy chọn Màu IPA.'"),
        isTrue,
      );
      expect(dock.contains("Key('read-dock-render-split-cta')"), isTrue);
      expect(
        dock.contains("'Cần tách dòng văn bản trước khi tạo bản đọc.'"),
        isTrue,
      );
    });

    test('4 chế độ tô màu gắn icon riêng + nút thoát Focus >= 44×44dp + khóa cuộn khi tra từ', () {
      expect(displayControls.contains('icon: mode.icon,'), isTrue);
      expect(readScreen.contains("Key('read-focus-exit-button')"), isTrue);
      expect(readScreen.contains('minWidth: 44'), isTrue);
      expect(readScreen.contains('minHeight: 44'), isTrue);

      final matches =
          RegExp(r'wordLookupActive:\s*_controller\.isWordLookupActive')
              .allMatches(readScreen)
              .length;
      expect(matches, greaterThanOrEqualTo(3),
          reason: 'Mọi nhánh tự cuộn theo giọng đọc phải kiểm tra isWordLookupActive');
      expect(wordSheet.contains('setWordSheetOpen(true)'), isTrue);
      expect(wordSheet.contains('setWordSheetOpen(false)'), isTrue);
    });

    test('mọi chuỗi giao diện mới có đủ 8 ngôn ngữ không-Việt trong native pack', () {
      const locales = ['en', 'zh', 'zh_TW', 'hi', 'si', 'my', 'th', 'ja'];
      final vietnameseOnly = RegExp(
        r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|[ỏọồốổỗộờớởỡợ]|[ủũụừứửữự]|[ỳỷỹỵ]',
      );

      for (final source in _newStrings) {
        expect(AppUITranslations.containsSource(source), isTrue,
            reason: 'Chuỗi chưa đăng ký: $source');
        final entry = generatedPriorityNativePack[source];
        expect(entry, isNotNull, reason: 'Thiếu trong pack: $source');
        for (final locale in locales) {
          final value = (entry![locale] ?? '').trim();
          expect(value.isNotEmpty, isTrue, reason: '$source thiếu $locale');
          expect(
            vietnameseOnly.hasMatch(value),
            isFalse,
            reason: '$source [$locale] còn ký tự tiếng Việt: $value',
          );
        }
      }
    });
  });
}
