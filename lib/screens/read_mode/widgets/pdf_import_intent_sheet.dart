// lib/screens/read_mode/widgets/pdf_import_intent_sheet.dart
//
// READ-IMPORT-001 (PLAN-056 · ADR-0054) — Bảng hỏi ý định thông minh khi
// người dùng nhập tệp PDF.
//
// Cho phép chọn rõ ràng giữa:
//   1. Mở nguyên bản trang PDF (`PdfReaderScreen`)
//   2. Trích xuất thành Văn bản học sâu (`ReadMode`) — trích xuất tức thì nếu
//      có sẵn lớp chữ (`textLayer`), hoặc mở luồng quét OCR hàng loạt nếu là
//      PDF bản chụp (`scanned`).

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';

import '../../../features/ocr/ocr_service.dart';
import '../../../features/pdf_reader/services/pdf_text_layer_probe.dart';
import '../services/unified_read_import_service.dart';
import '../../../core/theme/tab_palette.dart';
/// Hành động người dùng chọn trên [PdfImportIntentSheet].
enum PdfChosenAction {
  /// Mở trình xem trang PDF cố định (`PdfReaderScreen`).
  openPdfViewer,

  /// Trích xuất lớp chữ có sẵn sang Text Studio (`ReadMode`).
  extractToReadMode,

  /// Mở PDF Reader và bật ngay bảng quét OCR hàng loạt cho PDF scan.
  scanOcrToReadMode,
}

class PdfIntentDecision {
  const PdfIntentDecision({
    required this.action,
    this.rememberChoice = false,
    this.resetRememberedChoice = false,
  });

  final PdfChosenAction action;
  final bool rememberChoice;
  final bool resetRememberedChoice;
}

class PdfImportIntentSheet extends StatefulWidget {
  const PdfImportIntentSheet({
    super.key,
    required this.title,
    required this.probe,
    this.currentDefaultIntent = PdfDefaultOpenIntent.askEveryTime,
  });

  final String title;
  final PdfImportProbeSummary probe;
  final PdfDefaultOpenIntent currentDefaultIntent;

  static Future<PdfIntentDecision?> show(
    BuildContext context, {
    required String title,
    required PdfImportProbeSummary probe,
    PdfDefaultOpenIntent currentDefaultIntent =
        PdfDefaultOpenIntent.askEveryTime,
  }) {
    return showAppGlassModalSheet<PdfIntentDecision>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PdfImportIntentSheet(
        title: title,
        probe: probe,
        currentDefaultIntent: currentDefaultIntent,
      ),
    );
  }

  @override
  State<PdfImportIntentSheet> createState() => _PdfImportIntentSheetState();
}

class _PdfImportIntentSheetState extends State<PdfImportIntentSheet> {
  bool _rememberChoice = false;
  bool _resetRemembered = false;

  bool get _isScanned => widget.probe.textLayerKind == PdfTextLayerKind.scanned;
  bool get _hasTextLayer =>
      widget.probe.textLayerKind == PdfTextLayerKind.textLayer;

  void _select(PdfChosenAction action) {
    SafeHaptics.selectionClick();
    Navigator.of(context).pop(
      PdfIntentDecision(
        action: action,
        rememberChoice:
            _rememberChoice && action != PdfChosenAction.scanOcrToReadMode,
        resetRememberedChoice: _resetRemembered,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageCount = widget.probe.pageCount;
    final ocrSupported = OcrService.instance.isAvailable;
    final hasSavedPreference =
        widget.currentDefaultIntent != PdfDefaultOpenIntent.askEveryTime &&
            !_resetRemembered;

    return AppleGlassSurface(      key: const Key('pdf-import-intent-sheet'),
      // GLASS-SYNC-001: khung kính Sara (nền đại dương + vân jade)
      // khi bật gương; tắt gương ⇒ nền đặc y như trước.
      layer: AppGlassLayer.sheet,
      solidColor: AppSurfaceTone.modal,
      borderRadius: const BorderRadius.vertical(
          top: Radius.circular(22)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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

              // ── Header + File Metadata ──
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppColors.danger,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.uiText('Chọn cách mở tài liệu PDF'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Tên file là nội dung người dùng ⇒ dùng material.Text.
                        material.Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Probe Status Pill ──
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (pageCount > 0)
                    _StatusBadge(
                      icon: Icons.auto_stories_outlined,
                      label: context.uiText('$pageCount trang'),
                      color: const Color(0xFF90CAF9),
                    ),
                  if (_hasTextLayer)
                    _StatusBadge(
                      icon: Icons.check_circle_outline_rounded,
                      label: context.uiText('Có sẵn lớp chữ'),
                      color: const Color(0xFF66BB6A),
                    )
                  else if (_isScanned)
                    _StatusBadge(
                      icon: Icons.document_scanner_outlined,
                      label: context.uiText('Bản chụp scan (chưa có lớp chữ)'),
                      color: AppColors.warning,
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Option A: Mở nguyên bản trang PDF ──
              _IntentOptionCard(
                tapKey: const Key('pdf-intent-open-viewer'),
                icon: Icons.menu_book_rounded,
                color: AppColors.danger,
                title: context.uiText('Mở nguyên bản trang PDF'),
                subtitle: context.uiText(
                  'Giữ nguyên bố cục dàn trang, mục lục, phóng to và ghi chú trực tiếp',
                ),
                onTap: () => _select(PdfChosenAction.openPdfViewer),
              ),
              const SizedBox(height: 10),

              // ── Option B: Văn bản học sâu (Extract hoặc OCR) ──
              if (!_isScanned)
                _IntentOptionCard(
                  tapKey: const Key('pdf-intent-extract-read'),
                  icon: Icons.auto_awesome_rounded,
                  color: TabPalette.read.color,
                  title: context.uiText('Trích xuất sang Văn bản học sâu'),
                  subtitle: context.uiText(
                    'Tách dòng thông minh, tô màu từ vựng, hiện IPA và dịch song ngữ',
                  ),
                  onTap: () => _select(PdfChosenAction.extractToReadMode),
                )
              else if (ocrSupported)
                _IntentOptionCard(
                  tapKey: const Key('pdf-intent-ocr-read'),
                  icon: Icons.document_scanner_rounded,
                  color: TabPalette.read.color,
                  title: context.uiText('Quét OCR sang Văn bản học sâu'),
                  subtitle: context.uiText(
                    'Nhận dạng chữ từ trang ảnh scan để dịch song ngữ và tra từ',
                  ),
                  onTap: () => _select(PdfChosenAction.scanOcrToReadMode),
                )
              else
                _IntentOptionCard(
                  tapKey: const Key('pdf-intent-extract-read-fallback'),
                  icon: Icons.text_snippet_outlined,
                  color: const Color(0xFF78909C),
                  title: context.uiText('Thử trích xuất chữ sang chế độ Đọc'),
                  subtitle: context.uiText(
                    'Tài liệu có vẻ là bản scan; OCR trực tiếp chỉ hỗ trợ trên Android/iOS',
                  ),
                  onTap: () => _select(PdfChosenAction.extractToReadMode),
                ),

              if (!_isScanned) ...[
                const SizedBox(height: 10),
                InkWell(
                  key: const Key('pdf-intent-remember-toggle'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    SafeHaptics.selectionClick();
                    setState(() => _rememberChoice = !_rememberChoice);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _rememberChoice,
                            activeColor: TabPalette.read.color,
                            onChanged: (val) {
                              setState(() => _rememberChoice = val ?? false);
                            },
                          ),
                          Expanded(
                            child: Text(
                              context.uiText('Nhớ lựa chọn này cho lần sau'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              if (hasSavedPreference) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('pdf-intent-reset-default'),
                    onPressed: () {
                      SafeHaptics.selectionClick();
                      setState(() {
                        _resetRemembered = true;
                        _rememberChoice = false;
                      });
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: Text(
                      context.uiText('Đặt lại về luôn hỏi mỗi lần mở PDF'),
                      style: const TextStyle(fontSize: 12),
                    ),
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _IntentOptionCard extends StatelessWidget {
  const _IntentOptionCard({
    required this.tapKey,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key tapKey;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.58),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: color.withValues(alpha: 0.65),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
