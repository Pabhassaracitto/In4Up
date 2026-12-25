import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';

import '../core/theme/app_colors.dart';
import '../services/auth_service.dart';
import '../services/sync_account_guard.dart';

const kSyncPausedLabel = 'Tạm dừng đồng bộ';
const kSyncOtherAccountTitle = 'Dữ liệu trên máy chưa gắn với tài khoản này';
const _why =
    'Từ vựng, bài Thuộc Lòng và cấu hình AI trên máy này chưa gắn với tài khoản đang đăng nhập, nên đồng bộ tạm dừng để tránh gửi nhầm. Nếu đó là dữ liệu của tài khoản khác, hãy đăng nhập lại tài khoản đó.';
const _mergeWarning =
    'Nếu đó là dữ liệu của bạn, hãy gộp. Tất cả — gồm khoá API và các thay đổi thêm, sửa, xoá chưa đồng bộ — sẽ được đưa lên tài khoản đang đăng nhập.';

/// Hỏi ngay lần đầu một tài khoản bị chặn: đang mở app thì chờ có Navigator.
void installSyncAccountPrompt(GlobalKey<NavigatorState> navigatorKey) {
  SyncAccountGuard.instance.onFirstBlocked = () async {
    await WidgetsBinding.instance.endOfFrame;
    final context = navigatorKey.currentContext;
    if (context != null && context.mounted) {
      await showSyncAccountDialog(context);
    }
  };
}

/// Giải thích vì sao đồng bộ tạm dừng và cho phép gộp SAU KHI người dùng đồng ý.
Future<void> showSyncAccountDialog(BuildContext context) async {
  final uid = AuthService().userId;
  if (uid == null) return;
  final merge = await showAppGlassDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text(kSyncOtherAccountTitle),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(_why), SizedBox(height: 12), Text(_mergeWarning)],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Gộp vào tài khoản này'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Để sau'),
        ),
      ],
    ),
  );
  // Đổi tài khoản trong lúc hộp thoại đang mở thì lời đồng ý không còn giá trị.
  if (merge == null || AuthService().userId != uid) return;
  final guard = SyncAccountGuard.instance;
  await (merge ? guard.moveDataTo(uid) : guard.postpone(uid));
}

/// Dòng báo trong các khối đồng bộ.
class SyncAccountNotice extends StatelessWidget {
  const SyncAccountNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            _why,
            style:
                TextStyle(color: AppColors.warning, fontSize: 12, height: 1.35),
          ),
          TextButton(
            onPressed: () => unawaited(showSyncAccountDialog(context)),
            child: const Text('Gộp vào tài khoản này'),
          ),
        ],
      ),
    );
  }
}
