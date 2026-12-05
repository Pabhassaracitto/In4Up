import 'package:in4up/core/language/localized_material.dart';

import '../services/dict_media_issue.dart';

/// User-facing explanation without exposing paths or dictionary contents.
String dictMediaIssueText(BuildContext context, DictMediaIssue issue) {
  switch (issue) {
    case DictMediaIssue.missing:
      return context.uiText('Không tìm thấy tài nguyên. Hãy kiểm tra đã chọn đủ các file MDD của bộ từ điển.');
    case DictMediaIssue.invalidMedia:
      return context.uiText('Tài nguyên bị hỏng, quá lớn hoặc có định dạng chưa hỗ trợ.');
    case DictMediaIssue.source:
      return context.uiText('Không đọc được nguồn từ điển. Hãy kiểm tra quyền truy cập hoặc chọn lại nguồn.');
    case DictMediaIssue.protected:
      return context.uiText('Từ điển này được bảo vệ bằng mật khẩu nên chưa thể đọc ảnh hoặc âm thanh. Hãy dùng bản từ điển không khoá.');
    case DictMediaIssue.tooLarge:
      return context.uiText('Bộ từ điển vượt giới hạn đọc của ứng dụng. Hãy kiểm tra đã chọn đúng các phần MDD và báo mã lỗi kèm thiết bị.');
    case DictMediaIssue.unsupported:
      return context.uiText('Định dạng MDD này chưa được hỗ trợ (ví dụ nén LZO hoặc engine khác). Hãy báo mã lỗi để bổ sung.');
    case DictMediaIssue.format:
      return context.uiText('Không đọc được MDD: file hỏng, vượt giới hạn hoặc dùng định dạng chưa hỗ trợ.');
    case DictMediaIssue.playback:
      return context.uiText('Không thể xử lý tài nguyên từ điển trên thiết bị này.');
  }
}
