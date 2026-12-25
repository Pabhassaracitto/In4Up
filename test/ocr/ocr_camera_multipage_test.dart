import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/ocr/ocr_cancel_token.dart';
import 'package:in4up/features/ocr/ocr_flow.dart';
import 'package:in4up/features/ocr/ocr_precheck.dart';
import 'package:in4up/features/ocr/ocr_result_dialog.dart';
import 'package:in4up/features/ocr/ocr_scan_session.dart';
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_service.dart';
import 'package:in4up/features/ocr/ocr_study_document.dart';
import 'package:in4up/features/ocr/ocr_study_store.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_device_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/models/playback_recipe.dart';
import 'package:in4up/screens/read_mode/models/playback_snapshot.dart';
import 'package:in4up/screens/read_mode/models/recent_file.dart';
import 'package:in4up/screens/read_mode/read_mode_screen.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/services/recent_files_service.dart';
import 'package:in4up/screens/read_mode/widgets/library_screen.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _continue = ValueKey('ocr-scan-continue');
const _recognize = ValueKey('ocr-scan-recognize');
const _continuation = ValueKey('ocr-scan-continuation');
const _add = ValueKey('ocr-preview-add-pages');
const _retry = ValueKey('ocr-preview-retry-page');
const _cancelProgress = ValueKey('ocr-progress-cancel');

class _Documents extends PathProviderPlatform {
  _Documents(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _Player extends ChangeNotifier implements PlayerProvider {
  @override
  bool get isPlaying => false;
  @override
  String? get currentSongPath => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playback extends ChangeNotifier implements PlaybackController {
  @override
  final activeLineNotifier = ValueNotifier<int>(-1);
  @override
  final isSourceNotifier = ValueNotifier<bool>(true);
  @override
  bool get isRunning => false;
  @override
  PlaybackRecipe get recipe => PlaybackRecipe.enOnly;
  @override
  PlaybackSnapshot? get snapshot => null;
  @override
  set snapshot(PlaybackSnapshot? value) {}
  @override
  String? get lastError => null;
  @override
  void dispose() {
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CameraFake {
  _CameraFake(this.outcomes, {this.ram = 4 * 1024 * 1024 * 1024});

  final List<OcrScanOutcome> outcomes;
  final int? ram;
  final limits = <int>[];
  final calls = <List<String>>[];
  final scripts = <OcrScript>[];
  final failures = <int>{};
  final ids = <String, int>{};
  int next = 0;
  Future<OcrScanOutcome> Function(int)? scanOverride;
  Future<OcrResult> Function(
    List<String>,
    OcrScript,
    OcrCancelToken?,
    void Function(int, int)?,
  )?
  recognizeOverride;

  int id(String path) => ids.putIfAbsent(path, () => ++next);

  OcrScanRuntime get runtime => OcrScanRuntime(
    probe: () async => OcrDeviceCapabilities(
      platformSupported: true,
      documentScannerSupported: true,
      playServicesInstalled: true,
      playServicesEnabled: true,
      totalRamBytes: ram,
    ),
    scan: (limit) async {
      limits.add(limit);
      if (scanOverride != null) return scanOverride!(limit);
      if (outcomes.isEmpty) throw StateError('Unexpected scanner call');
      return outcomes.removeAt(0);
    },
    recognize: (paths, {required script, cancelToken, onProgress}) async {
      calls.add(List.of(paths));
      scripts.add(script);
      if (recognizeOverride != null) {
        return recognizeOverride!(paths, script, cancelToken, onProgress);
      }
      final pages = <OcrResult>[];
      for (final path in paths) {
        final page = id(path);
        pages.add(
          failures.contains(page)
              ? OcrResult.failure(
                  sourceImagePath: path,
                  error: 'page $page failed',
                )
              : OcrResult(text: 'Page $page', sourceImagePath: path),
        );
        onProgress?.call(pages.length, paths.length);
      }
      final failure = pages.where((page) => !page.isSuccess).firstOrNull;
      return OcrResult(
        text: pages
            .where((page) => page.isSuccess)
            .map((page) => page.text)
            .join('\n\n'),
        pages: pages,
        plannedPages: paths.length,
        error: failure?.error,
        failureKind: failure?.failureKind ?? OcrFailureKind.none,
      );
    },
  );
}

class _Harness {
  _Harness(this.root, this.fake) {
    documents = Directory('${root.path}/documents');
    temporary = Directory('${root.path}/temporary');
    store = OcrStudyStore(documents: () async => documents);
    session = OcrScanSession(temporary: () async => temporary);
    provider = TextProvider()..loadFromString('Prior document.');
  }

  final Directory root;
  final _CameraFake fake;
  late final Directory documents;
  late final Directory temporary;
  late final OcrStudyStore store;
  late final OcrScanSession session;
  late final TextProvider provider;
  OcrScript script = OcrScript.chinese;
  bool? result;
  bool? duplicate;
  bool doubleStart = false;

  Future<void> prepare() async {
    await documents.create(recursive: true);
    await temporary.create(recursive: true);
  }

  Widget widget() => ChangeNotifierProvider.value(
    value: provider,
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey('launch-camera'),
            onPressed: () {
              final future = OcrFlow.startScanner(
                context,
                script: script,
                runtime: fake.runtime,
                session: session,
                studyStore: store,
              );
              future.then((value) => result = value);
              if (doubleStart) {
                OcrFlow.startScanner(
                  context,
                  script: script,
                  runtime: fake.runtime,
                  session: session,
                  studyStore: store,
                ).then((value) => duplicate = value);
              }
            },
            child: const Text('Launch camera'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _wait(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 1000 && !condition(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: 'condition not reached after async IO');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _next(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await _tap(tester, find.byIcon(Icons.chevron_right));
  }
}

Future<List<String>> _images(Directory root, int count, {int start = 1}) async {
  final paths = <String>[];
  for (var i = start; i < start + count; i++) {
    final image = img.Image(width: 12, height: 8);
    img.fill(image, color: img.ColorRgb8(i * 4, 30, 40));
    final file = File('${root.path}/source-$i.jpg');
    await file.writeAsBytes(img.encodeJpg(image, quality: 95));
    paths.add(file.path);
  }
  return paths;
}

Future<String> _prior(_Harness harness) async {
  final image = (await _images(harness.root, 1, start: 60)).single;
  final manifest = await harness.store.save(
    OcrStudyDocument(
      title: 'Prior saved document',
      script: OcrScript.latin,
      pages: [OcrStudyPage(text: 'Prior durable text.', imagePath: image)],
    ),
  );
  harness.provider.loadFromString(
    'Prior document.',
    localPath: manifest,
    sourceType: TextSourceType.ocr,
  );
  return manifest;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RecentFilesService().invalidateCache();
  });

  testWidgets(
    '11 pages through production camera -> OCR -> edit -> save -> fresh reopen',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-ui-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 11)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      final prior = (await tester.runAsync(() => _prior(harness)))!;
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(fake.limits, [20]);
      expect(fake.calls.single, hasLength(11));
      expect(fake.scripts, [OcrScript.chinese]);
      expect(harness.provider.fullText, 'Prior document.');
      expect(find.text('Open page source'), findsOneWidget);
      await _next(tester, 10);
      expect(find.text('Page 11'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Edited page 11.');
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isTrue);
      final manifest = harness.provider.currentTextPath!;
      expect(manifest, isNot(prior));
      final reopened = (await tester.runAsync(
        () => OcrStudyStore(
          documents: () async => harness.documents,
        ).load(manifest),
      ))!;
      expect(reopened.pages, hasLength(11));
      expect(reopened.pages.map((page) => page.text), [
        for (var i = 1; i <= 10; i++) 'Page $i',
        'Edited page 11.',
      ]);
      expect(reopened.script, OcrScript.chinese);
      expect(reopened.plannedPages, 11);
      expect(reopened.isPartial, isFalse);
      for (var i = 0; i < 11; i++) {
        expect(
          await tester.runAsync(
            () => File(reopened.pages[i].imagePath!).readAsBytes(),
          ),
          await tester.runAsync(() => File(input[i]).readAsBytes()),
        );
      }
      final restarted = TextProvider();
      expect(
        await tester.runAsync(() => restarted.loadTextFile(manifest)),
        isTrue,
      );
      expect(restarted.fullText, reopened.content);
      expect(
        restarted.contextSourceRefForLine(10),
        OcrStudyDocument.pageRef(manifest, 10),
      );
      expect(
        (await tester.runAsync(() => harness.store.load(prior)))!.content,
        'Prior durable text.',
      );
      expect(
        await tester.runAsync(() => File(harness.session.paths.first).exists()),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
      restarted.dispose();
      harness.provider.dispose();
    },
  );

  testWidgets(
    'Read library reopens OCR text and current original without copying manifest',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-read-library-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Documents(root.path);
      addTearDown(() => PathProviderPlatform.instance = previous);
      if (!Hive.isBoxOpen('settings')) {
        Hive.init(root.path);
        await tester.runAsync(() => Hive.openBox('settings'));
        addTearDown(() => Hive.box('settings').close());
      }
      final messenger = tester.binding.defaultBinaryMessenger;
      const connectivity = MethodChannel(
        'dev.fluttercommunity.plus/connectivity_status',
      );
      messenger.setMockMethodCallHandler(connectivity, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(connectivity, null));
      final translation = TranslationService.forTest();
      TranslationService.debugSetInstance(translation);
      addTearDown(() {
        TranslationService.debugSetInstance(null);
        translation.dispose();
      });
      final input = (await tester.runAsync(() => _images(root, 2)))!;
      final harness = _Harness(root, _CameraFake([]));
      await tester.runAsync(harness.prepare);
      final manifest = (await tester.runAsync(
        () => harness.store.save(
          OcrStudyDocument(
            title: 'Scanned two',
            pages: [
              OcrStudyPage(text: 'Page one', imagePath: input[0]),
              OcrStudyPage(text: 'Page two', imagePath: input[1]),
            ],
          ),
        ),
      ))!;
      final study = (await tester.runAsync(
        () => harness.store.load(manifest),
      ))!;
      await tester.runAsync(
        () => RecentFilesService().addOrUpdate(
          RecentFile.fromLocalText(manifest).copyWith(title: 'Scanned two'),
          requirePersistence: true,
        ),
      );
      final device = TextDeviceProvider(supportedOverride: false);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: harness.provider),
            ChangeNotifierProvider<TextDeviceProvider>.value(value: device),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en')],
            home: ReadLibraryScreen(showBackButton: false),
          ),
        ),
      );
      await _wait(tester, () => find.text('Scanned two').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, find.text('Scanned two'));
      await _wait(tester, () => harness.provider.currentTextPath == manifest);
      expect(harness.provider.fullText, 'Page one\n\nPage two');
      expect(harness.provider.currentContextSourceRefType, 'ocrDocument');
      expect(
        await tester.runAsync(
          () => Directory('${root.path}/in4up_texts').exists(),
        ),
        isFalse,
      );
      harness.provider.setCurrentLine(1);
      unawaited(
        OcrFlow.openCurrentPageSource(
          tester.element(find.byType(ReadLibraryScreen)),
        ),
      );
      await _wait(
        tester,
        () => find.byType(InteractiveViewer).evaluate().isNotEmpty,
      );
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(Image),
        ),
      );
      expect((image.image as FileImage).file.path, study.pages[1].imagePath);
      await _tap(tester, find.text('Close'));
      await _wait(
        tester,
        () => find.byType(InteractiveViewer).evaluate().isEmpty,
      );
      expect(harness.provider.fullText, 'Page one\n\nPage two');
      final player = _Player();
      final playback = _Playback();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: harness.provider),
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<PlaybackController>.value(value: playback),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en')],
            home: Scaffold(
              body: ReadModeScreen(showTopBar: false, showSourcePicker: false),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('read-ocr-page-source')),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const ValueKey('read-ocr-page-source')));
      await _wait(
        tester,
        () => find.byType(InteractiveViewer).evaluate().isNotEmpty,
      );
      final tabImage = tester.widget<Image>(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(Image),
        ),
      );
      expect((tabImage.image as FileImage).file.path, study.pages[1].imagePath);
      await _tap(tester, find.text('Close'));
      await _wait(
        tester,
        () => find.byType(InteractiveViewer).evaluate().isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
      playback.dispose();
      player.dispose();
      device.dispose();
      harness.provider.dispose();
    },
  );

  testWidgets(
    'Read library shows saved image-only pages without replacing prior text',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-read-images-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 2)))!;
      final harness = _Harness(root, _CameraFake([]));
      await tester.runAsync(harness.prepare);
      final manifest = (await tester.runAsync(
        () => harness.store.save(
          OcrStudyDocument(
            title: 'Scanned images',
            pages: [
              for (final path in input)
                OcrStudyPage(
                  text: '',
                  imagePath: path,
                  recognitionFailed: true,
                ),
            ],
          ),
          allowEmpty: true,
        ),
      ))!;
      await tester.runAsync(
        () => RecentFilesService().addOrUpdate(
          RecentFile.fromLocalText(manifest).copyWith(title: 'Scanned images'),
          requirePersistence: true,
        ),
      );
      final device = TextDeviceProvider(supportedOverride: false);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: harness.provider),
            ChangeNotifierProvider<TextDeviceProvider>.value(value: device),
          ],
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en')],
            home: ReadLibraryScreen(showBackButton: false),
          ),
        ),
      );
      await _wait(
        tester,
        () => find.text('Scanned images').evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, find.text('Scanned images'));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(find.text('Open page source'), findsOneWidget);
      expect(harness.provider.fullText, 'Prior document.');
      await _tap(tester, find.byKey(const ValueKey('ocr-preview-cancel')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isEmpty,
      );
      expect(harness.provider.fullText, 'Prior document.');
      await tester.pumpWidget(const SizedBox());
      device.dispose();
      harness.provider.dispose();
    },
  );

  for (final count in [21, 50]) {
    testWidgets('$count pages merge explicit rounds and publish in order', (
      tester,
    ) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-rounds-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, count)))!;
      final outcomes = <OcrScanOutcome>[
        OcrScanOutcome.completed(input.take(20).toList()),
        OcrScanOutcome.completed(input.skip(20).take(20).toList()),
        if (count == 50) OcrScanOutcome.completed(input.skip(40).toList()),
      ];
      final fake = _CameraFake(outcomes);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byKey(_continuation).evaluate().isNotEmpty,
      );
      await _tap(tester, find.byKey(_continue));
      if (count == 50) {
        await _wait(
          tester,
          () =>
              fake.limits.length >= 2 &&
              find
                  .text('Kept 40 pages. Add more pages or recognize text now.')
                  .evaluate()
                  .isNotEmpty,
        );
        await _tap(tester, find.byKey(_continue));
      }
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(fake.limits, count == 50 ? [20, 20, 10] : [20, 20]);
      expect(fake.calls.single, hasLength(count));
      expect(find.byKey(_add), count == 50 ? findsNothing : findsOneWidget);
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isEmpty,
      );
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isTrue);
      final study = (await tester.runAsync(
        () => harness.store.load(harness.provider.currentTextPath!),
      ))!;
      expect(study.pages.map((page) => page.text), [
        for (var i = 1; i <= count; i++) 'Page $i',
      ]);
      expect(study.plannedPages, count);
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    });
  }

  testWidgets(
    '20-page round can recognize immediately without another native call',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-twenty-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 20)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byKey(_continuation).evaluate().isNotEmpty,
      );
      await _tap(tester, find.byKey(_recognize));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(fake.limits, [20]);
      expect(fake.calls.single, hasLength(20));
      await _tap(tester, find.byKey(const ValueKey('ocr-preview-cancel')));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isFalse);
      expect(harness.provider.fullText, 'Prior document.');
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );

  for (final status in [
    OcrScanStatus.cancelled,
    OcrScanStatus.failed,
    OcrScanStatus.interrupted,
  ]) {
    testWidgets(
      'second scanner $status keeps the earlier batch and prior document',
      (tester) async {
        final root = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocr-camera-partial-'),
        ))!;
        addTearDown(() => root.delete(recursive: true));
        final input = (await tester.runAsync(() => _images(root, 20)))!;
        final outcome = switch (status) {
          OcrScanStatus.cancelled => const OcrScanOutcome.cancelled(),
          OcrScanStatus.failed => const OcrScanOutcome.failed(
            message: 'Scanner failed',
          ),
          _ => const OcrScanOutcome.interrupted(),
        };
        final fake = _CameraFake([OcrScanOutcome.completed(input), outcome]);
        final harness = _Harness(root, fake);
        await tester.runAsync(harness.prepare);
        await tester.pumpWidget(harness.widget());
        await _tap(tester, find.byKey(const ValueKey('launch-camera')));
        await _wait(
          tester,
          () => find.byKey(_continuation).evaluate().isNotEmpty,
        );
        await _tap(tester, find.byKey(_continue));
        await _wait(
          tester,
          () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
        );
        expect(fake.limits, [20, 20]);
        expect(fake.calls.single, hasLength(20));
        expect(harness.provider.fullText, 'Prior document.');
        await _tap(tester, find.byIcon(Icons.save_alt));
        await _wait(tester, () => harness.result != null);
        final study = (await tester.runAsync(
          () => harness.store.load(harness.provider.currentTextPath!),
        ))!;
        expect(study.pages, hasLength(20));
        expect(study.pages.last.text, 'Page 20');
        await tester.pumpWidget(const SizedBox());
        harness.provider.dispose();
      },
    );
  }

  testWidgets(
    'preview add appends in order and preserves prior edits and script',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-add-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 14)))!;
      final fake = _CameraFake([
        OcrScanOutcome.completed(input.take(11).toList()),
        OcrScanOutcome.completed(input.skip(11).toList()),
      ]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      await tester.enterText(find.byType(TextField), 'Edited page 1.');
      await _tap(tester, find.byKey(_add));
      await _wait(tester, () => find.text('Page 12').evaluate().isNotEmpty);
      expect(fake.limits, [20, 20]);
      expect(fake.calls.map((call) => call.length), [11, 3]);
      expect(fake.scripts, [OcrScript.chinese, OcrScript.chinese]);
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      final study = (await tester.runAsync(
        () => harness.store.load(harness.provider.currentTextPath!),
      ))!;
      expect(study.pages.map((page) => page.text), [
        'Edited page 1.',
        for (var i = 2; i <= 14; i++) 'Page $i',
      ]);
      expect(study.script, OcrScript.chinese);
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );

  testWidgets(
    'per-page failure is editable/retryable and persists without losing page refs',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-failure-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 11)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)])
        ..failures.addAll([2, 9]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      await _next(tester, 1);
      expect(find.byKey(_retry), findsOneWidget);
      fake.failures.remove(2);
      await _tap(tester, find.byKey(_retry));
      await _wait(tester, () => find.text('Page 2').evaluate().isNotEmpty);
      expect(fake.calls.map((call) => call.length), [11, 1]);
      await _next(tester, 7);
      expect(find.byKey(_retry), findsOneWidget);
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      final manifest = harness.provider.currentTextPath!;
      final study = (await tester.runAsync(
        () => harness.store.load(manifest),
      ))!;
      expect(study.pages, hasLength(11));
      expect(study.pages[1].text, 'Page 2');
      expect(study.pages[1].recognitionFailed, isFalse);
      expect(study.pages[8].text, isEmpty);
      expect(study.pages[8].recognitionFailed, isTrue);
      expect(study.isPartial, isTrue);
      harness.provider.toggleAutoSplit(false);
      expect(
        harness.provider.contextSourceRefForLine(8),
        OcrStudyDocument.pageRef(manifest, 9),
      );
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );

  testWidgets(
    'user cancellation during OCR retains confirmed captures and prior document',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-cancel-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 11)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)]);
      fake.recognizeOverride = (paths, script, token, progress) async {
        progress?.call(1, paths.length);
        await token!.whenCancelled;
        return OcrResult(
          text: 'Page 1',
          pages: [
            OcrResult(text: 'Page 1', sourceImagePath: paths.first),
            OcrResult.cancelled(sourceImagePath: paths[1]),
          ],
          plannedPages: paths.length,
          error: 'cancelled',
          failureKind: OcrFailureKind.cancelled,
        );
      };
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byKey(_cancelProgress).evaluate().isNotEmpty,
      );
      await _tap(tester, find.byKey(_cancelProgress));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(harness.provider.fullText, 'Prior document.');
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      final study = (await tester.runAsync(
        () => harness.store.load(harness.provider.currentTextPath!),
      ))!;
      expect(study.pages, hasLength(11));
      expect(study.pages.first.text, 'Page 1');
      expect(
        study.pages.skip(1).every((page) => page.recognitionFailed),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );

  testWidgets(
    'all failed pages can be explicitly saved as images without replacing reader',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-empty-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 3)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)])
        ..failures.addAll([1, 2, 3]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      expect(find.text('Save images & unrecognized pages'), findsOneWidget);
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isTrue);
      expect(harness.provider.fullText, 'Prior document.');
      final recent = (await tester.runAsync(
        () => RecentFilesService().getAll(),
      ))!;
      final manifest = recent.first.localPath!;
      final study = (await tester.runAsync(
        () => harness.store.load(manifest),
      ))!;
      expect(study.pages, hasLength(3));
      expect(study.pages.every((page) => page.recognitionFailed), isTrue);
      expect(study.isPartial, isTrue);
      final restarted = TextProvider();
      expect(
        await tester.runAsync(() => restarted.loadTextFile(manifest)),
        isTrue,
      );
      expect(restarted.currentTextPath, manifest);
      await tester.pumpWidget(const SizedBox());
      restarted.dispose();
      harness.provider.dispose();
    },
  );

  testWidgets(
    'double start is ignored; background then dispose cannot publish a late scan',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-dispose-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 3)))!;
      final pending = Completer<OcrScanOutcome>();
      final fake = _CameraFake([])..scanOverride = (_) => pending.future;
      final harness = _Harness(root, fake)..doubleStart = true;
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => harness.duplicate != null && fake.limits.isNotEmpty,
      );
      expect(harness.duplicate, isFalse);
      expect(fake.limits, [20]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      pending.complete(OcrScanOutcome.completed(input));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isFalse);
      expect(fake.calls, isEmpty);
      expect(harness.session.paths, isEmpty);
      expect(harness.provider.fullText, 'Prior document.');
      harness.provider.dispose();
    },
  );

  testWidgets(
    'a newer reader job invalidates camera work without replacing it',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-stale-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 3)))!;
      final pending = Completer<OcrScanOutcome>();
      final fake = _CameraFake([])..scanOverride = (_) => pending.future;
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(tester, () => fake.limits.isNotEmpty);
      harness.provider.loadFromString('Newer document.');
      pending.complete(OcrScanOutcome.completed(input));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isFalse);
      expect(fake.calls, isEmpty);
      expect(harness.provider.fullText, 'Newer document.');
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );

  testWidgets(
    'missing temp source reports and retry save keeps edits and prior study',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocr-camera-save-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final input = (await tester.runAsync(() => _images(root, 3)))!;
      final fake = _CameraFake([OcrScanOutcome.completed(input)]);
      final harness = _Harness(root, fake);
      await tester.runAsync(harness.prepare);
      final prior = (await tester.runAsync(() => _prior(harness)))!;
      await tester.pumpWidget(harness.widget());
      await _tap(tester, find.byKey(const ValueKey('launch-camera')));
      await _wait(
        tester,
        () => find.byType(OcrResultDialog).evaluate().isNotEmpty,
      );
      await tester.enterText(find.byType(TextField), 'Edited before failure.');
      final missing = harness.session.paths.first;
      final bytes = (await tester.runAsync(() => File(missing).readAsBytes()))!;
      await tester.runAsync(() => File(missing).delete());
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(
        tester,
        () => find
            .text(
              'The source image is missing. Scan or choose it again; the previous document is still kept.',
            )
            .evaluate()
            .isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.text('Edited before failure.'), findsOneWidget);
      expect(harness.result, isNull);
      expect(harness.provider.fullText, 'Prior document.');
      expect(
        (await tester.runAsync(() => harness.store.load(prior)))!.content,
        'Prior durable text.',
      );
      await tester.runAsync(() => File(missing).writeAsBytes(bytes));
      await _tap(tester, find.byIcon(Icons.save_alt));
      await _wait(tester, () => harness.result != null);
      expect(harness.result, isTrue);
      final study = (await tester.runAsync(
        () => harness.store.load(harness.provider.currentTextPath!),
      ))!;
      expect(study.pages.first.text, 'Edited before failure.');
      await tester.pumpWidget(const SizedBox());
      harness.provider.dispose();
    },
  );
}
