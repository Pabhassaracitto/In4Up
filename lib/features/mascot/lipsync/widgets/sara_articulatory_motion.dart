import 'package:flutter/foundation.dart';

import '../../../../core/language/localized_material.dart';
import '../domain/articulatory_rig.dart';
import '../domain/sagittal_oral_geometry.dart';
import '../domain/sara_expressive_rig.dart';
import '../domain/viseme_event.dart';
import '../services/phoneme_viseme.dart';
import '../services/tts_lip_sync_coordinator.dart';

typedef SaraMotionBuilder = Widget Function(
  BuildContext context,
  ArticulatoryRig7 rig,
  SagittalOralGeometry geometry,
  SaraExpressivePose pose,
);

/// One vsync driver for both panels: same media time, same anatomy. Scrubbing
/// retargets from the displayed frame (never from the previous target pose).
/// No repeating ticker at rest; manual/stop transitions finish within 180 ms.
class SaraArticulatoryMotion extends StatefulWidget {
  const SaraArticulatoryMotion({
    super.key,
    required this.coordinator,
    required this.rig,
    required this.viseme,
    this.articulation,
    required this.live,
    this.preview = false,
    this.previewPhonemes = const [],
    this.previewSpeed = 1.0,
    this.onPreviewPhonemeChanged,
    required this.builder,
  });

  final TtsLipSyncCoordinator coordinator;
  final ArticulatoryRig7 rig;
  final VisemeId viseme;
  final ArticulatoryMeta? articulation;
  final bool live;
  final bool preview;
  final List<PhonemeViseme> previewPhonemes;
  final double previewSpeed;
  final ValueChanged<int>? onPreviewPhonemeChanged;
  final SaraMotionBuilder builder;

  @override
  State<SaraArticulatoryMotion> createState() => _SaraArticulatoryMotionState();
}

class _SaraArticulatoryMotionState extends State<SaraArticulatoryMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _driver;
  late ArticulatoryRig7 _rig;
  late SagittalOralGeometry _geometry;
  late ArticulatoryRig7 _fromRig;
  late SagittalOralGeometry _fromGeometry;
  SaraExpressivePose _pose = SaraExpressivePose.rest;
  VisemeTimeline? _previewTimeline;
  int? _lastPreviewIndex;
  int _lastMs = 0;
  int _transitionStart = 0;
  bool _reducedMotion = false;
  late bool _paused;

  SagittalOralGeometry get _targetGeometry =>
      SagittalOralGeometry.sample(widget.rig,
          viseme: widget.viseme, meta: widget.articulation);

  @override
  void initState() {
    super.initState();
    _rig = _fromRig = widget.rig;
    _geometry = _fromGeometry = _targetGeometry;
    _driver = AnimationController.unbounded(vsync: this)..addListener(_tick);
    _paused = widget.coordinator.isPaused;
    _configurePreview();
    if (widget.live || widget.preview) _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  void _configurePreview() {
    _lastPreviewIndex = null;
    if (!widget.preview || widget.previewPhonemes.isEmpty) {
      _previewTimeline = null;
      return;
    }
    final step = (160 / widget.previewSpeed.clamp(0.25, 2.0)).round();
    _previewTimeline = VisemeTimeline(
      locale: 'und',
      audioId: 'sara-offline-inspection',
      provenance: LipSyncProvenance.clauseIllustrative,
      durationMs: widget.previewPhonemes.length * step * 3,
      events: [
        for (var repeat = 0; repeat < 3; repeat++)
          for (var i = 0; i < widget.previewPhonemes.length; i++)
            VisemeEvent(
                startMs: (repeat * widget.previewPhonemes.length + i) * step,
                endMs: (repeat * widget.previewPhonemes.length + i + 1) * step,
                viseme: widget.previewPhonemes[i].viseme,
                meta: widget.previewPhonemes[i].meta),
      ],
    );
  }

  @override
  void didUpdateWidget(covariant SaraArticulatoryMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.preview != oldWidget.preview ||
        widget.previewSpeed != oldWidget.previewSpeed ||
        !listEquals(widget.previewPhonemes, oldWidget.previewPhonemes)) {
      _configurePreview();
    }
    final pauseChanged = _paused != widget.coordinator.isPaused;
    _paused = widget.coordinator.isPaused;
    if (pauseChanged ||
        widget.live != oldWidget.live ||
        widget.preview != oldWidget.preview ||
        (!widget.live &&
            !widget.preview &&
            (widget.rig != oldWidget.rig ||
                widget.viseme != oldWidget.viseme ||
                widget.articulation != oldWidget.articulation))) {
      _fromRig = _rig;
      _fromGeometry = _geometry;
      _transitionStart = _lastMs;
      _start();
    }
  }

  void _start() {
    if (!_driver.isAnimating) {
      _lastMs = 0;
      _transitionStart = 0;
      // An unbounded simulation supplies elapsed vsync without wrapping/reset
      // every second. It is explicitly stopped after a bounded static tween.
      _driver.repeat(min: 0, max: 1, period: const Duration(days: 1));
    }
  }

  void _tick() {
    final ms = _driver.lastElapsedDuration?.inMilliseconds ?? 0;
    final dt = ((ms - _lastMs) / 1000.0).clamp(0.0, 0.05);
    _lastMs = ms;
    final tl = _previewTimeline;
    if (widget.live && _paused) {
      // Pause freezes the displayed frame, not a newly sampled phoneme pose.
      _driver.stop();
      _pose = SaraExpressivePose.rest;
      setState(() {});
      return;
    }
    if (widget.live) {
      _rig = smoothArticulatoryRigDt(_rig, widget.coordinator.targetRig, dt);
      final u = ((ms - _transitionStart) / 100).clamp(0.0, 1.0);
      _geometry = _fromGeometry.lerpTo(
          widget.coordinator.targetGeometry, u * u * (3 - 2 * u));
    } else if (widget.preview && tl != null) {
      final cycle = tl.durationMs ~/ 3;
      final q = cycle + ms % cycle;
      final index = tl.eventIndexAt(q) % widget.previewPhonemes.length;
      if (index != _lastPreviewIndex) {
        _lastPreviewIndex = index;
        widget.onPreviewPhonemeChanged?.call(index);
      }
      _rig = coarticulateTimelineRig(timeline: tl, queryMs: q);
      _geometry = SagittalOralGeometry.atTimeline(tl, q);
    } else {
      final t = _reducedMotion
          ? 1.0
          : ((ms - _transitionStart) / 180).clamp(0.0, 1.0);
      final eased = t * t * (3 - 2 * t);
      _rig = t >= 1.0 ? widget.rig : _fromRig.lerpTo(widget.rig, eased);
      _geometry = _fromGeometry.lerpTo(
          widget.live ? widget.coordinator.targetGeometry : _targetGeometry,
          eased);
      if (t >= 1.0) _driver.stop();
    }
    _pose = (widget.live || widget.preview) &&
            !_reducedMotion &&
            !widget.coordinator.isPaused
        ? SaraExpressivePose.sample(
            mood: SaraCompanionMood.speaking, rig: _rig, elapsedMs: ms)
        : SaraExpressivePose.rest;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _rig, _geometry, _pose);

  @override
  void dispose() {
    _driver.dispose();
    super.dispose();
  }
}
