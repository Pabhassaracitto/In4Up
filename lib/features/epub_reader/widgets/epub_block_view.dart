// lib/features/epub_reader/widgets/epub_block_view.dart
//
// READER-EPUB-001 — Vẽ một khối của chương: đoạn chữ, ảnh hoặc vạch ngăn.
//
// Chữ của sách dùng `Text` gốc của Flutter (không phải lớp `Text` tự dịch của
// app): nội dung sách không bao giờ được đi qua bảng dịch giao diện.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/rendering.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_palette.dart';

import '../epub_models.dart';
import '../services/epub_archive.dart';

typedef EpubImageLoader = Future<Uint8List> Function(String path);

class EpubBlockView extends StatelessWidget {
  const EpubBlockView({
    super.key,
    required this.block,
    required this.textScale,
    required this.onLink,
    required this.loadImage,
  });

  final EpubBlock block;
  final double textScale;
  final ValueChanged<EpubLinkTarget> onLink;
  final EpubImageLoader loadImage;

  @override
  Widget build(BuildContext context) {
    return switch (block) {
      final EpubTextBlock text => _EpubTextView(
          block: text,
          textScale: textScale,
          onLink: onLink,
        ),
      final EpubImageBlock image => _EpubImageView(
          block: image,
          loadImage: loadImage,
        ),
      final EpubRuleBlock _ => const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(color: AppColors.borderStrong),
        ),
    };
  }
}

class _EpubTextView extends StatefulWidget {
  const _EpubTextView({
    required this.block,
    required this.textScale,
    required this.onLink,
  });

  final EpubTextBlock block;
  final double textScale;
  final ValueChanged<EpubLinkTarget> onLink;

  @override
  State<_EpubTextView> createState() => _EpubTextViewState();
}

class _EpubTextViewState extends State<_EpubTextView> {
  final _ParagraphSelection _selection = _ParagraphSelection();
  final Map<int, TapGestureRecognizer> _links = <int, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final recognizer in _links.values) {
      recognizer.dispose();
    }
    _selection.dispose();
    super.dispose();
  }

  TapGestureRecognizer _recognizerFor(int index, EpubLinkTarget target) =>
      _links.putIfAbsent(index, TapGestureRecognizer.new)
        ..onTap = () => widget.onLink(target);

  TextStyle get _baseStyle {
    final block = widget.block;
    final scale = widget.textScale;
    if (block.kind == EpubTextKind.heading) {
      const sizes = <double>[26, 23, 20, 18, 17, 17];
      return TextStyle(
        color: AppColors.ivory,
        fontSize: sizes[(block.level - 1).clamp(0, 5).toInt()] * scale,
        fontWeight: FontWeight.w700,
        height: 1.35,
      );
    }
    return TextStyle(
      color: block.kind == EpubTextKind.quote
          ? AppColors.textSecondary
          : AppColors.ivory,
      fontSize:
          (block.kind == EpubTextKind.preformatted ? 14.0 : 17.0) * scale,
      height: 1.65,
    );
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final base = _baseStyle;
    final spans = <InlineSpan>[
      for (var i = 0; i < block.runs.length; i++)
        _span(i, block.runs[i], base.fontSize!),
    ];
    final text = SelectionContainer(
      delegate: _selection,
      child: material.Text.rich(TextSpan(children: spans), style: base),
    );
    final heading = block.kind == EpubTextKind.heading;
    final marker = block.marker;
    return Semantics(
      header: heading,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20.0 * math.min(block.indent, 4),
          top: block.continuation ? 0 : (heading ? 18 : 6),
          bottom: heading ? 8 : 6,
        ),
        child: marker == null
            ? SizedBox(width: double.infinity, child: text)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectionContainer.disabled(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 24),
                      child: material.Text('$marker ', style: base),
                    ),
                  ),
                  Expanded(child: text),
                ],
              ),
      ),
    );
  }

  TextSpan _span(int index, EpubTextRun run, double fontSize) {
    final link = run.link;
    return TextSpan(
      text: run.text,
      recognizer: link == null ? null : _recognizerFor(index, link),
      style: TextStyle(
        fontWeight: run.bold ? FontWeight.w700 : null,
        fontStyle: run.italic ? FontStyle.italic : null,
        fontFamily: run.monospace ? 'monospace' : null,
        fontSize: run.small ? math.max(11.0, fontSize * 0.75) : null,
        color: link == null ? null : TabPalette.read.color,
        decoration: link == null ? null : TextDecoration.underline,
      ),
    );
  }
}

/// Một đoạn = một vùng chọn. Khi vùng chọn chạy qua hết đoạn này sang đoạn sau,
/// chèn xuống dòng để chữ sao chép ra không dính hai đoạn vào nhau.
class _ParagraphSelection extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    final range = getSelection();
    if (content == null || range == null) return content;
    final end = math.max(range.startOffset, range.endOffset);
    if (end < contentLength) return content;
    return SelectedContent(plainText: '${content.plainText}\n');
  }
}

class _EpubImageView extends StatefulWidget {
  const _EpubImageView({required this.block, required this.loadImage});

  final EpubImageBlock block;
  final EpubImageLoader loadImage;

  @override
  State<_EpubImageView> createState() => _EpubImageViewState();
}

class _EpubImageViewState extends State<_EpubImageView> {
  late Future<({Uint8List bytes, double width, double height})?> _image;

  @override
  void initState() {
    super.initState();
    _image = _load();
  }

  @override
  void didUpdateWidget(_EpubImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.block.path != widget.block.path) _image = _load();
  }

  /// Đọc kích thước TRƯỚC khi giải mã: một tệp ảnh nhỏ có thể khai hàng trăm
  /// triệu điểm ảnh để làm cạn bộ nhớ.
  Future<({Uint8List bytes, double width, double height})?> _load() async {
    final path = widget.block.path;
    if (path == null) return null;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      final bytes = await widget.loadImage(path);
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width;
      final height = descriptor.height;
      if (width <= 0 ||
          height <= 0 ||
          width * height > EpubLimits.maxImagePixels) {
        return null;
      }
      return (
        bytes: bytes,
        width: width.toDouble(),
        height: height.toDouble(),
      );
    } catch (_) {
      return null; // SVG, ảnh hỏng, định dạng lạ → ô báo bên dưới.
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: FutureBuilder<({Uint8List bytes, double width, double height})?>(
        future: _image,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final image = snapshot.data;
          if (image == null) return _unavailable(context);
          return LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(constraints.maxWidth, image.width);
              final pixels =
                  (width * MediaQuery.devicePixelRatioOf(context)).round();
              return Center(
                child: SizedBox(
                  width: width,
                  child: AspectRatio(
                    aspectRatio: image.width / image.height,
                    child: Image.memory(
                      image.bytes,
                      fit: BoxFit.contain,
                      cacheWidth: math.max(
                        1,
                        math.min(pixels, image.width.toInt()),
                      ),
                      semanticLabel:
                          widget.block.alt.isEmpty ? null : widget.block.alt,
                      excludeFromSemantics: widget.block.alt.isEmpty,
                      errorBuilder: (context, _, __) => _unavailable(context),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _unavailable(BuildContext context) {
    final alt = widget.block.alt;
    return SelectionContainer.disabled(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderStrong),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.broken_image_outlined,
              color: AppColors.textMuted,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: material.Text(
                alt.isEmpty
                    ? context.uiText('Không hiển thị được ảnh này.')
                    : '${context.uiText('Không hiển thị được ảnh này.')} $alt',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
