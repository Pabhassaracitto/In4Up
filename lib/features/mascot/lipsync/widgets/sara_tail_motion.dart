import 'dart:async';
import 'dart:math' as math;

import '../../../../core/language/localized_material.dart';
import '../../mascot_bubble_visibility.dart';
import '../services/mascot_lip_sync_settings.dart';

/// Short, infrequent rear-fin motion. No repeating ticker and no changes to
/// the face, jaw, media clock or hit targets. The body is painted in front.
class SaraTailMotion extends StatefulWidget {
  const SaraTailMotion({
    super.key,
    required this.assetPath,
    this.enabled = true,
  });

  final String assetPath;
  final bool enabled;

  static const pulseDuration = Duration(milliseconds: 1100);
  // Root measured on the same padded UV canvas as the body texture.
  static const pivot = Alignment(0.5406, 0.536);

  static Duration delayForCycle(int cycle) =>
      Duration(seconds: 14 + (cycle * 7) % 9);

  static double angleAt(double progress) {
    if (progress <= 0 || progress >= 1) return 0;
    return .06 *
        math.sin(progress * math.pi * 4) *
        math.pow(math.sin(progress * math.pi), 2);
  }

  @override
  State<SaraTailMotion> createState() => SaraTailMotionState();
}

class SaraTailMotionState extends State<SaraTailMotion>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulse;
  Timer? _timer;
  int _cycle = 0;
  bool _dependenciesReady = false;
  bool _resumed = true;

  bool get debugHasPendingTimer => _timer?.isActive ?? false;
  bool get debugIsAnimating => _pulse.isAnimating;

  @override
  void initState() {
    super.initState();
    _resumed =
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) ==
            AppLifecycleState.resumed;
    _pulse =
        AnimationController(vsync: this, duration: SaraTailMotion.pulseDuration)
          ..addStatusListener(_onStatus);
    WidgetsBinding.instance.addObserver(this);
    MascotLipSyncSettings.instance.addListener(_sync);
    MascotBubbleVisibility.instance.addListener(_sync);
  }

  bool get _eligible =>
      _dependenciesReady &&
      mounted &&
      widget.enabled &&
      _resumed &&
      TickerMode.of(context) &&
      !MediaQuery.disableAnimationsOf(context) &&
      !MediaQuery.accessibleNavigationOf(context) &&
      !MascotLipSyncSettings.instance.isFocusMode &&
      MascotBubbleVisibility.instance.visible;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dependenciesReady = true;
    _sync();
  }

  @override
  void didUpdateWidget(covariant SaraTailMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) {
      _stop();
      _cycle = 0;
    }
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _sync();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _cycle++;
      _sync();
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _pulse.stop();
    _pulse.value = 0;
  }

  void _sync() {
    if (!_eligible) {
      _stop();
    } else if (!_pulse.isAnimating && _timer == null) {
      _timer = Timer(SaraTailMotion.delayForCycle(_cycle), () {
        _timer = null;
        if (_eligible) _pulse.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    MascotLipSyncSettings.instance.removeListener(_sync);
    MascotBubbleVisibility.instance.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _pulse,
          child: Image.asset(widget.assetPath,
              fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          builder: (context, child) => Transform.rotate(
            key: const Key('sara-tail-transform'),
            angle: SaraTailMotion.angleAt(_pulse.value),
            alignment: SaraTailMotion.pivot,
            child: child,
          ),
        ),
      ),
    );
  }
}
