import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/vocab_image/around_me_recognition.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 1]);
  test(
    'text messages retain wire format; image owns a bounded JPEG snapshot',
    () {
      expect(const OpenAiChatMessage('user', 'hello').toJson(), {
        'role': 'user',
        'content': 'hello',
      });
      final image = OpenAiChatMessage.image('objects', jpeg);
      final wire = jsonEncode(image.toJson());
      jpeg[3] = 2;
      expect(jsonEncode(image.toJson()), wire);
      expect(wire, contains('data:image/jpeg;base64,'));
      expect(
        () => OpenAiChatMessage.image('x', Uint8List(1)),
        throwsArgumentError,
      );
      expect(
        () => OpenAiChatMessage.image('x', Uint8List(3 * 1024 * 1024 + 1)),
        throwsArgumentError,
      );
    },
  );
  test('vision uses existing compatible endpoint and authentication', () async {
    final client = OpenAiCompatClient(
      baseUrl: 'https://example.com/v1',
      apiKey: 'test-only',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/v1/chat/completions');
        expect(request.headers['authorization'], 'Bearer test-only');
        final body = jsonDecode(request.body) as Map;
        expect(body['model'], 'vision');
        expect(body['messages'][0]['content'][1]['type'], 'image_url');
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': '[]'},
              },
            ],
          }),
          200,
        );
      }),
    );
    expect(
      await client.chatCompletion(
        model: 'vision',
        messages: [OpenAiChatMessage.image('x', jpeg)],
      ),
      '[]',
    );
  });
  test(
    'suggestion parsing bounds, deduplicates, ignores model language and rejects malformed data',
    () {
      final rows = AroundMeSuggestion.parse(
        '```json\n[{"word":" cup ","meaning":"cốc"},{"word":"CUP","meaning":"other"}]\n```',
        'en',
      );
      expect(rows.length, 1);
      expect(rows.single.word, 'cup');
      expect(rows.single.language, 'en');
      expect(AroundMeSuggestion.parse('[]', 'en'), isEmpty);
      for (final raw in [
        'oops',
        '{}',
        '[{"word":"x","meaning":""}]',
        '[{"word":"cup"}]',
        'x' * 16001,
      ]) {
        expect(
          () => AroundMeSuggestion.parse(raw, 'en'),
          throwsFormatException,
        );
      }
    },
  );
  test(
    'offline calls only its native channel; install receipt is not ready state',
    () async {
      const channel = MethodChannel('test/around-me');
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            if (call.method == 'available') return false;
            if (call.method == 'install') return true;
            return [
              {'word': 'Cup', 'score': 0.8},
            ];
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final recognizer = AroundMeRecognition(channel: channel);
      expect(await recognizer.offlineAvailable(), false);
      await recognizer.requestOfflineModel();
      final rows = await recognizer.offline(jpeg);
      expect(rows.single.language, 'en');
      expect(rows.single.meaning, isEmpty);
      expect(calls, ['available', 'install', 'label']);
    },
  );
  test(
    'offline-only and changed recipient configuration reject before transport',
    () async {
      SharedPreferences.setMockInitialValues({
        'ai_builtin_providers_seeded_v1': true,
      });
      final store = AiProviderStore.instance;
      await store.ensureLoaded();
      const provider = AiProviderConfig(
        id: 'vision-test',
        label: 'test',
        baseUrl: 'https://example.com/v1',
        chatModel: 'vision',
      );
      await store.upsert(provider);
      await store.updateRouting(
        const AiRoutingPrefs(
          modes: {AiRouteCapability.chat: AiRouteMode.offlineOnly},
        ),
      );
      final recognition = AroundMeRecognition();
      expect(await recognition.apiTarget(), isNull);
      await expectLater(
        recognition.online(jpeg, const AroundMeApiTarget(provider), 'en', 'vi'),
        throwsStateError,
      );
      await store.updateRouting(
        const AiRoutingPrefs(
          modes: {AiRouteCapability.chat: AiRouteMode.onlineFirst},
        ),
      );
      expect((await recognition.apiTarget())!.provider.id, provider.id);
      await store.upsert(provider.copyWith(enabled: false));
      await expectLater(
        recognition.online(jpeg, const AroundMeApiTarget(provider), 'en', 'vi'),
        throwsStateError,
      );
      await store.remove(provider.id);
    },
  );
  test(
    'cancellation or settings change during identity refresh prevents photo dispatch',
    () async {
      final store = AiProviderStore.instance;
      final tokens = AiIdentityTokenStore.instance;
      for (final cancel in [true, false]) {
        tokens.clear();
        final entered = Completer<void>();
        final pending = Completer<String?>();
        tokens.tokenProvider = () {
          entered.complete();
          return pending.future;
        };
        const provider = AiProviderConfig(
          id: 'relay-test',
          label: 'relay',
          baseUrl: 'https://example.com/v1',
          chatModel: 'vision',
          authMode: AiProviderAuthMode.firebaseIdToken,
        );
        await store.upsert(provider);
        await store.updateRouting(
          const AiRoutingPrefs(
            modes: {AiRouteCapability.chat: AiRouteMode.onlineFirst},
          ),
        );
        final recognition = AroundMeRecognition();
        final result = recognition.online(
          jpeg,
          const AroundMeApiTarget(provider),
          'en',
          'vi',
        );
        await entered.future;
        if (cancel) {
          recognition.cancel();
        } else {
          await store.updateRouting(
            const AiRoutingPrefs(
              modes: {AiRouteCapability.chat: AiRouteMode.offlineOnly},
            ),
          );
        }
        pending.complete('test-identity');
        await expectLater(result, throwsStateError);
        await store.remove(provider.id);
      }
      tokens.tokenProvider = null;
      tokens.clear();
    },
  );
}
