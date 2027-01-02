// PLAN-065 Phase 4b S2 — lớp nối TỐI THIỂU giữa nút mindmap và đường ray
// WordEntry/LearnByHeart đã có (PLAN-043, ADR-0001, ADR-0023).
//
// Bảo chứng bất biến:
//  * KHÔNG tạo hệ từ vựng, identity hay scheduler song song: nút chỉ giữ
//    `WordEntry.id` (mind_node.wordId) và mọi điểm số đi qua
//    `VocabularyProvider.reviewWordSkill` → `SkillReviewData.review` →
//    hàm SM-2 DUY NHẤT `SM2Algorithm.calculate`.
//  * Thang 4 nút Lại/Khó/Tốt/Dễ ánh xạ đúng quality SM-2 đã dùng ở
//    `single_word_review_screen.dart` (1 / 3 / 4 / 5).
//  * Golden Rule #2 (ADR-0001): thẻ này ôn trục Hiểu (mặt chữ ↔ nghĩa),
//    vì vậy chỉ gọi `Skill.understand`; KHÔNG đụng `listenData`/`readData`.
//  * Màu nền/viền lấy từ token `AppColors` sẵn có (không màu trần);
//    ngưỡng «Đã thuộc» khớp bộ lọc trạng thái của VocabularyProvider.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../../models/word_entry.dart';
import '../../providers/vocabulary_bridge.dart';
import '../../providers/vocabulary_provider.dart';

/// Ba trạng thái nhớ của một nút ĐÃ gắn `WordEntry.id`.
enum MindReviewStatus {
  newEntry,
  learning,
  mastered,
}

extension MindReviewStatusLabel on MindReviewStatus {
  String get label => switch (this) {
        MindReviewStatus.newEntry => 'Mới',
        MindReviewStatus.learning => 'Đang học',
        MindReviewStatus.mastered => 'Đã thuộc',
      };
}

/// Bảng màu nền/viền cho một trạng thái nhớ — dẫn xuất từ `AppColors`
/// (không hex trần), dùng chung cho Map painter, Outline và thẻ ôn tập.
final class MindReviewTokens {
  const MindReviewTokens({
    required this.status,
    required this.fill,
    required this.border,
  });

  final MindReviewStatus status;
  final Color fill;
  final Color border;

  String get label => status.label;
}

/// Khớp `VocabularyProvider` bộ lọc trạng thái `mastered` (mastery >= 0.9).
const double kMindReviewMasteredThreshold = 0.9;

/// Ánh xạ trạng thái nhớ thuần từ dữ liệu SM-2 sẵn có của [WordEntry].
///
/// «Mới» là entry chưa có lượt ôn và mastery bằng 0. Một lượt Again vẫn
/// là «Đang học» (đã bắt đầu nhưng chưa thuộc), đúng với trạng thái học
/// thay vì xoá lịch sử chỉ vì score bị clamp về 0.
MindReviewStatus mindReviewStatusOf(WordEntry entry) {
  if (entry.mastery >= kMindReviewMasteredThreshold) {
    return MindReviewStatus.mastered;
  }
  if (entry.totalReviews == 0 && entry.mastery <= 0.0) {
    return MindReviewStatus.newEntry;
  }
  return MindReviewStatus.learning;
}

MindReviewTokens mindReviewTokensOf(MindReviewStatus status) => switch (status) {
      MindReviewStatus.newEntry => MindReviewTokens(
          status: status,
          fill: AppColors.surfaceElevated,
          border: AppColors.borderStrong,
        ),
      MindReviewStatus.learning => MindReviewTokens(
          status: status,
          fill: AppColors.warning.withValues(alpha: 0.16),
          border: AppColors.warning,
        ),
      MindReviewStatus.mastered => MindReviewTokens(
          status: status,
          fill: AppColors.success.withValues(alpha: 0.16),
          border: AppColors.success,
        ),
    };

/// Null khi nút chưa gắn mục học hoặc mục học không còn tồn tại ⇒ nút
/// hiển thị như cũ (không chiếm hành động chạm sẵn có).
MindReviewTokens? mindReviewTokensForEntry(WordEntry? entry) =>
    entry == null ? null : mindReviewTokensOf(mindReviewStatusOf(entry));

/// Bốn mức chấm điểm theo đúng thang SM-2 của WordEntry
/// (`single_word_review_screen._buildSM2Bar`): Again=1, Hard=3, Good=4, Easy=5.
enum MindReviewRating {
  again('Lại', 1, AppColors.danger),
  hard('Khó', 3, AppColors.warning),
  good('Tốt', 4, AppColors.success),
  easy('Dễ', 5, AppColors.jade);

  const MindReviewRating(this.label, this.quality, this.color);

  /// Nhãn nguồn tiếng Việt; render qua `context.uiText(...)`.
  final String label;
  final int quality;
  final Color color;
}

/// Seam tối thiểu để widget test bắn fake WordEntry / fake scheduler mà
/// không cần Hive hay VocabularyProvider thật.
abstract class MindWordReviewPort {
  /// Kho từ vựng sẵn sàng (thiếu ⇒ tính năng tự ẩn, INV số 2).
  bool get isAvailable;

  /// Nguồn thông báo đổi điểm để màu nút cập nhật ngay trong phiên.
  Listenable? get changes => null;

  /// Tra cứu theo đúng khoá `WordEntry.id`.
  WordEntry? entryFor(String wordId);

  /// Gợi ý mục học sẵn có để gắn vào nút có nhãn [text].
  List<WordEntry> candidatesFor(String text);

  /// Gửi điểm về scheduler sẵn có.
  void review(String wordId, MindReviewRating rating);
}

/// Nối mặc định vào `VocabularyBridge` / `VocabularyProvider` hiện hành.
class VocabularyMindWordReviewPort implements MindWordReviewPort {
  VocabularyMindWordReviewPort({VocabularyProvider? provider})
      : _injected = provider;

  final VocabularyProvider? _injected;

  VocabularyProvider? get _provider => _injected ?? VocabularyBridge.provider;

  @override
  bool get isAvailable {
    final provider = _provider;
    return provider != null && provider.allWords.isNotEmpty;
  }

  @override
  Listenable? get changes => _injected ?? VocabularyBridge.notifier;

  @override
  WordEntry? entryFor(String wordId) => _provider?.findById(wordId);

  @override
  List<WordEntry> candidatesFor(String text) {
    final provider = _provider;
    if (provider == null) return const <WordEntry>[];
    final query = text.trim().toLowerCase();

    final out = <WordEntry>[];
    if (query.isNotEmpty) {
      final exact = provider.resolveSurfaceForm(query);
      if (exact != null) out.add(exact);
      for (final entry in provider.allWords) {
        if (out.length >= 8) break;
        if (out.any((e) => e.id == entry.id)) continue;
        if (entry.word.toLowerCase().contains(query) ||
            entry.meaning.toLowerCase().contains(query) ||
            entry.surfaceForms
                .any((form) => form.toLowerCase().contains(query))) {
          out.add(entry);
        }
      }
    }
    // Không bắt người dùng phải đặt nhãn nút trùng từ: sau gợi ý khớp,
    // vẫn cho chọn bất kỳ mục học sẵn có (tối đa 8) — không tạo entry mới.
    for (final entry in provider.allWords) {
      if (out.length >= 8) break;
      if (out.any((e) => e.id == entry.id)) continue;
      out.add(entry);
    }
    return out;
  }

  @override
  void review(String wordId, MindReviewRating rating) {
    // Chỉ gọi scheduler SM-2 đã có; không sửa/ghi lõi scheduler ở đây.
    _provider?.reviewWordSkill(wordId, Skill.understand, rating.quality);
  }
}

/// Badge trạng thái nhớ dùng chung ở Dàn ý và thẻ lật ôn tập.
class MindNodeReviewBadge extends StatelessWidget {
  const MindNodeReviewBadge({super.key, required this.tokens});

  final MindReviewTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tokens.fill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.border),
      ),
      child: Text(
        context.uiText(tokens.label),
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Thẻ lật một WordEntry: mặt chữ trước, mặt nghĩa sau khi chạm; chỉ sau
/// khi lật mới hiện bốn nút chấm điểm. [onRate] nhận đúng quality SM-2.
class MindNodeReviewCard extends StatefulWidget {
  const MindNodeReviewCard({
    super.key,
    required this.entry,
    required this.onRate,
  });

  final WordEntry entry;
  final ValueChanged<MindReviewRating> onRate;

  @override
  State<MindNodeReviewCard> createState() => _MindNodeReviewCardState();
}

class _MindNodeReviewCardState extends State<MindNodeReviewCard> {
  bool _showMeaning = false;

  void _flip() => setState(() => _showMeaning = !_showMeaning);

  @override
  Widget build(BuildContext context) {
    final tokens = mindReviewTokensOf(mindReviewStatusOf(widget.entry));
    final faceLabel = context.uiText(_showMeaning ? 'Mặt nghĩa' : 'Mặt chữ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.uiText('Ôn tập'),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              MindNodeReviewBadge(tokens: tokens),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            faceLabel,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            key: const Key('mind-review-flip'),
            onTap: _flip,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 120),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: tokens.fill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border, width: 1.5),
              ),
              child: Center(
                child: material.Text(
                  _showMeaning ? widget.entry.meaning : widget.entry.word,
                  key: ValueKey<String>(
                    _showMeaning ? 'mind-review-meaning' : 'mind-review-word',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText('Chạm để lật'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
          if (_showMeaning) ...[
            const SizedBox(height: 12),
            Text(
              context.uiText('Chấm điểm'),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final rating in MindReviewRating.values)
                  SizedBox(
                    width: 76,
                    child: OutlinedButton(
                      key: ValueKey<String>('mind-review-rate-${rating.name}'),
                      onPressed: () => widget.onRate(rating),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        backgroundColor: rating.color.withValues(alpha: 0.10),
                        side: BorderSide(color: rating.color),
                        minimumSize: const Size(76, 44),
                      ),
                      child: Text(context.uiText(rating.label)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
