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
    // DICT-CONTRAST-001 — trước đây chỉ khẳng định luminance >= 0.35, một
    // ngưỡng KHÔNG liên quan tới tương phản thật (0.36 vẫn chìm trên nền
    // #10151c). Nay khẳng định đúng thứ người dùng cần: tỉ lệ tương phản
    // WCAG so với nền thật của khung bản gốc.
    expect(
      contrastRatio(style.color!, const material.Color(0xFF10151C)),
      greaterThanOrEqualTo(4.5),
    );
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

  // ── DICT-CONTRAST-001 ────────────────────────────────────────────────
  // Lỗi người dùng thấy: từ điển Longman/Oxford có màu chữ khó nhìn trên
  // nền tối. Nguyên nhân cũ: `_readableOnDark` chỉ kiểm luminance >= 0.35
  // rồi pha trắng 55% ⇒ màu tối chìm, màu có sắc thì bạc thành xám.
  group('DICT-CONTRAST-001 — màu chữ phải đủ tương phản và giữ huệ màu', () {
    const surface = material.Color(0xFF10151C);

    test('chữ đen tuyệt đối không còn chìm vào nền tối', () {
      const black = material.Color(0xFF000000);
      // Chứng minh đây là lỗi thật trước khi sửa:
      expect(contrastRatio(black, surface), lessThan(4.5));
      final fixed = readableOnDarkSurface(black);
      expect(contrastRatio(fixed, surface), greaterThanOrEqualTo(4.5));
    });

    test('màu đỏ GIỮ được sắc đỏ (không bạc thành xám)', () {
      const red = material.Color(0xFFCC0000);
      final fixed = readableOnDarkSurface(red);
      expect(contrastRatio(fixed, surface), greaterThanOrEqualTo(4.5));
      // Huệ màu phải gần như không đổi: sai lệch < 12 độ.
      final before = material.HSLColor.fromColor(red).hue;
      final after = material.HSLColor.fromColor(fixed).hue;
      final delta = (before - after).abs();
      expect(delta < 12 || delta > 348, isTrue,
          reason: 'huệ màu lệch quá xa: $before -> $after');
      // Và KHÔNG được là xám: saturation phải còn đáng kể.
      expect(material.HSLColor.fromColor(fixed).saturation, greaterThan(0.5));
    });

    test('màu đã đủ tương phản được trả về NGUYÊN BẢN', () {
      const good = material.Color(0xFFE8EEF5);
      final fixed = readableOnDarkSurface(good);
      expect(fixed, good);
    });

    test('màu xám trung bình cũng được nâng tới ngưỡng', () {
      const grey = material.Color(0xFF777777);
      expect(contrastRatio(grey, surface), lessThan(4.5));
      final fixed = readableOnDarkSurface(grey);
      expect(contrastRatio(fixed, surface), greaterThanOrEqualTo(4.5));
    });

    test('mọi màu đều đạt ngưỡng — không có nhánh "không sửa được"', () {
      // Quét một lưới màu rộng: đen, xám, các màu bão hoà và màu sáng.
      const samples = <int>[
        0xFF000000, 0xFF111111, 0xFF333333, 0xFF555555, 0xFF777777,
        0xFF999999, 0xFFCC0000, 0xFF003366, 0xFF006600, 0xFF6600CC,
        0xFF8B4513, 0xFF2F4F4F, 0xFFFFCC00, 0xFFE8EEF5, 0xFFFFFFFF,
      ];
      for (final argb in samples) {
        final fixed = readableOnDarkSurface(material.Color(argb));
        expect(contrastRatio(fixed, surface), greaterThanOrEqualTo(4.5),
            reason: 'màu 0x${argb.toRadixString(16)} vẫn chưa đủ tương phản');
      }
    });

    test('CSS color của từ điển đi qua đúng hàm mới', () {
      final css = DictCssPolicy.parse(['span {color:#000000}']);
      final element = html
          .parseFragment('<span>hello</span>')
          .children
          .single;
      final style = css.styleFor(element);
      expect(style.color, isNotNull);
      expect(contrastRatio(style.color!, surface), greaterThanOrEqualTo(4.5));
    });
  });
}
