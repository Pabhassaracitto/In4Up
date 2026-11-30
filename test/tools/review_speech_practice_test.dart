import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/tools/widgets/review_speech_practice.dart';
import 'package:in4up/features/shadowing/widgets/word_speak_check.dart';

void main() {
  testWidgets('transcript stays verbatim and is not presented as a score',
      (tester) async {
    var played = false;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: ReviewSpeechTranscript(
          // Deliberately a known UI translation key: STT output is user content.
          transcript: 'Dừng ghi âm',
          onPlayRecording: () => played = true,
        ),
      ),
    ));
    expect(find.text('Dừng ghi âm'), findsOneWidget);
    expect(find.text('Recognized text:'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await tester.tap(find.text('Play recording'));
    expect(played, isTrue);
  });

  testWidgets('practice explains STT limitations before recording', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      home: Scaffold(
        body: ReviewSpeechPractice(word: 'hello', language: 'en'),
      ),
    ));
    expect(find.text('Record and view transcript'), findsOneWidget);
    expect(
      find.text('The transcript is for reference only; it does not assess pronunciation accuracy.'),
      findsOneWidget,
    );
  });
  test('a second tap cannot start another recorder while startup is pending',
      () async {
    final controller = WordSpeakCheckController(transcriptOnly: true);
    final gate = Completer<void>();
    var starts = 0;
    Future<void> beforeRecord() {
      starts++;
      return gate.future;
    }

    final first = controller.toggle('hello', beforeRecord: beforeRecord);
    await Future<void>.delayed(Duration.zero);
    await controller.toggle('hello', beforeRecord: beforeRecord);
    expect(starts, 1);
    expect(controller.isBusy, isTrue);
    controller.dispose();
    gate.complete();
    await first;
  });

}
