// lib/features/ocr/ocr_source_sheet.dart
//
// Sheet chọn nguồn ảnh cho OCR (ADR-0009 · KANBAN OCR-001).
//
// Chỉ hiện nguồn KHẢ DỤNG theo nền tảng:
// - Document Scanner: CHỈ Android (Google Beta, phát qua Play services,
//   không cần quyền camera).
// - Chọn ảnh có sẵn: Android + iOS (file_picker — iOS dùng PHPicker nên
//   không cần NSPhotoLibraryUsageDescription).
//
// i18n (rule vàng #5): mọi literal tiếng Việt trong file này đều là giá trị
// `vi` của ARB (đã dịch đủ 26 locale) — shim `Text`/`uiText` tự dịch.
// KHÔNG thêm literal mới chưa phân loại: generator
// tool/generate_legacy_ui_fallbacks.py sẽ fail.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import 'ocr_service.dart';
import '../../core/theme/tab_palette.dart';

class OcrSourceSheet extends StatelessWidget {
  const OcrSourceSheet({super.key});

  /// Mở sheet chọn nguồn. Trả về null nếu user đóng mà không chọn.
  static Future<OcrImageSource?> show(BuildContext context) {
    return showAppGlassModalSheet<OcrImageSource>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const SafeArea(top: false, child: OcrSourceSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sources = OcrService.instance.availableSources;
    return SafeArea(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TabPalette.read.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.document_scanner_outlined,
                      color: TabPalette.read.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Quét ảnh thành văn bản',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.grey[500], size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            for (final source in sources)
              _SourceTile(
                source: source,
                onTap: () => Navigator.of(context).pop(source),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  final OcrImageSource source;
  final VoidCallback onTap;

  const _SourceTile({required this.source, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isScanner = source == OcrImageSource.documentScanner;
    final color = isScanner ? TabPalette.read.color : TabPalette.read.color;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  isScanner
                      ? Icons.photo_camera_outlined
                      : Icons.image_outlined,
                  color: color,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isScanner ? 'Chụp & quét tài liệu' : 'Chọn ảnh có sẵn',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isScanner
                            ? 'Tự dò mép, crop, lọc ảnh · chỉ Android'
                            : 'Ảnh chụp trang sách hoặc ảnh scan',
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 11.5,
                        ),
                      ),
                      if (isScanner)
                        Text(
                          context.uiText(
                            'Tối đa 50 trang · 10–20 trang mỗi lượt theo RAM',
                          ),
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 11.5,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey[600], size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
