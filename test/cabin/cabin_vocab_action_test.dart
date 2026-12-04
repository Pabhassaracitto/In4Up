import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/widgets/cabin_vocab_action.dart';

void main() {
  final session = CabinSession(id: 's', dirPath: '/local', title: 'Test',
      createdAt: DateTime(2026), sourceLang: 'en', targetLang: 'ja');
  const entry = CabinTranscriptEntry(offset: Duration.zero, sourceText: 'Hello world');

  testWidgets('cancel selection stops playback but never accesses vocabulary provider', (tester) async {
    var stops = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinVocabAction(
        session: session, entry: entry, beforeOpen: () async { stops++; }))));
    await tester.tap(find.byIcon(Icons.playlist_add));
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unrelated selection cannot advance to the details/save sheet', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinVocabAction(
        session: session, entry: entry, beforeOpen: () async {}))));
    await tester.tap(find.byIcon(Icons.playlist_add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'not in source');
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byType(TextFormField)).controller!.text, 'not in source');
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty transcript does not expose an enabled save action', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinVocabAction(
        session: session, entry: const CabinTranscriptEntry(offset: Duration.zero, sourceText: ' '),
        beforeOpen: () async {}))));
    expect(tester.widget<TextButton>(find.byWidgetPredicate((widget) => widget is TextButton)).onPressed, isNull);
  });
}
