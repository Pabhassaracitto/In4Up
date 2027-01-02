// `localized_material` export `package:flutter/material.dart` (ẩn `Text`) và
// cung cấp bản `Text` đi qua bộ dịch ⇒ KHÔNG import trần material ở đây, nếu
// không `Text` bị nhập từ hai nguồn (lỗi biên dịch đã bị CI bắt).
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../models/sentence_inspector_logic.dart';
import '../models/understand_deep_sections.dart';

/// Hai mục **còn thiếu** của tab Hiểu — «Chứng cứ» và «Kết tinh» — dựng từ
/// dữ liệu đã có của câu đang mổ xẻ.
///
/// Không gọi mạng, không gọi AI: chỉ bày ra *cái đang biết* và *nguồn* của nó,
/// kèm chỗ nào repo **chưa có máy đo**. Nhờ vậy không có khẳng định nào đứng
/// một mình mà không chỉ được nguồn.
class UnderstandDeepSections extends StatelessWidget {
  const UnderstandDeepSections({
    super.key,
    required this.sentence,
    this.grammarExplanation,
    this.wordLookedUp = false,
  });

  final UnderstandInspectedSentence sentence;

  /// Giải thích ngữ pháp đang có trong phiên (nếu AI/Sara đã trả về).
  final String? grammarExplanation;

  /// Người học đã tra một từ trong câu này chưa (trong phiên hiện tại).
  final bool wordLookedUp;

  @override
  Widget build(BuildContext context) {
    final rows = buildUnderstandEvidence(
      sentenceText: sentence.text,
      translation: sentence.translation,
      grammarExplanation: grammarExplanation,
      audioPath: sentence.audioPath,
      wordLookedUp: wordLookedUp,
      sourceTitle: sentence.sourceTitle,
      sourceRef: sentence.sourceRef,
      sourceLineIndex: sentence.sourceLineIndex,
    );
    return Column(
      key: const Key('understand-deep-sections'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        _Header(
          icon: Icons.fact_check_outlined,
          title: 'Chứng cứ',
          trailing: null,
        ),
        const SizedBox(height: 6),
        for (final row in rows) _EvidenceTile(row: row),
        const SizedBox(height: 16),
        _Header(
          icon: Icons.diamond_outlined,
          title: 'Kết tinh',
          trailing: null,
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText(understandReadinessLine(rows)),
          style: TextStyle(color: Colors.grey[400], fontSize: 11.5),
        ),
        const SizedBox(height: 8),
        for (final gate in kUnderstandGates) _GateTile(info: gate),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.icon, required this.title, this.trailing});

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.accentUnderstand),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            context.uiText(title),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: Colors.grey[400],
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({required this.row});

  final UnderstandEvidenceRow row;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String badge) = switch (row.state) {
      EvidenceState.verified => (
          Icons.check_circle_outline_rounded,
          AppColors.success,
          'đã kiểm',
        ),
      EvidenceState.missing => (
          Icons.help_outline_rounded,
          Colors.grey,
          'chưa có',
        ),
      EvidenceState.assumed => (
          Icons.report_gmailerrorred_rounded,
          AppColors.warning,
          'chưa đo được',
        ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.uiText(row.label),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    Text(
                      context.uiText(badge),
                      style: TextStyle(fontSize: 10, color: color),
                    ),
                  ],
                ),
                if (row.detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      row.detail!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white60,
                        height: 1.35,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${context.uiText('nguồn')}: ${row.source}',
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GateTile extends StatelessWidget {
  const _GateTile({required this.info});

  final UnderstandGateInfo info;

  @override
  Widget build(BuildContext context) {
    final hasMeter = info.hasMeter;
    final color = hasMeter ? AppColors.success : Colors.grey;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasMeter ? Icons.speed_rounded : Icons.hourglass_empty_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText(info.label),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                Text(
                  hasMeter
                      ? '${context.uiText('máy đo')}: ${info.meter}'
                      : '${context.uiText('chưa có máy đo')}: '
                          '${info.unmeteredReason ?? ''}',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.35,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
