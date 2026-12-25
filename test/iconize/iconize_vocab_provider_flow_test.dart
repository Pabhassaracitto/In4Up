// ICONIZE-001 — nghiệm thu HUB #355 vòng 2 mục 1: đổi/xóa ảnh từ vựng
// KHI ICONIZE ĐANG BẬT phải tự cập nhật, đi qua LUỒNG THẬT:
// VocabularyProvider.updateImageUrl → notify → listener trong
// IconizeToggleButton → refreshVocabIcons → sourcesRevision phá cache.
// Test KHÔNG gọi refreshVocabIcons tay — khác iconize_vocab_refresh_test
// (test đơn vị của service); đây là test luồng provider/UI.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/iconize/data/iconize_binary.dart';
import 'package:in4up/features/iconize/engine/iconize_engine.dart';
import 'package:in4up/features/iconize/engine/iconize_lemmatizer.dart';
import 'package:in4up/features/iconize/iconize_service.dart';
import 'package:in4up/features/iconize/iconize_settings.dart';
import 'package:in4up/features/iconize/widgets/iconize_sentence_text.dart';
import 'package:in4up/features/iconize/widgets/iconize_toggle_button.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:provider/provider.dart';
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

// PNG 1×1 trong suốt hợp lệ — Image.file decode được (cùng fixture với
// iconize_vocab_refresh_test.dart).
final List<int> _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Chạy mutation provider trong vùng ASYNC THẬT: _saveWord ghi Hive bằng
/// IO thật — trong FakeAsync của testWidgets các future đó không về đích,
/// put giữ lock làm Hive.close() ở tearDownAll treo 12 phút (CI bắt được).
Future<void> _io(WidgetTester tester, void Function() action) =>
    tester.runAsync(() async {
      action();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

String _imagePath(WidgetTester tester) {
  final img = tester.widget<Image>(find.byType(Image));
  return (img.image as FileImage).file.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory imgDir;
  late File img1;
  late File img2;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('iconize_flow_');
    Hive.init(root.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    await settings.put('ipa_save_source', 'off');
  });

  tearDownAll(() async {
    // Phòng hộ: nếu còn put Hive dở dang giữ lock (zone fake async của
    // testWidgets không tự hoàn tất IO thật), close không được treo suite.
    // try/catch thay vì onTimeout: Hive.close() trả Future<List<void>> —
    // closure () {} sai kiểu generic lúc runtime (CI đã bắt).
    try {
      await Hive.close().timeout(const Duration(seconds: 20));
    } catch (_) {}
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {});
    imgDir = Directory.systemTemp.createTempSync('iconize_flow_img_');
    img1 = File('${imgDir.path}/cat_1.png')..writeAsBytesSync(_pngBytes);
    img2 = File('${imgDir.path}/cat_2.png')..writeAsBytesSync(_pngBytes);
    await IconizeSettings().setEnabled(false);
    IconizeService().debugSetEngineForTest(_loadEngine());
    await IconizeService().refreshVocabIcons(const []);
  });

  tearDown(() {
    imgDir.deleteSync(recursive: true);
  });

  Widget host(VocabularyProvider provider) =>
      ChangeNotifierProvider<VocabularyProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                IconizeToggleButton(),
                IconizeSentenceText(
                  text: 'The cat sleeps all day.',
                  declaredLang: 'en',
                ),
              ],
            ),
          ),
        ),
      );

  testWidgets(
      'bật qua nút → ảnh hiện; ĐỔI ảnh qua provider khi đang bật → tự cập '
      'nhật; XÓA ảnh → rơi về icon bundle (không gọi refresh tay)',
      (tester) async {
    final provider = VocabularyProvider();
    addTearDown(provider.dispose);
    await _io(tester, () => provider.addWord(WordEntry(
          id: 'w-cat',
          word: 'cat',
          meaning: 'mèo',
          imageUrl: img1.path,
        )));

    await tester.pumpWidget(host(provider));
    await tester.pumpAndSettle();
    // Chưa bật → giữ chữ, không ảnh.
    expect(find.byType(Image), findsNothing);

    // Bật bằng chính nút production.
    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(_imagePath(tester), img1.path);

    // ĐỔI ảnh qua đúng API production — không đụng IconizeService.
    await _io(tester, () => provider.updateImageUrl('w-cat', img2.path));
    await tester.pumpAndSettle();
    expect(_imagePath(tester), img2.path);

    // XÓA ảnh → quay về icon bundle cho "cat".
    await _io(tester, () => provider.updateImageUrl('w-cat', null));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.byType(SvgPicture), findsWidgets);
  });

  testWidgets('đang TẮT thì notify provider không nạp gì; bật lại mới refresh',
      (tester) async {
    final provider = VocabularyProvider();
    addTearDown(provider.dispose);
    await _io(tester, () => provider.addWord(WordEntry(
          id: 'w-cat',
          word: 'cat',
          meaning: 'mèo',
        )));

    await tester.pumpWidget(host(provider));
    await tester.pumpAndSettle();

    // Gán ảnh khi đang tắt — listener phải BỎ QUA (không nạp khi tắt).
    await _io(tester, () => provider.updateImageUrl('w-cat', img1.path));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);

    // Bật → _activate refresh từ đầu → ảnh hiện.
    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(_imagePath(tester), img1.path);
  });
}
