// lib/features/epub_reader/widgets/epub_reader_sheets.dart
//
// READER-EPUB-001 — Bảng trượt mục lục và cỡ chữ của trình đọc EPUB.

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_palette.dart';

import '../epub_models.dart';

const double _tocRowHeight = 52;

/// Mục lục của sách. Sách không khai mục lục thì liệt kê theo thứ tự chương,
/// kèm câu báo để người dùng không tưởng danh sách bị thiếu tên.
Future<EpubTocEntry?> showEpubTocSheet(
  BuildContext context, {
  required EpubBook book,
  required int currentChapter,
}) {
  final hasToc = book.toc.isNotEmpty;
  final entries = hasToc
      ? book.toc
      : <EpubTocEntry>[
          for (var i = 0; i < book.chapters.length; i++)
            EpubTocEntry(
              title: context.uiText('Chương ${i + 1}'),
              chapterIndex: i,
              depth: 0,
            ),
        ];
  var current = 0;
  for (var i = 0; i < entries.length; i++) {
    if (entries[i].chapterIndex <= currentChapter) current = i;
  }
  // Nhiều mục cùng nằm trong một tệp: đánh dấu mục đầu của chương đang đọc.
  while (current > 0 &&
      entries[current - 1].chapterIndex == entries[current].chapterIndex) {
    current--;
  }

  return showAppGlassModalSheet<EpubTocEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SafeArea(
      top: false,
      child: _TocSheet(entries: entries, current: current, hasToc: hasToc),
    ),
  );
}

class _TocSheet extends StatefulWidget {
  const _TocSheet({
    required this.entries,
    required this.current,
    required this.hasToc,
  });

  final List<EpubTocEntry> entries;
  final int current;
  final bool hasToc;

  @override
  State<_TocSheet> createState() => _TocSheetState();
}

class _TocSheetState extends State<_TocSheet> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset:
        widget.current > 3 ? (widget.current - 3) * _tocRowHeight : 0,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Text(
              'Mục lục',
              style: TextStyle(
                color: AppColors.ivory,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!widget.hasToc)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Tài liệu này không có mục lục',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemExtent: _tocRowHeight,
              itemCount: widget.entries.length,
              itemBuilder: (context, index) => _TocRow(
                entry: widget.entries[index],
                selected: index == widget.current,
                onTap: () => Navigator.pop(context, widget.entries[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TocRow extends StatelessWidget {
  const _TocRow({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final EpubTocEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = TabPalette.read.color;
    return Semantics(
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.only(left: 20.0 + entry.depth * 16, right: 20),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: material.Text(
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? accent : AppColors.ivory,
                  fontSize: entry.depth == 0 ? 15 : 14,
                  height: 1.25,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const double kEpubMinTextScale = 0.8;
const double kEpubMaxTextScale = 2.0;

Future<void> showEpubTextSizeSheet(
  BuildContext context, {
  required double initial,
  required ValueChanged<double> onChanged,
}) {
  var percent = (initial * 100).round();
  return showAppGlassModalSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (_) => SafeArea(
      top: false,
      child: StatefulBuilder(
        builder: (context, setState) {
          void change(int delta) {
            setState(() => percent += delta);
            onChanged(percent / 100);
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Cỡ chữ',
                    style: TextStyle(
                      color: AppColors.ivory,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Giảm cỡ chữ'),
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: percent <= kEpubMinTextScale * 100
                      ? null
                      : () => change(-10),
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 56,
                  child: material.Text(
                    '$percent%',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Tăng cỡ chữ'),
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: percent >= kEpubMaxTextScale * 100
                      ? null
                      : () => change(10),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
