// SARA-CHAT-AUDIT-001 (THƯ-28). Đặt trong test/mascot/ để CI chạy.
// Dữ liệu vô hại; engine giả. Không chứng minh model trả lời đúng — chỉ chứng
// minh câu hỏi THẬT SỰ tới được model, và bố cục không tự nhảy.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/lipsync/lipsync.dart';
import 'package:in4up/features/mascot/mascot_bubble_visibility.dart';
import 'package:in4up/features/mascot/mascot_context_builder.dart';
import 'package:in4up/features/mascot/mascot_prompts.dart';
import 'package:in4up/features/mascot/mascot_stage_preference.dart';
import 'package:in4up/features/mascot/widgets/mascot_bubble.dart';
import 'package:in4up/features/mascot/widgets/reader_mascot_dock.dart';
import 'package:in4up/features/pdf_reader/services/reader_chrome_auto_hide.dart';
import 'package:in4up/features/pdf_reader/widgets/reader_bottom_fade.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CaptureEngine implements AiEngine {
  final List<String> prompts = <String>[];

  @override
  AiEngineState get state => AiEngineState.ready;
  @override
  bool get isBusy => false;
  @override
  Future<void> get modelReady => Future<void>.value();
  @override
  Future<bool> initialize({required String modelPath}) async => true;
  @override
  Future<bool> recover({String? reason}) async => true;
  @override
  Future<void> warmUp() async {}
  @override
  Future<void> dispose() async {}

  @override
  Stream<AiAnalysis> analyze({
    required String text,
    required AiAnalysisType type,
    String? context,
    double temperature = 0.1,
    int maxTokens = 256,
  }) async* {
    prompts.add(text);
    yield AiAnalysis(
      inputText: text,
      summary: 'ok',
      topics: const <String>[],
      terms: const <AiTerm>[],
      success: true,
      language: 'vi',
      analysisType: type,
      generatedAt: DateTime.now(),
    );
  }
}

String _saraOneShot() => buildMascotOneShotContext(
      const MascotContextData(surface: 'Đọc', documentTitle: 'Demo.pdf'),
      systemPrompt: buildMascotDefaultSystemPrompt(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('câu hỏi không bị cắt mất', () {
    const policy = ChatContextPolicy.defaults;
    const question = 'What does the word apple mean?';

    test('ngữ cảnh Sara thật dài hơn ngân sách native', () {
      expect(_saraOneShot().length, greaterThan(policy.maxQuestionChars));
    });

    test('prompt Sara thật vẫn chừa đủ chỗ cho ngữ cảnh app', () {
      expect(
        buildMascotDefaultSystemPrompt().length +
            kMascotContextMaxChars +
            700, // khối gia sư
        lessThan(kMascotOneShotMaxChars),
        reason: 'registry phình ra thì ngữ cảnh lại bị rụng âm thầm',
      );
      expect(_saraOneShot(), contains('Demo.pdf'));
    });

    test('native: giữ câu hỏi + đầu/đuôi ngữ cảnh, không vượt ngân sách', () {
      final prompt = policy.composePrompt(question, _saraOneShot());
      expect(prompt, endsWith('Câu hỏi: $question'));
      expect(prompt, startsWith('Bạn là Sara'));
      expect(prompt, contains('Demo.pdf'));
      expect(prompt.length, lessThanOrEqualTo(policy.maxQuestionChars));
    });

    test('remote: giữ nguyên toàn bộ ngữ cảnh Sara', () {
      final context = _saraOneShot();
      final prompt = policy.composePrompt(question, context,
          maxChars: policy.maxRemotePromptChars);
      expect(prompt, '$context\n\nCâu hỏi: $question');
    });

    test('câu hỏi khổng lồ: bỏ ngữ cảnh, không tràn', () {
      final prompt = policy.composePrompt('q' * 4000, 'context' * 500);
      expect(prompt, policy.clipQuestion('q' * 4000));
    });

    test('facade đưa câu hỏi tới engine', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final facade = AiServiceFacade();
      final engine = _CaptureEngine();
      facade.debugAttachEngine(engine, modelLoaded: true);
      addTearDown(facade.dispose);
      await facade.sendMessage(question, oneShotContext: _saraOneShot());
      expect(engine.prompts.single, contains(question));
    });
  });

  group('bố cục', () {
    setUp(() {
      MascotBubbleVisibility.instance.debugReset(visible: true);
      MascotStagePreference.instance
          .debugReset(mode: MascotCamMode.streamerM);
      MascotLipSyncSettings.instance.debugReset(
        reading: false,
        chat: true,
        practice: true,
        focusMode: false,
      );
    });

    testWidgets('bắt đầu/ngừng nói (kể cả từ dài) không làm nhân vật xê dịch',
        (tester) async {
      final coord = TtsLipSyncCoordinator();
      addTearDown(coord.dispose);
      final position = StreamController<Duration>.broadcast();
      addTearDown(position.close);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            MascotStreamerDock(
              child: MascotBubble(onTap: () {}, coordinator: coord),
            ),
          ]),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      final avatar = find.byKey(const Key('mascot-cam-avatar-btn'));
      final idle = tester.getRect(avatar);

      await coord.startMediaUtterance(
        text: 'Pneumonoultramicroscopicsilicovolcanoconiosis again',
        language: 'en-US',
        epoch: 1,
        isEpochValid: () => true,
        positionStream: position.stream,
      );
      position.add(const Duration(milliseconds: 60));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(avatar), idle);

      coord.onStopped();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(avatar), idle);
      expect(tester.takeException(), isNull);
    });

    Widget reader() => const MaterialApp(
          home: Scaffold(body: Stack(children: [ReaderMascotDock()])),
        );

    testWidgets('dock trình đọc theo cỡ đã chọn khi tắt khẩu hình đọc',
        (tester) async {
      MascotStagePreference.instance
          .debugReset(mode: MascotCamMode.streamerL);
      await tester.pumpWidget(reader());
      await tester.pump();
      expect(tester.getSize(find.byKey(const Key('reader-mascot-target'))),
          const Size(164, 164));
      expect(find.byType(MascotBubble), findsNothing);
    });

    testWidgets('bật khẩu hình đọc: có hàng nút; thu gọn về 56 dp',
        (tester) async {
      MascotLipSyncSettings.instance.debugReset(
        reading: true,
        chat: true,
        practice: true,
        focusMode: false,
      );
      await tester.pumpWidget(reader());
      await tester.pump();
      final collapse = find.byKey(const Key('mascot-cam-collapse-btn'));
      expect(collapse, findsOneWidget);
      await tester.tap(collapse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(MascotStagePreference.instance.mode, MascotCamMode.orb);
      expect(tester.getSize(find.byKey(const Key('reader-mascot-target'))),
          const Size(56, 56));
    });
  });

  testWidgets('thanh đọc: mờ sau nhịp nghỉ, chạm gọi về, tạm dừng hiện lại',
      (tester) async {
    var faded = 0;
    var covered = false;
    final autoHide = ReaderChromeAutoHide(
      onFade: () => faded++,
      canFade: () => !covered,
    );
    autoHide.update(eligible: false);
    await tester.pump(const Duration(seconds: 10));
    expect(autoHide.faded, isFalse);

    autoHide.update(eligible: true);
    await tester.pump(const Duration(seconds: 4));
    autoHide.update(eligible: true); // rebuild không đếm lại
    await tester.pump(const Duration(seconds: 1));
    expect(autoHide.faded, isTrue);
    expect(faded, 1);

    expect(autoHide.reveal(), isTrue);
    expect(autoHide.faded, isFalse);
    covered = true; // đang mở sheet
    await tester.pump(const Duration(seconds: 6));
    expect(autoHide.faded, isFalse);
    covered = false;
    await tester.pump(const Duration(seconds: 5));
    expect(autoHide.faded, isTrue);

    autoHide.update(eligible: false); // tạm dừng đọc
    expect(autoHide.faded, isFalse);
    autoHide.update(eligible: true);
    autoHide.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(faded, 2);
  });

  testWidgets('thanh đáy mờ DẦN; mờ rồi thì chạm xuyên xuống trang',
      (tester) async {
    var page = 0;
    var bar = 0;
    Widget host({required bool faded}) => MaterialApp(
          home: Scaffold(
            body: Stack(children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => page++,
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ReaderBottomFade(
                  visible: true,
                  faded: faded,
                  child: GestureDetector(
                    key: const Key('bar'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => bar++,
                    child: const SizedBox(height: 64, width: double.infinity),
                  ),
                ),
              ),
            ]),
          ),
        );
    final fade = find.descendant(
      of: find.byType(ReaderBottomFade),
      matching: find.byType(FadeTransition),
    );
    double opacity() => tester.widget<FadeTransition>(fade).opacity.value;

    await tester.pumpWidget(host(faded: false));
    final position = tester.getCenter(find.byKey(const Key('bar')));
    await tester.tapAt(position);
    expect(bar, 1);

    await tester.pumpWidget(host(faded: true));
    await tester.pump(const Duration(milliseconds: 450));
    expect(opacity(), inExclusiveRange(0.05, 0.95));
    await tester.pumpAndSettle();
    expect(opacity(), 0);
    await tester.tapAt(position);
    expect(bar, 1);
    expect(page, 1);
  });
}
