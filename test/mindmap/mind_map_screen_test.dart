// THƯ-59 — màn Mindmap: menu ⋮ ở chế độ Dàn ý sửa nhãn và xoá nút
// (widget test). Nhãn qua uiText nên bơm với locale vi.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mindmap/mind_map_screen.dart';

Future<void> pumpOutline(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      locale: Locale('vi'),
      // Không khai supportedLocales thì MaterialApp mặc định chỉ hỗ trợ
      // en_US và localeOf rơi về en_US — uiText dịch sang tiếng Anh.
      supportedLocales: [Locale('vi'), Locale('en')],
      // Delegate Global* như app thật (main.dart): thiếu chúng thì
      // không có MaterialLocalizations cho locale vi và AppBar ném.
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: MindMapScreen(title: 'Gốc', body: '- A\n- B'),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Dàn ý'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('đổi nhãn nút qua menu Dàn ý; gốc không có mục xoá', (
    tester,
  ) async {
    await pumpOutline(tester);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Sửa nhãn'), findsOneWidget);
    expect(find.text('Thêm nút con'), findsOneWidget);
    expect(find.text('Xoá nút'), findsNothing, reason: 'gốc không xoá');

    await tester.tap(find.text('Sửa nhãn'));
    // Dialog có TextField: tránh pumpAndSettle (con trỏ nháy).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.enterText(field, 'Gốc mới');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(find.text('Gốc mới'), findsOneWidget);
  });

  testWidgets('xoá nút con qua hộp xác nhận', (tester) async {
    await pumpOutline(tester);

    await tester.tap(find.byIcon(Icons.more_vert).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoá nút'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Xoá nút này và toàn bộ nhánh con?'), findsOneWidget);
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();

    expect(find.text('A'), findsNothing);
    expect(find.text('B'), findsOneWidget);
  });
}
