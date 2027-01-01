// lib/screens/read_mode/widgets/library_screen.dart

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/utils/system_insets.dart';

import '../../../features/epub_reader/epub_models.dart';
import '../../../features/epub_reader/epub_reader_screen.dart';
import '../../../features/epub_reader/widgets/epub_open_messages.dart';
import '../../../features/home_widgets/services/home_widget_bridge.dart';
import '../../../features/mindmap/mind_map_screen.dart';
import '../../../features/pdf_reader/pdf_reader_screen.dart';
import '../../../features/pdf_reader/services/pdf_open_preflight.dart';
import '../../../features/pdf_reader/widgets/pdf_open_messages.dart';
import '../../../models/text_device_entry.dart';
import '../../../providers/text_device_provider.dart';
import '../../../providers/text_provider.dart';
import '../../../services/text_device_channel.dart';
import '../../../services/text_library_service.dart';
import '../../../services/text_source_loader.dart';
import '../../../features/ocr/ocr_flow.dart';
import '../../../features/ocr/ocr_service.dart';
import '../../../features/ocr/ocr_study_document.dart';
import '../../../features/ocr/ocr_study_store.dart';
import '../../../features/youtube/youtube_explorer_screen.dart';
import '../../../screens/text_library/text_entry_dialog.dart';
import '../../../services/text_library_service.dart';
import '../models/recent_file.dart';
import '../services/recent_files_service.dart';
import '../services/unified_read_import_service.dart';
import 'cloud_picker_sheet.dart';
import 'library_add_sheet.dart';
import 'recent_file_card.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../widgets/cloud_load_error.dart';
// ═══════════════════════════════════════════════════════════
// MAIN SCREEN
// ═══════════════════════════════════════════════════════════

class ReadLibraryScreen extends StatefulWidget {
  const ReadLibraryScreen({super.key, this.showBackButton});

  /// PSRC-246 — khi thư viện được MỞ như một route (từ panel «Công cụ đọc»
  /// của tab Đọc) thì phải có nút quay lại; khi nhúng làm nội dung (trường
  /// hợp rỗng của tab Đọc) thì không. `null` = tự quyết theo `canPop`.
  final bool? showBackButton;

  @override
  State<ReadLibraryScreen> createState() => _ReadLibraryScreenState();
}

class _ReadLibraryScreenState extends State<ReadLibraryScreen>
    with TickerProviderStateMixin {
  // ── Services ───────────────────────────────────────────────
  final _service = RecentFilesService();

  // ── Tab controller (3 tabs) ────────────────────────────────
  late final TabController _tabCtrl;

  // ── Data ───────────────────────────────────────────────────
  List<RecentFile> _files = [];
  bool _isLoading = true;

  // ── Search ─────────────────────────────────────────────────
  bool _isSearching = false;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  // ── FAB animation ──────────────────────────────────────────
  late final AnimationController _fabAnim;
  late final Animation<double> _fabScale;

  @override
  void initState() {
    super.initState();

    // 3 tabs: Gần đây | Cloud | Thiết bị
    _tabCtrl = TabController(length: 3, vsync: this)
      ..addListener(_onTabChanged);

    _fabAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fabScale = CurvedAnimation(
      parent: _fabAnim,
      curve: Curves.elasticOut,
    );

    _load();
  }

  @override
  void dispose() {
    _tabCtrl
      ..removeListener(_onTabChanged)
      ..dispose();
    _fabAnim.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Tab change → reset search ──────────────────────────────
  void _onTabChanged() {
    if (!_tabCtrl.indexIsChanging) return;
    setState(() {
      _searchQuery = '';
      _searchCtrl.clear();
      _isSearching = false;
    });
  }

  // ── Load danh sách Recent ──────────────────────────────────
  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final files = await _service.getAll();

    if (!mounted) return;
    setState(() {
      _files = files;
      _isLoading = false;
    });

    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) _fabAnim.forward();
  }

  // ── Search filter ──────────────────────────────────────────
  List<RecentFile> get _filteredFiles {
    if (_searchQuery.isEmpty) return _files;
    final q = _searchQuery.toLowerCase();
    return _files
        .where((f) =>
            f.title.toLowerCase().contains(q) ||
            (f.subtitle?.toLowerCase().contains(q) ?? false))
        .toList();
  }

  // ═══════════════════════════════════════════════════════════
  // FILE ACTIONS
  // ═══════════════════════════════════════════════════════════

  Future<String> _persistLocalText(
    String path, {
    String? preferredName,
    String subDir = 'in4up_texts',
  }) async {
    try {
      final src = File(path);
      if (!await src.exists()) return path;
      final docs = await getApplicationDocumentsDirectory();
      final destDir = Directory(p.join(docs.path, subDir));
      if (!await destDir.exists()) await destDir.create(recursive: true);

      var basename = p.basename(path);
      final pref = preferredName?.trim();
      if (pref != null &&
          pref.isNotEmpty &&
          p.extension(basename).isEmpty &&
          p.extension(pref).isNotEmpty) {
        basename = p.basename(pref);
      }
      const knownExt = {
        '.txt',
        '.lrc',
        '.srt',
        '.md',
        '.markdown',
        '.json',
        '.docx',
        '.pdf',
      };
      if (!knownExt.contains(p.extension(basename).toLowerCase()) &&
          await src.length() >= 4) {
        final head = await src.openRead(0, 8).first;
        if (TextSourceLoader.looksLikeZip(head)) {
          basename = '${p.basenameWithoutExtension(basename)}.docx';
        }
      }

      final dest = File(p.join(destDir.path, basename));
      if (p.normalize(src.path) == p.normalize(dest.path)) return dest.path;
      await src.copy(dest.path);
      return dest.path;
    } catch (e) {
      debugPrint('[LibraryScreen] persist copy failed: $e');
      return path;
    }
  }

  void _showOpenError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _popIfPushedRoute() {
    if (!mounted) return;
    final canPopRoute = widget.showBackButton ?? Navigator.of(context).canPop();
    if (canPopRoute && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openFile(RecentFile file) async {
    // Lưu refs TRƯỚC khi await
    final tp = context.read<TextProvider>();
    final nav = Navigator.of(context);

    switch (file.type) {
      // ── Local text (.txt / .lrc / .srt / .md / .json / .docx)
      case RecentFileType.localText:
        if (file.localPath == null) return;
        var path = file.localPath!;
        if (!File(path).existsSync()) {
          _showOpenError(
            'Không còn file trên máy (đường dẫn tạm đã mất). '
            'Thêm lại từ Thiết bị.',
          );
          return;
        }
        if (OcrStudyDocument.isManifest(path)) {
          // OCR manifests resolve images relative to their immutable directory.
          // Copying only the JSON to in4up_texts would orphan those sources.
          try {
            final study = await OcrStudyStore.instance.load(path);
            if (!mounted) return;
            if (study.content.isEmpty) {
              final opened = await OcrFlow.reopenDocument(context, path);
              if (!mounted || !opened) return;
              if (tp.currentTextPath != path && tp.hasLyrics) {
                _popIfPushedRoute();
              } else {
                await _service.addOrUpdate(
                  file.copyWith(lastOpened: DateTime.now()),
                );
              }
              return;
            }
          } catch (_) {
            if (mounted) {
              _showOpenError(context.uiText('Không tìm thấy bản quét đã lưu.'));
            }
            return;
          }
        } else {
          path = await _persistLocalText(path, preferredName: file.title);
        }
        final loaded = await tp.loadTextFile(path, title: file.title);
        if (!mounted) return;
        if (!loaded || !tp.hasLyrics) {
          _showOpenError(tp.lastLoadError ?? TextSourceLoader.openFailedHint);
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(
            localPath: path,
            lastOpened: DateTime.now(),
            totalLines: tp.lines.length,
          ),
        );
        _popIfPushedRoute();
        break;

      // ── PDF ────────────────────────────────────────────────
      case RecentFileType.localPdf:
        if (file.localPath == null) return;
        // AUDIT-1.21.0 #4: danh sách "Gần đây" lưu path cache của
        // file_picker — Android dọn cache/user xoá file ⇒ pdfrx ném
        // `PdfException ... FPDF_ER_FILE:2`. Kiểm tra TRƯỚC khi push viewer.
        final check = inspectPdfForOpen(file.localPath!);
        if (!check.canOpen) {
          _showOpenError(pdfOpenIssueMessage(context, check.issue));
          // Gỡ mục chết để user không bấm lại vào cùng lỗi mãi.
          await _service.remove(file.id);
          if (mounted) await _load();
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(lastOpened: DateTime.now()),
        );
        if (!mounted) return;
        nav.push(MaterialPageRoute(
          builder: (_) => PdfReaderScreen(pdfPath: file.localPath!),
        ));
        break;

      // ── EPUB ───────────────────────────────────────────────
      case RecentFileType.localEpub:
        if (file.localPath == null) return;
        if (!File(file.localPath!).existsSync()) {
          _showOpenError(epubIssueMessage(context, EpubIssue.missing));
          await _service.remove(file.id);
          if (mounted) await _load();
          return;
        }
        await _service.addOrUpdate(
          file.copyWith(lastOpened: DateTime.now()),
        );
        if (!mounted) return;
        await nav.push(EpubReaderScreen.route(file.localPath!));
        if (mounted) await _load(); // Cập nhật phần trăm đã đọc.
        break;

      // ── Cloud: load trực tiếp từ Firestore ────────────────
      case RecentFileType.cloud:
        if (file.cloudId == null) return;
        _showLoadingSnack('Đang tải từ Cloud...');

        final svc = TextLibraryService();
        final entry = await svc.getById(file.cloudId!);
        if (!mounted) return;

        if (entry != null) {
          tp.loadFromString(
            entry.content,
            title: entry.title,
            sourceType: TextSourceType.cloud,
            cloudId: entry.id,
            category: entry.category,
          );
          await _service.addOrUpdate(
            file.copyWith(
              lastOpened: DateTime.now(),
              totalLines: entry.lineCount,
            ),
          );
          _hideSnack();
          _popIfPushedRoute();
        } else {
          _hideSnack();
          // Entry bị xoá khỏi cloud → mở CloudPickerSheet để chọn lại
          final loaded = await CloudPickerSheet.show(context);
          if (!mounted) return;
          if (loaded) {
            await _load();
            _popIfPushedRoute();
          }
        }
        break;
    }
  }

  // ── Open a file SCANNED from the device folder (content:// URI) ──
  // content:// không đọc trực tiếp được → copy cache → persist vào app
  // docs (ổn định qua restart) → mở qua cổng nhập thống nhất.
  Future<void> _openDeviceEntry(TextDeviceEntry entry) async {
    SafeHaptics.selectionClick();

    _showLoadingSnack('Đang tải tài liệu từ máy...');
    final local =
        await TextDeviceChannel.copyContentToCache(entry.uri) ?? entry.uri;
    _hideSnack();
    if (!mounted) return;
    if (local.isEmpty || !File(local).existsSync()) {
      _showOpenError('Không đọc được file trên máy. Thử quét lại.');
      return;
    }

    await UnifiedReadImportService.instance.importFromLocalPath(
      context,
      sourcePath: local,
      preferredName: entry.name,
      onCompleted: () async {
        if (!mounted) return;
        await _load();
        if (!entry.isPdf && !entry.isEpub) {
          _popIfPushedRoute();
        }
      },
    );
  }

  // ── Show add sheet ─────────────────────────────────────────
  void _showAddSheet() {
    // READ-IMPORT-002: đủ TÁM đường nhập, không phải bốn. Ba đường cuối từng
    // chỉ có trong drawer nên người dùng tưởng đã mất.
    LibraryAddSheet.show(
      context,
      onAddManualText: _handleManualText,
      onPickLocalText: _handlePickLocalText,
      onPickPdf: _handlePickPdf,
      onOpenCloud: _handleOpenCloud,
      // Chỉ hiện ô «Quét ảnh» khi ML Kit thật sự có mặt trên máy.
      onScanOcr: OcrService.instance.isAvailable ? _handleScanOcr : null,
      onOpenYoutube: _handleOpenYoutube,
      onSaveToCloud: _handleSaveToCloud,
      onUpdateCloud: _handleUpdateCloud,
    );
  }

  void _handleManualText() => _showManualInputDialog();

  // ── Pick thống nhất (PDF + Văn bản) ────────────────────────
  Future<void> _handlePickLocalText() async {
    await UnifiedReadImportService.instance.pickAndImportDocument(
      context,
      allowedExtensions: kUnifiedReadExtensions,
      onCompleted: () async {
        if (!mounted) return;
        await _load();
        if (context.read<TextProvider>().hasLyrics) {
          _popIfPushedRoute();
        }
      },
    );
  }

  // ── Pick riêng PDF (luôn hỏi chế độ mở) ────────────────────
  Future<void> _handlePickPdf() async {
    await UnifiedReadImportService.instance.pickAndImportDocument(
      context,
      allowedExtensions: const ['pdf'],
      forceAskPdfIntent: true,
      onCompleted: () async {
        if (!mounted) return;
        await _load();
        if (context.read<TextProvider>().hasLyrics) {
          _popIfPushedRoute();
        }
      },
    );
  }

  // ── Open Cloud picker ──────────────────────────────────────
  Future<void> _handleOpenCloud() async {
    final loaded = await CloudPickerSheet.show(context);
    if (!mounted) return;
    if (loaded) {
      await _load();
      if (!mounted) return;
      if (widget.showBackButton ?? Navigator.of(context).canPop()) {
        _popIfPushedRoute();
      } else {
        _tabCtrl.animateTo(0);
      }
    }
  }

  // ── READ-IMPORT-002: ba đường trước đây bị chôn trong drawer ──────────

  /// OCR: chỉ đưa ra khi ML Kit thật sự khả dụng. Nút "bấm vào rồi báo lỗi"
  /// tệ hơn không có nút (cùng nguyên tắc `text_library_drawer`).
  Future<void> _handleScanOcr() async {
    if (!OcrService.instance.isAvailable) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
            'Quét ảnh cần ML Kit — không có trên nền tảng này.',
          )),
        ),
      );
      return;
    }
    final loaded = await OcrFlow.start(context);
    if (!mounted) return;
    if (loaded) {
      await _load();
      if (mounted && context.read<TextProvider>().hasLyrics) {
        _popIfPushedRoute();
      }
    }
  }

  Future<void> _handleOpenYoutube() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const YoutubeExplorerScreen()),
    );
    if (mounted) await _load();
  }

  /// Lưu văn bản đang mở lên Cloud — cùng đường với drawer
  /// (`_uploadCurrentTextToCloud`), không viết lại logic.
  Future<void> _handleSaveToCloud() async {
    final tp = context.read<TextProvider>();
    if (!tp.hasLyrics) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('Chưa có văn bản hiện tại để đưa lên Cloud'),
          ),
        ),
      );
      return;
    }
    final title = tp.currentDocument?.title ?? context.uiText('Văn bản mới');
    final content = tp.fullText;

    final entry = await showDialog<TextLibraryEntry>(
      context: context,
      builder: (_) => TextEntryDialog(
        initialTitle: title,
        initialContent: content,
        initialCategory: null,
      ),
    );
    if (entry == null || !mounted) return;

    await RecentFilesService().addOrUpdate(
      RecentFile.fromCloud(
        id: entry.id,
        title: entry.title,
        category: entry.category,
        totalLines: entry.lineCount,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Đã lưu lên Cloud'))),
    );
    await _load();
  }

  /// Cập nhật mục Cloud đang gắn với tài liệu hiện tại.
  ///
  /// Chưa gắn Cloud ⇒ KHÔNG im lặng hỏng dữ liệu: nói rõ và chỉ sang
  /// «Lưu mới lên Cloud» (hai hành động khác nhau, không được lẫn).
  Future<void> _handleUpdateCloud() async {
    final tp = context.read<TextProvider>();
    final cloudId = tp.currentCloudId;
    if (cloudId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
            'Tài liệu này chưa gắn với Cloud — dùng «Lưu mới lên Cloud».',
          )),
        ),
      );
      return;
    }
    final entry = await TextLibraryService().getById(cloudId);
    if (!mounted) return;
    if (entry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('Không tìm thấy mục Cloud — hãy lưu mới.'),
          ),
        ),
      );
      return;
    }
    final updated = await showDialog<TextLibraryEntry>(
      context: context,
      builder: (_) => TextEntryDialog(
        entry: entry,
        initialTitle: tp.currentDocument?.title ?? entry.title,
        initialContent: tp.fullText,
        initialCategory: tp.currentTextCategory ?? entry.category,
        preferInitialValues: true,
      ),
    );
    if (updated == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText('Đã cập nhật Cloud'))),
    );
    await _load();
  }

  // ── Delete file from recent ────────────────────────────────
  Future<void> _removeFile(RecentFile file) async {
    SafeHaptics.heavyImpact();
    await _service.remove(file.id);
    if (mounted) await _load();
  }

  // ── File options (long press) ──────────────────────────────
  void _showFileOptions(RecentFile file) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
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
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    file.typeEmoji,
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      file.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(
              color: Colors.white12,
              height: 24,
              indent: 20,
              endIndent: 20,
            ),
            ListTile(
              leading: Icon(
                Icons.open_in_new,
                color: TabPalette.read.color,
              ),
              title: const Text(
                'Mở tài liệu',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                _openFile(file);
              },
            ),
            // PLAN-065 §14: xem tài liệu văn bản dạng mindmap hai chế độ.
            // Đọc nội dung trực tiếp (docx qua TextSourceLoader như luồng
            // mở văn bản) — không đụng phiên đọc đang chạy của TextProvider.
            if (file.type == RecentFileType.localText && file.localPath != null)
              ListTile(
                leading: Icon(
                  Icons.account_tree_outlined,
                  color: TabPalette.read.color,
                ),
                title: const Text(
                  'Xem dạng sơ đồ',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final nav = Navigator.of(context);
                  final failMsg = context.uiText(
                    'Không đọc được nội dung tài liệu này',
                  );
                  final path = file.localPath!;
                  Navigator.pop(context);
                  String? body;
                  try {
                    final bytes = await File(path).readAsBytes();
                    final lower = path.toLowerCase();
                    if (lower.endsWith('.docx') ||
                        TextSourceLoader.looksLikeZip(bytes)) {
                      body = TextSourceLoader.docxToPlainText(bytes);
                    } else if (lower.endsWith('.md') ||
                        lower.endsWith('.markdown')) {
                      body = TextSourceLoader.markdownToPlainText(
                        TextSourceLoader.decodePlainTextBytes(bytes),
                      );
                    } else {
                      body =
                          TextSourceLoader.decodePlainTextBytes(bytes);
                    }
                  } catch (_) {
                    body = null;
                  }
                  if (!mounted) return;
                  if (body == null || body.trim().isEmpty) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(failMsg),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    return;
                  }
                  await nav.push(
                    MaterialPageRoute(
                      builder: (_) => MindMapScreen(
                        title: file.title,
                        body: body!,
                      ),
                    ),
                  );
                },
              ),
            if (HomeWidgetBridge.instance.isAndroidHost &&
                file.type != RecentFileType.cloud &&
                // Lối tắt màn hình chính mới chỉ mở được văn bản và PDF.
                file.type != RecentFileType.localEpub)
              ListTile(
                leading: Icon(
                  Icons.add_to_home_screen_rounded,
                  color: AppColors.success,
                ),
                title: const Text(
                  'Đưa ra màn hình chính',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Mở nhanh đúng tài liệu này chỉ với 1 chạm',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final okMsg = context.uiText(
                    'Hãy xác nhận hộp thoại để thêm lối tắt 1 chạm ra màn hình chính',
                  );
                  final failMsg = context.uiText(
                    'Trình khởi chạy hiện tại không hỗ trợ ghim lối tắt trực tiếp',
                  );
                  Navigator.pop(context);
                  final ok = await HomeWidgetBridge.instance.pinDocumentShortcut(
                    resourceId: file.id,
                    title: file.title,
                  );
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(ok ? okMsg : failMsg),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: Colors.red,
              ),
              title: const Text(
                'Xóa khỏi danh sách',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(context);
                await _removeFile(file);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── Manual input dialog ────────────────────────────────────
  void _showManualInputDialog() {
    final ctrl = TextEditingController();

    showAppGlassModalSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          // SAFE-EDGE-001: `max(nav, bàn phím)` — trước đây chỉ cộng bàn phím,
          // nên máy KHÔNG có bàn phím mở (dán tay, bấm từ clipboard) thì đáy
          // sheet sát gesture bar; cộng cả hai thì lại hở khi bàn phím mở.
          padding: EdgeInsets.only(
            bottom: keyboardAwareBottomOffset(sheetCtx, 0),
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
          mainAxisSize: MainAxisSize.min,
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
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(
                  Icons.edit_note_rounded,
                  color: AppColors.warning,
                  size: 20,
                ),
                SizedBox(width: 8),
                Text(
                  'Nhập văn bản',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              maxLines: 10,
              autofocus: true,
              style: const TextStyle(
                color: Colors.white,
                height: 1.6,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText:
                    context.uiText('Paste hoặc nhập văn bản...\n\nMỗi dòng = 1 đơn vị đọc.'),
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.28),
                  fontSize: 13,
                ),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Hủy',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final text = ctrl.text.trim();
                      if (text.isEmpty) return;

                      Navigator.pop(sheetCtx);

                      // Lưu tp ref TRƯỚC khi await
                      final tp = context.read<TextProvider>();
                      tp.loadFromString(text);

                      final lines = text
                          .split('\n')
                          .where((l) => l.trim().isNotEmpty)
                          .toList();
                      final preview = lines.isNotEmpty
                          ? (lines.first.length > 45
                              ? '${lines.first.substring(0, 45)}...'
                              : lines.first)
                          : 'Văn bản mới';

                      final file = RecentFile(
                        id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
                        title: preview,
                        type: RecentFileType.localText,
                        lastOpened: DateTime.now(),
                        totalLines: lines.length,
                        thumbnailEmoji: '✏️',
                      );
                      await _service.addOrUpdate(file);
                      if (!mounted) return;
                      await _load();
                      _popIfPushedRoute();
                    },
                    icon: const Icon(
                      Icons.check,
                      size: 18,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Xác nhận',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          ),
        ),
      ),
    );
  }

  // ── Snack helpers ──────────────────────────────────────────
  ScaffoldFeatureController? _snackCtrl;

  void _showLoadingSnack(String msg) {
    if (!mounted) return;
    _snackCtrl = ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Text(msg, style: const TextStyle(color: Colors.white)),
          ],
        ),
        backgroundColor: const Color(0xFF1565C0),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _hideSnack() {
    _snackCtrl?.close();
    _snackCtrl = null;
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final showBack = widget.showBackButton ?? Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      // SAFE-EDGE-001: màn Thư viện văn bản không có `AppBar` (header tự dựng)
      // và mở như route toàn màn hình ⇒ không có gì chừa status bar: tiêu đề +
      // nút Quay lại nằm dưới vùng giờ/pin. Chừa đúng MỘT lần ở đây.
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            if (showBack) _buildActiveReadingBanner(),
            _buildTabBar(),
            // Search bar — hiện khi _isSearching = true
            if (_isSearching) _buildSearchBar(),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildRecentTab(),
                  _buildCloudTab(),
                  _buildDeviceTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: ScaleTransition(
        scale: _fabScale,
        child: FloatingActionButton.extended(
          onPressed: _showAddSheet,
          backgroundColor: const Color(0xFF1565C0),
          elevation: 4,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text(
            'Thêm tài liệu',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveReadingBanner() {
    return Consumer<TextProvider>(
      builder: (context, tp, _) {
        if (!tp.hasLyrics) return const SizedBox.shrink();
        final activeTitle = tp.currentDocument?.title ??
            (tp.currentTextPath != null
                ? p.basenameWithoutExtension(tp.currentTextPath!)
                : context.uiText('Văn bản hiện tại'));
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('read-library-resume-banner'),
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                SafeHaptics.selectionClick();
                Navigator.of(context).maybePop();
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: TabPalette.read.color.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color:
                              TabPalette.read.color.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.auto_stories_rounded,
                          color: Color(0xFF64B5F6),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.uiText('Đang đọc · Chạm để đọc tiếp'),
                              style: const TextStyle(
                                color: Color(0xFF64B5F6),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            material.Text(
                              activeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.play_arrow_rounded,
                        color: Color(0xFF64B5F6),
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  // HEADER
  // ═══════════════════════════════════════════════════════════

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.07),
          ),
        ),
      ),
      child: Row(
        children: [
          if (widget.showBackButton ?? Navigator.of(context).canPop()) ...[
            IconButton(
              key: const Key('read-library-back'),
              tooltip: context.uiText('Quay lại'),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
          // ── Title ────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_library_rounded,
                      color: Color(0xFF64B5F6),
                      size: 21,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Thư viện đọc',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  context.uiText(_isLoading
                      ? 'Đang tải...'
                      : _files.isEmpty
                          ? 'Chưa có tài liệu nào'
                          : '${_files.length} tài liệu'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          // ── Search button ─────────────────────────────────
          _HeaderIconButton(
            icon:
                _isSearching ? Icons.search_off_rounded : Icons.search_rounded,
            color: _isSearching
                ? TabPalette.read.color
                : Colors.white.withValues(alpha: 0.5),
            onTap: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchQuery = '';
                  _searchCtrl.clear();
                }
              });
            },
          ),
          const SizedBox(width: 6),

          // ── Refresh button ────────────────────────────────
          if (!_isLoading)
            _HeaderIconButton(
              icon: Icons.refresh_rounded,
              color: Colors.white.withValues(alpha: 0.5),
              onTap: _load,
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TAB BAR
  // ═══════════════════════════════════════════════════════════

  Widget _buildTabBar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
          ),
          child: TabBar(
            controller: _tabCtrl,
            isScrollable: compact,
            tabAlignment: compact ? TabAlignment.start : TabAlignment.fill,
            indicator: BoxDecoration(
              color: const Color(0xFF1565C0),
              borderRadius: BorderRadius.circular(10),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.grey,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(fontSize: 12),
            labelPadding: EdgeInsets.symmetric(horizontal: compact ? 8 : 0),
            tabs: [
              _libraryTab(
                icon: Icons.history_rounded,
                label: 'Gần đây',
                compact: compact,
                trailing: !compact && _files.isNotEmpty ? _TabBadge(count: _files.length) : null,
              ),
              _libraryTab(
                icon: Icons.cloud_rounded,
                label: 'Cloud',
                compact: compact,
              ),
              _libraryTab(
                icon: Icons.folder_rounded,
                label: 'Thiết bị',
                compact: compact,
              ),
            ],
          ),
        );
      },
    );
  }

  Tab _libraryTab({
    required IconData icon,
    required String label,
    required bool compact,
    Widget? trailing,
  }) {
    return Tab(
      height: compact ? 34 : 38,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 13 : 14),
            SizedBox(width: compact ? 4 : 5),
            Text(label, overflow: TextOverflow.ellipsis),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing,
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // SEARCH BAR
  // ═══════════════════════════════════════════════════════════

  Widget _buildSearchBar() {
    final hints = [
      'Tìm file gần đây...', // tab 0
      'Tìm trong Cloud...', // tab 1
      'Tìm file trên thiết bị...', // tab 2
    ];
    final hint = hints[_tabCtrl.index.clamp(0, 2)];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: TabPalette.read.color.withValues(alpha: 0.4),
          ),
        ),
        child: TextField(
          controller: _searchCtrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: context.uiText(hint),
            hintStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.3),
              fontSize: 12,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: Colors.white.withValues(alpha: 0.4),
              size: 18,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.clear_rounded,
                      color: Colors.white.withValues(alpha: 0.4),
                      size: 16,
                    ),
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                        _searchCtrl.clear();
                      });
                    },
                    padding: EdgeInsets.zero,
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TAB 0: GẦN ĐÂY (Recent)
  // ═══════════════════════════════════════════════════════════

  Widget _buildRecentTab() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: TabPalette.read.color,
          strokeWidth: 2,
        ),
      );
    }

    // Apply search filter
    final filtered = _filteredFiles;

    if (filtered.isEmpty && _searchQuery.isNotEmpty) {
      return _buildSearchEmpty(_searchQuery);
    }

    if (_files.isEmpty) {
      return _buildRecentEmptyState();
    }

    // Group theo status (áp dụng search filter)
    final inProgress = filtered.where((f) => f.isInProgress).toList();
    final newFiles = filtered.where((f) => f.isNew).toList();
    final completed = filtered.where((f) => f.isCompleted).toList();

    return RefreshIndicator(
      onRefresh: _load,
      color: TabPalette.read.color,
      backgroundColor: const Color(0xFF1A2235),
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 120),
        children: [
          if (inProgress.isNotEmpty) ...[
            _SectionHeader(
              emoji: '📖',
              title: 'Đang đọc',
              count: inProgress.length,
            ),
            ...inProgress.map(
              (f) => _SwipeableCard(
                file: f,
                onTap: () => _openFile(f),
                onLongPress: () => _showFileOptions(f),
                onDismiss: () => _removeFile(f),
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (newFiles.isNotEmpty) ...[
            _SectionHeader(
              emoji: '🆕',
              title: 'Chưa đọc',
              count: newFiles.length,
            ),
            ...newFiles.map(
              (f) => _SwipeableCard(
                file: f,
                onTap: () => _openFile(f),
                onLongPress: () => _showFileOptions(f),
                onDismiss: () => _removeFile(f),
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (completed.isNotEmpty) ...[
            _SectionHeader(
              emoji: '✅',
              title: 'Đã hoàn thành',
              count: completed.length,
            ),
            ...completed.map(
              (f) => _SwipeableCard(
                file: f,
                onTap: () => _openFile(f),
                onLongPress: () => _showFileOptions(f),
                onDismiss: () => _removeFile(f),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // TAB 1: CLOUD
  // ═══════════════════════════════════════════════════════════

  Widget _buildCloudTab() {
    final svc = TextLibraryService();

    if (!svc.isAvailable) {
      return _buildInfoEmpty(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa đăng nhập',
        subtitle: 'Đăng nhập Google để xem thư viện Cloud',
      );
    }

    return StreamBuilder<List<TextLibraryEntry>>(
      stream: svc.watchAll(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: TabPalette.read.color,
              strokeWidth: 2,
            ),
          );
        }

        if (snap.hasError) {
          return CloudLoadError(
            error: snap.error,
            onRetry: () => setState(() {}),
          );
        }

        final all = snap.data ?? [];

        // Apply search
        final items = _searchQuery.isEmpty
            ? all
            : all.where((e) {
                final q = _searchQuery.toLowerCase();
                return e.title.toLowerCase().contains(q) ||
                    (e.category?.toLowerCase().contains(q) ?? false);
              }).toList();

        if (all.isEmpty) {
          return _buildInfoEmpty(
            icon: Icons.library_books_outlined,
            title: 'Cloud trống',
            subtitle: 'Vuốt trái để mở TextLibraryDrawer\nvà thêm văn bản',
          );
        }

        if (items.isEmpty) {
          return _buildSearchEmpty(_searchQuery);
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) => _CloudEntryTile(
            entry: items[i],
            onTap: () => _loadCloudEntry(items[i]),
          ),
        );
      },
    );
  }

  Future<void> _loadCloudEntry(TextLibraryEntry entry) async {
    try {
      final tp = context.read<TextProvider>();
      tp.loadFromString(
        entry.content,
        title: entry.title,
        sourceType: TextSourceType.cloud,
        cloudId: entry.id,
        category: entry.category,
      );

      // Issue2: apply saved translations
      try {
        final targetLang = tp.translationTargetLanguage.translationCode;
        final saved = entry.getTranslationsForLang(targetLang);
        if (saved != null) {
          tp.applySavedTranslations(saved, targetLang);
        }
      } catch (e) {
        debugPrint('⚠️ _loadCloudEntry apply translations error: $e');
      }

      final file = RecentFile.fromCloud(
        id: entry.id,
        title: entry.title,
        category: entry.category,
        totalLines: entry.lineCount,
      );
      await _service.addOrUpdate(file);
      if (!mounted) return;

      if (widget.showBackButton ?? Navigator.of(context).canPop()) {
        _popIfPushedRoute();
      } else {
        _tabCtrl.animateTo(0);
        await _load();
      }
    } catch (e, st) {
      debugPrint('❌ _loadCloudEntry error: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Lỗi mở Cloud: $e'))),
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  // TAB 2: THIẾT BỊ (Device)
  // ═══════════════════════════════════════════════════════════

  Widget _buildDeviceTab() {
    return _DeviceTab(
      searchQuery: _searchQuery,
      onImportCompleted: () async {
        if (!mounted) return;
        await _load();
        if (!mounted) return;
        if (context.read<TextProvider>().hasLyrics &&
            (widget.showBackButton ?? Navigator.of(context).canPop())) {
          _popIfPushedRoute();
        } else {
          _tabCtrl.animateTo(0);
        }
      },
      onOpenDeviceEntry: _openDeviceEntry,
    );
  }

  // ═══════════════════════════════════════════════════════════
  // EMPTY STATES
  // ═══════════════════════════════════════════════════════════

  Widget _buildRecentEmptyState() {
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isVerySmall = constraints.maxWidth < 360;
          final horizontalPad = isVerySmall ? 20.0 : 40.0;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: Text(
                      '📚',
                      style: TextStyle(fontSize: isVerySmall ? 56 : 72),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Thư viện đang trống',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isVerySmall ? 18 : 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nhấn "Thêm tài liệu" bên dưới\nhoặc chọn tab Cloud / Thiết bị',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.42),
                      fontSize: isVerySmall ? 12 : 14,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Responsive button – Wrap ensures no yellow-black overflow on small screens
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.9,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _showAddSheet,
                          icon:
                              const Icon(Icons.add_rounded, color: Colors.white),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isVerySmall
                                  ? 'Thêm tài liệu'
                                  : 'Thêm tài liệu đầu tiên',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1565C0),
                            padding: EdgeInsets.symmetric(
                              horizontal: isVerySmall ? 20 : 28,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchEmpty(String query) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 12),
          Text(
            context.uiText('Không tìm thấy "$query"'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Thử từ khóa khác',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoEmpty({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: Colors.white.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.35),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// DEVICE TAB WIDGET
// ═══════════════════════════════════════════════════════════

/// Tab "Thiết bị" của Thư viện đọc.
///
/// Android: quét toàn bộ một thư mục trên máy (SAF tree) → hiển thị danh
/// sách file văn bản/PDF, tìm kiếm, chạm để mở — giống tab Thư viện của
/// thư viện nhạc. Chỉ cần chọn thư mục MỘT LẦN (quyền persist).
/// Nền tảng khác: giữ 2 nút chọn file thủ công như trước.
class _DeviceTab extends StatefulWidget {
  final String searchQuery;
  final Future<void> Function() onImportCompleted;
  final Future<void> Function(TextDeviceEntry) onOpenDeviceEntry;

  const _DeviceTab({
    required this.searchQuery,
    required this.onImportCompleted,
    required this.onOpenDeviceEntry,
  });

  @override
  State<_DeviceTab> createState() => _DeviceTabState();
}

class _DeviceTabState extends State<_DeviceTab> {
  bool _picking = false;
  bool _initialized = false;

  TextDeviceProvider get _provider => context.read<TextDeviceProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    if (_initialized || !mounted) return;
    _initialized = true;
    if (_provider.supported) {
      await _provider.ensureScanned();
    }
  }

  Future<void> _pickFile({bool pdfOnly = false}) async {
    setState(() => _picking = true);
    try {
      await UnifiedReadImportService.instance.pickAndImportDocument(
        context,
        allowedExtensions:
            pdfOnly ? const ['pdf'] : kUnifiedReadExtensions,
        forceAskPdfIntent: pdfOnly,
        onCompleted: widget.onImportCompleted,
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFolder() async {
    SafeHaptics.mediumImpact();
    await _provider.pickFolder();
  }

  void _showFolderOptions() {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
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
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text('📂', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.uiText(
                          'Thư mục đang quét: ${_provider.folderLabel}'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(
              color: Colors.white12,
              height: 24,
              indent: 20,
              endIndent: 20,
            ),
            ListTile(
              leading: Icon(Icons.refresh_rounded,
                  color: TabPalette.read.color),
              title: const Text('Quét lại thư mục',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _provider.scan();
              },
            ),
            ListTile(
              leading: Icon(
                  Icons.folder_open_rounded, color: AppColors.success),
              title: const Text('Chọn thư mục khác',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _pickFolder();
              },
            ),
            ListTile(
              leading: const Icon(Icons.link_off_rounded, color: Colors.red),
              title: const Text(
                  'Bỏ chọn thư mục (dừng quét)',
                  style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _provider.forgetFolder();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TextDeviceProvider>();

    // Nền tảng không hỗ trợ quét (iOS/Linux/Windows): chọn tệp thống nhất.
    if (!provider.supported) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          _DeviceInfoCard(
            text: 'Chọn file từ thiết bị để thêm vào thư viện\nvà tự động mở',
          ),
          const SizedBox(height: 16),
          _DevicePickButton(
            icon: Icons.upload_file_rounded,
            label: 'Chọn tệp từ thiết bị',
            subtitle: 'PDF · EPUB · DOCX · TXT · MD · SRT · LRC',
            color: AppColors.success,
            loading: _picking,
            onTap: () => _pickFile(),
          ),
          const SizedBox(height: 10),
          _DevicePickButton(
            icon: Icons.picture_as_pdf_rounded,
            label: 'Mở file PDF',
            subtitle: 'Định dạng .pdf',
            color: AppColors.danger,
            loading: _picking,
            onTap: () => _pickFile(pdfOnly: true),
          ),
        ],
      );
    }

    if (!provider.hasFolder) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
        children: [
          _DeviceInfoCard(
            text: 'Quét toàn bộ một thư mục trên máy để xem danh sách tài '
                'liệu — như thư viện nhạc.\nChỉ cần chọn thư mục MỘT LẦN, '
                'lần sau mở app tự hiện danh sách.',
          ),
          const SizedBox(height: 16),
          _DeviceScanButton(
            loading: provider.isScanning,
            onTap: _pickFolder,
          ),
          const SizedBox(height: 24),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Hoặc chọn file riêng lẻ:',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          _DevicePickButton(
            icon: Icons.upload_file_rounded,
            label: 'Chọn tệp từ thiết bị',
            subtitle: 'PDF · EPUB · DOCX · TXT · MD · SRT · LRC',
            color: AppColors.success,
            loading: _picking,
            onTap: () => _pickFile(),
          ),
          const SizedBox(height: 10),
          _DevicePickButton(
            icon: Icons.picture_as_pdf_rounded,
            label: 'Mở file PDF',
            subtitle: 'Định dạng .pdf',
            color: AppColors.danger,
            loading: _picking,
            onTap: () => _pickFile(pdfOnly: true),
          ),
        ],
      );
    }

    // ── Đã có thư mục: header + danh sách quét (ảo hóa bằng SliverList.builder) ──
    final results = provider.search(widget.searchQuery);
    final scanningLabel = provider.scannedProgressCount > 0
        ? context.uiText(
            'Đang quét… (${provider.scannedProgressCount} tài liệu)')
        : context.uiText('Đang quét…');

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Folder header ────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: TabPalette.read.color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.folder_rounded,
                          color: TabPalette.read.color, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.folderLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              provider.isScanning
                                  ? scanningLabel
                                  : context.uiText(
                                      '${provider.count} tài liệu · '
                                      '.txt .md .docx .pdf .epub .lrc .srt .json'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (provider.isScanning)
                        _DeviceTabIconButton(
                          icon: Icon(
                            Icons.stop_circle_outlined,
                            color: AppColors.danger,
                            size: 18,
                          ),
                          onTap: () => provider.cancelScan(),
                        )
                      else
                        _DeviceTabIconButton(
                          icon: Icon(Icons.refresh_rounded,
                              color: TabPalette.read.color, size: 18),
                          onTap: () => provider.scan(),
                        ),
                      const SizedBox(width: 4),
                      _DeviceTabIconButton(
                        icon: const Icon(Icons.more_horiz_rounded,
                            color: Colors.white54, size: 18),
                        onTap: _showFolderOptions,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ── Error / empty / initial scanning ─────────────────
                if (provider.error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      context.uiText('⚠️ Lỗi quét: ${provider.error}'),
                      style: const TextStyle(
                          color: AppColors.danger, fontSize: 12),
                    ),
                  ),

                if (provider.isScanning && provider.entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        CircularProgressIndicator(
                            color: TabPalette.read.color, strokeWidth: 2),
                        const SizedBox(height: 12),
                        Text(
                          scanningLabel,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => provider.cancelScan(),
                          icon: const Icon(Icons.stop_rounded, size: 16),
                          label: const Text('Dừng quét'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off_rounded,
                            size: 44, color: Colors.white24),
                        const SizedBox(height: 12),
                        Text(
                          widget.searchQuery.isNotEmpty
                              ? context.uiText('Không có tài liệu nào khớp '
                                  '"${widget.searchQuery}"')
                              : context.uiText(
                                  'Không tìm thấy file văn bản/PDF\ntrong thư mục này'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _pickFolder,
                          icon: const Icon(Icons.folder_open, size: 16),
                          label: const Text('Chọn thư mục khác'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TabPalette.read.color,
                            side: BorderSide(color: TabPalette.read.color),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (results.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final entry = results[index];
                return _DeviceEntryTile(
                  entry: entry,
                  onTap: () => widget.onOpenDeviceEntry(entry),
                );
              },
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(color: Colors.white12),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'File ngoài thư mục — chọn riêng lẻ:',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                _DevicePickButton(
                  icon: Icons.upload_file_rounded,
                  label: 'Chọn tệp từ thiết bị',
                  subtitle: 'PDF · EPUB · DOCX · TXT · MD · SRT · LRC',
                  color: AppColors.success,
                  loading: _picking,
                  onTap: () => _pickFile(),
                ),
                const SizedBox(height: 10),
                _DevicePickButton(
                  icon: Icons.picture_as_pdf_rounded,
                  label: 'Mở file PDF',
                  subtitle: 'Định dạng .pdf',
                  color: AppColors.danger,
                  loading: _picking,
                  onTap: () => _pickFile(pdfOnly: true),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Info card (hướng dẫn ngắn trên tab Thiết bị) ──────────
class _DeviceInfoCard extends StatelessWidget {
  final String text;

  const _DeviceInfoCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: Colors.white.withValues(alpha: 0.4),
            size: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Nút "Chọn thư mục & quét" ──────────────────────────────
class _DeviceScanButton extends StatelessWidget {
  final bool loading;
  final VoidCallback onTap;

  const _DeviceScanButton({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : () {
        SafeHaptics.mediumImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TabPalette.read.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: TabPalette.read.color.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: TabPalette.read.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: loading
                  ? Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: TabPalette.read.color),
                      ),
                    )
                  : Icon(Icons.folder_open_rounded,
                      color: TabPalette.read.color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chọn thư mục & quét',
                    style: TextStyle(
                      color: TabPalette.read.color,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Hiển thị tất cả tài liệu trong thư mục',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Nút icon nhỏ trong folder header ───────────────────────
class _DeviceTabIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;

  const _DeviceTabIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(9),
        ),
        child: icon,
      ),
    );
  }
}

// ── 1 file trong danh sách quét ─────────────────────────────
class _DeviceEntryTile extends StatelessWidget {
  final TextDeviceEntry entry;
  final VoidCallback onTap;

  const _DeviceEntryTile({required this.entry, required this.onTap});

  Color get _tileColor => switch (entry.ext) {
      'pdf' => AppColors.danger,
      'docx' || 'epub' => TabPalette.read.color,
      'lrc' || 'srt' => AppColors.warning,
      _ => AppColors.success,
    };

  Color get _tileIconBg => _tileColor.withValues(alpha: 0.15);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2235),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _tileIconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(entry.iconEmoji,
                      style: const TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.metaLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  size: 18, color: Colors.white24),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════� ═══════════════════════════════════════════════════════════

// ── Swipeable Card (Dismissible wrapper) ─────────────────
class _SwipeableCard extends StatelessWidget {
  final RecentFile file;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Future<void> Function() onDismiss;

  const _SwipeableCard({
    required this.file,
    required this.onTap,
    required this.onLongPress,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('${file.id}_${file.lastOpened.millisecondsSinceEpoch}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline, color: Colors.red, size: 20),
            SizedBox(width: 6),
            Text(
              'Xóa',
              style: TextStyle(
                color: Colors.red,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      confirmDismiss: (_) async {
        await onDismiss();
        return false; // Service xử lý UI update
      },
      child: RecentFileCard(
        file: file,
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}

// ── Cloud Entry Tile ─────────────────────────────────────
class _CloudEntryTile extends StatelessWidget {
  final TextLibraryEntry entry;
  final VoidCallback onTap;

  const _CloudEntryTile({
    required this.entry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        SafeHaptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: TabPalette.read.color.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0D3060), Color(0xFF1565C0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Text('☁️', style: TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(width: 12),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (entry.category != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: TabPalette.read.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            entry.category!,
                            style: const TextStyle(
                              color: Color(0xFF9C8FFF),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        context.uiText('${entry.wordCount} từ · ${entry.lineCount} dòng'),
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
            Icon(
              Icons.chevron_right,
              size: 18,
              color: Colors.white.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Device Pick Button ───────────────────────────────────
class _DevicePickButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final bool loading;
  final VoidCallback onTap;

  const _DevicePickButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading
          ? null
          : () {
              SafeHaptics.mediumImpact();
              onTap();
            },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: color.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: loading
                  ? Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: color,
                        ),
                      ),
                    )
                  : Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: color.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tab Badge ────────────────────────────────────────────
class _TabBadge extends StatelessWidget {
  final int count;
  const _TabBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

// ── Header Icon Button ───────────────────────────────────
class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}

// ── Section Header ───────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String emoji;
  final String title;
  final int count;

  const _SectionHeader({
    required this.emoji,
    required this.title,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              context.uiText('$count'),
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
