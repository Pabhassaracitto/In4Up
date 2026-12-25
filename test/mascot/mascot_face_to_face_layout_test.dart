import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/widgets/mascot_face_to_face_layout.dart';
import 'package:in4up/core/language/app_ui_translations.dart';

void main() {
  test('new controls have priority locale translations and English fallback', () {
    for (final source in [
      'Trò chuyện mặt đối mặt', 'Trở về chat thường', 'Thu chat', 'Mở chat',
      'Gia sư trong preview', 'Linh vật trong preview', 'Dáng cá In4Up',
      'Sen ngọc–nước', 'Đầu chính diện · chuyển động thử nghiệm',
      'Khung chân dung', 'Chỉ đầu', 'Đầu & cổ', 'Đầu & ngực',
      'Chuyển động thử nghiệm · chưa kiểm tra trên thiết bị',
    ]) {
      for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'fr']) {
        expect(AppUITranslations.translate(source, locale), isNot(source));
      }
    }
  });
  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets('portrait and chat stay separate at $width dp', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Widget build(bool showChat) => MaterialApp(
            home: Scaffold(
              body: MascotFaceToFaceLayout(
                showConversation: showChat,
                portrait: const SizedBox(
                  key: Key('test-portrait'), width: 80, height: 80),
                conversation: const SizedBox.expand(
                  key: Key('test-conversation')),
              ),
            ),
          );

      await tester.pumpWidget(build(true));
      final portrait = tester.getRect(find.byKey(const Key('test-portrait')));
      final chat = tester.getRect(find.byKey(const Key('test-conversation')));
      expect(portrait.right, lessThanOrEqualTo(chat.left));
      expect(portrait.center.dx, closeTo(width / 4, .1));
      expect(chat.left, closeTo(width / 2, .1));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(build(false));
      expect(find.byKey(const Key('test-conversation')), findsNothing);
      final centered = tester.getRect(find.byKey(const Key('test-portrait')));
      expect(centered.center.dx, closeTo(width / 2, .1));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(build(true));
      expect(find.byKey(const Key('test-conversation')), findsOneWidget);
    });
  }
}
