import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/mascot/mascot_conversation_view.dart';
import 'package:in4up/features/mascot/widgets/mascot_conversation_view_controls.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;

  setUpAll(() {
    temp = Directory.systemTemp.createTempSync('mascot_view_');
    Hive.init(temp.path);
  });
  tearDownAll(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('unknown, missing and closed settings use the chat-only default', () async {
    const store = MascotConversationViewStore();
    expect(store.load(), MascotConversationView.chat);
    final box = await Hive.openBox<dynamic>('settings');
    try {
      await box.put(kMascotConversationViewKey, 'unknown');
      expect(store.load(), MascotConversationView.chat);
      for (final view in MascotConversationView.values) {
        await store.save(view);
        expect(store.load(), view);
      }
    } finally {
      await box.close();
    }
    expect(store.load(), MascotConversationView.chat);
  });

  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets('icon-label controls switch views without losing draft at $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      var view = MascotConversationView.chat;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
          return Column(children: [
            if (view != MascotConversationView.character)
              TextField(controller: controller),
            MascotConversationViewControls(
              value: view,
              onChanged: (next) => setState(() => view = next),
            ),
          ]);
        })),
      ));
      await tester.enterText(find.byType(TextField), 'Bản nháp');
      for (final next in [MascotConversationView.split,
          MascotConversationView.character, MascotConversationView.chat]) {
        final button = find.byKey(ValueKey('mascot-view-${next.name}'));
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        await tester.tap(button);
        await tester.pump();
        expect(view, next);
        expect(controller.text, 'Bản nháp');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
