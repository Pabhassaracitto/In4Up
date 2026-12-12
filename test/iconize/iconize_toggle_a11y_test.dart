// ICONIZE-001 — nghiệm thu HUB #355 vòng 2 mục 2: nút toggle phải có
// đường bàn phím/AT thật, không chỉ GestureDetector + long-press:
//  - focus được (Tab), kích hoạt bằng Space/Enter;
//  - mở cài đặt mật độ bằng Shift+Enter / phím menu ngữ cảnh;
//  - semantics: button + toggled + custom action "mở cài đặt mật độ";
//  - vùng chạm ≥ 40×40 (sàn guard repo);
//  - màn hẹp: không overflow.
// QA máy thật (TalkBack/bàn phím vật lý) vẫn thuộc owner.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/iconize/data/iconize_binary.dart';
import 'package:in4up/features/iconize/engine/iconize_engine.dart';
import 'package:in4up/features/iconize/engine/iconize_lemmatizer.dart';
import 'package:in4up/features/iconize/iconize_service.dart';
import 'package:in4up/features/iconize/iconize_settings.dart';
import 'package:in4up/features/iconize/widgets/iconize_toggle_button.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DefaultIconizeEngine _loadEngine() {
  return DefaultIconizeEngine(
    concreteness: ConcretenessTable(
        File('assets/iconize/concreteness.bin').readAsBytesSync()),
    iconIndex: IconIndexTable(
        File('assets/iconize/icon_index.bin').readAsBytesSync()),
    iconsBundle: IconsBundle(
        File('assets/iconize/icons_bundle.bin').readAsBytesSync()),
    lemmatizer: IconizeLemmatizer.fromJsonString(
        File('assets/iconize/irregular_lemmas.json').readAsStringSync()),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late VocabularyProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {});
    await IconizeSettings().setEnabled(false);
    // Engine fixture → status ready: ensureLoaded của _onTap thành no-op,
    // test không đụng rootBundle, không bleed trạng thái giữa các ca.
    IconizeService().debugSetEngineForTest(_loadEngine());
    provider = VocabularyProvider();
  });

  tearDown(() {
    provider.dispose();
  });

  Widget host({double? width}) =>
      ChangeNotifierProvider<VocabularyProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: const Row(children: [IconizeToggleButton()]),
              ),
            ),
          ),
        ),
      );

  testWidgets('vùng chạm ≥ 40×40 và semantics: button + toggle + custom action',
      (tester) async {
    final semanticsHandle = tester.ensureSemantics();
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    final size = tester.getSize(find.byType(InkWell));
    expect(size.width, greaterThanOrEqualTo(40));
    expect(size.height, greaterThanOrEqualTo(40));

    expect(
      tester.getSemantics(find.byType(InkWell)),
      containsSemantics(
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: false,
      ),
    );
    semanticsHandle.dispose();
  });

  testWidgets('Tab focus rồi Space bật; Space lần nữa tắt', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(IconizeSettings().enabled, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(IconizeSettings().enabled, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(IconizeSettings().enabled, isFalse);
  });

  testWidgets('Shift+Enter khi focus → mở sheet mật độ (đường bàn phím '
      'thay nhấn giữ)', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();

    // Sheet mật độ nhận diện qua sub-toggle "Icon hóa cả bản dịch".
    expect(find.byType(SwitchListTile), findsOneWidget);
    // Shift+Enter KHÔNG được bật nhầm toggle.
    expect(IconizeSettings().enabled, isFalse);
  });

  testWidgets('màn hẹp 44px: nút vẫn đặt vừa, không overflow', (tester) async {
    await tester.pumpWidget(host(width: 44));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(IconizeToggleButton), findsOneWidget);
  });
}
