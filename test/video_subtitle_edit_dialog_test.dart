import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/subtitle_parser.dart';
import 'package:in4up/features/video/widgets/video_subtitle_edit_dialog.dart';

void main() {
  testWidgets('edit validates range and returns user text and timestamps', (tester) async {
    SubtitleCue? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await showVideoSubtitleEditDialog(context,
              const SubtitleCue(start: Duration(seconds: 1), end: Duration(seconds: 2), text: 'old'),
              const Duration(seconds: 10));
        },
        child: const Text('open'),
      ),
    ))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'new text');
    await tester.enterText(fields.at(1), '4.000');
    await tester.enterText(fields.at(2), '3.000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Check the sentence text and times.'), findsOneWidget);
    await tester.enterText(fields.at(2), '5.250');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result?.text, 'new text');
    expect(result?.start, const Duration(seconds: 4));
    expect(result?.end, const Duration(milliseconds: 5250));
  });
}
