// lib/screens/read_mode/sheets/line_edit_sheet.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../providers/text_provider.dart';
import '../../../core/theme/tab_palette.dart';
class LineEditSheet {
  LineEditSheet._();

  static void show(BuildContext context, int lineIndex) {
    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<TextProvider>(),
        child: _LineEditSheet(lineIndex: lineIndex),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SHEET WIDGET
// ═══════════════════════════════════════════════════════════════

class _LineEditSheet extends StatefulWidget {
  final int lineIndex;
  const _LineEditSheet({required this.lineIndex});

  @override
  State<_LineEditSheet> createState() => _LineEditSheetState();
}

class _LineEditSheetState extends State<_LineEditSheet> {
  late TextEditingController _contentCtrl;
  late TextEditingController _translationCtrl;
  late FocusNode _contentFocus;
  late FocusNode _translationFocus;

  bool _isDirty = false;

  @override
  void initState() {
    super.initState();
    final tp = context.read<TextProvider>();
    // Guard check index
    if (widget.lineIndex < 0 || widget.lineIndex >= tp.lines.length) {
      return;
    }
    final line = tp.lines[widget.lineIndex];

    _contentCtrl = TextEditingController(text: line.content);
    _translationCtrl = TextEditingController(text: line.translation ?? '');
    _contentFocus = FocusNode();
    _translationFocus = FocusNode();

    _contentCtrl.addListener(() => setState(() => _isDirty = true));
    _translationCtrl.addListener(() => setState(() => _isDirty = true));

    // Auto focus
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _contentFocus.requestFocus();
        // Đặt cursor cuối dòng
        _contentCtrl.selection = TextSelection.collapsed(
          offset: _contentCtrl.text.length,
        );
      }
    });
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    _translationCtrl.dispose();
    _contentFocus.dispose();
    _translationFocus.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────
  // SAVE: cập nhật dòng hiện tại trong TextProvider
  // ─────────────────────────────────────────────────────────

  void _save() {
    final tp = context.read<TextProvider>();
    final contentText = _contentCtrl.text;
    final translationText = _translationCtrl.text.trim();

    // Tách theo newline trong ô content
    final contentLines = contentText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final translationLines = translationText.isEmpty
        ? <String>[]
        : translationText.split('\n').map((l) => l.trim()).toList();

    if (contentLines.isEmpty) {
      // Xóa dòng nếu content trống
      tp.deleteLine(widget.lineIndex);
    } else if (contentLines.length == 1) {
      // Sửa dòng hiện tại
      tp.editLine(
        index: widget.lineIndex,
        content: contentLines.first,
        translation: translationLines.isEmpty ? null : translationLines.first,
      );
    } else {
      // Nhiều dòng → replace dòng hiện tại + chèn thêm
      tp.splitLine(
        index: widget.lineIndex,
        contentLines: contentLines,
        translationLines: translationLines,
      );
    }

    Navigator.pop(context);

    SafeHaptics.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 16),
            const SizedBox(width: 8),
            Text(context.uiText(contentLines.length > 1
                ? context.uiText('Đã tách thành ${contentLines.length} dòng')
                : 'Đã lưu chỉnh sửa')),
          ],
        ),
        backgroundColor: const Color(0xFF2A2A3E),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    if (widget.lineIndex >= tp.lines.length) return const SizedBox.shrink();

    final line = tp.lines[widget.lineIndex];
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF16162A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: TabPalette.read.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      context.uiText('Dòng ${widget.lineIndex + 1}'),
                      style: TextStyle(
                        fontSize: 11,
                        color: TabPalette.read.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (line.startTime != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      _formatDuration(line.startTime!),
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                  ],
                  const Spacer(),
                  // IN4-36: XÓA KHÔNG còn nằm cạnh nút đóng X ở header
                  // (người dùng dễ bấm nhầm Xóa khi chỉ muốn đóng bảng).
                  // Nút Xóa chuyển xuống hàng nút dưới, GÓC TRÁI, cách xa
                  // mọi nút đóng/huỷ — và vẫn có dialog xác nhận.
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child:
                        const Icon(Icons.close, size: 18, color: Colors.grey),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // ── Field: Văn bản gốc ───────────────────────────
              const _FieldLabel(
                icon: Icons.article_outlined,
                label: 'Văn bản gốc',
                hint: 'Enter để tách dòng mới',
                color: Colors.white70,
              ),
              const SizedBox(height: 6),
              _EditField(
                controller: _contentCtrl,
                focusNode: _contentFocus,
                nextFocus: _translationFocus,
                hintText: context.uiText('Nhập nội dung dòng...'),
                accentColor: TabPalette.read.color,
              ),

              const SizedBox(height: 12),

              // ── Field: Bản dịch ──────────────────────────────
              const _FieldLabel(
                icon: Icons.translate,
                label: 'Bản dịch',
                hint: 'Tuỳ chọn · Enter để tách theo dòng gốc',
                color: AppColors.success,
              ),
              const SizedBox(height: 6),
              _EditField(
                controller: _translationCtrl,
                focusNode: _translationFocus,
                hintText: context.uiText('Nhập bản dịch... (bỏ trống nếu không cần)'),
                accentColor: AppColors.success,
              ),

              const SizedBox(height: 6),

              // ── Hint ─────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 13, color: Colors.grey[600]),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Nhấn Enter trong ô để tách thành nhiều dòng. '
                        'Bản dịch sẽ ghép theo thứ tự dòng tương ứng.',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ── Buttons ──────────────────────────────────────
              // IN4-36: Xóa dòng ở GÓC TRÁI (harmful action tách riêng),
              // cách xa nút đóng X (header) và nút Huỷ/Lưu (bên phải).
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _confirmDelete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: BorderSide(
                            color: Colors.red.withValues(alpha: 0.45)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Xoá dòng'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey,
                        side: BorderSide(color: AppColors.textMuted!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Huỷ'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _isDirty ? _save : null,
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Lưu'),
                      style: FilledButton.styleFrom(
                        backgroundColor: TabPalette.read.color,
                        disabledBackgroundColor: AppColors.textMuted,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Confirm delete
  // ─────────────────────────────────────────────────────────

  // IN4-36: nút Xóa đã tách xa nút đóng — đây là LỚP PHÒNG THỦ thứ hai:
  // xác nhận hiển thị rõ nội dung dòng + cảnh báo không hoàn tác được.
  void _confirmDelete() {
    final preview = _contentCtrl.text.trim();
    showAppGlassDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppSurfaceTone.modal,
        title: const Text('Xoá dòng?',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('"${preview.isEmpty ? '…' : preview.substring(0, preview.length.clamp(0, 80))}${preview.length > 80 ? '…' : ''}"'),
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 16, color: Colors.orange),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText('Hành động này không thể hoàn tác.'),
                    style:
                        const TextStyle(color: Colors.orange, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Nút an toàn (Huỷ) ở bên PHẢI cuối = vị trí "mặc định" — giảm
          // nguy cơ bấm nhầm xoá khi vội.
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context); // đóng dialog
              context.read<TextProvider>().deleteLine(widget.lineIndex);
              Navigator.pop(context); // đóng sheet
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Xoá dòng'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

// ═══════════════════════════════════════════════════════════════
// Sub-widgets
// ═══════════════════════════════════════════════════════════════

class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final Color color;

  const _FieldLabel({
    required this.icon,
    required this.label,
    required this.hint,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          hint,
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
      ],
    );
  }
}

class _EditField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? nextFocus;
  final String hintText;
  final Color accentColor;

  const _EditField({
    required this.controller,
    required this.focusNode,
    this.nextFocus,
    required this.hintText,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        // Cho phép multiline – Enter tạo newline thật
        maxLines: null,
        minLines: 2,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          height: 1.6,
        ),
        decoration: InputDecoration(
          hintText: context.uiText(hintText),
          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        onSubmitted: (_) {
          // Tab/Done → chuyển sang field tiếp theo nếu có
          if (nextFocus != null) {
            FocusScope.of(context).requestFocus(nextFocus);
          }
        },
      ),
    );
  }
}
