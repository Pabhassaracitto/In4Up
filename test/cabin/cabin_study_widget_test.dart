import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/widgets/cabin_source_button.dart';
import 'package:in4up/features/cabin/widgets/cabin_study_action.dart';
import 'package:in4up/features/learn_by_heart/models/learn_by_heart_item.dart';
import 'package:in4up/features/learn_by_heart/screens/item_editor_dialog.dart';
import 'package:in4up/models/cabin_source_anchor.dart';

void main() {
  final session = CabinSession(id: 's', dirPath: '/local-only', title: 'Session',
      createdAt: DateTime(2026), sourceLang: 'en', targetLang: 'ja');
  const entry = CabinTranscriptEntry(offset: Duration(seconds: 2), sourceText: 'Hello');

  testWidgets('snapshot action stops playback and asks consent before provider access', (tester) async {
    var stops = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinStudyAction(
      session: session, entry: entry, beforeOpen: () async { stops++; },
    ))));
    await tester.tap(find.byIcon(Icons.bookmark_add_outlined));
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    // No provider is installed: cancel must not touch storage or open recall.
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing local source is explicit and repeated taps are disabled', (tester) async {
    final resolving = Completer<CabinSession?>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinSourceButton(
      source: const CabinSourceAnchor(sessionId: 's', offsetMs: 2000),
      beforeOpen: () async {}, resolve: (_) { calls++; return resolving.future; },
    ))));
    await tester.tap(find.byIcon(Icons.my_location_outlined));
    await tester.pump();
    expect(tester.widget<IconButton>(find.byType(IconButton)).onPressed, isNull);
    resolving.complete(null);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a recall snapshot preserves its portable Cabin anchor', (tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const anchor = CabinSourceAnchor(sessionId: 's', entryId: 'line', offsetMs: 2000);
    final original = LearnByHeartItem(id: 'item', title: 'Session', paliText: 'Hello',
        vietnameseText: 'こんにちは', sourceLang: 'en', targetLang: 'ja',
        createdAt: DateTime(2026), cabinSource: anchor);
    LearnByHeartItem? saved;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Scaffold(
      body: TextButton(onPressed: () async {
        saved = await showDialog<LearnByHeartItem>(context: context,
            builder: (_) => ItemEditorDialog(initialItem: original));
      }, child: const Text('Open')),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    expect(saved?.cabinSource?.toJson(), anchor.toJson());
    expect(tester.takeException(), isNull);
  });
}
