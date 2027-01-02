// lib/screens/understand_mode/understand_mode_screen.dart
// in4up - Chế độ HIỂU (Fixed version)

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/design_tokens.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:provider/provider.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';

import '../../features/understand_ai/understand_ai_context.dart';
import '../../features/shadowing/models/shadowing_result.dart';
import '../../features/shadowing/providers/shadowing_provider.dart';
import '../../features/shadowing/services/lrc_ab_suggestions.dart';
import '../../features/shadowing/widgets/shadowing_sentence_picker.dart';
import '../../features/shadowing/widgets/shadowing_analysis_notice.dart';
import 'package:in4up_stt/stt_lrc_converter.dart' show LrcLine;
import '../../features/shadowing/widgets/pronunciation_result.dart';
import '../../models/waveform_data.dart';
import '../../providers/player_provider.dart';
import '../../providers/text_provider.dart';
import '../../services/text_source_loader.dart';
import '../../providers/waveform_provider.dart';
import '../../providers/karaoke_settings_provider.dart';
import '../../widgets/karaoke_transcript_view.dart';
import '../../widgets/karaoke_settings_sheet.dart';
import '../../widgets/lrc_editor_panel.dart';
import '../listen_mode/controllers/rolling_waveform_controller.dart';
import '../listen_mode/listen_mode_screen.dart';
import '../listen_mode/widgets/rolling_waveform_view.dart';
// Import để dùng GenerateLrcButton
import 'models/sentence_inspector_logic.dart';
import 'models/understand_input_mode.dart';
import 'services/lrc_translation_resolver.dart';
import 'services/understand_ai_coach_launcher.dart';
import 'sheets/loop_control_sheet.dart';
import 'sheets/speed_control_sheet.dart';
import 'widgets/auto_scroll_button.dart';
import 'widgets/guide_step.dart';
import 'widgets/inline_sentence_inspector.dart';
import 'widgets/progress_item.dart';
import 'widgets/quick_button.dart';
import 'widgets/shadowing_button.dart';
import 'widgets/speed_chip.dart';
// Import các components mới tách
import 'widgets/status_circle.dart';

class UnderstandModeScreen extends StatefulWidget {
  const UnderstandModeScreen({
    super.key,
    this.initialMode = UnderstandLearningMode.sync,
    this.onModeChanged,
    this.showModeTabs = true,
  });

  final UnderstandLearningMode initialMode;
  final ValueChanged<UnderstandLearningMode>? onModeChanged;
  final bool showModeTabs;

  @override
  State<UnderstandModeScreen> createState() => _UnderstandModeScreenState();
}

class _UnderstandModeScreenState extends State<UnderstandModeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late RollingWaveformController _waveformController;
  // Stored ref for mode changes; lyric following is owned by the shared view.
  UnderstandProvider? _understandProvider;
  // Coalesce flags: build() may run every player tick, but each sync below
  // schedules at most one post-frame callback at a time.
  bool _waveformSyncScheduled = false;
  bool _shadowingSyncScheduled = false;

  // Auto-scroll to current line
  bool _autoScroll = true;

  // ADR-0069 (D4): câu đang tập trung ở chế độ Text-only (Đọc hiểu + Shadowing TTS).
  int _focusedTextLineIndex = 0;

  // ADR-0069 (D5) · PLAN-063 (P2.1): trạng thái ngăn «Giải phẫu câu tại chỗ».
  bool _inspectorExpanded = false;
  int? _inspectedSyncLineIndex;

  // Chốt chặn #2 (LISTEN-DESIGN3-01 × Design 2): pill bật/tắt bản dịch độc lập
  // của Tab Hiểu (không ghi đè KaraokeSettingsProvider của Tab Nghe).
  bool? _understandTranslationOverride;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: _indexForLearningMode(widget.initialMode),
    );
    // AI Coach cần biết người dùng đang ở mode nào (Đồng bộ/Shadowing) — đồng
    // bộ vào UnderstandProvider để sheet/chat đọc được mà không chạm vào
    // TabController của màn hình này.
    _tabController.addListener(_syncLearningModeToProvider);
    _waveformController = RollingWaveformController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _understandProvider =
          Provider.of<UnderstandProvider>(context, listen: false);
      _syncLearningModeToProvider();
      // Màn hình có thể đã được dựng TRƯỚC khi người dùng bấm «Mở ở Hiểu —
      // câu này» (LazyIndexedStack giữ tab sống), nên phải vừa nghe provider
      // vừa tiêu thụ yêu cầu neo đang treo.
      _understandProvider?.addListener(_onUnderstandProviderChanged);
      _applyPendingAnchor();
    });
  }

  /// PLAN-063 (P2.2): có yêu cầu neo mới → mở ngăn «Giải phẫu câu» ở đúng câu.
  void _onUnderstandProviderChanged() {
    if (!mounted) return;
    if (_understandProvider?.pendingInspectorLine == null) return;
    _applyPendingAnchor();
  }

  /// Tiêu thụ yêu cầu neo đúng MỘT lần. Chỉ số ngoài dải ⇒ giữ nguyên màn
  /// hình (không kẹp về 0) để lỗi lộ ra thay vì trỏ sai câu.
  void _applyPendingAnchor() {
    final understand = _understandProvider;
    if (understand == null) return;
    final requested = understand.takePendingInspectorLine();
    if (requested == null) return;
    final anchor = resolveInspectorAnchor(
      requestedLineIndex: requested,
      lrcLineCount: understand.lrcLines.length,
      textLineCount: context.read<TextProvider>().lines.length,
    );
    if (!anchor.isResolved) {
      debugPrint(
        'UNDERSTAND-ANCHOR-P2: bỏ neo — câu $requested nằm ngoài dải '
        '(lrc=${understand.lrcLines.length}, '
        'text=${context.read<TextProvider>().lines.length})',
      );
      return;
    }
    setState(() {
      if (anchor.surface == InspectorAnchorSurface.lrc) {
        _inspectedSyncLineIndex = anchor.lineIndex;
      } else {
        _focusedTextLineIndex = anchor.lineIndex;
      }
      _inspectorExpanded = true;
    });
  }

  @override
  void didUpdateWidget(covariant UnderstandModeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final desiredIndex = _indexForLearningMode(widget.initialMode);
    if (_tabController.index != desiredIndex) {
      _tabController.index = desiredIndex;
      _syncLearningModeToProvider();
    }
  }

  int _indexForLearningMode(UnderstandLearningMode mode) {
    return mode == UnderstandLearningMode.shadowing ? 1 : 0;
  }

  UnderstandLearningMode _learningModeForIndex(int index) {
    return index == 1
        ? UnderstandLearningMode.shadowing
        : UnderstandLearningMode.sync;
  }

  @override
  void dispose() {
    _understandProvider?.removeListener(_onUnderstandProviderChanged);
    _tabController.dispose();
    _waveformController.dispose();
    super.dispose();
  }

  /// Tab 0 = Đồng bộ, tab 1 = Shadowing. Ghi nhận mode hiện tại vào
  /// UnderstandProvider (AI Coach chỉ đọc — không đổi được từ sheet/chat).
  void _syncLearningModeToProvider() {
    final mode = _learningModeForIndex(_tabController.index);
    final understand = _understandProvider;
    understand?.setLearningMode(mode);
    widget.onModeChanged?.call(mode);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer5<PlayerProvider, TextProvider, WaveformProvider,
        ShadowingProvider, UnderstandProvider>(
      builder: (context, player, textProvider, waveform, shadowing, understand, child) {
        // Sync waveform data
        if (player.currentSongPath != null &&
            (waveform.waveformData.isEmpty ||
                waveform.currentFilePath != player.currentSongPath) &&
            !waveform.isLoading) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            waveform.loadWaveform(
                player.currentSongPath!, player.state.duration);
          });
        }

        // LISTEN-LRC-001: controller mutations notify listeners — they must
        // run post-frame, never synchronously inside build().
        _scheduleWaveformSync(player, waveform);

        if (_waveformController.position != player.state.position) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _waveformController.updatePosition(player.state.position);
            }
          });
        }

        final hasAudio = player.currentSongPath != null;
        // AI-created LRC lives in UnderstandProvider even when the Read tab
        // has no document. Do not hide those lyrics behind the guide screen.
        final hasText = textProvider.hasLyrics || understand.lrcLines.isNotEmpty;
        final inputMode = resolveUnderstandInputMode(
          hasAudio: hasAudio,
          hasText: hasText,
        );

        if (inputMode == UnderstandInputMode.empty) {
          return _buildGuideState(context, hasAudio, hasText);
        }

        return Column(
          children: [
            if (widget.showModeTabs) _buildCompactTabs(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  inputMode == UnderstandInputMode.textOnly
                      ? _buildTextOnlySyncTab(
                          context,
                          textProvider,
                          understand,
                          shadowing,
                        )
                      : _buildSyncTab(player, textProvider),
                  _buildShadowingTab(player, textProvider, shadowing, understand),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// LISTEN-LRC-001: mirrors the old in-build waveform sync, but runs it
  /// post-frame. Guards re-check inside the callback so a stale scheduled
  /// sync never publishes outdated data or notifies in a loop.
  void _scheduleWaveformSync(
      PlayerProvider player, WaveformProvider waveform) {
    if (_waveformSyncScheduled) return;
    _waveformSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waveformSyncScheduled = false;
      if (!mounted) return;
      if (waveform.waveformData.isNotEmpty) {
        final currentData = _waveformController.waveformData;
        if (currentData == null ||
            (player.state.duration > Duration.zero &&
                currentData.duration != player.state.duration) ||
            currentData.samples.length != waveform.waveformData.length) {
          _waveformController.setWaveformData(WaveformData(
            samples: waveform.waveformData,
            duration: player.state.duration,
          ));
        }
      }
      if (player.loopStart != null && player.loopEnd != null) {
        if (_waveformController.loopRegions.isEmpty) {
          _waveformController.addLoopRegion(LoopRegion(
            start: player.loopStart!,
            end: player.loopEnd!,
          ));
        }
      } else if (_waveformController.loopRegions.isNotEmpty) {
        _waveformController.clearLoopRegions();
      }
    });
  }

  /// PSRC-228: reuse the same timed sentence catalog as Speaking Studio.
  /// Never join every line intersecting A-B into one practice sentence.
  List<AbSuggestion> _shadowingSuggestions(
    PlayerProvider player,
    TextProvider textProvider,
    UnderstandProvider understand,
  ) {
    final lines = understand.lrcLines.isNotEmpty
        ? understand.lrcLines
        : [
            for (final line in textProvider.lines)
              if (line.startTime != null && line.content.trim().isNotEmpty)
                LrcLine(timestamp: line.startTime!, text: line.content),
          ];
    return LrcAbSuggestions.buildSentenceSuggestions(
      lines: lines,
      trackDuration: player.state.duration > Duration.zero
          ? player.state.duration
          : null,
    );
  }

  void _scheduleShadowingSync(
    ShadowingProvider shadowing,
    PlayerProvider player,
    List<AbSuggestion> suggestions,
  ) {
    if (_shadowingSyncScheduled) return;
    _shadowingSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _shadowingSyncScheduled = false;
      if (!mounted) return;
      shadowing.setSentenceSuggestions(
        audioPath: player.currentSongPath,
        suggestions: suggestions,
      );
      final start = player.loopStart;
      final end = player.loopEnd;
      final index = suggestions.indexWhere((s) => s.start == start && s.end == end);
      if (index >= 0 && index != shadowing.selectedSentenceIndex) {
        shadowing.selectSentence(index);
      } else if (index < 0 && shadowing.selectedSentenceIndex >= 0) {
        shadowing.setLoopRegion(start ?? Duration.zero, end ?? Duration.zero);
      }
    });
  }

  Future<void> _pickAudio(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.audio);
      if (result != null && result.files.single.path != null) {
        if (context.mounted) {
          // Gọi hàm play của PlayerProvider để phát file vừa chọn
          context
              .read<PlayerProvider>()
              .loadSong(path: result.files.single.path!, autoPlay: true);
        }
      }
    } catch (e) {
      debugPrint('Error picking audio: $e');
    }
  }

  Future<void> _pickText(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'lrc', 'srt', 'txt', 'md', 'markdown', 'json', 'docx',
        ],
      );
      if (result != null && result.files.single.path != null) {
        if (context.mounted) {
          final pickedFile = result.files.single;
          final tp = context.read<TextProvider>();
          final loaded = await tp.loadTextFile(
            pickedFile.path!,
            title: pickedFile.name.isNotEmpty ? pickedFile.name : null,
          );
          if (!loaded && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tp.lastLoadError ?? TextSourceLoader.openFailedHint,
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Error picking text: $e');
    }
  }

  double _effectiveBottomSafeInset(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (DesignTokens.deviceClassOf(size.width) == DeviceClass.large) {
      return MediaQuery.viewPaddingOf(context).bottom;
    }
    return MediaQuery.paddingOf(context).bottom;
  }

  double _inspectorMaxHeightFor(double availableHeight) {
    if (!availableHeight.isFinite || availableHeight <= 0) {
      return 220.0;
    }
    final ceiling = (availableHeight - 16.0).clamp(0.0, 244.0);
    if (ceiling <= 112.0) return ceiling;
    final desired = (availableHeight * 0.50).clamp(112.0, 244.0);
    final leaveTranscript = (availableHeight - 96.0).clamp(112.0, 244.0);
    final picked = desired < leaveTranscript ? desired : leaveTranscript;
    return picked <= ceiling ? picked : ceiling;
  }

  Widget _buildGuideState(BuildContext context, bool hasAudio, bool hasText) {
    final bottomInset = _effectiveBottomSafeInset(context);
    // ★ FIX: Bọc SingleChildScrollView + bù khoảng đáy thanh điều hướng (extendBody)
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(32, 32, 32, 32 + bottomInset),
      child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                StatusCircle(
                  icon: Icons.headphones,
                  label: 'Audio',
                  isReady: hasAudio,
                  color: AppColors.jade,
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  width: 40,
                  height: 2,
                  color: hasAudio && hasText
                      ? AppColors.warning
                      : AppColors.textMuted,
                ),
                StatusCircle(
                  icon: Icons.menu_book,
                  label: 'Text',
                  isReady: hasText,
                  color: TabPalette.understand.color,
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              hasAudio && hasText
                  ? 'Sẵn sàng!'
                  : hasAudio
                      ? 'Cần thêm văn bản'
                      : hasText
                          ? 'Cần thêm âm thanh'
                          : 'Cần cả âm thanh và văn bản',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.ivory,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Chế độ Hiểu kết hợp âm thanh với văn bản để học hiệu quả',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            if (!hasAudio)
              QuickButton(
                icon: Icons.headphones,
                label: 'Thêm âm thanh',
                color: AppColors.jade,
                onTap: () {
                  HapticFeedback.mediumImpact();
                  _pickAudio(context);
                },
              ),
            if (!hasText) ...[
              if (!hasAudio) const SizedBox(height: 12),
              QuickButton(
                icon: Icons.menu_book,
                label: 'Thêm văn bản',
                color: TabPalette.understand.color,
                onTap: () {
                  HapticFeedback.mediumImpact();
                  _pickText(context);
                },
              ),
              if (hasAudio) ...[
                const SizedBox(height: 24),
                const Divider(color: Colors.white10),
                const SizedBox(height: 16),
                const Text(
                  'Hoặc sử dụng trí tuệ nhân tạo:',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: GenerateLrcButton(),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: LrcEditorPanel(
                    initiallyExpanded: true,
                    title: 'Sửa Lời Thoại (LRC)',
                  ),
                ),
              ],
            ],
          ],
      ),
    );
  }

  Widget _buildCompactTabs() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: AppColors.warning,
        indicatorWeight: 3,
        labelColor: AppColors.warning,
        unselectedLabelColor: Colors.grey,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        tabs: [
          Tab(text: context.uiText('Đồng bộ')),
          const Tab(text: 'Shadowing'),
        ],
      ),
    );
  }

  Widget _buildSyncTab(PlayerProvider player, TextProvider textProvider) {
    return LayoutBuilder(
      builder: (context, syncConstraints) {
        final compactHeight = syncConstraints.maxHeight.isFinite &&
            syncConstraints.maxHeight < 460;
        final waveformHeight = compactHeight ? 88.0 : 120.0;

        return Column(
          children: [
            Container(
              height: waveformHeight,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppSurfaceTone.elevated,
                border: Border(
                  bottom:
                      BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                ),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: RollingWaveformView(
                      controller: _waveformController,
                      onSeek: (position) => player.seek(position),
                      onTap: () => player.togglePlayPause(),
                      showControls: false,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Text(
                          _formatDuration(player.state.position),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white70),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: player.state.duration.inMilliseconds > 0
                                  ? (player.state.position.inMilliseconds /
                                          player.state.duration.inMilliseconds)
                                      .clamp(0.0, 1.0)
                                  : 0.0,
                              min: 0.0,
                              max: 1.0,
                              onChanged: (value) => player.seekToPercent(value),
                              activeColor: AppColors.warning,
                              inactiveColor: Colors.white12,
                            ),
                          ),
                        ),
                        Text(
                          _formatDuration(player.state.duration),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  // Keep controls outside the scrolling viewport so they cannot
                  // cover the first/current lyric on a small screen.
                  Row(
                    children: [
                      const SizedBox(width: 8),
                      Expanded(
                        child: Consumer<KaraokeSettingsProvider>(
                          builder: (context, karaoke, _) {
                            final effectiveShowTranslation =
                                _understandTranslationOverride ??
                                    karaoke.style.showTranslation;
                            return Row(
                              children: [
                                Flexible(
                                  child: _buildInspectorToolbarToggle(
                                    toggleKey: const Key('understand-toggle-inspector'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: _buildUnderstandTranslationToggle(
                                    active: effectiveShowTranslation,
                                    onToggle: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _understandTranslationOverride =
                                            !effectiveShowTranslation;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.tune,
                            color: Colors.grey, size: 20),
                        tooltip: context.uiText('Tuỳ chỉnh karaoke'),
                        onPressed: () => KaraokeSettingsSheet.show(context),
                      ),
                      AutoScrollButton(
                        isActive: _autoScroll,
                        onToggle: () =>
                            setState(() => _autoScroll = !_autoScroll),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, transcriptArea) {
                        final inspectorMaxH =
                            _inspectorMaxHeightFor(transcriptArea.maxHeight);
                        return Consumer2<UnderstandProvider,
                            KaraokeSettingsProvider>(
                          builder: (context, provider, karaoke, _) {
                            if (provider.lrcLines.isEmpty) {
                              return _buildMissingLrcState(
                                  context, textProvider);
                            }
                            final activeIdx = resolveActiveInspectorIndex(
                              lineCount: provider.lrcLines.length,
                              explicitSelection: _inspectedSyncLineIndex,
                              fallbackCurrentIndex: provider.currentLineIndex,
                            );
                            final timestamps = provider.lrcLines
                                .map((l) => l.timestamp)
                                .toList(growable: false);
                            final trackDur =
                                player.state.duration > Duration.zero
                                    ? player.state.duration
                                    : null;
                            final clipRange = activeIdx >= 0
                                ? computeSentenceClipRange(
                                    timestamps: timestamps,
                                    index: activeIdx,
                                    trackDuration: trackDur,
                                  )
                                : null;
                            final meta =
                                _safeSourceMetadata(player, textProvider);

                            return Column(
                              children: [
                                Expanded(
                                  child: KaraokeTranscriptView(
                                    key: const ValueKey(
                                        'understand-karaoke-view'),
                                    lines: provider.lrcLines,
                                    currentLineIndex: provider.currentLineIndex,
                                    currentWordIndex: provider.currentWordIndex,
                                    wordsForLine: provider.wordsForLine,
                                    style: resolveUnderstandKaraokeStyle(
                                      karaoke.style,
                                      translationOverride:
                                          _understandTranslationOverride,
                                    ),
                                    autoFollow: _autoScroll,
                                    translationForLine: (line) =>
                                        resolveLrcTranslation(
                                      textProvider.lines,
                                      line.text,
                                    ),
                                    onLineTap: (line) {
                                      final tappedIdx =
                                          provider.lrcLines.indexOf(line);
                                      setState(() {
                                        if (tappedIdx >= 0) {
                                          _inspectedSyncLineIndex = tappedIdx;
                                        }
                                        _inspectorExpanded = true;
                                      });
                                      if (tappedIdx !=
                                          provider.currentLineIndex) {
                                        context
                                            .read<PlayerProvider>()
                                            .seek(line.timestamp);
                                      }
                                    },
                                    onLineLongPress: (line) =>
                                        _loopSentenceFromLrcLine(
                                      context,
                                      player,
                                      provider.lrcLines,
                                      line,
                                    ),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  child: (_inspectorExpanded &&
                                          activeIdx >= 0 &&
                                          clipRange != null)
                                      ? InlineSentenceInspector(
                                          maxHeight: inspectorMaxH,
                                          sentence: UnderstandInspectedSentence(
                                            index: activeIdx,
                                            totalCount:
                                                provider.lrcLines.length,
                                            text: provider
                                                .lrcLines[activeIdx].text,
                                            translation: resolveLrcTranslation(
                                              textProvider.lines,
                                              provider.lrcLines[activeIdx].text,
                                            ),
                                            audioPath: player.currentSongPath,
                                            audioStart: clipRange.start,
                                            audioEnd: clipRange.end,
                                            sourceTitle: meta.title,
                                            sourceRef: player.currentSongPath ??
                                                meta.sourceRef,
                                            sourceRefType:
                                                player.currentSongPath != null
                                                    ? 'audioClip'
                                                    : meta.sourceRefType,
                                            sourceLineIndex: activeIdx,
                                          ),
                                          onClose: () => setState(
                                            () => _inspectorExpanded = false,
                                          ),
                                          onPreviousSentence: activeIdx > 0
                                              ? () => setState(
                                                    () =>
                                                        _inspectedSyncLineIndex =
                                                            activeIdx - 1,
                                                  )
                                              : null,
                                          onNextSentence: activeIdx <
                                                  provider.lrcLines.length - 1
                                              ? () => setState(
                                                    () =>
                                                        _inspectedSyncLineIndex =
                                                            activeIdx + 1,
                                                  )
                                              : null,
                                          onPlaySentence: () {
                                            player.seek(clipRange.start);
                                            if (!player.isPlaying) {
                                              player.togglePlayPause();
                                            }
                                          },
                                          onOpenFullAiCoach: () =>
                                              openUnderstandAiCoach(
                                            context,
                                            focusLineIndex: activeIdx,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            _buildQuickControls(player, textProvider),
          ],
        );
      },
    );
  }

  List<UnderstandPlainSentence> _extractTextOnlySentences(
    TextProvider textProvider,
    UnderstandProvider understand,
  ) {
    if (textProvider.lines.isNotEmpty) {
      return buildUnderstandPlainSentences(
        rawLines: textProvider.lines.map((l) => l.content).toList(),
        translations: textProvider.lines.map((l) => l.translation).toList(),
      );
    }
    if (understand.lrcLines.isNotEmpty) {
      return buildUnderstandPlainSentences(
        rawLines: understand.lrcLines.map((l) => l.text).toList(),
      );
    }
    return const [];
  }

  String _resolveTextOnlySentence(
    PlayerProvider player,
    TextProvider textProvider,
    UnderstandProvider understand,
  ) {
    if (player.currentSongPath != null) return '';
    final sentences = _extractTextOnlySentences(textProvider, understand);
    if (sentences.isEmpty) return '';
    final safeIdx = _focusedTextLineIndex.clamp(0, sentences.length - 1);
    return sentences[safeIdx].text;
  }

  /// ADR-0069 (D4) · PLAN-063 (P1.3): Không gian học từ Văn bản độc lập
  /// (Text-only) — chạm từng câu để nghe TTS, hỏi AI Coach theo ngữ cảnh câu,
  /// hoặc chuyển thẳng sang Shadowing chấm điểm phát âm không cần tệp MP3.
  Widget _buildTextOnlySyncTab(
    BuildContext context,
    TextProvider textProvider,
    UnderstandProvider understand,
    ShadowingProvider shadowing,
  ) {
    final sentences = _extractTextOnlySentences(textProvider, understand);
    final activeIdx = sentences.isEmpty
        ? 0
        : _focusedTextLineIndex.clamp(0, sentences.length - 1);

    return Column(
      key: const Key('understand-text-only-view'),
      children: [
        Container(
          key: const Key('understand-text-only-banner'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: AppSurfaceTone.elevated,
            border: Border(
              bottom: BorderSide(color: AppColors.borderSubtle),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: 16,
                    color: AppColors.accentUnderstand,
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Đang học từ văn bản (chưa có âm thanh)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (sentences.isNotEmpty)
                    IconButton(
                      key: const Key('understand-text-only-toggle-inspector'),
                      tooltip: context.uiText('Giải phẫu câu'),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(
                          () => _inspectorExpanded = !_inspectorExpanded,
                        );
                      },
                      icon: Icon(
                        Icons.biotech_rounded,
                        size: 18,
                        color: _inspectorExpanded
                            ? AppColors.accentUnderstand
                            : Colors.white70,
                      ),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    key: const Key('understand-text-only-add-audio'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: AppColors.borderSubtle),
                      minimumSize: const Size(44, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.headphones_rounded, size: 16),
                    label: const Text(
                      'Thêm âm thanh',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _pickAudio(context);
                    },
                  ),
                  if (sentences.isNotEmpty)
                    FilledButton.tonalIcon(
                      key: const Key('understand-text-only-speak-current'),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            AppColors.accentUnderstand.withValues(alpha: 0.18),
                        foregroundColor: AppColors.accentUnderstand,
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.volume_up_rounded, size: 16),
                      label: const Text(
                        'Đọc câu đang chọn',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        final target = sentences[activeIdx];
                        textProvider.speak(
                          target.text,
                          lineIndex: target.sourceIndex,
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, textArea) {
              final bottomInset = _effectiveBottomSafeInset(context);
              final showInspector =
                  _inspectorExpanded && sentences.isNotEmpty;
              final inspectorMaxH = _inspectorMaxHeightFor(
                textArea.maxHeight - (showInspector ? bottomInset : 0),
              );

              return Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        14,
                        12,
                        14,
                        24 + (showInspector ? 0 : bottomInset),
                      ),
                      itemCount: sentences.length,
                      itemBuilder: (context, index) {
                        final sentence = sentences[index];
                        final isSelected = index == activeIdx;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isSelected
                                ? AppColors.accentUnderstand
                                    .withValues(alpha: 0.10)
                                : Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              key: ValueKey('understand-text-sentence-$index'),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _focusedTextLineIndex = index);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.accentUnderstand
                                            .withValues(alpha: 0.45)
                                        : AppColors.borderSubtle,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sentence.text,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        height: 1.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    if (sentence.translation != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        sentence.translation!,
                                        style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                    if (isSelected) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          _buildSentenceActionChip(
                                            chipKey: ValueKey(
                                              'understand-text-tts-$index',
                                            ),
                                            icon: Icons.volume_up_rounded,
                                            label: 'Nghe TTS',
                                            onTap: () => textProvider.speak(
                                              sentence.text,
                                              lineIndex: sentence.sourceIndex,
                                            ),
                                          ),
                                          _buildSentenceActionChip(
                                            chipKey: ValueKey(
                                              'understand-text-ai-$index',
                                            ),
                                            icon: Icons.psychology_alt_rounded,
                                            label: 'Hỏi AI',
                                            onTap: () => openUnderstandAiCoach(
                                              context,
                                              focusLineIndex: index,
                                            ),
                                          ),
                                          _buildSentenceActionChip(
                                            chipKey: ValueKey(
                                              'understand-text-shadow-$index',
                                            ),
                                            icon: Icons.mic_rounded,
                                            label: 'Shadowing',
                                            onTap: () {
                                              shadowing.setPracticeText(
                                                sentence.text,
                                              );
                                              _tabController.animateTo(1);
                                              _syncLearningModeToProvider();
                                            },
                                          ),
                                          _buildSentenceActionChip(
                                            chipKey: ValueKey(
                                              'understand-text-inspect-$index',
                                            ),
                                            icon: Icons.biotech_rounded,
                                            label: 'Giải phẫu câu',
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              setState(() {
                                                _focusedTextLineIndex = index;
                                                _inspectorExpanded = true;
                                              });
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: showInspector
                        ? Padding(
                            padding: EdgeInsets.only(bottom: bottomInset),
                            child: Builder(
                              builder: (context) {
                                final target = sentences[activeIdx];
                                final meta = _safeSourceMetadata(
                                  context.read<PlayerProvider>(),
                                  textProvider,
                                );
                                return InlineSentenceInspector(
                                  maxHeight: inspectorMaxH,
                                  sentence: UnderstandInspectedSentence(
                                    index: activeIdx,
                                    totalCount: sentences.length,
                                    text: target.text,
                                    translation: target.translation,
                                    sourceTitle: meta.title,
                                    sourceRef: meta.sourceRef,
                                    sourceRefType: meta.sourceRefType,
                                    sourceLineIndex: target.sourceIndex,
                                  ),
                                  onClose: () => setState(
                                    () => _inspectorExpanded = false,
                                  ),
                                  onPreviousSentence: activeIdx > 0
                                      ? () => setState(
                                            () => _focusedTextLineIndex =
                                                activeIdx - 1,
                                          )
                                      : null,
                                  onNextSentence: activeIdx <
                                          sentences.length - 1
                                      ? () => setState(
                                            () => _focusedTextLineIndex =
                                                activeIdx + 1,
                                          )
                                      : null,
                                  onPlaySentence: () => textProvider.speak(
                                    target.text,
                                    lineIndex: target.sourceIndex,
                                  ),
                                  onOpenFullAiCoach: () =>
                                      openUnderstandAiCoach(
                                    context,
                                    focusLineIndex: activeIdx,
                                  ),
                                );
                              },
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInspectorToolbarToggle({required Key toggleKey}) {
    return Material(
      color: _inspectorExpanded
          ? AppColors.accentUnderstand.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: toggleKey,
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _inspectorExpanded = !_inspectorExpanded);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.biotech_rounded,
                  size: 16,
                  color: _inspectorExpanded
                      ? AppColors.accentUnderstand
                      : Colors.white70,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Giải phẫu câu',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _inspectorExpanded ? Colors.white : Colors.white70,
                      fontSize: 12,
                      fontWeight: _inspectorExpanded
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnderstandTranslationToggle({
    required bool active,
    required VoidCallback onToggle,
  }) {
    return Material(
      color: active
          ? AppColors.accentUnderstand.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('understand-toggle-translation'),
        borderRadius: BorderRadius.circular(18),
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.translate_rounded,
                  size: 15,
                  color: active ? AppColors.accentUnderstand : Colors.white70,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Bản dịch',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? Colors.white : Colors.white70,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Đọc metadata nguồn an toàn kể cả với test stub dùng `implements TextProvider`.
  ({String? title, String? sourceRef, String? sourceRefType})
      _safeSourceMetadata(
    PlayerProvider player,
    TextProvider textProvider,
  ) {
    String? title;
    String? sourceRef;
    String? sourceRefType;
    try {
      title = player.currentSongTitle;
    } catch (_) {}
    try {
      title ??= textProvider.currentDocument?.title;
    } catch (_) {}
    try {
      sourceRef = textProvider.contextSourceRefForLine(textProvider.currentLineIndex);
    } catch (_) {}
    try {
      sourceRefType = textProvider.currentContextSourceRefType;
    } catch (_) {}
    return (title: title, sourceRef: sourceRef, sourceRefType: sourceRefType);
  }

  Widget _buildSentenceActionChip({
    required Key chipKey,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppSurfaceTone.elevated,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: chipKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: AppColors.accentUnderstand),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// ADR-0069 (D4, D5) — khép kín ngõ cụt khi người học mở Audio-only (chưa có
  /// văn bản) hoặc mở tệp văn bản thuần kèm âm thanh nhưng chưa có mốc LRC:
  /// cho phép tạo/sửa LRC trực tiếp hoặc nạp văn bản ngay tại Tab Hiểu.
  Widget _buildMissingLrcState(
    BuildContext context,
    TextProvider textProvider,
  ) {
    final plainLines = textProvider.lines
        .where((line) => line.content.trim().isNotEmpty)
        .toList();
    final isAudioOnly = plainLines.isEmpty;

    return ListView(
      key: const Key('understand-missing-lrc-view'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          key: isAudioOnly ? const Key('understand-audio-only-cta') : null,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppSurfaceTone.elevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
                    color: AppColors.accentUnderstand,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAudioOnly
                          ? 'Đã mở âm thanh — chưa có văn bản'
                          : 'Văn bản chưa có mốc thời gian (LRC)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                isAudioOnly
                    ? 'Tạo phụ đề tự động bằng AI hoặc nạp tệp văn bản để đồng bộ từng câu ngay tại đây'
                    : 'Tạo lời thoại tự động để đồng bộ từng câu với âm thanh ngay tại đây',
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              const GenerateLrcButton(),
              if (isAudioOnly) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('understand-audio-only-add-text'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: AppColors.borderSubtle),
                      minimumSize: const Size(44, 42),
                    ),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text(
                      'Thêm văn bản',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _pickText(context);
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const LrcEditorPanel(
                initiallyExpanded: false,
                title: 'Sửa Lời Thoại (LRC)',
              ),
            ],
          ),
        ),
        if (plainLines.isNotEmpty) ...[
          const SizedBox(height: 16),
          for (final line in plainLines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.content,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                    if ((line.translation ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        line.translation!,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  void _loopSentenceFromLrcLine(
    BuildContext context,
    PlayerProvider player,
    List<LrcLine> lines,
    LrcLine line,
  ) {
    final idx = lines.indexOf(line);
    final range = computeSentenceClipRange(
      timestamps: lines.map((l) => l.timestamp).toList(growable: false),
      index: idx >= 0 ? idx : 0,
      trackDuration:
          player.state.duration > Duration.zero ? player.state.duration : null,
    );

    HapticFeedback.mediumImpact();
    player.setLoop(
      range.start,
      range.end,
      repeatCount: player.maxLoopCount,
      gapSeconds: player.gapDuration,
      startImmediately: true,
    );

    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Text(context.uiText('Đã lặp câu đã chọn')),
      ),
    );
  }

  /// ADR-0069 (D1) — Thanh Đáy 5 Điểm Chạm Vàng tĩnh (không cuộn ngang),
  /// đồng nhất chuẩn Apple HIG với Tab Nghe (ADR-0055): mọi vùng chạm >= 44pt.
  Widget _buildQuickControls(PlayerProvider player, TextProvider textProvider) {
    final hasPendingA = !player.isLooping && player.pendingLoopA != null;
    final bottomInset = _effectiveBottomSafeInset(context);

    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, 6, 4, 6 + bottomInset),
        child: Row(
          key: const Key('understand-studio-5slot-bar'),
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Slot 1: Tua lùi 10 giây
              IconButton(
                key: const Key('understand-studio-replay10'),
                tooltip: context.uiText('Tua lùi 10 giây'),
                icon: const Icon(Icons.replay_10_rounded),
                color: Colors.white70,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => player.replay10(),
              ),
              // Slot 2: Phát / Tạm dừng (trọng tâm thị giác duy nhất)
              Container(
                decoration: BoxDecoration(
                  color: AppColors.accentUnderstand.withValues(alpha: 0.20),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  key: const Key('understand-studio-play-pause'),
                  tooltip: context.uiText(
                    player.isPlaying ? 'Tạm dừng' : 'Phát',
                  ),
                  icon: Icon(
                    player.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  color: AppColors.accentUnderstand,
                  iconSize: 28,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => player.togglePlayPause(),
                ),
              ),
              // Slot 3: Tua tới 10 giây
              IconButton(
                key: const Key('understand-studio-forward10'),
                tooltip: context.uiText('Tua tới 10 giây'),
                icon: const Icon(Icons.forward_10_rounded),
                color: Colors.white70,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => player.forward10(),
              ),
              // Slot 4: Lặp A–B (chạm: đặt A -> đặt B -> mở sheet; giữ: xóa/hướng dẫn)
              Flexible(
                child: Tooltip(
                  message: context.uiText(
                    player.isLooping
                        ? 'Chạm tinh chỉnh · Nhấn giữ để tắt lặp'
                        : hasPendingA
                            ? 'Chạm để đặt điểm B'
                            : 'Đặt lặp A–B (nhấn giữ xem hướng dẫn)',
                  ),
                  child: GestureDetector(
                    key: const Key('understand-studio-ab-loop'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (player.isLooping) {
                        showLoopControlSheet(context, player);
                      } else if (player.pendingLoopA != null) {
                        HapticFeedback.mediumImpact();
                        player.setLoopPointB(player.state.position);
                      } else {
                        HapticFeedback.selectionClick();
                        player.setLoopPointA(player.state.position);
                      }
                    },
                    onLongPress: () {
                      HapticFeedback.mediumImpact();
                      if (player.isLooping || player.pendingLoopA != null) {
                        player.clearLoopPoints();
                      } else {
                        _showSetLoopGuide(context);
                      }
                    },
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: player.isLooping
                                ? AppColors.success.withValues(alpha: 0.18)
                                : hasPendingA
                                    ? AppColors.accentUnderstand
                                        .withValues(alpha: 0.18)
                                    : Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: player.isLooping
                                  ? AppColors.success
                                      .withValues(alpha: 0.45)
                                  : hasPendingA
                                      ? AppColors.accentUnderstand
                                          .withValues(alpha: 0.45)
                                      : AppColors.borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.repeat_rounded,
                                size: 15,
                                color: player.isLooping
                                    ? const Color(0xFF66BB6A)
                                    : hasPendingA
                                        ? AppColors.accentUnderstand
                                        : Colors.white70,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  player.isLooping
                                      ? context.uiText('${player.loopCount}x')
                                      : hasPendingA
                                          ? 'A → B'
                                          : 'A–B',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: player.isLooping
                                        ? const Color(0xFF66BB6A)
                                        : hasPendingA
                                            ? AppColors.accentUnderstand
                                            : Colors.white70,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Slot 5: Tốc độ phát
              Flexible(
                child: SpeedChip(
                  speed: player.state.speed,
                  onTap: () => showSpeedControlSheet(context, player),
                ),
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildShadowingTab(
    PlayerProvider player,
    TextProvider textProvider,
    ShadowingProvider shadowing,
    UnderstandProvider understand,
  ) {
    final hasAudio = player.currentSongPath != null;
    final suggestions = hasAudio
        ? _shadowingSuggestions(player, textProvider, understand)
        : const <AbSuggestion>[];
    if (hasAudio) {
      _scheduleShadowingSync(shadowing, player, suggestions);
    }
    final selected = hasAudio ? shadowing.selectedSentence : null;
    final loopText = selected?.text ??
        _resolveTextOnlySentence(player, textProvider, understand);
    final isTextOnly = !hasAudio && loopText.isNotEmpty;
    final hasLoop =
        (player.loopStart != null && player.loopEnd != null) || isTextOnly;
    final bottomInset = _effectiveBottomSafeInset(context);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + bottomInset),
      child: Column(
        children: [
          if (isTextOnly) ...[
            _buildTextOnlyShadowingPicker(textProvider, understand, shadowing),
            const SizedBox(height: 16),
          ] else if (suggestions.isNotEmpty) ...[
            ShadowingSentencePicker(
              suggestions: suggestions,
              selectedIndex: shadowing.selectedSentenceIndex,
              onSelected: (s) {
                player.setLoop(
                  s.start,
                  s.end,
                  repeatCount: player.maxLoopCount,
                  gapSeconds: player.gapDuration,
                  startImmediately: false,
                );
                shadowing.selectSentence(s.index);
              },
              onUseCurrent: () {
                final hit = suggestions.where(
                  (s) => s.start <= player.state.position && s.end > player.state.position,
                ).firstOrNull;
                if (hit != null) {
                  player.setLoop(hit.start, hit.end,
                      repeatCount: player.maxLoopCount,
                      gapSeconds: player.gapDuration,
                      startImmediately: false);
                  shadowing.selectSentence(hit.index);
                }
              },
            ),
            const SizedBox(height: 16),
          ],
          if (!hasLoop)
            _buildShadowingGuide(player)
          else ...[
          _buildLoopInfoCard(player, shadowing, loopText),
          const SizedBox(height: 24),
          _buildControlButtons(player, textProvider, shadowing, loopText),
          if (shadowing.analysisError != null) ...[
            const SizedBox(height: 12),
            ShadowingAnalysisNotice(code: shadowing.analysisError!),
          ],
          if (shadowing.userRecordingPath != null &&
              (shadowing.state == ShadowingState.idle ||
                  shadowing.state == ShadowingState.showingResults)) ...[
            const SizedBox(height: 12),
            ShadowingButton(
              icon: Icons.play_circle_outline,
              label: 'Nghe lại bản ghi',
              color: Colors.green,
              enabled: true,
              onTap: () => shadowing.playUserRecording(),
              fullWidth: true,
            ),
          ],
          if (shadowing.state == ShadowingState.analyzing) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppSurfaceTone.elevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Column(
                children: [
                  CircularProgressIndicator(color: AppColors.accentUnderstand),
                  SizedBox(height: 16),
                  Text(
                    'Đang phân tích phát âm...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
          if (shadowing.state == ShadowingState.showingResults &&
              shadowing.currentResult != null) ...[
            const SizedBox(height: 24),
            PronunciationResultView(
              result: shadowing.currentResult!,
              onTryAgain: () => shadowing.reset(),
              onPlayRecording: shadowing.userRecordingPath != null
                  ? () => shadowing.playUserRecording()
                  : null,
            ),
          ],
          if (loopText.isEmpty) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber, color: Colors.orange, size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Không tìm thấy văn bản cho đoạn lặp này.\n'
                      'Hãy đồng bộ văn bản với âm thanh trong tab Đồng bộ.',
                      style: TextStyle(color: Colors.orange, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ],
          const SizedBox(height: 24),
          _buildShadowingSettings(shadowing),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildLoopInfoCard(
    PlayerProvider player,
    ShadowingProvider shadowing,
    String loopText,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accentUnderstand.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.repeat_rounded,
                color: AppColors.accentUnderstand,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Đoạn luyện tập',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.accentUnderstand,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getStateColor(shadowing.state).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _getStateLabel(shadowing.state),
                  style: TextStyle(
                    color: _getStateColor(shadowing.state),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (loopText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                loopText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ProgressItem(
                  label: 'Lần lặp',
                  current: shadowing.completedRepetitions,
                  target: shadowing.repeatCount,
                  color: AppColors.accentUnderstand,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ProgressItem(
                  label: 'Tốc độ',
                  value: '${shadowing.playbackSpeed.toStringAsFixed(1)}x',
                  color: Colors.orange,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ProgressItem(
                  label: 'Điểm',
                  value: '${(shadowing.similarityScore * 100).toInt()}%',
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextOnlyShadowingPicker(
    TextProvider textProvider,
    UnderstandProvider understand,
    ShadowingProvider shadowing,
  ) {
    final sentences = _extractTextOnlySentences(textProvider, understand);
    final activeIdx = sentences.isEmpty
        ? 0
        : _focusedTextLineIndex.clamp(0, sentences.length - 1);

    return Container(
      key: const Key('understand-text-only-shadowing-picker'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.record_voice_over_rounded,
                size: 16,
                color: AppColors.accentUnderstand,
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Chọn câu văn bản để luyện phát âm (mẫu TTS)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: sentences.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final item = sentences[idx];
                final selected = idx == activeIdx;
                return Material(
                  color: selected
                      ? AppColors.accentUnderstand.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: ValueKey('understand-text-shadow-pick-$idx'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _focusedTextLineIndex = idx);
                      shadowing.setPracticeText(item.text);
                    },
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 40),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButtons(
    PlayerProvider player,
    TextProvider textProvider,
    ShadowingProvider shadowing,
    String loopText,
  ) {
    final isTextOnly = player.currentSongPath == null;
    return Row(
      children: [
        Expanded(
          child: ShadowingButton(
            icon: shadowing.isPlaying ? Icons.stop : Icons.headphones,
            label: shadowing.isPlaying ? 'Dừng phát' : 'Nghe mẫu',
            color: Colors.blue,
            enabled: shadowing.state == ShadowingState.idle ||
                shadowing.state == ShadowingState.showingResults ||
                shadowing.state == ShadowingState.playingOriginal,
            onTap: () {
              if (shadowing.isPlaying) {
                shadowing.stopPlayback();
              } else if (isTextOnly) {
                textProvider.speak(loopText);
              } else {
                final index = shadowing.selectedSentenceIndex;
                if (index >= 0) {
                  shadowing.speakSentence(index);
                } else {
                  shadowing.playOriginal();
                }
              }
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ShadowingButton(
            icon: shadowing.isRecording
                ? Icons.stop
                : shadowing.state == ShadowingState.countdown
                    ? Icons.close
                    : Icons.mic,
            label: shadowing.isRecording
                ? 'Dừng (${_formatDuration(shadowing.recordingDuration)})'
                : shadowing.state == ShadowingState.countdown
                    ? 'Hủy chuẩn bị'
                    : 'Ghi âm',
            color: shadowing.isRecording
                ? Colors.red
                : AppColors.accentUnderstand,
            enabled: shadowing.state == ShadowingState.idle ||
                shadowing.state == ShadowingState.showingResults ||
                shadowing.state == ShadowingState.countdown ||
                shadowing.isRecording,
            onTap: () {
              if (shadowing.isRecording) {
                shadowing.stopRecording();
              } else if (shadowing.state == ShadowingState.countdown) {
                shadowing.reset();
              } else {
                shadowing.startShadowing(loopText);
              }
            },
          ),
        ),
      ],
    );
  }

  Color _getStateColor(ShadowingState state) {
    switch (state) {
      case ShadowingState.idle:
        return Colors.grey;
      case ShadowingState.playingOriginal:
        return Colors.blue;
      case ShadowingState.countdown:
        return Colors.orange;
      case ShadowingState.recording:
        return Colors.red;
      case ShadowingState.analyzing:
        return AppColors.accentUnderstand;
      case ShadowingState.showingResults:
        return Colors.green;
    }
  }

  String _getStateLabel(ShadowingState state) {
    switch (state) {
      case ShadowingState.idle:
        return 'Sẵn sàng';
      case ShadowingState.playingOriginal:
        return '▶ Đang phát';
      case ShadowingState.countdown:
        return 'Đang chuẩn bị';
      case ShadowingState.recording:
        return '● Ghi âm';
      case ShadowingState.analyzing:
        return '🔍 Phân tích';
      case ShadowingState.showingResults:
        return '✅ Kết quả';
    }
  }

  Widget _buildShadowingGuide(PlayerProvider player) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.accentUnderstand.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.repeat_rounded,
                size: 48,
                color: AppColors.accentUnderstand,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Chọn đoạn để luyện Shadowing',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Nhấn giữ câu trong tab "Đồng bộ"\nhoặc chạm nút A–B trên thanh phát',
              style: TextStyle(color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                _tabController.animateTo(0);
                widget.onModeChanged?.call(UnderstandLearningMode.sync);
              },
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Về tab Đồng bộ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentUnderstand,
                foregroundColor: Colors.black87,
                minimumSize: const Size(0, 44),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShadowingSettings(ShadowingProvider shadowing) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cài đặt luyện tập',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.repeat_rounded,
                    size: 18,
                    color: AppColors.accentUnderstand,
                  ),
                  SizedBox(width: 8),
                  Text('Số lần lặp:', style: TextStyle(color: Colors.grey)),
                ],
              ),
              for (var i = 0; i < 5; i++)
                Builder(
                  builder: (context) {
                    final count = i + 1;
                    final selected = shadowing.repeatCount == count;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => shadowing.setRepeatCount(count),
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 44, minHeight: 44),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.accentUnderstand
                                : Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? AppColors.accentUnderstand
                                  : AppColors.borderSubtle,
                            ),
                          ),
                          child: Text(
                            context.uiText('$count'),
                            style: TextStyle(
                              color: selected ? Colors.black87 : Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.speed, size: 18, color: Colors.orange),
              const SizedBox(width: 8),
              const Text('Tốc độ:', style: TextStyle(color: Colors.grey)),
              Expanded(
                child: Slider(
                  value: shadowing.playbackSpeed,
                  min: 0.5,
                  max: 1.5,
                  divisions: 10,
                  activeColor: Colors.orange,
                  onChanged: (value) => shadowing.setPlaybackSpeed(value),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.uiText('${shadowing.playbackSpeed.toStringAsFixed(1)}x'),
                  style: const TextStyle(
                    color: Colors.orange,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showSetLoopGuide(BuildContext context) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.loop, color: AppColors.success),
                  SizedBox(width: 8),
                  Text(
                    'Cách đặt lặp A–B',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const GuideStep(
                number: '1',
                text: 'Nhấn giữ câu muốn lặp',
                icon: Icons.touch_app,
              ),
              const SizedBox(height: 12),
              const GuideStep(
                number: '2',
                text: 'Hoặc chạm nút A–B trên thanh phát',
                icon: Icons.repeat,
              ),
              const SizedBox(height: 12),
              const GuideStep(
                number: '3',
                text: 'Điều chỉnh vùng lặp trên sóng âm',
                icon: Icons.tune,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: AppColors.glassDeep,
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: const Text('Đã hiểu'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
