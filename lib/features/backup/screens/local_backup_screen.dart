// lib/features/backup/screens/local_backup_screen.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Màn hình DUY NHẤT cho sao lưu cục bộ.
//
// Tối giản có chủ đích: MỘT hành động chính (Xuất), MỘT hành động phụ
// (Kiểm tra/xem trước tệp nhập), MỘT màu nhấn (AppColors.jade). Khôi phục chỉ
// mở sau khi xem trước + xác nhận, CHỈ thêm id mới, có nhật ký rollback.
//
// Mọi chuỗi chrome đi qua `localized_material.dart` + `uiText` với bản dịch
// English (và bản địa T2) trong catalog i18n — Rule #5 AGENTS.md.

import 'package:in4up/core/files/export_destination.dart';
import 'package:in4up/core/files/export_destination_service.dart';
import 'package:in4up/core/files/widgets/export_destination_tile.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../services/local_backup_restore.dart';
import '../services/local_backup_schema.dart';
import '../services/local_backup_service.dart';

class LocalBackupScreen extends StatefulWidget {
  const LocalBackupScreen({super.key});

  static MaterialPageRoute<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const LocalBackupScreen());

  @override
  State<LocalBackupScreen> createState() => _LocalBackupScreenState();
}

class _LocalBackupScreenState extends State<LocalBackupScreen> {
  final LocalBackupService _service = LocalBackupService();
  final ExportDestinationService _destinationService =
      ExportDestinationService.instance;

  ExportDestinationSession? _session;
  LocalBackupPreview? _preview;
  LocalBackupEnvelope? _envelope;
  String? _inlineError;
  bool _busy = false;
  bool _restoreBlocked = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    // Fail-closed: nhật ký pending/hỏng khoá ghi mới và KHÔNG tự xoá dữ liệu.
    final recovery = await _service.recoverInterruptedRestore();
    final session = await _destinationService.openSession();
    if (!mounted) return;
    setState(() {
      _session = session;
      _restoreBlocked = !recovery.canApplyNewRestore;
      if (_restoreBlocked) {
        _inlineError = context.uiText(
          'Phiên khôi phục trước gián đoạn — đã khoá ghi mới; dữ liệu không bị xoá.',
        );
      }
    });
  }

  Future<void> _acknowledgeJournal() async {
    setState(() => _busy = true);
    final cleared = await _service.acknowledgeInterruptedJournal();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _restoreBlocked = !cleared;
      _inlineError = cleared
          ? null
          : context.uiText('Không xoá được nhật ký; vẫn khoá ghi mới');
    });
  }

  String _errorMessage(BuildContext context, LocalBackupOutcome outcome) {
    switch (outcome.kind) {
      case LocalBackupOutcomeKind.cancelled:
        return context.uiText('Đã huỷ');
      case LocalBackupOutcomeKind.tooLarge:
        return context.uiText('Tệp vượt quá 8 MiB');
      case LocalBackupOutcomeKind.noSpace:
        return context.uiText('Hết dung lượng lưu');
      case LocalBackupOutcomeKind.permissionDenied:
        return context.uiText('Không có quyền lưu tệp');
      case LocalBackupOutcomeKind.invalidFile:
        return context.uiText('Tệp không hợp lệ hoặc bị hỏng');
      case LocalBackupOutcomeKind.writeFailed:
      default:
        return context.uiText('Không xuất được tệp');
    }
  }

  Future<void> _export() async {
    final session = _session;
    if (session == null || _busy) return;
    setState(() => _busy = true);
    final outcome = await _service.exportToDestination(session: session);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _inlineError = outcome.isOk ? null : _errorMessage(context, outcome);
    });
    if (outcome.kind == LocalBackupOutcomeKind.exported &&
        outcome.savedFile != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText('Đã lưu: ${outcome.savedFile!.displayPath}')),
        ),
      );
    }
  }

  Future<void> _previewFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    final outcome = await _service.pickAndPreview();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _inlineError = outcome.isOk ||
              outcome.kind == LocalBackupOutcomeKind.cancelled
          ? null
          : _errorMessage(context, outcome);
      if (outcome.kind == LocalBackupOutcomeKind.preview) {
        _preview = outcome.preview;
        _envelope = outcome.envelope;
      }
    });
  }


  Future<void> _applyRestore(LocalBackupPreview preview) async {
    final envelope = _envelope;
    if (envelope == null || _busy || _restoreBlocked || preview.newIds.isEmpty) {
      return;
    }
    final confirmed = await showAppGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.uiText('Xác nhận khôi phục')),
        content: Text(
          context.uiText(
            'Chỉ thêm bản ghi mới. Không xoá, không ghi đè bản trùng hoặc xung đột; tự rollback nếu có lỗi. Không bao phủ PDF/âm thanh/ảnh/model/từ điển.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.uiText('Đã huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.uiText('Áp dụng bản ghi mới')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final ticket = buildRestoreConfirmation(
      envelope: envelope,
      preview: preview,
    );
    final result = await _service.applyConfirmation(ticket);
    if (!mounted) return;
    final refreshed = buildLocalBackupPreview(
      envelope: envelope,
      localSections: _service.collectCanonicalLocalSections(),
    );
    setState(() {
      _busy = false;
      _preview = refreshed;
      if (!result.isOk) {
        _restoreBlocked = result.kind == LocalRestoreOutcomeKind.blocked;
        _inlineError = result.kind == LocalRestoreOutcomeKind.blocked
            ? context.uiText(
                'Nhật ký chưa xử lý — đã khoá ghi mới, dữ liệu không bị xoá.',
              )
            : result.rollbackIncomplete
                ? context.uiText(
                    'Khôi phục lỗi; có bản ghi đã đổi ngoài phiên này nên không tự xoá',
                  )
                : context.uiText('Khôi phục thất bại, đã rollback');
      } else {
        _inlineError = result.journalClearFailed
            ? context.uiText('Đã thêm bản ghi mới; còn tệp nhật ký cũ')
            : null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isOk
              ? context.uiText('Đã thêm các bản ghi mới')
              : context.uiText('Khôi phục thất bại, đã rollback'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        title: Text(
          context.uiText('Sao lưu cục bộ an toàn'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(
            child: AppleGlassAmbientBackdrop(accentColor: AppColors.jade),
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppleBentoCard(
                padding: const EdgeInsets.all(16),
                accentTint: AppColors.jade,
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.uiText(
                        'Xuất dữ liệu học ra tệp trên máy bạn; không tải lên mạng.',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.uiText('Dữ liệu được xuất'),
                      style: const TextStyle(
                        color: AppColors.jade,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.uiText(
                        'Từ/cụm từ & nghĩa, 3 điểm ôn SM-2, ngôn ngữ/chủ đề, nút khái niệm, từ đã lưu và cài đặt giao diện/học được phép.',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.uiText('Không được xuất'),
                      style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.uiText(
                        'Tệp PDF/âm thanh/ảnh, model, bộ từ điển, khoá API, token và thông tin đăng nhập. Không tự xoá hay ghi đè dữ liệu có sẵn.',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppleBentoCard(
                padding: const EdgeInsets.all(12),
                accentTint: AppColors.jade,
                borderRadius: BorderRadius.circular(16),
                child: ExportDestinationPickerCard(
                  session: _session,
                  service: _destinationService,
                  onChanged: () => setState(() {}),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _busy || _session == null ? null : _export,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.jade,
                    foregroundColor: AppColors.bgBase,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.backup_rounded),
                  label: Text(
                    context.uiText(_busy ? 'Đang xuất…' : 'Xuất sao lưu'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _previewFile,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.jade,
                    side: BorderSide(
                      color: AppColors.jade.withValues(alpha: 0.6),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(
                    context.uiText('Kiểm tra tệp sao lưu'),
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
              if (_inlineError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _inlineError!,
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontSize: 12,
                  ),
                ),
                if (_restoreBlocked) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : _acknowledgeJournal,
                    child: Text(
                      context.uiText('Bỏ qua nhật ký (giữ nguyên dữ liệu)'),
                    ),
                  ),
                ],
              ],
              if (preview != null) ...[
                const SizedBox(height: 16),
                _PreviewCard(
                  preview: preview!,
                  isApplying: _busy,
                  restoreBlocked: _restoreBlocked,
                  onApply: preview!.newIds.isEmpty
                      ? null
                      : () => _applyRestore(preview!),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    required this.isApplying,
    required this.restoreBlocked,
    required this.onApply,
  });

  final LocalBackupPreview preview;
  final bool isApplying;
  final bool restoreBlocked;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    return AppleBentoCard(
      padding: const EdgeInsets.all(16),
      accentTint: AppColors.jade,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText('Kết quả kiểm tra'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText('Bản ghi mới: ${preview.newIds.length}'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Text(
            context.uiText('Trùng khớp: ${preview.identicalIds.length}'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Text(
            context.uiText(
              'Trùng id, nội dung khác: ${preview.conflicts.length}',
            ),
            style: TextStyle(
              color: preview.conflicts.isEmpty
                  ? Colors.white70
                  : AppColors.warning,
              fontSize: 12,
            ),
          ),
          if (preview.skippedRecords > 0)
            Text(
              context.uiText(
                'Bản ghi bỏ qua khi xuất: ${preview.skippedRecords}',
              ),
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          const SizedBox(height: 10),
          Text(
            context.uiText(
              'Chỉ thêm bản ghi mới sau khi bạn xác nhận; Bản trùng/xung đột không tự thay thế dữ liệu hiện có.',
            ),
            style: const TextStyle(
              color: AppColors.jade,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (onApply != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: FilledButton.icon(
                onPressed: isApplying ? null : onApply,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.jade,
                  foregroundColor: AppColors.bgBase,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: Text(
                  context.uiText('Áp dụng bản ghi mới'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
