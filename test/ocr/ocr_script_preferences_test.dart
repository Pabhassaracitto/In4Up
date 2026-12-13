import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_script_picker.dart';
import 'package:in4up/features/ocr/ocr_script_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('missing or invalid preference safely falls back to Latin', () async {
    expect(await OcrScriptPreferences.readLastUsed(), OcrScript.latin);

    SharedPreferences.setMockInitialValues({
      OcrScriptPreferences.key: 'not-a-script',
    });
    expect(await OcrScriptPreferences.readLastUsed(), OcrScript.latin);

    SharedPreferences.setMockInitialValues({
      OcrScriptPreferences.key: 42,
    });
    expect(await OcrScriptPreferences.readLastUsed(), OcrScript.latin);
  });

  test('remembers only valid script names and restores them', () async {
    await OcrScriptPreferences.remember(OcrScript.chinese);
    expect(await OcrScriptPreferences.readLastUsed(), OcrScript.chinese);
  });

  testWidgets('picker preselects and remembers the last explicit choice', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      OcrScriptPreferences.key: OcrScript.chinese.name,
    });
    OcrScript? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await OcrScriptPicker.show(context);
              },
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    expect(find.text('Chinese script'), findsOneWidget);
    final selectedTile = find.ancestor(
      of: find.text('Chinese script'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: selectedTile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );

    await tester.tap(find.text('Devanagari script'));
    await tester.pumpAndSettle();
    expect(selected, OcrScript.devanagari);
    expect(await OcrScriptPreferences.readLastUsed(), OcrScript.devanagari);

    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    final restoredTile = find.ancestor(
      of: find.text('Devanagari script'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: restoredTile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });
}
