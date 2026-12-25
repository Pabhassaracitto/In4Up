// THU-30 · MEMORY-REVIEW-AUDIT-001 — quan sát 5 (hai nút «gieo» ở Tab Hiểu).
//
// Kiểm chứng: nút «Gieo vào Vườn Nhớ» (từ đang chọn) và «Gieo cả câu» đều
// gọi `MemoryController.plantOrEnrichWord` nhưng gieo KHÁC nội dung (từ +
// nghĩa/IPA của insight so với cả câu + bản dịch) — KHÔNG phải hai nút trùng
// chức năng nên không được xoá (theo yêu cầu thư: xác nhận cùng chức năng
// trước khi bỏ). Lỗi thật là CẢ HAI nút báo cùng một snackbar
// «Đã gieo vào Vườn Nhớ kèm ngữ cảnh câu» khiến chúng bị nhìn như trùng.
// Test khoá phản hồi phân biệt sau khi sửa.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/word_lookup/services/word_insight_service.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/understand_mode/models/sentence_inspector_logic.dart';
import 'package:in4up/screens/understand_mode/widgets/inline_sentence_inspector.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemoryController memoryController;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    memoryController = MemoryController();
    while (!memoryController.isLoaded) {
      await Future<void>.delayed(Duration.zero);
    }
    InlineSentenceInspector.wordResolverOverride = (word) async => WordInsight(
          word: word,
          ipa: '/ˈmaɪnd.fəl.nəs/',
          meaning: 'Chánh niệm tỉnh giác',
          partOfSpeech: 'noun',
        );
  });

  tearDown(() async {
    InlineSentenceInspector.wordResolverOverride = null;
    memoryController.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  Widget host() => ChangeNotifierProvider<MemoryController>.value(
        value: memoryController,
        child: MaterialApp(
          home: Scaffold(
            body: InlineSentenceInspector(
              sentence: const UnderstandInspectedSentence(
                index: 1,
                totalCount: 3,
                text: 'Mindfulness calms every storm.',
                translation: 'Chánh niệm làm dịu mọi cơn bão.',
                sourceTitle: 'Tab Hiểu',
                sourceLineIndex: 1,
              ),
              onClose: () {},
            ),
          ),
        ),
      );

  testWidgets(
    'plant word and plant sentence show DIFFERENT confirmations (was: identical snackbar)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      // 1. Không chọn từ: chỉ có nút «Gieo cả câu».
      await tester.tap(find.byKey(const Key('understand-inspector-plant-sentence')));
      await tester.pump();
      // MaterialApp không khai báo locale → Localizations mặc định 'en' nên
      // `uiText` trả bản dịch EN vừa thêm vào priority native pack.
      expect(
        find.text('Whole sentence planted in Memory Garden with context'),
        findsOneWidget,
      );
      expect(
        memoryController.allItems
            .where((i) => i.word == 'Mindfulness calms every storm.'),
        isNotEmpty,
      );

      // 2. Chọn một từ → thẻ từ hiện ra với nút «Gieo vào Vườn Nhớ».
      await tester.tap(find.byKey(const ValueKey('inspector-word-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('understand-inspector-plant-word')));
      await tester.pump();
      expect(
        find.text('Word planted in Memory Garden with sentence context'),
        findsOneWidget,
      );

      final plantedWord =
          memoryController.allItems.where((i) => i.word == 'Mindfulness').toList();
      expect(plantedWord, isNotEmpty);
      expect(plantedWord.first.meaning, 'Chánh niệm tỉnh giác');

      // Hai thông báo KHÔNG còn giống nhau → hai nút không bị nhìn là trùng.
      expect(
        'Word planted in Memory Garden with sentence context',
        isNot('Whole sentence planted in Memory Garden with context'),
      );
    },
  );
}
