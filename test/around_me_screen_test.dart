import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/vocab_image/around_me_recognition.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/vocab_image/around_me_capture.dart';
import 'package:in4up/features/vocab_image/around_me_cutout.dart';
import 'package:in4up/features/vocab_image/around_me_screen.dart';
import 'around_me_cutout_test.dart' as cutout_tests;

Uint8List twoTonePhoto() {
  final image = img.Image(width: 200, height: 100, numChannels: 3);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      image.setPixelRgba(
        x,
        y,
        x < image.width ~/ 2 ? 230 : 15,
        y < image.height ~/ 2 ? 30 : 190,
        x < image.width ~/ 2 ? 15 : 230,
        255,
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List transparentCutout() {
  final image = img.Image(width: 40, height: 30, numChannels: 4);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      image.setPixelRgba(x, y, 240, 30, 40, x == 0 && y == 0 ? 0 : 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

class FakeRecognition extends AroundMeRecognition {
  int uploads = 0;
  @override
  Future<AroundMeApiTarget?> apiTarget() async => const AroundMeApiTarget(
    AiProviderConfig(
      id: 'test',
      label: 'Test API',
      baseUrl: 'https://example.com/v1',
      chatModel: 'vision',
    ),
  );
  @override
  Future<List<AroundMeSuggestion>> online(
    Uint8List jpeg,
    AroundMeApiTarget target,
    String language,
    String meaningLanguage,
  ) async {
    uploads++;
    return [const AroundMeSuggestion('mug', 'a cup', 'en')];
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  cutout_tests.registerAroundMeCutoutTests();
  final photo = Uint8List.fromList(
    img.encodePng(img.Image(width: 20, height: 10)),
  );
  Future<void> open(
    WidgetTester tester,
    AroundMeCollector collector, {
    Future<Uint8List?> Function(bool)? pick,
    AroundMeRecognition? recognition,
    Future<Uint8List?> Function(Uint8List)? removeBackground,
    Uint8List? photoBytes,
    Size surfaceSize = const Size(500, 1000),
    Locale locale = const Locale('en'),
  }) async {
    await tester.binding.setSurfaceSize(surfaceSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        locale: locale,
        supportedLocales: const [
          Locale('vi'),
          Locale('en'),
          Locale('hi'),
          Locale('zh'),
          Locale('zh', 'TW'),
          Locale('si'),
          Locale('my'),
          Locale('th'),
          Locale('ja'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              child: const Text('open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AroundMeScreen(
                    collector: collector,
                    recognition: recognition,
                    removeBackground: removeBackground,
                    cropImage: (bytes, left, top, width, height) async =>
                        cropAroundMeImage(bytes, left, top, width, height),
                    normalizeCutout: (bytes) async =>
                        normalizeAroundMeCutoutPng(bytes),
                    pickPhoto: pick ?? (_) async => photoBytes ?? photo,
                    preparePhoto: (bytes) async => bytes,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> ensureFormControlVisible(
    WidgetTester tester,
    Finder control, {
    bool atEnd = false,
  }) async {
    final list = find.byType(ListView).first;
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    ).first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(atEnd ? position.maxScrollExtent : position.minScrollExtent);
    await tester.pump();
    await tester.ensureVisible(control);
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('around-gallery')));
    await tester.pumpAndSettle();
    final list = find.byType(ListView).first;
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    ).first;
    final word = find.byKey(const ValueKey('around-word'));
    await tester.scrollUntilVisible(word, 200, scrollable: scrollable);
    await tester.enterText(word, 'kettle');
    final meaning = find.byKey(const ValueKey('around-meaning'));
    await tester.scrollUntilVisible(meaning, 200, scrollable: scrollable);
    await tester.enterText(meaning, 'ấm nước');
    tester.testTextInput.hide();
    await tester.pump();
  }

  Future<void> pumpUntilIdle(WidgetTester tester) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(LinearProgressIndicator).evaluate().isEmpty) return;
    }
    fail('Around Me task did not release its progress indicator.');
  }

  Future<void> completeCrop(WidgetTester tester) async {
    final cropViewport = find.byKey(const ValueKey('around-crop-viewport'));
    for (var attempt = 0;
        attempt < 30 && cropViewport.evaluate().isNotEmpty;
        attempt++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(cropViewport, findsNothing);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> cropWhole(WidgetTester tester) async {
    final cropButton = find.byKey(const ValueKey('around-crop'));
    await ensureFormControlVisible(tester, cropButton);
    await tester.tap(cropButton);
    await tester.pumpAndSettle();
    final wholePhoto = find.byKey(const ValueKey('around-crop-whole'));
    await tester.ensureVisible(wholePhoto);
    await tester.tap(wholePhoto);
    await completeCrop(tester);
  }

  Future<void> save(
    WidgetTester tester, {
    bool awaitingApproval = false,
  }) async {
    final saveButton = find.byKey(const ValueKey('around-save'));
    await ensureFormControlVisible(tester, saveButton, atEnd: true);
    await tester.tap(saveButton);
    if (awaitingApproval) {
      // The busy indicator deliberately keeps animating behind the dialog.
      // Advance the route transition without waiting for all animation to stop.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    } else {
      await pumpUntilIdle(tester);
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'photo and manual labels required; commit occurs once only on Save',
    (tester) async {
      var writes = 0;
      final collector = AroundMeCollector(
        lookup: (_, language) => null,
        storePhoto: (_) async => 'local.jpg',
        commit: (_, path, old) {
          writes++;
          return true;
        },
      );
      await open(tester, collector);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('around-save')))
            .onPressed,
        isNull,
      );
      await fill(tester);
      expect(writes, 0);
      expect(find.byType(Image), findsOneWidget);
      await save(tester);
      expect(writes, 1);
      expect(find.byType(AroundMeScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('picker cancellation does not save or fabricate a preview', (
    tester,
  ) async {
    var writes = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) {
        writes++;
        return true;
      },
    );
    await open(tester, collector, pick: (_) async => null);
    await tester.tap(find.byKey(const ValueKey('around-gallery')));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(writes, 0);
  });
  testWidgets('duplicate dismissal makes no storage or vocabulary changes', (
    tester,
  ) async {
    var writes = 0, stores = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => const AroundMeExisting('old', 'one.jpg', null),
      storePhoto: (_) async {
        stores++;
        return 'local.jpg';
      },
      commit: (_, path, old) {
        writes++;
        return true;
      },
    );
    await open(tester, collector);
    await fill(tester);
    await save(tester, awaitingApproval: true);
    expect(find.byType(AlertDialog), findsOneWidget);
    // Dismiss by navigating back rather than relying on locale label text.
    Navigator.of(tester.element(find.byType(AlertDialog))).pop(false);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(stores, 0);
    expect(find.byType(AroundMeScreen), findsOneWidget);
  });
  testWidgets('failed save retains photo/text for retry', (tester) async {
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => null,
      commit: (_, path, old) => fail('must not write'),
    );
    await open(tester, collector);
    await fill(tester);
    await save(tester);
    expect(find.byType(AroundMeScreen), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('around-word')))
          .controller!
          .text,
      'kettle',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'late photo after leaving the screen does not set state or save',
    (tester) async {
      final pending = Completer<Uint8List?>();
      var writes = 0;
      final collector = AroundMeCollector(
        lookup: (_, language) => null,
        storePhoto: (_) async => 'local.jpg',
        commit: (_, path, old) {
          writes++;
          return true;
        },
      );
      await open(tester, collector, pick: (_) => pending.future);
      await tester.tap(find.byKey(const ValueKey('around-gallery')));
      await tester.pump();
      Navigator.of(tester.element(find.byType(AroundMeScreen))).pop();
      await tester.pumpAndSettle();
      pending.complete(photo);
      await tester.pumpAndSettle();
      expect(writes, 0);
      expect(tester.takeException(), isNull);
    },
  );
  for (final approve in [false, true]) {
    testWidgets(
      'API photo requires consent; suggestion never saves (approve=$approve)',
      (tester) async {
        var writes = 0;
        final recognizer = FakeRecognition();
        final collector = AroundMeCollector(
          lookup: (_, language) => null,
          storePhoto: (_) async => 'local.jpg',
          commit: (_, path, old) {
            writes++;
            return true;
          },
        );
        await open(tester, collector, recognition: recognizer);
        await fill(tester);
        final button = find.byKey(const ValueKey('around-recognize'));
        await ensureFormControlVisible(tester, button, atEnd: true);
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(recognizer.uploads, 0);
        if (!approve) {
          Navigator.of(tester.element(find.byType(AlertDialog))).pop(false);
          await pumpUntilIdle(tester);
          await tester.pumpAndSettle();
          expect(recognizer.uploads, 0);
        } else {
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(FilledButton),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(recognizer.uploads, 1);
          expect(find.text('mug'), findsOneWidget);
          await tester.tap(find.text('mug'));
          await pumpUntilIdle(tester);
          await tester.pumpAndSettle();
        }
        expect(writes, 0);
        expect(find.byType(AroundMeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('crop sheet can be cancelled without changing the draft', (
    tester,
  ) async {
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(tester, collector, photoBytes: twoTonePhoto());
    await fill(tester);
    final cropButton = find.byKey(const ValueKey('around-crop'));
    await ensureFormControlVisible(tester, cropButton);
    await tester.tap(cropButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('around-crop-viewport')), findsOneWidget);
    expect(find.text('Apply crop'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('around-crop-apply')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('around-crop-cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('around-crop-viewport')), findsNothing);
    expect(find.byType(AroundMeScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('around-undo-cutout')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('segmentation requires a crop and remains retryable after failure', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      var attempts = 0;
      Uint8List? removalInput;
      final collector = AroundMeCollector(
        lookup: (_, language) => null,
        storePhoto: (_) async => 'local.png',
        commit: (_, path, old) => true,
      );
      await open(
        tester,
        collector,
        removeBackground: (bytes) async {
          attempts++;
          removalInput = Uint8List.fromList(bytes);
          return attempts == 1 ? null : transparentCutout();
        },
      );
      await fill(tester);
      final removeButton = find.byKey(const ValueKey('around-remove-bg'));
      await ensureFormControlVisible(tester, removeButton);
      expect(tester.widget<OutlinedButton>(removeButton).onPressed, isNull);

      await cropWhole(tester);
      await ensureFormControlVisible(tester, removeButton);
      expect(tester.widget<OutlinedButton>(removeButton).onPressed, isNotNull);
      await tester.tap(removeButton);
      await pumpUntilIdle(tester);
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(removalInput, isNotNull);
      expect(img.decodeJpg(removalInput!), isNotNull);
      expect(removalInput, isNot(equals(photo)));
      // English resolves through the reviewed legacy fallback before the native
      // pack. Assert the actual source translation and keep both clauses intact.
      expect(
        AppUITranslations.translate(
          'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
          'en',
        ),
        'Background removal is not available on this device. The original image is kept.',
      );
      expect(
        find.text(
          'Background removal is not available on this device. The original image is kept.',
        ),
        findsOneWidget,
      );
      final statusSemantics = tester.getSemantics(
        find.byKey(const ValueKey('around-cutout-message-semantics')),
      );
      expect(statusSemantics.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
      expect(
        statusSemantics.label,
        'Background removal is not available on this device. The original image is kept.',
      );

      await tester.tap(removeButton);
      await pumpUntilIdle(tester);
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Background removed with Google ML Kit.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('portrait crop follows a mostly vertical finger drag', (tester) async {
    Uint8List? stored;
    final portrait = Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 200)));
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async { stored = Uint8List.fromList(bytes); return 'local.jpg'; },
      commit: (_, path, old) => true,
    );
    await open(tester, collector, photoBytes: portrait, surfaceSize: const Size(360, 720));
    await fill(tester);
    final cropButton = find.byKey(const ValueKey('around-crop'));
    await ensureFormControlVisible(tester, cropButton);
    await tester.tap(cropButton);
    await tester.pumpAndSettle();
    final viewportFinder = find.byKey(const ValueKey('around-crop-viewport'));
    final viewportSize = tester.getSize(viewportFinder);
    final origin = tester.getTopLeft(viewportFinder);
    final viewport = AroundMeCropViewport(
      imageWidth: 100, imageHeight: 200,
      viewportWidth: viewportSize.width, viewportHeight: viewportSize.height,
    );
    final start = Offset(viewport.imageLeft + viewport.displayedWidth * .2,
        viewport.imageTop + viewport.displayedHeight * .1);
    final end = Offset(viewport.imageLeft + viewport.displayedWidth * .7,
        viewport.imageTop + viewport.displayedHeight * .9);
    final expected = viewport.mapSelection(start.dx, start.dy, end.dx, end.dy)!;
    final drag = await tester.startGesture(origin + start);
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      await drag.moveTo(origin + Offset.lerp(start, end, i / 10)!,
          timeStamp: Duration(milliseconds: i * 30));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await drag.up();
    await tester.pumpAndSettle();
    final apply = find.byKey(const ValueKey('around-crop-apply'));
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull,
        reason: 'a full drag on the portrait must select the subject, not scroll or dismiss the sheet');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await completeCrop(tester);
    await save(tester);
    expect(stored, isNotNull);
    final result = img.decodeJpg(stored!)!;
    expect((result.width - expected.width).abs(), lessThanOrEqualTo(1),
        reason: 'expected ${expected.width}x${expected.height}, saved ${result.width}x${result.height}; viewport=$viewportSize start=$start end=$end');
    expect((result.height - expected.height).abs(), lessThanOrEqualTo(1),
        reason: 'expected ${expected.width}x${expected.height}, saved ${result.width}x${result.height}');
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging a landscape image crops the actual selected pixels', (
    tester,
  ) async {
    Uint8List? stored;
    final source = twoTonePhoto();
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async {
        stored = Uint8List.fromList(bytes);
        return 'local.jpg';
      },
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      photoBytes: source,
      surfaceSize: const Size(400, 800),
    );
    await fill(tester);
    final cropButton = find.byKey(const ValueKey('around-crop'));
    await ensureFormControlVisible(tester, cropButton);
    await tester.tap(cropButton);
    await tester.pumpAndSettle();

    final viewportFinder = find.byKey(const ValueKey('around-crop-viewport'));
    final viewportSize = tester.getSize(viewportFinder);
    final origin = tester.getTopLeft(viewportFinder);
    final viewport = AroundMeCropViewport(
      imageWidth: 200,
      imageHeight: 100,
      viewportWidth: viewportSize.width,
      viewportHeight: viewportSize.height,
    );
    // Keep the intended edges between source pixels so floating-point hit-test
    // transforms cannot move an exact boundary across floor/ceil by one pixel.
    final start = Offset(
      viewport.imageLeft + viewport.displayedWidth * 0.123,
      viewport.imageTop + viewport.displayedHeight * 0.137,
    );
    final end = Offset(
      viewport.imageLeft + viewport.displayedWidth * 0.456,
      viewport.imageTop + viewport.displayedHeight * 0.863,
    );
    final expectedCrop = viewport.mapSelection(
      start.dx,
      start.dy,
      end.dx,
      end.dy,
    )!;
    final drag = await tester.startGesture(origin + start);
    await tester.pump();
    await drag.moveTo(
      origin + end,
      timeStamp: const Duration(milliseconds: 200),
    );
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('around-crop-apply')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('around-crop-apply')));
    await completeCrop(tester);
    expect(find.byKey(const ValueKey('around-crop-viewport')), findsNothing);
    expect(find.text('Selected area cropped.'), findsOneWidget);

    await save(tester);
    expect(stored, isNotNull);
    final saved = img.decodeJpg(stored!)!;
    // Pointer global-to-local conversion can shift an edge by one source pixel;
    // the pure viewport tests cover exact rounding, while this verifies the
    // integrated gesture stays within that one-pixel boundary.
    expect((saved.width - expectedCrop.width).abs(), lessThanOrEqualTo(1));
    expect((saved.height - expectedCrop.height).abs(), lessThanOrEqualTo(1));
    final center = saved.getPixel(saved.width ~/ 2, saved.height ~/ 2);
    expect(center.r, greaterThan(center.b));
    expect(tester.takeException(), isNull);
  });

  testWidgets('background-removal failure notifies, preserves and saves original', (
    tester,
  ) async {
    var writes = 0;
    var removals = 0;
    Uint8List? stored;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async {
        stored = Uint8List.fromList(bytes);
        return 'local.jpg';
      },
      commit: (_, path, old) {
        writes++;
        return true;
      },
    );
    await open(
      tester,
      collector,
      removeBackground: (_) async {
        removals++;
        return null;
      },
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();

    expect(removals, 1);
    expect(
      find.text(
        'Background removal is not available on this device. The original image is kept.',
      ),
      findsOneWidget,
    );
    expect(find.byType(Image), findsOneWidget);
    final originalSegment = find.text('Original image');
    await ensureFormControlVisible(tester, originalSegment);
    await tester.tap(originalSegment);
    await tester.pumpAndSettle();
    await save(tester);
    expect(writes, 1);
    expect(stored, equals(photo));
    expect(tester.takeException(), isNull);
  });

  testWidgets('successful removal previews white and saves transparent PNG', (
    tester,
  ) async {
    Uint8List? stored;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async {
        stored = Uint8List.fromList(bytes);
        return 'local.png';
      },
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      removeBackground: (_) async => transparentCutout(),
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();

    expect(find.text('Background removed with Google ML Kit.'), findsOneWidget);
    expect(
      find.text(
        'The cutout is saved as a transparent PNG; previewed over white.',
      ),
      findsOneWidget,
    );
    final preview = tester.widget<Container>(
      find.byKey(const ValueKey('around-photo-preview')),
    );
    expect((preview.decoration! as BoxDecoration).color, const Color(0xFFFFFFFF));

    await save(tester);
    expect(stored, isNotNull);
    final decoded = img.decodePng(stored!)!;
    expect(decoded.numChannels, greaterThanOrEqualTo(4));
    expect(decoded.getPixel(0, 0).a, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting original after cutout saves the untouched photo', (
    tester,
  ) async {
    Uint8List? stored;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async {
        stored = Uint8List.fromList(bytes);
        return 'local.jpg';
      },
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      removeBackground: (_) async => transparentCutout(),
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();

    final originalSegment = find.text('Original image');
    await ensureFormControlVisible(tester, originalSegment);
    await tester.tap(originalSegment);
    await tester.pumpAndSettle();
    final preview = tester.widget<Container>(
      find.byKey(const ValueKey('around-photo-preview')),
    );
    expect(
      (preview.decoration! as BoxDecoration).color,
      const Color(0xFFFFFFFF),
    );

    await save(tester);
    expect(stored, equals(photo));
    expect(tester.takeException(), isNull);
  });

  testWidgets('undo clears crop and cutout but saves the untouched source', (
    tester,
  ) async {
    Uint8List? stored;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (bytes) async {
        stored = Uint8List.fromList(bytes);
        return 'local.jpg';
      },
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      removeBackground: (_) async => transparentCutout(),
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();

    final undoButton = find.byKey(const ValueKey('around-undo-cutout'));
    await ensureFormControlVisible(tester, undoButton);
    await tester.tap(undoButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('around-undo-cutout')), findsNothing);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
    expect(
      find.text(
        'The cutout is saved as a transparent PNG; previewed over white.',
      ),
      findsNothing,
    );

    await save(tester);
    expect(stored, equals(photo));
    expect(tester.takeException(), isNull);
  });

  testWidgets('one background-removal task disables competing draft actions', (
    tester,
  ) async {
    final pending = Completer<Uint8List?>();
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      removeBackground: (_) => pending.future,
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await tester.pump();

    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('around-gallery')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('around-crop')))
          .onPressed,
      isNull,
    );
    expect(tester.widget<OutlinedButton>(removeButton).onPressed, isNull);
    final recognizeButton = find.byKey(const ValueKey('around-recognize'));
    await ensureFormControlVisible(tester, recognizeButton, atEnd: true);
    expect(tester.widget<OutlinedButton>(recognizeButton).onPressed, isNull);
    final saveButton = find.byKey(const ValueKey('around-save'));
    await ensureFormControlVisible(tester, saveButton, atEnd: true);
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);

    pending.complete(transparentCutout());
    await pumpUntilIdle(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('late background-removal result after leaving is ignored', (
    tester,
  ) async {
    final pending = Completer<Uint8List?>();
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      removeBackground: (_) => pending.future,
    );
    await fill(tester);
    await cropWhole(tester);
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await ensureFormControlVisible(tester, removeButton);
    await tester.tap(removeButton);
    await tester.pump();
    Navigator.of(tester.element(find.byType(AroundMeScreen))).pop();
    await tester.pumpAndSettle();

    pending.complete(transparentCutout());
    await tester.pumpAndSettle();
    expect(find.byType(AroundMeScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('crop sheet exposes semantic guidance and a non-drag option', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final collector = AroundMeCollector(
        lookup: (_, language) => null,
        storePhoto: (_) async => 'local.jpg',
        commit: (_, path, old) => true,
      );
      await open(tester, collector, photoBytes: twoTonePhoto());
      await fill(tester);
      final cropButton = find.byKey(const ValueKey('around-crop'));
      await ensureFormControlVisible(tester, cropButton);
      await tester.tap(cropButton);
      await tester.pumpAndSettle();

      final viewportSemantics = tester.getSemantics(
        find.byKey(const ValueKey('around-crop-viewport-semantics')),
      );
      expect(
        viewportSemantics.label,
        AppUITranslations.translate('Vùng chọn crop ảnh', 'en'),
      );
      expect(
        viewportSemantics.hint,
        AppUITranslations.translate(
          'Kéo để chọn vùng; nếu không thể kéo, hãy chọn Dùng toàn bộ ảnh.',
          'en',
        ),
      );
      final wholePhoto = find.byKey(const ValueKey('around-crop-whole'));
      expect(
        tester.getSemantics(wholePhoto).hasFlag(SemanticsFlag.isButton),
        isTrue,
      );
      await tester.tap(wholePhoto);
      await completeCrop(tester);
      expect(find.text('Selected area cropped.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('crop sheet remains scrollable and usable on a narrow screen', (
    tester,
  ) async {
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(
      tester,
      collector,
      photoBytes: twoTonePhoto(),
      surfaceSize: const Size(320, 600),
    );
    await fill(tester);
    final cropButton = find.byKey(const ValueKey('around-crop'));
    await ensureFormControlVisible(tester, cropButton);
    await tester.tap(cropButton);
    await tester.pumpAndSettle();

    final viewport = find.byKey(const ValueKey('around-crop-viewport'));
    expect(tester.getSize(viewport).width, lessThan(320));
    final wholePhoto = find.byKey(const ValueKey('around-crop-whole'));
    await tester.ensureVisible(wholePhoto);
    await tester.tap(wholePhoto);
    await completeCrop(tester);
    expect(find.byKey(const ValueKey('around-crop-viewport')), findsNothing);
    expect(find.byType(AroundMeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final locale in [
    const Locale('vi'),
    const Locale('en'),
    const Locale('hi'),
    const Locale('zh'),
    const Locale('zh', 'TW'),
    const Locale('si'),
    const Locale('my'),
    const Locale('th'),
    const Locale('ja'),
  ]) {
    testWidgets(
      'crop and removal controls are localized for ${locale.toLanguageTag()}',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final collector = AroundMeCollector(
            lookup: (_, language) => null,
            storePhoto: (_) async => 'local.jpg',
            commit: (_, path, old) => true,
          );
          var removalAttempts = 0;
          await open(
            tester,
            collector,
            photoBytes: twoTonePhoto(),
            locale: locale,
            removeBackground: (_) async {
              removalAttempts++;
              return removalAttempts == 1 ? null : transparentCutout();
            },
          );
          await fill(tester);

          expect(
            find.text(
              AppUITranslations.translate(
                'Crop vật chính',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.text(AppUITranslations.translate('Tách nền', locale.toLanguageTag())),
            findsOneWidget,
          );
          expect(
            tester
                .widget<OutlinedButton>(
                  find.byKey(const ValueKey('around-remove-bg')),
                )
                .onPressed,
            isNull,
          );

          final cropButton = find.byKey(const ValueKey('around-crop'));
          await ensureFormControlVisible(tester, cropButton);
          await tester.tap(cropButton);
          await tester.pumpAndSettle();
          final cropSemantics = tester.getSemantics(
            find.byKey(const ValueKey('around-crop-viewport-semantics')),
          );
          expect(
            cropSemantics.label,
            AppUITranslations.translate('Vùng chọn crop ảnh', locale.toLanguageTag()),
          );
          expect(
            cropSemantics.hint,
            AppUITranslations.translate(
              'Kéo để chọn vùng; nếu không thể kéo, hãy chọn Dùng toàn bộ ảnh.',
              locale.toLanguageTag(),
            ),
          );
          expect(
            find.text(
              AppUITranslations.translate(
                'Áp dụng crop',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              AppUITranslations.translate(
                'Dùng toàn bộ ảnh',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('around-crop-cancel')));
          await tester.pumpAndSettle();

          await cropWhole(tester);
          final removeButton = find.byKey(const ValueKey('around-remove-bg'));
          await ensureFormControlVisible(tester, removeButton);
          await tester.tap(removeButton);
          await pumpUntilIdle(tester);
          await tester.pumpAndSettle();
          expect(removalAttempts, 1);
          expect(
            find.text(
              AppUITranslations.translate(
                'Chưa thể tách nền trên thiết bị này. Ảnh gốc vẫn được giữ nguyên.',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );

          await ensureFormControlVisible(tester, removeButton);
          await tester.tap(removeButton);
          await pumpUntilIdle(tester);
          await tester.pumpAndSettle();
          expect(removalAttempts, 2);
          expect(
            find.text(
              AppUITranslations.translate(
                'Đã tách nền bằng Google ML Kit.',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              AppUITranslations.translate(
                'Ảnh tách nền lưu dạng PNG trong suốt; bản xem trước đặt trên nền trắng.',
                locale.toLanguageTag(),
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.text(AppUITranslations.translate('Ảnh gốc', locale.toLanguageTag())),
            findsOneWidget,
          );
          expect(
            find.text(AppUITranslations.translate('Đã tách nền', locale.toLanguageTag())),
            findsOneWidget,
          );
          final preview = tester.widget<Container>(
            find.byKey(const ValueKey('around-photo-preview')),
          );
          expect(
            (preview.decoration! as BoxDecoration).color,
            const Color(0xFFFFFFFF),
          );
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
