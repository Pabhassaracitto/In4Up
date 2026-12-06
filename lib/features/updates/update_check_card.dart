// PSRC-UPDATE-001 — thẻ «Phiên bản» trong màn Cài đặt.
//
// Thẻ này làm ba việc:
//   1. Nói người dùng đang chạy bản nào (câu hỏi hay gặp khi báo lỗi).
//   2. Cho phép KIỂM TRA THỦ CÔNG — quan trọng vì tự động chỉ chạy mỗi 6
//      giờ; người vừa đọc changelog trên GitHub cần cách hỏi ngay.
//   3. Hiện trạng thái và, khi có bản mới, cho mở trang tải hoặc bỏ qua.
//
// Không có nút «tự động kiểm tra»: luôn bật, không cho tắt. Lý do: đây là
// app phân phối ngoài store, không có cơ chế cập nhật nền nào khác. Cho tắt
// nghĩa là cho phép người dùng tự kẹt ở bản có lỗ hổng mà không biết.


// `localized_material` export toàn bộ material (đã ẩn `Text` gốc) và
// cung cấp `Text` tự dịch — nên KHÔNG import material trực tiếp ở đây:
// hai import cùng tên `Text` là lỗi ambiguous_import.
import '../../core/language/localized_material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_glass.dart';
import '../../core/theme/tab_palette.dart';
import '../../services/update_check_service.dart';
import 'update_available_dialog.dart';

class UpdateCheckCard extends StatefulWidget {
  const UpdateCheckCard({super.key, this.service});

  /// Cho test bơm service giả — không gọi mạng thật trong test.
  final UpdateCheckService? service;

  @override
  State<UpdateCheckCard> createState() => _UpdateCheckCardState();
}

class _UpdateCheckCardState extends State<UpdateCheckCard> {
  late final UpdateCheckService _service =
      widget.service ?? UpdateCheckService.instance;

  UpdateCheckResult? _result;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // Chỉ ĐỌC phiên bản hiện tại lúc mở — KHÔNG gọi mạng. Mở màn cài đặt
    // không phải là yêu cầu kiểm tra cập nhật; gọi mạng ở đây sẽ làm màn
    // cài đặt chậm và tốn pin mà người dùng không yêu cầu.
    _loadCurrent();
  }

  Future<void> _loadCurrent() async {
    final current = await _service.currentVersion();
    if (!mounted) return;
    setState(() {
      _result = UpdateCheckResult(
        status: UpdateStatus.unknown,
        current: current,
      );
    });
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    final result = await _service.check(force: true);
    if (!mounted) return;
    setState(() {
      _result = result;
      _checking = false;
    });
    if (result.hasUpdate && mounted) {
      await showUpdateAvailableSheet(context, result: result, service: _service);
      // Sau khi người dùng bỏ qua, đọc lại để thẻ hiện «Đã bỏ qua bản…».
      if (mounted) setState(() => _result = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _result?.current;
    final status = _result?.status ?? UpdateStatus.unknown;
    final release = _result?.release;

    return AppleBentoCard(
      padding: EdgeInsets.zero,
      accentTint: TabPalette.remember.color,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: TabPalette.remember.color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_alt_rounded,
                color: TabPalette.remember.color,
              ),
            ),
            title: Text(
              context.uiText('Phiên bản ứng dụng'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current == null
                      ? context.uiText('Đang đọc phiên bản…')
                      : '${context.uiText('Bản đang dùng')}: ${current.full}',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _statusText(status, release),
                  style: TextStyle(
                    color: status == UpdateStatus.available
                        ? AppColors.accentRemember
                        : Colors.white54,
                    fontSize: 12,
                    fontWeight: status == UpdateStatus.available
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
            trailing: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    onPressed: _check,
                    child: Text(context.uiText('Kiểm tra')),
                  ),
          ),
          if (status == UpdateStatus.available && release != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _check,
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(context.uiText('Xem bản mới')),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentRemember,
                        foregroundColor: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () async {
                      await _service.skipVersion(release.version.short);
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context
                                .uiText('Sẽ không nhắc lại bản {value0}')
                                .replaceFirst(
                                    '{value0}', release.version.short),
                          ),
                        ),
                      );
                    },
                    child: Text(context.uiText('Bỏ qua')),
                  ),
                ],
              ),
            ),
          if (status == UpdateStatus.skipped && release != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context
                          .uiText('Đã bỏ qua bản {value0}')
                          .replaceFirst('{value0}', release.version.short),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await _service.clearSkip();
                      if (!mounted) return;
                      setState(() {});
                    },
                    child: Text(context.uiText('Nhắc lại')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _statusText(UpdateStatus status, AppRelease? release) {
    switch (status) {
      case UpdateStatus.upToDate:
        return context.uiText('Bạn đang dùng bản mới nhất');
      case UpdateStatus.available:
        return release == null
            ? context.uiText('Có bản mới')
            : context
                .uiText('Có bản mới: {value0}')
                .replaceFirst('{value0}', release.version.short);
      case UpdateStatus.skipped:
        return release == null
            ? context.uiText('Đã bỏ qua bản này')
            : context
                .uiText('Đã bỏ qua bản {value0}')
                .replaceFirst('{value0}', release.version.short);
      case UpdateStatus.unknown:
        return context.uiText('Chưa kiểm tra được bản mới');
    }
  }
}
