import 'package:in4up/core/language/localized_material.dart';

import '../core/theme/app_colors.dart';
import '../services/cloud_sync_queue.dart';

/// Thay cho vòng quay khi không đọc được danh sách trên cloud.
class CloudLoadError extends StatelessWidget {
  const CloudLoadError({super.key, required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 44, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(
              isCloudNetworkError(error)
                  ? 'Lỗi mạng — kiểm tra kết nối rồi thử lại'
                  : 'Không thực hiện được thao tác. Hãy kiểm tra rồi thử lại.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
