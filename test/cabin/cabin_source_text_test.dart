import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_text_focus.dart';
import 'package:in4up/features/cabin/widgets/cabin_source_text.dart';

void main() {
  testWidgets('exact saved range is bold and underlined without replacing source text', (tester) async {
    final focus = CabinTextFocus.tryCreate(snapshot: 'word then word', text: 'word',
        start: 10, end: 14)!;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinSourceText(
        text: 'word then word', focus: focus))));
    final text = tester.widget<SelectableText>(find.byType(SelectableText));
    final span = text.textSpan!;
    expect(span.toPlainText(), 'word then word');
    final children = span.children!.cast<TextSpan>();
    expect(children.first.text, 'word then ');
    expect(children[1].text, 'word');
    expect(children[1].style!.fontWeight, FontWeight.bold);
    expect(children[1].style!.decoration, TextDecoration.underline);
    expect(children[1].style!.backgroundColor,
        Theme.of(tester.element(find.byType(CabinSourceText))).colorScheme.secondaryContainer);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edited source falls back to selectable plain text, not a nearby match', (tester) async {
    final focus = CabinTextFocus.tryCreate(snapshot: 'Hello world', text: 'world',
        start: 6, end: 11)!;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinSourceText(
        text: 'Hello edited world', focus: focus))));
    final text = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(text.data, 'Hello edited world');
    expect(text.textSpan, isNull);
  });

  testWidgets('missing legacy focus remains readable with large text and RTL', (tester) async {
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: const Directionality(textDirection: TextDirection.rtl,
        child: Scaffold(body: CabinSourceText(text: 'مرحبا بالعالم'))),
    )));
    final text = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(text.data, 'مرحبا بالعالم');
    expect(text.style!.height, 1.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CJK source and selection stay intact in the highlighted span', (tester) async {
    final focus = CabinTextFocus.tryCreate(snapshot: '你好世界', text: '世', start: 2, end: 3)!;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CabinSourceText(
        text: '你好世界', focus: focus))));
    final span = tester.widget<SelectableText>(find.byType(SelectableText)).textSpan!;
    expect(span.toPlainText(), '你好世界');
    expect((span.children![1] as TextSpan).text, '世');
    expect(tester.takeException(), isNull);
  });
}
