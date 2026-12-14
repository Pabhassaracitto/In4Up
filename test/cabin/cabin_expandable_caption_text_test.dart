import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/cabin/widgets/cabin_expandable_caption_text.dart';

void main() {
  testWidgets('long compact caption starts collapsed and expands on demand',
      (tester) async {
    const text =
        'A long source sentence that continues across several lines on a small phone display, so readers can choose to expand it when they want the complete caption.';
    const translation =
        'Một câu dịch cũng dài và cần được thu gọn đồng thời để dành chỗ cho các đoạn hội thoại tiếp theo trên màn hình điện thoại.';

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: CabinExpandableCaptionText(
              text: text,
              secondaryText: translation,
              compact: true,
              style: TextStyle(fontSize: 14),
              secondaryStyle: TextStyle(fontSize: 14),
            ),
          ),
        ),
      ),
    );

    var caption = tester.widget<material.Text>(find.text(text));
    expect(caption.maxLines, 2);
    expect(tester.widget<material.Text>(find.text(translation)).maxLines, 2);
    expect(find.byType(TextButton), findsOneWidget);

    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    caption = tester.widget<material.Text>(find.text(text));
    expect(caption.maxLines, isNull);
    expect(tester.widget<material.Text>(find.text(translation)).maxLines, isNull);
    expect(find.byType(TextButton), findsOneWidget);
  });

  testWidgets('wide caption is fully visible without an expand control',
      (tester) async {
    const text =
        'A long source sentence that should remain fully visible in a wide layout.';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CabinExpandableCaptionText(
            text: text,
            compact: false,
            style: TextStyle(fontSize: 14),
          ),
        ),
      ),
    );

    expect(tester.widget<material.Text>(find.text(text)).maxLines, isNull);
    expect(find.byType(TextButton), findsNothing);
  });
}
