// DICT-HUB-001 — guard: Tools chỉ có một mục Từ điển; hub quản lý/tải là một
// màn, không quay lại ba mục rời rạc. Source-scan vì MainShell quá nặng để
// pump widget trong CI từ điển (sqflite/path_provider treo runner).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Tools có đúng một mục Từ điển, không còn mục quản lý/tải riêng', () {
    final shell = _read('lib/screens/main_shell.dart');
    expect(RegExp(r"'dictionary': tools\.ToolItem").allMatches(shell), hasLength(1));
    expect(shell, isNot(contains("'dict_manager': tools.ToolItem")));
    expect(shell, isNot(contains("'dict_packs': tools.ToolItem")));
    expect(shell, contains("title: context.uiText('Từ điển')"));
    expect(shell, contains('Tra từ · Quản lý · Tải bộ từ điển'));
  });

  test('màn tra từ chỉ còn một nút mở hub Bộ từ điển', () {
    final screen = _read('lib/features/dictionary/widgets/dictionary_screen.dart');
    expect(RegExp(r"tooltip: context\.uiText\('Bộ từ điển'\)").allMatches(screen),
        hasLength(1));
    expect(screen, isNot(contains("tooltip: context.uiText('Tải bộ từ điển')")));
    expect(screen, isNot(contains("tooltip: context.uiText('Quản lý từ điển')")));
    expect(screen, contains('DictManagerScreen(initialTab: tab)'));
  });

  test('hub quản lý có hai tab và tái dùng màn tải ở chế độ nhúng', () {
    final manager = _read('lib/features/dictionary/widgets/dict_manager_screen.dart');
    expect(manager, contains("Tab(text: context.uiText('Đã cài'))"));
    expect(manager, contains("Tab(text: context.uiText('Tải & cài'))"));
    expect(manager, contains('DictPackScreen('));
    expect(manager, contains('embedded: true'));
    final pack = _read('lib/features/dictionary/widgets/dict_pack_screen.dart');
    expect(pack, contains('final bool embedded;'));
    expect(RegExp(r'if \(widget\.embedded\) return content;').allMatches(pack),
        hasLength(1));
  });
}
