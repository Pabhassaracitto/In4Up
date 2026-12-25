// lib/features/ocr/ocr_result_dialog.dart
//
// Màn preview + SỬA ĐƯỢC kết quả OCR trước khi nạp (ADR-0009 · OCR-001).
//
// BẮT BUỘC có bước này: OCR là best-effort — phông lạ, ảnh mờ, trang nghiêng
// đều sinh nhiễu. Nạp thẳng kết quả thô vào TextProvider sẽ đưa rác vào
// pipeline CEFR/POS và vào SRS của người học.
//
// i18n (rule vàng #5): literal tiếng Việt ở đây đều là giá trị `vi` của ARB
// hoặc đã có trong tool/legacy_ui_english_overrides.json ('Nạp vào Đọc',
// 'Hủy', '{value0} từ · {value1} dòng').

import 'dart:io' show File;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import 'ocr_ai_refine_service.dart';
import 'ocr_scan_pdf.dart';
import 'ocr_scan_session.dart';
import 'ocr_study_document.dart';
import 'ocr_source_viewer.dart';
import '../../core/theme/tab_palette.dart';

enum OcrDraftAction { accept, addPages, retryPage }

/// Kết quả người dùng đã xác nhận từ [OcrResultDialog].
class OcrDraft {
  /// Văn bản (user có thể đã sửa tay trước khi xác nhận).
  final String content;

  /// Tiêu đề đề xuất (lấy từ tên file ảnh, không phải chuỗi hard-code).
  final String title;

  /// Đường dẫn ẢNH NGUỒN — giữ làm evidence để reopen đúng nguồn
  /// (rule vàng #3).
  final String? imagePath;
  final List<OcrStudyPage> pages;
  final OcrDraftAction action;
  final int pageIndex;

  const OcrDraft({
    required this.content,
    required this.title,
    this.imagePath,
    this.pages = const [],
    this.action = OcrDraftAction.accept,
    this.pageIndex = 0,
  });
}

class OcrResultDialog extends StatefulWidget {
  final String initialText;
  final String? imagePath;
  final String suggestedTitle;
  final List<OcrStudyPage>? pages;
  final int initialPage;
  final bool partial;
  final int? plannedPages;
  final bool allowEmpty;
  final bool canAddPages;
  final bool canRetryPage;
  final Future<void> Function(List<OcrStudyPage>, String)? onExportPdf;

  const OcrResultDialog({
    super.key,
    required this.initialText,
    required this.suggestedTitle,
    this.imagePath,
    this.pages,
    this.initialPage = 0,
    this.partial = false,
    this.plannedPages,
    this.allowEmpty = false,
    this.canAddPages = false,
    this.canRetryPage = false,
    this.onExportPdf,
  });

  /// Mở dialog. Trả về null nếu user hủy.
  static Future<OcrDraft?> show(
    BuildContext context, {
    required String text,
    required String suggestedTitle,
    String? imagePath,
    List<OcrStudyPage>? pages,
    int initialPage = 0,
    bool partial = false,
    int? plannedPages,
    bool allowEmpty = false,
    bool canAddPages = false,
    bool canRetryPage = false,
    Future<void> Function(List<OcrStudyPage>, String)? onExportPdf,
  }) {
    return showDialog<OcrDraft>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OcrResultDialog(
        initialText: text,
        suggestedTitle: suggestedTitle,
        imagePath: imagePath,
        pages: pages,
        initialPage: initialPage,
        partial: partial,
        plannedPages: plannedPages,
        allowEmpty: allowEmpty,
        canAddPages: canAddPages,
        canRetryPage: canRetryPage,
        onExportPdf: onExportPdf,
      ),
    );
  }

  @override
  State<OcrResultDialog> createState() => _OcrResultDialogState();
}

class _OcrResultDialogState extends State<OcrResultDialog> {
  late final TextEditingController _ctrl;
  late final List<OcrStudyPage> _pages;
  late int _pageIndex;
  bool _isRefining = false;
  bool _isExporting = false;
  bool _submitted = false;
  bool _showingBeforeAi = false;
  String? _beforeAiText;
  String? _aiText;

  @override
  void initState() {
    super.initState();
    _pages = List.of(
      widget.pages ??
          [OcrStudyPage(text: widget.initialText, imagePath: widget.imagePath)],
    );
    _pageIndex = widget.initialPage.clamp(0, _pages.length - 1);
    _ctrl = TextEditingController(text: _pages[_pageIndex].text);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _refineWithAi() async {
    if (_isRefining || !OcrAiRefinePolicy.shouldOffer(_ctrl.text)) return;
    final input = _ctrl.text;
    setState(() => _isRefining = true);
    try {
      final refined = await OcrAiRefineService.instance.refine(input);
      if (!mounted) return;
      setState(() {
        _beforeAiText = input;
        _aiText = refined;
        _showingBeforeAi = false;
        _ctrl.value = TextEditingValue(
          text: refined,
          selection: TextSelection.collapsed(offset: refined.length),
        );
      });
    } on OcrAiRefineException catch (error) {
      if (!mounted) return;
      _showRefineFailure(error);
    } catch (error) {
      if (!mounted) return;
      _showRefineFailure(
        OcrAiRefineException(OcrAiRefineError.requestFailed, '$error'),
      );
    } finally {
      if (mounted) setState(() => _isRefining = false);
    }
  }

  /// PSRC-209: mỗi mã lỗi có ĐÚNG một câu hướng dẫn — người dùng biết ngay
  /// thiếu gì (provider / model / API key / mạng / routing), không còn câu
  /// chung "kiểm tra cấu hình AI".
  void _showRefineFailure(OcrAiRefineException error) {
    debugPrint(
      'OCR refine lỗi: ${error.code.name}'
      '${error.detail == null ? '' : ' — ${error.detail}'}',
    );
    final label = (error.detail ?? '').trim();
    var message = context.uiText(_refineFailureMessage(error.code));
    if (label.isNotEmpty && _mentionsProvider(error.code)) {
      message = '$message ($label)';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 7),
      ),
    );
  }

  /// Nhãn tiếng Việt = KEY trong `tool/priority_native_pack.json` (rule vàng
  /// #5) — sửa chữ ở đây thì phải sửa cả pack rồi chạy lại máy sinh.
  ///
  /// Mỗi thông điệp phải là MỘT literal trên một dòng: bộ quét i18n
  /// (`test/ocr/ocr_i18n_coverage_test.dart`) tra từng literal trong catalog,
  /// nên chuỗi bị nối bằng `+` sẽ không khớp key và bị coi là thiếu bản dịch.
  static String _refineFailureMessage(OcrAiRefineError code) {
    switch (code) {
      case OcrAiRefineError.noProvider:
        return 'Chưa bật nhà cung cấp AI nào. Mở Cài đặt → Quản lý Model AI → Server & API để thêm và bật một nhà cung cấp.';
      case OcrAiRefineError.noModel:
        return 'Nhà cung cấp AI đang bật nhưng chưa chọn model. Mở Cài đặt → Quản lý Model AI → Server & API để chọn model.';
      case OcrAiRefineError.offlineOnly:
        return 'Định tuyến AI Chat đang đặt “Chỉ offline”. Đổi sang “Ưu tiên online” trong Cài đặt → Quản lý Model AI → Server & API.';
      case OcrAiRefineError.noNetwork:
        return 'Không có kết nối mạng. Kết nối Wi-Fi hoặc dữ liệu di động rồi thử lại.';
      case OcrAiRefineError.missingApiKey:
        return 'Nhà cung cấp AI chưa có API key. Nhập API key trong Cài đặt → Quản lý Model AI → Server & API.';
      case OcrAiRefineError.unauthorized:
        return 'API key của nhà cung cấp AI không hợp lệ hoặc đã hết hạn. Kiểm tra lại trong Cài đặt → Quản lý Model AI → Server & API.';
      case OcrAiRefineError.rateLimited:
        return 'Nhà cung cấp AI đang giới hạn truy vấn. Chờ một lát rồi thử lại.';
      case OcrAiRefineError.timeout:
        return 'Hết thời gian chờ nhà cung cấp AI. Kiểm tra kết nối rồi thử lại.';
      case OcrAiRefineError.tooLong:
        return 'Văn bản quá dài để tinh chỉnh một lần. Chọn ít dòng hơn rồi thử lại.';
      case OcrAiRefineError.emptyOutput:
        return 'AI không trả về nội dung nào. Thử lại hoặc chọn model khác trong Cài đặt → Quản lý Model AI → Server & API.';
      case OcrAiRefineError.emptyInput:
      case OcrAiRefineError.requestFailed:
        return 'Không thể tinh chỉnh lúc này. Kiểm tra cấu hình AI và kết nối rồi thử lại.';
    }
  }

  /// Chỉ ghép nhãn provider khi nhãn đó là thứ người dùng cần đối chiếu.
  static bool _mentionsProvider(OcrAiRefineError code) {
    switch (code) {
      case OcrAiRefineError.noModel:
      case OcrAiRefineError.missingApiKey:
      case OcrAiRefineError.unauthorized:
      case OcrAiRefineError.rateLimited:
        return true;
      case OcrAiRefineError.emptyInput:
      case OcrAiRefineError.noProvider:
      case OcrAiRefineError.offlineOnly:
      case OcrAiRefineError.noNetwork:
      case OcrAiRefineError.timeout:
      case OcrAiRefineError.tooLong:
      case OcrAiRefineError.emptyOutput:
      case OcrAiRefineError.requestFailed:
        return false;
    }
  }

  void _toggleAiComparison() {
    final before = _beforeAiText;
    final refined = _aiText;
    if (before == null || refined == null) return;
    final showOriginal = !_showingBeforeAi;
    final text = showOriginal ? before : refined;
    setState(() {
      _showingBeforeAi = showOriginal;
      _ctrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  void _changePage(int index) {
    if (_isRefining || _isExporting || index < 0 || index >= _pages.length)
      return;
    _pages[_pageIndex] = _pages[_pageIndex].withText(_ctrl.text);
    setState(() {
      _pageIndex = index;
      _ctrl.text = _pages[index].text;
      _beforeAiText = null;
      _aiText = null;
      _showingBeforeAi = false;
    });
  }

  bool get _canSaveImages =>
      widget.allowEmpty &&
      _pages.every(
        (page) => page.recognitionFailed && page.imagePath?.isNotEmpty == true,
      );

  void _submit([OcrDraftAction action = OcrDraftAction.accept]) {
    if (_submitted || _isRefining || _isExporting) return;
    _pages[_pageIndex] = _pages[_pageIndex].withText(_ctrl.text);
    final content = _pages
        .map((page) => page.text.trim())
        .where((text) => text.isNotEmpty)
        .join('\n\n');
    if (content.isEmpty && action == OcrDraftAction.accept && !_canSaveImages)
      return;
    _submitted = true;
    Navigator.of(context).pop(
      OcrDraft(
        content: content,
        title: widget.suggestedTitle,
        imagePath: _pages.first.imagePath,
        pages: List.unmodifiable(_pages),
        action: action,
        pageIndex: _pageIndex,
      ),
    );
  }

  Future<void> _exportPdf() async {
    if (_isExporting || _submitted || _isRefining) return;
    _pages[_pageIndex] = _pages[_pageIndex].withText(_ctrl.text);
    setState(() => _isExporting = true);
    try {
      final export = widget.onExportPdf ?? shareOcrScanPdf;
      await export(List.unmodifiable(_pages), widget.suggestedTitle);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.uiText(
                'Không xuất được PDF ảnh. Kiểm tra ảnh nguồn và dung lượng rồi thử lại.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // `previewPath` chỉ non-null khi ảnh thật sự đọc được → nhánh render dưới
    // dùng `if (previewPath != null)` là ĐỦ để flow-analysis promote, không cần
    // toán tử `!` (bản cũ viết `File(imagePath!)` bị analyzer bắt
    // unnecessary_non_null_assertion).
    final imagePath = _pages[_pageIndex].imagePath;
    final String? previewPath =
        imagePath != null &&
            imagePath.isNotEmpty &&
            File(imagePath).existsSync()
        ? imagePath
        : null;
    final failed = _pages.any((page) => page.recognitionFailed);
    final completed = _pages.where((page) => !page.recognitionFailed).length;
    final canExport =
        _pages.length <= OcrScanLimits.maxDocumentPages &&
        _pages.every((page) => page.imagePath?.isNotEmpty == true);

    return SafeArea(
      child: Dialog(
        backgroundColor: AppSurfaceTone.modal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ---- Header ----
              Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: TabPalette.read.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.text_snippet_outlined,
                        color: TabPalette.read.color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Kết quả quét',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        color: Colors.grey[500],
                        size: 20,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                  ],
                ),
              ),

              if (widget.partial)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      Text(
                        context.uiText(
                          failed
                              ? 'Kết quả chưa đầy đủ. Kiểm tra các trang trước khi lưu.'
                              : 'Kết quả chưa đầy đủ. Chỉ các trang đã xong được giữ lại.',
                        ),
                      ),
                      Text(
                        failed
                            ? context.uiText(
                                'Đã nhận dạng $completed/${widget.plannedPages ?? _pages.length} trang',
                              )
                            : context.uiText(
                                'Đã quét ${_pages.length}/${widget.plannedPages ?? _pages.length} trang',
                              ),
                      ),
                    ],
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: context.uiText('Trang trước'),
                    onPressed: _pageIndex > 0 && !_isRefining
                        ? () => _changePage(_pageIndex - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    context.uiText('Trang ${_pageIndex + 1}/${_pages.length}'),
                  ),
                  IconButton(
                    tooltip: context.uiText('Trang sau'),
                    onPressed: _pageIndex + 1 < _pages.length && !_isRefining
                        ? () => _changePage(_pageIndex + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              // ---- Body ----
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () =>
                                openOcrPageSource(context, _pages[_pageIndex]),
                            icon: const Icon(Icons.open_in_new),
                            label: Text(context.uiText('Mở nguồn trang')),
                          ),
                          if (widget.canAddPages)
                            TextButton.icon(
                              key: const ValueKey('ocr-preview-add-pages'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: _isRefining || _isExporting
                                  ? null
                                  : () => _submit(OcrDraftAction.addPages),
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              label: Text(context.uiText('Thêm trang')),
                            ),
                          if (canExport)
                            TextButton.icon(
                              key: const ValueKey('ocr-preview-export-pdf'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: _isRefining || _isExporting
                                  ? null
                                  : _exportPdf,
                              icon: _isExporting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.picture_as_pdf_outlined),
                              label: Text(
                                context.uiText(
                                  'Xuất PDF ảnh (không có lớp chữ)',
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (_pages[_pageIndex].recognitionFailed) ...[
                        Text(
                          context.uiText(
                            'Trang này chưa nhận dạng được. Có thể sửa chữ hoặc thử lại.',
                          ),
                        ),
                        if (widget.canRetryPage)
                          TextButton.icon(
                            key: const ValueKey('ocr-preview-retry-page'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: _isRefining || _isExporting
                                ? null
                                : () => _submit(OcrDraftAction.retryPage),
                            icon: const Icon(Icons.refresh),
                            label: Text(context.uiText('Thử lại trang này')),
                          ),
                      ],
                      if (previewPath != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(previewPath),
                            height: 132,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(height: 0),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        'Kiểm tra và sửa chữ trước khi nạp',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _ctrl,
                        readOnly: _isRefining,
                        onChanged: (value) {
                          if (_aiText != null && !_showingBeforeAi) {
                            _aiText = value;
                          }
                        },
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.6,
                        ),
                        maxLines: 14,
                        minLines: 6,
                        decoration: _inputDecoration(),
                      ),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _ctrl,
                        builder: (_, value, __) {
                          final words = value.text
                              .split(RegExp(r'\s+'))
                              .where((w) => w.isNotEmpty)
                              .length;
                          final lines = value.text
                              .split('\n')
                              .where((l) => l.trim().isNotEmpty)
                              .length;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  // Chuỗi mẫu đã có trong overrides ('{value0} từ ·
                                  // {value1} dòng') — dùng uiText để template bắt được.
                                  context.uiText('$words từ · $lines dòng'),
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              if (OcrAiRefinePolicy.shouldOffer(
                                value.text,
                              )) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _isRefining
                                        ? null
                                        : _refineWithAi,
                                    icon: _isRefining
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.auto_fix_high_rounded,
                                          ),
                                    label: Text(
                                      _isRefining
                                          ? 'Đang tinh chỉnh...'
                                          : 'Tinh chỉnh bằng AI',
                                    ),
                                  ),
                                ),
                              ],
                              if (_aiText != null)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton(
                                    onPressed: _toggleAiComparison,
                                    child: Text(
                                      _showingBeforeAi
                                          ? 'Xem bản AI'
                                          : 'Xem bản trước AI',
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // ---- Footer ----
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('ocr-preview-cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Hủy'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _ctrl,
                        builder: (_, value, __) {
                          final hasText =
                              value.text.trim().isNotEmpty ||
                              _pages.asMap().entries.any(
                                (entry) =>
                                    entry.key != _pageIndex &&
                                    entry.value.text.trim().isNotEmpty,
                              );
                          final canSave =
                              !_isRefining &&
                              !_isExporting &&
                              (hasText || _canSaveImages);
                          return ElevatedButton.icon(
                            onPressed: canSave ? () => _submit() : null,
                            icon: const Icon(Icons.save_alt),
                            label: Text(
                              !hasText && _canSaveImages
                                  ? context.uiText(
                                      'Lưu ảnh & trang chưa nhận dạng',
                                    )
                                  : 'Nạp vào Đọc',
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: TabPalette.read.color),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}
