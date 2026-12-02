import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';

import '../services/tipitaka_word_difficulty_store.dart';

/// A distribution of unique words explicitly rated in this book, not a
/// measure of all words in it. Unattributed legacy ratings are not counted.
///
/// Màu/nhãn dùng chung `DifficultyLevel` (TPI-LEARN-002) — cùng bảng với
/// tab Đọc / wordlist / PDF / Web / YouTube.
class VocabularyDifficultyRail extends StatelessWidget {
  final TipitakaWordDifficultyStore store;
  final String bookKey;

  const VocabularyDifficultyRail({
    super.key,
    required this.store,
    required this.bookKey,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final counts = store.profileForBook(bookKey);
          final total = counts.values.fold<int>(0, (sum, n) => sum + n);
          if (total == 0) return const SizedBox.shrink();
          const levels = [
            DifficultyLevel.easy,
            DifficultyLevel.medium,
            DifficultyLevel.hard,
            DifficultyLevel.veryHard,
          ];
          final description = levels
              .where((level) => (counts[level] ?? 0) > 0)
              .map((level) => '${context.uiText(level.label)}: ${counts[level]}')
              .join(' · ');
          return Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.uiText('Từ đã đánh giá trong sách'),
                    style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Row(
                    children: [
                      for (final level in levels)
                        if ((counts[level] ?? 0) > 0)
                          Expanded(
                            flex: counts[level]!,
                            child: Container(height: 6, color: level.color),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(description, style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          );
        },
      );
}
