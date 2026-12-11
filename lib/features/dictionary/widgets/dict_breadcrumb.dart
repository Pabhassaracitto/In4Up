import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import 'dict_entry_palette.dart';

/// DICT-002-EUDIC-PARITY — dải breadcrumb của khung "bản gốc từ điển".
///
/// Ảnh Eudic thứ hai mở đầu bằng một đường dẫn:
///
/// ```text
/// 📖 » English-Vietnamese » H » happy
/// ```
///
/// Trước đây khung bản gốc của I4U chỉ có AppBar hai dòng ("Bản gốc từ điển" +
/// tên bộ), nên **không** nói được "từ này nằm ở đâu trong bộ nào". Breadcrumb
/// trả lại đúng thứ tự khối đó mà không đổi dữ liệu từ điển: cả ba đoạn đều
/// suy ra từ hai chuỗi đã có (`info.name`, `entry.headword`).
///
/// Màu: dải nền `palette.crumbSurface`, chữ `palette.metaText` (đo ở
/// `dict_entry_palette.dart`). Dải đỏ của Eudic **không** được sao chép — đó
/// chưa có mã màu đo từ ảnh; giữ nền app và ghi nhận sai khác trong báo cáo.
class DictBreadcrumb extends StatelessWidget {
  /// Tên bộ từ điển (dữ liệu, đã là chuỗi người dùng thấy).
  final String dictionaryName;

  /// Từ đang tra (dữ liệu).
  final String headword;

  final DictEntryPalette palette;

  /// Ký tự ngăn cách giữa các đoạn — cùng kiểu Eudic dùng.
  static const String separator = ' » ';

  /// Các đoạn của đường dẫn, theo đúng thứ tự hiển thị.
  ///
  /// Tách thành hàm thuần để test khoá được **thứ tự khối** (điều owner yêu
  /// cầu) mà không cần WebView.
  static List<String> segments({
    required String dictionaryName,
    required String headword,
  }) {
    final name = dictionaryName.trim();
    final word = headword.trim();
    final initial = word.isEmpty ? '' : word.substring(0, 1).toUpperCase();
    return <String>[
      if (name.isNotEmpty) name,
      if (initial.isNotEmpty) initial,
      if (word.isNotEmpty) word,
    ];
  }

  /// Chuỗi đầy đủ (dùng cho tooltip/semantics và cho test).
  static String label({
    required String dictionaryName,
    required String headword,
  }) =>
      segments(dictionaryName: dictionaryName, headword: headword)
          .join(separator);

  const DictBreadcrumb({
    super.key,
    required this.dictionaryName,
    required this.headword,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final text = label(dictionaryName: dictionaryName, headword: headword);
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: palette.crumbSurface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.menu_book_outlined, size: 14, color: palette.metaText),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.metaText,
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
