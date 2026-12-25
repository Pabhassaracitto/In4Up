// SARA-CHAT-AUDIT-001 — đường API THẬT của facade với máy chủ giả trên
// loopback. Tách file vì TestWidgetsFlutterBinding chặn mọi HTTP.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_context_builder.dart';
import 'package:in4up/features/mascot/mascot_prompts.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('provider giả nhận đủ ngữ cảnh Sara + câu hỏi, chỉ ở đúng lượt',
      () async {
    final requests = <List<dynamic>>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final body = jsonDecode(await utf8.decoder.bind(request).join())
          as Map<String, dynamic>;
      requests.add(body['messages'] as List<dynamic>);
      request.response.headers
          .set(HttpHeaders.contentTypeHeader, 'text/event-stream');
      request.response.add(utf8.encode(
        'data: ${jsonEncode({
              'choices': [
                {
                  'index': 0,
                  'delta': {'content': 'ok'}
                }
              ]
            })}\n\ndata: [DONE]\n\n',
      ));
      await request.response.close();
    });

    SharedPreferences.setMockInitialValues({
      'ai_builtin_providers_seeded_v1': true,
      'ai_providers_json_v1': encodeProviders([
        AiProviderConfig(
          id: 'fake',
          label: 'Fake',
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          chatModel: 'fake-model',
        ),
      ]),
      'ai_routing_json_v1': jsonEncode(const AiRoutingPrefs(
        modes: {AiRouteCapability.chat: AiRouteMode.onlineFirst},
      ).toJson()),
    });
    final facade = AiServiceFacade();
    await facade.initialize(modelPath: '', useMock: true);
    await AiProviderStore.instance.ensureLoaded();
    addTearDown(facade.dispose);

    final context = buildMascotOneShotContext(
      const MascotContextData(surface: 'Đọc', documentTitle: 'Demo.pdf'),
      systemPrompt: buildMascotDefaultSystemPrompt(),
    );
    await facade.sendMessage('What does apple mean?', oneShotContext: context);
    await facade.sendMessage('And pear?');

    expect(requests, hasLength(2));
    final first = (requests[0].last as Map)['content'] as String;
    expect(first, '${context.trim()}\n\nCâu hỏi: What does apple mean?');
    expect(first, contains('Demo.pdf'));
    expect((requests[1].last as Map)['content'], 'And pear?');
    expect(jsonEncode(requests[1]), isNot(contains('Demo.pdf')),
        reason: 'ngữ cảnh một lần không được lặp lại ở lượt sau');
    expect(facade.chatMessages.last.text, 'ok');
  }, timeout: const Timeout(Duration(seconds: 30)));
}
