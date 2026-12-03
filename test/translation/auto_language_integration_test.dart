import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/translation/cache/translation_cache.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/auto_language_identifier.dart';
import 'package:in4up/models/text_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/translation_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const text = 'This is a sufficiently long document for language identification.';
  const french = [LanguageCandidate('fr', 0.98)];
  late RecordingTranslationEngine engine;
  late TranslationService service;
  late TranslationTestDocument document;
  var identifications = 0;

  TranslationService createService(AutoLanguageIdentifier identifier) {
    return TranslationService.forTest(
      onlineEngines: [engine],
      networkAvailable: true,
      languageIdentifier: identifier,
      mlkitEngine: RecordingTranslationEngine('mlkit', available: false),
      offlineEngine: RecordingTranslationEngine('offline', available: false),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TranslationCache().clear();
    identifications = 0;
    engine = RecordingTranslationEngine('google_free');
    service = createService(AutoLanguageIdentifier(platformSupported: true,
      identify: (_) async { identifications++; return french; }));
    document = TranslationTestDocument()..translationServiceForTest = service;
    document.lines.add(TextItem(id: '0', content: text));
  });

  tearDown(() {
    document.dispose();
    service.dispose();
  });

  test('TranslationService AUTO refines before routing/cache; explicit bypasses', () async {
    final auto = await service.translateText(text, recordActivity: false);
    expect(auto.detectedLang, 'FR');
    expect(engine.log.single, startsWith('FR>VI:'));
    expect(identifications, 1);
    await service.translateText('$text Changed.', sourceLang: 'EN',
        recordActivity: false);
    expect(engine.log.last, startsWith('EN>VI:'));
    expect(identifications, 1);
  });

  test('configured explicit source bypasses even when sourceLang is omitted', () async {
    service.configure(sourceLang: 'EN');
    await service.translateText(text, recordActivity: false);
    expect(engine.log.single, startsWith('EN>VI:'));
    expect(identifications, 0);
  });

  test('read document AUTO warms getters and uses refined line source', () async {
    expect(document.translationSourceLanguage.translationCode, 'EN');
    expect(identifications, 0);
    await document.translateLine(0);
    expect(document.translationSourceLanguage.translationCode, 'FR');
    expect(document.translationSourceIsPinned, isFalse);
    expect(document.lines.single.sourceLanguageCode, 'FR');
    expect(document.lines.single.content, text);
    expect(engine.log.single, startsWith('FR>VI:'));
  });

  test('native refinement runs before the same-language guard', () async {
    service.configure(targetLang: 'EN');
    await document.translateAll();
    expect(engine.log.single, startsWith('FR>EN:'));
    expect(document.lines.single.translation, isNotNull);
  });

  test('pinned document source never invokes classifier or changes source', () async {
    await document.setTranslationSourceLanguage('EN', retranslateExisting: false);
    await document.translateAll();
    expect(identifications, 0);
    expect(engine.log.single, startsWith('EN>VI:'));
    expect(document.translationSourceLanguage.translationCode, 'EN');
    expect(document.translationSourceIsPinned, isTrue);
  });

  test('per-line AUTO refinement supports mixed documents without changing text', () async {
    final originals = [text, '$text Deuxieme.'];
    document.lines.add(TextItem(id: '1', content: originals[1]));
    await document.translateAll();
    expect(engine.log, hasLength(2));
    expect(engine.log.every((s) => s.startsWith('FR>VI:')), isTrue);
    expect(document.lines.map((line) => line.content), originals);
    expect(document.translationSourceIsPinned, isFalse);
  });

  for (final action in ['cancel', 'new-document', 'pin-source', 'target']) {
    test('$action during identification cannot apply a stale result', () async {
      service.dispose();
      final pending = Completer<List<LanguageCandidate>>();
      final started = Completer<void>();
      service = createService(AutoLanguageIdentifier(platformSupported: true,
        identify: (_) {
          started.complete();
          return pending.future;
        }));
      document.translationServiceForTest = service;
      final request = document.translateLine(0);
      await started.future;
      expect(document.isTranslating, isTrue);
      // A second click while identifying must not start a competing run.
      await document.translateLine(0);
      expect(engine.calls, 0);
      switch (action) {
        case 'cancel':
          document.cancelTranslation();
          break;
        case 'new-document':
          document.resetTranslationForNewDocument();
          document.lines..clear()..add(TextItem(id: 'new', content: 'New document'));
          break;
        case 'target':
          await document.setTranslationTargetLanguage('JA', retranslateExisting: false);
          break;
        case 'pin-source':
          await document.setTranslationSourceLanguage('DE', retranslateExisting: false);
          break;
      }
      pending.complete(french);
      await request;
      expect(engine.calls, 0);
      expect(document.isTranslating, isFalse);
      expect(document.lines.single.translation, isNull);
      if (action == 'pin-source') {
        expect(document.translationSourceLanguage.translationCode, 'DE');
      }
    });
  }

  test('TTS awaits Auto refinement but still checks playback epoch afterwards', () {
    // The global TTS facade owns native audio players. Keep this wiring pin in
    // addition to behavioral identifier tests; actual playback needs device QA.
    final source = File('lib/features/tts/tts_service.dart').readAsStringSync();
    final start = source.indexOf('final lang = language == null');
    final end = source.indexOf('_detectedLanguage = lang;', start);
    expect(start, greaterThan(0));
    final resolution = source.substring(start, end);
    expect(resolution, contains('await _resolveLanguage(text)'));
    expect(resolution, contains('AutoLanguageIdentifier.instance.detect(text)'));
    expect(resolution, contains('_normalizeRequestedLocale(language)'));
    expect(resolution, contains('if (isStaleEpoch(epoch)) return;'));
  });
}
