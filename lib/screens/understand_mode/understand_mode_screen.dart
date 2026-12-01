// lib/screens/understand_mode/understand_mode_screen.dart
// in4up - Chế độ HIỂU (Fixed version)

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import 'package:in4up/core/theme/app_colors.dart';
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
import 'services/lrc_translation_resolver.dart';
import 'sheets/loop_control_sheet.dart';
import 'sheets/speed_control_sheet.dart';
import 'widgets/auto_scroll_button.dart';
import 'widgets/guide_step.dart';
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

        if (!hasAudio || !hasText) {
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
                  _buildSyncTab(player, textProvider), // ← ĐÚNG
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

  Widget _buildGuideState(BuildContext context, bool hasAudio, bool hasText) {
    // ★ FIX: Bọc SingleChildScrollView để tránh sọc vàng đen khi mở MiniPlayer hoặc STT
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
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
                  color: const Color(0xFF6C63FF),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  width: 40,
                  height: 2,
                  color: hasAudio && hasText
                      ? const Color(0xFFFFB300)
                      : Colors.grey[700],
                ),
                StatusCircle(
                  icon: Icons.menu_book,
                  label: 'Text',
                  isReady: hasText,
                  color: const Color(0xFF2196F3),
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
                          ? 'Cần thêm audio'
                          : 'Cần cả audio và text',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Chế độ Hiểu kết hợp audio với text để học hiệu quả',
              style: TextStyle(color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            if (!hasAudio)
              QuickButton(
                icon: Icons.headphones,
                label: 'Thêm Audio',
                color: const Color(0xFF6C63FF),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  _pickAudio(context);
                },
              ),
            if (!hasText) ...[
              if (!hasAudio) const SizedBox(height: 12),
              QuickButton(
                icon: Icons.menu_book,
                label: 'Thêm Text',
                color: const Color(0xFF2196F3),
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
      ),
    );
  }

  Widget _buildCompactTabs() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: const Color(0xFFFFB300),
        indicatorWeight: 3,
        labelColor: const Color(0xFFFFB300),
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
    return Column(
      children: [
        Container(
          height: 120,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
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
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                    Expanded(
                      child: Slider(
                        value: player.state.duration.inMilliseconds > 0
                            ? (player.state.position.inMilliseconds /
                                    player.state.duration.inMilliseconds)
                                .clamp(0.0, 1.0) // ← THÊM
                            : 0.0,
                        min: 0.0,
                        max: 1.0,
                        onChanged: (value) => player.seekToPercent(value),
                        activeColor: const Color(0xFFFFB300),
                        inactiveColor: Colors.white12,
                      ),
                    ),
                    Text(
                      _formatDuration(player.state.duration),
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white70),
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
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.tune, color: Colors.grey, size: 20),
                    tooltip: context.uiText('Tuỳ chỉnh karaoke'),
                    onPressed: () => KaraokeSettingsSheet.show(context),
                  ),
                  AutoScrollButton(
                    isActive: _autoScroll,
                    onToggle: () => setState(() => _autoScroll = !_autoScroll),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              Expanded(
                child: Consumer2<UnderstandProvider, KaraokeSettingsProvider>(
                  builder: (context, provider, karaoke, _) {
                    if (provider.lrcLines.isEmpty) {
                      return const Center(
                        child: Text(
                          'Chưa có nội dung\nHãy tạo LRC từ Tab Nghe',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }
                    return KaraokeTranscriptView(
                      key: const ValueKey('understand-karaoke-view'),
                      lines: provider.lrcLines,
                      currentLineIndex: provider.currentLineIndex,
                      currentWordIndex: provider.currentWordIndex,
                      wordsForLine: provider.wordsForLine,
                      style: karaoke.style,
                      autoFollow: _autoScroll,
                      translationForLine: (line) => resolveLrcTranslation(
                        textProvider.lines,
                        line.text,
                      ),
                      onLineTap: (line) =>
                          context.read<PlayerProvider>().seek(line.timestamp),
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
  }

  Widget _buildQuickControls(PlayerProvider player, TextProvider textProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.replay_10),
              color: Colors.white70,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              onPressed: () => player.replay10(),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Color(0xFFFFB300).withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(player.isPlaying ? Icons.pause : Icons.play_arrow),
                color: const Color(0xFFFFB300),
                iconSize: 26,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => player.togglePlayPause(),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.forward_10),
              color: Colors.white70,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              onPressed: () => player.forward10(),
            ),
            const SizedBox(width: 12),
            if (player.isLooping)
              GestureDetector(
                onTap: () => showLoopControlSheet(context, player),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Color(0xFF4CAF50).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Color(0xFF4CAF50).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.loop, size: 14, color: Color(0xFF4CAF50)),
                      const SizedBox(width: 3),
                      Text(
                        context.uiText('${player.loopCount}x'),
                        style: const TextStyle(
                          color: Color(0xFF4CAF50),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => player.clearLoop(),
                        child: const Icon(
                          Icons.close,
                          size: 12,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _showSetLoopGuide(context),
                icon: const Icon(Icons.loop, size: 16),
                label: const Text('Loop', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey,
                  side: BorderSide(color: Colors.grey[700]!),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: const Size(0, 32),
                ),
              ),
            const SizedBox(width: 12),
            SpeedChip(
              speed: player.state.speed,
              onTap: () => showSpeedControlSheet(context, player),
            ),
            const SizedBox(width: 12),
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
    final suggestions = _shadowingSuggestions(player, textProvider, understand);
    _scheduleShadowingSync(shadowing, player, suggestions);
    final selected = shadowing.selectedSentence;
    final loopText = selected?.text ?? '';
    final hasLoop = player.loopStart != null && player.loopEnd != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (suggestions.isNotEmpty) ...[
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
          _buildControlButtons(player, shadowing, loopText),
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
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  CircularProgressIndicator(color: Color(0xFF9C27B0)),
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
                      'Không tìm thấy text cho đoạn loop này.\n'
                      'Hãy đồng bộ text với audio trong tab Đồng bộ.',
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
        gradient: LinearGradient(
          colors: [
            Color(0xFF9C27B0).withValues(alpha: 0.2),
            Color(0xFF9C27B0).withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Color(0xFF9C27B0).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.repeat, color: Color(0xFF9C27B0), size: 20),
              const SizedBox(width: 8),
              const Text(
                'Đoạn luyện tập',
                style: TextStyle(
                  color: Color(0xFF9C27B0),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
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
                  color: const Color(0xFF9C27B0),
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

  Widget _buildControlButtons(
    PlayerProvider player,
    ShadowingProvider shadowing,
    String loopText,
  ) {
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
            color: shadowing.isRecording ? Colors.red : const Color(0xFF9C27B0),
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
        return const Color(0xFF9C27B0);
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
                color: Color(0xFF9C27B0).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.repeat,
                size: 48,
                color: Color(0xFF9C27B0),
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
              'Long press vào câu trong tab "Đồng bộ"\nhoặc dùng nút Set Loop',
              style: TextStyle(color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                _tabController.animateTo(0);
              },
              icon: const Icon(Icons.arrow_back),
              label: const Text('Về tab Đồng bộ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9C27B0),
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
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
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
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.repeat, size: 18, color: Color(0xFF9C27B0)),
              const SizedBox(width: 8),
              const Text('Số lần lặp:', style: TextStyle(color: Colors.grey)),
              const Spacer(),
              ...List.generate(5, (i) {
                final count = i + 1;
                return GestureDetector(
                  onTap: () => shadowing.setRepeatCount(count),
                  child: Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: shadowing.repeatCount == count
                          ? const Color(0xFF9C27B0)
                          : Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      context.uiText('$count'),
                      style: TextStyle(
                        color: shadowing.repeatCount == count
                            ? Colors.white
                            : Colors.grey,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              }),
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
      backgroundColor: AppColors.surfaceModal,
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
                Icon(Icons.loop, color: Color(0xFF4CAF50)),
                SizedBox(width: 8),
                Text(
                  'Cách set A-B Loop',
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
              text: 'Long press vào câu muốn lặp',
              icon: Icons.touch_app,
            ),
            const SizedBox(height: 12),
            const GuideStep(
              number: '2',
              text: 'Hoặc dùng nút A-B trong player',
              icon: Icons.repeat,
            ),
            const SizedBox(height: 12),
            const GuideStep(
              number: '3',
              text: 'Điều chỉnh vùng loop trên waveform',
              icon: Icons.tune,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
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
