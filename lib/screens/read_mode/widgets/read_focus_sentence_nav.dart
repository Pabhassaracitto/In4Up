// lib/screens/read_mode/widgets/read_focus_sentence_nav.dart
//
// AESTHETIC/THUMB-REACH — dải nút chuyển câu của chế độ tập trung.
//
// Trước đây (READ-FOCUS-003): hai `IconButton` «Trước / Sau» nằm **phía trên**
// dòng đang đọc, cạnh chỉ số «3 / 120». Trên tablet cầm hai tay / một tay đều
// phải với ngón cái lên nửa trên màn hình ⇒ «dùng sức», đúng phàn nàn của chủ.
//
// Nay: dải nút nằm ở **đáy vùng đọc** (1/3 dưới — tầm ngón cái), mỗi nút cao
// 56 dp (> sàn 48 dp của Material), nhãn chữ hiện luôn (không phụ thuộc
// tooltip — tooltip không đọc được trên tablet khi tay đang đè).
//
// Widget này KHÔNG đọc Provider nào: nhận số liệu + callback từ ngoài để test
// widget đo được vị trí/kích thước mà không phải dựng cả màn Đọc.

import 'package:flutter/material.dart';

import '../../../core/theme/tab_palette.dart';
import '../services/read_focus_policy.dart';

class ReadFocusSentenceNav extends StatelessWidget {
  const ReadFocusSentenceNav({
    super.key,
    required this.index,
    required this.lineCount,
    required this.onPrevious,
    required this.onNext,
    this.previousLabel = 'Câu trước',
    this.nextLabel = 'Câu sau',
  });

  /// Dòng đang đọc (0-based).
  final int index;

  /// Tổng số dòng — để hiện «3 / 120».
  final int lineCount;

  /// `null` = đang ở đầu/cuối ⇒ nút mờ + không bấm được (không báo lỗi).
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  final String previousLabel;
  final String nextLabel;

  /// Khoá để test đo vị trí thật của hai nút.
  static const Key previousKey = Key('read_focus_nav_previous');
  static const Key nextKey = Key('read_focus_nav_next');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: _FocusNavButton(
              key: previousKey,
              icon: Icons.chevron_left_rounded,
              label: previousLabel,
              onPressed: onPrevious,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '${index + 1} / $lineCount',
              style: TextStyle(
                fontSize: 13,
                color: TabPalette.read.color.withValues(alpha: 0.75),
              ),
            ),
          ),
          Expanded(
            child: _FocusNavButton(
              key: nextKey,
              icon: Icons.chevron_right_rounded,
              label: nextLabel,
              onPressed: onNext,
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusNavButton extends StatelessWidget {
  const _FocusNavButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final accent = TabPalette.read.color;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth : readFocusMinTouchTarget;
        return SizedBox(
          width: width, height: readFocusNavButtonSize,
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              backgroundColor: accent.withValues(alpha: enabled ? 0.10 : 0.04),
              foregroundColor: enabled ? accent : accent.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: accent.withValues(alpha: enabled ? 0.30 : 0.12)),
              ),
              minimumSize: const Size(readFocusMinTouchTarget, readFocusNavButtonSize),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Row(
              children: [
                Icon(icon, size: 22), const SizedBox(width: 6),
                Expanded(child: Text(
                  label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                )),
              ],
            ),
          ),
        );
      },
    );
  }
}
