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
//  3. Ảnh đính kèm: CHỈ đường dẫn chứng minh thuộc app-private (đoạn
//     `/app_flutter/vocabulary_images/`) mới rút còn relative khi GHI
//     qua setMediaSlot hoặc ĐỌC qua resolvePath; `toJson` KHÔNG biến đổi
//     dữ liệu cũ (phản hồi HUB 251e, PR #380). Thumbnail: mất file hiện
//     icon hỏng thay vì spinner quay mãi, và lượt resolve cũ không ghi
//     đè khi `imageUrl` đổi nhanh.
//  3b. Ghi bền: snackbar thành công chỉ sau `flushPendingWordSaves()`
//     xác nhận Hive ghi thật; box đóng/ghi lỗi ⇒ báo lỗi, không khẳng
//     định đã lưu (test Hive thật + widget giả lập flush lỗi).
//  4. Thanh nổi tab Đọc: lưu nhanh trả kết quả thật, lưu đầy đủ mở sheet
//     trước khi gỡ thanh nổi (source-lock — harness widget đầy đủ của
//     ReadModeController/TextProvider ngoài phạm vi file này).
//
// Dữ liệu kiểm thử tiếng Việt/multilingual: cụm "đi chợ nấu cơm" +
// chủ đề "Ẩm thực" đi xuyên UI production (SelectionSaveSheet → bridge →
// provider) chứ không phải hằng số trong test.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

/// Provider giả ghi lại đúng tham số production nhận được.
class _Vocabulary extends VocabularyProvider {
  int writes = 0;

  /// Giả lập kết quả ghi Hive bền (mặc định như provider thật khi ghi OK).
  bool flushResult = true;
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

  @override
  Future<bool> flushPendingWordSaves() async => flushResult;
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

    test('đường NGOÀI app chứa cả vocabulary_images/ giữ nguyên byte-for-byte',
        () {
      // Ảnh thật của người dùng ngoài thư mục của app, cùng basename với
      // file trong app: cắt ở đây sẽ trỏ nhầm sang ảnh trùng tên và mất
      // tham chiếu gốc (điểm chặn của HUB 251e, PR #380).
      expect(
        normalizeStoredMediaPath(
            '/storage/emulated/0/Pictures/vocabulary_images/shared.jpg'),
        '/storage/emulated/0/Pictures/vocabulary_images/shared.jpg',
      );
      expect(
        normalizeStoredMediaPath(
            '/data/user/0/com.example.in4up/files/vocabulary_images/a.jpg'),
        '/data/user/0/com.example.in4up/files/vocabulary_images/a.jpg',
      );
      expect(
        normalizeStoredMediaPath(
            'C:\\Users\\x\\Pictures\\vocabulary_images\\a.jpg'),
        'C:\\Users\\x\\Pictures\\vocabulary_images\\a.jpg',
      );
      // URL chứa đoạn thư mục cũng không bị đụng.
      expect(
        normalizeStoredMediaPath(
            'https://cdn.example.com/vocabulary_images/a.jpg'),
        'https://cdn.example.com/vocabulary_images/a.jpg',
      );
    });

    test('setMediaSlot rút gọn ở cổng ghi; toJson KHÔNG biến đổi dữ liệu cũ',
        () {
      // Cổng ghi mới: đường app_flutter chứng minh được thuộc app → relative.
      final entry = WordEntry(id: 'w1', word: 'butterfly', meaning: 'bướm');
      entry.setMediaSlot(
          1, '/data/user/0/pkg/app_flutter/vocabulary_images/x.webp');
      expect(entry.imageUrl, 'vocabulary_images/x.webp');

      // Serialize dữ liệu cũ: giữ nguyên byte-for-byte (HUB 251e) — backup/
      // sync không mất tham chiếu, đối tượng không bị sửa ngược.
      final legacy = WordEntry(
        id: 'w2',
        word: 'dog',
        meaning: 'con chó',
        imageUrl: '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg',
        imageUrl2: '/storage/emulated/0/Pictures/vocabulary_images/z.jpg',
      );
      final json = legacy.toJson();
      expect(json['imageUrl'],
          '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg');
      expect(json['imageUrl2'],
          '/storage/emulated/0/Pictures/vocabulary_images/z.jpg');
      expect(legacy.imageUrl,
          '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg');
    });

    test('round-trip production: JSON cũ → fromJson → toJson bất biến', () {
      const raw = '/data/user/0/pkg/app_flutter/vocabulary_images/y.jpg';
      final legacy = WordEntry(
        id: 'w3',
        word: 'dog',
        meaning: 'con chó',
        imageUrl: raw,
      );
      final restored = WordEntry.fromJson(legacy.toJson());
      expect(restored.imageUrl, raw);
      expect(restored.toJson()['imageUrl'], raw);
      expect(WordEntry.fromJson(restored.toJson()).toJson()['imageUrl'], raw);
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

    testWidgets('ghi Hive lỗi: không báo thành công giả, sheet vẫn mở',
        (tester) async {
      final vocabulary = _Vocabulary()..flushResult = false;
      addTearDown(vocabulary.dispose);
      await openSheet(tester, vocabulary, text: 'selected words');

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // addContextual đã vào bộ nhớ (writes=1) nhưng flush Hive lỗi ⇒
      // snackbar thành công KHÔNG được hiện; báo lỗi + giữ sheet mở để
      // người dùng thử lại (HUB 251e: snackbar ≠ bằng chứng đã lưu).
      expect(vocabulary.writes, 1);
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

    testWidgets('imageUrl đổi nhanh: lượt resolve cũ không ghi đè lượt mới',
        (tester) async {
      final dir = Directory.systemTemp.createTempSync('vocab-thumb-race-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final imageDir = Directory('${dir.path}/vocabulary_images')
        ..createSync(recursive: true);
      File('${imageDir.path}/b.png').writeAsBytesSync(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII='));
      // a.png cố ý không tồn tại: nếu lượt cũ thắng race, kết quả null sẽ
      // ghi đè và hiện icon hỏng (đúng lỗi HUB 251e chỉ ra).

      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final gate = Completer<void>();
      var channelCalls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        channelCalls++;
        if (channelCalls == 1) await gate.future;
        return dir.path;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));

      Widget thumb(String url) => MaterialApp(
            home: Scaffold(
              body: VocabImageThumbnail(imageUrl: url, size: 48),
            ),
          );

      await tester.pumpWidget(thumb('vocabulary_images/a.png'));
      await tester.pump();
      // Đổi sang ảnh B (file thật) trong khi lượt A còn bị giữ ở cổng.
      await tester.pumpWidget(thumb('vocabulary_images/b.png'));
      for (var i = 0; i < 30 && find.byType(Image).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(Image), findsOneWidget);

      // Thả cổng: lượt A hoàn tất muộn với kết quả null — guard phải bỏ
      // qua, không cho hiện ảnh hỏng của A đè lên B.
      gate.complete();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('VOCAB-SAVE-AUDIT-001: ghi Hive bền thật (HUB 251e)', () {
    late Directory root;
    late VocabularyProvider provider;

    setUpAll(() async {
      root = await Directory.systemTemp.createTemp('vocab-save-durable-');
      Hive.init(root.path);
      await VocabularyProvider.ensureBoxOpen();
      final settings = await Hive.openBox('settings');
      await settings.put('ipa_save_source', 'off');
    });
    tearDownAll(() async {
      await Hive.close();
      await root.delete(recursive: true);
    });
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = VocabularyProvider();
    });
    tearDown(() async {
      if (Hive.isBoxOpen('vocabulary_v2')) {
        await Hive.box<String>('vocabulary_v2').clear();
      }
      provider.dispose();
    });

    test('flush=true và đọc lại được JSON đã ghi từ Hive', () async {
      final entry = provider.addWithAutoClassify(
        text: 'lưu bền',
        meaning: 'nghĩa bền',
        topic: 'Ẩm thực',
        language: 'vi',
      );
      expect(await provider.flushPendingWordSaves(), isTrue);
      expect(provider.lastWordSaveError, isNull);

      final raw = Hive.box<String>('vocabulary_v2').get(entry.id);
      expect(raw, isNotNull);
      final restored = WordEntry.fromJson(jsonDecode(raw!));
      expect(restored.word, entry.word);
      expect(restored.meaning, 'nghĩa bền');
      expect(restored.topics, contains('Ẩm thực'));
    });

    test('box đã đóng: flush=false + lastWordSaveError, không thành công giả',
        () async {
      // Lượt ghi ấm trước để provider ổn định, rồi đóng box thật.
      provider.addWithAutoClassify(text: 'warm up', meaning: 'x');
      expect(await provider.flushPendingWordSaves(), isTrue);

      await Hive.box<String>('vocabulary_v2').close();
      provider.addWithAutoClassify(text: 'không lưu được', meaning: 'y');
      expect(await provider.flushPendingWordSaves(), isFalse);
      expect(provider.lastWordSaveError, isNotNull);

      // Mở lại box: ghi được nữa và flush xác nhận thật.
      await Hive.openBox<String>('vocabulary_v2');
      final entry =
          provider.addWithAutoClassify(text: 'lưu lại được', meaning: 'z');
      expect(await provider.flushPendingWordSaves(), isTrue);
      expect(Hive.box<String>('vocabulary_v2').get(entry.id), isNotNull);
    });
  });

  group('VOCAB-SAVE-AUDIT-001: thanh nổi tab Đọc (source-lock)', () {
    late String source;
    setUp(() {
      source = File('lib/screens/read_mode/widgets/floating_text_actions.dart')
          .readAsStringSync();
    });

    test('lưu nhanh chờ ghi Hive bền và chỉ đóng thanh khi thành công', () {
      expect(source,
          contains('Future<bool> _saveQuick(BuildContext context) async'));
      expect(source, contains('await vocabProvider.flushPendingWordSaves()'));
      expect(source, contains('if (await _saveQuick(context)) onDismiss();'));
      expect(source, contains('Chưa lưu được vào WordList'));
    });

    test('sheet lưu đầy đủ và SelectionSaveSheet chờ ghi bền', () {
      expect(source, contains('Future<void> _doSave() async'));
      expect(source, contains('await vocabProvider.flushPendingWordSaves()'));
      final sheet =
          File('lib/widgets/selection_save_sheet.dart').readAsStringSync();
      expect(sheet, contains('await VocabularyBridge.flushPendingWordSaves()'));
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
