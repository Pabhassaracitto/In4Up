import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/vocab_image/around_me_capture.dart';
import 'package:in4up/features/vocab_image/around_me_screen.dart';

void main() {
  final photo = Uint8List.fromList(
    img.encodePng(img.Image(width: 20, height: 10)),
  );
  Future<void> open(
    WidgetTester tester,
    AroundMeCollector collector, {
    Future<Uint8List?> Function(bool)? pick,
  }) async {
    await tester.binding.setSurfaceSize(const Size(500, 1000));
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
                    pickPhoto: pick ?? (_) async => photo,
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

  Future<void> save(WidgetTester tester, {bool awaitingApproval = false}) async {
    await tester.ensureVisible(find.byKey(const ValueKey('around-save')));
    await tester.tap(find.byKey(const ValueKey('around-save')));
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
}
