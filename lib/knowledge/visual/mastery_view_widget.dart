/// Six-skill word / collection visualization. The caller supplies nullable
/// scores so that an unassessed axis is never rendered as an evaluated zero.
import 'dart:ui' as ui;

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';

import '../../core/theme/app_colors.dart';
import '../engine/archetype_classifier.dart';
import '../engine/ema_engine.dart' show MasteryVector;
import '../models/learning_state.dart' show SkillDimension;
import 'collection_scatter_painter.dart';
import 'hexagram_painter.dart';
import 'mastery_geometry.dart';

enum MasteryViewMode { word, collection }

class MasteryViewWidget extends StatefulWidget {
  final Map<SkillDimension, double?> mastery;
  final bool useIsPartial;
  final List<ScatterPoint> collectionPoints;
  final void Function(SkillDimension)? onPracticeOutput;

  const MasteryViewWidget({
    super.key,
    required this.mastery,
    this.useIsPartial = false,
    this.collectionPoints = const [],
    this.onPracticeOutput,
  });

  @override
  State<MasteryViewWidget> createState() => _MasteryViewWidgetState();
}

class _MasteryViewWidgetState extends State<MasteryViewWidget> {
  MasteryViewMode _mode = MasteryViewMode.word;

  static const _names = <SkillDimension, String>{
    SkillDimension.understanding: 'Hiểu',
    SkillDimension.listening: 'Nghe',
    SkillDimension.reading: 'Đọc',
    SkillDimension.use: 'Dùng',
    SkillDimension.speak: 'Nói',
    SkillDimension.write: 'Viết',
  };

  MasteryVector _toMasteryVector(Map<SkillDimension, double?> values) {
    final u = values[SkillDimension.understanding];
    final l = values[SkillDimension.listening];
    final r = values[SkillDimension.reading];
    final use = values[SkillDimension.use];
    final speak = values[SkillDimension.speak];
    final write = values[SkillDimension.write];
    return MasteryVector(
      understanding: u ?? 0.0,
      hasUnderstanding: u != null,
      listening: l ?? 0.0,
      hasListening: l != null,
      reading: r ?? 0.0,
      hasReading: r != null,
      useSentence: use ?? 0.0,
      hasUseSentence: use != null,
      useForm: use ?? 0.0,
      hasUseForm: use != null && !widget.useIsPartial,
      speak: speak ?? 0.0,
      hasSpeak: speak != null,
      write: write ?? 0.0,
      hasWrite: write != null,
    );
  }

  Color _archetypeColor(Archetype archetype) {
    return switch (archetype) {
      Archetype.fullMastery => AppColors.warning,
      Archetype.functionalBalanced => const Color(0xFF66BB6A),
      Archetype.receptiveHoarder => const Color(0xFF42A5F5),
      Archetype.passiveListener ||
      Archetype.textReader =>
        const Color(0xFF90CAF9),
      Archetype.imitativeSpeaker ||
      Archetype.productiveAsymmetric =>
        const Color(0xFF81C784),
      Archetype.blindSpot => Colors.white60,
    };
  }

  @override
  Widget build(BuildContext context) {
    final plotted = widget.collectionPoints
        .where(
          (point) =>
              inputMastery(point.mastery) != null &&
              outputMastery(point.mastery) != null,
        )
        .length;

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            _modeButton(MasteryViewMode.word, 'Từng từ', 'mastery_word_mode'),
            _modeButton(
              MasteryViewMode.collection,
              'Kho từ',
              'mastery_collection_mode',
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: _mode == MasteryViewMode.word
                ? _wordView(context)
                : _collectionView(context, plotted),
          ),
        ),
      ],
    );
  }

  Widget _modeButton(MasteryViewMode mode, String label, String key) {
    final active = _mode == mode;
    return OutlinedButton(
      key: Key(key),
      onPressed: () => setState(() => _mode = mode),
      style: OutlinedButton.styleFrom(
        backgroundColor: active ? const Color(0xFF354568) : Colors.transparent,
        foregroundColor: active ? Colors.white : Colors.white70,
        side: BorderSide(
          color: active ? const Color(0xFF90CAF9) : Colors.white38,
        ),
      ),
      child: Text(context.uiText(label)),
    );
  }

  Widget _wordView(BuildContext context) {
    final values = widget.mastery;
    final archetype =
        const ArchetypeClassifier().classify(_toMasteryVector(values));
    final archetypeColor = _archetypeColor(archetype);
    final vertexLabels = [
      for (final dim in SkillDimension.values) context.uiText(_names[dim]!),
    ];

    final gaps = <Widget>[];
    for (final pair in kMirrorPairs) {
      final gap = productionGap(
        center: ui.Offset.zero,
        radius: 1,
        mirrorPair: pair,
        masteryMap: values,
      );
      if (gap != null) {
        final first = context.uiText(_names[pair[0]]!);
        final second = context.uiText(_names[pair[1]]!);
        gaps.add(
          material.Text(
            '$first ↔ $second: ${(gap * 100).round()}%',
            style: const TextStyle(color: AppColors.warning, fontSize: 12),
          ),
        );
      }
    }

    return Column(
      children: [
        const SizedBox(height: 6),
        Container(
          key: const Key('mastery_archetype_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: archetypeColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: archetypeColor.withValues(alpha: 0.45)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_graph_rounded, size: 14, color: archetypeColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  context.uiText(archetype.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: archetypeColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          key: const Key('mastery_hexagram'),
          height: 235,
          width: double.infinity,
          child: CustomPaint(
            painter: HexagramPainter(
              mastery: values,
              labels: vertexLabels,
            ),
          ),
        ),
        for (var i = 0; i < SkillDimension.values.length; i++)
          _skillRow(context, i, SkillDimension.values[i], values),
        if (gaps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              context.uiText('Chênh lệch'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 14, runSpacing: 4, children: gaps),
        ],
      ],
    );
  }

  Widget _skillRow(
    BuildContext context,
    int i,
    SkillDimension dim,
    Map<SkillDimension, double?> values,
  ) {
    final value = values[dim];
    final partial =
        dim == SkillDimension.use && widget.useIsPartial && value != null;
    final display = value == null
        ? context.uiText('Chưa đánh giá')
        : '${(value * 100).round()}%${partial ? ' · ${context.uiText('Một phần')}' : ''}';
    final isOutput = i >= 3;
    final color = !isOutput ? const Color(0xFF64B5F6) : const Color(0xFF81C784);
    final canPractice = isOutput && widget.onPracticeOutput != null;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: color.withValues(alpha: 0.22),
            child: material.Text(
              '${i + 1}',
              style: TextStyle(color: color, fontSize: 11),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.uiText(_names[dim]!),
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: material.Text(
              display,
              key: Key('mastery_value_${dim.name}'),
              textAlign: TextAlign.end,
              style: TextStyle(
                color: value == null ? Colors.white60 : color,
                fontSize: 12,
              ),
            ),
          ),
          if (canPractice) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.play_circle_outline_rounded,
              size: 16,
              color: color.withValues(alpha: 0.85),
            ),
          ],
        ],
      ),
    );

    if (!canPractice) return row;
    return InkWell(
      key: Key('mastery_row_practice_${dim.name}'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => widget.onPracticeOutput!(dim),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: row,
      ),
    );
  }

  Widget _collectionView(BuildContext context, int plotted) {
    return Column(
      children: [
        SizedBox(
          key: const Key('mastery_scatter'),
          height: 260,
          width: double.infinity,
          child: CustomPaint(
            painter: CollectionScatterPainter(points: widget.collectionPoints),
          ),
        ),
        Text(
          context.uiText('Ngang: Hiểu, Nghe, Đọc. Dọc: Dùng, Nói, Viết.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Text(
          context.uiText(
            'Chỉ vẽ từ có điểm ở cả hai nhóm; trung bình chỉ tính điểm hiện có.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              context.uiText('Từ có đủ dữ liệu'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            material.Text(
              '$plotted/${widget.collectionPoints.length}',
              key: const Key('mastery_scatter_count'),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
        if (plotted == 0) ...[
          const SizedBox(height: 12),
          Text(
            context.uiText(
              'Chưa đủ dữ liệu đầu vào và đầu ra để hiển thị từ nào.',
            ),
            key: const Key('mastery_scatter_empty'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ],
    );
  }
}
