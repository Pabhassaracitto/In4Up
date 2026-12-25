// lib/screens/read_mode/services/read_resume_policy.dart
//
// READ-RESUME-002 — bỏ hộp thoại «Tiếp tục phát?» chặn mỗi lần bấm phát.
//
// Triệu chứng đo được (thư giao việc): mỗi lần bấm phát, nếu có `anchor` đã lưu
// thì LUÔN mở `AlertDialog` giữa màn hình với 2 nút «Từ đầu» / «Tiếp tục» —
// không có tuỳ chọn «đừng hỏi lại», và `ageText` của mốc có sẵn nhưng không
// được dùng để quyết định gì. Người nghe bị chặn nhịp mỗi lần bấm phát.
//
// Luật mới (skill thẩm mỹ §3: «hộp thoại CHỈ dùng cho việc KHÔNG hoàn tác
// được»): phát tiếp là mặc định, kèm SnackBar có nút «Từ đầu» — hoàn tác được
// nên không cần hỏi. Người muốn kiểm soát thì bật «Hỏi lại khi phát tiếp».
//
// Hàm dưới đây THUẦN DART (không context, không Hive) để đo được bằng test.

import '../models/playback_anchor.dart';

/// Khoá Hive của tuỳ chọn «Hỏi lại khi phát tiếp» (mặc định TẮT).
const String readResumeAskKey = 'read_resume_ask';

/// Mốc phát cũ hơn ngưỡng này thì KHÔNG phát tiếp nữa.
///
/// Chọn 7 ngày vì đây là nhịp học của app: chuỗi ngày (HOME-STREAK) tính theo
/// ngày, và một câu đọc dở từ tuần trước không còn là «đang đọc» — người dùng
/// đã quên ngữ cảnh, phát tiếp giữa bài gây bối rối hơn là bắt đầu lại.
const Duration readResumeMaxAge = Duration(days: 7);

/// Việc phải làm khi bấm phát.
enum ReadResumeAction {
  /// Phát từ câu 1 (không có mốc, hoặc mốc không dùng được).
  playFromStart,

  /// Phát tiếp từ mốc.
  resume,

  /// Người dùng đã bật «Hỏi lại khi phát tiếp» ⇒ mở hộp thoại như bản cũ.
  ask,
}

/// Kết quả quyết định — kèm [notice] (một dòng lý do, hiện bằng SnackBar khi
/// phát từ đầu vì mốc không dùng được) và [anchor] (mốc sẽ phát tiếp).
class ReadResumePlan {
  const ReadResumePlan({
    required this.action,
    this.anchor,
    this.notice,
    this.dropAnchor = false,
  });

  final ReadResumeAction action;
  final PlaybackAnchor? anchor;

  /// Một dòng nói RÕ vì sao không phát tiếp (null = không cần nói gì).
  final String? notice;

  /// Mốc đã vô dụng (quá cũ / khác tài liệu) ⇒ xoá để lần sau không lặp lại
  /// cùng một lời nhắc.
  final bool dropAnchor;

  bool get playsFromStart => action == ReadResumeAction.playFromStart;
}

/// Quyết định phát tiếp hay phát lại.
///
/// [fileId] là tài liệu ĐANG mở; mốc thuộc tài liệu khác (đổi tài liệu mà khoá
/// mốc còn sót) thì bỏ.
ReadResumePlan planReadResume({
  required PlaybackAnchor? anchor,
  required String fileId,
  required bool askOnResume,
  required DateTime now,
}) {
  if (anchor == null) {
    return const ReadResumePlan(action: ReadResumeAction.playFromStart);
  }

  if (anchor.fileId != fileId) {
    return const ReadResumePlan(
      action: ReadResumeAction.playFromStart,
      notice: 'Mốc phát thuộc tài liệu khác — phát từ đầu',
      dropAnchor: true,
    );
  }

  if (anchor.lineIndex < 0) {
    return const ReadResumePlan(
      action: ReadResumeAction.playFromStart,
      dropAnchor: true,
    );
  }

  final age = now.difference(anchor.savedAt);
  if (age > readResumeMaxAge) {
    return ReadResumePlan(
      action: ReadResumeAction.playFromStart,
      notice: 'Mốc phát cũ hơn ${readResumeMaxAgeDays} ngày — phát từ đầu',
      dropAnchor: true,
    );
  }

  if (askOnResume) {
    return ReadResumePlan(
      action: ReadResumeAction.ask,
      anchor: anchor,
    );
  }

  return ReadResumePlan(
    action: ReadResumeAction.resume,
    anchor: anchor,
  );
}

/// Số ngày của [readResumeMaxAge] — để câu thông báo và test dùng CÙNG một số.
const int readResumeMaxAgeDays = 7;

/// Chiều cao nút trong hộp thoại «Tiếp tục phát?» khi người dùng bật hỏi lại
/// (Material: vùng chạm ≥ 48 dp).
const double readResumeDialogButtonHeight = 48;

/// Câu trên SnackBar khi đã phát tiếp — nói rõ đang ở câu nào để người dùng
/// không phải đoán, và nhắc rằng vẫn quay về đầu được.
String readResumeNotice(PlaybackAnchor anchor) =>
    'Phát tiếp từ câu ${anchor.lineIndex + 1}';
