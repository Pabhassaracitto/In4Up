import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import 'dict_entry_palette.dart';

/// DICT-002-EUDIC-PARITY — khối "từ khoá + phiên âm" của một trang từ điển.
///
/// Thứ tự khối lấy từ ảnh Eudic owner gửi: **headword** (hổ phách) rồi
/// **phiên âm trong hộp xám** — trước đây I4U in từ khoá màu trắng và phiên âm
/// trôi tự do ngay dưới, không có hộp, nên mắt không tách được "từ" khỏi
/// "cách đọc".
///
/// Khối này chỉ TRÌNH BÀY: không đọc/ghi model, không đổi dữ liệu từ điển.
class DictHeadword extends StatelessWidget {
  final String headword;
  final String? phonetic;
  final DictEntryPalette palette;

  /// `Key` của hộp phiên âm — test widget tìm đúng hộp này để đo màu nền/viền
  /// thay vì đoán theo cây widget.
  static const Key phoneticBoxKey = Key('dict.phonetic.box');

  const DictHeadword({
    super.key,
    required this.headword,
    required this.palette,
    this.phonetic,
  });

  @override
  Widget build(BuildContext context) {
    final ipa = (phonetic ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          headword,
          style: TextStyle(
            color: palette.headword,
            fontSize: 30,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
        if (ipa.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Container(
              key: phoneticBoxKey,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: palette.phoneticSurface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.phoneticBorder),
              ),
              child: Text(
                ipa,
                style: TextStyle(
                  color: palette.phoneticText,
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
