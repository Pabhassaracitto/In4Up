import 'package:in4up/core/language/localized_material.dart';
import 'package:provider/provider.dart';

import '../../features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import '../../features/learn_by_heart/screens/learn_by_heart_hub_screen.dart';
import '../../providers/soundlist_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../tools/sound_list/sound_list_screen.dart';
import 'memory_provider.dart';
import 'memory_tab_connector.dart';
import 'models/memory_vocab_sync_logic.dart';
import 'widgets/remember_sanctuary_bar.dart';
import 'widgets/remember_workspace_header.dart';

/// NHỚ-WORKSPACE-002 · ADR-0069 (D1, D2) · NHỚ-WORKSPACE-010 — không gian hợp nhất Tab Nhớ.
///
/// Public API (constructor + callback) giữ NGUYÊN như trước để
/// `main_shell.dart` và các bài test cũ không phải đổi.
/// Pha P1 bổ sung:
/// - Một nguồn sự thật cho `dueCount` / `totalWords` (hợp nhất `VocabularyProvider`
///   và `MemoryController` qua [computeUnifiedRememberCounts]).
/// - Thanh chuyển 3 ngăn *Segmented Sanctuary*:
///   `[ Từ & Khái niệm | Thuộc lòng | Âm mục ]` ngay trong Tab Nhớ.
/// - Tiếp nhận đầy đủ các callback công cụ mở rộng của `NHỚ-WORKSPACE-010`
///   (Âm mục, Tam giác, Venn, YouGlish, Thống kê từ).
class RememberWorkspaceScreen extends StatefulWidget {
  final VoidCallback onOpenReview;
  final VoidCallback onOpenWordList;
  final VoidCallback onOpenTimeline;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenQuickActions;
  final VoidCallback? onOpenLearnByHeart;
  final RememberSanctuarySegment initialSegment;

  /// Bổ sung NHỚ-WORKSPACE-010 — tool liên quan tab Nhớ từng "chôn sâu"
  /// trong Quick Actions, giờ hiện ngay trên thanh công cụ tab Nhớ.
  final VoidCallback? onOpenSoundList;
  final VoidCallback? onOpenTriangle;
  final VoidCallback? onOpenVenn;
  final VoidCallback? onOpenYouGlish;
  final VoidCallback? onOpenWordListStats;

  const RememberWorkspaceScreen({
    super.key,
    required this.onOpenReview,
    required this.onOpenWordList,
    required this.onOpenTimeline,
    required this.onOpenStats,
    required this.onOpenMap,
    required this.onOpenQuickActions,
    this.onOpenLearnByHeart,
    this.onOpenSoundList,
    this.onOpenTriangle,
    this.onOpenVenn,
    this.onOpenYouGlish,
    this.onOpenWordListStats,
    this.initialSegment = RememberSanctuarySegment.words,
  });

  @override
  State<RememberWorkspaceScreen> createState() =>
      _RememberWorkspaceScreenState();
}

class _RememberWorkspaceScreenState extends State<RememberWorkspaceScreen> {
  late RememberSanctuarySegment _segment = widget.initialSegment;

  void _selectSegment(RememberSanctuarySegment next) {
    if (_segment == next) return;
    setState(() => _segment = next);
  }

  @override
  Widget build(BuildContext context) {
    final memory = MemoryProvider.controller;
    final lbh = Provider.of<LearnByHeartProvider?>(context);
    final soundlist = Provider.of<SoundlistProvider?>(context);

    return ListenableBuilder(
      listenable: memory,
      builder: (context, _) {
        return Consumer<VocabularyProvider>(
          builder: (context, vocab, _) {
            final unified = computeUnifiedRememberCounts(
              vocabWords: vocab.allWords,
              memoryItems: memory.allItems,
            );

            return Column(
              children: [
                RememberWorkspaceHeader(
                  dueCount: unified.dueCount,
                  totalWords: unified.totalWords,
                  onOpenReview: widget.onOpenReview,
                  onOpenLearnByHeart: widget.onOpenLearnByHeart != null
                      ? () => _selectSegment(
                            RememberSanctuarySegment.learnByHeart,
                          )
                      : null,
                  onOpenWordList: widget.onOpenWordList,
                  onOpenTimeline: widget.onOpenTimeline,
                  onOpenStats: widget.onOpenStats,
                  onOpenMap: widget.onOpenMap,
                  onOpenQuickActions: widget.onOpenQuickActions,
                  onOpenSoundList: widget.onOpenSoundList != null
                      ? () => _selectSegment(
                            RememberSanctuarySegment.soundGlossary,
                          )
                      : null,
                  onOpenTriangle: widget.onOpenTriangle,
                  onOpenVenn: widget.onOpenVenn,
                  onOpenYouGlish: widget.onOpenYouGlish,
                  onOpenWordListStats: widget.onOpenWordListStats,
                ),
                RememberSanctuaryBar(
                  selected: _segment,
                  onSelected: _selectSegment,
                  wordsCount: unified.totalWords,
                  reciteCount: lbh?.allItems.length,
                  soundCount: soundlist?.marks.length,
                ),
                Expanded(
                  child: _buildActiveSanctuary(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildActiveSanctuary() {
    switch (_segment) {
      case RememberSanctuarySegment.words:
        return const MemoryTabConnector();
      case RememberSanctuarySegment.learnByHeart:
        return const LearnByHeartHubScreen(embedded: true);
      case RememberSanctuarySegment.soundGlossary:
        return const SoundListScreen(embedded: true);
    }
  }
}
