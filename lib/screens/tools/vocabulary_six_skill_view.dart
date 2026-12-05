import 'dart:async';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../../knowledge/integration/vocabulary_mastery_projection.dart';
import '../../knowledge/integration/vocabulary_output_store.dart';
import '../../knowledge/models/learning_state.dart' show SkillDimension;
import '../../knowledge/visual/collection_scatter_painter.dart';
import '../../knowledge/visual/mastery_view_widget.dart';
import '../../models/word_entry.dart';
import 'widgets/six_skill_output_practice_sheet.dart';

/// Chế độ xem 6 kỹ năng (`Input: Hiểu · Nghe · Đọc` ↔ `Output: Dùng · Nói · Viết`).
///
/// Tuân thủ bất biến `ADR-0025`:
/// - KHÔNG sửa đổi hay migrate lịch SM-2 của `WordEntry`.
/// - Đọc bằng chứng Output từ kho độc lập [VocabularyOutputStore]; nếu mục từ
///   chưa kiểm tra Output thì vẫn giữ nguyên hợp đồng đỉnh rỗng («Chưa đánh giá»).
class VocabularySixSkillView extends StatefulWidget {
  final List<WordEntry> words;
  final VocabularyOutputStore? outputStore;
  final Future<void> Function(String text, String language)? pronounce;
  final Future<String> Function(String word, String language)? recognizeSpeech;

  const VocabularySixSkillView({
    super.key,
    required this.words,
    this.outputStore,
    this.pronounce,
    this.recognizeSpeech,
  });

  @override
  State<VocabularySixSkillView> createState() => _VocabularySixSkillViewState();
}

class _VocabularySixSkillViewState extends State<VocabularySixSkillView> {
  String? _selectedId;

  VocabularyOutputStore get _store =>
      widget.outputStore ?? VocabularyOutputStore.instance;

  @override
  void initState() {
    super.initState();
    if (widget.outputStore == null) {
      unawaited(_store.ensureLoaded());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) {
      return Center(
        child: Text(
          context.uiText('Chưa có từ vựng'),
          style: const TextStyle(color: Colors.white70),
        ),
      );
    }

    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final selected = widget.words
                .where((word) => word.id == _selectedId)
                .firstOrNull ??
            widget.words.first;
        final selectedOutput = _store.vectorFor(selected.id);
        final current = VocabularyMasteryProjection.fromWord(
          selected,
          output: selectedOutput,
        );
        final points = <ScatterPoint>[
          for (final word in widget.words)
            ScatterPoint(
              unitId: word.id,
              mastery: VocabularyMasteryProjection.fromWord(
                word,
                output: _store.vectorFor(word.id),
              ).values,
            ),
        ];

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    key: const Key('mastery_choose_word'),
                    onPressed: _chooseWord,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.search, size: 18),
                        const SizedBox(width: 6),
                        Text(context.uiText('Chọn từ')),
                        const SizedBox(width: 8),
                        Flexible(
                          child: material.Text(
                            selected.word,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('mastery_open_output_lab'),
                    onPressed: () => _openOutputPractice(
                      selected,
                      SkillDimension.use,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          AppColors.success.withValues(alpha: 0.18),
                      foregroundColor: const Color(0xFFA5D6A7),
                    ),
                    icon: const Icon(Icons.bolt_rounded, size: 17),
                    label: Text(
                      context.uiText('Luyện đầu ra'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Column(
                children: [
                  Text(
                    context.uiText(
                      'Điểm Hiểu, Nghe, Đọc là điểm hiện đang lưu, không phải EMA.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  if (selectedOutput == null) ...[
                    const SizedBox(height: 2),
                    Text(
                      context.uiText(
                        'Chưa có bằng chứng Dùng, Nói, Viết cho từ này.',
                      ),
                      key: const Key('mastery_output_unavailable'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFFCC80),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: MasteryViewWidget(
                mastery: current.values,
                useIsPartial: current.useIsPartial,
                collectionPoints: points,
                onPracticeOutput: (dim) => _openOutputPractice(selected, dim),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openOutputPractice(
    WordEntry word,
    SkillDimension initialSkill,
  ) {
    return SixSkillOutputPracticeSheet.show(
      context,
      word: word,
      store: _store,
      initialSkill: initialSkill,
      pronounce: widget.pronounce,
      recognizeSpeech: widget.recognizeSpeech,
    );
  }

  Future<void> _chooseWord() async {
    final id = await showAppGlassModalSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.8,
        child: _MasteryWordPicker(words: List.of(widget.words)),
      ),
    );
    if (id != null && mounted) setState(() => _selectedId = id);
  }
}

class _MasteryWordPicker extends StatefulWidget {
  final List<WordEntry> words;

  const _MasteryWordPicker({required this.words});

  @override
  State<_MasteryWordPicker> createState() => _MasteryWordPickerState();
}

class _MasteryWordPickerState extends State<_MasteryWordPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matches = q.isEmpty
        ? widget.words
        : widget.words
            .where(
              (word) =>
                  word.word.toLowerCase().contains(q) ||
                  word.meaning.toLowerCase().contains(q),
            )
            .toList();
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            TextField(
              key: const Key('mastery_word_search'),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search, color: Colors.white70),
                hintText: context.uiText('Tìm từ hoặc nghĩa'),
                hintStyle: const TextStyle(color: Colors.white60),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            Expanded(
              child: matches.isEmpty
                  ? Center(
                      child: Text(
                        context.uiText('Không tìm thấy từ'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    )
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final word = matches[index];
                        return ListTile(
                          key: ValueKey('mastery_pick_${word.id}'),
                          title: material.Text(
                            word.word,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: material.Text(
                            word.meaning,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          onTap: () => Navigator.pop(context, word.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
