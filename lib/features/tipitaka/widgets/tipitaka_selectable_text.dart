// THƯ-52 (TIPI-TAP-WORDLIST-001) — khối chữ CHỌN ĐƯỢC của reader Tipiṭaka.
//
// Vì sao phải có widget riêng thay vì gọi thẳng `SelectableText`:
//
// 1. **Chạm một từ phải tra từ.** `SelectableText` không có `onTapAt(offset)`;
//    thứ duy nhất mang vị trí ngón tay là `onSelectionChanged` — khi chạm,
//    Flutter đặt con trỏ (selection COLLAPSED) đúng chỗ chạm và mới báo về.
//    Ở đây đổi đúng sự kiện đó thành "chạm vào từ tại offset N".
// 2. **Chọn cụm vẫn phải chạy như cũ.** Kéo/bôi chọn trả `TextSelection` có
//    start≠end → chuyển nguyên cho `onRangeSelected` (sheet hành động cũ).
// 3. **Chạm để BỎ chọn không được mở sheet.** Sau một lần chọn cụm, cú chạm
//    kế tiếp chỉ để dọn selection ⇒ bỏ qua đúng MỘT lần (xem `_suppressTap`).
//    Nếu không có luật này, người đọc đang bôi chọn sẽ bị sheet nhảy ra giữa
//    mặt — đúng kiểu "làm hỏng hành vi tương tác cũ" mà THƯ-52 cấm.
//
// Widget không tự tra từ/không tự lưu: nó chỉ báo vị trí. Quyết định nguồn
// (DPD / từ điển đã cài / chưa có) nằm ở `tipitaka_lookup_target.dart`.
import 'package:flutter/material.dart';

class TipitakaSelectableText extends StatefulWidget {
  const TipitakaSelectableText({
    super.key,
    required this.text,
    required this.style,
    this.onRangeSelected,
    this.onWordTap,
    this.maxLines,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle style;

  /// Bôi/kéo chọn một khoảng (start ≠ end).
  final ValueChanged<TextSelection>? onRangeSelected;

  /// Chạm một điểm trong khối chữ — offset UTF-16 trong [text].
  final ValueChanged<int>? onWordTap;

  final int? maxLines;
  final TextAlign textAlign;

  @override
  State<TipitakaSelectableText> createState() => _TipitakaSelectableTextState();
}

class _TipitakaSelectableTextState extends State<TipitakaSelectableText> {
  /// Đã báo một lần chọn cụm ⇒ cú chạm kế tiếp là để DỌN chọn, không phải
  /// "chạm tra từ". Chỉ chặn đúng một lần để người dùng không phải chạm hai
  /// lần cho mọi từ về sau.
  bool _suppressTap = false;

  void _handleSelectionChanged(TextSelection selection, SelectionChangedCause? cause) {
    if (!selection.isCollapsed) {
      _suppressTap = true;
      widget.onRangeSelected?.call(selection);
      return;
    }
    if (_suppressTap) {
      _suppressTap = false;
      return;
    }
    final onWordTap = widget.onWordTap;
    if (onWordTap == null) return;
    final offset = selection.baseOffset;
    if (offset < 0 || offset > widget.text.length) return;
    onWordTap(offset);
  }

  @override
  Widget build(BuildContext context) {
    final hasHandler =
        widget.onWordTap != null || widget.onRangeSelected != null;
    return SelectableText(
      widget.text,
      style: widget.style,
      maxLines: widget.maxLines,
      textAlign: widget.textAlign,
      // `onSelectionChanged` phải luôn được truyền khi cần bắt chạm: nếu để
      // null, Flutter không báo gì cho ta và "chạm tra từ" im lặng không chạy.
      onSelectionChanged: hasHandler ? _handleSelectionChanged : null,
    );
  }
}
