// lib/features/iconize/widgets/iconize_sentence_text.dart
//
// ICONIZE-001d — widget "một câu, có thể icon hóa" cho các panel Tab Đọc.
//
// READ-ICONIZE-002: phần vòng đời (nghe settings/service → gọi engine →
// cache theo khóa) đã tách ra IconizeSentenceScope để WordTapPlainText
// của Tab Đọc dùng chung; widget này giờ là scope + tầng render Text.
// Hành vi/public API GIỮ NGUYÊN: panel chủ chỉ cần thay `Text(câu)` bằng
// `IconizeSentenceText(text: câu, ...)` — toggle tắt/engine chưa sẵn sàng
// thì render Text thường y như cũ.
//
// [isTranslation]: true = dòng BẢN DỊCH — chỉ icon hóa khi sub-toggle
// "Icon hóa cả bản dịch" bật (blueprint Khối B, mặc định tắt).

import 'package:flutter/material.dart';

import 'iconize_sentence_scope.dart';
import 'iconized_rich_text.dart';

class IconizeSentenceText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Mã ngôn ngữ user khai báo cho dòng này ('AUTO'/null → service đoán).
  final String? declaredLang;

  final bool isTranslation;

  const IconizeSentenceText({
    super.key,
    required this.text,
    this.style,
    this.maxLines,
    this.overflow,
    this.declaredLang,
    this.isTranslation = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconizeSentenceScope(
      text: text,
      declaredLang: declaredLang,
      isTranslation: isTranslation,
      builder: (context, result, iconsBundle) {
        if (result == null) {
          return Text(
            text,
            style: style,
            maxLines: maxLines,
            overflow: overflow,
          );
        }
        return IconizedRichText(
          result: result,
          style: style,
          maxLines: maxLines,
          overflow: overflow,
          iconsBundle: iconsBundle,
        );
      },
    );
  }
}
