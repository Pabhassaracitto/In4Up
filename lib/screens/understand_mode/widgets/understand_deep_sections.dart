// `localized_material` export `package:flutter/material.dart` (ẩn `Text`) và
// cung cấp bản `Text` đi qua bộ dịch ⇒ KHÔNG import trần material ở đây, nếu
// không `Text` bị nhập từ hai nguồn (lỗi biên dịch đã bị CI bắt).
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../models/sentence_inspector_logic.dart';
import '../models/understand_deep_sections.dart';
import '../models/understand_recognition_probe.dart';
import '../models/understand_result_store.dart';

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
        // Số đo THẬT của phiên này (khác `meter` = tên máy đo). Bọc trong
        // `ListenableBuilder` để khi người học vừa shadowing / vừa luyện dịch
        // xong ở màn khác thì con số ở đây tự cập nhật, không cần mở lại câu.
        ListenableBuilder(
          listenable: UnderstandResultStore.instance,
          builder: (context, _) {
            final store = UnderstandResultStore.instance;
            final readings = <UnderstandGate, UnderstandGateReading>{
              for (final reading in buildGateReadings(
                sentenceText: sentence.text,
                paraphraseScore: store.paraphraseFor(sentence.text),
                retranslateScore: store.retranslateFor(sentence.text),
              ))
                reading.gate: reading,
            };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final gate in kUnderstandGates)
                  _GateTile(info: gate, reading: readings[gate.gate]),
              ],
            );
          },
        ),
        // Cổng «Nhận diện» — máy đo thật, chấm ngay tại chỗ.
        _RecognitionGateCard(sentence: sentence.text),
        _RecallGateCard(sentence: sentence.text),
      ],
    );
  }
}

/// Đề đo cổng «Nhận diện»: khoét một từ của câu, người học chọn từ còn thiếu.
///
/// Điểm do **máy** chấm ([scoreRecognition]) — chỉ phụ thuộc phương án đã bấm,
/// không có ô nào để người học tự cho điểm. Chưa bấm ⇒ chưa có số đo (`null`),
/// không hiện "0.0" oan.
class _RecognitionGateCard extends StatefulWidget {
  const _RecognitionGateCard({required this.sentence});

  final String sentence;

  @override
  State<_RecognitionGateCard> createState() => _RecognitionGateCardState();
}

class _RecognitionGateCardState extends State<_RecognitionGateCard> {
  int? _picked;

  @override
  void didUpdateWidget(covariant _RecognitionGateCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Câu khác ⇒ đề khác: bỏ lượt trả lời cũ, đừng chấm đề mới bằng đáp án cũ.
    if (oldWidget.sentence != widget.sentence) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final probe = buildRecognitionProbe(widget.sentence);
    if (probe == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          context.uiText('Nhận diện: câu quá ngắn để dựng đề đo — chưa có số đo.'),
          key: const Key('understand-recognise-unavailable'),
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
      );
    }
    final score = scoreRecognition(probe, _picked);
    final passed = score != null && score >= 1.0;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        key: const Key('understand-recognise-probe'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText('Cổng nhận diện — chọn từ còn thiếu'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            probe.prompt,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < probe.options.length; i++)
                ActionChip(
                  key: Key('understand-recognise-option-$i'),
                  label: Text(probe.options[i]),
                  onPressed: () => setState(() => _picked = i),
                ),
            ],
          ),
          if (score != null) ...[
            const SizedBox(height: 6),
            Text(
              passed
                  ? context.uiText(
                      'Đúng — nhận diện 1.0/1.0 (máy chấm, không tự chấm)')
                  : context.uiText(
                      'Sai — nhận diện 0.0/1.0. Đáp án: ${probe.answer}'),
              key: const Key('understand-recognise-score'),
              style: TextStyle(
                fontSize: 11.5,
                color: passed ? AppColors.success : AppColors.warning,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Đề đo cổng «Nhớ»: **gõ lại** từ bị khoét, không có phương án.
///
/// Vì sao phải khác cổng «Nhận diện»: trắc nghiệm cho điểm tựa (loại trừ được),
/// còn nhớ là tự dựng lại. Cùng một câu, hai cổng, hai phép đo khác nhau.
class _RecallGateCard extends StatefulWidget {
  const _RecallGateCard({required this.sentence});

  final String sentence;

  @override
  State<_RecallGateCard> createState() => _RecallGateCardState();
}

class _RecallGateCardState extends State<_RecallGateCard> {
  final TextEditingController _controller = TextEditingController();
  double? _score;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _RecallGateCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sentence != widget.sentence) {
      // Câu khác ⇒ đề khác: xoá lượt gõ cũ, đừng chấm đề mới bằng đáp án cũ.
      _controller.clear();
      _score = null;
    }
  }

  void _submit(RecognitionProbe probe) {
    setState(() => _score = scoreRecall(probe, _controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final probe = buildRecognitionProbe(widget.sentence);
    if (probe == null) return const SizedBox.shrink();
    final passed = _score != null && _score! >= 1.0;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        key: const Key('understand-recall-probe'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText('Cổng nhớ — gõ lại từ còn thiếu (không có phương án)'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            probe.prompt,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('understand-recall-input'),
                  controller: _controller,
                  style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.uiText('Gõ từ còn thiếu…'),
                    hintStyle: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  onSubmitted: (_) => _submit(probe),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                key: const Key('understand-recall-submit'),
                onPressed: () => _submit(probe),
                child: Text(context.uiText('Chấm')),
              ),
            ],
          ),
          if (_score != null) ...[
            const SizedBox(height: 4),
            Text(
              passed
                  ? context.uiText('Đúng — nhớ 1.0/1.0 (gõ lại, không phương án)')
                  : context.uiText('Sai — nhớ 0.0/1.0. Đáp án: ${probe.answer}'),
              key: const Key('understand-recall-score'),
              style: TextStyle(
                fontSize: 11.5,
                color: passed ? AppColors.success : AppColors.warning,
              ),
            ),
          ],
        ],
      ),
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
                      style: TextStyle(fontSize: 11, color: color),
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
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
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
  const _GateTile({required this.info, this.reading});

  final UnderstandGateInfo info;

  /// Số đo của phiên này — `null` khi chưa đọc được (không có nghĩa là 0.0).
  final UnderstandGateReading? reading;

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
                    fontSize: 11,
                    height: 1.35,
                    color: Colors.grey[600],
                  ),
                ),
                if (reading != null)
                  Text(
                    reading!.hasValue
                        ? '${context.uiText('số đo phiên này')}: '
                            '${reading!.value!.toStringAsFixed(2)} · '
                            '${reading!.note}'
                        : '${context.uiText('chưa có số')}: ${reading!.note}',
                    key: Key('understand-gate-number-${info.gate.name}'),
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: reading!.hasValue
                          ? AppColors.success
                          : Colors.grey[600],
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
