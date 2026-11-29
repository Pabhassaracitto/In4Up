import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/services/dictionary_service.dart';
import 'package:in4up/features/dictionary/widgets/dictionary_screen.dart';
import 'package:in4up/features/dictionary/widgets/dictionary_selection_action.dart';
import 'package:in4up/features/translation/engines/translation_engine.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/screens/read_mode/sheets/read_selection_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TranslationFake implements TranslationService {
  final requests = <String>[];

  @override
  Future<TranslationResult> translateText(String text, {
    String? sourceLang,
    String? targetLang,
    bool skipCache = false,
    bool recordActivity = true,
  }) async {
    requests.add(text);
    return TranslationResult.success(original: text, translated: 'conversation', engine: 'fake');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DictionaryService.resetForTest();
  });
  tearDown(DictionaryService.resetForTest);

  test('explicit selections remain intact, bounded in Unicode runes', () {
    expect(dictionarySelectionQuery('  hội thoại  '), 'hội thoại');
    expect(dictionarySelectionQuery('ngôn ngữ lập trình'), 'ngôn ngữ lập trình');
    expect(dictionarySelectionQuery('a  b\nc'), 'a  b\nc');
    expect(dictionarySelectionQuery('🙂' * 256), '🙂' * 256);
    expect(dictionarySelectionQuery('🙂' * 257), isNull);
    expect(dictionarySelectionQuery('   '), isNull);
  });

  testWidgets('opens the exact Vietnamese phrase without cutting it', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () => openDictionarySelection(context, '  hội thoại  ', source: 'pdf'),
        child: const Text('look up'),
      ),
    ))));
    await tester.tap(find.text('look up'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final screen = tester.widget<DictionaryScreen>(find.byType(DictionaryScreen));
    expect(screen.initialQuery, 'hội thoại');
    expect(screen.source, 'pdf');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('translation keeps running and offers explicit dictionary alternative', (tester) async {
    final fake = _TranslationFake();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ReadSelectionTranslateSheet(
      text: 'hội thoại', targetCode: 'EN', service: fake, showDictionaryAction: true,
    ))));
    await tester.pump();
    await tester.pump();
    expect(fake.requests, ['hội thoại']);
    expect(find.text('conversation'), findsOneWidget);
    expect(find.text('Look up in the dictionary'), findsOneWidget);
    await tester.tap(find.text('Look up in the dictionary'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final screen = tester.widget<DictionaryScreen>(find.byType(DictionaryScreen));
    expect(screen.initialQuery, 'hội thoại');
    expect(screen.source, 'process_text');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('all selection surfaces are wired without changing smart split', () {
    final pdf = File('lib/features/pdf_reader/pdf_reader_screen.dart').readAsStringSync();
    final web = File('lib/features/web_reader/web_reader_screen.dart').readAsStringSync();
    final router = File('lib/features/dictionary/services/process_text_router.dart').readAsStringSync();
    expect(pdf, contains("controller.selectedText ?? '', source: 'pdf'"));
    expect(web, contains("context, _selectionText, source: 'web'"));
    expect(web, contains('onTap: _translateSelection'));
    expect(router, contains('showDictionaryAction: true'));
  });
}
