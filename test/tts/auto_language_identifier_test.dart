import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_language.dart';
import 'package:in4up/features/tts/auto_language_identifier.dart';
import 'package:in4up/features/tts/language_detector.dart';
import 'package:in4up/features/tts/language_identification_policy.dart';
import 'package:in4up/features/tts/mlkit_language_identifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const text = 'This is a sufficiently long sentence for identification.';
  final en = AppLanguageCatalog.english;
  final vi = AppLanguageCatalog.vietnamese;
  const french = [LanguageCandidate('fr', 0.98)];

  group('MLKIT-LANG-001 acceptance policy', () {
    test('confident supported winner; candidates need not be sorted', () {
      expect(LanguageIdentificationPolicy.accept(const [
        LanguageCandidate('en', 0.02),
        LanguageCandidate('fr', 0.98),
      ], heuristic: en)?.translationCode, 'FR');
    });

    test('threshold and margin are inclusive', () {
      expect(LanguageIdentificationPolicy.accept(const [
        LanguageCandidate('fr', 0.8),
        LanguageCandidate('en', 0.6),
      ], heuristic: en)?.translationCode, 'FR');
    });

    test('ambiguous, weak, und, unknown and invalid results are rejected', () {
      for (final candidates in <List<LanguageCandidate>>[
        [],
        [const LanguageCandidate('fr', 0.79)],
        [const LanguageCandidate('fr', 0.85), const LanguageCandidate('en', 0.7)],
        [const LanguageCandidate('und', 0.99)],
        [const LanguageCandidate('xx', 0.99)],
        [const LanguageCandidate('fr', 1.1)],
        [const LanguageCandidate('fr', -0.1)],
        [LanguageCandidate('fr', double.nan)],
        [LanguageCandidate('fr', double.infinity)],
      ]) {
        expect(LanguageIdentificationPolicy.accept(candidates, heuristic: en),
            isNull);
      }
    });

    test('unsupported winner is not replaced by a supported runner-up', () {
      expect(LanguageIdentificationPolicy.accept(const [
        LanguageCandidate('xx', 0.99), LanguageCandidate('fr', 0.01),
      ], heuristic: en), isNull);
    });

    test('romanized non-Latin language is not a native-script voice', () {
      for (final code in ['zh-Latn', 'ja-Latn', 'hi-Latn']) {
        expect(LanguageIdentificationPolicy.accept(
            [LanguageCandidate(code, 0.99)], heuristic: en), isNull);
      }
    });

    test('bare zh keeps Traditional hints; regional tags map explicitly', () {
      final traditional = AppLanguageCatalog.fromCode('ZH-TW');
      expect(LanguageIdentificationPolicy.accept(
          const [LanguageCandidate('zh', 0.99)],
          heuristic: traditional)?.translationCode, 'ZH-TW');
      expect(LanguageIdentificationPolicy.accept(
          const [LanguageCandidate('zh-Hant', 0.99)],
          heuristic: en)?.translationCode, 'ZH-TW');
      expect(LanguageIdentificationPolicy.accept(
          const [LanguageCandidate('fr-FR', 0.99)],
          heuristic: en)?.translationCode, 'FR');
    });

    test('no automatic refinement for a word, digits or Pali diacritics', () {
      for (final input in ['', 'hello', '1234567890123456',
        'Sabbe saṅkhārā aniccā ti', 'Namo tassa bhagavato arahato samma\u0304',
      ]) {
        expect(LanguageIdentificationPolicy.shouldIdentify(input), isFalse);
      }
      expect(LanguageIdentificationPolicy.shouldIdentify(text), isTrue);
      expect(LanguageIdentificationPolicy.shouldIdentify('這是一個足夠長度的中文測試句子'),
          isTrue);
    });

    test('bounded sample never cuts a surrogate pair', () {
      final sample = LanguageIdentificationPolicy.sample('  ${'😀' * 1100}');
      expect(sample.runes.length, LanguageIdentificationPolicy.maxSampleRunes);
      expect(sample.contains('\uFFFD'), isFalse);
    });
  });

  group('lazy optional mobile identifier', () {
    test('constructing and cached getters do not invoke native code', () async {
      var calls = 0;
      final id = AutoLanguageIdentifier(platformSupported: true, identify: (_) async {
        calls++;
        return french;
      });
      expect(id.detectCached(text).translationCode, 'EN');
      expect(calls, 0);
      expect((await id.detect(text)).translationCode, 'FR');
      expect(id.detectCached(text).translationCode, 'FR');
      expect((await id.detect('  $text  ')).translationCode, 'FR');
      expect(calls, 1);
    });

    test('explicit choice and short/Pali inputs bypass native code', () async {
      var calls = 0;
      final id = AutoLanguageIdentifier(platformSupported: true, identify: (_) async {
        calls++;
        return french;
      });
      expect((await id.detect(text, explicitCode: 'VI')).translationCode, 'VI');
      for (final input in ['hello', 'Sabbe saṅkhārā aniccā ti']) {
        expect((await id.detect(input, fallback: vi)).translationCode,
            LanguageDetector.detectLanguage(input, fallback: vi).translationCode);
      }
      expect(calls, 0);
    });

    test('unsupported desktop/web and platform errors retain the heuristic', () async {
      var calls = 0;
      final unsupported = AutoLanguageIdentifier(
        platformSupported: false,
        identify: (_) async { calls++; return french; },
      );
      expect((await unsupported.detect(text)).translationCode, 'EN');
      expect(calls, 0);
      for (final error in [MissingPluginException(), PlatformException(code: 'failed')]) {
        final id = AutoLanguageIdentifier(platformSupported: true,
          identify: (_) => throw error);
        expect((await id.detect(text)).translationCode, 'EN');
        // Failure must not poison the in-flight slot or cache.
        expect((await id.detect(text)).translationCode, 'EN');
      }
    });

    test('ambiguous results cache hypotheses, not a caller-specific fallback', () async {
      final id = AutoLanguageIdentifier(platformSupported: true,
          identify: (_) async => const [LanguageCandidate('und', 1)]);
      const unknown = 'blorptastic quuxomatic zzyzzymy';
      expect((await id.detect(unknown, fallback: vi)).translationCode, 'VI');
      expect((await id.detect(unknown, fallback: en)).translationCode, 'EN');
    });

    test('same-sample calls coalesce; other samples do not queue', () async {
      var calls = 0;
      final pending = Completer<List<LanguageCandidate>>();
      final id = AutoLanguageIdentifier(platformSupported: true,
          identify: (_) { calls++; return pending.future; });
      final first = id.detect(text);
      final second = id.detect(text);
      final other = await id.detect('$text Another sentence.');
      expect(other.translationCode, 'EN');
      pending.complete(french);
      expect((await first).translationCode, 'FR');
      expect((await second).translationCode, 'FR');
      expect(calls, 1);
    });

    test('timeout falls back; no queue while native is still running', () async {
      var calls = 0;
      final pending = Completer<List<LanguageCandidate>>();
      final id = AutoLanguageIdentifier(platformSupported: true,
        timeout: const Duration(milliseconds: 5),
        identify: (_) { calls++; return pending.future; });
      expect((await id.detect(text)).translationCode, 'EN');
      expect((await id.detect('$text Other text.')).translationCode, 'EN');
      expect(calls, 1);
      pending.complete(french);
      await Future<void>.delayed(Duration.zero);
      // The late result belongs only to its original text, not a document.
      expect(id.detectCached(text).translationCode, 'FR');
      expect(id.detectCached('$text Other text.').translationCode, 'EN');
    });

    test('LRU text cache is bounded', () async {
      var calls = 0;
      final id = AutoLanguageIdentifier(platformSupported: true,
        identify: (_) async { calls++; return french; });
      for (var i = 0; i <= AutoLanguageIdentifier.cacheCapacity; i++) {
        await id.detect('$text $i');
      }
      await id.detect('$text 0');
      expect(calls, AutoLanguageIdentifier.cacheCapacity + 2);
    });
  });

  group('real plugin bridge lifecycle, fake native channel', () {
    const channel = MethodChannel('google_mlkit_language_identifier');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('requests candidate distribution and closes after success', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'nlp#startLanguageIdentifier') {
          expect(call.arguments['possibleLanguages'], isTrue);
          return [{'language': 'fr', 'confidence': 0.98}];
        }
        return null;
      });
      final result = await identifyWithMlKit(text);
      expect(result.single.tag, 'fr');
      expect(calls.map((c) => c.method), [
        'nlp#startLanguageIdentifier', 'nlp#closeLanguageIdentifier',
      ]);
      expect(calls.first.arguments['id'], calls.last.arguments['id']);
    });

    test('closes on native failure too', () async {
      var closed = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'nlp#closeLanguageIdentifier') { closed = true; return null; }
        throw PlatformException(code: 'model_failure');
      });
      await expectLater(identifyWithMlKit(text), throwsA(isA<PlatformException>()));
      expect(closed, isTrue);
    });

    test('timeout never closes a still-running native request', () async {
      final pending = Completer<Object?>();
      var closed = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'nlp#closeLanguageIdentifier') { closed = true; return null; }
        return pending.future;
      });
      final id = AutoLanguageIdentifier(platformSupported: true,
          timeout: const Duration(milliseconds: 5));
      expect((await id.detect(text)).translationCode, 'EN');
      expect(closed, isFalse);
      pending.complete([{'language': 'fr', 'confidence': 0.98}]);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isTrue);
    });
  });
}
