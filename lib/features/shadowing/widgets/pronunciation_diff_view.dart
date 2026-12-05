// PRON-DIFF-001 — mảnh UI dùng chung để HIỂN THỊ chẩn đoán mức ký tự/âm vị.
// Một bộ mảnh cho tab Nói, tab Hiểu, lịch sử luyện nói và pop tra từ, để
// người học nhìn đâu cũng thấy cùng một "ngôn ngữ màu":
//   xanh = đúng · vàng = gần đúng · đỏ = sai · gạch/xám = bỏ sót.
import 'package:in4up/core/language/localized_material.dart';

import '../services/pronunciation_diff.dart';
import '../../../core/theme/app_colors.dart';

const Color kDiffCorrect = Color(0xFF66BB6A);
const Color kDiffNear = AppColors.warning;
const Color kDiffWrong = AppColors.danger;
const Color kDiffMissing = Color(0xFF94A3B8);

Color scoreColorFor(double score) {
  if (score >= 0.85) return kDiffCorrect;
  if (score >= 0.6) return kDiffNear;
  return kDiffWrong;
}

Color diffColor(DiffOp op) {
  switch (op) {
    case DiffOp.match:
      return kDiffCorrect;
    case DiffOp.near:
      return kDiffNear;
    case DiffOp.substitute:
    case DiffOp.extra:
      return kDiffWrong;
    case DiffOp.missing:
      return kDiffMissing;
  }
}

/// Từ mẫu tô màu TỪNG KÝ TỰ. Ký tự thừa (STT nghe thêm) không chèn vào chữ
/// mẫu — chỉ chữ mẫu được hiển thị để người học đọc lại đúng.
class CharDiffText extends StatelessWidget {
  const CharDiffText({
    super.key,
    required this.segments,
    this.fontSize = 16,
    this.matchColor = Colors.white,
  });

  final List<DiffSegment> segments;
  final double fontSize;
  final Color matchColor;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    for (final s in segments) {
      if (s.op == DiffOp.extra) continue;
      final color = s.op == DiffOp.match ? matchColor : diffColor(s.op);
      spans.add(TextSpan(
        text: s.expected,
        style: TextStyle(
          color: color,
          fontWeight: s.op == DiffOp.match ? FontWeight.w600 : FontWeight.w800,
          decoration: s.op == DiffOp.match
              ? TextDecoration.none
              : s.op == DiffOp.missing
                  ? TextDecoration.lineThrough
                  : TextDecoration.underline,
          decorationColor: color,
          decorationThickness: 2,
        ),
      ));
    }
    return RichText(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(fontSize: fontSize, height: 1.3, letterSpacing: 0.5),
        children: spans,
      ),
    );
  }
}

/// Dải âm vị: /θ/ đỏ kèm "→ s" bên dưới, /ɪ/ xanh… Chạm không cần — dải chỉ
/// để NHÌN ra âm nào lệch.
class PhonemeDiffStrip extends StatelessWidget {
  const PhonemeDiffStrip({super.key, required this.segments});

  final List<DiffSegment> segments;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final s in segments) _PhonemeChip(segment: s),
      ],
    );
  }
}

class _PhonemeChip extends StatelessWidget {
  const _PhonemeChip({required this.segment});

  final DiffSegment segment;

  @override
  Widget build(BuildContext context) {
    final color = diffColor(segment.op);
    final main = segment.op == DiffOp.extra
        ? '+${segment.heard ?? ''}'
        : segment.expected;
    final String? below = switch (segment.op) {
      DiffOp.match => null,
      DiffOp.extra => null,
      DiffOp.missing => '∅',
      DiffOp.near || DiffOp.substitute => '→${segment.heard ?? ''}',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: segment.op == DiffOp.match ? 0.10 : 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: segment.op == DiffOp.match ? 0.25 : 0.6),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '/$main/',
            style: TextStyle(
              color: segment.op == DiffOp.match ? Colors.white : color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (below != null)
            Text(
              below,
              style: TextStyle(color: color, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

/// Một dòng mẹo sửa (💡). [tip] là chuỗi NGUỒN — dịch tại đây.
class PronunciationTipLine extends StatelessWidget {
  const PronunciationTipLine({super.key, required this.tip});

  final String tip;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.lightbulb_outline_rounded, size: 15, color: kDiffNear),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            context.uiText(tip),
            style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
          ),
        ),
      ],
    );
  }
}

/// Chú giải màu (đúng / gần đúng / sai / bỏ sót).
class DiffLegend extends StatelessWidget {
  const DiffLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ],
        );
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        item(kDiffCorrect, 'Đúng'),
        item(kDiffNear, 'Gần đúng'),
        item(kDiffWrong, 'Sai'),
        item(kDiffMissing, 'Bỏ sót'),
      ],
    );
  }
}
