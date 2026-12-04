// lib/features/mascot/mascot_proactive_rules.dart
//
// MASCOT-006 — Quản gia chủ động (PLAN-053 §6.1/§9 P3): luật thuần sinh gợi
// ý từ dữ liệu THẬT. File này KHÔNG import provider/facade — caller (tầng
// app) chụp [MascotProactiveSnapshot] từ Player/Text/Vocabulary/Focus rồi
// đưa vào; test chạy với snapshot giả (không cần Flutter runtime).
//
// Chính sách (§6.1): tắt được trong Cài đặt; KHÔNG gợi ý khi audio đang phát
// hay trong focus mode; tối đa 1 chip/nhịp + cooldown; «Tổng kết hôm nay»
// chỉ một lần mỗi ngày.

/// Loại gợi ý quản gia. UI ánh xạ sang chuỗi đã dịch + hành động tương ứng.
enum MascotProactiveKind {
  /// Có văn bản đang đọc dở → «Tiếp tục đọc».
  resumeReading,

  /// Có bài nghe đang dở → «Tiếp tục nghe».
  resumeListening,

  /// Có từ đến hạn → «Ôn N từ».
  reviewDue,

  /// Hôm nay chưa học mà streak > 0 → giữ chuỗi.
  streakNudge,

  /// Tổng kết hôm nay (mở app lần đầu trong ngày).
  dailySummary,
}

/// Ưu tiên: ôn từ > tiếp tục đọc > tiếp tục nghe > giữ chuỗi.
const int _kPriorityReviewDue = 40;
const int _kPriorityResumeReading = 30;
const int _kPriorityResumeListening = 20;
const int _kPriorityStreakNudge = 10;

/// Ảnh chụp dữ liệu học — tầng app điền từ provider thật, không hardcode.
/// Số liệu thiếu ⇒ để 0/null (không gợi ý tương ứng).
class MascotProactiveSnapshot {
  /// Tiêu đề văn bản đang mở dở (null = không có).
  final String? readingTitle;

  /// Tiêu đề bài nghe đang dở (null = không có).
  final String? listeningTitle;

  /// Số từ đến hạn ôn.
  final int dueWordCount;

  /// Chuỗi ngày học liên tiếp đang giữ.
  final int streakDays;

  /// Hôm nay đã có hoạt động học chưa.
  final bool activeToday;

  /// Audio đang phát — cấm gợi ý (không làm phiền khi nghe bài học).
  final bool isPlaying;

  /// Đang trong phiên tập trung — cấm gợi ý.
  final bool isFocusMode;

  /// Người dùng bật gợi ý chủ động trong Cài đặt (mặc định bật).
  final bool enabled;

  const MascotProactiveSnapshot({
    this.readingTitle,
    this.listeningTitle,
    this.dueWordCount = 0,
    this.streakDays = 0,
    this.activeToday = false,
    this.isPlaying = false,
    this.isFocusMode = false,
    this.enabled = true,
  });
}

/// Gợi ý sinh ra từ luật — UI quyết định hiển thị + hành động khi chạm.
class MascotProactiveHint {
  final MascotProactiveKind kind;

  /// Nhãn dữ liệu thật kèm theo (tên bài/tài liệu) — có thể rỗng.
  final String detail;

  final int priority;

  const MascotProactiveHint({
    required this.kind,
    this.detail = '',
    required this.priority,
  });

  @override
  bool operator ==(Object other) =>
      other is MascotProactiveHint &&
      other.kind == kind &&
      other.detail == detail &&
      other.priority == priority;

  @override
  int get hashCode => Object.hash(kind, detail, priority);
}

/// Chọn 1 gợi ý tốt nhất cho nhịp hiện tại — trả null khi KHÔNG được làm
/// phiền (đang tắt / đang phát / focus mode) hoặc không có dữ liệu thật nào.
MascotProactiveHint? evaluateMascotProactiveHint(MascotProactiveSnapshot s) {
  if (!s.enabled || s.isPlaying || s.isFocusMode) return null;

  if (s.dueWordCount > 0) {
    return MascotProactiveHint(
      kind: MascotProactiveKind.reviewDue,
      detail: '${s.dueWordCount}',
      priority: _kPriorityReviewDue,
    );
  }
  final reading = s.readingTitle?.trim() ?? '';
  if (reading.isNotEmpty) {
    return MascotProactiveHint(
      kind: MascotProactiveKind.resumeReading,
      detail: reading,
      priority: _kPriorityResumeReading,
    );
  }
  final listening = s.listeningTitle?.trim() ?? '';
  if (listening.isNotEmpty) {
    return MascotProactiveHint(
      kind: MascotProactiveKind.resumeListening,
      detail: listening,
      priority: _kPriorityResumeListening,
    );
  }
  if (!s.activeToday && s.streakDays > 0) {
    return MascotProactiveHint(
      kind: MascotProactiveKind.streakNudge,
      detail: '${s.streakDays}',
      priority: _kPriorityStreakNudge,
    );
  }
  return null;
}

/// Cooldown chip giữa hai nhịp gợi ý (§6.1: tối đa 1 chip/nhịp — «nhịp» ở đây
/// là khoảng cách thời gian tối thiểu giữa 2 lần hiện chip).
const Duration kMascotProactiveChipCooldown = Duration(minutes: 45);

/// Có đủ điều kiện hiện chip ở thời điểm [now] không (cooldown theo lần hiện
/// gần nhất [lastShownAt]; null = chưa từng ⇒ được hiện).
bool canShowMascotProactiveChip({
  required DateTime? lastShownAt,
  required DateTime now,
}) {
  final last = lastShownAt;
  if (last == null) return true;
  return now.difference(last) >= kMascotProactiveChipCooldown;
}

/// Khoá ngày chuẩn hoá (giờ địa phương) cho «tổng kết hôm nay» — cùng định
/// dạng `yyyy-MM-dd` với LearningDayActivity.dayKey.
String mascotDayKey(DateTime time) {
  final m = time.month.toString().padLeft(2, '0');
  final d = time.day.toString().padLeft(2, '0');
  return '${time.year}-$m-$d';
}

/// Tổng kết hôm nay — dữ liệu phẳng cho UI dựng các dòng đã dịch.
/// Chỉ hiện khi mở app lần đầu tiên TRONG NGÀY ([summaryShownForDate] là
/// ngày đã tổng kết gần nhất; cùng khoá ngày ⇒ không lặp lại).
class MascotDailySummary {
  final int dueWordCount;
  final int streakDays;
  final bool activeToday;

  /// Văn bản/bài nghe đang dở (rỗng = không có).
  final String readingTitle;
  final String listeningTitle;

  const MascotDailySummary({
    required this.dueWordCount,
    required this.streakDays,
    required this.activeToday,
    this.readingTitle = '',
    this.listeningTitle = '',
  });

  /// Tổng kết rỗng (không có gì để nói) — UI không hiện.
  bool get isEmpty =>
      dueWordCount == 0 &&
      streakDays == 0 &&
      readingTitle.isEmpty &&
      listeningTitle.isEmpty;
}

MascotDailySummary buildMascotDailySummary(MascotProactiveSnapshot s) {
  return MascotDailySummary(
    dueWordCount: s.dueWordCount,
    streakDays: s.streakDays,
    activeToday: s.activeToday,
    readingTitle: s.readingTitle?.trim() ?? '',
    listeningTitle: s.listeningTitle?.trim() ?? '',
  );
}

bool shouldShowMascotDailySummary({
  required MascotProactiveSnapshot snapshot,
  required String? summaryShownForDate,
  required DateTime now,
}) {
  if (!snapshot.enabled || snapshot.isPlaying || snapshot.isFocusMode) {
    return false;
  }
  if (summaryShownForDate == mascotDayKey(now)) return false;
  return !buildMascotDailySummary(snapshot).isEmpty;
}
