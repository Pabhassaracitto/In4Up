// PLAN-065 Phase 1 — sheet Công cụ tài liệu: hiển thị doc_info, trích
// văn bản trang hiện tại, trạng thái engine vắng và xin mật khẩu.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up/features/pdf_reader/widgets/doc_tools_sheet.dart';
import 'package:in4up_docs/in4up_docs.dart';

const _infoJson = {
  'document': {'name': 'bao-cao.pdf', 'pages': 2},
  'title': 'Báo cáo',
  'author': 'Tác giả A',
  'pages': [
    {'page': 1, 'label': '1', 'width': 612, 'height': 792, 'rotation': 0},
    {'page': 2, 'width': 792.0, 'height': 612, 'rotation': 90},
  ],
};

class _FakeSession implements DocToolSession {
  bool requirePassword = false;

  @override
  int open(String path, {String? password}) {
    if (requirePassword && password != 'in4up') {
      throw const DocEngineException(
        kind: DocEngineErrorKind.needsPassword,
      );
    }
    return 3;
  }

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    if (name == 'doc_info') return jsonEncode(_infoJson);
    if (name == 'text_extract') {
      final wanted = (args['pages'] as List?)?.cast<int>();
      final pages = [
        {'page': 1, 'text': 'Alpha page one'},
        {'page': 2, 'text': 'Beta page two'},
      ].where((p) => wanted == null || wanted.contains(p['page'])).toList();
      return jsonEncode({'pages': pages});
    }
    throw StateError('tool không ngờ: $name');
  }

  @override
  void close(int doc) {}

  @override
  void dispose() {}
}

Future<void> _openSheet(
  WidgetTester tester, {
  required DocEngineToolRunner runner,
  int? currentPage,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showDocToolsSheet(
                context,
                filePath: '/tmp/x.pdf',
                currentPage: currentPage,
                runner: runner,
              ),
              child: const Text('MỞ'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('MỞ'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hiện thông tin + trích văn bản trang hiện tại', (tester) async {
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    await _openSheet(tester, runner: runner, currentPage: 2);

    expect(find.text('Công cụ tài liệu'), findsOneWidget);
    expect(find.text('Báo cáo'), findsOneWidget);
    expect(find.text('Tác giả A'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('792 × 612 pt · 90°'), findsOneWidget);

    await tester.tap(find.text('Xem văn bản trang hiện tại'));
    await tester.pumpAndSettle();

    final dialogText = tester
        .widget<SelectableText>(find.byType(SelectableText))
        .data!;
    expect(dialogText, contains('--- Trang 2 ---'));
    expect(dialogText, contains('Beta page two'));
    expect(dialogText, isNot(contains('Alpha')));

    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Công cụ tài liệu'), findsOneWidget);
  });

  testWidgets('engine vắng → lời dẫn tới quản lý gói', (tester) async {
    final runner = DocEngineToolRunner(opener: () async => null);
    await _openSheet(tester, runner: runner);

    expect(
      find.text('Document Engine chưa được cài trên máy này.'),
      findsOneWidget,
    );
    expect(find.text('Mở quản lý gói engine'), findsOneWidget);
  });

  testWidgets('mật khẩu: nhập đúng thì tải được thông tin', (tester) async {
    final fake = _FakeSession()..requirePassword = true;
    final runner = DocEngineToolRunner(opener: () async => fake);
    await _openSheet(tester, runner: runner);

    expect(find.text('Tài liệu có mật khẩu'), findsOneWidget);

    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.enterText(field, 'in4up');
    await tester.tap(find.text('Đọc tài liệu'));
    // Tránh pumpAndSettle khi ô mật khẩu còn trên cây (con trỏ nháy).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Báo cáo'), findsOneWidget);
  });
}
