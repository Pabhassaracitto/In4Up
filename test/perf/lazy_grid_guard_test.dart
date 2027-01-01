// test/perf/lazy_grid_guard_test.dart
//
// PERF-001 §4.1 — máy bắt cho "grid ảnh không được tự phá lazy".
//
// Bối cảnh: `vocab_image_picker_sheet.dart` từng dựng
//   ListView(shrinkWrap: true, children: [ GridView.builder(shrinkWrap: true …) ])
// ⇒ Flutter phải ĐO HẾT lưới ⇒ dựng + giải nén toàn bộ ảnh kết quả một lúc.
// Với ~200 ảnh (kịch bản đo M3) đó là nguồn khựng & RAM lớn nhất.
//
// Nay cả 2 lưới (ảnh tĩnh `_buildWeb`, animation `_buildAnimation`) dùng
// `CustomScrollView` + `SliverGrid` (lazy). Test này chặn việc quay lại
// `shrinkWrap: true` trong file đó.
//
// Thuần Dart + source-scan (giống `test/perf/image_cache_policy_test.dart`):
// không cần thiết bị, không plugin, không mạng.
//
// Chạy:  flutter test test/perf/lazy_grid_guard_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _picker = 'lib/features/vocab_image/vocab_image_picker_sheet.dart';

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

void main() {
  group('PERF-001 §4.1 — lưới ảnh phải lazy (sliver)', () {
    test('không còn `shrinkWrap: true` thật trong picker ảnh', () {
      final lines = _read(_picker).split('\n');
      final offenders = <String>[];
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (_isComment(line)) continue;
        if (RegExp(r'shrinkWrap\s*:\s*true').hasMatch(line)) {
          offenders.add('${i + 1}: ${line.trim()}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '`shrinkWrap: true` trong lưới ảnh làm Flutter đo hết lưới '
            '⇒ dựng toàn bộ ô ảnh một lúc (khựng + RAM). Dùng SliverGrid:\n'
            '${offenders.join('\n')}',
      );
    });

    test('cả 2 lưới (ảnh tĩnh + animation) dùng SliverGrid/SliverPadding', () {
      final source = _read(_picker);
      int count(String needle) => needle.allMatches(source).length;

      // 2 lưới ⇒ ít nhất 2 SliverGrid, mỗi lưới 1 SliverPadding bao ngoài.
      expect(count('SliverGrid('), greaterThanOrEqualTo(2),
          reason: 'Phải có >= 2 lưới `SliverGrid` (ảnh tĩnh + animation)');
      expect(count('SliverChildBuilderDelegate('), greaterThanOrEqualTo(2),
          reason: 'SliverGrid phải dựng ô bằng `SliverChildBuilderDelegate` '
              '(lazy), không dựng sẵn list widget');
      expect(count('CustomScrollView('), greaterThanOrEqualTo(2),
          reason: 'Mỗi lưới phải nằm trong `CustomScrollView`');

      // Không được quay lại lối "GridView.builder(shrinkWrap: true)" nữa.
      expect(count('GridView.builder('), 0,
          reason: 'GridView.builder lồng trong list cuộn là đúng cái bẫy đã sửa');
    });

    test('nút "Tải thêm ảnh" vẫn còn (không mất tính năng khi sliver hoá)', () {
      final source = _read(_picker);
      expect(source.contains('Tải thêm ảnh'), isTrue,
          reason: 'PLAN-043 mục 4 — nút tải thêm trang kết quả không được mất');
      expect(source.contains('_canLoadMore'), isTrue,
          reason: 'Cờ phân trang phải còn được dùng trong cây sliver');
    });
  });
}
