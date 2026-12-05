import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/glass_scaffold_surface.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/app_typography.dart';
import 'package:provider/provider.dart';

import '../../../providers/player_provider.dart';
import 'playback_queue_sheet.dart';
import '../../../core/theme/tab_palette.dart';
// =============================================================================
// CONSTANTS & THEME DEFINITIONS
// =============================================================================

/// Theme colors for each mode
class MiniPlayerTheme {
  final Color primaryColor;
  final Color secondaryColor;
  final Color accentColor;
  final IconData modeIcon;
  final String modeName;
  final String modeSubtitle;
  final List<Color> gradientColors;

  const MiniPlayerTheme({
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.modeIcon,
    required this.modeName,
    required this.modeSubtitle,
    required this.gradientColors,
  });

  static const buddhism = MiniPlayerTheme(
    primaryColor: AppColors.warning,
    secondaryColor: Color(0xFFFF8F00),
    accentColor: Color(0xFFFFE082),
    modeIcon: Icons.self_improvement,
    modeName: 'Phật Pháp',
    modeSubtitle: 'Lắng nghe · Suy ngẫm · Thấm nhuần',
    gradientColors: [AppColors.warning, Color(0xFFFF8F00), Color(0xFFE65100)],
  );

  static final english = MiniPlayerTheme(
    primaryColor: TabPalette.listen.color,
    secondaryColor: Color(0xFF1976D2),
    accentColor: Color(0xFF90CAF9),
    modeIcon: Icons.school,
    modeName: 'Tiếng Anh',
    modeSubtitle: 'Nghe · Nói · Ghi nhớ',
    gradientColors: [TabPalette.listen.color, Color(0xFF1976D2), Color(0xFF0D47A1)],
  );

  static final music = MiniPlayerTheme(
    primaryColor: TabPalette.listen.color,
    secondaryColor: Color(0xFF5B52CC),
    accentColor: Color(0xFFB39DDB),
    modeIcon: Icons.music_note,
    modeName: 'Âm Nhạc',
    modeSubtitle: 'Thưởng thức âm thanh',
    gradientColors: [TabPalette.listen.color, Color(0xFF5B52CC), Color(0xFF311B92)],
  );

  static MiniPlayerTheme forMode(VipMode mode) {
    switch (mode) {
      case VipMode.buddhism:
        return buddhism;
      case VipMode.english:
        return english;
      case VipMode.music:
        return music;
    }
  }
}

/// Standard dimensions
abstract class MiniPlayerDimensions {
  // ★ THÊM: 3 heights
  static const double microHeight = 52.0;
  static const double mediumHeight = 88.0;
  static const double fullHeight = 340.0;

  // Giữ lại cho backward compat
  static const double collapsedHeight = microHeight;
  static const double expandedHeight = fullHeight;

  static const double borderRadius = 20.0;
  static const double albumArtSize = 44.0;
  static const double iconSizeSmall = 18.0;
  static const double iconSizeMedium = 24.0;
  static const double iconSizeLarge = 32.0;
  static const double spacing = 12.0;
  static const double paddingHorizontal = 16.0;
  static const double paddingVertical = 10.0;
}

/// Standard animation durations
abstract class MiniPlayerAnimations {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 500);
  static const Curve defaultCurve = Curves.easeInOutCubic;
}

/// ★ THÊM: Enum 3 trạng thái
enum MiniPlayerState { micro, medium, full }

// =============================================================================
// MAIN WIDGET
// =============================================================================

class MiniPlayer extends StatefulWidget {
  final VoidCallback? onTap;
  final ValueChanged<bool>? onExpandChanged;
  final bool initiallyExpanded;
  final bool showShadow;
  final EdgeInsets margin;

  const MiniPlayer({
    super.key,
    this.onTap,
    this.onExpandChanged,
    this.initiallyExpanded = false,
    this.showShadow = true,
    this.margin = const EdgeInsets.all(12),
  });

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // ★ THAY: 1 controller cho toàn bộ animation
  late final AnimationController _animController;
  late final AnimationController _pulseController;
  late final AnimationController _rotateController;

  late final Animation<double> _fadeAnimation;

  // ★ THAY: State thay vì bool
  MiniPlayerState _playerState = MiniPlayerState.micro;

  // Trạng thái hiển thị để tắt Blur khi ẩn ứng dụng (Tránh lỗi EGL Windows)
  bool _isAppVisible = true;

  Timer? _sleepDisplayTimer;
  Duration? _displayedSleepRemaining;

  // Heights tương ứng với từng state
  static const _heights = {
    MiniPlayerState.micro: MiniPlayerDimensions.microHeight,
    MiniPlayerState.medium: MiniPlayerDimensions.mediumHeight,
    MiniPlayerState.full: MiniPlayerDimensions.fullHeight,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _animController = AnimationController(
      duration: MiniPlayerAnimations.normal,
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.3, 1.0, curve: Curves.easeIn),
      ),
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _rotateController = AnimationController(
      duration: const Duration(seconds: 10),
      vsync: this,
    );

    if (widget.initiallyExpanded) {
      _playerState = MiniPlayerState.full;
      _animController.value = 1.0;
    }

    _sleepDisplayTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateSleepDisplay(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final isVisible = state == AppLifecycleState.resumed;
    if (_isAppVisible != isVisible) {
      setState(() {
        _isAppVisible = isVisible;
      });
      // ★ CHIẾN LƯỢC: Dừng ngay lập tức các Ticker animation để giải phóng GPU Buffer
      final player = Provider.of<PlayerProvider>(context, listen: false);
      _handlePlayStateChange(player.isPlaying);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    _pulseController.dispose();
    _rotateController.dispose();
    _sleepDisplayTimer?.cancel();
    super.dispose();
  }

  void _updateSleepDisplay() {
    if (!mounted || !context.mounted) return;

    final player = Provider.of<PlayerProvider>(context, listen: false);
    if (player.sleepRemaining != _displayedSleepRemaining) {
      setState(() {
        _displayedSleepRemaining = player.sleepRemaining;
      });
    }
  }

  // ★ THAY: Toggle theo vòng micro → medium → full → micro
  void _cycleState() {
    HapticFeedback.selectionClick();
    setState(() {
      switch (_playerState) {
        case MiniPlayerState.micro:
          _playerState = MiniPlayerState.medium;
          _animController.animateTo(
            0.35,
            duration: MiniPlayerAnimations.normal,
            curve: MiniPlayerAnimations.defaultCurve,
          );
          break;
        case MiniPlayerState.medium:
          _playerState = MiniPlayerState.full;
          _animController.animateTo(
            1.0,
            duration: MiniPlayerAnimations.normal,
            curve: MiniPlayerAnimations.defaultCurve,
          );
          break;
        case MiniPlayerState.full:
          _playerState = MiniPlayerState.micro;
          _animController.animateTo(
            0.0,
            duration: MiniPlayerAnimations.normal,
            curve: MiniPlayerAnimations.defaultCurve,
          );
          break;
      }
    });
    widget.onExpandChanged?.call(_playerState == MiniPlayerState.full);
  }

  void _handlePlayStateChange(bool isPlaying) {
    // Chỉ chạy animation khi đang phát nhạc VÀ ứng dụng đang hiển thị
    if (isPlaying && _isAppVisible) {
      _pulseController.repeat(reverse: true);
      _rotateController.repeat();
    } else {
      _pulseController.stop();
      _pulseController.value = 0;
      _rotateController.stop();
    }
  }

  // ★ Target height theo state
  double get _targetHeight => _heights[_playerState]!;

  @override
  Widget build(BuildContext context) {
    // Dùng Consumer để lắng nghe mọi thay đổi (isPlaying, position, mode...)
    return Consumer<PlayerProvider>(
      builder: (context, player, child) {
        final currentMode = player.currentMode;
        final theme = MiniPlayerTheme.forMode(currentMode);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handlePlayStateChange(player.isPlaying);
        });

        return AnimatedContainer(
          duration: MiniPlayerAnimations.normal,
          curve: MiniPlayerAnimations.defaultCurve,
          height: _targetHeight,
          margin: widget.margin,
          child: _buildPlayerContainer(player, theme),
        );
      },
    );
  }

  /// GLASS-SYNC-001: khi bật hiệu ứng gương, MiniPlayer là một viên kính
  /// jade nổi thay vì dải gradient màu riêng — đồng bộ với Sara & BottomNav.
  /// Vẫn tắt blur hoàn toàn khi `_isAppVisible == false` (EGL/GPU context).
  bool get _glassActive =>
      AppGlassSettings.enabled.value && _isAppVisible;

  Widget _buildPlayerContainer(PlayerProvider player, MiniPlayerTheme theme) {
    if (_glassActive) {
      return Container(
        decoration: BoxDecoration(
          borderRadius:
              BorderRadius.circular(MiniPlayerDimensions.borderRadius),
          boxShadow: widget.showShadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.34),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                    spreadRadius: -4,
                  ),
                  BoxShadow(
                    color: AppColors.jade.withValues(alpha: 0.16),
                    blurRadius: 22,
                    spreadRadius: -6,
                  ),
                ]
              : null,
        ),
        child: MiniPlayerGlassBackdrop(
          accent: theme.primaryColor,
          visible: _isAppVisible,
          child: ClipRRect(
            borderRadius:
                BorderRadius.circular(MiniPlayerDimensions.borderRadius),
            child: _buildPlayerBody(player, theme),
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(MiniPlayerDimensions.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.gradientColors,
        ),
        boxShadow: widget.showShadow
            ? [
                BoxShadow(
                  color: theme.primaryColor.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                  spreadRadius: -4,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(MiniPlayerDimensions.borderRadius),
        child: _buildBlurWrapper(
          // ★ TỐI ƯU: Nếu app ẩn, không render Material phức tạp
          child: !_isAppVisible
              ? Container(color: theme.primaryColor.withValues(alpha: 0.9))
              : _buildPlayerBody(player, theme),
        ),
      ),
    );
  }

  /// Nội dung player dùng chung cho cả chế độ gradient cũ và chế độ kính.
  Widget _buildPlayerBody(PlayerProvider player, MiniPlayerTheme theme) {
    return Material(
      color: Colors.transparent,
      // ★ Dùng SingleChildScrollView để tránh hiện sọc vàng đen khi đang animate height
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            // ── State 0: Micro — chỉ controls ──────────────
            if (_playerState == MiniPlayerState.micro)
              _MicroBar(
                player: player,
                theme: theme,
                onCycle: _cycleState,
              ),

            // ── State 1: Medium — info + controls ──────────
            if (_playerState == MiniPlayerState.medium ||
                _playerState == MiniPlayerState.full)
              _MediumBar(
                player: player,
                theme: theme,
                pulseController: _pulseController,
                rotateController: _rotateController,
                onCycle: _cycleState,
                isFull: _playerState == MiniPlayerState.full,
              ),

            // ── State 2: Full — Phần mở rộng ─────────────
            if (_playerState == MiniPlayerState.full)
              SizedBox(
                // Chiều cao cố định = Full - Medium để không gây overflow lỗi
                height: MiniPlayerDimensions.fullHeight -
                    MiniPlayerDimensions.mediumHeight,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: _MiniPlayerExpandedContent(
                    player: player,
                    theme: theme,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Bọc BackdropFilter khi app đang hiển thị, tắt khi ẩn để tránh lỗi EGL/GPU context
  Widget _buildBlurWrapper({required Widget child}) {
    if (!_isAppVisible) return child;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: _glassActive ? 22 : 10, sigmaY: _glassActive ? 22 : 10),
      child: child,
    );
  }
}

// =============================================================================
// ★ MỚI: MICRO BAR — State 0
// =============================================================================

class _MicroBar extends StatelessWidget {
  final PlayerProvider player;
  final MiniPlayerTheme theme;
  final VoidCallback onCycle;

  const _MicroBar({
    required this.player,
    required this.theme,
    required this.onCycle,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MiniPlayerDimensions.microHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final row = Row(
            mainAxisSize: constraints.maxWidth < 280
                ? MainAxisSize.min
                : MainAxisSize.max,
            children: [
              if (constraints.maxWidth < 280) ...[
                _MicroBtn(
                  icon: Icons.skip_previous,
                  label: context.uiText('Bài trước'),
                  onTap: player.canGoPreviousTrack
                      ? () => player.previousTrack()
                      : null,
                ),
                _MicroBtn(
                  icon: Icons.replay_10,
                  label: context.uiText('Lùi 10 giây'),
                  onTap: () => player.replay10(),
                ),
                _MicroPlayBtn(
                  isPlaying: player.wantsPlayback,
                  theme: theme,
                  onTap: () => player.togglePlayPause(),
                ),
                _MicroBtn(
                  icon: Icons.forward_10,
                  label: context.uiText('Tiến 10 giây'),
                  onTap: () => player.forward10(),
                ),
                _MicroBtn(
                  icon: Icons.skip_next,
                  label: context.uiText('Bài sau'),
                  onTap:
                      player.canGoNextTrack ? () => player.nextTrack() : null,
                ),
                _CycleButton(
                  state: MiniPlayerState.micro,
                  onTap: onCycle,
                ),
              ] else ...[
                Expanded(
                  child: _MicroBtn(
                    icon: Icons.skip_previous,
                    label: context.uiText('Bài trước'),
                    onTap: player.canGoPreviousTrack
                        ? () => player.previousTrack()
                        : null,
                  ),
                ),
                Expanded(
                  child: _MicroBtn(
                    icon: Icons.replay_10,
                    label: context.uiText('Lùi 10 giây'),
                    onTap: () => player.replay10(),
                  ),
                ),
                _MicroPlayBtn(
                  isPlaying: player.wantsPlayback,
                  theme: theme,
                  onTap: () => player.togglePlayPause(),
                ),
                Expanded(
                  child: _MicroBtn(
                    icon: Icons.forward_10,
                    label: context.uiText('Tiến 10 giây'),
                    onTap: () => player.forward10(),
                  ),
                ),
                Expanded(
                  child: _MicroBtn(
                    icon: Icons.skip_next,
                    label: context.uiText('Bài sau'),
                    onTap:
                        player.canGoNextTrack ? () => player.nextTrack() : null,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: _CycleButton(
                      state: MiniPlayerState.micro,
                      onTap: onCycle,
                    ),
                  ),
                ),
              ],
            ],
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: constraints.maxWidth < 280
                ? FittedBox(fit: BoxFit.scaleDown, child: row)
                : row,
          );
        },
      ),
    );
  }
}

// Medium/full headers use two rows on narrow screens to keep all five
// transport actions and a queue button usable without horizontal overflow.
class _MediumBar extends StatelessWidget {
  final PlayerProvider player;
  final MiniPlayerTheme theme;
  final AnimationController pulseController;
  final AnimationController rotateController;
  final VoidCallback onCycle;
  final bool isFull;

  const _MediumBar({
    required this.player,
    required this.theme,
    required this.pulseController,
    required this.rotateController,
    required this.onCycle,
    this.isFull = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget previous() => _MicroBtn(
      icon: Icons.skip_previous,
      label: context.uiText('Bài trước'),
      onTap: player.canGoPreviousTrack ? () => player.previousTrack() : null,
    );
    Widget next() => _MicroBtn(
      icon: Icons.skip_next,
      label: context.uiText('Bài sau'),
      onTap: player.canGoNextTrack ? () => player.nextTrack() : null,
    );
    Widget back() => _MicroBtn(
      icon: Icons.replay_10,
      label: context.uiText('Lùi 10 giây'),
      onTap: () => player.replay10(),
    );
    Widget forward() => _MicroBtn(
      icon: Icons.forward_10,
      label: context.uiText('Tiến 10 giây'),
      onTap: () => player.forward10(),
    );
    Widget play() => _MicroPlayBtn(
      isPlaying: player.wantsPlayback,
      theme: theme,
      size: 36,
      onTap: () => player.togglePlayPause(),
    );
    Widget queue() => _MicroBtn(
      icon: Icons.queue_music,
      label: context.uiText('Danh sách đang phát'),
      onTap: () => showPlaybackQueueSheet(context),
    );
    Widget cycle() => _CycleButton(
      state: isFull ? MiniPlayerState.full : MiniPlayerState.medium,
      onTap: onCycle,
    );

    return SizedBox(
      height: MiniPlayerDimensions.mediumHeight,
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              children: [
                SizedBox(
                  height: 40,
                  child: Row(children: [
                    Expanded(child: material.Text(
                      player.currentSongTitle ?? context.uiText('Chưa rõ tên bài'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13,
                          fontWeight: FontWeight.w600),
                    )),
                    queue(),
                    cycle(),
                  ]),
                ),
                SizedBox(
                  height: 48,
                  child: Row(children: [
                    Expanded(child: previous()),
                    Expanded(child: back()),
                    play(),
                    Expanded(child: forward()),
                    Expanded(child: next()),
                  ]),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            _SmallAlbumArt(
              theme: theme,
              isPlaying: player.isPlaying,
              pulseController: pulseController,
              rotateController: rotateController,
            ),
            const SizedBox(width: 10),
            Expanded(child: _MediumInfo(player: player)),
            previous(), back(), play(), forward(), next(), queue(), cycle(),
          ]),
        );
      }),
    );
  }
}

// =============================================================================
// ★ MỚI: CYCLE BUTTON
// =============================================================================

class _CycleButton extends StatelessWidget {
  final MiniPlayerState state;
  final VoidCallback onTap;

  const _CycleButton({required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = context.uiText(
        state == MiniPlayerState.full ? 'Thu gọn' : 'Mở rộng');
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: 40,
            ),
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: MiniPlayerAnimations.fast,
                    transitionBuilder: (child, anim) => RotationTransition(
                      turns: Tween(begin: 0.25, end: 0.0).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Icon(
                      _icon,
                      key: ValueKey(state),
                      color: Colors.white.withValues(alpha: 0.9),
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData get _icon {
    switch (state) {
      case MiniPlayerState.micro:
        return Icons.keyboard_arrow_up_rounded;
      case MiniPlayerState.medium:
        return Icons.keyboard_double_arrow_up_rounded;
      case MiniPlayerState.full:
        return Icons.keyboard_arrow_down_rounded;
    }
  }
}

// =============================================================================
// ★ MỚI: SUB-WIDGETS
// =============================================================================

class _MicroBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _MicroBtn({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      constraints: const BoxConstraints(
        minWidth: AppSpacing.minTouchTarget,
        minHeight: 40,
      ),
      padding: EdgeInsets.zero,
      onPressed: onTap == null ? null : () {
        HapticFeedback.lightImpact();
        onTap!();
      },
      icon: Icon(icon, size: 22),
      color: Colors.white.withValues(alpha: 0.9),
      disabledColor: Colors.white38,
    );
  }
}

class _MicroPlayBtn extends StatelessWidget {
  final bool isPlaying;
  final MiniPlayerTheme theme;
  final double size;
  final VoidCallback onTap;

  const _MicroPlayBtn({
    required this.isPlaying,
    required this.theme,
    this.size = 40,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = context.uiText(isPlaying ? 'Tạm dừng' : 'Phát');
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.mediumImpact();
            onTap();
          },
          child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          color: theme.primaryColor,
          size: size * 0.55,
        ),
          ),
        ),
      ),
    );
  }
}

class _SmallAlbumArt extends StatelessWidget {
  final MiniPlayerTheme theme;
  final bool isPlaying;
  final AnimationController pulseController;
  final AnimationController rotateController;

  const _SmallAlbumArt({
    required this.theme,
    required this.isPlaying,
    required this.pulseController,
    required this.rotateController,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulseController,
      builder: (_, __) {
        return Container(
          width: MiniPlayerDimensions.albumArtSize,
          height: MiniPlayerDimensions.albumArtSize,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
              width: 1,
            ),
            boxShadow: isPlaying
                ? [
                    BoxShadow(
                      color: theme.accentColor.withValues(alpha: 0.3),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: RotationTransition(
              turns: isPlaying
                  ? Tween(begin: 0.0, end: 1.0).animate(rotateController)
                  : const AlwaysStoppedAnimation(0),
              child: Icon(
                theme.modeIcon,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MediumInfo extends StatelessWidget {
  final PlayerProvider player;
  const _MediumInfo({required this.player});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center, // ★ Căn giữa Column
      children: [
        material.Text(
          player.currentSongTitle ?? context.uiText('Chưa rõ tên bài'),
          textAlign: TextAlign.center, // ★ Căn giữa text khi xuống dòng
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
          maxLines: 2, // Cho phép xuống dòng nếu tiêu đề quá dài
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment:
              MainAxisAlignment.center, // ★ Căn giữa các thông số
          children: [
            Text(
              _fmt(player.state.position),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 11,
              ),
            ),
            Text(
              context.uiText(' / ${_fmt(player.state.duration)}'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 11,
              ),
            ),
            if (player.state.speed != 1.0) ...[
              const SizedBox(width: 6),
              _Chip(
                label: '${player.state.speed.toStringAsFixed(2)}x',
                color: Colors.orange,
              ),
            ],
            if (player.isLooping) ...[
              const SizedBox(width: 4),
              _Chip(
                label: player.maxLoopCount > 0
                    ? '${player.loopCount}/${player.maxLoopCount}'
                    : '∞',
                color: AppColors.success,
                icon: Icons.loop,
              ),
            ],
          ],
        ),
      ],
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _Chip({required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: AppTypography.captionSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPlayerExpandedContent extends StatelessWidget {
  final PlayerProvider player;
  final MiniPlayerTheme theme;

  const _MiniPlayerExpandedContent({
    required this.player,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        children: [
          _ProgressBarWidget(
            position: player.state.position,
            duration: player.state.duration,
            loopStart: player.loopStart,
            loopEnd: player.loopEnd,
            isLooping: player.isLooping,
            onSeek: (pos) => player.seek(pos),
            theme: theme,
          ),
          const SizedBox(height: 16),
          _SpeedControlWidget(
            speed: player.state.speed,
            onSpeedChanged: (s) => player.setSpeed(s),
            theme: theme,
          ),
          const SizedBox(height: 16),
          if (player.isLooping || player.loopStart != null) ...[
            _GapControlWidget(
              gapDuration: player.gapDuration,
              onGapChanged: (g) => player.setGapDuration(g),
              theme: theme,
            ),
            const SizedBox(height: 16),
          ],
          _QuickActionsWidget(
            player: player,
            theme: theme,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// PROGRESS BAR WIDGET
// =============================================================================

class _ProgressBarWidget extends StatelessWidget {
  final Duration position;
  final Duration duration;
  final Duration? loopStart;
  final Duration? loopEnd;
  final bool isLooping;
  final ValueChanged<Duration> onSeek;
  final MiniPlayerTheme theme;

  const _ProgressBarWidget({
    required this.position,
    required this.duration,
    this.loopStart,
    this.loopEnd,
    required this.isLooping,
    required this.onSeek,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      children: [
        SizedBox(
          height: AppSpacing.minTouchTarget,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (details) {
                  final percent =
                      (details.localPosition.dx / constraints.maxWidth)
                          .clamp(0.0, 1.0);
                  final newPosition = Duration(
                    milliseconds: (percent * duration.inMilliseconds).round(),
                  );
                  onSeek(newPosition);
                },
                onTapDown: (details) {
                  final percent =
                      (details.localPosition.dx / constraints.maxWidth)
                          .clamp(0.0, 1.0);
                  final newPosition = Duration(
                    milliseconds: (percent * duration.inMilliseconds).round(),
                  );
                  onSeek(newPosition);
                  HapticFeedback.selectionClick();
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    if (loopStart != null &&
                        loopEnd != null &&
                        duration.inMilliseconds > 0)
                      Positioned.fill(
                        child: _buildLoopRegion(constraints.maxWidth),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: progress,
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.5),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (constraints.maxWidth * progress) - 8,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _formatDuration(position),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
            if (loopStart != null && loopEnd != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.uiText('Loop: ${_formatDuration(loopEnd! - loopStart!)}'),
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: AppTypography.captionSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Text(
              _formatDuration(duration),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoopRegion(double trackWidth) {
    if (duration.inMilliseconds == 0) return const SizedBox.shrink();

    final startPercent = loopStart!.inMilliseconds / duration.inMilliseconds;
    final endPercent = loopEnd!.inMilliseconds / duration.inMilliseconds;

    return Stack(
      children: [
        Positioned(
          left: trackWidth * startPercent,
          width: trackWidth * (endPercent - startPercent),
          top: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

// =============================================================================
// SPEED CONTROL WIDGET
// =============================================================================

class _SpeedControlWidget extends StatelessWidget {
  final double speed;
  final ValueChanged<double> onSpeedChanged;
  final MiniPlayerTheme theme;

  const _SpeedControlWidget({
    required this.speed,
    required this.onSpeedChanged,
    required this.theme,
  });

  static const List<double> presets = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.speed,
              size: 16,
              color: Colors.white.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            Text(
              'Speed',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                context.uiText('${speed.toStringAsFixed(2)}x'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: presets.map((preset) {
            final isActive = (speed - preset).abs() < 0.01;

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onSpeedChanged(preset);
              },
              child: AnimatedContainer(
                duration: MiniPlayerAnimations.fast,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.white.withValues(alpha: 0.25)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  context.uiText('${preset}x'),
                  style: TextStyle(
                    color: isActive
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// =============================================================================
// GAP CONTROL WIDGET
// =============================================================================

class _GapControlWidget extends StatelessWidget {
  final double gapDuration;
  final ValueChanged<double> onGapChanged;
  final MiniPlayerTheme theme;

  const _GapControlWidget({
    required this.gapDuration,
    required this.onGapChanged,
    required this.theme,
  });

  static const List<double> presets = [0, 1, 2, 3, 5];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.hourglass_empty,
              size: 16,
              color: gapDuration > 0
                  ? AppColors.warning
                  : Colors.white.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            Text(
              'Gap Duration',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: gapDuration > 0
                    ? AppColors.warning.withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                gapDuration > 0 ? '${gapDuration.toStringAsFixed(1)}s' : 'Off',
                style: TextStyle(
                  color:
                      gapDuration > 0 ? AppColors.warning : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: presets.map((preset) {
            final isActive = (gapDuration - preset).abs() < 0.01;
            final color = preset > 0 ? AppColors.warning : Colors.white;

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onGapChanged(preset);
              },
              child: AnimatedContainer(
                duration: MiniPlayerAnimations.fast,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isActive
                      ? color.withValues(alpha: 0.25)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                        ? color.withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  preset == 0
                      ? 'Off'
                      : '${preset.isFinite ? preset.toInt() : 0}s',
                  style: TextStyle(
                    color:
                        isActive ? color : Colors.white.withValues(alpha: 0.6),
                    fontSize: 11,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        _buildModeTip(),
      ],
    );
  }

  Widget _buildModeTip() {
    String tip;
    IconData icon;
    Color color;

    switch (theme.modeIcon) {
      case Icons.self_improvement:
        tip = 'Gap helps you contemplate the teachings';
        icon = Icons.self_improvement;
        color = AppColors.warning;
        break;
      case Icons.school:
        tip = 'Gap gives you time to repeat (Shadowing)';
        icon = Icons.record_voice_over;
        color = TabPalette.listen.color;
        break;
      default:
        tip = 'Gap creates rhythm between sections';
        icon = Icons.music_note;
        color = TabPalette.listen.color;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tip,
              style: TextStyle(
                color: color.withValues(alpha: 0.8),
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// QUICK ACTIONS WIDGET
// =============================================================================

class _QuickActionsWidget extends StatelessWidget {
  final PlayerProvider player;
  final MiniPlayerTheme theme;

  const _QuickActionsWidget({
    required this.player,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _QuickActionButton(
          icon: Icons.loop,
          label: player.isLooping ? 'Stop Loop' : 'Loop',
          isActive: player.isLooping,
          activeThumbColor: AppColors.success,
          onTap: () {
            if (player.isLooping) {
              player.clearLoop();
            } else if (player.loopStart != null) {
              player.setLoopEnd();
            } else {
              player.setLoopStart();
            }
          },
        ),
        _QuickActionButton(
          icon: Icons.bedtime_outlined,
          label: player.hasSleepTimer
              ? _formatRemaining(player.sleepRemaining)
              : 'Sleep',
          isActive: player.hasSleepTimer,
          activeThumbColor: TabPalette.listen.color,
          onTap: () => _showSleepTimerSheet(context, player),
        ),
        _QuickActionButton(
          icon: theme.modeIcon,
          label: theme.modeName,
          isActive: true,
          activeThumbColor: theme.primaryColor,
          onTap: () => _showModeSheet(context, player),
        ),
      ],
    );
  }

  String _formatRemaining(Duration? d) {
    if (d == null) return 'Sleep';
    if (d.inHours > 0) {
      return '${d.inHours}h${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m';
  }

  void _showSleepTimerSheet(BuildContext context, PlayerProvider player) {
    HapticFeedback.mediumImpact();

    showAppGlassModalSheet(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      builder: (context) => _SleepTimerSheet(player: player));
  }

  void _showModeSheet(BuildContext context, PlayerProvider player) {
    HapticFeedback.mediumImpact();

    showAppGlassModalSheet(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      builder: (context) => _ModeSelectionSheet(player: player));
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final Color activeThumbColor;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.activeThumbColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isActive
              ? activeThumbColor.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? activeThumbColor.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive
                  ? activeThumbColor
                  : Colors.white.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isActive
                    ? activeThumbColor
                    : Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// BOTTOM SHEETS
// =============================================================================

class _SleepTimerSheet extends StatelessWidget {
  final PlayerProvider player;

  const _SleepTimerSheet({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.modal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sleep Timer',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Auto pause after selected time',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (player.hasSleepTimer)
                    _TimerOption(
                      label: 'Cancel',
                      icon: Icons.close,
                      isSelected: false,
                      color: Colors.red,
                      onTap: () {
                        player.cancelSleepTimer();
                        Navigator.pop(context);
                      },
                    ),
                  ...PlayerProvider.sleepTimerPresets.map((minutes) {
                    return _TimerOption(
                      label: '$minutes min',
                      icon: Icons.bedtime,
                      isSelected: false,
                      onTap: () {
                        player.setSleepTimerMinutes(minutes);
                        Navigator.pop(context);
                      },
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _TimerOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color? color;
  final VoidCallback onTap;

  const _TimerOption({
    required this.label,
    required this.icon,
    required this.isSelected,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final buttonColor = color ?? TabPalette.listen.color;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? buttonColor.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isSelected ? buttonColor : Colors.white.withValues(alpha: 0.15),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected
                  ? buttonColor
                  : Colors.white.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? buttonColor : Colors.white,
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSelectionSheet extends StatelessWidget {
  final PlayerProvider player;

  const _ModeSelectionSheet({required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.modal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.uiText('Chọn chế độ nghe'),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: AppTypography.titleSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            ...VipMode.values.map((mode) {
              final theme = MiniPlayerTheme.forMode(mode);
              final isSelected = player.currentMode == mode;

              return _ModeOption(
                theme: theme,
                isSelected: isSelected,
                onTap: () {
                  player.setMode(mode);
                  Navigator.pop(context);
                },
              );
            }),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  final MiniPlayerTheme theme;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeOption({
    required this.theme,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: MiniPlayerAnimations.fast,
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    theme.primaryColor.withValues(alpha: 0.3),
                    theme.secondaryColor.withValues(alpha: 0.2),
                  ],
                )
              : null,
          color: isSelected ? null : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? theme.primaryColor
                : Colors.white.withValues(alpha: 0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.primaryColor.withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                theme.modeIcon,
                color: isSelected ? theme.primaryColor : Colors.white70,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.uiText(theme.modeName),
                    style: TextStyle(
                      color: isSelected ? theme.primaryColor : Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.uiText(theme.modeSubtitle),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.primaryColor,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
