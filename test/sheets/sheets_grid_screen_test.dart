// test/sheets/sheets_grid_screen_test.dart
//
// PLAN-065 Phase 2 lát S4 — widget test màn lưới CHỈ-ĐỌC với fake nguồn
// (không cần pack engine, không đụng đĩa).
//
// INV-5 của PLAN-065: màn dùng uiText nên bơm locale `vi` + delegate `Global*`;
// mọi kỳ vọng dưới fold đi qua `scrollUntilVisible`/`ensureVisible` hoặc qua
// chính phép nhảy của màn hình — KHÔNG có drag theo số pixel cố định ở đâu cả.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/sheets/services/xlsx_document.dart';
import 'package:in4up/features/sheets/sheets_grid_screen.dart';

/// Dựng [XlsxSheet] thuần từ bảng chữ, không cần zip/engine.
XlsxSheet _sheet(
  String name,
  List<List<String>> rows, {
  Map<String, String> formulas = const <String, String>{},
}) {
  final cols = rows.fold<int>(0, (a, r) => r.length > a ? r.length : a);
  final cells = <int, Map<int, XlsxCell>>{};
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final text = rows[r][c];
      final formula = formulas['$r:$c'];
      if (text.isEmpty && formula == null) continue;
      cells.putIfAbsent(r, () => <int, XlsxCell>{})[c] = XlsxCell(
        row: r,
        col: c,
        text: text,
        formula: formula,
      );
    }
  }
  return XlsxSheet(name: name, rows: rows.length, cols: cols, cells: cells);
}

XlsxDocument _doc(List<XlsxSheet> sheets) =>
    XlsxDocument(name: 'bangcong tac.xlsx', sheets: sheets);

XlsxSheet _numbers4x3() => _sheet(
      'Numbers',
      <List<String>>[
        <String>['Mon hoc', 'So cau', 'Ty le'],
        <String>['Markov', '40', '0.4'],
        <String>['Cabin', '60', '0.6'],
        <String>['IN4UPMARKER', '100', '1'],
      ],
      formulas: <String, String>{
        '3:1': 'SUM(B2:B3)',
        '3:2': 'SUM(C2:C3)',
      },
    );

/// Lưới rộng buộc phải cuộn: 60 hàng × 12 cột; hai ô mang marker ITEM ở
/// (0,0) và (25,7) để thử duyệt kết quả; ô cuối (59,11) chỉ tới được khi cuộn
/// cả hai trục.
XlsxSheet _wideSheet() => _sheet(
      'Numbers',
      <List<String>>[
        for (var r = 0; r < 60; r++)
          <String>[
            for (var c = 0; c < 12; c++)
              (r == 0 && c == 0) || (r == 25 && c == 7)
                  ? 'ITEM'
                  : (r == 59 && c == 11 ? 'DONE-60' : 'r$r c$c'),
          ],
      ],
    );

Future<void> _pump(
  WidgetTester tester,
  XlsxDocument? doc, {
  Locale locale = const Locale('vi'),
  ValueChanged<String>? onExtractTable,
  void Function(String sheetName, String address)? onCellSelected,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: SheetsGridScreen(
        xlsxPath: '/tmp/bangcong tac.xlsx',
        opener: (path) async => doc,
        onExtractTable: onExtractTable,
        onCellSelected: onCellSelected,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _verticalGrid() => find.descendant(
      of: find.byKey(const ValueKey('xlsx-grid-vertical')),
      matching: find.byType(Scrollable),
    );

Finder _horizontalGrid() => find.descendant(
      of: find.byKey(const ValueKey('xlsx-grid-horizontal')),
      matching: find.byType(Scrollable),
    );

/// ScrollPosition thật của lưới dọc — cuộn qua nó, không đoán pixel.
ScrollPosition _verticalPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(_verticalGrid().first).position;

double _offsetOf(WidgetTester tester, Finder finder) {
  final scrollable = tester.widget<Scrollable>(finder.first);
  return scrollable.controller!.position.pixels;
}

Finder _tip(String tooltip) => find.byTooltip(tooltip);

/// flutter 3.44: `find.byTooltip` khớp `RawTooltip` nội bộ chứ không phải
/// `IconButton` ⇒ muốn đọc `onPressed` thì phải tìm tổ tiên IconButton.
Finder _tipButton(String tooltip) => find.ancestor(
      of: find.byTooltip(tooltip),
      matching: find.byType(IconButton),
    );

/// Cho SnackBar tự tàn (hết timer 4s) để test không chết vì Timer pending.
Future<void> _dismissSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

/// Bắt mọi Clipboard.setData trong test (channel giả để đọc lại nội dung).
List<String> _captureClipboard() {
  final copied = <String>[];
  SystemChannels.platform.setMockMethodCallHandler((call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(() => SystemChannels.platform.setMockMethodCallHandler(null));
  return copied;
}

void main() {
  testWidgets('lưới hiện header/ô; chọn ô hiện địa chỉ; không có đường sửa',
      (tester) async {
    final selected = <String>[];
    await _pump(
      tester,
      _doc(<XlsxSheet>[_numbers4x3()]),
      onCellSelected: (sheet, address) => selected.add('$sheet|$address'),
    );

    expect(find.text('bangcong tac.xlsx'), findsOneWidget);
    expect(find.text('Chỉ đọc'), findsOneWidget, reason: 'banner chỉ-đọc');
    expect(find.text('C'), findsOneWidget, reason: 'nhãn cột C');
    expect(find.text('4'), findsOneWidget, reason: 'nhãn hàng 4');
    expect(find.text('Mon hoc'), findsOneWidget);
    expect(find.text('Chưa chọn ô nào'), findsOneWidget);
    // Trường nhập duy nhất của màn là ô tìm kiếm ⇒ không có đường sửa ô.
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.text('100').first);
    await tester.pumpAndSettle();

    expect(find.text('Numbers!B4'), findsOneWidget, reason: 'địa chỉ ô đã chọn');
    expect(find.text('Công thức'), findsOneWidget);
    expect(find.text('=SUM(B2:B3)'), findsOneWidget);
    expect(selected, <String>['Numbers|Numbers!B4']);
    expect(find.byType(TextField), findsOneWidget,
        reason: 'chọn ô không mở thêm trường nhập');
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('tìm kiếm nhảy tới ô khớp: cuộn dọc + ngang, đúng địa chỉ',
      (tester) async {
    await _pump(tester, _doc(<XlsxSheet>[_wideSheet()]));

    expect(find.text('ITEM'), findsOneWidget, reason: 'ITEM đầu thấy sẵn');
    expect(find.text('DONE-60'), findsNothing,
        reason: 'ô góc dưới-phải chưa được build');
    expect(_offsetOf(tester, _verticalGrid()), 0);
    expect(_offsetOf(tester, _horizontalGrid()), 0);

    await tester.enterText(
      find.byKey(const ValueKey('xlsx-search-field')),
      'DONE-60',
    );
    await tester.pumpAndSettle();

    expect(find.text('Kết quả 1 / 1'), findsOneWidget);
    expect(find.text('Numbers!L60'), findsOneWidget);
    expect(_offsetOf(tester, _verticalGrid()), greaterThan(0));
    expect(_offsetOf(tester, _horizontalGrid()), greaterThan(0));
    // Ô khớp phải thật sự vào viewport (chỉ được build khi cuộn tới).
    final cell = find.text('DONE-60').first;
    final gridRect = tester.getRect(find.byKey(const ValueKey('xlsx-grid-horizontal')));
    final cellRect = tester.getRect(cell);
    expect(cellRect.right, lessThanOrEqualTo(gridRect.right + 0.5));
    expect(cellRect.bottom, lessThanOrEqualTo(gridRect.bottom + 0.5));
  });

  testWidgets('duyệt kết quả trước/tiếp theo đổi ô và nhảy theo',
      (tester) async {
    await _pump(tester, _doc(<XlsxSheet>[_wideSheet()]));

    await tester.enterText(
      find.byKey(const ValueKey('xlsx-search-field')),
      'ITEM',
    );
    await tester.pumpAndSettle();

    expect(find.text('Kết quả 1 / 2'), findsOneWidget);
    expect(find.text('Numbers!A1'), findsOneWidget);
    // Ô đầu nằm ở góc A1 ⇒ lưới gần như chưa cuộn (nhảy chừa nửa ô ngữ cảnh).
    expect(_offsetOf(tester, _verticalGrid()), lessThan(kSheetGridRowExtent * 2));
    expect(
        _offsetOf(tester, _horizontalGrid()), lessThan(kSheetGridColumnExtent * 2));

    await tester.tap(_tip('Kết quả tiếp theo'));
    await tester.pumpAndSettle();
    expect(find.text('Kết quả 2 / 2'), findsOneWidget);
    expect(find.text('Numbers!H26'), findsOneWidget);
    expect(_offsetOf(tester, _verticalGrid()), greaterThan(0));
    expect(_offsetOf(tester, _horizontalGrid()), greaterThan(0));

    await tester.tap(_tip('Kết quả trước'));
    await tester.pumpAndSettle();
    expect(find.text('Kết quả 1 / 2'), findsOneWidget);
    expect(find.text('Numbers!A1'), findsOneWidget);
    // Về gần góc A1 (phép nhảy chừa một nửa ô làm ngữ cảnh, không về 0 tuyệt đối).
    expect(_offsetOf(tester, _verticalGrid()), lessThan(kSheetGridRowExtent * 2));
    expect(
        _offsetOf(tester, _horizontalGrid()), lessThan(kSheetGridColumnExtent * 2));
  });

  testWidgets('tìm không thấy: báo rõ, nút duyệt tắt', (tester) async {
    await _pump(tester, _doc(<XlsxSheet>[_wideSheet()]));

    await tester.enterText(
      find.byKey(const ValueKey('xlsx-search-field')),
      'khong ton tai',
    );
    await tester.pumpAndSettle();

    expect(find.text('Không có kết quả'), findsOneWidget);
    expect(tester.widget<IconButton>(_tipButton('Kết quả tiếp theo')).onPressed,
        isNull);
    expect(tester.widget<IconButton>(_tipButton('Kết quả trước')).onPressed,
        isNull);
    expect(find.text('Chưa chọn ô nào'), findsOneWidget);
  });

  testWidgets('trích bảng: callback + clipboard đúng khuôn TAB',
      (tester) async {
    final captured = <String>[];
    final clipboard = _captureClipboard();

    await _pump(
      tester,
      _doc(<XlsxSheet>[
        _sheet('Numbers', <List<String>>[
          <String>['A', 'B'],
          <String>['1', '2'],
          <String>['x', 'y'],
        ]),
      ]),
      onExtractTable: captured.add,
    );

    await tester.tap(_tip('Trích bảng thành văn bản'));
    await tester.pumpAndSettle();
    await tester.pump(); // cho method channel của Clipboard kịp trả về

    const expected = 'A\tB\n1\t2\nx\ty';
    expect(captured, <String>[expected], reason: 'callback nhận đúng khuôn');
    expect(clipboard, <String>[expected], reason: 'chép vào clipboard');
    expect(find.text('Đã chép bảng tính vào clipboard.'), findsOneWidget);
    expect(find.text('3 × 2'), findsOneWidget, reason: 'kích thước bảng, trung lập locale');
    expect(find.byType(TextField), findsOneWidget,
        reason: 'trích bảng không mở trình sửa');
    await _dismissSnackBar(tester);
  });

  testWidgets('chép ô đang chọn; đổi sheet qua menu, địa chỉ theo sheet mới',
      (tester) async {
    final clipboard = _captureClipboard();

    await _pump(
      tester,
      _doc(<XlsxSheet>[
        _numbers4x3(),
        _sheet('Notes', <List<String>>[
          <String>['Ghi chu', 'Do dai'],
          <String>['IN4UP o A2', '10'],
        ]),
      ]),
    );

    await tester.tap(find.text('40').first);
    await tester.pumpAndSettle();
    expect(find.text('Numbers!B2'), findsOneWidget);

    await tester.tap(_tip('Chép ô đang chọn'));
    await tester.pumpAndSettle();
    await tester.pump();
    expect(clipboard, <String>['40']);
    expect(find.text('Đã chép nội dung ô.'), findsOneWidget);
    await _dismissSnackBar(tester);

    await tester.tap(_tip('Chọn bảng tính'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notes').last);
    await tester.pumpAndSettle();

    expect(find.text('IN4UP o A2'), findsOneWidget);
    expect(find.text('Chưa chọn ô nào'), findsOneWidget,
        reason: 'đổi sheet reset lựa chọn');

    await tester.tap(find.text('IN4UP o A2'));
    await tester.pumpAndSettle();
    expect(find.text('Notes!A2'), findsOneWidget);
  });

  testWidgets('dưới fold: cuộn ScrollPosition + ensureVisible (INV-5)',
      (tester) async {
    await _pump(tester, _doc(<XlsxSheet>[_wideSheet()]));

    // Hàng 40 chưa được dựng ⇒ lưới dựng lười (lazy), chỉ ô trong viewport.
    expect(find.text('r40 c0'), findsNothing);
    final position = _verticalPosition(tester);
    expect(position.maxScrollExtent,
        greaterThan(kSheetGridRowExtent * 40),
        reason: 'lưới phải cuộn được tới hàng 40');
    // Cuộn qua chính ScrollPosition của Scrollable — không đoán số pixel.
    position.jumpTo(kSheetGridRowExtent * 38);
    await tester.pump();
    expect(find.text('r40 c0'), findsOneWidget,
        reason: 'ô dưới fold chỉ tồn tại sau khi cuộn thật');

    // Cột L đã được build nhưng nằm ngoài viewport ngang ⇒ ensureVisible.
    final gridRect =
        tester.getRect(find.byKey(const ValueKey('xlsx-grid-horizontal')));
    expect(tester.getRect(find.text('r40 c11')).right,
        greaterThan(gridRect.right));
    await tester.ensureVisible(find.text('r40 c11'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('r40 c11')).right,
        lessThanOrEqualTo(gridRect.right + 0.5));
  });

  testWidgets('file không đọc được: trạng thái rõ ràng', (tester) async {
    await _pump(tester, null);
    expect(find.text('Không đọc được file bảng tính này.'), findsOneWidget);
    expect(find.text('Đóng'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('bảng trống: nói rõ trống, không vẽ lưới rỗng', (tester) async {
    await _pump(
      tester,
      _doc(<XlsxSheet>[
        const XlsxSheet(name: 'Empty', rows: 0, cols: 0, cells: {}),
      ]),
    );
    expect(find.text('Bảng tính trống.'), findsOneWidget);
    expect(find.byKey(const ValueKey('xlsx-grid-vertical')), findsNothing);
  });

  testWidgets('locale en: chrome tiếng Anh, nội dung bảng không dịch',
      (tester) async {
    await _pump(
      tester,
      _doc(<XlsxSheet>[_numbers4x3()]),
      locale: const Locale('en'),
    );

    expect(find.text('Read-only'), findsOneWidget);
    expect(find.text('Search the grid'), findsOneWidget);
    expect(find.text('No cell selected'), findsOneWidget);
    expect(find.byTooltip('Extract the table as text'), findsOneWidget);
    // Nội dung bảng là dữ liệu người dùng: không bị catalog dịch chạm tới.
    expect(find.text('Mon hoc'), findsOneWidget);
    expect(find.text('IN4UPMARKER'), findsOneWidget);
  });
}
