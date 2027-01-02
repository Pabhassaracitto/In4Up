import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/services/lyrics_effect_timing.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import 'karaoke_lyrics_line.dart';
import '../core/theme/app_colors.dart';
/// Virtualized lyrics shared by Listen and Understand. Scroll by item index
/// and measured visibility, not a guessed fixed height: lines can wrap, have
/// translations, and change height with text scale or panel resizing.
class KaraokeTranscriptView extends StatefulWidget {
  const KaraokeTranscriptView({
    super.key,
    required this.lines,
    required this.currentLineIndex,
    required this.currentWordIndex,
    required this.wordsForLine,
    required this.style,
    required this.autoFollow,
    required this.onLineTap,
    this.onLineLongPress,
    this.translationForLine,
    this.compact = false,
    this.positionOf,
    this.playingOf,
    this.playbackSignal,
    this.effectBudget,
  });

  final List<LrcLine> lines;
  final int currentLineIndex;
  final int currentWordIndex;
  final List<LrcWord> Function(int index) wordsForLine;
  final KaraokeStyle style;
  final bool autoFollow;
  final ValueChanged<LrcLine> onLineTap;
  final ValueChanged<LrcLine>? onLineLongPress;
  final String? Function(LrcLine line)? translationForLine;
  final bool compact;

  /// Vị trí phát thật; `null` ⇒ hiệu ứng không bật (chữ thường).
  ///
  /// Chế độ hiệu ứng KHÔNG phải tham số riêng: đọc từ `style.lyricsEffect`
  /// (một nguồn sự thật — xem `KaraokeLyricsLine.effectWindow`).
  final Duration Function()? positionOf;

  /// Đang phát thật hay không (tín hiệu từ player); `null` ⇒ chữ thường.
  final bool Function()? playingOf;

  /// Báo khi trạng thái phát đổi để ticker dừng/chạy lại đáng tin cậy.
  final Listenable? playbackSignal;

  /// Ngân sách hạt; `null` ⇒ tự chọn mức nhẹ cho panel compact.
  final LyricsEffectBudget? effectBudget;

  @override
  State<KaraokeTranscriptView> createState() => _KaraokeTranscriptViewState();
}

class _KaraokeTranscriptViewState extends State<KaraokeTranscriptView> {
  final ItemScrollController _items = ItemScrollController();
  final ItemPositionsListener _positions = ItemPositionsListener.create();
  Timer? _resumeTimer;
  bool _userScrolling = false;
  bool _followScheduled = false;
  int _followGeneration = 0;
  Size? _lastViewport;

  // Design 3 — hiện tạm từng lớp (soi đáp án rồi mờ/ẩn lại). Một mức cho
  // mỗi trục; tự reset khi chuyển dòng hoặc đổi mức trong tuỳ chỉnh.
  bool _sourcePeek = false;
  bool _translationPeek = false;

  bool get _singleLine =>
      widget.style.displayMode == KaraokeDisplayMode.currentLineOnly;

  bool get _hasCurrent => widget.currentLineIndex >= 0 &&
      widget.currentLineIndex < widget.lines.length;

  /// Ngân sách hạt: panel lời nhỏ (compact) mặc định mức NHẸ — ít hạt hơn cho
  /// vùng chữ thấp ~140 dp; tab Hiểu/khung lớn dùng mức chuẩn.
  LyricsEffectBudget get _effectBudget =>
      widget.effectBudget ?? LyricsEffectBudget.forCompact(widget.compact);

  /// Cửa sổ thời gian của một dòng: [mốc dòng, mốc dòng kế). Dòng cuối dùng
  /// độ dài dự phòng; mốc trùng/ngược ⇒ `null` ⇒ dòng đó hiện chữ thường.
  LyricsEffectWindow? _effectWindowFor(int index) {
    if (index < 0 || index >= widget.lines.length) return null;
    final line = widget.lines[index];
    final nextStart = index + 1 < widget.lines.length
        ? widget.lines[index + 1].timestamp
        : null;
    return LyricsEffectWindow.fromLine(
      start: line.timestamp,
      nextStart: nextStart,
    );
  }

  @override
  void initState() {
    super.initState();
    _scheduleFollow();
  }

  @override
  void didUpdateWidget(covariant KaraokeTranscriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLineIndex != widget.currentLineIndex ||
        oldWidget.lines != widget.lines) {
      // Chuyển dòng (hoặc đổi lời) — hết hiện tạm: lớp mờ/ẩn trở lại.
      // Đúng vòng đời `_translationRevealed` của tab YouTube/Đọc.
      _sourcePeek = false;
      _translationPeek = false;
    } else if (oldWidget.style.sourceVisibility !=
            widget.style.sourceVisibility ||
        oldWidget.style.translationVisibility !=
            widget.style.translationVisibility) {
      // Đổi mức mờ/ẩn trong tuỳ chỉnh — bỏ hiện tạm (resetReveal).
      _sourcePeek = false;
      _translationPeek = false;
    }
    if (oldWidget.currentLineIndex != widget.currentLineIndex ||
        oldWidget.lines != widget.lines ||
        oldWidget.style != widget.style ||
        oldWidget.autoFollow != widget.autoFollow) {
      _scheduleFollow();
    }
  }

  void _handleLineTap(int index, LrcLine line) {
    // Design 3: bấm dòng ĐANG phát = hiện/ẩn tạm lớp Gốc (chỉ khi lớp
    // không đang rõ); bấm dòng khác = seek như cũ — nhảy tới dòng thì
    // didUpdateWidget tự tắt peek của dòng cũ. Lớp Dịch có vùng bấm riêng
    // trong KaraokeLyricsLine nên không đụng cử chỉ này.
    if (index == widget.currentLineIndex &&
        widget.style.sourceVisibility != SubtitleVisibility.clear) {
      setState(() => _sourcePeek = !_sourcePeek);
    }
    widget.onLineTap(line);
  }

  @override
  void dispose() {
    _followGeneration++;
    _resumeTimer?.cancel();
    super.dispose();
  }

  void _scheduleFollow() {
    if (_followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followScheduled = false;
      if (mounted) _followCurrent();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _followCurrent() {
    if (!widget.autoFollow || _userScrolling || _singleLine ||
        !_hasCurrent || !_items.isAttached ||
        _lastViewport == null || _lastViewport!.height <= 0) {
      return;
    }

    final index = widget.currentLineIndex;
    ItemPosition? current;
    for (final position in _positions.itemPositions.value) {
      if (position.index == index) {
        current = position;
        break;
      }
    }
    if (current == null) {
      // Large seeks should not depend on any approximation of preceding
      // heights. Jump directly to the indexed item, then check its true size.
      _followGeneration++;
      _items.jumpTo(index: index, alignment: .08);
      _scheduleFollow();
      return;
    }

    final leading = current.itemLeadingEdge;
    final trailing = current.itemTrailingEdge;
    final extent = trailing - leading;
    const epsilon = .02;
    final fullyVisible = leading >= -epsilon && trailing <= 1 + epsilon;
    // An exceptionally tall line cannot fit all at once. Keep its beginning
    // visible and allow the user to scroll through it rather than oscillating.
    final tallLineAtTop = extent >= 1 && leading >= -epsilon && leading <= .08;
    if (fullyVisible || tallLineAtTop) return;

    final alignment = extent >= 1 ? 0.0 : ((1 - extent) / 2).clamp(.02, .35);
    final generation = ++_followGeneration;
    _items.scrollTo(
      index: index,
      alignment: alignment,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    ).then((_) {
      if (mounted && generation == _followGeneration) _scheduleFollow();
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    // Only a real drag proves user intent. UserScrollNotification is also
    // emitted for ItemScrollController's own alignment animations (and during
    // initial indexed layout); treating it as manual input disabled follow
    // after every automatic move and sometimes on the very first frame.
    final userStarted = notification is ScrollStartNotification &&
            notification.dragDetails != null ||
        notification is ScrollUpdateNotification &&
            notification.dragDetails != null;
    if (userStarted) {
      _resumeTimer?.cancel();
      _followGeneration++;
      _userScrolling = true;
    } else if (notification is ScrollEndNotification && _userScrolling) {
      // Do not fight a finger, mouse wheel, keyboard scroll, or fling. Once the
      // interaction settles, restore follow even if playback is paused.
      _resumeTimer?.cancel();
      _resumeTimer = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted) return;
        _userScrolling = false;
        _scheduleFollow();
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      if (_lastViewport != size) {
        _lastViewport = size;
        _scheduleFollow();
      }
      if (_singleLine && !_hasCurrent) {
        return Center(
          child: Text(
            context.uiText('Chưa đến dòng đầu tiên'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54),
          ),
        );
      }

      final count = _singleLine ? 1 : widget.lines.length;
      final initialIndex = !_singleLine && _hasCurrent ? widget.currentLineIndex : 0;
      return NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: ScrollablePositionedList.builder(
          key: ValueKey(widget.style.displayMode),
          itemScrollController: _items,
          itemPositionsListener: _positions,
          initialScrollIndex: initialIndex,
          initialAlignment: .08,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: count,
          itemBuilder: (context, displayIndex) {
            final index = _singleLine ? widget.currentLineIndex : displayIndex;
            final line = widget.lines[index];
            final active = index == widget.currentLineIndex;
            return Semantics(
              key: ValueKey('karaoke-line-$index'),
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _handleLineTap(index, line),
                onLongPress: widget.onLineLongPress == null
                    ? null
                    : () => widget.onLineLongPress!(line),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: widget.compact
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
                      : EdgeInsets.zero,
                  padding: EdgeInsets.symmetric(
                    vertical: widget.compact && size.height < 80 ? 2 : 10,
                    horizontal: widget.compact ? 12 : 16,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.jade.withValues(alpha: .15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(widget.compact ? 10 : 8),
                    border: widget.compact && active
                        ? Border.all(
                            color: AppColors.jade.withValues(alpha: .25),
                          )
                        : null,
                  ),
                  child: KaraokeLyricsLine(
                    line: line,
                    isActive: active,
                    words: active ? widget.wordsForLine(index) : const [],
                    activeWordIndex: active ? widget.currentWordIndex : -1,
                    style: widget.style,
                    translation: widget.translationForLine?.call(line),
                    sourceRevealed: active && _sourcePeek,
                    translationRevealed: active && _translationPeek,
                    onTranslationTap: () =>
                        setState(() => _translationPeek = !_translationPeek),
                    effectWindow: _effectWindowFor(index),
                    positionOf: widget.positionOf,
                    playingOf: widget.playingOf,
                    playbackSignal: widget.playbackSignal,
                    effectBudget: _effectBudget,
                  ),
                ),
              ),
            );
          },
        ),
      );
    });
  }
}
