import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/widgets/video_cue_study_sheet.dart';
import 'package:in4up/features/youtube/models/yt_subtitle.dart';
import 'package:in4up/features/youtube/services/yt_word_state_store.dart';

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
  testWidgets('selection shares explicit word state and clears without touching cue', (tester) async {
    var disk = '{"lovely":"known","other":"ignored"}';
    final store = YtWordStateStore.forTest(
      read: () async => disk,
      write: (value) async { disk = value; },
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoCueStudySheet(
      text: 'A lovely world!', wordStateStore: store,
      onDictionary: (_) {}, onTranslate: (_) {},
    ))));
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    final selectable = tester.widget<SelectableText>(find.byType(SelectableText));
    selectable.onSelectionChanged!(const TextSelection(baseOffset: 2, extentOffset: 8), SelectionChangedCause.tap);
    await tester.pumpAndSettle();
    expect(store.stateOf('lovely'), WordState.known);
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(store.stateOf('lovely'), WordState.learning);
    expect(jsonDecode(disk), {'lovely': 'learning', 'other': 'ignored'});
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(store.stateOf('lovely'), WordState.unknown);
    expect(jsonDecode(disk), {'other': 'ignored'});
    expect(tester.widget<SelectableText>(find.byType(SelectableText)).data, 'A lovely world!');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('storage error is visible and a failed write is not selected', (tester) async {
    final store = YtWordStateStore.forTest(
      read: () async => '{}',
      write: (_) async => throw StateError('disk full'),
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VideoCueStudySheet(
      text: 'word', wordStateStore: store,
      onDictionary: (_) {}, onTranslate: (_) {},
    ))));
    tester.widget<SelectableText>(find.byType(SelectableText)).onSelectionChanged!(
      const TextSelection(baseOffset: 0, extentOffset: 4), SelectionChangedCause.tap);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.check_circle_outline));
    await tester.pumpAndSettle();
    expect(store.stateOf('word'), WordState.unknown);
    expect(find.text('Could not read or save word status. Please try again.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

}
