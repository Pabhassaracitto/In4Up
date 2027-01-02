// lib/screens/read_mode/services/unified_read_import_service.dart
//
// READ-IMPORT-001 (PLAN-056 · ADR-0054) — Cổng nhập tài liệu thống nhất cho
// toàn bộ bề mặt Đọc (ReadLibraryScreen, LibraryAddSheet, Thiết bị,
// TextLibraryDrawer).
//
// Giải quyết 3 lỗi gốc:
//   1. `FilePicker` trước đây tách rời văn bản (`txt, lrc, srt, md, docx, json`)
//      và `pdf` ⇒ người dùng chọn file văn bản thấy `.pdf` bị mờ/khóa.
//   2. Mở file từ Drawer dùng thẳng đường dẫn cache của `file_picker` ⇒ mất
//      file khi hệ điều hành thu hồi bộ nhớ tạm (`FPDF_ER_FILE:2` / `ENOENT`).
//   3. Chọn `.pdf` luôn bị đẩy cứng sang `PdfReaderScreen` thay vì hỏi ý định
//      người học (Đọc nguyên bản trang PDF vs Trích xuất sang Văn bản học sâu).

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../features/docx_reader/docx_open_seam.dart';
import '../../../features/pdf_reader/pdf_reader_screen.dart';
import '../../../features/pdf_reader/services/pdf_open_preflight.dart';
import '../../../features/pdf_reader/services/pdf_text_extractor.dart';
import '../../../features/pdf_reader/services/pdf_text_layer_probe.dart';
import '../../../features/pdf_reader/widgets/pdf_open_messages.dart';
import '../../../providers/text_provider.dart';
import '../../../services/text_source_loader.dart';
import '../models/recent_file.dart';
import '../widgets/pdf_import_intent_sheet.dart';
import 'recent_files_service.dart';
import '../../../core/theme/tab_palette.dart';
/// Danh sách đuôi tệp chuẩn cho trình chọn tài liệu hợp nhất.
const List<String> kUnifiedReadExtensions = <String>[
  'pdf',
  'txt',
  'docx',
  'md',
  'markdown',
  'srt',
  'lrc',
  'json',
];

/// Danh sách đuôi tệp thuần văn bản (khi cần kiểm tra phân nhánh).
const Set<String> kTextOnlyReadExtensions = <String>{
  'txt',
  'docx',
  'md',
  'markdown',
  'srt',
  'lrc',
  'json',
};

/// Chế độ mở mặc định cho tệp PDF khi người dùng chọn «Nhớ lựa chọn này».
enum PdfDefaultOpenIntent {
  /// Luôn hiển thị bảng hỏi ý định mỗi khi nhập PDF mới (mặc định).
  askEveryTime,

  /// Luôn mở nguyên bản trang PDF (`PdfReaderScreen`).
  pdfViewer,

  /// Tự động trích xuất sang Văn bản học sâu (`ReadMode`) nếu có lớp chữ;
  /// nếu PDF là bản chụp scan thì vẫn hiện bảng hỏi để người dùng xác nhận OCR.
  extractToReadMode,
}

/// Kết quả thăm dò nhanh một tệp PDF trước khi hiển thị bảng chọn chế độ.
class PdfImportProbeSummary {
  const PdfImportProbeSummary({
    required this.pageCount,
    required this.textLayerKind,
  });

  final int pageCount;
  final PdfTextLayerKind textLayerKind;

  bool get hasExtractableText => textLayerKind == PdfTextLayerKind.textLayer;
  bool get isScanned => textLayerKind == PdfTextLayerKind.scanned;
}

/// Tùy chọn lưu trong `SharedPreferences` cho hành vi mở PDF mặc định.
class PdfImportPreferenceStore {
  PdfImportPreferenceStore._();

  static const String prefKey = 'in4up_pdf_default_open_intent_v1';

  static Future<PdfDefaultOpenIntent> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefKey);
    return fromStorageKey(raw);
  }

  static Future<void> save(PdfDefaultOpenIntent intent) async {
    final prefs = await SharedPreferences.getInstance();
    if (intent == PdfDefaultOpenIntent.askEveryTime) {
      await prefs.remove(prefKey);
      return;
    }
    await prefs.setString(prefKey, intent.name);
  }

  static PdfDefaultOpenIntent fromStorageKey(String? raw) {
    for (final value in PdfDefaultOpenIntent.values) {
      if (value.name == raw) return value;
    }
    return PdfDefaultOpenIntent.askEveryTime;
  }

  /// Giải quyết hành động thực thi từ tùy chọn đã lưu và kết quả thăm dò PDF.
  ///
  /// Nếu người dùng từng chọn tự động trích xuất văn bản nhưng tệp PDF mới lại
  /// là bản chụp scan (`scanned`), hệ thống trả `null` để hiện bảng hỏi xác
  /// nhận OCR thay vì âm thầm mở sai hoặc thất bại.
  static PdfChosenAction? resolveAutoAction({
    required PdfDefaultOpenIntent savedIntent,
    required PdfTextLayerKind textLayerKind,
  }) {
    switch (savedIntent) {
      case PdfDefaultOpenIntent.askEveryTime:
        return null;
      case PdfDefaultOpenIntent.pdfViewer:
        return PdfChosenAction.openPdfViewer;
      case PdfDefaultOpenIntent.extractToReadMode:
        if (textLayerKind == PdfTextLayerKind.textLayer) {
          return PdfChosenAction.extractToReadMode;
        }
        return null;
    }
  }
}

class UnifiedReadImportService {
  UnifiedReadImportService({
    Future<Directory> Function()? appDocumentsDirOverride,
    RecentFilesService? recentFilesService,
  })  : _appDocumentsDirOverride = appDocumentsDirOverride,
        _recentService = recentFilesService ?? RecentFilesService();

  static final UnifiedReadImportService instance = UnifiedReadImportService();

  final Future<Directory> Function()? _appDocumentsDirOverride;
  final RecentFilesService _recentService;

  /// Phân loại tệp PDF dựa trên đuôi tên tệp hoặc header `%PDF-`.
  static bool isPdfFile(String path, {String? preferredName}) {
    final ext = p.extension(preferredName?.trim().isNotEmpty == true
        ? preferredName!.trim()
        : path).toLowerCase();
    if (ext == '.pdf') return true;
    final check = inspectPdfForOpen(path);
    return check.canOpen;
  }

  /// Sao lưu tệp vào thư mục bền vững của ứng dụng (`in4up_texts` / `in4up_pdfs`)
  /// để tránh mất tệp khi hệ điều hành dọn cache `file_picker`.
  Future<String> persistImportedFile(
    String sourcePath, {
    String? preferredName,
    bool? forcePdfDir,
    bool requireDurableCopy = false,
  }) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists()) {
        if (requireDurableCopy) throw FileSystemException('Import source missing', sourcePath);
        return sourcePath;
      }

      final isPdf =
          forcePdfDir ?? isPdfFile(sourcePath, preferredName: preferredName);
      final subDir = isPdf ? 'in4up_pdfs' : 'in4up_texts';

      final docs = await (_appDocumentsDirOverride?.call() ??
          getApplicationDocumentsDirectory());
      final destDir = Directory(p.join(docs.path, subDir));
      if (!await destDir.exists()) {
        await destDir.create(recursive: true);
      }

      var basename = p.basename(sourcePath);
      final pref = preferredName?.trim();
      if (pref != null && pref.isNotEmpty) {
        if (p.extension(basename).isEmpty && p.extension(pref).isNotEmpty) {
          basename = p.basename(pref);
        } else if (basename != p.basename(pref) &&
            p.extension(pref).isNotEmpty) {
          basename = p.basename(pref);
        }
      }

      const knownExt = <String>{
        '.txt',
        '.lrc',
        '.srt',
        '.md',
        '.markdown',
        '.json',
        '.docx',
        '.pdf',
      };
      final currentExt = p.extension(basename).toLowerCase();
      if (!knownExt.contains(currentExt) && await src.length() >= 4) {
        if (isPdf) {
          basename = '${p.basenameWithoutExtension(basename)}.pdf';
        } else {
          final head = await src.openRead(0, 8).first;
          if (TextSourceLoader.looksLikeZip(head)) {
            basename = '${p.basenameWithoutExtension(basename)}.docx';
          }
        }
      }

      // Tránh tên rỗng hoặc ký tự đường dẫn lạ.
      basename = basename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
      if (basename.isEmpty) {
        basename = isPdf ? 'document.pdf' : 'document.txt';
      }

      final dest = File(p.join(destDir.path, basename));
      if (p.normalize(src.path) == p.normalize(dest.path)) {
        return dest.path;
      }
      await src.copy(dest.path);
      return dest.path;
    } catch (e) {
      debugPrint('[UnifiedReadImport] persistImportedFile failed: $e');
      if (requireDurableCopy) rethrow;
      return sourcePath;
    }
  }

  /// Lưu văn bản đã trích xuất từ PDF thành tệp `.txt` bền vững trong
  /// `in4up_texts/` để danh sách «Gần đây» mở lại tức thì mà không phải trích
  /// xuất lại hàng trăm trang PDF.
  Future<String> saveExtractedPdfText({
    required String pdfPath,
    required String text,
    String? preferredTitle,
  }) async {
    final docs = await (_appDocumentsDirOverride?.call() ??
        getApplicationDocumentsDirectory());
    final destDir = Directory(p.join(docs.path, 'in4up_texts'));
    if (!await destDir.exists()) {
      await destDir.create(recursive: true);
    }
    final rawBase = (preferredTitle?.trim().isNotEmpty == true)
        ? preferredTitle!.trim()
        : p.basenameWithoutExtension(pdfPath);
    final safeBase =
        rawBase.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final fileName =
        '${safeBase.isEmpty ? 'pdf_extracted' : safeBase}.txt';
    final dest = File(p.join(destDir.path, fileName));
    await dest.writeAsString(text, flush: true);
    return dest.path;
  }

  /// Thăm dò nhanh số trang & lớp chữ của PDF (tối đa 5 trang mẫu).
  Future<PdfImportProbeSummary> probePdf(String pdfPath) async {
    PdfDocument? doc;
    try {
      doc = await PdfDocument.openFile(pdfPath);
      final pageCount = doc.pages.length;
      if (pageCount <= 0) {
        return const PdfImportProbeSummary(
          pageCount: 0,
          textLayerKind: PdfTextLayerKind.unknown,
        );
      }
      final sampleIndices = pdfTextLayerProbePages(pageCount);
      final extractor = PdfTextExtractor();
      final samples = <String>[];
      for (final idx in sampleIndices) {
        if (idx < 0 || idx >= pageCount) continue;
        final pageText = await extractor.extractPageText(doc.pages[idx], idx);
        samples.add(pageText);
      }
      return PdfImportProbeSummary(
        pageCount: pageCount,
        textLayerKind: classifyPdfTextLayer(samples),
      );
    } catch (e) {
      debugPrint('[UnifiedReadImport] probePdf error: $e');
      return const PdfImportProbeSummary(
        pageCount: 0,
        textLayerKind: PdfTextLayerKind.unknown,
      );
    } finally {
      await doc?.dispose();
    }
  }

  /// Mở trình chọn tệp thống nhất (hỗ trợ cả PDF lẫn mọi định dạng văn bản)
  /// và thực thi nạp/điều hướng trọn gói.
  ///
  /// [allowedExtensions] mặc định là [kUnifiedReadExtensions].
  /// [onBeforeNavigateOrLoad] gọi ngay trước khi đóng Drawer/màn phụ nếu cần.
  Future<bool> pickAndImportDocument(
    BuildContext context, {
    List<String> allowedExtensions = kUnifiedReadExtensions,
    bool forceAskPdfIntent = false,
    VoidCallback? onBeforeNavigateOrLoad,
    Future<void> Function()? onCompleted,
  }) async {
    FilePickerResult? result;
    try {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
        allowMultiple: false,
      );
    } catch (e) {
      debugPrint('[UnifiedReadImport] FilePicker error: $e');
      return false;
    }

    if (result == null || result.files.single.path == null) return false;
    if (!context.mounted) return false;

    final picked = result.files.single;
    return importFromLocalPath(
      context,
      sourcePath: picked.path!,
      preferredName: picked.name,
      forceAskPdfIntent: forceAskPdfIntent,
      onBeforeNavigateOrLoad: onBeforeNavigateOrLoad,
      onCompleted: onCompleted,
    );
  }

  /// Mở tệp `.docx` vừa được sao vào bộ nhớ riêng của app (THƯ-42/HQ-004).
  ///
  /// Hai việc, đúng thư 42:
  ///  1. Nạp **chữ thuần** vào `TextProvider` như đường cũ ⇒ tra từ / đọc to /
  ///     chọn câu vẫn dùng pipeline hiện hữu, và tệp vào sổ "gần đây".
  ///     Tệp hỏng / đặt mật khẩu / quá lớn: `loadTextFile` trả `false` —
  ///     KHÔNG chặn việc mở màn đọc, vì màn đọc là nơi báo đúng lý do
  ///     (`docx_open_messages.dart`) thay vì nuốt lỗi thành "không mở được".
  ///  2. Đẩy màn đọc gần nguyên bản lên. Nút trong màn đọc chuyển qua lại với
  ///     "Văn bản thuần" — người dùng luôn biết mình đang ở chế độ nào.
  ///
  /// Không ghi đè nguồn: chỉ đọc `persistedPath` (bản sao app đã tạo ở
  /// `persistImportedFile`), không sửa tệp gốc của người dùng.
  Future<bool> _importDocx(
    BuildContext context,
    String persistedPath, {
    String? preferredName,
    VoidCallback? onBeforeNavigateOrLoad,
    Future<void> Function()? onCompleted,
  }) async {
    final tp = context.read<TextProvider>();
    final cleanTitle = (preferredName != null &&
            preferredName.trim().isNotEmpty)
        ? p.basenameWithoutExtension(preferredName.trim())
        : p.basenameWithoutExtension(persistedPath);

    final loaded = await tp.loadTextFile(persistedPath, title: cleanTitle);
    if (!context.mounted) return false;

    if (loaded && tp.hasLyrics) {
      var recent = RecentFile.fromLocalText(persistedPath).copyWith(
        totalLines: tp.lines.length,
      );
      if (cleanTitle.isNotEmpty) {
        recent = recent.copyWith(title: cleanTitle);
      }
      await _recentService.addOrUpdate(recent);
      if (!context.mounted) return false;
    }

    // Chọn backend NGAY TRƯỚC khi mở (engine có thể vừa bị gỡ/gói mới lệch
    // apiVersion). Không dựng được route ⇒ coi như không có layout: chữ đã nạp
    // vào `TextProvider` ở trên nên người dùng vẫn đọc được ngay.
    final route = DocxOpenSeam.layoutRouteFor(persistedPath);
    if (route == null) {
      onBeforeNavigateOrLoad?.call();
      await onCompleted?.call();
      return true;
    }

    final nav = Navigator.of(context);
    onBeforeNavigateOrLoad?.call();
    await onCompleted?.call();
    if (!context.mounted) return false;
    unawaited(nav.push(route));
    return true;
  }

  /// Nhập một đường dẫn tệp cục bộ (từ FilePicker hoặc quét thư mục Thiết bị).
  Future<bool> importFromLocalPath(
    BuildContext context, {
    required String sourcePath,
    String? preferredName,
    bool forceAskPdfIntent = false,
    VoidCallback? onBeforeNavigateOrLoad,
    Future<void> Function()? onCompleted,
  }) async {
    final isPdf = isPdfFile(sourcePath, preferredName: preferredName);
    final persistedPath = await persistImportedFile(
      sourcePath,
      preferredName: preferredName,
      forcePdfDir: isPdf,
    );
    if (!context.mounted) return false;

    // ── Nhánh Word (.docx) — THƯ-42 · WORD-READ-EXPORT-001 · HQ-004 ─────
    // Khối riêng, đứng TRƯỚC nhánh PDF/văn bản và chỉ gọi `DocxOpenSeam`;
    // nhánh EPUB (#387) thêm khối của nó ngay cạnh, hai bên không đè nhau.
    // `.doc` cũ KHÔNG đi vào đây (seam chỉ nhận `.docx`) — nó rơi xuống nhánh
    // văn bản và nhận đúng hint "lưu thành .docx/.txt".
    // HUB 02/01/2027: TẠM DỪNG nhập bộ đọc DOCX riêng ⇒ chỉ mở màn đọc bố cục
    // khi cờ build `DOCX_LAYOUT_POC` bật. Cờ TẮT (mặc định) thì `.docx` rơi
    // xuống nhánh văn bản ngay dưới — đúng hành vi trước THƯ-42 (tra từ / đọc
    // to / chọn câu như mọi tệp chữ), không thêm trình đọc thứ hai.
    // Có backend bố cục không: engine pack đã cài (Artefact/PLAN-065) hoặc
    // PoC Flutter khi cờ bật. Không có ⇒ rơi xuống nhánh văn bản như cũ.
    if (DocxOpenSeam.hasLayoutBackend(
      persistedPath,
      preferredName: preferredName,
    )) {
      return _importDocx(
        context,
        persistedPath,
        preferredName: preferredName,
        onBeforeNavigateOrLoad: onBeforeNavigateOrLoad,
        onCompleted: onCompleted,
      );
    }

    if (!isPdf) {
      final tp = context.read<TextProvider>();
      final cleanTitle = (preferredName != null &&
              preferredName.trim().isNotEmpty)
          ? p.basenameWithoutExtension(preferredName.trim())
          : null;
      final loaded = await tp.loadTextFile(persistedPath, title: cleanTitle);
      if (!context.mounted) return false;
      if (!loaded || !tp.hasLyrics) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(tp.lastLoadError ?? TextSourceLoader.openFailedHint),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return false;
      }

      var recent = RecentFile.fromLocalText(persistedPath).copyWith(
        totalLines: tp.lines.length,
      );
      if (cleanTitle != null && cleanTitle.isNotEmpty) {
        recent = recent.copyWith(title: cleanTitle);
      }
      await _recentService.addOrUpdate(recent);
      if (context.mounted) {
        onBeforeNavigateOrLoad?.call();
        await onCompleted?.call();
      }
      return true;
    }

    // ── Nhánh PDF: kiểm tra an toàn trước khi mở / dò lớp chữ ──
    final check = inspectPdfForOpen(persistedPath);
    if (!check.canOpen) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(pdfOpenIssueMessage(context, check.issue)),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    final cleanTitle = (preferredName != null &&
            preferredName.trim().isNotEmpty)
        ? p.basenameWithoutExtension(preferredName.trim())
        : p.basenameWithoutExtension(persistedPath);

    final probe = await probePdf(persistedPath);
    if (!context.mounted) return false;

    final savedPref = await PdfImportPreferenceStore.load();
    if (!context.mounted) return false;

    PdfChosenAction? chosenAction = forceAskPdfIntent
        ? null
        : PdfImportPreferenceStore.resolveAutoAction(
            savedIntent: savedPref,
            textLayerKind: probe.textLayerKind,
          );

    if (chosenAction == null) {
      final decision = await PdfImportIntentSheet.show(
        context,
        title: cleanTitle,
        probe: probe,
        currentDefaultIntent: savedPref,
      );
      if (!context.mounted || decision == null) return false;
      chosenAction = decision.action;
      if (decision.rememberChoice) {
        final toSave = switch (decision.action) {
          PdfChosenAction.openPdfViewer => PdfDefaultOpenIntent.pdfViewer,
          PdfChosenAction.extractToReadMode =>
            PdfDefaultOpenIntent.extractToReadMode,
          PdfChosenAction.scanOcrToReadMode =>
            PdfDefaultOpenIntent.askEveryTime,
        };
        await PdfImportPreferenceStore.save(toSave);
      } else if (decision.resetRememberedChoice) {
        await PdfImportPreferenceStore.save(PdfDefaultOpenIntent.askEveryTime);
      }
    }

    if (!context.mounted) return false;

    switch (chosenAction) {
      case PdfChosenAction.openPdfViewer:
        final pdfRecent =
            RecentFile.fromLocalPdf(persistedPath).copyWith(title: cleanTitle);
        await _recentService.addOrUpdate(pdfRecent);
        if (!context.mounted) return false;
        final nav = Navigator.of(context);
        onBeforeNavigateOrLoad?.call();
        await onCompleted?.call();
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => PdfReaderScreen(pdfPath: persistedPath),
            ),
          ),
        );
        return true;

      case PdfChosenAction.scanOcrToReadMode:
        final pdfRecent =
            RecentFile.fromLocalPdf(persistedPath).copyWith(title: cleanTitle);
        await _recentService.addOrUpdate(pdfRecent);
        if (!context.mounted) return false;
        final nav = Navigator.of(context);
        onBeforeNavigateOrLoad?.call();
        await onCompleted?.call();
        unawaited(
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => PdfReaderScreen(
                pdfPath: persistedPath,
                autoPromptOcrOnLoad: true,
              ),
            ),
          ),
        );
        return true;

      case PdfChosenAction.extractToReadMode:
        return _extractPdfIntoReadMode(
          context,
          pdfPath: persistedPath,
          title: cleanTitle,
          onBeforeNavigateOrLoad: onBeforeNavigateOrLoad,
          onCompleted: onCompleted,
        );
    }
  }

  Future<bool> _extractPdfIntoReadMode(
    BuildContext context, {
    required String pdfPath,
    required String title,
    VoidCallback? onBeforeNavigateOrLoad,
    Future<void> Function()? onCompleted,
  }) async {
    final tp = context.read<TextProvider>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final progress = ValueNotifier<(int done, int total)>((0, 0));
    final rootNav = Navigator.of(context, rootNavigator: true);

    var dialogOpen = true;
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppSurfaceTone.modal,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: ValueListenableBuilder<(int, int)>(
            valueListenable: progress,
            builder: (ctx, value, _) {
              final (done, total) = value;
              final fraction =
                  total > 0 ? (done / total).clamp(0.0, 1.0) : null;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ctx.uiText('Đang trích xuất văn bản từ PDF...'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (total > 0)
                    Text(
                      ctx.uiText('Trang $done / $total'),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: fraction,
                      minHeight: 4,
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        TabPalette.read.color,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    rootNav.push(route);

    String extracted = '';
    PdfDocument? doc;
    try {
      doc = await PdfDocument.openFile(pdfPath);
      final extractor = PdfTextExtractor();
      extracted = await extractor.extractFullText(
        doc,
        onProgress: (pageIndex, pageCount) {
          progress.value = (pageIndex + 1, pageCount);
        },
      );
    } catch (e) {
      debugPrint('[UnifiedReadImport] extractFullText failed: $e');
    } finally {
      await doc?.dispose();
      if (dialogOpen && route.isActive) {
        rootNav.removeRoute(route);
      }
      dialogOpen = false;
      progress.dispose();
    }

    final trimmed = extracted.trim();
    if (trimmed.isEmpty) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            context.mounted
                ? context.uiText(
                    'Không thể lấy chữ từ PDF này. File có thể chỉ chứa ảnh scan.',
                  )
                : 'Không thể lấy chữ từ PDF này. File có thể chỉ chứa ảnh scan.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    final txtPath = await saveExtractedPdfText(
      pdfPath: pdfPath,
      text: trimmed,
      preferredTitle: title,
    );
    final loaded = await tp.loadTextFile(txtPath, title: title);
    if (!loaded || !tp.hasLyrics) {
      tp.loadFromString(trimmed, title: title);
    }

    final recent = RecentFile.fromLocalText(txtPath).copyWith(
      title: title,
      totalLines: tp.lines.length,
      thumbnailEmoji: '📄',
    );
    await _recentService.addOrUpdate(recent);

    if (context.mounted) {
      onBeforeNavigateOrLoad?.call();
      await onCompleted?.call();
    }

    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          context.mounted
              ? context.uiText('Đã nạp văn bản PDF vào chế độ Đọc')
              : 'Đã nạp văn bản PDF vào chế độ Đọc',
        ),
        backgroundColor: const Color(0xFF1565C0),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return true;
  }
}
