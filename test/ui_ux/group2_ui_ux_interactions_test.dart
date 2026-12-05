// test/ui_ux/group2_ui_ux_interactions_test.dart
//
// Kiểm chứng hồi quy cho Nhóm 2 — UI/UX & Tương tác (#14, #15, #16, #24, #25, #26, #27, #31).

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/youtube/services/yt_dlp_sidecar.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/read_chrome_layout.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/settings/shell_ui_settings_screen.dart';
import 'package:in4up/screens/tools/tools_overlay_v2.dart';
import 'package:in4up/screens/understand_mode/widgets/quick_button.dart';
import 'package:in4up/widgets/floating_bubble_dismiss_zone.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _wcagContrast(Color a, Color b) {
  final l1 = math.max(a.computeLuminance(), b.computeLuminance());
  final l2 = math.min(a.computeLuminance(), b.computeLuminance());
  return (l1 + 0.05) / (l2 + 0.05);
}

Widget _localizedHost(Widget child) {
  return MaterialApp(
    locale: const Locale('vi'),
    theme: AppTheme.dark(glass: true),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('group2_ui_ux_test_');
    Hive.init(tempDir.path);
    await Hive.openBox('settings');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FloatingBubbleDismissController.instance.debugReset();
    MascotBubbleVisibility.instance.debugReset(visible: true);
    YtDlpSidecar.debugSetAvailable(false);
  });

  tearDown(() {
    FloatingBubbleDismissController.instance.debugReset();
    YtDlpSidecar.debugSetAvailable(null);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('#14 — MiniPlayer ở chế độ rail dọc (Window / Desktop)', () {
    test('_buildSideRail không nhét _buildShellMiniPlayer vào cột 96pt', () {
      final shell = File('lib/screens/main_shell.dart').readAsStringSync();
      final sideRailStart = shell.indexOf('Widget _buildSideRail(');
      final bottomNavStart = shell.indexOf('Widget _buildBottomNav(');
      expect(sideRailStart, greaterThan(-1));
      expect(bottomNavStart, greaterThan(sideRailStart));

      final sideRailBody = shell.substring(sideRailStart, bottomNavStart);
      expect(
        sideRailBody.contains('_buildShellMiniPlayer'),
        isFalse,
        reason: 'MiniPlayer không được nằm trong cột rail rộng 96pt',
      );
      expect(
        shell.contains('ConstrainedBox(\n                                  constraints:\n                                      const BoxConstraints(maxWidth: 720),\n                                  child: _buildShellMiniPlayer(bodyContext),'),
        isTrue,
        reason: 'MiniPlayer ở màn rộng phải nằm ở đáy cột nội dung bên phải rail',
      );
    });
  });

  group('#15 — Tab Đọc mặc định dùng font chữ có chân (Serif)', () {
    test('ReadFontFamily và TextProvider mặc định là serif, vẫn cho đổi sang sans', () {
      expect(ReadFontFamily.fromStorage(null), ReadFontFamily.serif);
      expect(ReadFontFamily.fromStorage(''), ReadFontFamily.serif);
      expect(ReadFontFamily.fromStorage('sans'), ReadFontFamily.sans);

      final tp = TextProvider();
      addTearDown(tp.dispose);
      expect(tp.readFontFamily, ReadFontFamily.serif);
      expect(tp.readFontFamilyName, 'NotoSerifTipitaka');

      tp.setReadFontFamily(ReadFontFamily.sans);
      expect(tp.readFontFamily, ReadFontFamily.sans);
      expect(tp.readFontFamilyName, isNull);
    });
  });

  group('#16 — Chế độ gương (Mirror / Liquid Glass) bật mặc định', () {
    test('AppGlassSettings.enabled khởi tạo là true và cho phép bật/tắt', () async {
      final appGlassSrc = File('lib/core/theme/app_glass.dart').readAsStringSync();
      expect(
        appGlassSrc.contains('ValueNotifier<bool>(true)'),
        isTrue,
      );
      expect(
        appGlassSrc.contains('defaultValue: true'),
        isTrue,
      );

      await AppGlassSettings.setEnabled(false);
      expect(AppGlassSettings.enabled.value, isFalse);
      await AppGlassSettings.setEnabled(true);
      expect(AppGlassSettings.enabled.value, isTrue);
    });
  });

  group('#24 — Bong bóng nổi kéo xuống cạnh dưới để tắt', () {
    testWidgets('kéo bong bóng xuống vùng đáy hiện chỉ báo và thả tay sẽ đóng',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);

      var bubbleOpen = true;
      var bubblePos = const Offset(40, 200);

      await tester.pumpWidget(
        _localizedHost(
          StatefulBuilder(
            builder: (context, setState) {
              final screenSize = MediaQuery.sizeOf(context);
              return Stack(
                fit: StackFit.expand,
                children: [
                  const SizedBox.expand(),
                  if (bubbleOpen)
                    Positioned(
                      left: bubblePos.dx,
                      top: bubblePos.dy,
                      child: GestureDetector(
                        key: const Key('demo_floating_bubble'),
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (_) {
                          FloatingBubbleDismissController.instance.startDrag();
                        },
                        onPanUpdate: (d) {
                          setState(() => bubblePos += d.delta);
                          FloatingBubbleDismissController.instance.updateDrag(
                            globalPoint: d.globalPosition,
                            screenSize: screenSize,
                          );
                        },
                        onPanEnd: (_) {
                          if (FloatingBubbleDismissController.instance.endDrag()) {
                            setState(() => bubbleOpen = false);
                          }
                        },
                        child: const ColoredBox(
                          color: AppColors.jade,
                          child: SizedBox(width: 56, height: 56),
                        ),
                      ),
                    ),
                  const FloatingBubbleDismissZone(bottomOffset: 16),
                ],
              );
            },
          ),
        ),
      );

      expect(find.byKey(floatingBubbleDismissZoneKey), findsNothing);

      final gesture = await tester.startGesture(const Offset(68, 228));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();

      expect(find.byKey(floatingBubbleDismissZoneKey), findsOneWidget);
      expect(FloatingBubbleDismissController.instance.isHoveringDismiss, isFalse);

      // Kéo sâu xuống cạnh dưới (y = 758 >= 800 - 96 = 704)
      await gesture.moveBy(const Offset(0, 410));
      await tester.pump();
      expect(FloatingBubbleDismissController.instance.isHoveringDismiss, isTrue);

      await gesture.up();
      await tester.pump();

      expect(bubbleOpen, isFalse);
      expect(find.byKey(const Key('demo_floating_bubble')), findsNothing);
      expect(find.byKey(floatingBubbleDismissZoneKey), findsNothing);
    });

    test('cả 3 bong bóng Flutter và 2 overlay Android đều nối cử chỉ kéo xuống tắt', () {
      for (final path in const [
        'lib/screens/tools/word_list/wordlist_bubble.dart',
        'lib/features/cabin/widgets/live_caption_bubble.dart',
        'lib/screens/main_shell.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(
          src.contains('FloatingBubbleDismissController.instance'),
          isTrue,
          reason: '$path chưa nối vùng kéo tắt cạnh dưới',
        );
      }
      expect(
        File('android/app/src/main/kotlin/com/in4up/dictionary/DictionaryBubbleService.kt')
            .readAsStringSync()
            .contains('inDismissZone'),
        isTrue,
      );
      expect(
        File('android/app/src/main/kotlin/com/in4up/screentranslate/ScreenTranslateService.kt')
            .readAsStringSync()
            .contains('onDismissHoverChanged'),
        isTrue,
      );
    });
  });

  group('#25 — Độ tương phản 2 thanh chọn ở Tab Hiểu khi trống', () {
    testWidgets('QuickButton Thêm âm thanh & Thêm văn bản đạt tương phản AAA (>= 7:1)',
        (tester) async {
      await tester.pumpWidget(
        _localizedHost(
          Column(
            children: [
              QuickButton(
                key: const Key('qb_audio'),
                icon: Icons.headphones,
                label: 'Thêm âm thanh',
                color: AppColors.jade,
                onTap: () {},
              ),
              QuickButton(
                key: const Key('qb_text'),
                icon: Icons.menu_book,
                label: 'Thêm văn bản',
                color: TabPalette.understand.color,
                onTap: () {},
              ),
              const QuickButton(
                key: Key('qb_disabled'),
                icon: Icons.lock_outline,
                label: 'Tạm khóa',
                color: AppColors.jade,
                onTap: null,
              ),
            ],
          ),
        ),
      );

      for (final key in const [Key('qb_audio'), Key('qb_text')]) {
        final btn = tester.widget<ElevatedButton>(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(ElevatedButton),
          ),
        );
        final bg = btn.style!.backgroundColor!.resolve(const <WidgetState>{})!;
        final fg = btn.style!.foregroundColor!.resolve(const <WidgetState>{})!;
        expect(
          _wcagContrast(bg, fg),
          greaterThanOrEqualTo(7.0),
          reason: '$key phải có chữ tương phản rõ trên nền màu (không xanh-trên-xanh)',
        );
      }

      final disabledBtn = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const Key('qb_disabled')),
          matching: find.byType(ElevatedButton),
        ),
      );
      final disabledBg = disabledBtn.style!.backgroundColor!
          .resolve(const <WidgetState>{WidgetState.disabled})!;
      final disabledFg = disabledBtn.style!.foregroundColor!
          .resolve(const <WidgetState>{WidgetState.disabled})!;
      expect(_wcagContrast(disabledBg, disabledFg), greaterThanOrEqualTo(4.5));
    });
  });

  group('#26 — Tùy chỉnh giao diện shell: các công tắc liên quan Sara rõ tương phản', () {
    testWidgets('3 tùy chọn Sara hiển thị rõ ràng và núm gạt tương phản >= 7:1 với rãnh bật',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          theme: AppTheme.dark(glass: true),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const ShellUiSettingsScreen(),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      void verifyVisibleSwitchContrast() {
        final tiles =
            tester.widgetList<SwitchListTile>(find.byType(SwitchListTile));
        for (final tile in tiles) {
          if (tile.activeTrackColor != null && tile.activeThumbColor != null) {
            expect(
              _wcagContrast(tile.activeTrackColor!, tile.activeThumbColor!),
              greaterThanOrEqualTo(7.0),
              reason: 'Núm gạt đang bật không được trùng màu với rãnh xanh ngọc',
            );
          }
        }
      }

      verifyVisibleSwitchContrast();
      final scrollable = find.byType(Scrollable).first;
      for (final label in const [
        'Gợi ý chủ động từ Sara',
        'Khẩu hình Sara trong trò chuyện',
        'Hiện khẩu hình Sara khi đọc',
      ]) {
        await tester.scrollUntilVisible(
          find.text(label),
          240,
          scrollable: scrollable,
        );
        await tester.pump();
        expect(find.text(label), findsOneWidget);
        verifyVisibleSwitchContrast();
      }
    });
  });

  group('#27 — Icon sấm sét (Tools) hiển thị thêm phân vùng khám phá cuối bảng', () {
    testWidgets('công cụ tab khác nằm ở vùng Khám phá thêm mờ nhẹ và bấm mở được ngay',
        (tester) async {
      String? selectedToolId;
      const primaryTools = [
        ToolItem(
          id: 'read_library',
          title: 'Thư viện đọc',
          subtitle: 'Gần đây · Cloud · Thiết bị',
          icon: Icons.local_library_rounded,
          color: Colors.blue,
        ),
      ];
      const otherTools = [
        ToolItem(
          id: 'live_cabin',
          title: 'Dịch Live Cabin',
          subtitle: 'Dịch song song từ giọng nói',
          icon: Icons.interpreter_mode_rounded,
          color: Colors.green,
        ),
      ];

      await tester.pumpWidget(
        _localizedHost(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                selectedToolId = await showToolsOverlayV2(
                  context,
                  tools: primaryTools,
                  otherTools: otherTools,
                );
              },
              child: const Text('Mở Tools'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở Tools'));
      await tester.pumpAndSettle();

      expect(find.text('Thư viện đọc'), findsOneWidget);
      expect(find.byKey(const Key('tools_overlay_other_section')), findsOneWidget);
      expect(find.text('Khám phá thêm · Công cụ các tab khác'), findsOneWidget);
      expect(find.text('Dịch Live Cabin'), findsOneWidget);

      final mutedWrapper = tester.widget<Opacity>(
        find.ancestor(
          of: find.text('Dịch Live Cabin'),
          matching: find.byType(Opacity),
        ).first,
      );
      expect(mutedWrapper.opacity, closeTo(0.72, 0.01));

      await tester.tap(find.text('Dịch Live Cabin'));
      await tester.pumpAndSettle();
      expect(selectedToolId, 'live_cabin');
    });
  });

  group('#31 — Thứ tự nguồn phát: tách tay nắm kéo khỏi nút gạt Switch', () {
    testWidgets('chỉ có 1 tay nắm kéo bên trái, không sinh tay nắm mặc định đè lên Switch bên phải',
        (tester) async {
      final ttsSrc =
          File('lib/features/tts/widgets/tts_settings_section.dart')
              .readAsStringSync();
      expect(ttsSrc.contains('buildDefaultDragHandles: false'), isTrue);
      expect(ttsSrc.contains("ValueKey('tts-engine-drag-\${engine.id}')"), isTrue);
      expect(ttsSrc.contains("ValueKey('tts-engine-switch-\${engine.id}')"), isTrue);

      final items = ['edge', 'piper'];
      final enabled = {'edge': true, 'piper': true};

      await tester.pumpWidget(
        _localizedHost(
          StatefulBuilder(
            builder: (context, setState) {
              return ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorder: (oldIndex, newIndex) {
                  setState(() {
                    if (newIndex > oldIndex) newIndex--;
                    final moved = items.removeAt(oldIndex);
                    items.insert(newIndex, moved);
                  });
                },
                itemBuilder: (context, index) {
                  final id = items[index];
                  return ListTile(
                    key: ValueKey(id),
                    leading: ReorderableDragStartListener(
                      key: ValueKey('tts-engine-drag-$id'),
                      index: index,
                      child: const SizedBox(
                        width: 40,
                        height: 44,
                        child: Icon(Icons.drag_indicator_rounded),
                      ),
                    ),
                    title: Text(id),
                    trailing: Switch(
                      key: ValueKey('tts-engine-switch-$id'),
                      value: enabled[id]!,
                      activeTrackColor: AppColors.jade,
                      activeThumbColor: AppColors.glassDeep,
                      inactiveTrackColor: AppSurfaceTone.base,
                      onChanged: (v) => setState(() => enabled[id] = v),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );

      // Chỉ có đúng 2 ReorderableDragStartListener (1 cho mỗi hàng, ở bên trái),
      // không có listener thứ 3/4 do ReorderableListView tự chèn ở bên phải.
      expect(find.byType(ReorderableDragStartListener), findsNWidgets(2));

      final dragRect = tester.getRect(find.byKey(const Key('tts-engine-drag-edge')));
      final switchRect = tester.getRect(find.byKey(const Key('tts-engine-switch-edge')));
      expect(
        dragRect.right,
        lessThan(switchRect.left - 40),
        reason: 'Tay nắm kéo bên trái và nút gạt bên phải phải tách biệt hoàn toàn',
      );

      // Bấm Switch chỉ đổi trạng thái bật/tắt, không bị tay nắm kéo nuốt chạm.
      await tester.tap(find.byKey(const Key('tts-engine-switch-edge')));
      await tester.pump();
      expect(enabled['edge'], isFalse);
      expect(items, ['edge', 'piper']);
    });
  });
}
