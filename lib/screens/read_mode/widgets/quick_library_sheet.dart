// lib/screens/read_mode/widgets/quick_library_sheet.dart
//
// Bottom sheet thu gọn — hiện 5 file gần nhất
// Bấm vào file → load ngay, đóng sheet
// Bấm "Xem tất cả" → TextProvider.clearText() → về ReadLibraryScreen

import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../features/epub_reader/epub_models.dart';
import '../../../features/epub_reader/epub_reader_screen.dart';
import '../../../features/epub_reader/widgets/epub_open_messages.dart';
import '../../../features/pdf_reader/pdf_reader_screen.dart';
import '../../../features/pdf_reader/services/pdf_open_preflight.dart';
import '../../../features/pdf_reader/widgets/pdf_open_messages.dart';
import '../../../providers/text_provider.dart';
import '../../../services/text_library_service.dart';
import '../../../services/text_source_loader.dart';
import '../models/recent_file.dart';
import '../services/recent_files_service.dart';
import 'cloud_picker_sheet.dart';
import 'library_screen.dart';
import '../../../core/theme/tab_palette.dart';
class QuickLibrarySheet extends StatefulWidget {
  const QuickLibrarySheet({super.key});

  /// Hiện sheet — dùng static helper
  static Future<void> show(BuildContext context) {
    return showAppGlassModalSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const QuickLibrarySheet(),
    );
  }

  @override
  State<QuickLibrarySheet> createState() => _QuickLibrarySheetState();
}

class _QuickLibrarySheetState extends State<QuickLibrarySheet> {
  final _service = RecentFilesService();
  List<RecentFile> _files = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await _service.getAll();
    if (!mounted) return;
    setState(() {
      // Chỉ lấy 5 file gần nhất
      _files = all.take(5).toList();
      _isLoading = false;
    });
  }

  // ── Mở file ─────────────────────────────────────────────────
  Future<void> _openFile(RecentFile file) async {
    // Lưu refs trước khi đóng sheet. Sau khi pop, State của sheet có thể bị
    // dispose trong lúc Firestore còn đang tải; TextProvider vẫn sống cùng app
    // nên không được dùng `mounted` để quyết định có nạp tài liệu hay không.
    final tp = context.read<TextProvider>();
    final nav = Navigator.of(context);

    // QuickLibrarySheet chỉ là lớp phủ. Đóng đúng một route — pop lần thứ hai
    // sẽ pop luôn MainShell và tạo ra màn hình đen khi mở file Cloud.
    nav.pop();

    switch (file.type) {
      case RecentFileType.localText:
        if (file.localPath == null) return;
        final loaded = await tp.loadTextFile(file.localPath!, title: file.title);
        if (!loaded || !tp.hasLyrics) {
          if (nav.mounted) {
            ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(
              SnackBar(
                content: Text(tp.lastLoadError ?? TextSourceLoader.openFailedHint),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(
            lastOpened: DateTime.now(),
            totalLines: tp.lines.length,
          ),
        );
        break;

      case RecentFileType.localPdf:
        if (file.localPath == null) return;
        // AUDIT-1.21.0 #4: cùng preflight với thư viện «Gần đây» — quick sheet
        // cũng lưu path cache có thể đã bị dọn (FPDF_ER_FILE:2).
        final check = inspectPdfForOpen(file.localPath!);
        if (!check.canOpen) {
          final messenger = ScaffoldMessenger.maybeOf(nav.context);
          messenger?.showSnackBar(SnackBar(
            content: Text(pdfOpenIssueMessage(nav.context, check.issue)),
            behavior: SnackBarBehavior.floating,
          ));
          await _service.remove(file.id);
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(lastOpened: DateTime.now()),
        );
        if (!nav.mounted) return;
        nav.push(MaterialPageRoute(
          builder: (_) => PdfReaderScreen(pdfPath: file.localPath!),
        ));
        break;

      case RecentFileType.localEpub:
        if (file.localPath == null) return;
        if (!File(file.localPath!).existsSync()) {
          ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(SnackBar(
            content: Text(epubIssueMessage(nav.context, EpubIssue.missing)),
            behavior: SnackBarBehavior.floating,
          ));
          await _service.remove(file.id);
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(lastOpened: DateTime.now()),
        );
        if (!nav.mounted) return;
        unawaited(nav.push(EpubReaderScreen.route(file.localPath!)));
        break;

      case RecentFileType.cloud:
        final cloudId = file.cloudId;
        if (cloudId == null || cloudId.isEmpty) return;

        try {
          // Load trực tiếp từ Firestore theo id đã lưu trong RecentFile.
          final entry = await TextLibraryService().getById(cloudId);
          if (entry == null) {
            // Entry bị xóa khỏi cloud → mở picker trên Navigator còn sống.
            if (nav.mounted) {
              await CloudPickerSheet.show(nav.context);
            }
            return;
          }

          tp.loadFromString(
            entry.content,
            title: entry.title,
            sourceType: TextSourceType.cloud,
            cloudId: entry.id,
            category: entry.category,
          );

          // Giữ lại bản dịch đã lưu của tài liệu Cloud nếu có.
          try {
            final targetLang = tp.translationTargetLanguage.translationCode;
            final saved = entry.getTranslationsForLang(targetLang);
            if (saved != null &&
                saved.any((translation) => translation.trim().isNotEmpty)) {
              tp.applySavedTranslations(saved, targetLang);
            }
          } catch (e) {
            debugPrint('⚠️ Cloud translation restore error: $e');
          }

          await _service.addOrUpdate(
            file.copyWith(
              lastOpened: DateTime.now(),
              totalLines: entry.lineCount,
            ),
          );
        } catch (e, st) {
          debugPrint('❌ QuickLibrarySheet cloud open error: $e\n$st');
          if (nav.mounted) {
            ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(
              SnackBar(content: Text(context.uiText('Lỗi mở Cloud: $e'))),
            );
          }
        }
        break;
    }
  }

  // ── Về thư viện đầy đủ (không xóa văn bản đang đọc — ADR-0054) ──
  void _openFullLibrary() {
    final nav = Navigator.of(context);
    nav.pop(); // đóng sheet
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ReadLibraryScreen(showBackButton: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      // GLASS-SYNC-001: khung kính Sara (nền đại dương + vân jade)
      // khi bật gương; tắt gương ⇒ nền đặc y như trước.
      layer: AppGlassLayer.sheet,
      solidColor: AppSurfaceTone.modal,
      borderRadius: const BorderRadius.vertical(
          top: Radius.circular(22)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHandle(),
            _buildHeader(),
            const Divider(color: Colors.white12, height: 1),
            _buildBody(),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  // ── Handle bar ───────────────────────────────────────────────
  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  // ── Header ───────────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
      child: Row(
        children: [
          const Text(
            '📚',
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đổi tài liệu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Gần đây nhất',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // Nút đóng
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.close,
                color: Colors.white54,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────
  Widget _buildBody() {
    if (_isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: CircularProgressIndicator(
            color: TabPalette.read.color,
            strokeWidth: 2,
          ),
        ),
      );
    }

    if (_files.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Icon(
              Icons.library_books_outlined,
              color: Colors.white.withValues(alpha: 0.2),
              size: 40,
            ),
            const SizedBox(height: 10),
            Text(
              'Chưa có tài liệu nào',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _files.length,
      separatorBuilder: (_, __) => const Divider(
        color: Colors.white10,
        height: 1,
        indent: 72,
      ),
      itemBuilder: (_, i) => _QuickFileRow(
        file: _files[i],
        onTap: () => _openFile(_files[i]),
      ),
    );
  }

  // ── Footer ───────────────────────────────────────────────────
  Widget _buildFooter() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            // ── Xem tất cả ───────────────────────
            Expanded(
              child: GestureDetector(
                onTap: _openFullLibrary,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: Color(0xFF1565C0).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Color(0xFF1565C0).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.grid_view_rounded,
                        color: TabPalette.read.color,
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Xem tất cả',
                        style: TextStyle(
                          color: TabPalette.read.color,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Quick File Row ────────────────────────────────────────────
class _QuickFileRow extends StatelessWidget {
  final RecentFile file;
  final VoidCallback onTap;

  const _QuickFileRow({
    required this.file,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        SafeHaptics.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            // ── Emoji thumbnail ───────────────────
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  file.thumbnailEmoji ?? file.typeEmoji,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // ── Info ──────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      // Type badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: _typeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          file.typeLabel,
                          style: TextStyle(
                            color: _typeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Progress text
                      Text(
                        context.uiText(file.progressText),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── Progress indicator ────────────────
            if (file.totalLines > 0) ...[
              const SizedBox(width: 10),
              _CircularProgress(value: file.readProgress),
            ],

            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 16,
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ],
        ),
      ),
    );
  }

  List<Color> get _gradientColors {
    switch (file.type) {
      case RecentFileType.localPdf:
        return [const Color(0xFF7B1818), const Color(0xFFBF3030)];
      case RecentFileType.localEpub:
        return [AppColors.glassOceanMid, TabPalette.read.color];
      case RecentFileType.cloud:
        return [const Color(0xFF0D3060), const Color(0xFF1565C0)];
      case RecentFileType.localText:
        return [const Color(0xFF13472E), const Color(0xFF27AE60)];
    }
  }

  Color get _typeColor {
    switch (file.type) {
      case RecentFileType.localPdf:
        return AppColors.danger;
      case RecentFileType.localEpub:
        return TabPalette.read.color;
      case RecentFileType.cloud:
        return TabPalette.read.color;
      case RecentFileType.localText:
        return AppColors.success;
    }
  }
}

// ── Circular Progress ─────────────────────────────────────────
class _CircularProgress extends StatelessWidget {
  final double value;
  const _CircularProgress({required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: value.clamp(0.0, 1.0),
            strokeWidth: 2.5,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation<Color>(_progressColor),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text(
                context.uiText('${(value * 100).round()}%'),
                style: TextStyle(
                  color: _progressColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color get _progressColor {
    if (value >= 1.0) return Colors.green;
    if (value > 0.5) return TabPalette.read.color;
    if (value > 0) return AppColors.warning;
    return Colors.white38;
  }
}
