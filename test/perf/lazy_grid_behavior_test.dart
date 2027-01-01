// test/perf/lazy_grid_behavior_test.dart
//
// PERF-001 §4.1 — WIDGET TEST HÀNH VI cho khung lưới lười `LazyGridPaging`
// (chính khung mà sheet chọn ảnh dùng cho cả lưới ảnh tĩnh và lưới animation).
//
// Vì sao cần test này (và vì sao test source-scan là KHÔNG đủ):
//   `lazy_grid_guard_test.dart` chỉ đọc mã nguồn — nó không chứng minh lưới
//   thật sự LƯỜI (chỉ dựng ô trong viewport) hay nút "tải thêm" còn chạy.
//   Test này dựng widget thật, đếm số ô được dựng, cuộn, bấm nút.
//
// Đây là widget test thuần Flutter (không mạng, không plugin, không thiết bị).
//
// Chạy:  flutter test test/perf/lazy_grid_behavior_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/vocab_image/lazy_grid_paging.dart';

// Ghi chú: KHÔNG dispose ScrollController trong các test này — teardown của
// testWidgets tháo cây widget sau khi test xong; dispose sớm dễ vướng cảnh báo
// "dùng controller sau khi dispose" mà không chứng minh thêm điều gì.

/// Dựng khung lưới trong môi trường tối thiểu (không cần theme của app).
Widget _host({
  required ScrollController controller,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  int crossAxisCount = 3,
  bool canLoadMore = false,
  bool loadingMore = false,
  VoidCallback? onLoadMore,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: <Widget>[
          Expanded(
            child: LazyGridPaging(
              controller: controller,
              crossAxisCount: crossAxisCount,
              itemCount: itemCount,
              itemBuilder: itemBuilder,
              canLoadMore: canLoadMore,
              loadingMore: loadingMore,
              onLoadMore: onLoadMore,
              loadMoreLabel: 'Tải thêm ảnh',
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('dữ liệu lớn 200 ô: ban đầu chỉ dựng MỘT PHẦN ô', (tester) async {
    final built = <int>[];
    final controller = ScrollController();

    await tester.pumpWidget(_host(
      controller: controller,
      itemCount: 200,
      itemBuilder: (context, index) {
        built.add(index);
        return Container(key: ValueKey<int>(index));
      },
    ));
    await tester.pump();

    expect(built, isNotEmpty, reason: 'lưới phải dựng ít nhất ô đầu tiên');
    expect(built.length, lessThan(200),
        reason: 'LƯỜI: 200 ô KHÔNG được dựng hết một lúc (đó là lỗi cũ: '
            'shrinkWrap buộc đo/dựng toàn bộ ⇒ khựng + RAM ảnh tăng)');
    // Vùng nhìn 800x600, 3 cột ⇒ chỉ vài hàng đầu; chừa biên an toàn 60.
    expect(built.length, lessThan(60),
        reason: 'Số ô dựng ban đầu phải thô (vài hàng), không phải cả lưới');
  });

  testWidgets('cuộn xuống: dựng THÊM ô mới, không dựng lại cả 200 ô',
      (tester) async {
    final built = <int>[];
    final controller = ScrollController();

    await tester.pumpWidget(_host(
      controller: controller,
      itemCount: 200,
      itemBuilder: (context, index) {
        built.add(index);
        return Container(key: ValueKey<int>(index));
      },
    ));
    await tester.pump();
    final before = built.length;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pump();

    expect(built.length, greaterThan(before),
        reason: 'cuộn phải dựng thêm ô mới (lưới lười hoạt động)');
    expect(controller.offset, greaterThan(0),
        reason: 'danh sách phải thật sự cuộn được (không bị shrinkWrap khoá)');
  });

  testWidgets('bấm "Tải thêm ảnh" ⇒ gọi callback đúng 1 lần', (tester) async {
    final controller = ScrollController();
    var taps = 0;

    await tester.pumpWidget(_host(
      controller: controller,
      itemCount: 3, // 1 hàng ⇒ chân tải thêm nằm trong vùng nhìn
      canLoadMore: true,
      onLoadMore: () => taps++,
      itemBuilder: (context, index) =>
          Container(key: ValueKey<int>(index)),
    ));
    await tester.pump();

    expect(find.text('Tải thêm ảnh'), findsOneWidget);
    await tester.tap(find.text('Tải thêm ảnh'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('đang tải thêm ⇒ hiện vòng xoay, KHÔNG còn nút bấm', (tester) async {
    final controller = ScrollController();

    await tester.pumpWidget(_host(
      controller: controller,
      itemCount: 3,
      canLoadMore: true,
      loadingMore: true,
      onLoadMore: () {},
      itemBuilder: (context, index) =>
          Container(key: ValueKey<int>(index)),
    ));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Tải thêm ảnh'), findsNothing);
  });

  testWidgets('hết trang ⇒ không có chân tải thêm', (tester) async {
    final controller = ScrollController();

    await tester.pumpWidget(_host(
      controller: controller,
      itemCount: 3,
      itemBuilder: (context, index) =>
          Container(key: ValueKey<int>(index)),
    ));
    await tester.pump();

    expect(find.text('Tải thêm ảnh'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('đổi lưới (2 cột → 3 cột, đổi bộ dữ liệu) dựng lại đúng',
      (tester) async {
    final controller = ScrollController();

    await tester.pumpWidget(_host(
      controller: controller,
      crossAxisCount: 2,
      itemCount: 4,
      itemBuilder: (context, index) => Center(child: Text('A$index')),
    ));
    await tester.pump();
    expect(find.text('A0'), findsOneWidget);
    var grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      2,
    );

    // "Chuyển lưới" = dựng lại khung với bộ dữ liệu khác (ảnh tĩnh ↔ animation).
    await tester.pumpWidget(_host(
      controller: controller,
      crossAxisCount: 3,
      itemCount: 4,
      itemBuilder: (context, index) => Center(child: Text('B$index')),
    ));
    await tester.pump();
    expect(find.text('B0'), findsOneWidget);
    expect(find.text('A0'), findsNothing);
    grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      3,
    );
  });
}
