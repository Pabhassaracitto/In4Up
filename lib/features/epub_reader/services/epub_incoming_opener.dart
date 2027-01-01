// lib/features/epub_reader/services/epub_incoming_opener.dart
//
// READER-EPUB-001 — Đường «Mở bằng In4Up» / chia sẻ / dòng lệnh cho EPUB.
//
// `IncomingFileOpenHost` do `MainShell` cài đặt. Thêm một phương thức vào hợp
// đồng đó buộc phải sửa `main_shell.dart` (file chung của cổng), nên EPUB đi qua
// hàm mở riêng gắn vào `IncomingFileRouter.epubOpener`, dùng cùng `navigatorKey`
// với deep link và CÙNG cổng nhập với nút chọn tệp.

import '../../../screens/read_mode/services/unified_read_import_service.dart';
import '../../dictionary/services/dict_deep_link_router.dart';

Future<bool> openIncomingEpub({
  required String sourcePath,
  required String displayName,
}) async {
  final context = DictDeepLinkRouter.instance.navigatorKey.currentContext;
  if (context == null || !context.mounted) return false;
  await UnifiedReadImportService.instance.importFromLocalPath(
    context,
    sourcePath: sourcePath,
    preferredName: displayName,
  );
  // Cổng nhập đã tự báo lý do khi sách bị từ chối.
  return true;
}
