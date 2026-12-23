// lib/screens/memory_mode/widgets/flashcard_presenter.dart

import 'dart:math';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../features/vocab_image/vocab_image_picker_sheet.dart';
import '../../../features/tts/tts_service.dart';
import '../models/memory_context_audio_logic.dart';
import '../services/memory_source_launcher.dart';
import '../services/memory_vocab_audio.dart';
import '../../../features/vocab_image/vocabulary_media_widget.dart';
import '../../../providers/vocabulary_provider.dart';
import '../controllers/memory_controller.dart';
import '../models/memory_item.dart';
import '../models/memory_stage.dart';
import '../models/rating_gate.dart';
import '../models/review_session.dart'; // ← SwipeDirection lấy từ đây
import '../sheets/review_settings_sheet.dart';
import 'learn_first_card_view.dart';
import 'swipe_grade_resolver.dart';

/// ADR-0069 (D3) — mở hộp thoại chỉnh sửa nhanh thẻ nhớ dùng chung cho cả
/// FlashcardPresenter, MemoryGardenView và MemoryListView.
Future<void> showEditMemoryCardDialog(
  BuildContext context,
  MemoryItem card,
  MemoryController controller,
) async {
  final result =
      await showDialog<({String meaning, String phonetic, String example})>(
    context: context,
    builder: (_) => _EditMemoryCardDialog(card: card),
  );
  if (!context.mounted || result == null) return;
  controller.updateDetails(
    card.id,
    meaning: result.meaning,
    phonetic: result.phonetic,
    example: result.example,
  );
}

// ══════════════════════════════════════════════════════
//  LEARN PHASE — THƯ-35 (VOCAB-LEARN-FIRST-001)
// ══════════════════════════════════════════════════════
/// Giai đoạn của một thẻ trong phiên ôn khi «Học trước khi kiểm tra» bật.
///
/// [learn] — bước học: xem từ/nghĩa/ví dụ/nguồn + nghe; KHÔNG chấm điểm,
/// KHÔNG ghi SRS (chỉ luồng đánh giá ở [test] mới cập nhật).
/// [test]  — đúng UI kiểm tra cũ (lật thẻ + nút/vuốt chấm điểm).
enum _LearnPhase { learn, test }

// ══════════════════════════════════════════════════════
//  SWIPE CONTROLLER - Logic timer ngầm
// ══════════════════════════════════════════════════════
/// PSRC-197 — phần ngưỡng thời gian đã tách sang `SwipeGradeResolver`
/// (test được bằng logic thuần); ở đây chỉ còn việc đo thời gian.
class _SwipeTimerController {
  DateTime? _cardShownAt;

  void onCardShown() => _cardShownAt = DateTime.now();

  Duration get _elapsed {
    if (_cardShownAt == null) return const Duration(seconds: 99);
    return DateTime.now().difference(_cardShownAt!);
  }

  /// Vuốt → Grade (có timer ngầm)
  ReviewGrade resolveGrade(SwipeDirection dir) =>
      SwipeGradeResolver.resolve(dir, _elapsed);
}

// ══════════════════════════════════════════════════════
//  FLASHCARD PRESENTER - Entry point
// ══════════════════════════════════════════════════════
class FlashcardPresenter extends StatefulWidget {
  const FlashcardPresenter({super.key});

  @override
  State<FlashcardPresenter> createState() => _FlashcardPresenterState();
}

class _FlashcardPresenterState extends State<FlashcardPresenter> {
  final _swipeTimer = _SwipeTimerController();
  String? _lastCardId; // Theo dõi card thay đổi để reset timer

  // THƯ-35 (VOCAB-LEARN-FIRST-001) — giai đoạn của thẻ hiện tại.
  // Học là MẶC ĐỊNH khi cài đặt bật; chỉ người học bấm «Chuyển sang kiểm
  // tra» mới sang [_LearnPhase.test] (lúc đó dựng đúng UI kiểm tra cũ).
  // Trạng thái này nằm ở presenter (KHÔNG trong controller) để không đụng
  // luồng SRS/đánh giá — chỉ đổi cách dựng UI, không ghi gì cả.
  _LearnPhase _phase = _LearnPhase.learn;
  String? _phaseCardId;
  String? _phaseSessionId;

  @override
  Widget build(BuildContext context) {
    return Consumer<MemoryController>(
      builder: (context, controller, _) {
        final card = controller.currentCard;

        // Reset timer khi chuyển card mới
        if (card != null && card.id != _lastCardId) {
          _lastCardId = card.id;
          _swipeTimer.onCardShown();
          final shownId = card.id;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            await MemoryVocabAudio.instance.ensureLoaded();
            if (!mounted || _lastCardId != shownId ||
                !MemoryVocabAudio.instance.autoRead.value) return;
            // ADR-0069 (D2): khi đang bật «Hiện nghĩa trước», không tự đọc từ
            // vựng ở mặt trước để tránh lộ đáp án trước khi người học nhớ ra.
            final hideWordOnFront = controller.showMeaningFirst &&
                (card.meaning ?? '').trim().isNotEmpty &&
                !controller.isCardFlipped;
            if (hideWordOnFront) return;
            await _speakCard(card);
          });
        }

        if (card == null) {
          _lastCardId = null;
          _phaseCardId = null;
          _phaseSessionId = null;
          return _buildComplete(context, controller);
        }

        // THƯ-35 — mỗi thẻ mới (hoặc phiên mới) bắt đầu ở BƯỚC HỌC.
        if (_phaseCardId != card.id ||
            _phaseSessionId != controller.currentSession?.id) {
          _phaseCardId = card.id;
          _phaseSessionId = controller.currentSession?.id;
          _phase = _LearnPhase.learn;
        }
        final inLearnPhase = controller.learnBeforeTest &&
            _phase == _LearnPhase.learn;

        return Column(
          children: [
            _PresenterHeader(
              current: controller.currentCardIndex + 1,
              total: controller.reviewQueue.length,
              stage: card.stage,
              onExit: controller.exitReview,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const Key('memory-review-speak'),
                  tooltip: context.uiText(
                    card.hasAudioClip ? 'Nghe câu gốc' : 'Nghe phát âm',
                  ),
                  onPressed: () => _speakCard(card),
                  icon: Icon(
                    card.hasAudioClip
                        ? Icons.graphic_eq_rounded
                        : Icons.volume_up_outlined,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: MemoryVocabAudio.instance.autoRead,
                  builder: (context, enabled, _) => TextButton.icon(
                    key: const Key('memory-review-auto-read'),
                    onPressed: () async {
                      await MemoryVocabAudio.instance.ensureLoaded();
                      final next = !MemoryVocabAudio.instance.autoRead.value;
                      final audio = MemoryVocabAudio.instance;
                      final saving = audio.setAutoRead(next);
                      final revision = audio.revision;
                      await saving;
                      final hideWordOnFront = controller.showMeaningFirst &&
                          (card.meaning ?? '').trim().isNotEmpty &&
                          !controller.isCardFlipped;
                      if (next && !hideWordOnFront && mounted &&
                          _lastCardId == card.id &&
                          audio.autoRead.value && audio.revision == revision) {
                        await _speakCard(card);
                      }
                    },
                    icon: Icon(enabled ? Icons.check_box : Icons.check_box_outline_blank),
                    label: Text(context.uiText('Tự đọc')),
                  ),
                ),
                IconButton(
                  key: const Key('memory-review-edit'),
                  tooltip: context.uiText('Chỉnh sửa thẻ nhớ'),
                  onPressed: () => _editCard(card, controller),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  key: const Key('memory-review-settings'),
                  tooltip: context.uiText('Cài đặt ôn tập'),
                  onPressed: () {
                    final stats = controller.stats;
                    ReviewSettingsSheet.show(
                      context,
                      totalDue: stats.dueToday,
                      totalItems: stats.totalItems,
                      stageDistribution: stats.stageDistribution,
                      initialShowMeaningFirst: controller.showMeaningFirst,
                      initialAllowRateBeforeFlip: controller.allowRateBeforeFlip,
                      initialLearnBeforeTest: controller.learnBeforeTest,
                      onShowMeaningFirstChanged: controller.setShowMeaningFirst,
                      onAllowRateBeforeFlipChanged:
                          controller.setAllowRateBeforeFlip,
                      onLearnBeforeTestChanged: controller.setLearnBeforeTest,
                      onStart: (settings) {
                        controller.startReview(
                          mode: settings.mode,
                          maxCards: settings.maxCards,
                          stageFilter: settings.stageFilter,
                          shuffle: settings.shuffle,
                          showMeaningFirst: settings.showMeaningFirst,
                          allowRateBeforeFlip: settings.allowRateBeforeFlip,
                          learnBeforeTest: settings.learnBeforeTest,
                        );
                      },
                    );
                  },
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
            if (inLearnPhase)
              // THƯ-35 — BƯỚC HỌC: xem từ/nghĩa/ví dụ/nguồn + nghe.
              // Không nút chấm, không vuốt chấm, không ghi SRS ở đây.
              Expanded(
                child: LearnFirstCardView(
                  item: card,
                  onStartTest: () => setState(
                    () => _phase = _LearnPhase.test,
                  ),
                ),
              )
            else ...[
              Expanded(
                child: _SwipeCardArea(
                  item: card,
                  isFlipped: controller.isCardFlipped,
                  allowRateBeforeFlip: controller.allowRateBeforeFlip,
                  showMeaningFirst: controller.showMeaningFirst,
                  swipeTimer: _swipeTimer,
                  onTap: controller.flipCard,
                  onLongPress: () => _editCard(card, controller),
                  onGrade: (grade) => _handleGrade(context, controller, grade),
                ),
              ),
              // ── Grade buttons: ẩn retired/snoozed (hiếm dùng) ──
              // PSRC-197 — hiện ngay cả khi thẻ chưa lật (mặc định); chỉ ẩn khi
              // người học tự tắt "chấm điểm khi chưa lật" trong Cài đặt ôn tập.
              if (controller.canRateCurrentCard)
                _GradeButtons(
                  onGrade: (grade) => _handleGrade(context, controller, grade),
                )
              else
                _FlipHint(),
              // Nhắc chỉ có nghĩa khi thẻ còn ở mặt trước — lật rồi thì thôi.
              if (controller.allowRateBeforeFlip && !controller.isCardFlipped)
                const _RateBeforeFlipHint(),
              // THƯ-35 — «quay lại»: từ giai đoạn kiểm tra về bước học
              // (không ghi SRS; nếu đang lật thì lật về mặt trước).
              if (controller.learnBeforeTest)
                _BackToLearnHint(
                  onBack: () {
                    if (controller.isCardFlipped) controller.flipCard();
                    setState(() => _phase = _LearnPhase.learn);
                  },
                ),
            ],
            SizedBox(height: max(24.0, MediaQuery.paddingOf(context).bottom + 8)),
          ],
        );
      },
    );
  }

  Future<void> _speakCard(MemoryItem card) async {
    final linked = Provider.of<VocabularyProvider?>(
      context,
      listen: false,
    )?.findByWord(card.word);
    final clip = resolveMemoryAudioClip(card, entry: linked);
    if (clip != null) {
      final played = await MemoryVocabAudio.instance.playContextClip(clip);
      if (played) return;
    }
    await _speak(card.word, languageCode: linked?.language);
  }

  Future<void> _speak(String word, {String? languageCode}) async {
    try {
      final tts = TtsService();
      await tts.speak(
        word,
        language: resolveBcp47LanguageTag(languageCode),
        matchVoiceLanguage: true,
      );
      if (mounted && tts.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tts.error!)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.uiText('Không phát được âm thanh. Kiểm tra giọng đọc trong Cài đặt.')),
        ));
      }
    }
  }

  Future<void> _editCard(MemoryItem card, MemoryController controller) async {
    await showEditMemoryCardDialog(context, card, controller);
  }

  Future<void> _handleGrade(
    BuildContext context,
    MemoryController controller,
    ReviewGrade grade,
  ) async {
    // Hiển thị toast feedback
    if (context.mounted) _showGradeFeedback(context, grade);

    await controller.gradeCurrentCard(grade);
  }

  void _showGradeFeedback(BuildContext context, ReviewGrade grade) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(grade.emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(
              grade.label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 700),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(grade.buttonColor).withValues(alpha: 0.95),
        margin: const EdgeInsets.fromLTRB(60, 0, 60, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }

  Widget _buildComplete(BuildContext context, MemoryController controller) {
    final stats = controller.stats;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (context, value, child) =>
                  Transform.scale(scale: value, child: child),
              child: const Text('🌺', style: TextStyle(fontSize: 72)),
            ),
            const SizedBox(height: 24),
            const Text(
              'Hoàn thành!',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              context.uiText('Đã ôn ${stats.reviewedToday} từ\nĐúng ${stats.correctToday}/${stats.reviewedToday}'),
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 16,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: stats.reviewedToday > 0
                        ? stats.correctToday / stats.reviewedToday
                        : 0.0,
                    strokeWidth: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    valueColor: const AlwaysStoppedAnimation(AppColors.success),
                  ),
                  Text(
                    stats.reviewedToday > 0
                        ? '${(stats.correctToday / stats.reviewedToday * 100).round()}%'
                        : '0%',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: controller.exitReview,
              icon: const Icon(Icons.park),
              label: const Text('Về vườn'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditMemoryCardDialog extends StatefulWidget {
  const _EditMemoryCardDialog({required this.card});
  final MemoryItem card;

  @override
  State<_EditMemoryCardDialog> createState() => _EditMemoryCardDialogState();
}

class _EditMemoryCardDialogState extends State<_EditMemoryCardDialog> {
  late final TextEditingController _meaning;
  late final TextEditingController _phonetic;
  late final TextEditingController _example;

  @override
  void initState() {
    super.initState();
    _meaning = TextEditingController(text: widget.card.meaning ?? '');
    _phonetic = TextEditingController(text: widget.card.phonetic ?? '');
    _example = TextEditingController(text: widget.card.example ?? '');
  }

  @override
  void dispose() {
    _meaning.dispose();
    _phonetic.dispose();
    _example.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Chỉnh sửa thẻ nhớ')),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.card.word),
          Text(context.uiText('Chỉ sửa thẻ nhớ; không thay đổi mục trong danh sách từ.')),
          TextField(controller: _meaning, decoration: InputDecoration(labelText: context.uiText('Nghĩa'))),
          TextField(controller: _phonetic, decoration: InputDecoration(labelText: context.uiText('Phiên âm'))),
          TextField(controller: _example, decoration: InputDecoration(labelText: context.uiText('Ví dụ'))),
        ],
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.uiText('Hủy'))),
        TextButton(
          onPressed: () => Navigator.pop(context, (
            meaning: _meaning.text.trim(),
            phonetic: _phonetic.text.trim(),
            example: _example.text.trim(),
          )),
          child: Text(context.uiText('Lưu')),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════
//  SWIPE CARD AREA - Bao ngoài _FlipCard
// ══════════════════════════════════════════════════════
class _SwipeCardArea extends StatefulWidget {
  final MemoryItem item;
  final bool isFlipped;

  /// PSRC-197 — cho phép chấm bằng vuốt khi thẻ chưa lật.
  final bool allowRateBeforeFlip;
  final bool showMeaningFirst;
  final _SwipeTimerController swipeTimer;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final void Function(ReviewGrade) onGrade;

  const _SwipeCardArea({
    required this.item,
    required this.isFlipped,
    required this.allowRateBeforeFlip,
    this.showMeaningFirst = false,
    required this.swipeTimer,
    required this.onTap,
    required this.onLongPress,
    required this.onGrade,
  });

  @override
  State<_SwipeCardArea> createState() => _SwipeCardAreaState();
}

class _SwipeCardAreaState extends State<_SwipeCardArea>
    with SingleTickerProviderStateMixin {
  // ── Drag state ──
  Offset _drag = Offset.zero;
  double _angle = 0.0;
  SwipeDirection? _activeDir;

  // ── Ngưỡng swipe ──
  static const double _hThreshold = 100.0; // ngang
  static const double _vThreshold = 80.0; // dọc (dễ hơn ngang)
  static const double _maxAngle = 0.20; // ~11.5 độ

  // ── Xác định hướng từ offset ──
  SwipeDirection? _directionOf(Offset offset) {
    final dx = offset.dx.abs();
    final dy = offset.dy.abs();
    const deadZone = 18.0;

    if (dx < deadZone && dy < deadZone) return null;

    // Ưu tiên dọc khi dy > dx * 1.2 (tránh nhầm lên/xuống với trái/phải)
    if (dy > dx * 1.2) {
      return offset.dy < 0 ? SwipeDirection.up : SwipeDirection.down;
    }
    return offset.dx > 0 ? SwipeDirection.right : SwipeDirection.left;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    setState(() {
      _drag += d.delta;
      _angle = (_drag.dx / 320.0).clamp(-_maxAngle, _maxAngle);
      _activeDir = _directionOf(_drag);
    });
  }

  void _onPanEnd(DragEndDetails _) {
    final dir = _activeDir;
    if (dir == null) {
      _snapBack();
      return;
    }

    final dist = dir == SwipeDirection.left || dir == SwipeDirection.right
        ? _drag.dx.abs()
        : _drag.dy.abs();
    final threshold = dir == SwipeDirection.up || dir == SwipeDirection.down
        ? _vThreshold
        : _hThreshold;

    if (dist >= threshold) {
      _commitSwipe(dir);
    } else {
      _snapBack();
    }
  }

  void _snapBack() {
    setState(() {
      _drag = Offset.zero;
      _angle = 0.0;
      _activeDir = null;
    });
  }

  void _commitSwipe(SwipeDirection dir) {
    // PSRC-197 — cùng một cổng quyết định với nút chấm điểm (`RatingGate`):
    // mặc định chấm được khi chưa lật; vuốt xuống (hoãn học) luôn được phép.
    if (!RatingGate.allowsSwipe(
      isFlipped: widget.isFlipped,
      direction: dir,
      allowRateBeforeFlip: widget.allowRateBeforeFlip,
    )) {
      _snapBack();
      HapticFeedback.selectionClick();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('👆 Nhấn lật thẻ trước khi đánh giá'),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final grade = widget.swipeTimer.resolveGrade(dir);
    _snapBack();
    widget.onGrade(grade);
  }

  // ── Tính progress hint (0.0 → 1.0) ──
  double get _hintProgress {
    if (_activeDir == null) return 0.0;
    final isH =
        _activeDir == SwipeDirection.left || _activeDir == SwipeDirection.right;
    final dist = isH ? _drag.dx.abs() : _drag.dy.abs();
    final threshold = isH ? _hThreshold : _vThreshold;
    return (dist / threshold).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: GestureDetector(
        onTap: widget.onTap, // lật thẻ
        onLongPress: widget.onLongPress,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // ── Card chính (giữ nguyên _FlipCard 3D) ──
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translate(_drag.dx, _drag.dy * 0.4) // dọc di ít hơn ngang
                ..rotateZ(_angle),
              child: _FlipCard(
                item: widget.item,
                isFlipped: widget.isFlipped,
                allowRateBeforeFlip: widget.allowRateBeforeFlip,
                showMeaningFirst: widget.showMeaningFirst,
              ),
            ),

            // ── Overlay khi kéo đủ xa ──
            if (_activeDir != null && _hintProgress > 0.25)
              _SwipeOverlay(
                direction: _activeDir!,
                progress: _hintProgress,
              ),

            // ── Gợi ý 4 hướng (mờ, luôn hiển thị khi không kéo) ──
            // PSRC-197 — hiện cả trước khi lật khi đã cho chấm bằng vuốt, để
            // người học biết bốn hướng đều dùng được ngay.
            if (_activeDir == null &&
                (widget.isFlipped || widget.allowRateBeforeFlip))
              const _DirectionHints(),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════
//  SWIPE OVERLAY - Hiển thị khi kéo
// ══════════════════════════════════════════════════════
class _SwipeOverlay extends StatelessWidget {
  final SwipeDirection direction;
  final double progress; // 0.0 → 1.0

  const _SwipeOverlay({required this.direction, required this.progress});

  Color get _color {
    switch (direction) {
      case SwipeDirection.right:
        return AppColors.success;
      case SwipeDirection.left:
        return AppColors.danger;
      case SwipeDirection.up:
        return AppColors.gold;
      case SwipeDirection.down:
        return const Color(0xFF9E9E9E);
    }
  }

  String get _emoji {
    switch (direction) {
      case SwipeDirection.right:
        return '😊';
      case SwipeDirection.left:
        return '😵';
      case SwipeDirection.up:
        return '⭐';
      case SwipeDirection.down:
        return '💤';
    }
  }

  String get _label {
    switch (direction) {
      case SwipeDirection.right:
        return 'Nhớ được!';
      case SwipeDirection.left:
        return 'Quên rồi';
      case SwipeDirection.up:
        return 'Thuộc lòng!';
      case SwipeDirection.down:
        return 'Hoãn học';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Fade in sau 25%, full opacity khi đạt 100%
    final opacity = ((progress - 0.25) / 0.75).clamp(0.0, 1.0);

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: opacity,
          duration: const Duration(milliseconds: 30),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _color.withValues(alpha: 0.8),
                width: 3,
              ),
              color: _color.withValues(alpha: 0.08),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_emoji, style: const TextStyle(fontSize: 52)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _color.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════
//  DIRECTION HINTS - 4 mũi tên mờ gợi ý
// ══════════════════════════════════════════════════════
class _DirectionHints extends StatelessWidget {
  const _DirectionHints();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            // ← Trái
            Positioned(
              left: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: _HintArrow(
                  icon: Icons.arrow_back_ios,
                  color: AppColors.danger,
                  label: 'Quên',
                ),
              ),
            ),
            // → Phải
            Positioned(
              right: 8,
              top: 0,
              bottom: 0,
              child: Center(
                child: _HintArrow(
                  icon: Icons.arrow_forward_ios,
                  color: AppColors.success,
                  label: 'Nhớ',
                ),
              ),
            ),
            // ↑ Lên
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: Center(
                child: _HintArrow(
                  icon: Icons.keyboard_arrow_up,
                  color: AppColors.gold,
                  label: '⭐',
                  iconSize: 28,
                ),
              ),
            ),
            // ↓ Xuống
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Center(
                child: _HintArrow(
                  icon: Icons.keyboard_arrow_down,
                  color: const Color(0xFF9E9E9E),
                  label: '💤',
                  iconSize: 28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HintArrow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final double iconSize;

  const _HintArrow({
    required this.icon,
    required this.color,
    required this.label,
    this.iconSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.18,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: iconSize),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════
//  FLIP CARD - GIỮ NGUYÊN HOÀN TOÀN từ code gốc
// ══════════════════════════════════════════════════════
class _FlipCard extends StatelessWidget {
  final MemoryItem item;
  final bool isFlipped;

  /// PSRC-197 — mặt trước chỉ mời "chấm luôn" khi thật sự được chấm.
  final bool allowRateBeforeFlip;
  final bool showMeaningFirst;

  const _FlipCard({
    required this.item,
    required this.isFlipped,
    required this.allowRateBeforeFlip,
    this.showMeaningFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: isFlipped ? pi : 0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
      builder: (context, angle, _) {
        final showBack = angle > pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi),
                  child: _BackFace(item: item),
                )
              : _FrontFace(
                  item: item,
                  allowRateBeforeFlip: allowRateBeforeFlip,
                  showMeaningFirst: showMeaningFirst,
                ),
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════
//  FRONT / BACK FACE - GIỮ NGUYÊN từ code gốc
// ══════════════════════════════════════════════════════
class _FrontFace extends StatelessWidget {
  final MemoryItem item;
  final bool allowRateBeforeFlip;
  final bool showMeaningFirst;

  const _FrontFace({
    required this.item,
    required this.allowRateBeforeFlip,
    this.showMeaningFirst = false,
  });

  @override
  Widget build(BuildContext context) {
    final stage = item.stage;
    final hasMeaning = (item.meaning ?? '').trim().isNotEmpty;
    final reversePrompt = showMeaningFirst && hasMeaning;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            stage.primaryColor.withValues(alpha: 0.15),
            stage.primaryColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: stage.primaryColor.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(stage.emoji, style: const TextStyle(fontSize: 32)),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              reversePrompt ? item.meaning! : item.word,
              style: TextStyle(
                fontSize: (reversePrompt ? 24 * stage.fontScale : 32 * stage.fontScale)
                    .clamp(16.0, 38.0),
                fontWeight: FontWeight.bold,
                color: stage.primaryColor,
                letterSpacing: reversePrompt ? 0.3 : 1,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          if (!reversePrompt && item.phonetic != null) ...[
            const SizedBox(height: 12),
            Text(
              item.phonetic!,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[500],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 32),
          Text(
            // PSRC-197 — nói rõ hai lựa chọn: lật xem nghĩa, hay chấm luôn.
            allowRateBeforeFlip
                ? 'Tap để lật · hoặc chấm luôn bên dưới'
                : 'Tap để lật',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _BackFace extends StatelessWidget {
  final MemoryItem item;
  const _BackFace({required this.item});

  /// LOTTIE-001 — minh họa hiệu dụng: ưu tiên ảnh riêng của thẻ MemoryItem;
  /// thẻ chưa có thì dùng chung ảnh của WordEntry cùng từ trong WordList
  /// (cùng app storage → file local dùng chung được, vẫn offline).
  String? _mediaUrl(BuildContext context) {
    final own = (item.imageUrl ?? '').trim();
    if (own.isNotEmpty) return own;
    final provider = Provider.of<VocabularyProvider?>(context);
    final shared = provider?.findByWord(item.word)?.imageUrl?.trim() ?? '';
    return shared.isEmpty ? null : shared;
  }

  /// VOCAB-MEDIA-003 (ADR-0013) — minh họa THỨ HAI (slot 2) của mặt sau thẻ:
  /// ưu tiên ảnh riêng của thẻ, nếu không thì dùng chung của WordEntry.
  String? _mediaUrl2(BuildContext context) {
    final own = (item.imageUrl2 ?? '').trim();
    if (own.isNotEmpty) return own;
    final provider = Provider.of<VocabularyProvider?>(context);
    final shared = provider?.findByWord(item.word)?.imageUrl2?.trim() ?? '';
    return shared.isEmpty ? null : shared;
  }

  /// URL http vừa được widget tải về app storage → ghi path local mới vào
  /// mọi kho đang trỏ URL đó (MemoryItem + WordEntry cùng từ nếu có).
  /// [slot] 1 = ảnh chính, 2 = ảnh phụ (VOCAB-MEDIA-003).
  void _applyMaterializedPath(BuildContext context, String localPath,
      {required int slot}) {
    if (slot == 2) {
      if ((item.imageUrl2 ?? '').startsWith('http')) {
        context.read<MemoryController>().updateImageUrl2(item.id, localPath);
      }
      final provider = context.read<VocabularyProvider>();
      final entry = provider.findByWord(item.word);
      if (entry != null && (entry.imageUrl2 ?? '').startsWith('http')) {
        provider.updateImageUrl2(entry.id, localPath);
      }
      return;
    }
    if ((item.imageUrl ?? '').startsWith('http')) {
      context.read<MemoryController>().updateImageUrl(item.id, localPath);
    }
    final provider = context.read<VocabularyProvider>();
    final entry = provider.findByWord(item.word);
    if (entry != null && (entry.imageUrl ?? '').startsWith('http')) {
      provider.updateImageUrl(entry.id, localPath);
    }
  }

  /// "Đổi minh họa" — mở picker (ảnh mạng/máy/dán URL Lottie) rồi áp kết
  /// quả cho cả thẻ MemoryItem lẫn WordEntry cùng từ (nếu có) để hai hệ
  /// flashcard dùng chung một minh họa. Kết quả removed → bỏ ảnh ở cả hai.
  Future<void> _changeIllustration(BuildContext context) async {
    final vocab = context.read<VocabularyProvider>();
    final controller = context.read<MemoryController>();
    final entry = vocab.findByWord(item.word);
    final result = await VocabImagePickerSheet.show(
      context,
      word: item.word,
      meaning: item.meaning ?? entry?.meaning,
      hasExistingImage: _mediaUrl(context) != null,
    );
    if (result == null || !context.mounted) return;
    if (result.removed) {
      controller.updateImageUrl(item.id, null);
      if (entry != null) vocab.updateImageUrl(entry.id, null);
      return;
    }
    final path = result.imagePath;
    if (path == null || path.isEmpty) return;
    controller.updateImageUrl(item.id, path);
    if (entry != null) vocab.updateImageUrl(entry.id, path);
  }

  @override
  Widget build(BuildContext context) {
    final mediaUrl = _mediaUrl(context);
    // VOCAB-MEDIA-003 (ADR-0013) — ảnh thứ hai (slot 2) cũng hiện ở mặt sau.
    final mediaUrl2 = _mediaUrl2(context);
    final linkedEntry =
        Provider.of<VocabularyProvider?>(context)?.findByWord(item.word);
    final resolvedClip = resolveMemoryAudioClip(item, entry: linkedEntry);
    final sourceDescriptor =
        resolveMemorySourceDescriptor(item, entry: linkedEntry);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.success.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.word,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              // LOTTIE-001 — minh họa (ẢNH hoặc LOTTIE) ở MẶT SAU: không lộ
              // đáp án trước khi lật. repeat=true vì user tự nhịp đọc lâu >1s.
              // VOCAB-MEDIA-003 — có 2 ảnh thì hiện cả hai cạnh nhau.
              if (mediaUrl != null && mediaUrl2 != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: VocabularyMediaWidget(
                        imageUrl: mediaUrl,
                        height: 110,
                        animate: true,
                        repeat: true,
                        onMaterialized: (path) =>
                            _applyMaterializedPath(context, path, slot: 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: VocabularyMediaWidget(
                        imageUrl: mediaUrl2,
                        height: 110,
                        animate: true,
                        repeat: true,
                        onMaterialized: (path) =>
                            _applyMaterializedPath(context, path, slot: 2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else if (mediaUrl != null || mediaUrl2 != null) ...[
                VocabularyMediaWidget(
                  imageUrl: mediaUrl ?? mediaUrl2,
                  height: 120,
                  animate: true,
                  repeat: true,
                  onMaterialized: (path) => _applyMaterializedPath(
                    context,
                    path,
                    slot: mediaUrl != null ? 1 : 2,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (item.meaning != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.meaning!,
                    style: const TextStyle(
                      fontSize: 18,
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (item.example != null) ...[
                const SizedBox(height: 16),
                Text(
                  context.uiText('"${item.example!}"'),
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[400],
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (item.context != null) ...[
                const SizedBox(height: 12),
                Text(
                  context.uiText('📖 ${item.context!}'),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
              if (resolvedClip != null || sourceDescriptor != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (resolvedClip != null)
                      OutlinedButton.icon(
                        key: const Key('memory-flashcard-play-clip'),
                        onPressed: () async {
                          final ok = await MemoryVocabAudio.instance
                              .playContextClip(resolvedClip);
                          if (!ok) {
                            await MemoryVocabAudio.instance.speakOnce(
                              item.word,
                              languageCode: linkedEntry?.language,
                            );
                          }
                        },
                        icon: const Icon(Icons.graphic_eq_rounded, size: 15),
                        label: Text(
                          resolvedClip.formattedRange != null
                              ? '${context.uiText('Nghe câu gốc')} (${resolvedClip.formattedRange})'
                              : context.uiText('Nghe câu gốc'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accentRemember,
                          side: BorderSide(
                            color:
                                AppColors.accentRemember.withValues(alpha: 0.35),
                          ),
                          minimumSize: const Size(44, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                      ),
                    if (sourceDescriptor != null)
                      OutlinedButton.icon(
                        key: const Key('memory-flashcard-open-source'),
                        onPressed: () => MemorySourceLauncher.open(
                          context,
                          descriptor: sourceDescriptor,
                          item: item,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: Text(
                          context.uiText(sourceDescriptor.actionLabel),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: BorderSide(color: AppColors.borderSubtle),
                          minimumSize: const Size(44, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (item.wordType != null)
                    _MetaBadge(
                      label: item.wordType!,
                      color: AppColors.jade,
                    ),
                  if (item.cefrLevel != null) ...[
                    const SizedBox(width: 8),
                    _MetaBadge(
                      label: item.cefrLevel!,
                      color: AppColors.warning,
                    ),
                  ],
                  const SizedBox(width: 8),
                  _MetaBadge(
                    label: context.uiText('${item.totalReviews}x ôn'),
                    color: Colors.grey,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // LOTTIE-001 — đổi/thêm/bỏ minh họa ngay trên thẻ (picker dùng
              // chung với WordList: ảnh mạng, ảnh máy, dán URL Lottie/ảnh).
              TextButton.icon(
                onPressed: () => _changeIllustration(context),
                icon: Icon(
                  mediaUrl == null
                      ? Icons.add_photo_alternate_outlined
                      : Icons.image_outlined,
                  size: 15,
                ),
                label: Text(
                  context.uiText(
                    mediaUrl == null ? 'Thêm minh họa' : 'Đổi minh họa',
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Colors.grey[400],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MetaBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════
//  GRADE BUTTONS - Ẩn retired/snoozed (dùng swipe)
// ══════════════════════════════════════════════════════
class _GradeButtons extends StatelessWidget {
  final ValueChanged<ReviewGrade> onGrade;
  const _GradeButtons({required this.onGrade});

  @override
  Widget build(BuildContext context) {
    // Chỉ hiển thị 4 grade chính, retired/snoozed dùng swipe
    final grades = [
      ReviewGrade.forgot,
      ReviewGrade.hard,
      ReviewGrade.good,
      ReviewGrade.easy,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: grades.map((grade) {
          final color = Color(grade.buttonColor);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ElevatedButton(
                onPressed: () => onGrade(grade),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      grade.emoji,
                      style: const TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // Rule #5 — nhãn Việt của ReviewGrade phải đi qua
                      // `uiText` thì mới được dịch (code cũ để shim `Text`
                      // dịch nguyên văn, ở đây dùng chung một đường).
                      context.uiText(grade.label),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════
//  FLIP HINT + HEADER - GIỮ NGUYÊN từ code gốc
// ══════════════════════════════════════════════════════
class _FlipHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        '🤔 Cố nhớ nghĩa rồi tap để lật',
        style: TextStyle(color: Colors.grey[600], fontSize: 13),
      ),
    );
  }
}

/// PSRC-197 — nhắc rằng đã chấm được ngay, không cần lật thẻ.
/// Đặt dưới hàng nút, chữ nhỏ để không giành chỗ của thẻ.
class _RateBeforeFlipHint extends StatelessWidget {
  const _RateBeforeFlipHint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 16, right: 16),
      child: Text(
        'Chấm được ngay khi chưa lật — hoặc tap thẻ để xem nghĩa',
        style: TextStyle(color: Colors.grey[600], fontSize: 11),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// THƯ-35 — nút «Quay lại bước học» ở giai đoạn kiểm tra.
/// Chỉ đổi UI (setState ở presenter); KHÔNG ghi SRS, không đụng lịch ôn.
class _BackToLearnHint extends StatelessWidget {
  final VoidCallback onBack;

  const _BackToLearnHint({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: TextButton.icon(
        key: const Key('memory-learn-back'),
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back_rounded, size: 16),
        label: Text(
          context.uiText('Quay lại bước học'),
          // AppColors.textMuted — không thêm Colors.grey[600] mới (design_lint).
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(44, 40),
        ),
      ),
    );
  }
}

class _PresenterHeader extends StatelessWidget {
  final int current;
  final int total;
  final MemoryStage stage;
  final VoidCallback onExit;

  const _PresenterHeader({
    required this.current,
    required this.total,
    required this.stage,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(
            color: stage.primaryColor.withValues(alpha: 0.2),
          ),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onExit,
            child: const Icon(Icons.close, color: Colors.grey, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              children: [
                Text(
                  context.uiText('$current / $total'),
                  style: TextStyle(
                    color: stage.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: current / total,
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation(stage.primaryColor),
                    minHeight: 4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Text(stage.emoji, style: const TextStyle(fontSize: 20)),
        ],
      ),
    );
  }
}
