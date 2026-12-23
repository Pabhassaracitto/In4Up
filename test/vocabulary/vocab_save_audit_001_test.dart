// test/vocabulary/vocab_save_audit_001_test.dart
//
// VOCAB-SAVE-AUDIT-001 (THƯ-29) — Đọc/Hiểu: lưu từ và cụm câu vào wordlist.
//
// Khoá các hợp đồng mà audit 1.40.7+52 chỉ ra qua code production:
//  1. Nút Lưu thất bại phải có phản hồi ("Chưa lưu được vào WordList"),
//     không im lặng như chưa từng bấm — kể cả khi phiên nguồn hết hạn
//     (canCommit=false) và khi bridge từ chối đoạn quá ngắn.
//  2. Chủ đề vừa gõ mà chưa Enter phải được tính khi bấm Lưu (trước đây
//     chỉ onSubmitted mới chọn ⇒ mất chủ đề im lặng).
//  3. Ảnh đính kèm: đường dẫn tuyệt đối app-private chỉ lưu/đọc ở đoạn
//     tương đối `vocabulary_images/<file>`; JSON không mang đường dẫn
//     riêng của máy; thumbnail mất file hiện icon hỏng thay vì spinner
//     quay mãi.
//  4. Thanh nổi tab Đọc: lưu nhanh trả kết quả thật, lưu đầy đủ mở sheet
//     trước khi gỡ thanh nổi (source-lock — harness widget đầy đủ của
//     ReadModeController/TextProvider ngoài phạm vi file này).
//
// Dữ liệu kiểm thử tiếng Việt/multilingual: cụm "đi chợ nấu cơm" +
// chủ đề "Ẩm thực" đi xuyên UI production (SelectionSaveSheet → bridge →
// provider) chứ không phải hằng số trong test.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/vocab_image/vocab_image_thumbnail.dart';
import 'package:in4up/features/vocab_image/vocab_media_type.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/widgets/selection_save_sheet.dart';
import 'package:provider/provider.dart';

/// Provider giả ghi lại đúng tham số production nhận được.
class _Vocabulary extends VocabularyProvider {
  int writes = 0;
  String? savedText;
  String? savedTopic;
  String? savedLanguage;

  @override
  WordEntry addWithAutoClassify({
    required String text,
    String meaning = '',
    String? phonetic,
    String? phoneticSource,
    VocabContext? context,
    VocabularyType? forceType,
    String language = 'en',
    String? topic,
    String? canonicalText,
    bool applyTypeToExisting = false,
    bool forceIndependent = false,
  }) {
    writes++;
    savedText = text;
    savedTopic = topic;
    savedLanguage = language;
    return WordEntry(
      id: 'saved',
      word: canonicalText ?? text,
      meaning: meaning,
      example: text,
      topics: topic == null ? <String>[] : <String>[topic],
    );
  }
}

void main() {
  group('VOCAB-SAVE-AUDIT-001: chuẩn hoá đường dẫn ảnh', () {
    test('đường dẫn tuyệt đối app-private → chỉ còn vocabulary_images/', () {
      expect(
        normalizeStoredMediaPath(
            '/data/user/0/com.example.in4up/app_flutter/vocabulary_images/abc123.jpg'),
        'vocabulary_images/abc123.jpg',
      );
      expect(
        normalizeStoredMediaPath(
            'C:\\Users\\x\\app_flutter\\vocabulary_images\\a.json'),
        'vocabulary_images/a.json',
      );
    });

    test('relative path và URL http giữ nguyên; rỗng/null → rỗng', () {
      expect(normalizeStoredMediaPath('vocabulary_images/a.webp'),
          'vocabulary_images/a.webp');
      expect(normalizeStoredMediaPath('https://example.com/a.jpg'),
          'https://example.com/a.jpg');
      expect(normalizeStoredMediaPath(null), '');
      expect(normalizeStoredMediaPath('   '), '');
    });

    test('đường tuyệt đối ngoài vocabulary_images không bị đoán nơi ở', () {
      expect(normalizeStoredMediaPath('/storage/emulated/0/DCIM/a.jpg'),
          '/storage/emulated/0/DCIM/a.jpg');
    });

    test('ghi qua setMediaSlot và toJson đều không mang đường riêng của máy',
        () {
      final entry = WordEntry(id: 'w1', word: 'butterfly', meaning: 'bướm');
      entry.setMediaSlot(
          1, '/data/user/0/pkg/app_flutter/vocabulary_images/x.webp');
      expect(entry.imageUrl, 'vocabulary_images/x.webp');

      final legacy = WordEntry(
        id: 'w2',
        word: 'dog',
        meaning: 'con chó',
        imageUrl: '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg',
        imageUrl2: '/data/user/0/pkg/app_flutter/vocabulary_images/z.jpg',
      );
      final json = legacy.toJson();
      expect(json['imageUrl'], 'vocabulary_images/y.jpg');
      expect(json['imageUrl2'], 'vocabulary_images/z.jpg');
      // Đối tượng trong bộ nhớ không bị toJson sửa ngược.
      expect(legacy.imageUrl,
          '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg');
    });

    testWidgets(
        'đường tuyệt đối cũ vẫn hiện ảnh khi file cùng tên còn trong '
        'vocabulary_images', (tester) async {
      final dir = Directory.systemTemp.createTempSync('vocab-salvage-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final imageDir = Directory('${dir.path}/vocabulary_images')
        ..createSync(recursive: true);
      File('${imageDir.path}/abc.png').writeAsBytesSync(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='));

      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => dir.path);
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VocabImageThumbnail(
              imageUrl:
                  '/data/user/0/other.pkg/app_flutter/vocabulary_images/abc.png',
              size: 48,
            ),
          ),
        ),
      );
      for (var i = 0; i < 30 && find.byType(Image).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('VOCAB-SAVE-AUDIT-001: SelectionSaveSheet (UI production)', () {
    Future<void> openSheet(
      WidgetTester tester,
      _Vocabulary vocabulary, {
      required String text,
      bool Function()? canCommit,
    }) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      VocabularyBridge.init(vocabulary);
      addTearDown(() => VocabularyBridge.init(null));
      await tester.pumpWidget(
        ChangeNotifierProvider<VocabularyProvider>.value(
          value: vocabulary,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  child: const Text('open'),
                  onPressed: () => SelectionSaveSheet.show(
                    context,
                    text: text,
                    sourceLabel: 'Test source',
                    contextBuilder: (_) => VocabContext.fromStory(
                      storyTitle: 'Test source',
                      lineIndex: 0,
                      surroundingText: text,
                      anchorText: text,
                    ),
                    canCommit: canCommit,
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

    testWidgets('phiên hết hạn: không ghi, có phản hồi lỗi, sheet vẫn mở',
        (tester) async {
      final vocabulary = _Vocabulary();
      addTearDown(vocabulary.dispose);
      var current = true;
      await openSheet(tester, vocabulary,
          text: 'selected words', canCommit: () => current);

      current = false;
      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      expect(vocabulary.writes, 0);
      expect(find.byType(SelectionSaveSheetView), findsOneWidget);
      // Chuỗi lỗi đã có trong catalog (en) — không rò tiếng Việt ở locale en.
      expect(find.text('Could not save to WordList'), findsOneWidget);
    });

    testWidgets('đoạn quá ngắn bị từ chối cũng phải báo lỗi, không im lặng',
        (tester) async {
      final vocabulary = _Vocabulary();
      addTearDown(vocabulary.dispose);
      await openSheet(tester, vocabulary, text: 'x');

      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      expect(vocabulary.writes, 0);
      expect(find.byType(SelectionSaveSheetView), findsOneWidget);
      expect(find.text('Could not save to WordList'), findsOneWidget);
    });

    testWidgets(
        'chủ đề tiếng Việt gõ mà chưa Enter vẫn được lưu cùng cụm tiếng Việt',
        (tester) async {
      final vocabulary = _Vocabulary();
      addTearDown(vocabulary.dispose);
      await openSheet(tester, vocabulary, text: 'đi chợ nấu cơm');

      await tester.enterText(find.byType(TextField).first, 'Ẩm thực');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(vocabulary.writes, 1);
      expect(vocabulary.savedText, 'đi chợ nấu cơm');
      expect(vocabulary.savedTopic, 'Ẩm thực');
      expect(find.byType(SelectionSaveSheetView), findsNothing);
    });
  });

  group('VOCAB-SAVE-AUDIT-001: thumbnail mất file', () {
    testWidgets('hiện icon ảnh hỏng thay vì spinner quay mãi',
        (tester) async {
      final dir = Directory.systemTemp.createTempSync('vocab-thumb-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => dir.path);
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VocabImageThumbnail(
              imageUrl: 'vocabulary_images/missing.jpg',
              size: 48,
            ),
          ),
        ),
      );
      for (var i = 0;
          i < 30 && find.byIcon(Icons.broken_image).evaluate().isEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byIcon(Icons.broken_image), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('VOCAB-SAVE-AUDIT-001: thanh nổi tab Đọc (source-lock)', () {
    late String source;
    setUp(() {
      source = File('lib/screens/read_mode/widgets/floating_text_actions.dart')
          .readAsStringSync();
    });

    test('lưu nhanh trả kết quả thật và chỉ đóng thanh khi thành công', () {
      expect(source, contains('bool _saveQuick(BuildContext context)'));
      expect(source, contains('if (_saveQuick(context)) onDismiss();'));
      expect(source, contains('Chưa lưu được vào WordList'));
    });

    test('lưu đầy đủ mở sheet trước khi gỡ thanh nổi', () {
      final saveFull = source.indexOf('void _saveFull');
      final openSheet = source.indexOf('showAppGlassModalSheet(', saveFull);
      final dismiss = source.indexOf('onDismiss();', saveFull);
      expect(saveFull, greaterThanOrEqualTo(0));
      expect(openSheet, greaterThan(saveFull));
      expect(dismiss, greaterThan(openSheet));
    });

    test('sheet lưu đầy đủ tính chủ đề đang gõ và báo chủ đề/ngôn ngữ', () {
      expect(source, contains('_newTopicCtrl.text.trim()'));
      expect(source, contains('labelForLanguage(_selectedLanguage)'));
    });
  });
}
