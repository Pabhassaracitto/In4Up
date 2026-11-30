import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/screens/listen_mode/widgets/listen_live_offline_mic.dart';

void main() {
  testWidgets('recognized speech stays verbatim even when it matches UI text',
      (tester) async {
    const transcript = 'Dừng ghi âm';
    expect(AppUITranslations.translate(transcript, 'en'), isNot(transcript));
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      home: Scaffold(body: ListenLiveTranscript(text: transcript)),
    ));
    expect(find.text(transcript), findsOneWidget);
  });
}
