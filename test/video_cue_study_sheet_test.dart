import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/widgets/video_cue_study_sheet.dart';

void main() {
  testWidgets('only an explicit selection is sent to dictionary; translation defaults to cue', (tester) async {
    const text = 'A lovely world!';
    String? lookup;
    String? translated;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoCueStudySheet(
      text: text,
      onDictionary: (value) => lookup = value,
      onTranslate: (value) => translated = value,
    ))));

    expect(tester.widget<TextButton>(find.ancestor(
      of: find.byIcon(Icons.menu_book), matching: find.byWidgetPredicate((w) => w is TextButton),
    )).onPressed, isNull);
    await tester.tap(find.text('Translate'));
    expect(translated, text);

    final selectable = tester.widget<SelectableText>(find.byType(SelectableText));
    selectable.onSelectionChanged!(const TextSelection(baseOffset: 2, extentOffset: 8), SelectionChangedCause.tap);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.menu_book));
    expect(lookup, 'lovely');
    await tester.tap(find.text('Translate'));
    expect(translated, 'lovely');

    selectable.onSelectionChanged!(const TextSelection.collapsed(offset: 8), SelectionChangedCause.tap);
    await tester.pump();
    expect(tester.widget<TextButton>(find.ancestor(
      of: find.byIcon(Icons.menu_book), matching: find.byWidgetPredicate((w) => w is TextButton),
    )).onPressed, isNull);
    await tester.tap(find.text('Translate'));
    expect(translated, text);
  });

  testWidgets('invalid selection cannot escape cue bounds', (tester) async {
    String? translated;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoCueStudySheet(
      text: 'Text', onDictionary: (_) {}, onTranslate: (value) => translated = value,
    ))));
    final selectable = tester.widget<SelectableText>(find.byType(SelectableText));
    selectable.onSelectionChanged!(const TextSelection(baseOffset: 0, extentOffset: 99), SelectionChangedCause.tap);
    await tester.pump();
    await tester.tap(find.text('Translate'));
    expect(translated, 'Text');
  });
}
