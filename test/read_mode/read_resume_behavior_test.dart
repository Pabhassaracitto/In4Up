import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/translation/glossary/glossary_store.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/models/read_chrome_layout.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/models/playback_anchor.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_engine.dart';
import 'package:in4up/screens/read_mode/services/playback_resume_policy.dart';
import 'package:in4up/screens/read_mode/services/tts_notification_service.dart';
import 'package:in4up/screens/read_mode/services/tts_service.dart';
import 'package:in4up/screens/read_mode/widgets/smart_playback_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingTts implements TtsService {
  final spoken = <String>[];

  @override
  Future<void> setLanguage(String locale) async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async {}

  @override
  set onComplete(VoidCallback? callback) {}

  @override
  set onError(void Function(String error)? callback) {}

  @override
  set onStart(VoidCallback? callback) {}
}

class _NoopNotificationService extends TtsNotificationService {
  @override
  Future<void> activate({
    required String title,
    required String subtitle,
  }) async {}

  @override
  Future<void> updateNotification({
    required String title,
    required String subtitle,
  }) async {}

  @override
  Future<void> deactivate() async {}
}

class _Harness {
  final SharedPreferences preferences;
  final TextProvider textProvider;
  final PlaybackController playbackController;
  final _RecordingTts tts;
  final String fileId;

  const _Harness({
    required this.preferences,
    required this.textProvider,
    required this.playbackController,
    required this.tts,
    required this.fileId,
  });

  void dispose() {
    playbackController.dispose();
    textProvider.dispose();
  }
}

Future<_Harness> _createHarness({
  bool? askBeforeResume,
  Duration anchorAge = const Duration(minutes: 1),
  String? anchorFingerprintOverride,
  bool includeAnchorFingerprint = true,
  bool createAnchor = true,
}) async {
  final initialValues = <String, Object>{};
  if (askBeforeResume != null) {
    initialValues[PlaybackController.askBeforeResumePreferenceKey] =
        askBeforeResume;
  }
  SharedPreferences.setMockInitialValues(initialValues);
  final preferences = await SharedPreferences.getInstance();

  final textProvider = TextProvider()
    ..loadFromLines(['First sentence.', 'Second sentence.', 'Third sentence.']);
  final document = textProvider.currentDocument!;
  final fileId = document.id;
  final tts = _RecordingTts();
  final playbackController = PlaybackController(
    PlaybackEngine(tts),
    preferences,
    _NoopNotificationService(),
    () => 'en',
  );

  if (createAnchor) {
    final currentFingerprint = PlaybackResumePolicy.fingerprintLines(
      textProvider.lines.map((line) => line.content),
    );
    final anchor = PlaybackAnchor(
      fileId: fileId,
      lineIndex: 2,
      lineRepeatIndex: 0,
      savedAt: DateTime.now().subtract(anchorAge),
      documentFingerprint: includeAnchorFingerprint
          ? anchorFingerprintOverride ?? currentFingerprint
          : null,
    );
    await preferences.setString(
      'anchor_$fileId',
      jsonEncode(anchor.toJson()),
    );
  }

  return _Harness(
    preferences: preferences,
    textProvider: textProvider,
    playbackController: playbackController,
    tts: tts,
    fileId: fileId,
  );
}

Widget _testApp(_Harness harness) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<TextProvider>.value(value: harness.textProvider),
      ChangeNotifierProvider<PlaybackController>.value(
        value: harness.playbackController,
      ),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      home: Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                key: const Key('start-read-playback'),
                onPressed: () => unawaited(
                  startReadPlayback(
                    context,
                    layout: ReadChromeLayout.defaults,
                  ),
                ),
                child: const Text('Play'),
              ),
              TextButton(
                key: const Key('open-playback-presets'),
                onPressed: () => showPlaybackPresetSheet(context),
                child: const Text('Options'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveRoot;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    hiveRoot = await Directory.systemTemp.createTemp('read_resume_test_');
    Hive.init(hiveRoot.path);
    await Hive.openBox('settings');
    TranslationService();
    await GlossaryStore().ensureInit();
  });
  tearDownAll(() async {
    await Hive.close();
    await hiveRoot.delete(recursive: true);
  });

  test(
    'an old anchor with unchanged content is not expired by an invented age limit',
    () {
      final now = DateTime.utc(2026, 12, 10, 12);
      final lines = [
        'First sentence.',
        'Second sentence.',
        'Third sentence.',
      ];
      final anchor = PlaybackAnchor(
        fileId: 'doc-1',
        lineIndex: 1,
        lineRepeatIndex: 0,
        savedAt: now.subtract(const Duration(days: 90)),
        documentFingerprint: PlaybackResumePolicy.fingerprintLines(lines),
      );

      expect(
        PlaybackResumePolicy.staleReason(
          anchor: anchor,
          fileId: 'doc-1',
          lineCount: lines.length,
          documentFingerprint: PlaybackResumePolicy.fingerprintLines(lines),
        ),
        isNull,
      );
    },
  );

  test('a changed document revision invalidates the saved anchor', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    final anchor = PlaybackAnchor(
      fileId: 'doc-1',
      lineIndex: 1,
      lineRepeatIndex: 0,
      savedAt: now.subtract(const Duration(days: 30)),
      documentFingerprint: PlaybackResumePolicy.fingerprintLines([
        'Old first sentence.',
        'Second sentence.',
        'Third sentence.',
      ]),
    );

    expect(
      PlaybackResumePolicy.staleReason(
        anchor: anchor,
        fileId: 'doc-1',
        lineCount: 3,
        documentFingerprint: PlaybackResumePolicy.fingerprintLines([
          'First sentence.',
          'Second sentence.',
          'Third sentence.',
        ]),
      ),
      PlaybackResumeStaleReason.documentChanged,
    );
  });

  test(
    'legacy anchor JSON remains readable; new content fingerprint round-trips',
    () {
      final savedAt = DateTime.utc(2026, 12, 10, 12);
      final legacy = PlaybackAnchor.fromJson({
        'fileId': 'doc-1',
        'line': 1,
        'lineRepeat': 0,
        'savedAt': savedAt.toIso8601String(),
      });
      expect(legacy.documentFingerprint, isNull);

      final versioned = PlaybackAnchor(
        fileId: 'doc-1',
        lineIndex: 1,
        lineRepeatIndex: 0,
        savedAt: savedAt,
        documentFingerprint: PlaybackResumePolicy.fingerprintLines([
          'First sentence.',
          'Second sentence.',
        ]),
      );
      expect(
        PlaybackAnchor.fromJson(versioned.toJson()).documentFingerprint,
        versioned.documentFingerprint,
      );
    },
  );

  test(
    'resume and setting strings have reviewed priority-locale translations',
    () {
      const setting = 'Hỏi lại khi phát tiếp';
      expect(
        AppUITranslations.translate(setting, 'en'),
        'Ask before resuming',
      );
      expect(
        AppUITranslations.translate(setting, 'hi'),
        'फिर से शुरू करने से पहले पूछें',
      );
      expect(
        AppUITranslations.translate(setting, 'zh'),
        '继续播放前询问',
      );
      expect(
        AppUITranslations.translate(setting, 'zh-TW'),
        '繼續播放前詢問',
      );
      expect(
        AppUITranslations.translate(setting, 'si'),
        'නැවත ආරම්භ කිරීමට පෙර අසන්න',
      );

      const resumed = 'Đang phát tiếp từ câu 4';
      expect(
        AppUITranslations.translate(resumed, 'en'),
        'Resuming from sentence 4',
      );
      expect(
        AppUITranslations.translate(resumed, 'hi'),
        'वाक्य 4 से फिर शुरू कर रहे हैं',
      );
      expect(
        AppUITranslations.translate(resumed, 'zh'),
        '正在从第 4 句继续播放',
      );
      expect(
        AppUITranslations.translate(resumed, 'zh-TW'),
        '正在從第 4 句繼續播放',
      );
      expect(
        AppUITranslations.translate(resumed, 'si'),
        'වාක්‍යය 4 සිට නැවත ධාවනය කරයි',
      );

      const stale = 'Tài liệu đã thay đổi, đang phát từ đầu';
      expect(
        AppUITranslations.translate(stale, 'en'),
        'This document changed. Starting from the beginning.',
      );
      expect(
        AppUITranslations.translate(stale, 'hi'),
        'दस्तावेज़ बदल गया है। शुरुआत से चला रहे हैं।',
      );
      expect(
        AppUITranslations.translate(stale, 'zh'),
        '文档已更改，正在从头播放。',
      );
      expect(
        AppUITranslations.translate(stale, 'zh-TW'),
        '文件已變更，正在從頭播放。',
      );
      expect(
        AppUITranslations.translate(stale, 'si'),
        'ලේඛනය වෙනස් කර ඇත. මුල සිට ධාවනය කරයි.',
      );
    },
  );

  testWidgets(
    'default Play resumes immediately, shows a From start action, and clears the old anchor on undo',
    (tester) async {
      final harness = await _createHarness();
      addTearDown(harness.dispose);
      expect(harness.playbackController.askBeforeResume, isFalse);

      await tester.pumpWidget(_testApp(harness));
      await tester.tap(find.byKey(const Key('start-read-playback')));
      await tester.pump();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Resuming from sentence 3'), findsOneWidget);
      expect(find.text('From start'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(harness.tts.spoken, ['Third sentence.']);

      await tester.pump(const Duration(milliseconds: 250));
      final fromStartAction = find.byType(SnackBarAction);
      expect(fromStartAction, findsOneWidget);
      await tester.tap(fromStartAction);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      expect(
        harness.tts.spoken,
        [
          'Third sentence.',
          'First sentence.',
          'Second sentence.',
          'Third sentence.',
        ],
      );
      expect(harness.preferences.getString('anchor_${harness.fileId}'), isNull);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('a legacy anchor without a fingerprint still resumes normally',
      (tester) async {
    final harness = await _createHarness(includeAnchorFingerprint: false);
    addTearDown(harness.dispose);

    await tester.pumpWidget(_testApp(harness));
    await tester.tap(find.byKey(const Key('start-read-playback')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Resuming from sentence 3'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(harness.tts.spoken, ['Third sentence.']);
  });

  testWidgets('ask-before-resume setting keeps the dialog with 48 dp actions',
      (tester) async {
    final harness = await _createHarness(askBeforeResume: true);
    addTearDown(harness.dispose);

    await tester.pumpWidget(_testApp(harness));
    await tester.tap(find.byKey(const Key('start-read-playback')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    final fromStartButton = find.ancestor(
      of: find.text('From start'),
      matching: find.byType(TextButton),
    );
    final continueButton = find.ancestor(
      of: find.text('Continue'),
      matching: find.byType(TextButton),
    );
    expect(
      tester.getSize(fromStartButton.first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(continueButton.first).height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(harness.tts.spoken, ['Third sentence.']);
  });

  testWidgets(
    'an old anchor from an edited document starts from the beginning with a reason',
    (tester) async {
      final oldFingerprint = PlaybackResumePolicy.fingerprintLines([
        'Old first sentence.',
        'Second sentence.',
        'Third sentence.',
      ]);
      final harness = await _createHarness(
        anchorAge: const Duration(days: 30),
        anchorFingerprintOverride: oldFingerprint,
      );
      addTearDown(harness.dispose);

      await tester.pumpWidget(_testApp(harness));
      await tester.tap(find.byKey(const Key('start-read-playback')));
      await tester.pump();

      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('This document changed. Starting from the beginning.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(
        harness.tts.spoken,
        [
          'First sentence.',
          'Second sentence.',
          'Third sentence.',
        ],
      );
      expect(harness.preferences.getString('anchor_${harness.fileId}'), isNull);
    },
  );

  testWidgets(
    'preset sheet exposes a persistent ask-again setting, off by default',
      (tester) async {
    final previousGlassSetting = AppGlassSettings.enabled.value;
    AppGlassSettings.enabled.value = false;
    addTearDown(() => AppGlassSettings.enabled.value = previousGlassSetting);

    final harness = await _createHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(_testApp(harness));

    await tester.tap(find.byKey(const Key('open-playback-presets')));
    await tester.pumpAndSettle();
    final setting = find.byKey(const Key('read-resume-ask-before-playback'));
    await tester.ensureVisible(setting);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(setting).value, isFalse);
    await tester.tap(setting);
    await tester.pumpAndSettle();
    expect(harness.playbackController.askBeforeResume, isTrue);
    expect(
      harness.preferences.getBool(
        PlaybackController.askBeforeResumePreferenceKey,
      ),
      isTrue,
    );

    final reloadedController = PlaybackController(
      PlaybackEngine(_RecordingTts()),
      harness.preferences,
      _NoopNotificationService(),
      () => 'en',
    );
    addTearDown(reloadedController.dispose);
    expect(reloadedController.askBeforeResume, isTrue);
  });

  test(
    'stopping playback still persists the anchor and content fingerprint',
    () async {
    final harness = await _createHarness(createAnchor: false);
    addTearDown(harness.dispose);
    final fingerprint = PlaybackResumePolicy.fingerprintLines(
      harness.textProvider.lines.map((line) => line.content),
    );

    await harness.playbackController.start(
      harness.textProvider.lines,
      fileId: harness.fileId,
      sourceLanguageCode: 'EN',
      targetLanguageCode: 'VI',
      documentFingerprint: fingerprint,
    );
    harness.playbackController.stop(fileId: harness.fileId);
    await Future<void>.delayed(Duration.zero);

    final saved = harness.playbackController.loadAnchor(harness.fileId);
    expect(saved, isNotNull);
    expect(saved!.documentFingerprint, fingerprint);
  });
}
