// lib/widgets/lyrics_effects/lyrics_effect_overlay.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — lớp phủ hiệu ứng cho MỘT dòng lời.
//
// Hợp đồng (đọc kỹ trước khi sửa):
//   1. Chữ thật KHÔNG bị thay thế. Widget con vẫn là `Text`/`RichText` bình
//      thường: giữ nguyên văn, shaping, ngắt dòng, semantics (TalkBack/
//      VoiceOver), chọn từ và cỡ chữ hệ thống. Lớp hạt chỉ vẽ THÊM, nằm trong
//      `IgnorePointer` + `ExcludeSemantics`.
//   2. Lấy mẫu hình chữ MỘT LẦN cho mỗi (nội dung × kích thước × chế độ), ở
//      post-frame — không bao giờ trong `paint()` và không mỗi frame.
//   3. Nguồn thời gian là VỊ TRÍ PHÁT THẬT ([positionOf]). Không có đồng hồ tự
//      đếm, không timestamp giả: pause ⇒ đứng yên, seek ⇒ nhảy đúng, đổi tốc
//      độ/bài ⇒ đổi theo.
//   4. Tự tắt (trả về đúng widget con) khi: chế độ Thường, giảm chuyển động,
//      TickerMode tắt (panel ẩn/route khác), app ở nền, cửa sổ thời gian không
//      hợp lệ/quá ngắn, lấy mẫu thất bại (font/script lạ, dòng quá dài, lỗi bộ
//      nhớ). Tắt = chữ thường đầy đủ, KHÔNG cắt chữ, KHÔNG đoán.
//   5. Tạm dừng/huỷ ticker khi không cần và trong `dispose()` — không rò rỉ.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_colors.dart';
import '../../models/lyrics_effect_mode.dart';
import '../../services/lyrics_effect_timing.dart';
import 'lyrics_effect_painter.dart';
import 'lyrics_effect_particle_field.dart';
import 'paragraph_point_sampler.dart';

class LyricsEffectOverlay extends StatefulWidget {
  const LyricsEffectOverlay({
    super.key,
    required this.mode,
    required this.window,
    required this.positionOf,
    required this.child,
    this.budget = LyricsEffectBudget.standard,
    this.color,
    this.enabled = true,
    this.onSampled,
  });

  final LyricsEffectMode mode;

  /// Cửa sổ thời gian của dòng; `null`/không hợp lệ ⇒ chữ thường.
  final LyricsEffectWindow? window;

  /// Vị trí phát thật (ms). Đây là nguồn thời gian DUY NHẤT của hiệu ứng.
  final Duration Function()? positionOf;

  /// Chữ thật (Text/RichText). Không bị thay thế, chỉ được vẽ thêm hạt.
  final Widget child;

  final LyricsEffectBudget budget;
  final Color? color;
  final bool enabled;

  /// Gọi mỗi lần lấy mẫu THÀNH CÔNG (số điểm). Máy kiểm dùng để chứng minh
  /// không lấy mẫu mỗi frame.
  final void Function(int points)? onSampled;

  @override
  State<LyricsEffectOverlay> createState() => _LyricsEffectOverlayState();
}

class _LyricsEffectOverlayState extends State<LyricsEffectOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _childKey = GlobalKey(debugLabel: 'lyrics-effect-child');
  final LyricsEffectFrameNotifier _frames = LyricsEffectFrameNotifier();
  final ParagraphPointSampler _sampler = ParagraphPointSampler();

  Ticker? _ticker;
  LyricsEffectParticleField? _field;
  String? _sampleKey;
  Size _lastConstraints = Size.zero;
  bool _samplingScheduled = false;
  bool _samplingFailed = false;
  // Có lý do KIỂM TRA lại khoá lấy mẫu (chữ đổi/khung đổi) — kiểm tra rẻ
  // (băm nội dung + kích thước), chỉ dựng lại bầy hạt khi khoá thật sự khác.
  bool _needsSampleCheck = false;
  bool _resumed = true;
  bool _tickerModeOn = true;
  bool _reduceMotion = false;

  Duration? _lastPosition;
  Duration _anchor = Duration.zero;
  bool _advancing = false;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerModeOn = TickerMode.of(context);
    // `maybeOf` để dùng được cả khi chưa có MediaQuery (test thuần widget).
    final media = MediaQuery.maybeOf(context);
    _reduceMotion =
        (media?.disableAnimations ?? false) || (media?.accessibleNavigation ?? false);
    _syncTicker();
    _scheduleSample();
  }

  @override
  void didUpdateWidget(covariant LyricsEffectOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.budget != widget.budget ||
        oldWidget.window != widget.window) {
      _resetField();
    }
    if (oldWidget.child != widget.child) {
      // Chữ có thể đổi (kể cả chỉ đổi MÀU từng từ của karaoke — lúc đó nội
      // dung không đổi và ta giữ nguyên bầy hạt). Chỉ đánh dấu cần KIỂM TRA.
      _needsSampleCheck = true;
      _samplingFailed = false;
    }
    _syncTicker();
    _scheduleSample();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.dispose();
    _ticker = null;
    _resetField();
    _sampler.clear();
    _frames.dispose();
    super.dispose();
  }

  // ── Điều kiện chạy ────────────────────────────────────────────────────────

  bool get _effectPossible {
    if (!mounted) return false;
    if (!widget.enabled) return false;
    if (!widget.mode.isAnimated) return false;
    if (widget.positionOf == null) return false;
    final window = widget.window;
    if (window == null || !window.isValid) return false;
    if (window.duration.inMilliseconds < widget.budget.minWindowMs) return false;
    if (_samplingFailed) return false;
    if (!_resumed || !_tickerModeOn || _reduceMotion) return false;
    return true;
  }

  void _resetField() {
    final field = _field;
    _field = null;
    field?.dispose();
    _frames.clear();
  }

  void _syncTicker() {
    if (!_effectPossible) {
      _stopTicker();
      return;
    }
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _lastPosition = null;
      _advancing = false;
      _anchor = Duration.zero;
      _ticker!.start();
    }
  }

  void _stopTicker() {
    if (_ticker != null && _ticker!.isActive) _ticker!.stop();
    _frames.clear();
  }

  /// Vị trí phát "đã nội suy": nguồn phát chỉ báo vị trí vài lần mỗi giây;
  /// giữa hai lần báo, nếu vị trí đang TIẾN thì cộng thêm thời gian trôi đã
  /// trôi (trần 400 ms) cho bầy hạt mượt. Nguồn phát đứng yên (pause) ⇒ không
  /// cộng gì, khung hình đứng yên.
  Duration _effectivePosition(Duration elapsed) {
    final positionOf = widget.positionOf;
    if (positionOf == null) return Duration.zero;
    final position = positionOf();
    final last = _lastPosition;
    if (last == null) {
      _lastPosition = position;
      _anchor = elapsed;
      return position;
    }
    if (position != last) {
      _advancing = position > last;
      _lastPosition = position;
      _anchor = elapsed;
      return position;
    }
    if (!_advancing) return position;
    final drift = elapsed - _anchor;
    const maxLead = Duration(milliseconds: 400);
    return position + (drift > maxLead ? maxLead : drift);
  }

  void _onTick(Duration elapsed) {
    if (!_effectPossible) {
      _stopTicker();
      return;
    }
    final frame = LyricsEffectFrame.at(
      position: _effectivePosition(elapsed),
      window: widget.window,
      budget: widget.budget,
    );
    _frames.update(frame);
  }

  // ── Lấy mẫu hình chữ ──────────────────────────────────────────────────────

  void _scheduleSample() {
    if (_samplingScheduled || !_effectPossible) return;
    if (!_needsSampleCheck && _field != null) return;
    _samplingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _samplingScheduled = false;
      if (!mounted || !_effectPossible) return;
      _sampleNow();
    });
  }

  void _sampleNow() {
    final renderObject = _childKey.currentContext?.findRenderObject();
    if (renderObject is! RenderParagraph) {
      // Dòng đang bị icon/khối khác thay thế (ẩn/mờ) ⇒ không có hình chữ.
      _samplingFailed = true;
      _syncTicker();
      return;
    }
    if (!renderObject.hasSize || renderObject.size.isEmpty) {
      // Chưa layout xong: thử lại ở khung hình sau, không báo lỗi.
      _scheduleSample();
      return;
    }

    final key = '${ParagraphPointSampler.keyFor(
      renderObject,
      step: widget.budget.sampleStep,
      maxPoints: widget.budget.maxParticles,
      maxCharacters: widget.budget.maxSampledCharacters,
    )}|${widget.mode.name}';
    if (key == _sampleKey && _field != null) {
      _needsSampleCheck = false;
      return;
    }

    final points = _sampler.sample(
      renderObject,
      step: widget.budget.sampleStep,
      maxPoints: widget.budget.maxParticles,
      maxCharacters: widget.budget.maxSampledCharacters,
    );
    if (points == null || points.isEmpty) {
      _samplingFailed = true;
      _syncTicker();
      return;
    }

    final field = LyricsEffectParticleField.fromTargets(
      targets: points,
      size: renderObject.size,
      mode: widget.mode,
      maxParticles: widget.budget.maxParticles,
    );
    if (field == null) {
      _samplingFailed = true;
      _syncTicker();
      return;
    }

    _resetField();
    _field = field;
    _sampleKey = key;
    _needsSampleCheck = false;
    widget.onSampled?.call(field.count);
    if (!mounted) return;
    setState(() {});
    _syncTicker();
  }

  @override
  Widget build(BuildContext context) {
    if (!_effectPossible) {
      // Chữ thường đầy đủ — không Stack, không painter, không ticker.
      // (Ticker đã được dừng ở didChangeDependencies / didUpdateWidget /
      // lifecycle / khi lấy mẫu thất bại; không dừng trong build.)
      return widget.child;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.biggest != _lastConstraints) {
          // Panel đổi bề rộng/cỡ panel ⇒ hình chữ đã khác: lấy mẫu lại.
          _lastConstraints = constraints.biggest;
          _sampleKey = null;
          _needsSampleCheck = true;
          _scheduleSample();
        } else if (_field == null) {
          _scheduleSample();
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            KeyedSubtree(
              key: _childKey,
              child: AnimatedBuilder(
                animation: _frames,
                child: widget.child,
                builder: (context, inner) {
                  final opacity = _frames.frame?.textOpacity ?? 1;
                  if (inner == null) return const SizedBox.shrink();
                  if (opacity >= .999) return inner;
                  // Sàn đọc: chữ không bao giờ mờ dưới 0.55 — hạt chỉ là
                  // trang trí, không phải cách duy nhất để hiểu lời.
                  return Opacity(opacity: opacity, child: inner);
                },
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: LyricsEffectPainter(
                        field: _field,
                        frames: _frames,
                        mode: widget.mode,
                        color: widget.color ?? AppColors.gold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
