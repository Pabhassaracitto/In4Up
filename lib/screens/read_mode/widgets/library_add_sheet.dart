// lib/screens/read_mode/widgets/library_add_sheet.dart
//
// READ-IMPORT-001 (PLAN-056 · ADR-0054) — một nơi nhập tài liệu duy nhất.
// READ-IMPORT-002 (owner 2026-11-24) — sửa lỗi "mất lựa chọn".
//
// ── Vấn đề ────────────────────────────────────────────────────────────────
// text_library_drawer.dart có TÁM lựa chọn nhập (chọn tệp · thư viện đọc ·
// dán tay · quét ảnh · YouTube · mở PDF · lưu mới lên Cloud · cập nhật Cloud),
// nhưng sheet này chỉ có BỐN. Bốn chức năng vẫn tồn tại trong app — chỉ là bị
// chôn ở drawer, nên người dùng cảm thấy "trước có nhiều lựa chọn, giờ tìm
// không thấy". Đó không phải mất tính năng, mà là mất ĐƯỜNG TỚI.
//
// ── Cách sửa: phân tầng theo tần suất, không phải danh sách 8 dòng ────────
// Tám lựa chọn ngang hàng là một danh sách, không phải thiết kế: mắt không
// biết bắt đầu từ đâu, và mục dùng hằng ngày bị chìm ngang mục dùng thưa.
//
//   Hàng 1–2 (4 ô LỚN) : Chọn tệp · Quét ảnh · Dán tay · Cloud
//   "Nguồn khác" (gập) : YouTube · Lưu mới lên Cloud · Cập nhật Cloud
//
// Bốn ô lớn đủ rộng để chạm chính xác; phần gập vẫn TÌM THẤY được (không bị
// chôn như trước). Cùng khuôn Apple Files: "Browse" lớn, phần phụ gọn.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/tab_accent.dart';
import '../../../core/theme/tab_palette.dart';
class LibraryAddSheet extends StatefulWidget {
  final VoidCallback onAddManualText;
  final VoidCallback onPickLocalText;
  final VoidCallback onPickPdf;
  final VoidCallback onOpenCloud;

  /// READ-IMPORT-002 — ba đường trước đây bị chôn trong drawer.
  final VoidCallback? onScanOcr;
  final VoidCallback? onOpenYoutube;
  final VoidCallback? onSaveToCloud;
  final VoidCallback? onUpdateCloud;

  const LibraryAddSheet({
    super.key,
    required this.onAddManualText,
    required this.onPickLocalText,
    required this.onPickPdf,
    required this.onOpenCloud,
    this.onScanOcr,
    this.onOpenYoutube,
    this.onSaveToCloud,
    this.onUpdateCloud,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onAddManualText,
    required VoidCallback onPickLocalText,
    required VoidCallback onPickPdf,
    required VoidCallback onOpenCloud,
    VoidCallback? onScanOcr,
    VoidCallback? onOpenYoutube,
    VoidCallback? onSaveToCloud,
    VoidCallback? onUpdateCloud,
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
        onScanOcr: onScanOcr,
        onOpenYoutube: onOpenYoutube,
        onSaveToCloud: onSaveToCloud,
        onUpdateCloud: onUpdateCloud,
      ),
    );
  }

  @override
  State<LibraryAddSheet> createState() => _LibraryAddSheetState();
}

class _LibraryAddSheetState extends State<LibraryAddSheet> {
  /// Phần phụ mặc định GẬP: giữ sheet ngắn để bốn ô chính không bị đẩy khỏi
  /// tầm mắt. Người dùng mở ra khi cần — và vì nó ở ngay đó, họ biết nó tồn
  /// tại (khác với bị chôn trong drawer).
  bool _showMore = false;

  @override
  Widget build(BuildContext context) {
    final more = <_AddSource>[
      if (widget.onOpenYoutube != null)
        _AddSource(
          icon: Icons.play_circle_fill_rounded,
          label: 'YouTube',
          description: context.uiText('Học nghe qua video có phụ đề'),
          color: AppColors.danger,
          onTap: widget.onOpenYoutube!,
        ),
      if (widget.onSaveToCloud != null)
        _AddSource(
          icon: Icons.cloud_upload_outlined,
          label: context.uiText('Lưu mới lên Cloud'),
          description: context.uiText('Đưa văn bản đang mở lên Cloud'),
          color: TabPalette.read.color,
          onTap: widget.onSaveToCloud!,
        ),
      if (widget.onUpdateCloud != null)
        _AddSource(
          icon: Icons.cloud_sync_outlined,
          label: context.uiText('Cập nhật Cloud'),
          description: context.uiText('Ghi đè bản trên Cloud bằng bản đang mở'),
          color: const Color(0xFF7E57C2),
          onTap: widget.onUpdateCloud!,
        ),
    ];

    final primary = <_AddSource>[
      _AddSource(
        icon: Icons.upload_file_rounded,
        label: context.uiText('Chọn tệp'),
        description: 'PDF · EPUB · DOCX · TXT · MD · SRT · LRC',
        color: AppColors.success,
        onTap: widget.onPickLocalText,
      ),
      if (widget.onScanOcr != null)
        _AddSource(
          icon: Icons.document_scanner_rounded,
          label: context.uiText('Quét ảnh'),
          description: context.uiText('Chụp trang sách → chữ để học'),
          color: const Color(0xFF66BB6A),
          onTap: widget.onScanOcr!,
        ),
      _AddSource(
        icon: Icons.edit_note_rounded,
        label: context.uiText('Dán tay'),
        description: context.uiText('Dán hoặc gõ trực tiếp'),
        color: AppColors.warning,
        onTap: widget.onAddManualText,
      ),
      _AddSource(
        icon: Icons.cloud_download_rounded,
        label: context.uiText('Cloud'),
        description: context.uiText('Văn bản đã lưu trên Cloud'),
        color: TabPalette.read.color,
        onTap: widget.onOpenCloud,
      ),
    ];

    return AppleGlassSurface(
      layer: AppGlassLayer.sheet,
      solidColor: AppSurfaceTone.modal,
      accentTint: TabAccentScope.surfaceTintOf(context),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(
                      Icons.add_circle_outline,
                      color: TabAccentScope.surfaceTintOf(context),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.uiText('Thêm tài liệu'),
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _PrimaryGrid(sources: primary, onTap: _run),
                // PDF là biến thể của "Chọn tệp", không phải ô thứ năm: đặt
                // thành một dòng chữ nhỏ ngay dưới để không cạnh tranh.
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _run(
                      _AddSource(
                        icon: Icons.picture_as_pdf_rounded,
                        label: context.uiText('Chỉ mở PDF'),
                        onTap: widget.onPickPdf,
                      ),
                    ),
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                    label: Text(
                      context.uiText('Chỉ mở PDF'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white60,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                  ),
                ),
                if (more.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  _MoreSources(
                    expanded: _showMore,
                    sources: more,
                    onToggle: () {
                      SafeHaptics.selectionClick();
                      setState(() => _showMore = !_showMore);
                    },
                    onTap: _run,
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Đóng sheet TRƯỚC, rồi mới chạy hành động: hành động có thể mở màn khác
  /// hoặc một sheet khác — để sheet này nằm trên cùng thì hai lớp chồng nhau
  /// và người dùng phải bấm back hai lần.
  void _run(_AddSource source) {
    // Pop TRƯỚC khi chạy (không await ở giữa): hành động có thể mở màn khác
    // hoặc sheet khác — nếu để sheet này nằm trên, người dùng phải back 2 lần
    // và hai lớp kính chồng nhau. Vì callback nhận `context` của *màn cha*
    // (đã truyền vào từ `LibraryScreen`), nó vẫn mounted sau khi sheet đóng.
    Navigator.of(context).maybePop();
    source.onTap();
  }
}

/// Một nguồn nhập — dữ liệu thuần, không phụ thuộc cách bày trí.
class _AddSource {
  final IconData icon;
  final String label;
  final String? description;
  final Color? color;
  final VoidCallback onTap;

  const _AddSource({
    required this.icon,
    required this.label,
    this.description,
    this.color,
    required this.onTap,
  });
}

/// Lưới 2×2 ô lớn cho bốn nguồn chính.
class _PrimaryGrid extends StatelessWidget {
  const _PrimaryGrid({required this.sources, required this.onTap});

  final List<_AddSource> sources;
  final void Function(_AddSource) onTap;

  @override
  Widget build(BuildContext context) {
    const spacing = 10.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final source in sources)
              SizedBox(
                width: width,
                child: _PrimaryTile(source: source, onTap: () => onTap(source)),
              ),
          ],
        );
      },
    );
  }
}

class _PrimaryTile extends StatelessWidget {
  const _PrimaryTile({required this.source, required this.onTap});

  final _AddSource source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = source.color ?? TabAccentScope.surfaceTintOf(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(source.icon, color: accent, size: 24),
              const SizedBox(height: 10),
              Text(
                source.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ivory,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (source.description != null) ...[
                const SizedBox(height: 2),
                Text(
                  source.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Phần «Nguồn khác» — gập mặc định, mở ra vẫn TÌM THẤY (không bị chôn).
class _MoreSources extends StatelessWidget {
  const _MoreSources({
    required this.expanded,
    required this.sources,
    required this.onToggle,
    required this.onTap,
  });

  final bool expanded;
  final List<_AddSource> sources;
  final VoidCallback onToggle;
  final void Function(_AddSource) onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Row(
              children: [
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Colors.white54,
                ),
                const SizedBox(width: 4),
                Text(
                  context.uiText('Nguồn khác'),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${sources.length}',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          for (final source in sources)
            _OptionTile(source: source, onTap: () => onTap(source)),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.source, required this.onTap});

  final _AddSource source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = source.color ?? TabAccentScope.surfaceTintOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
            ),
            child: Row(
              children: [
                Icon(source.icon, color: accent, size: 20),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        source.label,
                        style: const TextStyle(
                          color: AppColors.ivory,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (source.description != null)
                        Text(
                          source.description!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 16, color: Colors.white24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
