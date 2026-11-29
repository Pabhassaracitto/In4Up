// PRON-DIFF-001 / PRON-SHADOW-UX-001 / PRON-WORD-001 — kết quả tức thì hiện
// đúng/sai TỪNG TỪ, chạm từ ⇒ lỗi từng âm; câu mẫu không biến mất khi ghi âm;
// pop tra từ có nút ghi âm kiểm tra phát âm.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/shadowing/services/pronunciation_service.dart';
import 'package:in4up/features/shadowing/widgets/word_feedback_view.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: SingleChildScrollView(child: child),
        ),
      );

  testWidgets('chips tô màu từng từ; chạm từ sai ⇒ thẻ chi tiết âm vị',
      (tester) async {
    final result = PronunciationService.analyze(
      originalText: 'I think so',
      recognizedText: 'I sink so',
    );
    String? spoken;
    await tester.pumpWidget(host(WordFeedbackView(
      items: WordFeedbackItem.fromResult(result),
      phonemeMode: true,
      recognizedText: result.recognizedText,
      onSpeakWord: (w) => spoken = w,
    )));

    expect(find.byKey(const ValueKey('word-feedback-chip-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('word-feedback-chip-2')), findsOneWidget);
    expect(find.text('→ sink'), findsOneWidget);
    expect(find.byType(WordDetailPanel), findsNothing);

    await tester.tap(find.byKey(const ValueKey('word-feedback-chip-1')));
    await tester.pumpAndSettle();
    expect(find.byType(WordDetailPanel), findsOneWidget);
    // Dải âm vị: /θ/ bị nghe thành s.
    expect(find.text('/θ/'), findsWidgets);
    expect(find.text('→s'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    expect(spoken, 'think');
  });

  testWidgets('chế độ gọn (thẻ lịch sử) không có chú giải/chi tiết',
      (tester) async {
    final result = PronunciationService.analyze(
      originalText: 'hello world',
      recognizedText: 'hello word',
    );
    await tester.pumpWidget(host(WordFeedbackView(
      items: WordFeedbackItem.fromResult(result),
      phonemeMode: true,
      compact: true,
    )));
    expect(find.byKey(const ValueKey('word-feedback-chip-1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('word-feedback-chip-1')));
    await tester.pumpAndSettle();
    expect(find.byType(WordDetailPanel), findsNothing);
  });

  test('source: tab Nói giữ câu mẫu khi nghe mẫu / đếm ngược / ghi / chấm', () {
    final speak = File('lib/features/shadowing/widgets/shadowing_widget.dart')
        .readAsStringSync();
    for (final builder in const [
      '_buildWaitingState(shadowing)',
      '_buildCountdownState(shadowing)',
      '_buildRecordingState(shadowing)',
      '_buildProcessingState()',
    ]) {
      expect(
        RegExp(r'_withPrompt\(\s*shadowing,\s*' + RegExp.escape(builder))
            .hasMatch(speak),
        isTrue,
        reason: '$builder phải được bọc _withPrompt (câu mẫu luôn hiện)',
      );
    }
    expect(speak, contains('ShadowingPromptCard('));
    // Kết quả tức thì có khối từng từ (không phải mở Lịch sử mới thấy).
    expect(speak, contains('WordFeedbackView('));
    expect(speak, contains("Key('speak-result-word-feedback')"));
  });

  test('source: tab Hiểu + lịch sử dùng CHUNG WordFeedbackView', () {
    final understand =
        File('lib/features/shadowing/widgets/pronunciation_result.dart')
            .readAsStringSync();
    final history =
        File('lib/screens/listen_mode/speak_mode_screen.dart').readAsStringSync();
    expect(understand, contains('WordFeedbackView('));
    expect(history, contains('WordFeedbackItem.fromHistory(entry)'));
    expect(history, contains('historyPhonemeMode(entry)'));
  });

  test('source: pop tra từ có nút 🎙 kiểm tra phát âm, recorder tạo lười', () {
    final pop = File('lib/screens/read_mode/widgets/word_mini_pop.dart')
        .readAsStringSync();
    final check = File('lib/features/shadowing/widgets/word_speak_check.dart')
        .readAsStringSync();
    expect(pop, contains('WordSpeakCheckButton('));
    expect(pop, contains('key: wordMiniPopSpeakCheckKey'));
    expect(pop, contains('WordSpeakCheckResultView(controller: _speakCheck)'));
    expect(pop, contains('_speakCheck.dispose()'));
    // Tạo AudioRecorder khi bấm, không phải lúc dựng pop (test pop không có
    // plugin ghi âm).
    expect(check, contains('_recorder ??= AudioRecorder()'));
    expect(check, isNot(contains('final AudioRecorder _recorder = AudioRecorder()')));
  });
}
