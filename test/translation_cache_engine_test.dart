import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/pdf_reader/services/pdf_page_translate.dart';
import 'package:in4up/features/translation/cache/translation_cache.dart';
import 'package:in4up/features/translation/engines/llm_mt_engine.dart';
import 'package:in4up/features/translation/engines/translation_engine.dart';
import 'package:in4up/features/translation/text_provider_translation.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/auto_language_identifier.dart';
import 'package:in4up/features/web_reader/services/web_page_translation.dart';
import 'package:in4up/models/text_item.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translation/support/translation_fakes.dart';

/// Engine giả trả bản dịch RIÊNG cho từng câu, để test bắt được cả lỗi đặt
/// nhầm dòng lẫn nhầm ngôn ngữ (engine giả dùng chung trả một câu cho tất cả).
class _SentenceEngine extends RecordingTranslationEngine {
  _SentenceEngine() : super('google_free');

  @override
  Future<TranslationResult> translate({
    required String text,
    required String targetLang,
    String sourceLang = 'auto',
  }) async {
    final base = await super.translate(
      text: text,
      targetLang: targetLang,
      sourceLang: sourceLang,
    );
    if (!base.isSuccess) return base;
    return TranslationResult.success(
      original: text,
      translated: _expected(text, targetLang),
      engine: name,
      detectedLang: sourceLang,
      targetLang: targetLang,
    );
  }
}

/// Giống `TextProvider` ở một điểm quan trọng: mở tài liệu khác là THAY cả
/// danh sách dòng, không phải sửa danh sách cũ.
class _SwappableDocument extends ChangeNotifier with TranslationMixin {
  List<TextItem> current = <TextItem>[];

  @override
  List<TextItem> get lines => current;

  Future<void> saveCurrentTranslationsToCloud() async {}

  /// Đường mở .lrc / .srt / STT của `TextProvider`: bỏ lượt cũ rồi thay dòng.
  void openSubtitles(List<TextItem> next) {
    abandonTranslationRun();
    current = next;
  }
}

String _sentence(int number) => 'Hello world, this is sentence number $number.';

String _expected(String text, String target) {
  final number = RegExp(r'number (\d+)').firstMatch(text)?.group(1) ?? '?';
  return target == 'JA'
      ? '翻訳された文、番号$number。'
      : 'Xin chào, đây là bản dịch của câu số $number.';
}

Future<void> _seedCache(
  TranslationService service,
  Iterable<int> numbers,
  String target,
) async {
  for (final number in numbers) {
    final result = await service.translateText(
      _sentence(number),
      sourceLang: 'EN',
      targetLang: target,
      recordActivity: false,
    );
    expect(result.isSuccess, isTrue);
  }
}

bool _hasTranslation(TextItem line) =>
    (line.translation ?? '').trim().isNotEmpty;

int _painted(TranslationMixin doc) => doc.lines.where(_hasTranslation).length;

void _expectTranslated(TranslationMixin doc, String target) {
  for (final line in doc.lines) {
    expect(line.translation, _expected(line.content, target));
    expect(line.translationLanguageCode, target);
  }
}

/// Đổi ngôn ngữ khởi động lượt dịch mới dạng fire-and-forget.
Future<void> _untilIdle(TranslationMixin doc) async {
  final clock = Stopwatch()..start();
  while (doc.isTranslating) {
    if (clock.elapsed > const Duration(seconds: 12)) {
      fail('lượt dịch không kết thúc');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TranslationCache().clear();
  });

  test('Hy-MT and ML Kit caches do not overwrite each other', () async {
    final cache = TranslationCache();
    await cache.put(
      text: 'hello',
      sourceLang: 'EN',
      targetLang: 'VI',
      translation: 'xin chào hymt',
      engine: 'hymt|off',
    );
    await cache.put(
      text: 'hello',
      sourceLang: 'EN',
      targetLang: 'VI',
      translation: 'xin chào mlkit',
      engine: 'mlkit|on',
    );

    expect(
      await cache.get(
        text: 'hello',
        sourceLang: 'EN',
        targetLang: 'VI',
        engine: 'hymt|off',
      ),
      'xin chào hymt',
    );
    expect(
      await cache.get(
        text: 'hello',
        sourceLang: 'EN',
        targetLang: 'VI',
        engine: 'mlkit|on',
      ),
      'xin chào mlkit',
    );
  });

  test('switching engine does not return the previous pipeline cache', () async {
    final cache = TranslationCache();
    await cache.put(
      text: 'hello',
      sourceLang: 'EN',
      targetLang: 'VI',
      translation: 'bản Hy-MT cũ',
      engine: 'hymt|off',
    );

    expect(
      await cache.get(
        text: 'hello',
        sourceLang: 'EN',
        targetLang: 'VI',
        engine: 'auto|on',
      ),
      isNull,
    );
  });

  // XLAT-CACHE-AUDIT-001 — «đã có bản đệm mà vẫn hiện từng nhóm rồi chờ».
  //
  // Mốc thời gian ở đây chỉ đo phần CHỜ DO APP TỰ THÊM (engine giả trả ngay),
  // không phải tốc độ dịch trên máy thật.
  group('XLAT-CACHE-AUDIT-001 — Tab Đọc', () {
    const count = 40;
    late _SentenceEngine engine;
    late TranslationService service;
    late TranslationTestDocument doc;

    setUp(() async {
      engine = _SentenceEngine();
      service = translationTestService(google: engine);
      doc = TranslationTestDocument();
    });

    tearDown(() {
      doc.dispose();
      service.dispose();
    });

    test('toàn hit: $count câu hiện ra không gọi engine, không chờ giữa câu',
        () async {
      await _seedCache(service, Iterable<int>.generate(count), 'VI');
      final seeded = engine.calls;
      await doc.prepare(service, count: count);

      final clock = Stopwatch()..start();
      await doc.translateAll();

      expect(clock.elapsed, lessThan(const Duration(seconds: 2)),
          reason: 'bản cũ chờ 200 ms sau MỖI câu kể cả khi lấy từ bản đệm');
      expect(engine.calls, seeded);
      _expectTranslated(doc, 'VI');
      expect(doc.successfulTranslations, count);
      expect(doc.translationProgress, 1);
      expect(doc.translationStatus, TranslationRunStatus.succeeded);
      expect(doc.lastTranslationResult?.engineName, 'cache');
    });

    test('toàn miss: mỗi câu gọi engine đúng một lần, đúng thứ tự, giữ nhịp '
        'chờ cũ', () async {
      const misses = 32;
      await doc.prepare(service, count: misses);
      final paintedAtNotify = <int>[];
      doc.addListener(() => paintedAtNotify.add(_painted(doc)));

      final clock = Stopwatch()..start();
      await doc.translateAll();

      expect(engine.log,
          [for (var i = 0; i < misses; i++) 'EN>VI:${_sentence(i)}']);
      expect(clock.elapsed,
          greaterThan(const Duration(milliseconds: 190 * (misses - 1))),
          reason: 'quota engine thật không được bắn dồn');
      expect(paintedAtNotify, contains(1), reason: 'câu đầu hiện ngay');
      _expectTranslated(doc, 'VI');
      expect(doc.successfulTranslations, misses);
    });

    test('xen kẽ: mọi câu có bản đệm đã hiện khi engine mới nhận câu thiếu '
        'đầu tiên', () async {
      const missing = [0, 7, 19, 39];
      await _seedCache(
        service,
        [
          for (var i = 0; i < count; i++)
            if (!missing.contains(i)) i,
        ],
        'VI',
      );
      final seeded = engine.calls;
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      await doc.prepare(service, count: count);
      var paintedAtLastNotify = 0;
      doc.addListener(() => paintedAtLastNotify = _painted(doc));

      final run = doc.translateAll();
      await entered.future;

      expect(paintedAtLastNotify, count - missing.length,
          reason: 'UI phải được báo TRƯỚC khi chờ engine');
      for (var i = 0; i < count; i++) {
        expect(_hasTranslation(doc.lines[i]), !missing.contains(i));
      }
      expect(doc.isTranslating, isTrue);
      expect(doc.translationProgress, (count - missing.length) / count);

      gate.complete();
      await run;

      expect(engine.log.skip(seeded),
          [for (final i in missing) 'EN>VI:${_sentence(i)}']);
      _expectTranslated(doc, 'VI');
      expect(doc.translationProgress, 1);
      expect(doc.translationStatus, TranslationRunStatus.succeeded);
    });

    test('đổi đích A→B→A: dùng bản đệm đúng ngôn ngữ, chỉ gọi engine cho câu '
        'chưa có', () async {
      await _seedCache(service, Iterable<int>.generate(count), 'VI');
      // JA thiếu 2 câu cuối.
      await _seedCache(service, Iterable<int>.generate(count - 2), 'JA');
      final seeded = engine.calls;
      await doc.prepare(service, count: count);
      await doc.translateAll();
      _expectTranslated(doc, 'VI');

      final mixedLanguages = <String>{};
      doc.addListener(() {
        for (final line in doc.lines.where(_hasTranslation)) {
          if (line.translationLanguageCode !=
              doc.translationTargetLanguage.translationCode) {
            mixedLanguages.add('${line.translationLanguageCode}');
          }
        }
      });

      expect(await doc.setTranslationTargetLanguage('JA'), isTrue);
      await _untilIdle(doc);
      _expectTranslated(doc, 'JA');
      expect(engine.log.skip(seeded), [
        'EN>JA:${_sentence(count - 2)}',
        'EN>JA:${_sentence(count - 1)}',
      ]);

      expect(await doc.setTranslationTargetLanguage('VI'), isTrue);
      await _untilIdle(doc);
      _expectTranslated(doc, 'VI');
      expect(engine.calls, seeded + 2, reason: 'quay lại A không gọi engine');
      expect(mixedLanguages, isEmpty,
          reason: 'không lúc nào hiện bản dịch của ngôn ngữ kia');
    });

    test('đổi nguồn không dùng bản đệm của nguồn khác', () async {
      await _seedCache(service, [0, 1], 'VI');
      final seeded = engine.calls;
      await doc.prepare(service, count: 2);
      await doc.translateAll();
      expect(engine.calls, seeded);

      await doc.setTranslationSourceLanguage('DE');
      await _untilIdle(doc);

      expect(engine.log.skip(seeded),
          ['DE>VI:${_sentence(0)}', 'DE>VI:${_sentence(1)}']);
      expect(doc.lines.map((line) => line.sourceLanguageCode), ['DE', 'DE']);
    });

    test('đổi engine rồi đổi lại: mỗi engine giữ bản đệm riêng', () async {
      final mlkit = RecordingTranslationEngine('mlkit');
      final twoEngines = translationTestService(google: engine, mlkit: mlkit)
        ..preferEngine('google_free');
      await doc.prepare(twoEngines, count: 3);
      await doc.translateAll();
      expect((engine.calls, mlkit.calls), (3, 0));

      twoEngines.preferEngine('mlkit');
      await doc.translateAll();
      expect((engine.calls, mlkit.calls), (3, 3));
      expect(doc.lines.first.translation, 'Bản dịch mlkit.');

      twoEngines.preferEngine('google_free');
      await doc.translateAll();
      expect((engine.calls, mlkit.calls), (3, 3));
      _expectTranslated(doc, 'VI');
      twoEngines.dispose();
    });

    test('«Dịch lại tất cả» vẫn bỏ qua bản đệm', () async {
      await doc.prepare(service, count: 3);
      await doc.translateAll();
      await doc.translateAll(forceRetranslate: true);
      expect(engine.calls, 6);
      _expectTranslated(doc, 'VI');
    });

    test('dừng giữa chừng: giữ câu đã hiện, kết quả trả muộn không tô lên',
        () async {
      const missing = [5, 20];
      await _seedCache(
        service,
        [
          for (var i = 0; i < count; i++)
            if (!missing.contains(i)) i,
        ],
        'VI',
      );
      final seeded = engine.calls;
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      await doc.prepare(service, count: count);
      final run = doc.translateAll();
      await entered.future;

      doc.cancelTranslation();
      expect(doc.translationStatus, TranslationRunStatus.cancelled);
      expect(_painted(doc), count - missing.length);
      gate.complete();
      await run;

      expect(_painted(doc), count - missing.length);
      expect(doc.lines[5].translation, isNull);
      expect(engine.calls, seeded + 1, reason: 'đã dừng thì không gọi tiếp');

      // Bấm Dịch lại: câu trả muộn đã nằm trong bản đệm, chỉ còn câu 20.
      await doc.translateAll();
      expect(engine.log.last, 'EN>VI:${_sentence(20)}');
      expect(engine.calls, seeded + 2);
      _expectTranslated(doc, 'VI');
    });

    test('đổi ngôn ngữ khi engine còn đang trả lời: kết quả cũ không lẫn vào',
        () async {
      await _seedCache(service, Iterable<int>.generate(count), 'JA');
      // Vài câu tiếng Việt đã hiện ⇒ đổi đích phải tự dịch lại.
      await _seedCache(service, [0, 1, 2], 'VI');
      final seeded = engine.calls;
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      await doc.prepare(service, count: count);
      final oldRun = doc.translateAll();
      await entered.future;

      await doc.setTranslationTargetLanguage('JA');
      await _untilIdle(doc);
      _expectTranslated(doc, 'JA');
      expect(engine.calls, seeded + 1);

      gate.complete();
      await oldRun;
      _expectTranslated(doc, 'JA');
      expect(doc.translationStatus, TranslationRunStatus.succeeded);
    });

    test('mở tài liệu khác khi đang dịch: dòng mới không bị ghi nội dung cũ',
        () async {
      final reader = _SwappableDocument()..translationServiceForTest = service;
      await reader.setTranslationSourceLanguage('EN',
          retranslateExisting: false);
      reader.current = [
        for (var i = 0; i < 3; i++) TextItem(id: 'a$i', content: _sentence(i)),
      ];
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      final run = reader.translateAll();
      await entered.future;
      // Đường mở .lrc / .srt không gọi resetTranslationForNewDocument().
      reader.current = [
        for (var i = 100; i < 103; i++)
          TextItem(id: 'b$i', content: _sentence(i)),
      ];
      gate.complete();
      await run;

      expect(reader.lines.map((line) => line.content),
          [_sentence(100), _sentence(101), _sentence(102)]);
      expect(_painted(reader), 0);
      expect(engine.calls, 1, reason: 'lượt cũ không dịch tiếp tài liệu mới');
      expect(reader.isTranslating, isFalse);
      reader.dispose();
    });

    test('TextProvider thật: mở .srt khi đang dịch .lrc, kết quả về muộn không '
        'ghi vào phụ đề mới', () async {
      final dir = await Directory.systemTemp.createTemp('xlat-read-');
      Hive.init(dir.path);
      await Hive.openBox<dynamic>('settings');
      final reader = TextProvider()..translationServiceForTest = service;
      addTearDown(() async {
        reader.dispose();
        await Hive.close();
        await dir.delete(recursive: true);
      });
      final lyrics = await File('${dir.path}/a.lrc').writeAsString([
        for (var i = 0; i < 3; i++) '[00:0$i.00]${_sentence(i)}',
      ].join('\n'));
      final subtitles = await File('${dir.path}/b.srt').writeAsString([
        for (var i = 1; i < 4; i++)
          '$i\n00:00:0$i,000 --> 00:00:0$i,900\n${_sentence(100 + i)}',
      ].join('\n\n'));

      expect(await reader.loadTextFile(lyrics.path), isTrue);
      expect(reader.lines, hasLength(3));
      reader.restoreTranslationTargetLanguage('VI');
      await reader.setTranslationSourceLanguage('EN',
          retranslateExisting: false);
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      final oldRun = reader.translateAll();
      await entered.future;

      expect(await reader.loadTextFile(subtitles.path), isTrue);
      gate.complete();
      await oldRun;
      expect(reader.lines.map((line) => line.content),
          [_sentence(101), _sentence(102), _sentence(103)]);
      expect(_painted(reader), 0);
      expect(engine.calls, 1);
      expect(reader.isTranslating, isFalse);

      await reader.setTranslationSourceLanguage('EN',
          retranslateExisting: false);
      await reader.translateAll();
      _expectTranslated(reader, 'VI');
      expect(engine.calls, 4);
    });

    test('mở phụ đề khác khi đang dịch: lượt cũ bị bỏ, tài liệu mới dịch được '
        'ngay', () async {
      final reader = _SwappableDocument()..translationServiceForTest = service;
      await reader.setTranslationSourceLanguage('EN',
          retranslateExisting: false);
      reader.current = [
        for (var i = 0; i < 3; i++) TextItem(id: 'a$i', content: _sentence(i)),
      ];
      final gate = Completer<void>();
      final entered = Completer<void>();
      engine
        ..waitFor = gate.future
        ..onCall = () {
          if (!entered.isCompleted) entered.complete();
        };
      final oldRun = reader.translateAll();
      await entered.future;
      final revision = reader.translationDocumentRevision;

      reader.openSubtitles([
        for (var i = 100; i < 102; i++)
          TextItem(id: 'b$i', content: _sentence(i)),
      ]);
      expect(reader.isTranslating, isFalse);
      expect(reader.translationDocumentRevision, revision + 1);
      final newRun = reader.translateAll();
      expect(reader.isTranslating, isTrue);
      gate.complete();
      await Future.wait([oldRun, newRun]);

      expect(engine.log, [
        'EN>VI:${_sentence(0)}',
        'EN>VI:${_sentence(100)}',
        'EN>VI:${_sentence(101)}',
      ]);
      _expectTranslated(reader, 'VI');
      expect(reader.translationStatus, TranslationRunStatus.succeeded);
      reader.dispose();
    });

    test('«Thử lại»: dịch thường chỉ làm câu thiếu, «Dịch lại tất cả» thì làm '
        'lại hết', () async {
      await _seedCache(service, [0], 'VI');
      engine.succeeds = false;
      await doc.prepare(service, count: 2);
      await doc.translateAll();
      expect(doc.translationStatus, TranslationRunStatus.partial);
      engine
        ..succeeds = true
        ..log.clear();
      await doc.retryTranslation();
      expect(engine.log, ['EN>VI:${_sentence(1)}']);
      _expectTranslated(doc, 'VI');

      engine.succeeds = false;
      await doc.translateAll(forceRetranslate: true);
      expect(doc.translationStatus, TranslationRunStatus.failed);
      _expectTranslated(doc, 'VI'); // lỗi không xoá bản dịch đang có
      engine
        ..succeeds = true
        ..log.clear();
      await doc.retryTranslation();
      expect(engine.log,
          ['EN>VI:${_sentence(0)}', 'EN>VI:${_sentence(1)}']);
    });

    test('engine hỏng: câu có bản đệm vẫn hiện đủ, dừng sau 5 lỗi; dịch tiếp '
        'chỉ gọi câu còn thiếu', () async {
      final missing = [for (var i = 0; i < count; i += 4) i];
      await _seedCache(
        service,
        [
          for (var i = 0; i < count; i++)
            if (!missing.contains(i)) i,
        ],
        'VI',
      );
      final seeded = engine.calls;
      engine.succeeds = false;
      await doc.prepare(service, count: count);

      await doc.translateAll();
      expect(engine.calls, seeded + 5);
      expect(_painted(doc), count - missing.length);
      expect(doc.failedTranslations, 5);
      expect(doc.translationStatus, TranslationRunStatus.partial);
      expect(doc.translationError, contains('model unavailable'));

      engine.succeeds = true;
      await doc.translateAll();
      expect(engine.log.skip(seeded + 5),
          [for (final i in missing) 'EN>VI:${_sentence(i)}']);
      _expectTranslated(doc, 'VI');
      expect(doc.translationError, isNull);
    });

    test('nguồn «Tự nhận diện»: tra bản đệm bằng đúng ngôn ngữ đã nhận diện',
        () async {
      final auto = TranslationService.forTest(
        onlineEngines: [engine],
        mlkitEngine: RecordingTranslationEngine('mlkit', available: false),
        offlineEngine: RecordingTranslationEngine('offline', succeeds: false),
        networkAvailable: true,
        languageIdentifier: AutoLanguageIdentifier(
          platformSupported: true,
          identify: (_) async => const [LanguageCandidate('fr', 0.98)],
        ),
      );
      doc.translationServiceForTest = auto;
      doc.lines.addAll([
        for (var i = 0; i < count; i++)
          TextItem(id: '$i', content: _sentence(i)),
      ]);
      for (final line in doc.lines) {
        await auto.translateText(line.content, recordActivity: false);
      }
      expect(engine.log.every((entry) => entry.startsWith('FR>VI:')), isTrue);

      await doc.translateAll();

      expect(engine.calls, count);
      _expectTranslated(doc, 'VI');
      expect(doc.lines.map((line) => line.sourceLanguageCode).toSet(), {'FR'});
      auto.dispose();
    });

    test('mở lại app: tô bản đệm dù cấu hình Server & API chưa kịp nạp',
        () async {
      final env = TranslationTestLlmEnv();
      final backend = TranslationTestLlmBackend();
      TranslationService open() => TranslationService.forTest(
            onlineEngines: [engine],
            mlkitEngine: RecordingTranslationEngine('mlkit', available: false),
            offlineEngine:
                RecordingTranslationEngine('offline', succeeds: false),
            llmMtEngine: LlmMtEngine.forTest(env: env, backend: backend),
            networkAvailable: true,
          );
      final before = open();
      await _seedCache(before, Iterable<int>.generate(count), 'VI');
      expect(backend.calls, count);
      before.dispose();

      final reopened = open();
      await doc.prepare(reopened, count: count);
      expect(await doc.rehydrateTranslationsFromCache(), count);
      expect(_painted(doc), count);
      expect(backend.calls, count);
      expect(engine.calls, 0);
      reopened.dispose();
    });

    test('tô lại bản đệm không ghi đè tài liệu vừa mở sau đó', () async {
      await _seedCache(service, [0, 1], 'VI');
      final reader = _SwappableDocument()..translationServiceForTest = service;
      await reader.setTranslationSourceLanguage('EN',
          retranslateExisting: false);
      reader.current = [
        for (var i = 0; i < 2; i++) TextItem(id: 'a$i', content: _sentence(i)),
      ];
      final pending = reader.rehydrateTranslationsFromCache();
      reader.current = [
        for (var i = 100; i < 102; i++)
          TextItem(id: 'b$i', content: _sentence(i)),
      ];
      await pending;

      expect(reader.lines.map((line) => line.content),
          [_sentence(100), _sentence(101)]);
      expect(_painted(reader), 0);
      reader.dispose();
    });
  });

  group('XLAT-CACHE-AUDIT-001 — dịch vụ dùng chung', () {
    test('dịch theo lô (phụ đề YouTube) không chờ sau câu có bản đệm',
        () async {
      final engine = _SentenceEngine();
      final service = translationTestService(google: engine);
      await _seedCache(service, Iterable<int>.generate(36), 'VI');
      final seeded = engine.calls;

      final clock = Stopwatch()..start();
      final results = await service.translateBatch(
        [for (var i = 0; i < 36; i++) _sentence(i)],
        sourceLang: 'EN',
        targetLang: 'VI',
      );
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
      expect(engine.calls, seeded);
      expect(results.map((r) => r.translatedText),
          [for (var i = 0; i < 36; i++) _expected(_sentence(i), 'VI')]);

      clock.reset();
      await service.translateBatch(
        [for (var i = 100; i < 104; i++) _sentence(i)],
        sourceLang: 'EN',
        targetLang: 'VI',
        delayBetween: const Duration(milliseconds: 50),
      );
      expect(clock.elapsed,
          greaterThan(const Duration(milliseconds: 140)),
          reason: 'câu gọi engine thật vẫn giữ nhịp');
      service.dispose();
    });

    test('trang PDF và trang web: chỉ chờ sau đoạn gọi engine thật', () async {
      const delay = Duration(milliseconds: 100);
      final texts = [for (var i = 0; i < 32; i++) _sentence(i)];
      for (final usedEngine in [false, true]) {
        final units = usedEngine ? texts.take(4).toList() : texts;
        final clock = Stopwatch()..start();
        final pdf = await translatePdfPageUnits(
          pageIndex: 0,
          seeds: ocrTextToTranslationSeeds(0, units.join('\n\n')),
          translate: (text) async => _expected(text, 'VI'),
          usedEngine: () => usedEngine,
          delayBetween: delay,
        );
        final pdfTime = clock.elapsed;
        clock.reset();
        final web = await translateWebPageUnits(
          units: units,
          translate: (text) async => _expected(text, 'VI'),
          usedEngine: () => usedEngine,
          delayBetween: delay,
        );
        final webTime = clock.elapsed;

        final expected = [for (final text in units) _expected(text, 'VI')];
        expect(pdf.translations.map((unit) => unit.translation), expected);
        expect(web.translations.map((unit) => unit.translation), expected);
        for (final elapsed in [pdfTime, webTime]) {
          expect(elapsed > const Duration(milliseconds: 280), usedEngine,
              reason: 'usedEngine=$usedEngine, $elapsed');
        }
      }
    });

    test('câu lẫn hai ngôn ngữ đọc lại được phần đã dịch', () async {
      final engine = RecordingTranslationEngine('google_free');
      final service = translationTestService(google: engine);
      Future<TranslationResult> translate({bool skipCache = false}) =>
          service.translateText(
            'Hôm nay tôi học bài mới. The quick brown fox jumps over the lazy '
            'dog. Bài học này rất thú vị.',
            sourceLang: 'VI',
            targetLang: 'VI',
            skipCache: skipCache,
            recordActivity: false,
          );
      final first = await translate();
      expect(first.isSuccess, isTrue);
      expect(engine.calls, 1);
      final second = await translate();
      expect(second.translatedText, first.translatedText);
      expect(second.engineName, 'cache');
      expect(engine.calls, 1);
      await translate(skipCache: true);
      expect(engine.calls, 2);
      service.dispose();
    });

    test('lấy từ bản đệm không ghi nội dung câu ra log', () async {
      final engine = _SentenceEngine();
      final service = translationTestService(google: engine);
      await _seedCache(service, [0], 'VI');
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => logs.add('$message');
      try {
        await _seedCache(service, [0], 'VI');
      } finally {
        debugPrint = original;
      }
      expect(engine.calls, 1);
      expect(logs.where((line) => line.contains('Hello world')), isEmpty);
      service.dispose();
    });
  });
}
