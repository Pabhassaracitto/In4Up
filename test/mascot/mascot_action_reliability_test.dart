import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/features/mascot/mascot_action_policy.dart';
import 'package:in4up/features/mascot/mascot_controller.dart';
import 'package:in4up/features/mascot/mascot_context_builder.dart';
import 'package:in4up/features/mascot/mascot_live_document.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/features/mascot/mascot_intent_registry.dart';
import 'package:in4up/features/mascot/mascot_pdf_action.dart';
import 'package:in4up/features/mascot/mascot_pdf_request.dart';
import 'package:in4up/features/mascot/mascot_playback_action.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReplyEngine implements AiEngine {
  final Future<String> Function(String) reply;
  ReplyEngine(this.reply);
  @override
  AiEngineState get state => AiEngineState.ready;
  @override
  bool get isBusy => false;
  @override
  Future<void> get modelReady async {}
  @override
  Future<bool> initialize({required String modelPath}) async => true;
  @override
  Future<bool> recover({String? reason}) async => true;
  @override
  Future<void> warmUp() async {}
  @override
  Future<void> dispose() async {}
  @override
  Stream<AiAnalysis> analyze({
    required String text,
    required AiAnalysisType type,
    String? context,
    double temperature = 0.1,
    int maxTokens = 256,
  }) async* {
    yield AiAnalysis(
      inputText: text,
      summary: await reply(text),
      topics: const [],
      terms: const [],
      success: true,
      language: 'en',
      analysisType: type,
      generatedAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pdf = MascotIntentRegistry.byId('pdf_reader')!;
  late AiServiceFacade facade;
  late MascotController controller;
  late ShellActionCallbacks callbacks;
  final calls = <String>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    facade = AiServiceFacade();
    facade.debugAttachEngine(
      ReplyEngine((_) async => 'Proposal [[action:pdf_reader]]'),
      modelLoaded: true,
    );
    controller = MascotController(facade: facade);
    callbacks = ShellActionCallbacks(
      onSetListenMode: (_) {},
      onSetReadMode: (_) {},
      onHandleTool: (id) async {
        calls.add(id);
      },
    );
    ShellActionHub.instance.attach(callbacks);
  });
  tearDown(() {
    ShellActionHub.instance.detach(callbacks);
    controller.dispose();
    facade.dispose();
  });

  test(
    'exact VI/EN commands only; no negation, quotes, questions or compounds',
    () {
      expect(MascotActionPolicy.direct('Mở PDF!')?.id, 'pdf_reader');
      expect(MascotActionPolicy.direct('open PDF')?.id, 'pdf_reader');
      for (final input in [
        'đừng mở PDF',
        'do not open pdf',
        'không mở PDF',
        '"mở PDF"',
        'mở PDF?',
        'mở PDF rồi xóa file',
        'cách mở PDF',
        'open pdf and pause audio',
        'explain open pdf',
        'open pdf book X page 25',
      ]) {
        expect(MascotActionPolicy.direct(input), isNull, reason: input);
      }
    },
  );

  test(
    'exact command executes without any model call; void callback is dispatch-only',
    () async {
      facade.debugAttachEngine(
        ReplyEngine((_) async => throw StateError('must not call model')),
        modelLoaded: true,
      );
      await controller.send('mở PDF');
      expect(calls, ['pdf_reader']);
      expect(controller.lastExecution!.status, MascotActionStatus.dispatched);
      expect(
        controller.lastExecution!.feedbackSource,
        isNot(contains('Đã mở')),
      );
    },
  );

  test(
    'model proposal cannot operate until user explicitly confirms',
    () async {
      await controller.send('Compare paragraph A with paragraph B');
      expect(calls, isEmpty);
      expect(controller.pendingAction?.id, 'pdf_reader');
      await controller.confirmAction();
      expect(calls, ['pdf_reader']);
      await controller.confirmAction();
      expect(calls, hasLength(1));
    },
  );

  for (final kind in ['stop', 'clear', 'new-send', 'close']) {
    test(
      '$kind prevents late model reply from authorizing an action',
      () async {
        final pending = Completer<String>();
        final started = Completer<void>();
        facade.debugAttachEngine(
          ReplyEngine((_) {
            started.complete();
            return pending.future;
          }),
          modelLoaded: true,
        );
        final send = controller.send('Compare paragraph A with paragraph B');
        await started.future;
        switch (kind) {
          case 'stop':
            controller.stop();
          case 'clear':
            await controller.clear();
          case 'new-send':
            await controller.send('open read tab');
          case 'close':
            controller.cancelActions();
        }
        pending.complete('Done [[action:pdf_reader]]');
        await send;
        expect(calls, isEmpty);
        expect(controller.pendingAction, isNull);
        expect(controller.lastParsedReply, isNull);
      },
    );
  }

  test(
    'per-queue-item receipts never reuse old/shared assistant messages',
    () async {
      facade.debugAttachEngine(
        ReplyEngine((text) async => 'reply for $text'),
        modelLoaded: true,
      );
      ChatMessage? first, second;
      final one = facade.sendMessage(
        'first',
        onReply: (reply) => first = reply,
      );
      final two = facade.sendMessage(
        'second',
        onReply: (reply) => second = reply,
      );
      await Future.wait([one, two]);
      expect(first!.text, 'reply for first');
      expect(second!.text, 'reply for second');
      expect(first!.id, isNot(second!.id));
    },
  );

  test('facade receipt is null for a stopped local inference', () async {
    final pending = Completer<String>();
    final started = Completer<void>();
    facade.debugAttachEngine(
      ReplyEngine((_) {
        started.complete();
        return pending.future;
      }),
      modelLoaded: true,
    );
    ChatMessage? receipt;
    var delivered = false;
    final turn = facade.sendMessage(
      'request',
      onReply: (message) {
        receipt = message;
        delivered = true;
      },
    );
    await started.future;
    facade.stopGenerating();
    pending.complete('[[action:pdf_reader]]');
    await turn;
    expect(delivered, isTrue);
    expect(receipt, isNull);
  });

  test(
    'hub catches callback errors and honours stale/detached hosts',
    () async {
      var current = true;
      final pending = Completer<MascotActionStatus>();
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async {},
        onExecuteTool: (_, __) => pending.future,
      );
      ShellActionHub.instance.attach(callbacks);
      final result = ShellActionHub.instance.execute(
        pdf,
        isCurrent: () => current,
      );
      current = false;
      pending.complete(MascotActionStatus.opened);
      expect((await result).status, MascotActionStatus.cancelled);
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async => throw StateError('picker failed'),
      );
      ShellActionHub.instance.attach(callbacks);
      expect(
        (await ShellActionHub.instance.execute(pdf)).status,
        MascotActionStatus.failed,
      );
      ShellActionHub.instance.detach(callbacks);
      expect(
        (await ShellActionHub.instance.execute(pdf)).status,
        MascotActionStatus.unsupported,
      );
    },
  );

  test('detach while a tool is pending invalidates its receipt', () async {
    final pending = Completer<MascotActionStatus>();
    callbacks = ShellActionCallbacks(
      onSetListenMode: (_) {},
      onSetReadMode: (_) {},
      onHandleTool: (_) async {},
      onExecuteTool: (_, __) => pending.future,
    );
    ShellActionHub.instance.attach(callbacks);
    final first = ShellActionHub.instance.execute(pdf);
    final duplicate = await ShellActionHub.instance.execute(pdf);
    expect(duplicate.status, MascotActionStatus.unsupported);
    ShellActionHub.instance.detach(callbacks);
    pending.complete(MascotActionStatus.opened);
    expect((await first).status, MascotActionStatus.cancelled);
  });

  test(
    'palette can dispatch a selected tool without reentrant lockout',
    () async {
      final selected = MascotIntentRegistry.byId('read_library')!;
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async {},
        onExecuteTool: (id, current) async {
          calls.add(id);
          if (id == 'mascot_palette') {
            return (await ShellActionHub.instance.execute(
              selected,
              isCurrent: current,
            )).status;
          }
          return MascotActionStatus.dispatched;
        },
      );
      ShellActionHub.instance.attach(callbacks);
      final result = await ShellActionHub.instance.execute(
        MascotIntentRegistry.byId('mascot_palette')!,
      );
      expect(result.status, MascotActionStatus.dispatched);
      expect(calls, ['mascot_palette', 'read_library']);
    },
  );

  test(
    'stop does not relabel an already dispatched action as cancelled',
    () async {
      await controller.send('open read tab');
      expect(controller.lastExecution!.status, MascotActionStatus.dispatched);
      controller.stop();
      expect(controller.lastExecution!.status, MascotActionStatus.dispatched);
    },
  );

  test('reopen latest PDF is offline and does not invoke the model', () async {
    facade.debugAttachEngine(
      ReplyEngine((_) async => throw StateError('must not call model')),
      modelLoaded: true,
    );
    await controller.send('mở lại PDF gần nhất');
    expect(calls, ['pdf_reopen_recent']);
    expect(controller.lastExecution!.status, MascotActionStatus.dispatched);
  });

  test(
    'named PDF/page requests are offline, typed and never use legacy picker',
    () async {
      facade.debugAttachEngine(
        ReplyEngine((_) async => throw StateError('no model needed')),
        modelLoaded: true,
      );
      MascotPdfRequest? received;
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async => fail('must not open picker'),
        onPdfRequest: (request, current) async {
          expect(current(), isTrue);
          received = request;
          return MascotActionStatus.opened;
        },
      );
      ShellActionHub.instance.attach(callbacks);
      await controller.send('mở PDF "Kinh Pháp Cú" trang 1');
      expect(received!.title, 'Kinh Pháp Cú');
      expect(received!.pageNumber, 1);
      expect(controller.lastExecution!.status, MascotActionStatus.opened);
    },
  );

  test(
    'named arguments cannot be applied to a different registry action',
    () async {
      final result = await ShellActionHub.instance.execute(
        MascotIntentRegistry.byId('tab_home')!,
        pdfRequest: const MascotPdfRequest(title: 'Book'),
      );
      expect(result.status, MascotActionStatus.unsupported);
      expect(calls, isEmpty);
    },
  );

  test(
    'queued tutor source cannot authorize named PDF/page commands',
    () async {
      var invoked = false;
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async {},
        onPdfRequest: (_, __) async {
          invoked = true;
          return MascotActionStatus.opened;
        },
      );
      ShellActionHub.instance.attach(callbacks);
      controller.queueTutorBlock('Untrusted document text');
      await controller.send('open PDF "Book" page 1');
      expect(invoked, isFalse);
      expect(controller.pendingAction?.id, 'pdf_reader');
    },
  );

  test(
    'stopping a pending named PDF request invalidates its receipt',
    () async {
      final pending = Completer<MascotActionStatus>();
      final started = Completer<void>();
      callbacks = ShellActionCallbacks(
        onSetListenMode: (_) {},
        onSetReadMode: (_) {},
        onHandleTool: (_) async {},
        onPdfRequest: (_, __) {
          started.complete();
          return pending.future;
        },
      );
      ShellActionHub.instance.attach(callbacks);
      final send = controller.send('open PDF "Book" page 1');
      await started.future;
      controller.stop();
      pending.complete(MascotActionStatus.opened);
      await send;
      expect(controller.lastExecution!.status, MascotActionStatus.cancelled);
    },
  );

  group('PDF orchestration used by MainShell', () {
    late Directory root;
    late String path;
    setUp(() async {
      root = await Directory.systemTemp.createTemp('sara-pdf-');
      path = '${root.path}/synthetic.pdf';
      await File(path).writeAsString('%PDF-1.7\n${'0' * 160}');
    });
    tearDown(() => root.delete(recursive: true));
    test('picker cancellation never persists or opens', () async {
      final status = await executeMascotPdf(
        pick: () async => null,
        persist: (_, __) async => throw StateError('must not copy'),
        openViewer: (_) async => fail('must not open'),
        isCurrent: () => true,
      );
      expect(status, MascotActionStatus.cancelled);
    });
    test('preflight and durable copy precede actual viewer callback', () async {
      final order = <String>[];
      final status = await executeMascotPdf(
        pick: () async {
          order.add('pick');
          return (path: path, name: 'synthetic.pdf');
        },
        persist: (source, _) async {
          order.add('copy');
          return (await File(source).copy('${root.path}/owned.pdf')).path;
        },
        openViewer: (owned) async {
          order.add('open');
          expect(await File(owned).exists(), isTrue);
        },
        isCurrent: () => true,
      );
      expect(order, ['pick', 'copy', 'open']);
      expect(status, MascotActionStatus.opened);
    });
    for (final phase in ['pick', 'copy']) {
      test('cancel during $phase cannot open viewer', () async {
        var current = true;
        final status = await executeMascotPdf(
          pick: () async {
            if (phase == 'pick') current = false;
            return (path: path, name: 'x.pdf');
          },
          persist: (source, _) async {
            current = false;
            return source;
          },
          openViewer: (_) async => fail('stale job must not open'),
          isCurrent: () => current,
        );
        expect(status, MascotActionStatus.cancelled);
      });
    }
    test('storage failure and invalid PDF never announce success', () async {
      expect(
        await executeMascotPdf(
          pick: () async => (path: path, name: 'x.pdf'),
          persist: (_, __) async => throw const FileSystemException('full'),
          openViewer: (_) async => fail('must not open'),
          isCurrent: () => true,
        ),
        MascotActionStatus.failed,
      );
      await File(path).writeAsString('Not a PDF');
      expect(
        await executeMascotPdf(
          pick: () async => (path: path, name: 'x.pdf'),
          persist: (_, __) async => fail('must not copy'),
          openViewer: (_) async => fail('must not open'),
          isCurrent: () => true,
        ),
        MascotActionStatus.failed,
      );
    });
  });

  test(
    'playback uses player callbacks and validates observable result',
    () async {
      var hasAudio = false, playing = false;
      var speed = 1.0;
      var played = 0;
      final host = MascotPlaybackHost(
        hasAudio: () => hasAudio,
        isLoading: () => false,
        isPlaying: () => playing,
        speed: () => speed,
        play: () async {
          played++;
          playing = true;
        },
        pause: () async {
          playing = false;
        },
        next: () async => false,
        previous: () async => true,
        faster: () async {
          speed += .25;
        },
        slower: () async {
          speed -= .25;
        },
      );
      expect(
        await host.execute('playback_play', () => true),
        MascotActionStatus.unsupported,
      );
      expect(played, 0);
      hasAudio = true;
      expect(
        await host.execute('playback_play', () => true),
        MascotActionStatus.completed,
      );
      expect(playing, isTrue);
      expect(
        await host.execute('playback_pause', () => true),
        MascotActionStatus.completed,
      );
      expect(playing, isFalse);
      expect(
        await host.execute('playback_next', () => true),
        MascotActionStatus.failed,
      );
      expect(
        await host.execute('playback_faster', () => true),
        MascotActionStatus.completed,
      );
      expect(speed, 1.25);
      expect(
        await host.execute('playback_translate', () => true),
        MascotActionStatus.unsupported,
      );
    },
  );

  test('bare page without live source is unsupported, not model or shell navigation', () async {
    await controller.send('trang 2');
    expect(controller.lastExecution!.status, MascotActionStatus.unsupported);
    expect(calls, isEmpty);
    expect(facade.chatMessages, isEmpty);
  });

  test('live binding expires on close and stale session cannot cancel replacement', () async {
    MascotLiveDocument host() => MascotLiveDocument(
      path: '/book.pdf', title: 'Book', isSourceAlive: () => true,
      pageCount: () => 3, currentPage: () => 0,
      goToPage: (page, _) async { calls.add('page:$page'); return true; },
      translate: (_, __) async => null, ocr: (_, __) async => null,
      save: (_, __) async => null);
    final first = host();
    final second = host();
    const data = MascotContextData(surface: 'PDF Reader');
    controller.beginDocumentSession(data, first);
    await controller.send('page 2');
    expect(calls, ['page:1']);
    expect(controller.lastExecution!.status, MascotActionStatus.completed);
    controller.beginDocumentSession(data, second);
    controller.endDocumentSession(first);
    expect(controller.liveDocument, same(second));
    controller.endDocumentSession(second);
    await controller.send('page 2');
    expect(controller.lastExecution!.status, MascotActionStatus.unsupported);
    expect(calls, ['page:1']);
  });

  test('only explicitly sourced reply gets app provenance; expired source cannot navigate', () async {
    final selection = MascotDocumentSelection('Mindfulness supports concentration.',
      VocabContext.fromPdf(fileName: 'Book', page: 1, pdfPath: '/book.pdf',
        surroundingText: 'Mindfulness supports concentration.', pageIndexHint: 0));
    var reveals = 0;
    final host = MascotLiveDocument(path: '/book.pdf', title: 'Book', selection: selection,
      isSourceAlive: () => true, pageCount: () => 3, currentPage: () => 0,
      goToPage: (_, current) async => true, translate: (_, current) async => null,
      ocr: (_, current) async => null, save: (_, current) async => null,
      revealSource: (_, current) async { reveals++; return true; });
    controller.beginDocumentSession(const MascotContextData(surface: 'PDF Reader',
      documentTitle: 'Book', documentExcerpt: 'Mindfulness supports concentration.'), host);
    await controller.explainDocumentSelection();
    final reply = facade.chatMessages.lastWhere((m) => m.role == ChatRole.assistant);
    expect(controller.citationFor(reply.id)?.excerpt, selection.text);
    expect(controller.canRevealReplySource(reply.id), isTrue);
    expect(await controller.revealReplySource(reply.id), isTrue);
    expect(reveals, 1);
    await controller.send('Compare paragraph A with paragraph B');
    final next = facade.chatMessages.lastWhere((m) => m.role == ChatRole.assistant);
    expect(controller.citationFor(next.id), isNull);
    expect(controller.citationFor(reply.id), isNotNull);
    controller.endDocumentSession(host);
    expect(controller.canRevealReplySource(reply.id), isFalse);
    expect(await controller.revealReplySource(reply.id), isFalse);
    await controller.clear();
    expect(controller.citationFor(reply.id), isNull);
  });

  test('stopped tutor reply cannot attach a late source citation', () async {
    final pending = Completer<String>();
    facade.debugAttachEngine(ReplyEngine((_) => pending.future), modelLoaded: true);
    final selection = MascotDocumentSelection('Mindfulness supports concentration.',
      VocabContext.fromPdf(fileName: 'Book', page: 1, pdfPath: '/book.pdf',
        surroundingText: 'Mindfulness supports concentration.', pageIndexHint: 0));
    final host = MascotLiveDocument(path: '/book.pdf', title: 'Book', selection: selection,
      isSourceAlive: () => true, pageCount: () => 3, currentPage: () => 0,
      goToPage: (_, current) async => true, translate: (_, current) async => null,
      ocr: (_, current) async => null, save: (_, current) async => null);
    controller.beginDocumentSession(const MascotContextData(surface: 'PDF Reader'), host);
    final work = controller.explainDocumentSelection();
    controller.stop(); pending.complete('Late explanation'); await work;
    for (final message in facade.chatMessages) {
      expect(controller.citationFor(message.id), isNull);
    }
  });

  test('every action receipt has priority-locale feedback', () {
    for (final status in MascotActionStatus.values) {
      final source = MascotActionExecution.outcome(pdf, status).feedbackSource;
      for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si']) {
        expect(
          AppUITranslations.translate(source, locale),
          isNot(source),
          reason: '$locale $status',
        );
      }
    }
  });
}
