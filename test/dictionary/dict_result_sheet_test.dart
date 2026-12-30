import 'dart:async';

// DICT-001 §8 — Widget test: DictResultSheet (hiển thị kết quả tra từ).
//
// DICT-CLEAN-001: sheet nay là một "trang từ điển" — nhiều bộ từ điển cho cùng
// một từ được GỘP, nghĩa trùng bị khử, nội dung đã làm sạch HTML.

import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart' show TextInputAction, MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_entry.dart';
import 'package:in4up/features/dictionary/models/dict_info.dart';
import 'package:in4up/features/dictionary/widgets/dictionary_screen.dart';
import 'package:in4up/features/dictionary/widgets/dict_bubble_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/features/dictionary/services/dictionary_service.dart';
import 'package:in4up/features/dictionary/widgets/dict_result_sheet.dart';

DictEntry entry({
  required String word,
  String definition = '<b>xin chào</b>',
  String? pos,
  String dictId = 'test-dict',
}) =>
    DictEntry(
      headword: word,
      definition: definition,
      partOfSpeech: pos,
      dictId: dictId,
    );

Future<void> pumpSheet(
  WidgetTester tester, {
  required String word,
  required List<DictEntry> entries,
}) async {
  await tester.pumpWidget(
    material.MaterialApp(
      home: material.Scaffold(
        body: material.Column(
          children: [
            material.Expanded(
              child: DictResultSheet(word: word, entries: entries),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hiển thị headword + nghĩa đã làm sạch + số kết quả',
      (tester) async {
    await pumpSheet(
      tester,
      word: 'hello',
      entries: [
        entry(word: 'hello', definition: '<b>xin chào</b> — lời chào'),
        entry(word: 'hello', definition: 'chào hỏi'),
      ],
    );

    // Một headword duy nhất (gộp nhiều bộ từ điển), không lặp khối nghĩa.
    expect(find.text('hello'), findsOneWidget);
    // plainDefinition đã strip HTML.
    expect(find.textContaining('xin chào'), findsOneWidget);
    expect(find.textContaining('chào hỏi'), findsOneWidget);
    // Locale mặc định trong test = en → template dịch 'Từ điển: {value0}'
    // thành 'Dictionary: hello' (rule #5: không fallback tiếng Việt).
    expect(find.text('Dictionary: hello'), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);
  });

  testWidgets('nghĩa trùng giữa nhiều từ điển chỉ hiện một lần',
      (tester) async {
    await pumpSheet(
      tester,
      word: 'book',
      entries: [
        entry(word: 'book', definition: 'quyển sách', dictId: 'a'),
        entry(word: 'book', definition: '<div>quyển sách</div>', dictId: 'b'),
        entry(word: 'book', definition: 'đặt vé', dictId: 'b'),
      ],
    );

    expect(find.text('quyển sách'), findsOneWidget);
    expect(find.text('đặt vé'), findsOneWidget);
  });

  // DICT-VIEW-003: chip hiện TÊN loại từ đã dịch, không in mã `noun`.
  testWidgets('part of speech hiển thị dạng chip khi có', (tester) async {
    await pumpSheet(
      tester,
      word: 'book',
      entries: [entry(word: 'book', definition: 'quyển sách', pos: 'noun')],
    );
    // Locale mặc định trong test = en → 'Danh từ' → 'Noun'.
    expect(find.text('Noun'), findsOneWidget);
    expect(find.text('noun'), findsNothing);
  });

  // DICT-VIEW-003: `partOfSpeech` của nhiều bộ MDX là viết tắt `n.`/`(adj)`.
  testWidgets('part of speech viết tắt cũng ra tên loại từ', (tester) async {
    await pumpSheet(
      tester,
      word: 'quick',
      entries: [entry(word: 'quick', definition: 'nhanh', pos: 'adj.')],
    );
    expect(find.text('Adjective'), findsOneWidget);
    expect(find.text('adj.'), findsNothing);
  });

  testWidgets('không có kết quả → empty state với từ đã tra', (tester) async {
    await pumpSheet(tester, word: 'zzzz', entries: const []);
    // Locale en: 'Không tìm thấy "{value0}"' → '"zzzz" not found'.
    expect(find.text('"zzzz" not found'), findsOneWidget);
    expect(find.text('0 results'), findsOneWidget);
  });
  testWidgets('DB failure is not presented as a missing word', (tester) async {
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(
      body: material.Column(children: [material.Expanded(child: DictResultSheet(
        word: 'hello', entries: [], report: DictLookupReport(entries: [],
          failedSources: ['broken dictionary']))) ]),
    )));
    expect(find.text('broken dictionary'), findsOneWidget);
    expect(find.text('"hello" not found'), findsNothing);
  });

  testWidgets('late lookup cannot overwrite the newer word', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final first = Completer<DictLookupReport>();
    final second = Completer<DictLookupReport>();
    final dict = DictInfo(id: 'd', name: 'test', entryCount: 2, dbPath: '',
      importedAt: DateTime(2026));
    await tester.pumpWidget(material.MaterialApp(home: DictionaryScreen(
      initialQuery: 'first',
      loadDictionariesForTest: () async => [dict],
      lookupForTest: (word, dictId, limit) => word == 'first' ? first.future : second.future,
    )));
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(material.TextField), 'second');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    second.complete(DictLookupReport(entries: [entry(word: 'second', definition: 'new meaning')]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('new meaning'), findsOneWidget);
    first.complete(DictLookupReport(entries: [entry(word: 'first', definition: 'old meaning')]));
    await tester.pump();
    expect(find.textContaining('new meaning'), findsOneWidget);
    expect(find.text('first'), findsNothing);
    expect(find.textContaining('old meaning'), findsNothing);
  });

  testWidgets('load more requests a bounded larger page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final limits = <int>[];
    final dict = DictInfo(id: 'd', name: 'test', entryCount: 12, dbPath: '',
      importedAt: DateTime(2026));
    await tester.pumpWidget(material.MaterialApp(home: DictionaryScreen(
      initialQuery: 'hello', loadDictionariesForTest: () async => [dict],
      lookupForTest: (word, _, limit) async {
        limits.add(limit);
        return DictLookupReport(entries: [entry(word: word, definition: 'meaning')],
          truncatedSources: limit == 10 ? ['test'] : []);
      },
    )));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(limits, [10]);
    await tester.tap(find.text('Load more results'));
    await tester.pump();
    await tester.pump();
    expect(limits, [10, 20]);
    expect(find.text('Load more results'), findsNothing);
  });

  testWidgets('bubble controls require permission and never auto-start', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    var permission = false;
    var running = false;
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'status': return {'permission': permission, 'running': running};
        case 'permission': permission = true; return true;
        case 'start': running = true; return true;
        case 'stop': running = false; return true;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(body: DictBubbleSettings())));
    await tester.pump();
    expect(find.text('Open permission settings'), findsOneWidget);
    expect(calls, isNot(contains('start')));
    await tester.tap(find.text('Open permission settings'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(material.AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(material.AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Turn on bubble'), findsOneWidget);
    await tester.tap(find.text('Turn on bubble'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(running, isTrue);
    expect(find.text('Turn off bubble'), findsOneWidget);
    await tester.tap(find.text('Turn off bubble'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(running, isFalse);
    expect(find.text('Turn on bubble'), findsOneWidget);
  });

  // THƯ-50 follow-up (phản hồi Hub): các ca quyền/tắt-bật ở tầng widget thật
  // qua MethodChannel giả — chạy trong CI cùng file này. Việc kéo/thả, xoay,
  // inset của overlay native chỉ kiểm được trên máy Android thật (xem PR).
  testWidgets('bubble settings: denied permission surfaces error, never starts', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'status': return {'permission': false, 'running': false};
        case 'permission': return false;
        case 'start':
        case 'stop': return true;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(body: DictBubbleSettings())));
    await tester.pump();
    await tester.tap(find.text('Open permission settings'));
    await tester.pump();
    expect(find.text('Could not control the bubble. Check the permission and try again.'), findsOneWidget);
    expect(calls, contains('permission'));
    expect(calls, isNot(contains('start')));
    expect(find.text('The bubble is off.'), findsOneWidget);
  });

  testWidgets('bubble settings: revoked permission while running turns off, no auto-restart', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    var permission = true;
    var running = true;
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'status': return {'permission': permission, 'running': running};
        case 'start': running = true; return true;
        case 'stop': running = false; return true;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(body: DictBubbleSettings())));
    await tester.pump();
    expect(find.text('The bubble is on.'), findsOneWidget);
    expect(find.text('Turn off bubble'), findsOneWidget);
    // User revokes the overlay permission in system settings, then returns.
    permission = false;
    running = false;
    tester.binding.handleAppLifecycleStateChanged(material.AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('The bubble is off.'), findsOneWidget);
    expect(find.text('Open permission settings'), findsOneWidget);
    // Off stays off: resuming must never call start on its own.
    expect(find.text('Turn on bubble'), findsNothing);
    expect(calls, isNot(contains('start')));
  });

  testWidgets('bubble settings: rejected start surfaces error and stays off', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'status': return {'permission': true, 'running': false};
        case 'start': return false;
        case 'stop': return true;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(body: DictBubbleSettings())));
    await tester.pump();
    await tester.tap(find.text('Turn on bubble'));
    await tester.pump();
    expect(find.text('Could not control the bubble. Check the permission and try again.'), findsOneWidget);
    expect(find.text('The bubble is off.'), findsOneWidget);
  });

  testWidgets('bubble settings: status failure shows error, controls stay usable', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'status') throw StateError('channel unavailable');
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const material.MaterialApp(home: material.Scaffold(body: DictBubbleSettings())));
    await tester.pump();
    await tester.pump();
    expect(find.text('Could not control the bubble. Check the permission and try again.'), findsOneWidget);
    final button = tester.widget<material.TextButton>(
      find.widgetWithText(material.TextButton, 'Open permission settings'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('bubble settings: large text on a small surface does not overflow', (tester) async {
    const channel = MethodChannel('in4up/dictionary_bubble');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'status') return {'permission': false, 'running': false};
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const material.Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(material.MaterialApp(
      builder: (context, child) => material.MediaQuery(
        data: material.MediaQuery.of(context).copyWith(
          textScaler: const material.TextScaler.linear(2.0),
        ),
        child: child!,
      ),
      home: const material.Scaffold(body: DictBubbleSettings()),
    ));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Open permission settings'), findsOneWidget);
  });

}
