import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_search_index.dart';
import 'package:in4up/features/mascot/widgets/mascot_palette.dart';

const _entries = [
  MascotSearchEntry(id: 'one', kind: MascotSearchKind.tool, title: 'Alpha'),
  MascotSearchEntry(id: 'two', kind: MascotSearchKind.tool, title: 'Beta'),
];

Future<void> _openPalette(
  WidgetTester tester, {
  Future<List<MascotSearchEntry>> Function()? loadAdditionalEntries,
  ValueChanged<String?>? onResult,
  double keyboardHeight = 0,
}) async {
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        viewInsets: EdgeInsets.only(bottom: keyboardHeight),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Builder(builder: (context) {
        return ElevatedButton(
          onPressed: () async {
            final result = await showMascotPalette(
              context,
              entries: _entries,
              loadAdditionalEntries: loadAdditionalEntries,
            );
            onResult?.call(result);
          },
          child: const Text('Open'),
        );
      }),
    ),
  ));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('focus, search and keyboard selection remain responsive',
      (tester) async {
    String? result;
    await _openPalette(tester, onResult: (value) => result = value);
    expect(find.byType(MascotPaletteSheet), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
    final parentFocus = tester.widget<Focus>(find.ancestor(
      of: find.byType(TextField),
      matching: find.byWidgetPredicate(
        (widget) => widget is Focus && widget.onKeyEvent != null,
      ),
    ).first);
    expect(parentFocus.focusNode, isNot(same(field.focusNode)));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(result, 'two');
    expect(find.byType(MascotPaletteSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delayed entries do not block opening, search or dismissal',
      (tester) async {
    final pending = Completer<List<MascotSearchEntry>>();
    await _openPalette(tester, loadAdditionalEntries: () => pending.future);
    await tester.enterText(find.byType(TextField), 'gamma');
    await tester.pump();
    expect(find.text('Alpha'), findsNothing);

    pending.complete(const [
      MascotSearchEntry(
          id: 'file:3', kind: MascotSearchKind.file, title: 'Gamma'),
    ]);
    await tester.pump();
    expect(find.text('Gamma'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MascotPaletteSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading suggestions preserves the keyboard selection',
      (tester) async {
    final pending = Completer<List<MascotSearchEntry>>();
    String? result;
    await _openPalette(tester,
        loadAdditionalEntries: () => pending.future,
        onResult: (value) => result = value);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    pending.complete(const [
      MascotSearchEntry(
          id: 'file:3', kind: MascotSearchKind.file, title: 'Gamma', boost: 1),
    ]);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(result, 'two');
  });

  testWidgets('closing before a slow load completes is safe', (tester) async {
    final pending = Completer<List<MascotSearchEntry>>();
    await _openPalette(tester, loadAdditionalEntries: () => pending.future);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    pending.complete(_entries);
    await tester.pump();
    expect(find.byType(MascotPaletteSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an auxiliary load failure leaves core entries usable',
      (tester) async {
    await _openPalette(tester,
        loadAdditionalEntries: () async => throw StateError('unavailable'));
    expect(find.text('Alpha'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MascotPaletteSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile keyboard leaves the search and results accessible',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? result;
    await _openPalette(tester,
        keyboardHeight: 350, onResult: (value) => result = value);
    expect(tester.getBottomLeft(find.byType(TextField)).dy, lessThan(450));
    expect(tester.getBottomLeft(find.text('Alpha')).dy, lessThan(450));
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    expect(result, 'one');
    expect(tester.takeException(), isNull);
  });
}
