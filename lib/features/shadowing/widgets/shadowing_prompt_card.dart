// PRON-SHADOW-UX-001 — câu mẫu LUÔN nhìn thấy trong lúc nghe mẫu / chuẩn bị /
// ghi âm / chấm. Trước đây tab Nói thay toàn bộ vùng nội dung bằng đồng hồ ghi
// âm ⇒ người học mất chữ để đọc theo (tab Hiểu thì vẫn thấy). Dùng chung cho
// mọi bề mặt Shadowing để hành vi hai tab giống nhau.
import 'package:in4up/core/language/localized_material.dart';

class ShadowingPromptCard extends StatelessWidget {
  const ShadowingPromptCard({
    super.key,
    required this.text,
    required this.caption,
    this.accent = const Color(0xFF64B5F6),
    this.active = false,
  });

  /// Câu mẫu — nội dung người dùng, KHÔNG dịch.
  final String text;

  /// Nhãn chrome (chuỗi nguồn tiếng Việt, dịch tại đây).
  final String caption;
  final Color accent;

  /// Đang ghi âm ⇒ viền nổi bật để mắt bám vào câu.
  final bool active;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('shadowing-prompt-card'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: active ? 0.75 : 0.3),
          width: active ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.uiText(caption),
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          // Chữ đủ lớn để vừa nghe vừa đọc theo (HIG: thân bài 16–18sp, ≥1.5).
          Text(
            text.trim(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
