// Thanh lọc giai đoạn của tab Nhớ — hai lỗi thật đã sửa, khoá lại bằng test.
//
// Lỗi 1: bộ lọc chỉ có **ở Vườn**. Ở chế độ Danh sách, `controller.filteredItems`
//        vẫn lọc, nhưng người học **không có chỗ** đổi/xoá bộ lọc ⇒ mở Danh sách
//        thấy thiếu từ mà không biết vì sao.
// Lỗi 2: chip lọc chỉ vẽ **emoji + số**, không vẽ nhãn chữ (`label` nhận vào rồi
//        bỏ đó) ⇒ người mới không đọc được chip nào là giai đoạn nào.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';
import 'package:in4up/screens/memory_mode/widgets/memory_stage_filter_bar.dart';
import 'package:flutter/material.dart';

String _code(String path) => File(path)
    .readAsStringSync()
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('một thanh lọc, dùng ở cả hai chế độ xem', () {
    test('Vườn dùng thanh lọc chung', () {
      final code = _code('lib/screens/memory_mode/widgets/memory_garden_view.dart');
      expect(code.contains('MemoryStageFilterBar('), isTrue);
      expect(code.contains('_StageFilterBar'), isFalse,
          reason: 'lớp riêng trong Vườn đã bị thay — đừng dựng lại bản thứ hai');
    });

    test('Danh sách CŨNG có thanh lọc (trước đây không có)', () {
      final code = _code('lib/screens/memory_mode/widgets/memory_list_view.dart');
      expect(code.contains('MemoryStageFilterBar('), isTrue);
      expect(code.contains('setFilterStage'), isTrue,
          reason: 'không có chỗ đổi bộ lọc ⇒ lọc mà không xoá được');
    });

    test('rỗng vì bộ lọc thì phải nói rõ + cho bỏ lọc', () {
      final code = _code('lib/screens/memory_mode/widgets/memory_list_view.dart');
      expect(code.contains('memory-list-filter-empty'), isTrue);
      expect(code.contains('memory-list-clear-filter'), isTrue);
      expect(code.contains('Bỏ lọc'), isTrue);
    });
  });

  group('chip hiện NHÃN CHỮ, không chỉ emoji + số', () {
    testWidgets('vẽ nhãn từng giai đoạn và tổng «Tất cả»', (tester) async {
      await tester.pumpWidget(_host(
        MemoryStageFilterBar(
          selectedStage: null,
          distribution: const <MemoryStage, int>{
            MemoryStage.seed: 3,
            MemoryStage.sprout: 2,
            MemoryStage.tree: 1,
          },
          onSelect: (_) {},
        ),
      ));

      // «Tất cả» có trong từ điển dịch ⇒ ở locale en nó thành 'All'; tìm bằng key.
      expect(find.byKey(const Key('memory-stage-filter-all')), findsOneWidget);
      // Nhãn chữ của giai đoạn phải đọc được (lỗi cũ: chỉ có emoji + số).
      for (final stage in MemoryStage.values) {
        expect(find.text(stage.label), findsOneWidget,
            reason: 'thiếu nhãn «${stage.label}» trên chip');
      }
      // Tổng số của «Tất cả» = 3 + 2 + 1.
      expect(find.text('6'), findsOneWidget);
    });

    testWidgets('bấm giai đoạn ⇒ chọn; bấm lại ⇒ bỏ lọc', (tester) async {
      final picked = <MemoryStage?>[];
      await tester.pumpWidget(_host(
        MemoryStageFilterBar(
          selectedStage: null,
          distribution: const <MemoryStage, int>{MemoryStage.seed: 1},
          onSelect: picked.add,
        ),
      ));

      await tester.tap(find.byKey(const Key('memory-stage-filter-seed')));
      await tester.pumpAndSettle();
      expect(picked, <MemoryStage?>[MemoryStage.seed]);

      // Đang chọn chính nó ⇒ bấm lại phải trả về null (bỏ lọc).
      await tester.pumpWidget(_host(
        MemoryStageFilterBar(
          selectedStage: MemoryStage.seed,
          distribution: const <MemoryStage, int>{MemoryStage.seed: 1},
          onSelect: picked.add,
        ),
      ));
      await tester.tap(find.byKey(const Key('memory-stage-filter-seed')));
      await tester.pumpAndSettle();
      expect(picked.last, isNull);
    });
  });
}
