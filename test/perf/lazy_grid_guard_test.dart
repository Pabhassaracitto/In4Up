// test/perf/lazy_grid_guard_test.dart
//
// PERF-001 §4.1 — máy bắt cho "lưới ảnh không được tự phá lazy".
//
// Bối cảnh: `vocab_image_picker_sheet.dart` từng dựng
//   ListView(shrinkWrap: true, children: [ GridView.builder(shrinkWrap: true …) ])
// ⇒ Flutter phải ĐO HẾT lưới ⇒ dựng + giải nén toàn bộ ảnh kết quả một lúc.
// Với ~200 ảnh (kịch bản đo M3) đó là nguồn khựng & RAM lớn nhất.
//
// Nay cả 2 lưới (ảnh tĩnh `_buildWeb`, animation `_buildAnimation`) dùng khung
// chung `lib/features/vocab_image/lazy_grid_paging.dart` (CustomScrollView +
// SliverGrid + SliverToBoxAdapter).
//
// Test này là SOURCE-SCAN (nhanh, không cần widget). Test HÀNH VI thật nằm ở
// `test/perf/lazy_grid_behavior_test.dart` (dựng 200 ô, đếm ô được dựng, cuộn,
// bấm "tải thêm") — source-scan một mình KHÔNG chứng minh tính lười.
//
// Chạy:  flutter test test/perf/lazy_grid_guard_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _picker = 'lib/features/vocab_image/vocab_image_picker_sheet.dart';
const _grid = 'lib/features/vocab_image/lazy_grid_paging.dart';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'Thiếu file: $path');
  return file.readAsStringSync();
}

/// Bỏ dòng chú thích (`//`, `///`, khối `*`) để không bắt nhầm comment giải thích.
bool _isComment(String line) {
  final t = line.trimLeft();
  return t.startsWith('//') || t.startsWith('*') || t.startsWith('/*');
}

List<String> _activeShrinkWrap(String source) {
  final lines = source.split('\n');
  final offenders = <String>[];
  for (var i = 0; i < lines.length; i++) {
    if (_isComment(lines[i])) continue;
    if (RegExp(r'shrinkWrap\s*:\s*true').hasMatch(lines[i])) {
      offenders.add('${i + 1}: ${lines[i].trim()}');
    }
  }
  return offenders;
}

void main() {
  group('PERF-001 §4.1 — lưới ảnh phải lazy (sliver)', () {
    test('picker ảnh: không còn `shrinkWrap: true` thật', () {
      final offenders = _activeShrinkWrap(_read(_picker));
      expect(
        offenders,
        isEmpty,
        reason: '`shrinkWrap: true` làm Flutter đo hết lưới ⇒ dựng toàn bộ ô '
            'ảnh một lúc (khựng + RAM). Dùng LazyGridPaging:\n'
            '${offenders.join('\n')}',
      );
    });

    test('picker ảnh: không còn GridView.builder lồng trong list cuộn', () {
      expect(_read(_picker).contains('GridView.builder('), isFalse,
          reason: 'GridView.builder lồng trong list cuộn là đúng cái bẫy đã sửa');
    });

    test('picker ảnh: CẢ 2 lưới dùng chung khung `LazyGridPaging`', () {
      final source = _read(_picker);
      final n = 'LazyGridPaging('.allMatches(source).length;
      expect(n, greaterThanOrEqualTo(2),
          reason: 'phải có >= 2 lưới dùng LazyGridPaging (ảnh tĩnh + animation), '
              'thực tế: $n');
      expect(source.contains("import 'lazy_grid_paging.dart';"), isTrue,
          reason: 'thiếu import khung lưới lười');
    });

    test('khung `lazy_grid_paging.dart`: dựng bằng sliver lazy, không shrinkWrap',
        () {
      final source = _read(_grid);
      expect(source.contains('CustomScrollView('), isTrue);
      expect(source.contains('SliverGrid('), isTrue,
          reason: 'lưới phải là SliverGrid (lazy), không phải GridView');
      expect(source.contains('SliverChildBuilderDelegate('), isTrue,
          reason: 'ô phải dựng bằng SliverChildBuilderDelegate (lazy)');
      expect(source.contains('SliverToBoxAdapter('), isTrue,
          reason: 'chân "tải thêm" phải nằm trong sliver riêng');
      expect(_activeShrinkWrap(source), isEmpty,
          reason: 'khung lưới lười không được có shrinkWrap: true');
    });

    test('nút "Tải thêm ảnh" vẫn còn (không mất tính năng khi sliver hoá)', () {
      final source = _read(_picker);
      expect(source.contains('Tải thêm ảnh'), isTrue,
          reason: 'PLAN-043 mục 4 — nhãn nút tải thêm trang kết quả không được mất');
      expect(source.contains('_canLoadMore'), isTrue,
          reason: 'cờ phân trang phải còn được truyền vào khung lưới');
      expect(source.contains('_search(append: true)'), isTrue,
          reason: 'hành vi tải thêm phải còn gọi `_search(append: true)`');
    });
  });
}
