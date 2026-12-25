import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/widgets/read_background_picker.dart';

class _Reader extends ChangeNotifier implements TextProvider {
  @override
  ReadBackground? readBackground;

  @override
  void setReadBackground(ReadBackground? value) {
    readBackground = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Aa choices stay open and update the reading surface', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final reader = _Reader();
    addTearDown(reader.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: AnimatedBuilder(
            animation: reader,
            builder: (context, _) {
              final palette = ReadBackgroundPalette.resolve(
                reader.readBackground,
                systemBrightness: Brightness.light,
                seed: Theme.of(context).colorScheme.primary,
              );
              return SingleChildScrollView(
                child: Column(children: [
                  ColoredBox(
                    key: const Key('test-reading-surface'),
                    color: palette?.surface ?? Colors.black,
                    child: const SizedBox(width: 100, height: 40),
                  ),
                  ReadBackgroundPicker(textProvider: reader),
                ]),
              );
            },
          ),
        ),
      ),
    ));

    final legacy = find.byKey(const ValueKey('read-background-legacy'));
    expect(tester.widget<ChoiceChip>(legacy).selected, isTrue);
    for (final option in ReadBackground.values) {
      final key = find.byKey(ValueKey('read-background-${option.name}'));
      await tester.ensureVisible(key);
      await tester.tap(key);
      await tester.pumpAndSettle();
      expect(reader.readBackground, option);
      final expected = ReadBackgroundPalette.resolve(option,
          systemBrightness: Brightness.light,
          seed: ThemeData.light().colorScheme.primary)!;
      expect(tester.widget<ColoredBox>(find.byKey(const Key('test-reading-surface'))).color,
          expected.surface);
      expect(tester.widget<ChoiceChip>(key).selected, isTrue);
      expect(find.byType(ReadBackgroundPicker), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    final surface = tester.widget<ColoredBox>(find.byKey(const Key('test-reading-surface')));
    expect(surface.color, const Color(0xFF14110D));
    await tester.ensureVisible(legacy);
    await tester.tap(legacy);
    await tester.pumpAndSettle();
    expect(reader.readBackground, isNull);
    expect(tester.widget<ChoiceChip>(legacy).selected, isTrue);
    expect(tester.widget<ColoredBox>(find.byKey(const Key('test-reading-surface'))).color,
        Colors.black);
  });
}
