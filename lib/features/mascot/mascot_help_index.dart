// lib/features/mascot/mascot_help_index.dart
//
// MASCOT-008 — FAQ «cách làm X» khớp OFFLINE trước khi rớt LLM (PLAN-053
// §6.3): hỏi "cách mở file/cách ôn từ…" → trả lời liền từ registry tour nội
// bộ, không gọi mạng. KHÔNG khớp mới rơi xuống LLM như thường.
//
// So khớp deterministic: chuẩn hoá (không dấu, thường hoá) rồi tìm câu hỏi
// chứa MẪU — mẫu dài hơn thắng (cụ thể hơn). Câu trả lời là chuỗi gốc
// tiếng Việt — UI dịch qua `context.uiText` (rule #5).

import 'mascot_intent_registry.dart' show mascotNormalizeCommand;
import 'mascot_tour_registry.dart';

class MascotHelpAnswer {
  final String question;

  /// Câu trả lời gốc tiếng Việt (canonical) — UI dịch khi hiển thị.
  final String answer;

  /// Tour liên quan để mở thẳng (null = chỉ trả lời).
  final MascotTourDef? tour;

  const MascotHelpAnswer({
    required this.question,
    required this.answer,
    this.tour,
  });
}

class _HelpEntry {
  final List<String> patterns;
  final String question;
  final String answer;
  final String? tourId;

  const _HelpEntry({
    required this.patterns,
    required this.question,
    required this.answer,
    this.tourId,
  });
}

const List<_HelpEntry> _kHelpEntries = [
  _HelpEntry(
    patterns: ['mo file', 'mo tai lieu', 'mo tep', 'open file'],
    question: 'Cách mở file/tài liệu?',
    answer:
        'Bấm nút tia sét (Công cụ nhanh) rồi chọn «Mở nhanh» — gõ tên file, '
        'hoặc chọn từ danh sách tệp gần đây.',
    tourId: 'tour_read_create',
  ),
  _HelpEntry(
    patterns: ['them tu moi', 'luu tu', 'them tu vao wordlist', 'add word'],
    question: 'Cách thêm từ mới?',
    answer:
        'Ở màn Đọc, chạm vào một từ trong câu rồi bấm «Lưu vào Wordlist». '
        'Từ sẽ vào Vườn nhớ với nhịp SM-2 riêng.',
    tourId: 'tour_read_create',
  ),
  _HelpEntry(
    patterns: ['on tu', 'on tap tu', 'review word', 'tu den han'],
    question: 'Cách ôn từ đến hạn?',
    answer:
        'Mở tab Nhớ — ôn từ đến hạn hoặc ôn LHB theo nhịp SM-2. Sara cũng '
        'có thể quiz cùng bạn qua nút Quiz trong hội thoại.',
    tourId: 'tour_review_garden',
  ),
  _HelpEntry(
    patterns: ['nghe lai bai', 'tiep tuc nghe', 'bai nghe dang do', 'listen'],
    question: 'Cách nghe lại bài đang dở?',
    answer:
        'Tab Nghe giữ bài bạn đang phát dở — mở lại từ card «Tiếp tục học» '
        'ở Trang chủ hoặc thẳng trong tab Nghe.',
    tourId: 'tour_five_tabs',
  ),
  _HelpEntry(
    patterns: ['tao loi', 'tao flashcard', 'tao the ghi nho', 'tao the'],
    question: 'Cách tạo lời/flashcard?',
    answer:
        'Trong màn Đọc, chọn câu hay đoạn rồi tạo lời — lời sinh từ câu '
        'thật trong tài liệu bạn đang đọc.',
    tourId: 'tour_read_create',
  ),
  _HelpEntry(
    patterns: ['sara', 'linh vat', 'trinh vat'],
    question: 'Sara là gì và dùng thế nào?',
    answer:
        'Sara là linh vật In4Up: quản gia, gia sư và hướng dẫn. Chạm lá bồ '
        'đề để hỏi, mở chức năng hoặc bấm mic để nói chuyện.',
    tourId: 'onboarding',
  ),
  // MASCOT-004 nâng cấp (bug máy thật 2026-11-29: ẩn linh vật rồi không
  // biết mở lại) — hướng dẫn offline khôi phục, mẫu dài thắng 'linh vat'.
  _HelpEntry(
    patterns: [
      'hien lai linh vat',
      'bat lai linh vat',
      'tim lai linh vat',
      'an linh vat roi',
      'an linh vat o dau',
      'sara bien mat',
      'restore mascot',
    ],
    question: 'Sara biến mất — cách mở lại?',
    answer:
        'Sara bị ẩn khi bạn bấm «Ẩn linh vật» trong sheet chat. Vào Công cụ '
        'nhanh (tia sét) → «Giao diện shell» → bật «Hiện linh vật Sara» — '
        'lá bồ đề trở lại ở mọi tab ngay lập tức.',
  ),
  _HelpEntry(
    patterns: ['luyen noi', 'shadowing', 'phat am'],
    question: 'Cách luyện nói/shadowing?',
    answer:
        'Tab Nghe · Nói: chuyển sang phần Nói để shadowing — coach chấm '
        'phản hồi theo từng câu bạn đọc.',
    tourId: 'tour_five_tabs',
  ),
  _HelpEntry(
    patterns: ['tien do', 'streak', 'nhoc hoc', 'chuoi ngay'],
    question: 'Cách xem tiến độ/streak?',
    answer:
        'Trang chủ có thẻ «Nhịp điệu học tập»: chuỗi ngày liên tiếp, hoạt '
        'động hôm nay và 7 ngày gần nhất.',
    tourId: 'tour_five_tabs',
  ),
  _HelpEntry(
    patterns: ['vuon nho', 'lhb', 'learn by heart', 'hoi nho'],
    question: 'Vườn nhớ/LHB là gì?',
    answer:
        'Vườn nhớ là nơi ôn giữ kiến thức lâu dài theo nhịp SM-2 (LHB — '
        'learn by heart). Vào tab Nhớ để ôn.',
    tourId: 'tour_review_garden',
  ),
  _HelpEntry(
    patterns: ['noi chuyen giong noi', 'hoi bang giong', 'voice', 'mic', 'ghi am'],
    question: 'Cách nói chuyện với Sara bằng giọng nói?',
    answer:
        'Mở hội thoại Sara rồi bấm nút mic — nói tự nhiên, dừng ~2 giây là '
        'Sara trả lời; đang nghe Sara nói thì bấm mic để nói đè; AI suy nghĩ '
        'lâu thì bấm mic để huỷ lượt.',
  ),
  // MASCOT-006/008 (nâng cấp 1.31) — «người dùng đâu biết gọi lệnh ra sao»:
  // hỏi offline được danh sách lệnh — trả lời liền, kèm tour onboarding.
  _HelpEntry(
    patterns: [
      'sara hieu lenh nao',
      'lenh giong noi',
      'gloi lenh',
      'goi lenh',
      'huong dan dung app',
      'huong dan su dung',
      'huong dan',
      'cach dung app',
      'help',
    ],
    question: 'Sara hiểu những lệnh nào?',
    answer:
        'Sara hiểu các lệnh ngắn: «mở pdf», «ôn từ», «mở nhanh», «nghe», '
        '«luyện nói», «doc», «cabin», «youtube»… Hoặc hỏi tự nhiên — dừng '
        '~2 giây là Sara trả lời. Chạm «Xem hướng dẫn» để đi tour 3 bước '
        'làm quen app.',
    tourId: 'onboarding',
  ),
];

/// Khớp «cách làm X» OFFLINE — trả câu trả lời tốt nhất hoặc null.
/// Mẫu dài khớp được thắng (cụ thể hơn mẫu ngắn); không khớp ⇒ null để caller
/// rơi xuống LLM như thường.
MascotHelpAnswer? matchMascotHelp(String rawQuestion) {
  final normalized = mascotNormalizeCommand(rawQuestion);
  if (normalized.trim().isEmpty) return null;

  _HelpEntry? best;
  int bestLen = 0;
  for (final entry in _kHelpEntries) {
    for (final pattern in entry.patterns) {
      if (normalized.contains(pattern) && pattern.length > bestLen) {
        best = entry;
        bestLen = pattern.length;
      }
    }
  }
  if (best == null) return null;
  MascotTourDef? tour;
  if (best.tourId != null) {
    tour = mascotTourById(best.tourId!);
  }
  return MascotHelpAnswer(
    question: best.question,
    answer: best.answer,
    tour: tour,
  );
}
