import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/vocab_image/around_me_recognition.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/vocab_image/around_me_capture.dart';
import 'package:in4up/features/vocab_image/around_me_screen.dart';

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
  final photo = Uint8List.fromList(
    img.encodePng(img.Image(width: 20, height: 10)),
  );
  Future<void> open(
    WidgetTester tester,
    AroundMeCollector collector, {
    Future<Uint8List?> Function(bool)? pick,
    AroundMeRecognition? recognition,
    Future<Uint8List?> Function(Uint8List)? remove,
  }) async {
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              child: const Text('open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AroundMeScreen(
                    collector: collector,
                    recognition: recognition,
                    pickPhoto: pick ?? (_) async => photo,
                    preparePhoto: (bytes) async => bytes,
                    removeBackground: remove,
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

  Future<void> fill(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('around-gallery')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('around-word')), 'kettle');
    await tester.enterText(
      find.byKey(const ValueKey('around-meaning')),
      'ấm nước',
    );
    tester.testTextInput.hide();
    await tester.pump();
  }

  Future<void> save(
    WidgetTester tester, {
    bool awaitingApproval = false,
  }) async {
    final saveButton = find.byKey(const ValueKey('around-save'));
    // Preview tools below the photo can push Save below the fold.
    await tester.scrollUntilVisible(
      saveButton,
      250,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(saveButton);
    if (awaitingApproval) {
      // The busy indicator deliberately keeps animating behind the dialog.
      // Advance the route transition without waiting for all animation to stop.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    } else {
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
        await tester.scrollUntilVisible(
          button,
          250,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(recognizer.uploads, 0);
        if (!approve) {
          Navigator.of(tester.element(find.byType(AlertDialog))).pop(false);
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
          await tester.pumpAndSettle();
        }
        expect(writes, 0);
        expect(find.byType(AroundMeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // ── VOCAB-CUTOUT-001 (THƯ-15 · P1) ─────────────────────────────────

  testWidgets('crop overlay opens and can be dismissed without changes', (
    tester,
  ) async {
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(tester, collector);
    await fill(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('around-crop')));
    await tester.tap(find.byKey(const ValueKey('around-crop')));
    await tester.pumpAndSettle();
    // Overlay hiện; chưa có cutout ⇒ SegmentedButton không hiện.
    // 'Crop the subject' xuất hiện 2 lần: nút chính + tiêu đề overlay.
    expect(find.text('Crop the subject'), findsNWidgets(2));
    expect(find.text('Apply crop'), findsOneWidget);
    expect(find.text('Background removed'), findsNothing);
    // Bỏ overlay ⇒ không thay đổi ảnh, không crash.
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    // Overlay đóng; chỉ còn nút chính trên màn hình gốc.
    expect(find.text('Crop the subject'), findsOneWidget);
    expect(find.byType(AroundMeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('background removal failure keeps original and notifies', (
    tester,
  ) async {
    var writes = 0, removals = 0;
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) {
        writes++;
        return true;
      },
    );
    await open(
      tester,
      collector,
      // Không có ML Kit trong test ⇒ service trả null ⇒ fallback.
      remove: (bytes) async {
        removals++;
        return null;
      },
    );
    await fill(tester);
    // Trên môi trường test không có ML Kit ⇒ service trả null ⇒ fallback.
    final removeButton = find.byKey(const ValueKey('around-remove-bg'));
    await tester.scrollUntilVisible(
      removeButton,
      250,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(removeButton);
    await tester.pumpAndSettle();
    // Tách nền phải được gọi (handler gắn vào nút).
    expect(removals, 1);
    expect(
      find.text(
        'Background removal is not available on this device yet. The original image is kept unchanged.',
      ),
      findsOneWidget,
    );
    // Không có cutout ⇒ không có SegmentedButton Ảnh gốc/Đã tách nền.
    expect(find.text('Background removed'), findsNothing);
    // Ảnh gốc vẫn hiển thị, có thể lưu bình thường.
    expect(find.byType(Image), findsOneWidget);
    await save(tester);
    expect(writes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('undo button absent until a crop or cutout is applied', (
    tester,
  ) async {
    final collector = AroundMeCollector(
      lookup: (_, language) => null,
      storePhoto: (_) async => 'local.jpg',
      commit: (_, path, old) => true,
    );
    await open(tester, collector);
    await fill(tester);
    // Không crop/cutout ⇒ nút Hoàn tác không có.
    expect(find.byKey(const ValueKey('around-undo-cutout')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('around-crop')));
    await tester.tap(find.byKey(const ValueKey('around-crop')));
    await tester.pumpAndSettle();
    // Quay lại; nút Hoàn tác vẫn chưa có vì crop chưa apply.
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('around-undo-cutout')), findsNothing);
    expect(find.byType(AroundMeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
