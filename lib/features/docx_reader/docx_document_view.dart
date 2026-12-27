// lib/features/docx_reader/docx_document_view.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Dựng [DocxDocument] bằng widget Flutter.
//
// Nguyên tắc (ghi trong báo cáo khảo sát):
//   * Chữ của tài liệu là NỘI DUNG USER → dùng `material.Text` gốc, KHÔNG
//     đi qua shim dịch (cùng luật với nội dung sách EPUB).
//   * Màu do Word chỉ định được đọc từ DỮ LIỆU lúc chạy — không có mã màu
//     trần trong source. Màu gần-đen quy về màu chữ mặc định vì app nền tối.
//   * `fontSize` luôn ≥ 11 (luật CI repo-wide) — Word cho 9pt chân trang
//     vẫn hiển thị tối thiểu 11.
//   * Bố cục flow (dàn theo chiều dọc), KHÔNG dàn trang cố định — "gần
//     nguyên bản trong phạm vi đã kiểm", ghi rõ giới hạn trong báo cáo.

import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import 'docx_models.dart';

/// Vẽ tài liệu Word trong một cuộn dọc (ListView.builder).
class DocxDocumentView extends StatelessWidget {
  const DocxDocumentView({
    super.key,
    required this.document,
    this.textScale = 1.0,
    this.controller,
  });

  final DocxDocument document;
  final double textScale;
  final ScrollController? controller;

  List<_Prepared> _prepare() {
    final out = <_Prepared>[];
    var orderedIndex = 0;
    for (final p in document.headerParagraphs) {
      out.add(_Prepared.header(p));
    }
    for (final block in document.blocks) {
      if (block is DocxParagraph) {
        if (block.listLevel >= 0 && block.ordered) {
          orderedIndex++;
          out.add(_Prepared.block(block, orderedIndex: orderedIndex));
        } else {
          if (block.listLevel < 0) orderedIndex = 0;
          out.add(_Prepared.block(block));
        }
      } else {
        orderedIndex = 0;
        out.add(_Prepared.block(block));
      }
    }
    for (final p in document.footerParagraphs) {
      out.add(_Prepared.footer(p));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final items = _prepare();
    if (items.isEmpty) {
      return const SizedBox.expand();
    }
    return material.ListView.builder(
      controller: controller,
      padding: const material.EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return switch (item.kind) {
          _PreparedKind.header => _ParagraphView(
              paragraph: item.paragraph!,
              textScale: textScale,
              muted: true,
            ),
          _PreparedKind.footer => _ParagraphView(
              paragraph: item.paragraph!,
              textScale: textScale,
              muted: true,
            ),
          _PreparedKind.block => switch (item.block!) {
              final DocxParagraph p => _ParagraphView(
                  paragraph: p,
                  textScale: textScale,
                  orderedIndex: item.orderedIndex,
                ),
              final DocxTable t => _TableView(
                  table: t,
                  textScale: textScale,
                ),
              final DocxImage img => _ImageView(image: img),
            },
        };
      },
    );
  }
}

enum _PreparedKind { header, footer, block }

class _Prepared {
  _Prepared.header(this.paragraph)
      : kind = _PreparedKind.header,
        block = null,
        orderedIndex = 0;
  _Prepared.footer(this.paragraph)
      : kind = _PreparedKind.footer,
        block = null,
        orderedIndex = 0;
  _Prepared.block(this.block, {this.orderedIndex = 0})
      : kind = _PreparedKind.block,
        paragraph = null;

  final _PreparedKind kind;
  final DocxParagraph? paragraph;
  final DocxBlock? block;
  final int orderedIndex;
}

// ── Đoạn ──────────────────────────────────────────────────────

class _ParagraphView extends material.StatelessWidget {
  const _ParagraphView({
    required this.paragraph,
    required this.textScale,
    this.muted = false,
    this.orderedIndex = 0,
  });

  final DocxParagraph paragraph;
  final double textScale;
  final bool muted;
  final int orderedIndex;

  static const List<double> _headingSizes = <double>[26, 23, 20, 18, 17, 16];

  material.TextStyle _baseStyle() {
    final scale = textScale;
    if (paragraph.headingLevel > 0) {
      final size =
          _headingSizes[(paragraph.headingLevel - 1).clamp(0, 5).toInt()];
      return material.TextStyle(
        fontSize: size * scale,
        fontWeight: material.FontWeight.w700,
        height: 1.35,
        color: muted ? AppColors.textMuted : AppColors.textPrimary,
      );
    }
    return material.TextStyle(
      fontSize: 17 * scale,
      height: 1.6,
      color: muted ? AppColors.textMuted : AppColors.textPrimary,
    );
  }

  material.TextAlign get _align => switch (paragraph.align) {
        DocxAlign.center => material.TextAlign.center,
        DocxAlign.right => material.TextAlign.right,
        DocxAlign.justify => material.TextAlign.justify,
        DocxAlign.left => material.TextAlign.left,
      };

  /// Màu chữ của run: dữ liệu Word → token app khi màu không đọc được trên
  /// nền tối (gần-đen) hoặc khi có nền highlight sáng.
  material.Color _runColor(DocxRun run, material.Color base) {
    final highlight = run.highlightHex;
    if (highlight != null) {
      final lum = _luminanceOf(highlight);
      if (lum > 0.55) return AppColors.bgBase; // chữ tối trên nền sáng
    }
    final hex = run.colorHex;
    if (hex == null) return base;
    if (_luminanceOf(hex) < 0.12) return base; // gần-đen → chữ mặc định
    final value = int.parse('FF$hex', radix: 16);
    return material.Color(value);
  }

  static double _luminanceOf(String hex6) {
    final value = int.tryParse(hex6, radix: 16);
    if (value == null) return 0;
    final r = ((value >> 16) & 0xFF) / 255.0;
    final g = ((value >> 8) & 0xFF) / 255.0;
    final b = (value & 0xFF) / 255.0;
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  material.TextSpan _spanFor(DocxRun run, material.TextStyle base) {
    var style = base;
    if (run.bold || run.italic || run.underline || run.strike) {
      style = style.copyWith(
        fontWeight:
            run.bold ? material.FontWeight.w700 : style.fontWeight,
        fontStyle: run.italic ? material.FontStyle.italic : style.fontStyle,
        decoration: run.underline || run.strike
            ? (run.underline && run.strike
                ? material.TextDecoration.combine(<material.TextDecoration>[
                    material.TextDecoration.underline,
                    material.TextDecoration.lineThrough,
                  ])
                : run.underline
                    ? material.TextDecoration.underline
                    : material.TextDecoration.lineThrough)
            : style.decoration,
      );
    }
    if (run.sizeHalfPoints != null) {
      // Luôn ≥ 11 (luật CI) — cỡ Word 9pt vẫn hiển thị 11.
      final pt = run.sizeHalfPoints! / 2.0;
      style = style.copyWith(
        fontSize: math.max(11.0, pt * textScale),
      );
    }
    if (run.superscript || run.subscript) {
      style = style.copyWith(
        fontFeatures: <FontFeature>[
          if (run.superscript) FontFeature.superscripts(),
          if (run.subscript) FontFeature.subscripts(),
        ],
      );
    }
    final color = _runColor(run, style.color ?? AppColors.textPrimary);
    style = style.copyWith(color: color);
    if (run.highlightHex != null) {
      style = style.copyWith(
        backgroundColor: material.Color(
          int.parse('FF${run.highlightHex}', radix: 16),
        ),
      );
    }
    return material.TextSpan(text: run.text, style: style);
  }

  String get _listPrefix {
    if (paragraph.listLevel < 0) return '';
    return paragraph.ordered ? '$orderedIndex. ' : '• ';
  }

  @override
  material.Widget build(material.BuildContext context) {
    final base = _baseStyle();
    final prefix = _listPrefix;
    final indent = paragraph.listLevel >= 0
        ? 12.0 + paragraph.listLevel * 18.0
        : 0.0;

    final spans = <material.TextSpan>[
      if (prefix.isNotEmpty)
        material.TextSpan(
          text: prefix,
          style: base.copyWith(
            color: muted ? AppColors.textMuted : AppColors.textPrimary,
          ),
        ),
      for (final run in paragraph.runs) _spanFor(run, base),
    ];

    // Đoạn trống = giữ nhịp giãn của Word.
    if (paragraph.runs.isEmpty) {
      return material.Padding(
        padding: material.EdgeInsets.only(
          left: indent,
          top: 2,
          bottom: 2,
        ),
        child: material.SizedBox(height: 10 * textScale),
      );
    }

    return material.Padding(
      padding: material.EdgeInsets.only(
        left: indent,
        top: paragraph.headingLevel > 0 ? 10 : 3,
        bottom: paragraph.headingLevel > 0 ? 4 : 3,
      ),
      child: material.RichText(
        textAlign: _align,
        text: material.TextSpan(children: spans),
      ),
    );
  }
}

// ── Bảng ──────────────────────────────────────────────────────

class _TableView extends material.StatelessWidget {
  const _TableView({
    required this.table,
    required this.textScale,
  });

  final DocxTable table;
  final double textScale;

  @override
  material.Widget build(material.BuildContext context) {
    final rows = table.rows;
    if (rows.isEmpty) return const material.SizedBox.shrink();

    // Số cột hiệu dụng (tính cả gridSpan).
    var colCount = 0;
    for (final row in rows) {
      var span = 0;
      for (final cell in row.cells) {
        span += math.max(1, cell.gridSpan);
      }
      if (span > colCount) colCount = span;
    }
    if (colCount == 0) return const material.SizedBox.shrink();

    final grid = table.columnWidthsTwips;
    final Map<int, material.TableColumnWidth> widths = {};
    if (grid.length == colCount) {
      final total = grid.fold<int>(0, (sum, w) => sum + math.max(1, w));
      for (var i = 0; i < colCount; i++) {
        widths[i] = material.FractionColumnWidth(math.max(1, grid[i]) / total);
      }
    } else {
      for (var i = 0; i < colCount; i++) {
        widths[i] = const material.FractionColumnWidth(0.5);
      }
    }

    return material.Padding(
      padding: const material.EdgeInsets.symmetric(vertical: 10),
      child: material.Table(
        defaultVerticalAlignment: material.TableCellVerticalAlignment.top,
        columnWidths: widths,
        border: material.TableBorder.all(
          color: AppColors.borderStrong,
          width: 0.7,
        ),
        children: <material.TableRow>[
          for (final row in rows)
            material.TableRow(
              children: _cellsForRow(row, colCount),
            ),
        ],
      ),
    );
  }

  List<material.Widget> _cellsForRow(DocxRow row, int colCount) {
    final cells = <material.Widget>[];
    var used = 0;
    for (final cell in row.cells) {
      final span = math.max(1, cell.gridSpan);
      used += span;
      cells.add(
        material.TableCell(
          // Flutter 3.44: TableCell không còn columnSpan — ô span hiển thị
          // như 1 cột (vẫn bù ô thiếu để bảng vuông).
          child: material.Padding(
            padding: const material.EdgeInsets.all(7),
            child: material.Column(
              crossAxisAlignment: material.CrossAxisAlignment.stretch,
              mainAxisSize: material.MainAxisSize.min,
              children: <material.Widget>[
                for (final block in cell.blocks)
                  if (block is DocxParagraph)
                    _ParagraphView(paragraph: block, textScale: textScale)
                  else if (block is DocxImage)
                    _ImageView(image: block)
                  else if (block is DocxTable)
                    _TableView(table: block, textScale: textScale),
              ],
            ),
          ),
        ),
      );
    }
    // Cột thiếu (dòng có ít ô hơn lưới) → ô trống để bảng vuông.
    while (used < colCount) {
      used++;
      cells.add(
        const material.TableCell(
          child: material.Padding(
            padding: material.EdgeInsets.all(7),
            child: material.SizedBox(height: 12),
          ),
        ),
      );
    }
    return cells;
  }
}

// ── Ảnh ───────────────────────────────────────────────────────

class _ImageView extends material.StatelessWidget {
  const _ImageView({required this.image});

  final DocxImage image;

  @override
  material.Widget build(material.BuildContext context) {
    final cx = image.widthEmu;
    final cy = image.heightEmu;
    // EMU → logical px (914400 EMU = 1 inch, 96 dpi).
    final w = cx == null ? null : cx / 9525.0;
    final h = cy == null ? null : cy / 9525.0;

    return material.Padding(
      padding: const material.EdgeInsets.symmetric(vertical: 8),
      child: material.LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 720.0;
          final width = w == null
              ? maxWidth
              : math.min(w, maxWidth);
          final height = (w == null || h == null || w == 0)
              ? null
              : h * (width / w);

          // HUB rà 27/12: trần byte của ZIP KHÔNG phải trần RAM khi decode.
          // Đặt `cacheWidth`/`cacheHeight` = số pixel HIỂN THỊ (× tỉ lệ màn
          // hình) để Flutter giải mã xuống đúng cỡ cần vẽ, không giữ bitmap
          // gốc 16 triệu pixel trong bộ nhớ.
          final dpr = material.MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
          final srcW = image.pixelWidth;
          final srcH = image.pixelHeight;
          final targetW = (width.isFinite && width > 0)
              ? (width * dpr).round()
              : null;
          int? cacheWidth;
          int? cacheHeight;
          final srcWidth = srcW;
          if (srcWidth != null &&
              srcWidth > 0 &&
              targetW != null &&
              targetW < srcWidth) {
            final cw = math.max(1, targetW);
            cacheWidth = cw;
            final srcHeight = srcH;
            if (srcHeight != null && srcHeight > 0) {
              cacheHeight =
                  math.max(1, (srcHeight * (cw / srcWidth)).round());
            }
          }

          return material.Center(
            child: material.Image.memory(
              Uint8List.fromList(image.bytes),
              width: width,
              height: height,
              cacheWidth: cacheWidth,
              cacheHeight: cacheHeight,
              fit: material.BoxFit.contain,
              errorBuilder: (context, error, stack) => material.Container(
                height: 96,
                alignment: material.Alignment.center,
                child: const material.Icon(
                  material.Icons.broken_image_outlined,
                  color: AppColors.textMuted,
                  size: 32,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
