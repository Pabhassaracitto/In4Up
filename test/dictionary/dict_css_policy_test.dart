import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' as material;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/services/dict_css_policy.dart';
import 'package:in4up/features/dictionary/widgets/dict_source_entries.dart';
import 'package:in4up/features/dictionary/widgets/dict_source_styles.dart';

DictInfo info(List<String> css) => DictInfo(id: 'd', name: 'd', entryCount: 1,
    dbPath: '/unused', importedAt: DateTime.utc(2026), cssPaths: css);

void main() {
  test('only simple selectors and allowed typography affect the source', () {
    final css = DictCssPolicy.parse([
      'span {font-weight:normal; color:red} '
      '.word {font-weight:bold; font-style:italic; background:url(https://evil)} '
      '#target {font-weight:normal; text-decoration:underline} '
      '.word:hover {font-style:normal} div .word {font-style:normal} '
      '@import url(https://evil);'
    ]);
    final element = html.parseFragment('<span class="word" id="target">hello</span>').children.single;
    final style = css.styleFor(element);
    expect(style.fontWeight, material.FontWeight.normal);
    expect(style.fontStyle, material.FontStyle.italic);
    expect(style.decoration, material.TextDecoration.underline);
    expect(style.color, isNotNull);
    expect(style.color!.computeLuminance(), greaterThanOrEqualTo(0.35));
    expect(style.backgroundColor, isNull);
    final text = dictionaryTextSpans('<span class="word">hello</span>', css: css);
    expect((text.children!.single as material.TextSpan).style!.fontWeight, material.FontWeight.bold);
    final inline = dictionaryTextSpans('<span class="word" style="font-weight:normal">hello</span>', css: css);
    expect((inline.children!.single as material.TextSpan).style!.fontWeight, material.FontWeight.normal);
  });

  test('bounded colour, size, font and block presentation are applied', () {
    final css = DictCssPolicy.parse([
      '.sense {color:#003366; font-size:18px; font-family:Georgia, serif; '
      'text-align:center; margin-bottom:8px; padding-left:12px; '
      'background-color:#223344} '
      'span.bad {color:rgb(300,0,0); font-size:999px; '
      'font-family:url(https://evil/x); margin-top:999px}',
    ]);
    final sense = html.parseFragment('<div class="sense">x</div>').children.single;
    final style = css.styleFor(sense);
    expect(style.color, isNotNull);
    expect(style.fontSize, 18);
    expect(style.fontFamily, 'serif');
    expect(style.backgroundColor, isNotNull);
    final block = css.blockStyleFor(sense);
    expect(block.align, material.TextAlign.center);
    expect(block.marginBottom, 8);
    expect(block.paddingLeft, 12);
    final bad = html.parseFragment('<span class="bad">x</span>').children.single;
    final badStyle = css.styleFor(bad);
    expect(badStyle.color, isNull);
    expect(badStyle.fontSize, 30);
    expect(badStyle.fontFamily, isNull);
    expect(css.blockStyleFor(bad).marginTop, 24);
    final inline = safeDictionaryInlineStyle(
        'color:#ffcc00; font-size:20px; background-color:#000000');
    expect(inline.color, isNotNull);
    expect(inline.fontSize, 20);
    expect(inline.backgroundColor, isNotNull);
  });

  test('compound and descendant typography cascades without executing nested rules', () {
    final css = DictCssPolicy.parse([
      '@charset "UTF-8"; @import url(https://evil); '
      'div.entry span.hw {font-weight:bold} '
      '.entry .hw {font-style:italic} '
      'span.hw:hover {text-decoration:underline} '
      '@media screen { .hw {text-decoration:underline} } '
      'span.hw {font-weight:normal}',
    ]);
    final root = html.parseFragment('<div class="entry"><span class="hw">word</span></div>');
    final element = root.querySelector('span')!;
    final style = css.styleFor(element);
    expect(style.fontWeight, material.FontWeight.bold);
    expect(style.fontStyle, material.FontStyle.italic);
    expect(style.decoration, isNull);
    final unrelated = html.parseFragment('<span class="hw">word</span>').children.single;
    expect(css.styleFor(unrelated).fontWeight, material.FontWeight.normal);
    expect(css.styleFor(unrelated).fontStyle, isNull);
  });

  test('only bounded registered CSS files are read, invalid UTF8 and oversized files fail', () async {
    final dir = await Directory.systemTemp.createTemp('dict-css-');
    addTearDown(() => dir.delete(recursive: true));
    final cssFile = File('${dir.path}/dict.css');
    await cssFile.writeAsString('.word {font-weight:bold}');
    final css = await DictCssPolicy.load(info([cssFile.path]));
    final element = html.parseFragment('<span class="word">x</span>').children.single;
    expect(css.styleFor(element).fontWeight, material.FontWeight.bold);
    await cssFile.writeAsBytes(List.filled(DictCssPolicy.maxFileBytes + 1, 65));
    await expectLater(DictCssPolicy.load(info([cssFile.path])), throwsFormatException);
    await cssFile.writeAsBytes([0xff, 0xfe]);
    await expectLater(DictCssPolicy.load(info([cssFile.path])), throwsFormatException);
    await expectLater(DictCssPolicy.load(info(List.filled(5, cssFile.path))), throwsFormatException);
  });

  testWidgets('applies styles only after a successful user request', (tester) async {
    final revision = ValueNotifier<int>(0);
    final dict = info(['/registered.css']);
    final element = html.parseFragment('<span class="word">x</span>').children.single;
    await tester.pumpWidget(material.MaterialApp(home: material.Scaffold(body:
      DictSourceStyles(dictId: 'd', info: dict, sourceChanges: revision,
        load: (_) async => DictCssPolicy.parse(['.word{font-weight:bold}']),
        contentBuilder: (_, css) => material.Text(
          css.styleFor(element).fontWeight == material.FontWeight.bold ? 'bold' : 'plain'),
      ))));
    expect(find.text('plain'), findsOneWidget);
    await tester.tap(find.byType(material.TextButton));
    await tester.pump();
    expect(find.text('bold'), findsOneWidget);
    revision.value++;
    await tester.pump();
    expect(find.text('plain'), findsOneWidget);
    await tester.pumpWidget(const material.SizedBox.shrink());
    revision.dispose();
  });

  testWidgets('loads on tap, drops late results after source revision', (tester) async {
    final revision = ValueNotifier<int>(0);
    final future = Completer<DictCssPolicy>();
    var loads = 0;
    final dict = info(['/registered.css']);
    final element = html.parseFragment('<span class="word">x</span>').children.single;
    await tester.pumpWidget(material.MaterialApp(home: material.Scaffold(body:
      DictSourceStyles(dictId: 'd', info: dict, sourceChanges: revision,
        load: (_) { loads++; return future.future; },
        contentBuilder: (_, css) => material.Text(
          css.styleFor(element).fontWeight == material.FontWeight.bold ? 'bold' : 'plain'),
      ))));
    expect(loads, 0);
    expect(find.text('plain'), findsOneWidget);
    await tester.tap(find.byType(material.TextButton));
    await tester.pump();
    revision.value++;
    await tester.pump();
    future.complete(DictCssPolicy.parse(['.word{font-weight:bold}']));
    await tester.pump();
    expect(find.text('plain'), findsOneWidget);
    expect(find.text('bold'), findsNothing);
    await tester.pumpWidget(const material.SizedBox.shrink());
    revision.dispose();
  });
}
