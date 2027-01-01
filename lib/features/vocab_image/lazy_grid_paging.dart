// lib/features/vocab_image/lazy_grid_paging.dart
//
// PERF-001 §4.1 — KHUNG LƯỚI LƯỜI + "tải thêm" dùng chung cho sheet chọn ảnh.
//
// Vì sao tách ra file riêng:
//  1. Trước đây mỗi lưới là `ListView(shrinkWrap: true)` bọc
//     `GridView.builder(shrinkWrap: true, physics: NeverScrollable)` ⇒ Flutter
//     phải ĐO HẾT lưới ⇒ dựng + giải nén TOÀN BỘ ô ảnh ngay khi mở sheet
//     (~200 ảnh = khựng + RAM ảnh tăng vọt). Xem `docs/project/PERF_001_AUDIT.md` §4.1.
//  2. Có **một** chỗ dựng sliver ⇒ có thể viết widget test HÀNH VI thật
//     (`test/perf/lazy_grid_behavior_test.dart`): dữ liệu lớn, chỉ dựng một
//     phần ô ban đầu, cuộn thì dựng thêm, bấm "tải thêm" thì gọi callback.
//     Test source-scan một mình không chứng minh được tính lười.
//
// Bố cục giữ y như bản cũ: padding ngoài `fromLTRB(12, 0, 12, 8)`, khoảng cách
// 8, `childAspectRatio` 0.78, nút tải thêm nằm dưới lưới (padding top 10 /
// bottom 6) — chỉ đổi CƠ CHẾ dựng: dựng ô trong viewport thay vì dựng tất cả.

import 'package:flutter/material.dart';

/// Lưới lười (sliver) + chân "tải thêm", dùng bên trong một `Flexible`/`Expanded`.
///
/// [itemCount] là số ô ĐÃ có; ô chỉ được dựng khi (gần) vào viewport.
class LazyGridPaging extends StatelessWidget {
  const LazyGridPaging({
    super.key,
    required this.controller,
    required this.crossAxisCount,
    required this.itemCount,
    required this.itemBuilder,
    this.canLoadMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.loadMoreLabel,
    this.progressColor,
    this.padding = const EdgeInsets.fromLTRB(12, 0, 12, 8),
    this.mainAxisSpacing = 8,
    this.crossAxisSpacing = 8,
    this.childAspectRatio = 0.78,
  });

  final ScrollController controller;
  final int crossAxisCount;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Còn trang kết quả nữa ⇒ hiện chân "tải thêm".
  final bool canLoadMore;

  /// Đang tải trang tiếp ⇒ hiện vòng xoay thay cho nút.
  final bool loadingMore;

  final VoidCallback? onLoadMore;

  /// Nhãn nút tải thêm (đã i18n ở nơi gọi); null ⇒ dùng chữ mặc định của app.
  final String? loadMoreLabel;

  final Color? progressColor;
  final EdgeInsets padding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final double childAspectRatio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomScrollView(
      controller: controller,
      slivers: <Widget>[
        SliverPadding(
          padding: padding,
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: mainAxisSpacing,
              crossAxisSpacing: crossAxisSpacing,
              childAspectRatio: childAspectRatio,
            ),
            delegate: SliverChildBuilderDelegate(
              itemBuilder,
              childCount: itemCount,
            ),
          ),
        ),
        if (canLoadMore)
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Center(
                  child: loadingMore
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: progressColor ?? scheme.primary,
                          ),
                        )
                      : OutlinedButton.icon(
                          onPressed: onLoadMore,
                          icon: const Icon(Icons.expand_more_rounded, size: 18),
                          label: Text(loadMoreLabel ?? ''),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
