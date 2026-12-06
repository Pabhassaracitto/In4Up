// READ-WORD-STATS-01 — thống kê từ + đánh giá HÀNG LOẠT cho tab Đọc.
//
// VÌ SAO CẦN (audit v1.37.0 — yêu cầu owner):
//   "Tab đọc nâng cấp nên kế thừa chức năng thêm hàng loạt thông minh như
//    kiểu pdf hay web và thêm thống kê từ như tab từ của youtube nơi người
//    dùng thấy và quản lý từ đang học - khó, từ đã học - dễ và có khay màu
//    đánh giá hàng loạt thông minh."
//
// BA phần, mỗi phần trả lời một câu hỏi khác nhau:
//
//   1. TÔI ĐANG Ở ĐÂU?  → đếm từ theo độ khó đã đánh giá (dễ/khó/chưa).
//      Người học cần biết mình đã xử lý bao nhiêu phần trăm văn bản, nếu
//      không họ đọc lại từ đầu mỗi lần mà không thấy tiến bộ.
//
//   2. TỪ NÀO NÊN HỌC?  → `VocabBatchExtractor.extract()` — CÙNG bộ trích
//      xuất mà tab Web dùng (tần suất + vị trí trong tiêu đề + cụm từ). Dùng
//      lại chứ không viết mới: hai đường trích xuất khác nhau sẽ cho hai tập
//      từ khác nhau trên cùng một văn bản, và người dùng mất tin vào cả hai.
//
//   3. ĐÁNH GIÁ NHANH  → chọn nhiều từ rồi gán cùng một độ khó trong MỘT
//      lần. Đây là "khay màu đánh giá hàng loạt": chọn từ → chọn màu → áp.
//
// QUYẾT ĐỊNH CÓ CHỦ ĐÍCH: mặc định KHÔNG chọn từ nào. Tự chọn sẵn rồi bảo
// "bấm để thêm 47 từ" là đẩy người dùng vào việc họ không yêu cầu — 47 từ
// rác trong danh sách học của họ khó dọn hơn nhiều so với việc tự chọn 5 từ.

import 'package:flutter/material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:provider/provider.dart';

import '../../../core/language/localized_material.dart' hide Text;
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_glass.dart';
import '../../../core/theme/surface_tone.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../models/vocab_context.dart';
import '../../../models/word_analysis.dart';
import '../../../providers/text_provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../services/vocab_batch/vocab_batch_extractor.dart';
import '../../../services/vocab_batch/vocab_batch_models.dart';

/// Một dòng đếm trong phần thống kê.
class ReadWordStat {
  const ReadWordStat({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;
}

/// Tính thống kê từ văn bản đang đọc.
///
/// Hàm THUẦN (không đụng widget/Hive) để test được bằng dữ liệu dựng tay.
/// Đếm theo TỪ DUY NHẤT (không theo lần xuất hiện): người học quan tâm
/// "tôi biết 120 từ khác nhau trong bài này", không phải "tôi biết 400 lượt
/// từ".
List<ReadWordStat> computeReadWordStats(List<List<AnalyzedWord>> analyzedLines) {
  final byWord = <String, DifficultyLevel?>{};
  for (final line in analyzedLines) {
    for (final w in line) {
      final key = normalizeVocabKey(w.word);
      if (key.isEmpty) continue;
      // Lần xuất hiện sau ghi đè: nếu người dùng đã đánh dấu "khó" ở một
      // chỗ thì từ đó là khó trong cả bài — đó là điều họ muốn nói.
      final prev = byWord[key];
      byWord[key] = w.userDifficulty ?? prev;
    }
  }

  var easy = 0, medium = 0, hard = 0, veryHard = 0, unrated = 0;
  for (final d in byWord.values) {
    switch (d) {
      case DifficultyLevel.easy:
        easy++;
      case DifficultyLevel.medium:
        medium++;
      case DifficultyLevel.hard:
        hard++;
      case DifficultyLevel.veryHard:
        veryHard++;
      case null:
        unrated++;
    }
  }

  return [
    ReadWordStat(
        label: 'Đã biết (dễ)',
        count: easy,
        color: AppColors.accentRemember),
    ReadWordStat(
        label: 'Tạm được (vừa)',
        count: medium,
        color: AppColors.accentUnderstand),
    ReadWordStat(
        label: 'Đang học (khó)',
        count: hard,
        color: AppColors.warning),
    ReadWordStat(
        label: 'Rất khó',
        count: veryHard,
        color: AppColors.danger),
    ReadWordStat(
        label: 'Chưa đánh giá',
        count: unrated,
        color: AppColors.textMuted),
  ];
}

/// Đếm tổng số từ duy nhất — dùng cho dòng "đã xử lý x/y".
int totalUniqueWords(List<String> words) {
  final set = <String>{};
  for (final w in words) {
    final k = normalizeVocabKey(w);
    if (k.isNotEmpty) set.add(k);
  }
  return set.length;
}

/// Mở màn thống kê từ của tab Đọc.
Future<void> showReadWordStatsSheet(BuildContext context) {
  return showAppGlassModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppSurfaceTone.modal,
    builder: (_) => const ReadWordStatsSheet(),
  );
}

class ReadWordStatsSheet extends StatefulWidget {
  const ReadWordStatsSheet({super.key});

  @override
  State<ReadWordStatsSheet> createState() => _ReadWordStatsSheetState();
}

class _ReadWordStatsSheetState extends State<ReadWordStatsSheet> {
  /// Từ đã chọn để đánh giá hàng loạt (khoá đã chuẩn hoá).
  final Set<String> _selected = {};

  /// Độ khó sẽ áp cho lô đang chọn.
  DifficultyLevel? _bulkDifficulty;

  bool _showCandidates = false;
  List<WebExtractionCandidate> _candidates = const [];

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    final stats = computeReadWordStats(tp.analyzedLines);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollCtrl) => Column(
        children: [
          _header(context),
          Expanded(
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                _statsCard(context, stats),
                const SizedBox(height: 12),
                _bulkTray(context, tp),
                const SizedBox(height: 12),
                _candidateSection(context, tp),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Icon(Icons.insights_rounded, color: TabPalette.read.color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText('Từ vựng của văn bản này'),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            color: AppColors.textMuted,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _statsCard(BuildContext context, List<ReadWordStat> stats) {
    final rated = stats
        .where((s) => s.label != 'Chưa đánh giá')
        .fold<int>(0, (a, s) => a + s.count);
    final total = stats.fold<int>(0, (a, s) => a + s.count);
    final pct = total == 0 ? 0 : (rated * 100 / total).round();

    return AppleBentoCard(
      padding: const EdgeInsets.all(14),
      accentTint: TabPalette.read.color,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            total == 0
                ? context.uiText('Chưa có từ nào để thống kê')
                : context
                    .uiText('Đã đánh giá {value0}/{value1} từ ({value2}%)')
                    .replaceAll('{value0}', '$rated')
                    .replaceAll('{value1}', '$total')
                    .replaceAll('{value2}', '$pct'),
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          // Thanh tỉ lệ một dòng: thấy ngay mình còn bao nhiêu, không phải
          // cộng nhẩm 5 con số.
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: total == 0
                  ? Container(color: AppColors.textMuted.withValues(alpha: 0.2))
                  : Row(
                      children: [
                        for (final s in stats)
                          if (s.count > 0)
                            Expanded(
                              flex: s.count,
                              child: Container(color: s.color),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final s in stats)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: s.color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 5),
                    // Nhãn và số là HAI widget riêng: không ghép thành một
                    // chuỗi mẫu `{value0}: {value1}`. Một mẫu chung như vậy
                    // khớp với mọi chuỗi có dấu hai chấm trong app (ví dụ
                    // 'Từ điển: hello') và chặn bản dịch đúng của chúng —
                    // lỗi thật đã thấy ở test dictionary.
                    Text(
                      context.uiText(s.label),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${s.count}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Khay đánh giá hàng loạt — hiện khi đã chọn ít nhất 1 từ.
  Widget _bulkTray(BuildContext context, TextProvider tp) {
    if (_selected.isEmpty) {
      return AppleBentoCard(
        padding: const EdgeInsets.all(14),
        accentTint: AppColors.warning,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            Icon(Icons.checklist_rounded,
                size: 18, color: AppColors.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.uiText(
                    'Chọn từ ở danh sách bên dưới để đánh giá nhiều từ cùng lúc.'),
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12, height: 1.4),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _showCandidates = true),
              child: Text(context.uiText('Chọn từ')),
            ),
          ],
        ),
      );
    }

    return AppleBentoCard(
      padding: const EdgeInsets.all(14),
      accentTint: AppColors.warning,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context
                .uiText('Đã chọn {value0} từ')
                .replaceAll('{value0}', '${_selected.length}'),
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          // "Khay màu": mỗi độ khó một nút màu — cùng bảng màu với chú
          // thích phía trên, nên không phải học hai hệ màu.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _difficultyChip(context, DifficultyLevel.easy, 'Dễ',
                  AppColors.accentRemember),
              _difficultyChip(context, DifficultyLevel.medium, 'Vừa',
                  AppColors.accentUnderstand),
              _difficultyChip(context, DifficultyLevel.hard, 'Khó',
                  AppColors.warning),
              _difficultyChip(context, DifficultyLevel.veryHard, 'Rất khó',
                  AppColors.danger),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _bulkDifficulty == null
                      ? null
                      : () => _applyBulk(tp),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warning,
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: Text(context.uiText('Áp cho {value0} từ')
                      .replaceAll('{value0}', '${_selected.length}')),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => setState(() {
                  _selected.clear();
                  _bulkDifficulty = null;
                }),
                child: Text(context.uiText('Bỏ chọn')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _difficultyChip(
    BuildContext context,
    DifficultyLevel level,
    String label,
    Color color,
  ) {
    final on = _bulkDifficulty == level;
    return InkWell(
      onTap: () => setState(() => _bulkDifficulty = level),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? color : color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: on ? 2 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Dấu ✓ (không chỉ đổi màu nền): người mù màu vẫn biết đang
            // chọn mức nào.
            if (on) ...[
              Icon(Icons.check, size: 13, color: AppSurfaceTone.base),
              const SizedBox(width: 4),
            ],
            Text(
              context.uiText(label),
              style: TextStyle(
                color: on ? AppSurfaceTone.base : color,
                fontSize: 12,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Danh sách ứng viên từ do `VocabBatchExtractor` trích — CÙNG bộ trích
  /// xuất của tab Web.
  Widget _candidateSection(BuildContext context, TextProvider tp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.uiText('Từ đáng học trong văn bản'),
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!_showCandidates)
              TextButton.icon(
                onPressed: () => _loadCandidates(tp),
                icon: const Icon(Icons.auto_awesome, size: 15),
                label: Text(context.uiText('Trích xuất')),
              ),
          ],
        ),
        if (!_showCandidates)
          Text(
            context.uiText(
                'Trích từ theo tần suất + cụm từ, giống tab Web. Không tự chọn sẵn — bạn chọn từ nào đáng học.'),
            style: TextStyle(
                color: AppColors.textMuted, fontSize: 11.5, height: 1.4),
          ),
        if (_showCandidates) ...[
          if (_candidates.isEmpty)
            Text(
              context.uiText('Không tìm thấy từ nào đáng trích'),
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          else
            ..._candidates.map((c) => _candidateTile(context, c, tp)),
        ],
      ],
    );
  }

  void _loadCandidates(TextProvider tp) {
    final buffer = StringBuffer();
    for (final line in tp.lines) {
      buffer.writeln(line.content);
    }
    final text = buffer.toString();
    setState(() {
      _showCandidates = true;
      _candidates = VocabBatchExtractor.extract(
        text,
        pageTitle: tp.currentDocument?.title ?? '',
        maxItems: 60,
      );
    });
  }

  Widget _candidateTile(
      BuildContext context, WebExtractionCandidate c, TextProvider tp) {
    final selected = _selected.contains(c.normalized);
    return CheckboxListTile(
      value: selected,
      onChanged: (v) => setState(() {
        if (v == true) {
          _selected.add(c.normalized);
        } else {
          _selected.remove(c.normalized);
        }
      }),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.warning,
      title: Row(
        children: [
          Flexible(
            child: Text(
              c.text,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (c.isPhrase) ...[
            const SizedBox(width: 6),
            Text(
              context.uiText('cụm'),
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ],
      ),
      subtitle: Text(
        // Tần suất là con số ĐO ĐƯỢC, không phải điểm số bịa.
        context
            .uiText('xuất hiện {value0} lần')
            .replaceAll('{value0}', '${c.frequency}'),
        style: TextStyle(color: AppColors.textMuted, fontSize: 11),
      ),
    );
  }

  void _applyBulk(TextProvider tp) {
    final difficulty = _bulkDifficulty;
    if (difficulty == null || _selected.isEmpty) return;
    final vocab = context.read<VocabularyProvider>();

    // Áp qua `upsertDifficulty` — CÙNG đường mà tab Web dùng khi thêm hàng
    // loạt, nên từ vào danh sách học giống hệt dù đi từ đâu.
    for (final word in _selected) {
      vocab.upsertDifficulty(
        text: word,
        difficulty: difficulty,
        context: VocabContext.fromStory(
          storyTitle: tp.currentDocument?.title ?? 'Read Mode',
          lineIndex: 0,
          // `surroundingText` phải là câu chứa từ thật — `markWordDifficulty`
          // bên dưới gán ngữ cảnh đầy đủ hơn; ở đây chỉ cần một giá trị hợp
          // lệ để bản ghi không bị coi là "không có ngữ cảnh".
          surroundingText: word,
        ),
      );
    }

    // Đánh dấu trên văn bản đang đọc: tìm mọi vị trí của từ và gán độ khó,
    // để màu trong tab Đọc đổi NGAY — người dùng thấy việc mình vừa làm.
    for (var i = 0; i < tp.analyzedLines.length; i++) {
      for (var j = 0; j < tp.analyzedLines[i].length; j++) {
        final w = tp.analyzedLines[i][j];
        if (_selected.contains(normalizeVocabKey(w.word))) {
          tp.markWordDifficulty(i, j, difficulty);
        }
      }
    }

    if (!mounted) return;
    final n = _selected.length;
    setState(() {
      _selected.clear();
      _bulkDifficulty = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context
              .uiText('Đã đánh giá {value0} từ')
              .replaceAll('{value0}', '$n'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
