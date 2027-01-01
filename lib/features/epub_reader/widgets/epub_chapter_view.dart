// lib/features/epub_reader/widgets/epub_chapter_view.dart
//
// READER-EPUB-001 — Vùng đọc cuộn dọc của một chương + chọn chữ.
//
// Màn đọc dựng lại widget này (key mới) mỗi lần đổi chương, nhảy neo hoặc đổi
// cỡ chữ, nên vị trí ban đầu luôn đi qua `initialScrollIndex`: không có bước
// «mở từ đầu rồi nhảy» gây nháy.

import 'dart:math' as math;

import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../epub_models.dart';
import 'epub_block_view.dart';

/// Khối đầu còn thấy, mép trên của nó, và đã thấy hết cuối chương chưa.
typedef EpubPositionCallback = void Function(
  int block,
  double alignment,
  bool atEnd,
);

class EpubChapterView extends StatefulWidget {
  const EpubChapterView({
    super.key,
    required this.content,
    required this.initialBlock,
    required this.initialAlignment,
    required this.textScale,
    required this.loadImage,
    required this.onPosition,
    required this.onLink,
    required this.onLookup,
    required this.onSave,
    this.onNextChapter,
  });

  final EpubChapterContent content;
  final int initialBlock;
  final double initialAlignment;
  final double textScale;
  final EpubImageLoader loadImage;
  final EpubPositionCallback onPosition;
  final ValueChanged<EpubLinkTarget> onLink;
  final ValueChanged<String> onLookup;
  final ValueChanged<String> onSave;

  /// null ở chương cuối.
  final VoidCallback? onNextChapter;

  @override
  State<EpubChapterView> createState() => _EpubChapterViewState();
}

class _EpubChapterViewState extends State<EpubChapterView> {
  /// Trùng giới hạn tra cứu của màn Từ điển.
  static const int _maxLookupChars = 256;

  final ItemPositionsListener _positions = ItemPositionsListener.create();
  String _selected = '';

  @override
  void initState() {
    super.initState();
    _positions.itemPositions.addListener(_reportPosition);
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_reportPosition);
    super.dispose();
  }

  void _reportPosition() {
    ItemPosition? first;
    var atEnd = false;
    for (final item in _positions.itemPositions.value) {
      if (item.itemTrailingEdge > 0 &&
          (first == null || item.index < first.index)) {
        first = item;
      }
      if (item.index == widget.content.blocks.length &&
          item.itemLeadingEdge < 1) {
        atEnd = true;
      }
    }
    if (first == null) return;
    widget.onPosition(
      math.min(first.index, math.max(0, widget.content.blocks.length - 1)),
      first.itemLeadingEdge,
      atEnd,
    );
  }

  void _onSelectionChanged(SelectedContent? content) =>
      _selected = content?.plainText.trim() ?? '';

  Widget _selectionMenu(BuildContext context, SelectableRegionState region) {
    final text = _selected;
    void act(ValueChanged<String> action) {
      region.hideToolbar();
      action(text);
    }

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: region.contextMenuAnchors,
      buttonItems: <ContextMenuButtonItem>[
        if (text.isNotEmpty && text.length <= _maxLookupChars)
          ContextMenuButtonItem(
            label: context.uiText('Tra từ điển'),
            onPressed: () => act(widget.onLookup),
          ),
        if (text.isNotEmpty)
          ContextMenuButtonItem(
            label: context.uiText('Lưu từ'),
            onPressed: () => act(widget.onSave),
          ),
        ...region.contextMenuButtonItems,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final blocks = widget.content.blocks;
    return SelectionArea(
      onSelectionChanged: _onSelectionChanged,
      contextMenuBuilder: _selectionMenu,
      child: ScrollablePositionedList.builder(
        itemCount: blocks.length + 1,
        initialScrollIndex: math.min(widget.initialBlock, blocks.length),
        initialAlignment: widget.initialAlignment,
        itemPositionsListener: _positions,
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemBuilder: (context, index) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: index < blocks.length
                  ? EpubBlockView(
                      block: blocks[index],
                      textScale: widget.textScale,
                      onLink: widget.onLink,
                      loadImage: widget.loadImage,
                    )
                  : _footer(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final next = widget.onNextChapter;
    return SelectionContainer.disabled(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            if (widget.content.blocks.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: Text(
                  'Chương này không có nội dung hiển thị được.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                ),
              ),
            if (next != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: TabPalette.read.color,
                  foregroundColor: AppColors.bgBase,
                  minimumSize: const Size(160, 48),
                ),
                onPressed: next,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Chương sau'),
              )
            else
              const Text(
                'Đã đọc xong',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
          ],
        ),
      ),
    );
  }
}
