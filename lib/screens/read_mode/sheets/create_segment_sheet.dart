// lib/screens/read_mode/sheets/create_segment_sheet.dart
// PATCH: Thêm IPA + Translation vào sheet hiện có
// Chỉ thay đổi: thêm 2 controller, 2 field trong UI, truyền vào addSegment()

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../providers/text_provider.dart';
import '../../../core/theme/tab_palette.dart';
class CreateSegmentSheet {
  CreateSegmentSheet._();

  static void show(BuildContext context, int lineIndex) =>
      showFromLine(context, lineIndex);

  static void showFromLine(BuildContext context, int lineIndex) {
    SafeHaptics.mediumImpact();
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) =>
          _CreateSegmentContent(startLine: lineIndex, endLine: lineIndex),
    );
  }

  static void showFromRange(BuildContext context, int startLine, int endLine) {
    SafeHaptics.mediumImpact();
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (_) =>
          _CreateSegmentContent(startLine: startLine, endLine: endLine),
    );
  }
}

class _CreateSegmentContent extends StatefulWidget {
  final int startLine;
  final int endLine;
  const _CreateSegmentContent({required this.startLine, required this.endLine});

  @override
  State<_CreateSegmentContent> createState() => _CreateSegmentContentState();
}

class _CreateSegmentContentState extends State<_CreateSegmentContent> {
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();
  final _ipaController = TextEditingController(); // ★ MỚI
  final _translationController = TextEditingController(); // ★ MỚI

  late int _startLine;
  late int _endLine;
  Color _selectedColor = TabPalette.read.color;
  bool _isCreating = false;

  static final List<Color> _colorOptions = [
    TabPalette.read.color,
    AppColors.success,
    AppColors.warning,
    AppColors.danger,
    TabPalette.read.color,
    Color(0xFF00BCD4),
    AppColors.warning,
    Color(0xFFE91E63),
  ];

  @override
  void initState() {
    super.initState();
    _startLine = widget.startLine;
    _endLine = widget.endLine;

    final tp = context.read<TextProvider>();
    // Ưu tiên text đang được chọn
    final selected = tp.selectedText;
    if (selected != null && selected.isNotEmpty) {
      _nameController.text =
          selected.length > 30 ? '${selected.substring(0, 30)}...' : selected;
    } else if (tp.lines.isNotEmpty && _startLine < tp.lines.length) {
      final c = tp.lines[_startLine].content;
      _nameController.text = c.length > 30 ? '${c.substring(0, 30)}...' : c;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    _ipaController.dispose();
    _translationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tp = context.read<TextProvider>();
    final totalLines = tp.lines.length;
    final lineCount = _endLine - _startLine + 1;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _selectedColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Icon(Icons.bookmark_add, color: _selectedColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tạo Segment mới',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      Text(
                          context.uiText('$lineCount dòng (${_startLine + 1} → ${_endLine + 1})'),
                          style:
                              TextStyle(color: Colors.grey[400], fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Tên
            _label('Tên segment'),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: _deco(
                  hint: 'Nhập tên cho segment...', icon: Icons.label_outline),
              maxLength: 50,
            ),

            const SizedBox(height: 12),

            // ★ IPA
            _label('Phiên âm IPA (tùy chọn)'),
            const SizedBox(height: 8),
            TextField(
              controller: _ipaController,
              style: const TextStyle(
                  color: Color(0xFF64B5F6), fontSize: 15, letterSpacing: 0.5),
              decoration: _deco(
                hint: '/ɪnˌlaɪ.tən.mənt/',
                icon: Icons.record_voice_over,
              ).copyWith(
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: TabPalette.read.color, width: 1.5),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ★ Nghĩa
            _label('Nghĩa tiếng Việt (tùy chọn)'),
            const SizedBox(height: 8),
            TextField(
              controller: _translationController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: _deco(
                hint: 'Nhập nghĩa của từ / cụm từ...',
                icon: Icons.translate,
              ).copyWith(
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: AppColors.success, width: 1.5),
                ),
              ),
              maxLines: 2,
              maxLength: 200,
            ),

            const SizedBox(height: 12),

            // Phạm vi dòng
            _label('Phạm vi dòng'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                    child: _lineSelector(
                  label: 'Từ dòng',
                  value: _startLine + 1,
                  onChanged: (v) => setState(() {
                    _startLine = v - 1;
                    if (_startLine > _endLine) _endLine = _startLine;
                  }),
                  min: 1,
                  max: totalLines,
                )),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(Icons.arrow_forward,
                      color: Colors.grey[600], size: 20),
                ),
                Expanded(
                    child: _lineSelector(
                  label: 'Đến dòng',
                  value: _endLine + 1,
                  onChanged: (v) => setState(() {
                    _endLine = v - 1;
                    if (_endLine < _startLine) _startLine = _endLine;
                  }),
                  min: 1,
                  max: totalLines,
                )),
              ],
            ),

            const SizedBox(height: 16),

            // Preview
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(maxHeight: 80),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = _startLine;
                        i <= _endLine && i < tp.lines.length;
                        i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          context.uiText('${i + 1}. ${tp.lines[i].content}'),
                          style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                              height: 1.4),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Màu
            _label('Màu đánh dấu'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _colorOptions.map((color) {
                final isSelected =
                    _selectedColor.toARGB32() == color.toARGB32();
                return GestureDetector(
                  onTap: () {
                    SafeHaptics.selectionClick();
                    setState(() => _selectedColor = color);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: isSelected ? Colors.white : Colors.transparent,
                          width: 3),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                  color: color.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                  spreadRadius: 1)
                            ]
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            // Ghi chú
            _label('Ghi chú (tùy chọn)'),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: _deco(
                  hint: 'Ghi chú về segment này...',
                  icon: Icons.note_alt_outlined),
              maxLines: 2,
              maxLength: 200,
            ),

            const SizedBox(height: 20),

            // Nút tạo
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isCreating ? null : () => _create(context),
                icon: _isCreating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.bookmark_add, size: 20),
                label: Text(_isCreating ? 'Đang tạo...' : 'Tạo Segment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _selectedColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Text(text,
      style: TextStyle(
          color: Colors.grey[300], fontWeight: FontWeight.w600, fontSize: 13));

  InputDecoration _deco({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: context.uiText(hint),
      hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
      prefixIcon: Icon(icon, color: Colors.grey[500], size: 20),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _selectedColor, width: 1.5)),
      counterStyle: TextStyle(color: Colors.grey[600], fontSize: 11),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }

  Widget _lineSelector({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
    required int min,
    required int max,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(children: [
        Text(label, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GestureDetector(
            onTap: value > min
                ? () {
                    SafeHaptics.selectionClick();
                    onChanged(value - 1);
                  }
                : null,
            child: Icon(Icons.remove_circle_outline,
                size: 22,
                color: value > min ? _selectedColor : AppColors.textMuted),
          ),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(context.uiText('$value'),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold))),
          GestureDetector(
            onTap: value < max
                ? () {
                    SafeHaptics.selectionClick();
                    onChanged(value + 1);
                  }
                : null,
            child: Icon(Icons.add_circle_outline,
                size: 22,
                color: value < max ? _selectedColor : AppColors.textMuted),
          ),
        ]),
      ]),
    );
  }

  Future<void> _create(BuildContext context) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Vui lòng nhập tên segment'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.orange,
      ));
      return;
    }

    setState(() => _isCreating = true);
    try {
      final tp = context.read<TextProvider>();
      final content = List.generate(
        (_endLine - _startLine + 1).clamp(0, tp.lines.length - _startLine),
        (i) => tp.lines[_startLine + i].content,
      ).join('\n');

      tp.addSegment(
        name: name,
        content: content,
        startLine: _startLine,
        endLine: _endLine,
        color: _selectedColor,
        ipa: _ipaController.text.trim().isEmpty
            ? null
            : _ipaController.text.trim(), // ★
        translation: _translationController.text.trim().isEmpty
            ? null
            : _translationController.text.trim(), // ★
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      );

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            Icon(Icons.bookmark_added, color: _selectedColor, size: 18),
            const SizedBox(width: 8),
            Text(context.uiText('Đã tạo segment "$name"')),
          ]),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF2A2A3E),
          duration: const Duration(seconds: 2),
        ));
      }
    } catch (e) {
      setState(() => _isCreating = false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.uiText('Lỗi: $e')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red[900],
        ));
      }
    }
  }
}
