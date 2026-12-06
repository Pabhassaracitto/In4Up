// PSRC-UPDATE-001 — hộp thoại «Có bản mới».
//
// Ba quyết định về hành vi, mỗi cái có lý do:
//
// 1. KHÔNG chặn app. Đây là sheet, không phải dialog cưỡng bức. Người dùng
//    mở app để học, không phải để cài phần mềm.
//
// 2. BA lựa chọn, không phải hai: «Cài bản mới» / «Để sau» / «Bỏ qua bản
//    này». Thiếu «bỏ qua» thì người dùng bị làm phiền MỖI lần mở app cho
//    đến khi cài — đó là kiểu quấy rối khiến người ta gỡ app. «Để sau» nhắc
//    lại lần mở sau; «Bỏ qua» im cho đến bản kế tiếp.
//
// 3. KHÔNG tự tải file. Nút chỉ mở trang Release bằng trình duyệt, để trình
//    cài đặt của hệ điều hành lo phần còn lại. Xem lý do đầy đủ trong
//    `update_check_service.dart`.

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

// `localized_material` export toàn bộ material (đã ẩn `Text` gốc) và
// cung cấp `Text` tự dịch — nên KHÔNG import material trực tiếp ở đây:
// hai import cùng tên `Text` là lỗi ambiguous_import.
import '../../core/language/localized_material.dart';
import '../../core/theme/app_colors.dart';
import '../../services/update_check_service.dart';

/// Hiện sheet thông báo bản mới. Trả `true` nếu người dùng chọn «Bỏ qua».
Future<bool> showUpdateAvailableSheet(
  BuildContext context, {
  required UpdateCheckResult result,
  UpdateCheckService? service,
}) async {
  final release = result.release;
  if (release == null) return false;
  final svc = service ?? UpdateCheckService.instance;

  final skipped = await showAppGlassModalSheet<bool>(
    context: context,
    builder: (ctx) => _UpdateAvailableSheet(
      result: result,
      release: release,
      onSkip: () => svc.skipVersion(release.version.short),
    ),
  );
  return skipped == true;
}

class _UpdateAvailableSheet extends StatelessWidget {
  const _UpdateAvailableSheet({
    required this.result,
    required this.release,
    required this.onSkip,
  });

  final UpdateCheckResult result;
  final AppRelease release;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final current = result.current?.short ?? '?';
    final notes = release.notes.trim();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    // Dùng màu tab Nhớ (jade-nhớ) — đây là tin tốt, không
                    // phải cảnh báo; đỏ/cam sẽ làm người dùng tưởng có lỗi.
                    color: AppColors.accentRemember.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.system_update_alt_rounded,
                    color: AppColors.accentRemember,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.uiText('Có bản mới: {value0}')
                            .replaceFirst('{value0}', release.version.short),
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context
                            .uiText('Bạn đang dùng {value0}')
                            .replaceFirst('{value0}', current),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              // Changelog giới hạn chiều cao: release dài không được đẩy
              // hai nút hành động ra khỏi màn hình.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: SingleChildScrollView(
                  child: Text(
                    notes,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            // Nút chính: mở trang tải. KHÔNG tự tải — xem ghi chú đầu file.
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _open(context, release),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(context.uiText('Mở trang tải bản mới')),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentRemember,
                  foregroundColor: AppColors.textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(context.uiText('Để sau')),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      onSkip();
                      Navigator.of(context).pop(true);
                    },
                    child: Text(
                      context.uiText('Bỏ qua bản này'),
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, AppRelease release) async {
    // Ưu tiên trang Release (có changelog + mọi nền tảng), không ưu tiên
    // tải thẳng APK: người dùng Web/Windows/iOS cũng mở cùng một chỗ này.
    final uri = Uri.parse(release.pageUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('⚠️ UPDATE: không mở được trang tải ($e)');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiText('Không mở được trình duyệt')),
          ),
        );
      }
    }
  }
}
