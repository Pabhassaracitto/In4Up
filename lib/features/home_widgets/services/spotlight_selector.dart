import '../../../models/word_entry.dart';

/// Lý do ưu tiên xuất hiện trên Widget «Từ Đập Vào Mắt» (`PLAN-054` Q4).
enum SpotlightSalienceReason {
  /// Từ điểm mù / hay sai (`45%` trọng số).
  lapse('lapse'),

  /// Từ vừa lưu trong 48 giờ gần nhất (`30%` trọng số).
  fresh('fresh'),

  /// Từ đến hạn hoặc sắp phai trí nhớ (`25%` trọng số).
  fading('fading');

  const SpotlightSalienceReason(this.wireName);

  final String wireName;
}

class SpotlightCandidate {
  const SpotlightCandidate({
    required this.entry,
    required this.reason,
    required this.encounters,
  });

  final WordEntry entry;
  final SpotlightSalienceReason reason;
  final int encounters;
}

/// Bộ lọc thuần Dart chọn danh sách từ vựng cho «Từ Đập Vào Mắt» (`ADR-0048`).
///
/// Phân bổ ưu tiên theo xác nhận Q4:
/// - `45%` từ điểm mù / hay quên (`MasteryZone.blindSpot` hoặc `accuracy < 0.55`)
/// - `30%` từ mới lưu trong 48 giờ gần nhất
/// - `25%` từ đến hạn / sắp phai trí nhớ
///
/// Loại trừ hoàn toàn các từ người dùng đã đánh dấu «✓ Đã thuộc / Xong không ôn»
/// (`entry.isRetiredFromWidget == true`) và các mục trống nghĩa.
class SpotlightSelector {
  const SpotlightSelector._();

  static const int defaultMaxItems = 10;

  static List<SpotlightCandidate> select(
    List<WordEntry> allWords, {
    int maxItems = defaultMaxItems,
    DateTime? now,
  }) {
    if (maxItems <= 0 || allWords.isEmpty) return const [];
    final clock = now ?? DateTime.now();

    final eligible = allWords.where((w) {
      if (w.isRetiredFromWidget || w.isUnborn) return false;
      return w.word.trim().isNotEmpty && w.meaning.trim().isNotEmpty;
    }).toList();

    if (eligible.isEmpty) return const [];

    final lapseBucket = <WordEntry>[];
    final freshBucket = <WordEntry>[];
    final fadingBucket = <WordEntry>[];

    for (final w in eligible) {
      final hasLapsedReviews = w.totalReviews > 0 && w.accuracy < 0.55;
      final isFresh =
          clock.difference(w.createdAt).inHours.abs() <= 48 &&
          !hasLapsedReviews;
      final isLapse =
          hasLapsedReviews || (!isFresh && w.zone == MasteryZone.blindSpot);
      if (isLapse) {
        lapseBucket.add(w);
      } else if (isFresh) {
        freshBucket.add(w);
      } else {
        fadingBucket.add(w);
      }
    }

    // Sắp xếp từng rổ theo mức độ cần đập vào mắt cao nhất trước.
    lapseBucket.sort((a, b) {
      final accCmp = a.accuracy.compareTo(b.accuracy);
      if (accCmp != 0) return accCmp;
      return a.mastery.compareTo(b.mastery);
    });
    freshBucket.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    fadingBucket.sort((a, b) {
      final dueCmp = a.daysUntilDue.compareTo(b.daysUntilDue);
      if (dueCmp != 0) return dueCmp;
      return a.mastery.compareTo(b.mastery);
    });

    final targetTotal =
        eligible.length < maxItems ? eligible.length : maxItems;
    final lapseQuota = ((targetTotal * 45 + 50) ~/ 100).clamp(1, targetTotal);
    final freshQuota = ((targetTotal * 30 + 50) ~/ 100).clamp(0, targetTotal);
    final fadingQuota =
        (targetTotal - lapseQuota - freshQuota).clamp(0, targetTotal);

    final pickedIds = <String>{};
    final results = <SpotlightCandidate>[];

    void takeFrom(
      List<WordEntry> bucket,
      SpotlightSalienceReason reason,
      int count,
    ) {
      if (count <= 0) return;
      var added = 0;
      for (final w in bucket) {
        if (results.length >= targetTotal || added >= count) break;
        if (!pickedIds.add(w.id)) continue;
        results.add(
          SpotlightCandidate(
            entry: w,
            reason: reason,
            encounters: computeEncounters(w),
          ),
        );
        added++;
      }
    }

    takeFrom(lapseBucket, SpotlightSalienceReason.lapse, lapseQuota);
    takeFrom(freshBucket, SpotlightSalienceReason.fresh, freshQuota);
    takeFrom(fadingBucket, SpotlightSalienceReason.fading, fadingQuota);

    // Lấp đầy phần dư nếu một rổ ít từ hơn hạn ngạch (ví dụ người mới học chỉ có từ mới).
    if (results.length < targetTotal) {
      takeFrom(
        lapseBucket,
        SpotlightSalienceReason.lapse,
        targetTotal - results.length,
      );
    }
    if (results.length < targetTotal) {
      takeFrom(
        freshBucket,
        SpotlightSalienceReason.fresh,
        targetTotal - results.length,
      );
    }
    if (results.length < targetTotal) {
      takeFrom(
        fadingBucket,
        SpotlightSalienceReason.fading,
        targetTotal - results.length,
      );
    }

    return results;
  }

  static int computeEncounters(WordEntry entry) {
    final raw = entry.encounterCount + entry.totalReviews + entry.glanceCount;
    return raw < 1 ? 1 : raw;
  }
}
