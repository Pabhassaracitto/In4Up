// lib/features/iconize/widgets/iconize_span_icon.dart
//
// READ-ICONIZE-002 — hàm dựng widget icon cho MỘT IconizeSpan, tách từ
// IconizedRichText._buildIcon để WordTapPlainText (Tab Đọc) dùng chung
// đúng một tầng keep-text:
//  - bundle:<tên> → SvgPicture.memory từ icons_bundle, errorBuilder giữ chữ
//    (SVG hỏng chỉ lộ khi decode bất đồng bộ — nghiệm thu HUB #355 mục 5);
//  - file:<path>  → Image.file ảnh user, errorBuilder giữ chữ;
//  - mọi lỗi/ref lạ → null = bề mặt chủ render LẠI CHỮ, không ô vuông.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/iconize_binary.dart';
import '../models/iconize_span.dart';

typedef IconizeIconBuilder = Widget? Function(
    BuildContext context, IconizeSpan span, double size);

/// Widget icon cho [span] — null = giữ chữ. [fallbackStyle] là style của
/// chữ gốc, dùng cho errorBuilder (icon hỏng → chữ cùng cỡ).
Widget? buildIconizeSpanIcon(
  BuildContext context,
  IconizeSpan span,
  double size, {
  IconsBundle? iconsBundle,
  TextStyle? fallbackStyle,
  IconizeIconBuilder? override,
}) {
  if (override != null) return override(context, span, size);

  final ref = span.iconAssetRef;
  if (ref == null) return null;

  if (ref.startsWith('bundle:')) {
    final bundle = iconsBundle;
    if (bundle == null) return null;
    final id = bundle.idForName(ref.substring('bundle:'.length));
    if (id == null) return null;
    try {
      return SvgPicture.memory(
        bundle.svgBytes(id),
        width: size,
        height: size,
        errorBuilder: (_, __, ___) =>
            Text(span.surfaceForm, style: fallbackStyle),
      );
    } catch (_) {
      return null; // TOC hỏng giữa chừng → giữ chữ
    }
  }

  if (ref.startsWith('file:')) {
    final path = ref.substring('file:'.length);
    return Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.cover,
      // Ảnh user đã bị xóa sau khi map được dựng → giữ chữ.
      errorBuilder: (_, __, ___) =>
          Text(span.surfaceForm, style: fallbackStyle),
    );
  }

  return null; // ref lạ (CDN tier chưa kích hoạt) → giữ chữ
}
