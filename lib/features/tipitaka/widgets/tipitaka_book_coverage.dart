import 'dart:async';

// Chỉ import `localized_material` (nó export material trừ `Text` + shim
// `Text` dịch theo locale) — import material trực tiếp sẽ làm `Text` mơ hồ.
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';

import '../services/db_service.dart';
import '../services/tipitaka_coverage.dart';
import '../services/tipitaka_word_difficulty_store.dart';

/// Độ phủ từ đã biết của một sách trong thư viện (TPI-LEARN-002 F5).
///
/// Đo trên mẫu 300 đoạn đầu — đủ đại diện cho một con số ước lượng, rẻ
/// (một query). Chỉ hiện khi người dùng đã chấm từ trong sách này (giống
/// rail phân bố); token được cache nên chấm thêm từ chỉ cần tính lại %.
/// Kế thừa `YtCoverageService` của YouTube.
class TipitakaBookCoverage extends StatefulWidget {
  final TipitakaWordDifficultyStore store;
  final String bookKey;
  final int bookId;

  const TipitakaBookCoverage({
    super.key,
    required this.store,
    required this.bookKey,
    required this.bookId,
  });

  @override
  State<TipitakaBookCoverage> createState() => _TipitakaBookCoverageState();
}

class _TipitakaBookCoverageState extends State<TipitakaBookCoverage> {
  List<String>? _tokens;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.store.ensureLoaded().then((_) => _loadIfNeeded()));
  }

  Future<void> _loadIfNeeded() async {
    if (_tokens != null || _loading) return;
    if (widget.store.ratingsForBook(widget.bookKey).isEmpty) return;
    setState(() => _loading = true);
    try {
      final db = await TipitakaDb.openReady();
      final segments = await TipitakaDb.getSegmentsByBook(
        db,
        widget.bookId,
        limit: 300,
      );
      final tokens = <String>[];
      for (final segment in segments) {
        tokens.addAll(tipitakaContentTokens(segment.canonicalPaliText));
      }
      if (mounted) {
        setState(() {
          _tokens = tokens;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          // Store có thể load xong sau initState (hoặc người dùng vừa chấm
          // từ ở reader) — thử tải mẫu khi có rating mà chưa có token.
          if (_tokens == null &&
              !_loading &&
              widget.store.isLoaded &&
              widget.store.ratingsForBook(widget.bookKey).isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _loadIfNeeded());
          }
          final tokens = _tokens;
          if (tokens == null || tokens.isEmpty) {
            return const SizedBox.shrink();
          }
          final coverage = computeTipitakaCoverage(
            tokens: tokens,
            isKnown: (word) =>
                widget.store.levelFor(word) == DifficultyLevel.easy,
          );
          if (coverage.tokens == 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(Icons.school_outlined, size: 14),
                const SizedBox(width: 5),
                Text(
                  '${context.uiText('Độ phủ từ đã biết')}: ${coverage.percent}%',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          );
        },
      );
}
