import 'package:in4up/core/language/localized_material.dart';

/// Confirmation before switching away from any existing subtitle.
Future<bool> confirmVideoTranscriptReplacement(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Tạo lời mới?')),
        content: Text(dialogContext.uiText(
          'Lời mới sẽ thay phần phụ đề đang hiển thị sau khi tạo thành công. Phụ đề gốc không bị thay đổi; bản lời tạo trước đó có thể khôi phục.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Hủy')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Tiếp tục')),
          ),
        ],
      ),
    ) ?? false;
