// PLAN-065 Phase 1 — sheet Công cụ tài liệu: hiển thị doc_info, trích
// văn bản trang hiện tại, trạng thái engine vắng và xin mật khẩu.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/doc_engine_tool_runner.dart';
import 'package:in4up/features/great_library/services/doc_engine_write_service.dart';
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
    if (name == 'comment_list') {
      return jsonEncode({
        'count': 1,
        'comments': [
          {
            'id': 'ann-1',
            'page': 1,
            'index': 1,
            'type': 'Text',
            'author': 'Tác giả A',
            'contents': 'Ghi chú mẫu trong file',
            'replies': [
              {'author': 'Người trả lời', 'contents': 'Trả lời mẫu'},
            ],
          },
        ],
      });
    }
    throw StateError('tool không ngờ: $name');
  }

  @override
  void close(int doc) {}

  @override
  void dispose() {}
}

/// Phiên giả cho đường ghi của sheet: giữ trạng thái xoay/số trang/
/// dirty + ngăn xếp undo bằng snapshot, đủ cho luồng xoá → banner →
/// hoàn tác qua SnackBar.
class _FakeWriteSession implements DocWriteSession {
  var rotations = <int>[0, 90];
  var dirty = false;
  final _undoStack = <({List<int> rotations, bool dirty})>[];
  final _redoStack = <({List<int> rotations, bool dirty})>[];

  void _pushUndo() {
    _undoStack.add((rotations: List.of(rotations), dirty: dirty));
    _redoStack.clear();
  }

  @override
  int open(String path, {String? password}) => 5;

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) => null;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) {
    if (name != 'doc_info') throw StateError('tool không ngờ: $name');
    return jsonEncode({
      'document': {
        'name': 'bao-cao.pdf',
        'pages': rotations.length,
        'dirty': dirty,
        'undo': _undoStack.isNotEmpty,
        'redo': _redoStack.isNotEmpty,
      },
      'title': 'Báo cáo',
      'author': 'Tác giả A',
      'pages': [
        for (var i = 0; i < rotations.length; i++)
          {
            'page': i + 1,
            'label': '${i + 1}',
            'width': i == 1 ? 792.0 : 612,
            'height': i == 1 ? 612 : 792,
            'rotation': rotations[i],
          },
      ],
    });
  }

  @override
  String executeWrite(String name, Map<String, Object?> args) {
    final pages = (args['pages'] as List?)?.cast<int>() ?? const <int>[];
    switch (name) {
      case 'page_rotate':
        _pushUndo();
        final degrees = args['degrees'] as int;
        for (final p in pages) {
          rotations[p - 1] = ((rotations[p - 1] + degrees) % 360 + 360) % 360;
        }
        dirty = true;
      case 'page_delete':
        _pushUndo();
        final sorted = [...pages]..sort((a, b) => b.compareTo(a));
        for (final p in sorted) {
          rotations.removeAt(p - 1);
        }
        dirty = true;
      case 'page_insert_blank':
        _pushUndo();
        rotations.insert((args['at'] as int) - 1, 0);
        dirty = true;
      case 'page_insert_file':
        // Giả: file nguồn luôn đóng góp đúng 1 trang tại `at`.
        _pushUndo();
        rotations.insert((args['at'] as int) - 1, 0);
        dirty = true;
      case 'page_move':
        _pushUndo();
        final to = args['to'] as int;
        final moved = [for (final p in pages) rotations[p - 1]];
        final sortedDesc = [...pages]..sort((a, b) => b.compareTo(a));
        for (final p in sortedDesc) {
          rotations.removeAt(p - 1);
        }
        rotations.insertAll((to - 1).clamp(0, rotations.length), moved);
        dirty = true;
      case 'edit_undo':
        if (_undoStack.isNotEmpty) {
          _redoStack.add((rotations: List.of(rotations), dirty: dirty));
          final prev = _undoStack.removeLast();
          rotations = prev.rotations;
          dirty = prev.dirty;
        }
      case 'edit_redo':
        if (_redoStack.isNotEmpty) {
          _undoStack.add((rotations: List.of(rotations), dirty: dirty));
          final next = _redoStack.removeLast();
          rotations = next.rotations;
          dirty = next.dirty;
        }
      case 'comment_add':
      case 'comment_reply':
        _pushUndo();
        dirty = true;
      case 'doc_unprotect':
        _pushUndo();
        dirty = true;
      case 'doc_reduce':
        return '{"written":true,"bytes_before":100,"bytes_after":50}';
      case 'doc_flatten':
        _pushUndo();
        dirty = true;
      case 'doc_watermark':
        _pushUndo();
        dirty = true;
      case 'doc_protect':
        _pushUndo();
        dirty = true;
      case 'doc_combine':
      case 'doc_split':
        // Giả: gộp/tách ghi ra file ngoài; tài liệu đang mở không đổi.
        break;
      case 'doc_save':
        dirty = false;
      default:
        throw StateError('tool ghi không ngờ: $name');
    }
    return '{"ok":true}';
  }


  @override
  RenderedDocPage renderPage(int doc, int page, double scale) {
    return RenderedDocPage(
      width: 2,
      height: 2,
      rgba: Uint8List.fromList(<int>[
        255, 0, 0, 255, 255, 0, 0, 255,
        255, 0, 0, 255, 255, 0, 0, 255,
      ]),
    );
  }

  @override
  void close(int doc, {bool discardChanges = false}) {}

  @override
  void dispose() {}
}

class _FakeDigitalSheetSession extends _FakeWriteSession {
  DigitalIdInfo? info;
  Object? readError;
  int readCount = 0;
  int signCount = 0;
  bool? certificatePasswordMatches;
  bool? signingPasswordMatches;
  Map<String, Object?>? signArgs;
  bool? lastDiscard;

  @override
  DigitalIdInfo? digitalIdInfo(String path, String password) {
    readCount++;
    certificatePasswordMatches = password == 'cert-secret';
    final error = readError;
    if (error != null) throw error;
    return info;
  }

  @override
  String executeWrite(String name, Map<String, Object?> args) {
    if (name == 'sign_document') {
      signCount++;
      signingPasswordMatches = args['password'] == 'cert-secret';
      signArgs = Map<String, Object?>.of(args)..remove('password');
      return jsonEncode({'path': args['out'], 'bytes': 123});
    }
    return super.executeWrite(name, args);
  }

  @override
  void close(int doc, {bool discardChanges = false}) {
    lastDiscard = discardChanges;
    super.close(doc, discardChanges: discardChanges);
  }
}

Future<void> _openSheet(
  WidgetTester tester, {
  required DocEngineToolRunner runner,
  int? currentPage,
  DocEngineWriteService? writeService,
  String? filePath,
  Future<String?> Function()? pickDigitalIdFile,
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
                filePath: filePath ?? '/tmp/x.pdf',
                currentPage: currentPage,
                runner: runner,
                writeService: writeService,
                pickDigitalIdFile: pickDigitalIdFile,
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

Future<void> _scrollTap(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(find.text(label), 100);
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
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

  testWidgets('xoá trang hiện tại (có xác nhận) rồi hoàn tác ở banner', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 2,
    );

    expect(find.text('#2'), findsOneWidget);
    expect(find.text('Thay đổi chưa lưu'), findsNothing);

    await tester.scrollUntilVisible(find.text('Xoá trang'), 100);
    await tester.ensureVisible(find.text('Xoá trang'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Xoá trang'));
    await tester.pumpAndSettle();
    expect(
      find.text('Xoá trang hiện tại? Có thể hoàn tác trước khi lưu.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Thay đổi chưa lưu'), -100);
    await tester.ensureVisible(find.text('Thay đổi chưa lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Thay đổi chưa lưu'), findsOneWidget);
    expect(find.text('#2'), findsNothing, reason: 'trang 2 đã bị xoá');

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('#2'), 100);
    await tester.ensureVisible(find.text('#2'));
    await tester.pumpAndSettle();
    expect(find.text('#2'), findsOneWidget, reason: 'hoàn tác khôi phục');
    expect(find.text('Thay đổi chưa lưu'), findsNothing);
  });

  testWidgets('xoay trang hiện tại: hàng trang nhận thêm góc xoay', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Xoay 90°'), 100);
    await tester.ensureVisible(find.text('Xoay 90°'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Xoay 90°'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('612 × 792 pt · 90°'), -100);
    await tester.ensureVisible(find.text('612 × 792 pt · 90°'));
    await tester.pumpAndSettle();
    expect(find.text('612 × 792 pt · 90°'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Thay đổi chưa lưu'), -100);
    await tester.ensureVisible(find.text('Thay đổi chưa lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Thay đổi chưa lưu'), findsOneWidget);
  });

  testWidgets('chuyển trang lên: thứ tự đổi, rồi chèn trang trống', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 2,
    );

    // Mục chỉnh sửa nằm dưới fold của ListView ⇒ cuộn tới khi thấy nút
    // (chịu được độ dài nội dung thay đổi theo lát cắt).
    await tester.scrollUntilVisible(find.text('Chuyển xuống'), 100);
    await tester.ensureVisible(find.text('Chuyển xuống'));
    await tester.pumpAndSettle();

    // Đang ở trang cuối ⇒ "Chuyển xuống" bị vô hiệu, "Chuyển lên" bấm được.
    final downButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Chuyển xuống'),
    );
    expect(downButton.onPressed, isNull);
    final upButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Chuyển lên'),
    );
    expect(upButton.onPressed, isNotNull);

    await tester.tap(find.text('Chuyển lên'));
    await tester.pumpAndSettle();

    // Hàng trang nằm ở đỉnh danh sách ⇒ cuộn lên trên mới khẳng định được.
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(
      find.text('612 × 792 pt · 90°'),
      findsOneWidget,
      reason: 'trang 90° đã lên vị trí đầu',
    );
    expect(find.text('Thay đổi chưa lưu'), findsOneWidget);

    // Highlight đi theo trang đã chuyển ⇒ chèn trống ngay sau nó (vị trí 2):
    // cuộn tới khi nút hiện — scrollUntilVisible chịu được ListView
    // lười và độ dài nội dung thay đổi theo từng lát cắt.
    await tester.scrollUntilVisible(
      find.text('Chèn trang trống sau trang này'),
      100,
    );
    await tester.ensureVisible(find.text('Chèn trang trống sau trang này'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chèn trang trống sau trang này'));
    await tester.pumpAndSettle();

    // Hàng trang ở đỉnh danh sách ⇒ cuộn lên trên mới thấy trang mới.
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('#3'), findsOneWidget, reason: 'đã chèn trang trống');
  });

  testWidgets('tách tài liệu: hộp thoại → xác nhận → báo kết quả', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    // Nút tách nằm dưới fold của ListView ⇒ cuộn tới khi thấy nút.
    await tester.scrollUntilVisible(find.text('Tách tài liệu…'), 100);
    await tester.ensureVisible(find.text('Tách tài liệu…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tách tài liệu…'));
    await tester.pumpAndSettle();
    expect(find.text('Số trang trong mỗi file'), findsOneWidget);
    expect(
      find.text('Mỗi trang một file, đặt cùng thư mục với file gốc.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Tách'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tách tài liệu'), findsOneWidget);
  });

  testWidgets('đặt mật khẩu mở file: hộp thoại → báo đặt (áp dụng khi lưu)', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    // Nút đặt mật khẩu nằm cuối danh sách ⇒ cuộn tới khi thấy nút.
    await tester.scrollUntilVisible(find.text('Đặt mật khẩu mở file…'), 100);
    await tester.ensureVisible(find.text('Đặt mật khẩu mở file…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Đặt mật khẩu mở file…'));
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu mở file'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 's3cret');
    await tester.tap(find.widgetWithText(FilledButton, 'Đặt mật khẩu'));
    await tester.pumpAndSettle();
    expect(
      find.text('Đã đặt mật khẩu (áp dụng khi lưu)'),
      findsOneWidget,
    );
  });

  testWidgets('thêm watermark: hộp thoại → báo đã thêm', (tester) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    // Nút watermark nằm trong mục chỉnh sửa trang (dưới fold).
    await tester.scrollUntilVisible(find.text('Thêm watermark…'), 100);
    await tester.ensureVisible(find.text('Thêm watermark…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm watermark…'));
    await tester.pumpAndSettle();
    expect(find.text('Nội dung watermark'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'BẢN NHÁP');
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm watermark'));
    await tester.pumpAndSettle();
    expect(find.text('Đã thêm watermark'), findsOneWidget);
  });

  testWidgets('xuất ảnh trang hiện tại: báo kết quả', (tester) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Xuất ảnh trang này'), 100);
    // scrollUntilVisible dừng ngay khi widget được build (có thể còn
    // ngoài viewport) ⇒ đưa tâm nút vào viewport trước khi tap.
    await tester.ensureVisible(find.text('Xuất ảnh trang này'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Xuất ảnh trang này'));
    await tester.pumpAndSettle();
    expect(find.text('Đã xuất ảnh trang hiện tại'), findsOneWidget);
    expect(
      File('/tmp/x-trang1.png').existsSync(),
      isTrue,
      reason: 'PNG đã ghi cùng thư mục với file gốc giả lập',
    );
  });

  testWidgets('đốt ghi chú: hộp xác nhận → báo đã đốt (áp dụng khi lưu)', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Đốt ghi chú vào PDF…'), 100);
    await tester.ensureVisible(find.text('Đốt ghi chú vào PDF…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Đốt ghi chú vào PDF…'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Ghi chú sẽ bị đốt cứng vào nội dung trang và không sửa được nữa. Có thể hoàn tác trước khi lưu.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Đốt ghi chú'));
    await tester.pumpAndSettle();
    expect(find.text('Đã đốt ghi chú (áp dụng khi lưu)'), findsOneWidget);
  });

  testWidgets('tạo bản nén: hộp xác nhận → báo đã tạo', (tester) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Tạo bản nén…'), 100);
    await tester.ensureVisible(find.text('Tạo bản nén…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tạo bản nén…'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Bản nén được tạo cùng thư mục với file gốc. Tài liệu đang mở không thay đổi.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Tạo bản nén'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tạo bản nén'), findsOneWidget);
  });

  testWidgets('bỏ mật khẩu: hộp xác nhận → báo đã gỡ (áp dụng khi lưu)', (
    tester,
  ) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Bỏ mật khẩu…'), 100);
    await tester.ensureVisible(find.text('Bỏ mật khẩu…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bỏ mật khẩu…'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Mật khẩu bảo vệ sẽ được gỡ khi bấm Lưu. File lưu sau đó mở không cần mật khẩu.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Bỏ mật khẩu'));
    await tester.pumpAndSettle();
    expect(find.text('Đã gỡ mật khẩu (áp dụng khi lưu)'), findsOneWidget);
  });

  testWidgets('ghi chú trong file: hiện danh sách, trả lời được', (tester) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    expect(find.text('Ghi chú trong file'), findsOneWidget);
    expect(find.text('Trang 1 · Tác giả A'), findsOneWidget);
    expect(find.text('Ghi chú mẫu trong file'), findsOneWidget);
    expect(find.text('Người trả lời: Trả lời mẫu'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.reply_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Nội dung trả lời'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Cảm ơn bạn');
    await tester.tap(find.widgetWithText(FilledButton, 'Trả lời'));
    await tester.pumpAndSettle();
    expect(
      find.text('Thay đổi chưa lưu'),
      findsOneWidget,
      reason: 'trả lời ghi chú làm bẩn phiên (banner hiện)',
    );
    expect(find.text('Đã gửi trả lời'), findsOneWidget);
  });

  testWidgets('thêm ghi chú: hộp thoại → báo đã thêm', (tester) async {
    final writeFake = _FakeWriteSession();
    final runner = DocEngineToolRunner(opener: () async => _FakeSession());
    final writeService = DocEngineWriteService(
      opener: () async => writeFake,
    );
    await _openSheet(
      tester,
      runner: runner,
      writeService: writeService,
      currentPage: 1,
    );

    await tester.scrollUntilVisible(find.text('Thêm ghi chú…'), 100);
    await tester.ensureVisible(find.text('Thêm ghi chú…'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm ghi chú…'));
    await tester.pumpAndSettle();
    expect(find.text('Nội dung ghi chú'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Chú thích mới');
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm ghi chú'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Thay đổi chưa lưu'), -100);
    await tester.ensureVisible(find.text('Thay đổi chưa lưu'));
    await tester.pumpAndSettle();
    expect(
      find.text('Thay đổi chưa lưu'),
      findsOneWidget,
      reason: 'thêm ghi chú làm bẩn phiên (banner hiện)',
    );
    expect(find.text('Đã thêm ghi chú'), findsOneWidget);
  });

  testWidgets('S4a đọc certificate rồi ký bản sao qua đủ xác nhận', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('in4up_s4a_widget_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final source = File('${dir.path}/source.pdf')
      ..writeAsBytesSync(<int>[1, 2, 3, 4]);
    final digitalId = File('${dir.path}/me.p12')..writeAsBytesSync(<int>[5]);
    final original = source.readAsBytesSync();
    final fake = _FakeDigitalSheetSession()
      ..info = const DigitalIdInfo(
        name: 'Test Signer',
        issuer: 'Test CA',
        validFrom: 0,
        validTo: 2000000000,
        selfSigned: true,
        sha256: 'AA:BB',
      );
    final service = DocEngineWriteService(opener: () async => fake);
    await _openSheet(
      tester,
      runner: DocEngineToolRunner(opener: () async => _FakeSession()),
      writeService: service,
      filePath: source.path,
      pickDigitalIdFile: () async => digitalId.path,
    );

    await _scrollTap(tester, 'Ký bản sao…');
    expect(find.text('Mật khẩu chứng chỉ'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cert-secret');
    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
    await tester.pumpAndSettle();

    expect(find.text('Thông tin chứng chỉ'), findsOneWidget);
    expect(find.textContaining('Test Signer'), findsOneWidget);
    expect(find.textContaining('Test CA'), findsOneWidget);
    expect(find.textContaining('2033'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Ký bản sao…'));
    await tester.pumpAndSettle();
    expect(find.text('Cảnh báo chữ ký số'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Tiếp tục'));
    await tester.pumpAndSettle();

    expect(find.text('Đã ký bản sao: source-da-ky.pdf'), findsOneWidget);
    expect(fake.readCount, 1);
    expect(fake.signCount, 1);
    expect(fake.certificatePasswordMatches, isTrue);
    expect(fake.signingPasswordMatches, isTrue);
    expect(fake.signArgs?['doc'], 5);
    expect(fake.signArgs?['id'], digitalId.absolute.path);
    expect(fake.signArgs?['out'], '${dir.path}/source-da-ky.pdf');
    expect(fake.lastDiscard, isTrue);
    expect(source.readAsBytesSync(), orderedEquals(original));
  });

  testWidgets('S4a huỷ sau khi xem certificate không gọi ký', (tester) async {
    final dir = Directory.systemTemp.createTempSync('in4up_s4a_cancel_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final source = File('${dir.path}/source.pdf')..writeAsBytesSync(<int>[1]);
    final digitalId = File('${dir.path}/me.p12')..writeAsBytesSync(<int>[2]);
    final fake = _FakeDigitalSheetSession()
      ..info = const DigitalIdInfo(
        name: 'Test Signer',
        issuer: 'Test CA',
        validFrom: 0,
        validTo: 2000000000,
        selfSigned: true,
        sha256: 'AA:BB',
      );
    await _openSheet(
      tester,
      runner: DocEngineToolRunner(opener: () async => _FakeSession()),
      writeService: DocEngineWriteService(opener: () async => fake),
      filePath: source.path,
      pickDigitalIdFile: () async => digitalId.path,
    );

    await _scrollTap(tester, 'Ký bản sao…');
    await tester.enterText(find.byType(TextField), 'cert-secret');
    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Thông tin chứng chỉ'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Huỷ'));
    await tester.pumpAndSettle();

    expect(fake.readCount, 1);
    expect(fake.signCount, 0);
    expect(find.text('Thông tin chứng chỉ'), findsNothing);
  });

  testWidgets('S4a hỏi ghi đè và huỷ giữ nguyên file đích', (tester) async {
    final dir = Directory.systemTemp.createTempSync('in4up_s4a_overwrite_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final source = File('${dir.path}/source.pdf')..writeAsBytesSync(<int>[1]);
    final digitalId = File('${dir.path}/me.p12')..writeAsBytesSync(<int>[2]);
    final out = File('${dir.path}/source-da-ky.pdf')
      ..writeAsBytesSync(<int>[9, 9]);
    final fake = _FakeDigitalSheetSession()
      ..info = const DigitalIdInfo(
        name: 'Test Signer',
        issuer: 'Test CA',
        validFrom: 0,
        validTo: 2000000000,
        selfSigned: true,
        sha256: 'AA:BB',
      );
    await _openSheet(
      tester,
      runner: DocEngineToolRunner(opener: () async => _FakeSession()),
      writeService: DocEngineWriteService(opener: () async => fake),
      filePath: source.path,
      pickDigitalIdFile: () async => digitalId.path,
    );

    await _scrollTap(tester, 'Ký bản sao…');
    await tester.enterText(find.byType(TextField), 'cert-secret');
    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ký bản sao…'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tiếp tục'));
    await tester.pumpAndSettle();

    expect(
      find.text('File đích đã tồn tại. Ghi đè bản sao này?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Huỷ'));
    await tester.pumpAndSettle();
    expect(fake.signCount, 0);
    expect(out.readAsBytesSync(), orderedEquals(<int>[9, 9]));
  });
}
