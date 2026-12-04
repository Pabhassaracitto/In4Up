// lib/features/mascot/mascot_tour_registry.dart
//
// MASCOT-008 — Hướng dẫn dùng app (PLAN-053 §6.3/§9 P4): registry tour THUẦN.
//
// Mỗi bước nhắm tới widget THẬT qua `targetKey` — main_shell giữ map
// GlobalKey cùng tên; bước nào không tìm thấy (widget chưa mount) thì BỎ QUA
// được. Nhãn/tiêu đề là chuỗi gốc tiếng Việt — UI hiển thị qua
// `context.uiText(...)` (rule #5 AGENTS.md; i18n 8 locale trong priority pack).
//
// Kho bước dùng CHUNG giữa các tour: mỗi bước chỉ định nghĩa một lần, tour
// tham chiếu theo id — không nhân bản chuỗi i18n.

/// Khoá đích các bước tour — main_shell đăng ký GlobalKey cùng tên.
const String kTourKeyTabHome = 'tab_home';
const String kTourKeyTabListen = 'tab_listen';
const String kTourKeyTabRead = 'tab_read';
const String kTourKeyTabUnderstand = 'tab_understand';
const String kTourKeyTabRemember = 'tab_remember';
const String kTourKeyQuickActions = 'quick_actions';
const String kTourKeyMascotBubble = 'mascot_bubble';

/// Mọi targetKey mà tour dùng — main_shell phải đăng ký đủ (test kiểm tra).
const Set<String> kMascotTourTargetKeys = {
  kTourKeyTabHome,
  kTourKeyTabListen,
  kTourKeyTabRead,
  kTourKeyTabUnderstand,
  kTourKeyTabRemember,
  kTourKeyQuickActions,
  kTourKeyMascotBubble,
};

class MascotTourStep {
  final String id;

  /// Khoá widget thật mà bước này tô sáng (xem [kMascotTourTargetKeys]).
  final String targetKey;

  final String title;
  final String description;

  const MascotTourStep({
    required this.id,
    required this.targetKey,
    required this.title,
    required this.description,
  });
}

class MascotTourDef {
  final String id;
  final String title;
  final List<MascotTourStep> steps;

  const MascotTourDef({
    required this.id,
    required this.title,
    required this.steps,
  });
}

/// Kho bước dùng chung — mỗi bước định nghĩa ĐÚNG MỘT LẦN.
const List<MascotTourStep> kMascotTourStepCatalog = [
  MascotTourStep(
    id: 'step_home',
    targetKey: kTourKeyTabHome,
    title: 'Trang chủ',
    description: 'Tiếp tục học: bài đang dở, tiến độ và nhịp học của bạn.',
  ),
  MascotTourStep(
    id: 'step_listen',
    targetKey: kTourKeyTabListen,
    title: 'Nghe · Nói · Xem',
    description: 'Nghe bài học, luyện shadowing và xem video đã lưu.',
  ),
  MascotTourStep(
    id: 'step_read',
    targetKey: kTourKeyTabRead,
    title: 'Đọc · Viết',
    description: 'Đọc tài liệu — chạm một từ để tra cứu và tạo lời mới.',
  ),
  MascotTourStep(
    id: 'step_understand',
    targetKey: kTourKeyTabUnderstand,
    title: 'Hiểu',
    description: 'Phân tích câu, dịch và hỏi coach Hiểu về ngữ pháp.',
  ),
  MascotTourStep(
    id: 'step_remember',
    targetKey: kTourKeyTabRemember,
    title: 'Nhớ',
    description: 'Ôn từ đến hạn, thẻ ghi nhớ và Vườn nhớ theo nhịp SM-2.',
  ),
  MascotTourStep(
    id: 'step_quick_actions',
    targetKey: kTourKeyQuickActions,
    title: 'Công cụ nhanh',
    description: 'Nút tia sét mở mọi chức năng trong tối đa 2 chạm.',
  ),
  MascotTourStep(
    id: 'step_mascot',
    targetKey: kTourKeyMascotBubble,
    title: 'Sara — linh vật In4Up',
    description: 'Chạm để hỏi, mở nhanh chức năng hoặc trò chuyện giọng nói.',
  ),
];

MascotTourStep? _stepById(String id) {
  for (final step in kMascotTourStepCatalog) {
    if (step.id == id) return step;
  }
  return null;
}

MascotTourStep _requireStep(String id) {
  final step = _stepById(id);
  if (step == null) {
    throw StateError('MASCOT-008: bước tour không tồn tại — $id');
  }
  return step;
}

/// ≥3 lộ trình (PLAN-053 §9 P4) + onboarding lần đầu (3 bước, bỏ qua được).
/// `final` (không `const`): bước từ kho dùng chung qua [_requireStep].
final List<MascotTourDef> kMascotTours = [
  MascotTourDef(
    id: 'onboarding',
    title: 'Làm quen In4Up cùng Sara',
    steps: [
      MascotTourStep(
        id: 'ob_step_home',
        targetKey: kTourKeyTabHome,
        title: 'Trang chủ',
        description:
            'Mọi thứ bắt đầu ở đây: tiếp tục bài đang dở và xem nhịp học.',
      ),
      MascotTourStep(
        id: 'ob_step_quick_actions',
        targetKey: kTourKeyQuickActions,
        title: 'Công cụ nhanh',
        description: 'Mở nhanh chức năng, tệp gần đây trong tối đa 2 chạm.',
      ),
      MascotTourStep(
        id: 'ob_step_mascot',
        targetKey: kTourKeyMascotBubble,
        title: 'Sara luôn ở đây',
        description:
            'Chạm lá bồ đề để hỏi, mở chức năng hoặc nói chuyện trực tiếp.',
      ),
    ],
  ),
  MascotTourDef(
    id: 'tour_five_tabs',
    title: 'Vòng học 5 tab',
    steps: [
      _requireStep('step_home'),
      _requireStep('step_listen'),
      _requireStep('step_read'),
      _requireStep('step_understand'),
      _requireStep('step_remember'),
    ],
  ),
  MascotTourDef(
    id: 'tour_read_create',
    title: 'Đọc & tạo lời',
    steps: [
      _requireStep('step_read'),
      _requireStep('step_quick_actions'),
      _requireStep('step_mascot'),
    ],
  ),
  MascotTourDef(
    id: 'tour_review_garden',
    title: 'Ôn từ & Vườn nhớ',
    steps: [
      _requireStep('step_remember'),
      _requireStep('step_quick_actions'),
      _requireStep('step_mascot'),
    ],
  ),
];

MascotTourDef? mascotTourById(String id) {
  for (final tour in kMascotTours) {
    if (tour.id == id) return tour;
  }
  return null;
}
