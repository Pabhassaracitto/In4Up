// ICONIZE-001 — nghiệm thu HUB #355 mục 2: ảnh từ vựng phải THẮNG bundle
// và phải CẬP NHẬT dù nạp xong trước/sau khi engine sẵn sàng, kể cả đổi
// ảnh về sau. Cơ chế: IconizeService.sourcesRevision nằm trong cache key
// của IconizeSentenceText — notify kèm revision mới buộc tính lại câu.
//
// Test dựng engine từ ASSET THẬT (như bộ vàng 001b), ảnh user là file
// PNG 1×1 thật trong thư mục tạm (refreshVocabIcons kiểm existsSync).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/iconize/data/iconize_binary.dart';
import 'package:in4up/features/iconize/engine/iconize_engine.dart';
import 'package:in4up/features/iconize/engine/iconize_lemmatizer.dart';
import 'package:in4up/features/iconize/iconize_service.dart';
import 'package:in4up/features/iconize/iconize_settings.dart';
import 'package:in4up/features/iconize/widgets/iconize_sentence_text.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

DefaultIconizeEngine _loadEngine() {
  return DefaultIconizeEngine(
    concreteness: ConcretenessTable(
        File('assets/iconize/concreteness.bin').readAsBytesSync()),
    iconIndex: IconIndexTable(
        File('assets/iconize/icon_index.bin').readAsBytesSync()),
    iconsBundle: IconsBundle(
        File('assets/iconize/icons_bundle.bin').readAsBytesSync()),
    lemmatizer: IconizeLemmatizer.fromJsonString(
        File('assets/iconize/irregular_lemmas.json').readAsStringSync()),
  );
}

// PNG 1×1 trong suốt hợp lệ — Image.file decode được, không rơi vào
// errorBuilder của tầng render.
final List<int> _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

WordEntry _cat(String imagePath) => WordEntry(
      id: 'w-cat',
      word: 'cat',
      meaning: 'mèo',
      imageUrl: imagePath,
    );

String _imagePath(WidgetTester tester) {
  final img = tester.widget<Image>(find.byType(Image));
  return (img.image as FileImage).file.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late File img1;
  late File img2;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {});
    tmp = Directory.systemTemp.createTempSync('iconize_vocab_');
    img1 = File('${tmp.path}/cat_1.png')..writeAsBytesSync(_pngBytes);
    img2 = File('${tmp.path}/cat_2.png')..writeAsBytesSync(_pngBytes);
    await IconizeSettings().setEnabled(true);
    // Mỗi test tự quyết thời điểm engine sẵn sàng.
    IconizeService().debugSetEngineForTest(null);
    IconizeService().refreshVocabIcons(const []);
  });

  tearDown(() {
    tmp.deleteSync(recursive: true);
  });

  Widget host() => const MaterialApp(
        home: Scaffold(
          body: IconizeSentenceText(
            text: 'The cat sleeps all day.',
            declaredLang: 'en',
          ),
        ),
      );

  testWidgets(
      'ảnh nạp SAU khi engine ready vẫn hiển thị (revision phá cache key)',
      (tester) async {
    IconizeService().debugSetEngineForTest(_loadEngine());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    // Chưa có ảnh user → "cat" dùng icon bundle (SVG), không Image nào.
    // (Không đếm chính xác SvgPicture — câu có thể có thêm từ đạt chuẩn.)
    expect(find.byType(SvgPicture), findsWidgets);
    expect(find.byType(Image), findsNothing);

    // Ảnh user về ĐÍCH MUỘN — kết quả cũ không được che ảnh mới.
    await IconizeService().refreshVocabIcons([_cat(img1.path)]);
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(_imagePath(tester), img1.path);
  });

  testWidgets('ảnh nạp TRƯỚC khi engine ready: render đầu đã dùng ảnh',
      (tester) async {
    // Mô phỏng _activate(): refreshVocabIcons xong trước, engine ready sau.
    await IconizeService().refreshVocabIcons([_cat(img1.path)]);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing); // engine chưa ready → giữ chữ

    IconizeService().debugSetEngineForTest(_loadEngine());
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(_imagePath(tester), img1.path);
  });

  testWidgets('đổi ảnh về sau → câu tính lại, trỏ sang file mới',
      (tester) async {
    IconizeService().debugSetEngineForTest(_loadEngine());
    await IconizeService().refreshVocabIcons([_cat(img1.path)]);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(_imagePath(tester), img1.path);

    await IconizeService().refreshVocabIcons([_cat(img2.path)]);
    await tester.pumpAndSettle();
    expect(_imagePath(tester), img2.path);

    // Gỡ ảnh → quay về icon bundle (không kẹt kết quả cũ).
    await IconizeService().refreshVocabIcons(const []);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.byType(SvgPicture), findsWidgets);
  });
}
