// lib/screens/read_mode/widgets/library_add_sheet.dart
//
// READ-IMPORT-001 (PLAN-056 · ADR-0054):
//   - Sửa lỗi lặp 2 mục «Thư viện Cloud» và mất mục «Nhập văn bản» trước đây.
//   - Nút «Chọn tệp từ thiết bị» mở trình chọn tệp thống nhất hỗ trợ đồng thời
//     cả PDF lẫn mọi định dạng văn bản (.pdf · .txt · .docx · .md · .srt · .lrc).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_glass.dart';

class LibraryAddSheet extends StatelessWidget {
  final VoidCallback onAddManualText;
  final VoidCallback onPickLocalText;
  final VoidCallback onPickPdf;
  final VoidCallback onOpenCloud;

  const LibraryAddSheet({
    super.key,
    required this.onAddManualText,
    required this.onPickLocalText,
    required this.onPickPdf,
    required this.onOpenCloud,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onAddManualText,
    required VoidCallback onPickLocalText,
    required VoidCallback onPickPdf,
    required VoidCallback onOpenCloud,
  }) {
    return showAppGlassModalSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => LibraryAddSheet(
        onAddManualText: onAddManualText,
        onPickLocalText: onPickLocalText,
        onPickPdf: onPickPdf,
        onOpenCloud: onOpenCloud,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      // GLASS-SYNC-001: khung kính Sara (nền đại dương + vân jade)
      // khi bật gương; tắt gương ⇒ nền đặc y như trước.
      layer: AppGlassLayer.sheet,
      solidColor: AppColors.surfaceModal,
      borderRadius: const BorderRadius.vertical(
          top: Radius.circular(22)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Title
              const Row(
                children: [
                  Icon(
                    Icons.add_circle_outline,
                    color: Color(0xFF2196F3),
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Thêm tài liệu',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── Option 1: Chọn tệp thống nhất (PDF + Văn bản) ─────
              _OptionTile(
                icon: Icons.upload_file_rounded,
                label: 'Chọn tệp từ thiết bị',
                description: 'PDF · DOCX · TXT · MD · SRT · LRC',
                color: const Color(0xFF4CAF50),
                onTap: () {
                  Navigator.pop(context);
                  onPickLocalText();
                },
              ),
              const SizedBox(height: 10),

              // ── Option 2: Chỉ lọc riêng PDF ───────────────────────
              _OptionTile(
                icon: Icons.picture_as_pdf_rounded,
                label: 'File PDF',
                description: 'Đọc nguyên trang hoặc trích xuất chữ học sâu',
                color: const Color(0xFFEF5350),
                onTap: () {
                  Navigator.pop(context);
                  onPickPdf();
                },
              ),
              const SizedBox(height: 10),

              // ── Option 3: Nhập / dán văn bản trực tiếp ────────────
              _OptionTile(
                icon: Icons.edit_note_rounded,
                label: 'Nhập văn bản',
                description: 'Dán hoặc gõ trực tiếp đoạn văn bản',
                color: const Color(0xFFFF9800),
                onTap: () {
                  Navigator.pop(context);
                  onAddManualText();
                },
              ),
              const SizedBox(height: 10),

              // ── Option 4: Thư viện Cloud ──────────────────────────
              _OptionTile(
                icon: Icons.cloud_download_rounded,
                label: 'Thư viện Cloud',
                description: 'Chọn từ văn bản đã lưu',
                color: const Color(0xFF2196F3),
                onTap: () {
                  Navigator.pop(context);
                  onOpenCloud();
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final Color color;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.description,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        SafeHaptics.selectionClick();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: color.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              // Icon box
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),

              // Text
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              // Arrow
              Icon(
                Icons.chevron_right,
                size: 18,
                color: color.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
