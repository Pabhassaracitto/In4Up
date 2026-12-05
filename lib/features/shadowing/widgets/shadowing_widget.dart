// NEW - UI shadowing
import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:in4up_stt/stt_lrc_converter.dart' show LrcLine;

import '../../../providers/player_provider.dart';
import '../../../providers/text_provider.dart';
import '../../../screens/understand_mode/understand_provider.dart';
import '../../shadowing/models/shadowing_result.dart';
import '../providers/shadowing_provider.dart';
import '../services/lrc_ab_suggestions.dart';
import 'pronunciation_diff_view.dart';
import 'shadowing_analysis_notice.dart';
import 'shadowing_prompt_card.dart';
import 'shadowing_sentence_picker.dart';
import 'waveform_comparison_painter.dart';
import 'word_feedback_view.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../core/theme/app_colors.dart';
/// Widget chính cho Shadowing Mode
class ShadowingWidget extends StatefulWidget {
  const ShadowingWidget({super.key});

  @override
  State<ShadowingWidget> createState() => _ShadowingWidgetState();
}

class _ShadowingWidgetState extends State<ShadowingWidget>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _revealController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _revealAnimation;

  // SHADOW-FILE-001 — gợi ý AB theo câu: nguồn LRC trong UnderstandProvider
  // (đã nạp ở tab Nghe/Hiểu) hoặc lazy-load từ cache LRC theo file đang phát.
  List<LrcLine> _cachedLrcLines = const [];
  String? _lrcFetchedForPath;
  bool _sentenceSyncScheduled = false;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _revealAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _revealController, curve: Curves.easeOutCubic),
    );
  }

  /// Lazy-load LRC từ cache (SourceArtifactStore) khi UnderstandProvider
  /// chưa có lời — để gợi ý AB theo câu vẫn hoạt động kể cả khi user chưa
  /// từng mở panel lời ở tab Nghe. Fire-and-forget, chạy đúng 1 lần / bài.
  void _maybeLoadCachedSuggestions(PlayerProvider player) {
    final path = player.currentSongPath;
    if (path == null || path == _lrcFetchedForPath) return;
    _lrcFetchedForPath = path;
    setState(() => _cachedLrcLines = const []);
    () async {
      try {
        final hit = await player.peekCachedLrc(path: path);
        if (hit == null) return;
        final lines = await player.parseLrcFile(hit.lrcPath);
        if (!mounted) return;
        // Audio có thể đã đổi trong lúc parse — chỉ áp dụng đúng bài.
        if (player.currentSongPath != path) return;
        setState(() => _cachedLrcLines = lines);
      } catch (_) {
        // Không có LRC cache → không gợi ý, không lỗi.
      }
    }();
  }

  void _scheduleSentenceSync(
    PlayerProvider player,
    UnderstandProvider understand,
    ShadowingProvider shadowing,
    List<AbSuggestion> suggestions,
    Duration? trackDuration,
  ) {
    if (_sentenceSyncScheduled) return;
    _sentenceSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sentenceSyncScheduled = false;
      if (!mounted) return;
      if (understand.lrcLines.isEmpty) _maybeLoadCachedSuggestions(player);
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

  @override
  void dispose() {
    _pulseController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<ShadowingProvider, PlayerProvider, UnderstandProvider>(
      builder: (context, shadowing, player, understand, child) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF1A237E).withValues(alpha: 0.3),
                const Color(0xFF0D1B2A),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: TabPalette.listen.color.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              _buildHeader(shadowing),

              const SizedBox(height: 16),

              // Main content based on state
              _buildStateContent(shadowing, player, understand),

              const SizedBox(height: 16),

              // Actions
              _buildActions(shadowing, player),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(ShadowingProvider shadowing) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: TabPalette.listen.color.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.mic,
            color: TabPalette.listen.color,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Shadowing Mode',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                _getStateDescription(shadowing.state),
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (shadowing.sessionResults.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              context.uiText('${shadowing.sessionResults.length} lần'),
              style: const TextStyle(
                color: Colors.green,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStateContent(ShadowingProvider shadowing, PlayerProvider player,
      UnderstandProvider understand) {
    switch (shadowing.state) {
      case ShadowingState.idle:
        return _buildIdleState(shadowing, player, understand);
      case ShadowingState.playingOriginal:
        return _withPrompt(
          shadowing,
          _buildWaitingState(shadowing), // Đang nghe mẫu
          caption: 'Nghe và nhẩm theo câu này',
        );
      case ShadowingState.countdown:
        return _withPrompt(
          shadowing,
          _buildCountdownState(shadowing),
          caption: 'Chuẩn bị đọc câu này',
        );
      case ShadowingState.recording:
        return _withPrompt(
          shadowing,
          _buildRecordingState(shadowing),
          caption: 'Đọc to, rõ theo câu này',
          active: true,
        );
      case ShadowingState.analyzing:
        return _withPrompt(
          shadowing,
          _buildProcessingState(),
          caption: 'Câu bạn vừa đọc',
        );
      case ShadowingState.showingResults:
        return _buildResultState(shadowing);
    }
    //return const SizedBox.shrink();
  }

  /// PRON-SHADOW-UX-001: câu mẫu KHÔNG bị ẩn khi nghe mẫu/ghi âm/chấm — người
  /// học shadowing cần nhìn chữ để đọc theo (tab Hiểu vốn đã giữ chữ).
  Widget _withPrompt(
    ShadowingProvider shadowing,
    Widget child, {
    required String caption,
    bool active = false,
  }) {
    final text = shadowing.practiceText;
    if (text.trim().isEmpty) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ShadowingPromptCard(text: text, caption: caption, active: active),
        child,
      ],
    );
  }

  // ────────────────────────────────────────────────────────────
  // SHADOW-FILE-001 — Idle: luyện được NGAY cả khi chưa có A-B.
  //  - Chưa có A-B: "Nghe mẫu/Ghi âm" chạy TOÀN TRACK.
  //  - Có LRC: gợi ý A-B từng câu (user chọn 1 chạm, vẫn chỉnh tay được).
  //  - Chỉnh tay A-B ngay trong tab Nói (không phải quay tab Nghe).
  // ────────────────────────────────────────────────────────────
  Widget _buildIdleState(ShadowingProvider shadowing, PlayerProvider player,
      UnderstandProvider understand) {
    final hasAudio = player.currentSongPath != null;
    final hasLoop = player.loopStart != null && player.loopEnd != null;
    final trackDuration =
        player.state.duration > Duration.zero ? player.state.duration : null;

    final lrcLines = understand.lrcLines.isNotEmpty
        ? understand.lrcLines
        : _cachedLrcLines;
    final suggestions = lrcLines.isEmpty
        ? const <AbSuggestion>[]
        : LrcAbSuggestions.buildSentenceSuggestions(
            lines: lrcLines,
            trackDuration: trackDuration,
          );
    _scheduleSentenceSync(
      player, understand, shadowing, suggestions, trackDuration,
    );

    final missingSource =
        player.lastLoadError == AudioLoadErrorKind.missingFile ||
            shadowing.sourceError != null;

    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            Icons.record_voice_over,
            size: 44,
            color: Colors.grey[600],
          ),
          const SizedBox(height: 12),
          Text(
            hasLoop
                ? 'Sẵn sàng luyện shadowing'
                : 'Luyện cả bài hoặc chọn câu từ gợi ý — không cần đặt A-B trước.',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),

          // Banner ENOENT — hướng dẫn chọn lại file, không crash.
          if (missingSource) ...[
            const SizedBox(height: 12),
            _buildMissingSourceBanner(context),
          ],
          if (shadowing.analysisError != null) ...[
            const SizedBox(height: 12),
            ShadowingAnalysisNotice(code: shadowing.analysisError!),
          ],

          // Vùng đang luyện: đoạn A-B hoặc toàn bài.
          if (hasAudio && !missingSource) ...[
            const SizedBox(height: 12),
            if (hasLoop)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.uiText('${_formatDuration(player.loopStart!)} → ${_formatDuration(player.loopEnd!)}'),
                  style: const TextStyle(
                    color: Colors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.categoryPhoneme.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  trackDuration != null
                      ? context.uiText('Cả bài') +
                          ' · ${_formatDuration(trackDuration)}'
                      : context.uiText('Cả bài'),
                  style: const TextStyle(
                    color: Color(0xFFCE93D8),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],

          // Gợi ý A-B theo câu (từ LRC) — user vẫn chỉnh tay được.
          if (hasAudio && suggestions.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSuggestionSection(
              suggestions: suggestions,
              lrcLines: lrcLines,
              trackDuration: trackDuration,
              shadowing: shadowing,
              player: player,
            ),
          ],

          // Câu đang luyện hiển thị ĐỦ chữ (picker chỉ 1 dòng, bị cắt).
          if (hasAudio && shadowing.practiceText.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            ShadowingPromptCard(
              text: shadowing.practiceText,
              caption: 'Câu đang luyện',
            ),
          ],

          // Chỉnh tay đoạn A-B ngay trong tab Nói.
          if (hasAudio && hasLoop) ...[
            const SizedBox(height: 14),
            _buildAbEditor(shadowing: shadowing, player: player),
          ],

          if (!hasAudio) ...[
            const SizedBox(height: 12),
            Text(
              'Chọn audio ở tab Nghe hoặc Thư viện để bắt đầu.',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMissingSourceBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Colors.orange, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText(
                'File âm thanh không còn tồn tại — hệ thống có thể đã dọn cache. Hãy chọn lại file ở tab Nghe (file sẽ được lưu vào thư viện của app để không bị mất nữa).',
              ),
              style: const TextStyle(
                  color: Colors.orange, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ── Gợi ý AB theo câu: cùng widget với tab Hiểu (PSRC-228). ──
  Widget _buildSuggestionSection({
    required List<AbSuggestion> suggestions,
    required List<LrcLine> lrcLines,
    required Duration? trackDuration,
    required ShadowingProvider shadowing,
    required PlayerProvider player,
  }) {
    return ShadowingSentencePicker(
      suggestions: suggestions,
      selectedIndex: shadowing.selectedSentenceIndex,
      onSelected: (s) => _selectSuggestion(s, player, shadowing),
      onUseCurrent: () {
        final hit = LrcAbSuggestions.suggestionAtPosition(
          lines: lrcLines,
          position: player.state.position,
          trackDuration: trackDuration,
        );
        if (hit != null) _selectSuggestion(hit, player, shadowing);
      },
    );
  }

  void _selectSuggestion(
    AbSuggestion suggestion,
    PlayerProvider player,
    ShadowingProvider shadowing,
  ) {
    HapticFeedback.selectionClick();
    // Đặt A-B trên chính PlayerProvider — tab Nghe cũng thấy đoạn này
    // (một nguồn sự thật thay vì 2 bản A-B riêng lẻ).
    player.setLoop(
      suggestion.start,
      suggestion.end,
      repeatCount: player.maxLoopCount,
      gapSeconds: player.gapDuration,
      startImmediately: false,
    );
    shadowing.selectSentence(suggestion.index);
  }

  // ── Chỉnh tay A-B ────────────────────────────────────────────
  Widget _buildAbEditor({
    required ShadowingProvider shadowing,
    required PlayerProvider player,
  }) {
    final a = player.loopStart!;
    final b = player.loopEnd!;
    final trackDuration =
        player.state.duration > Duration.zero ? player.state.duration : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, size: 15, color: Colors.green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText('Chỉnh tay đoạn A-B'),
                  style: const TextStyle(
                    color: Colors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _clearAb(player, shadowing),
                child: Text(
                  context.uiText('Xóa A-B'),
                  style: TextStyle(color: Colors.grey[600], fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildNudgeRow(
            label: 'A',
            value: _formatDuration(a),
            onMinus: () => _nudgeLoop(player, shadowing,
                moveStart: true,
                delta: const Duration(milliseconds: -500),
                trackDuration: trackDuration),
            onPlus: () => _nudgeLoop(player, shadowing,
                moveStart: true,
                delta: const Duration(milliseconds: 500),
                trackDuration: trackDuration),
          ),
          const SizedBox(height: 6),
          _buildNudgeRow(
            label: 'B',
            value: _formatDuration(b),
            onMinus: () => _nudgeLoop(player, shadowing,
                moveStart: false,
                delta: const Duration(milliseconds: -500),
                trackDuration: trackDuration),
            onPlus: () => _nudgeLoop(player, shadowing,
                moveStart: false,
                delta: const Duration(milliseconds: 500),
                trackDuration: trackDuration),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _abActionChip(
                label: context.uiText('Đặt A tại vị trí phát'),
                onTap: () {
                  player.setLoopStart();
                  // A mới > B cũ → đổi chỗ để đoạn luôn hợp lệ (A < B).
                  final a = player.loopStart;
                  final b = player.loopEnd;
                  if (a != null && b != null && a >= b) {
                    player.setLoop(
                      b,
                      a,
                      repeatCount: player.maxLoopCount,
                      gapSeconds: player.gapDuration,
                      startImmediately: false,
                    );
                  }
                  if (player.loopStart != null && player.loopEnd != null) {
                    shadowing.setLoopRegion(
                        player.loopStart!, player.loopEnd!);
                  }
                  setState(() {});
                },
              ),
              _abActionChip(
                label: context.uiText('Đặt B tại vị trí phát'),
                onTap: () {
                  // Editor chỉ hiện khi ĐÃ có A (hasLoop) — cùng cơ chế đặt
                  // A/B tay của tab Nghe (swap tự động nếu B < A).
                  player.setLoopEnd();
                  if (player.loopStart != null && player.loopEnd != null) {
                    shadowing.setLoopRegion(
                        player.loopStart!, player.loopEnd!);
                  }
                  setState(() {});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _abActionChip({required String label, required VoidCallback onTap}) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.green,
        side: BorderSide(color: Colors.green.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }

  Widget _buildNudgeRow({
    required String label,
    required String value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Row(
      children: [
        Container(
          width: 20,
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _nudgeButton(icon: Icons.remove, onTap: onMinus),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        _nudgeButton(icon: Icons.add, onTap: onPlus),
      ],
    );
  }

  Widget _nudgeButton({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 34,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 15, color: Colors.white70),
      ),
    );
  }

  void _nudgeLoop(
    PlayerProvider player,
    ShadowingProvider shadowing, {
    required bool moveStart,
    required Duration delta,
    required Duration? trackDuration,
  }) {
    final a = player.loopStart;
    final b = player.loopEnd;
    if (a == null || b == null) return;
    final adjusted = LrcAbSuggestions.nudgeLoop(
      start: a,
      end: b,
      moveStart: moveStart,
      delta: delta,
      trackDuration: trackDuration,
    );
    // Giữ nguyên số vòng lặp/gap user đã chọn; không seek giật vị trí.
    player.setLoop(
      adjusted.start,
      adjusted.end,
      repeatCount: player.maxLoopCount,
      gapSeconds: player.gapDuration,
      startImmediately: false,
    );
    shadowing.setLoopRegion(adjusted.start, adjusted.end);
  }

  void _clearAb(PlayerProvider player, ShadowingProvider shadowing) {
    HapticFeedback.mediumImpact();
    player.clearLoopPoints();
    shadowing.clearLoopRegion();
    setState(() {});
  }

  /// Đồng bộ nguồn luyện cho ShadowingProvider theo PlayerProvider:
  /// có A-B → luyện đoạn; chưa có → luyện TOÀN TRACK (SHADOW-FILE-001).
  void _syncPracticeSource(PlayerProvider player, ShadowingProvider shadowing) {
    final path = player.currentSongPath;
    if (path == null || path.isEmpty) return;
    final a = player.loopStart;
    final b = player.loopEnd;
    if (a != null && b != null) {
      shadowing.setSegment(start: a, end: b, audioPath: path, waveform: []);
    } else {
      shadowing.setOriginalAudioPath(path);
      shadowing.clearLoopRegion();
    }
  }

  /*Widget _buildReadyState(ShadowingProvider shadowing) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(
            Icons.play_circle_outline,
            size: 48,
            color: TabPalette.listen.color,
          ),
          const SizedBox(height: 16),
          const Text(
            '1. Nghe đoạn mẫu\n2. Nhấn nút ghi âm\n3. Lặp lại theo mẫu',
            style: TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            context.uiText('Đoạn: ${_formatDuration(shadowing.segmentStart ?? Duration.zero)} - ${_formatDuration(shadowing.segmentEnd ?? Duration.zero)}'),
            style: TextStyle(
              color: TabPalette.listen.color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }*/

  Widget _buildWaitingState(ShadowingProvider shadowing) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Text(
            'Đang nghe mẫu...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: shadowing.gapProgress,
                  strokeWidth: 6,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    TabPalette.listen.color,
                  ),
                ),
                Icon(
                  Icons.hearing_rounded,
                  size: 26,
                  color: TabPalette.listen.color,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Lắng nghe kỹ...',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownState(ShadowingProvider shadowing) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            context.uiText('Đang chuẩn bị micro…'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: TabPalette.listen.color.withValues(alpha: 0.2),
                    border: Border.all(
                      color: TabPalette.listen.color,
                      width: 3,
                    ),
                  ),
                  child: Center(
                    child: const Icon(
                      Icons.mic_none_rounded,
                      color: Colors.white,
                      size: 48,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingState(ShadowingProvider shadowing) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _RecordingDot(),
              SizedBox(width: 8),
              Text(
                'Đang ghi âm...',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Amplitude visualization
          Container(
            height: 60,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(12),
            ),
            child: CustomPaint(
              size: const Size(double.infinity, 60),
              painter: _LiveAmplitudePainter(
                amplitude: shadowing.currentAmplitude,
                waveform: shadowing.recordedWaveform,
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Duration
          Text(
            _formatDuration(shadowing.recordedDuration),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),

          const SizedBox(height: 8),

          Text(
            context.uiText('Tối đa: ${shadowing.settings.maxRecordDuration.inSeconds}s'),
            style: TextStyle(color: Colors.grey[500], fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingState() {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(TabPalette.listen.color),
          ),
          SizedBox(height: 20),
          Text(
            'Đang phân tích...',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  /// PRON-DIFF-001: kết quả ngay sau khi ghi phải trả lời câu người học hỏi
  /// đầu tiên — "mình sai TỪ nào, ÂM nào?" — chứ không chỉ một chữ cái điểm.
  /// Thứ tự: điểm gọn → câu tô màu từng từ (chạm để xem từng âm) → nghe mẫu /
  /// nghe lại mình (so A/B) → sóng âm + chỉ số tham khảo.
  Widget _buildResultState(ShadowingProvider shadowing) {
    final result = shadowing.currentResult;
    if (result == null) return const SizedBox.shrink();

    // Start reveal animation
    if (!_revealController.isAnimating && _revealController.value == 0) {
      _revealController.forward();
    }

    final items = WordFeedbackItem.fromResult(result);
    final phonemeMode =
        WordFeedbackAnalysis.phonemeModeFor(result.originalText);

    return AnimatedBuilder(
      animation: _revealAnimation,
      builder: (context, child) {
        return Opacity(
          opacity: _revealAnimation.value,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGradeDisplay(result),

              const SizedBox(height: 14),

              KeyedSubtree(
                key: const Key('speak-result-word-feedback'),
                child: WordFeedbackView(
                  items: items,
                  phonemeMode: phonemeMode,
                  extraWordCount: result.extraWordCount,
                  recognizedText: result.recognizedText,
                  onSpeakWord: (word) =>
                      context.read<TextProvider>().speak(word),
                ),
              ),

              const SizedBox(height: 14),

              _buildCompareRow(shadowing),

              const SizedBox(height: 14),

              // Waveform comparison
              Container(
                height: 90,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CustomPaint(
                    size: const Size(double.infinity, 90),
                    painter: WaveformComparisonPainter(
                      originalWaveform: result.originalWaveform,
                      recordedWaveform: result.userWaveform,
                      animationProgress: _revealAnimation.value,
                      originalLabel: context.uiText('Mẫu'),
                      recordedLabel: context.uiText('Bạn'),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              _buildScoreBreakdown(result),
            ],
          ),
        );
      },
    );
  }

  /// So A/B: nghe mẫu câu ↔ nghe lại chính mình — kỹ thuật cốt lõi của
  /// shadowing (tự nghe ra khác biệt trước khi nhìn điểm).
  Widget _buildCompareRow(ShadowingProvider shadowing) {
    final index = shadowing.selectedSentenceIndex;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: index >= 0 ? () => shadowing.speakSentence(index) : null,
            icon: const Icon(Icons.headphones, size: 18),
            label: const Text('Nghe mẫu'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF64B5F6),
              side: BorderSide(
                color: const Color(0xFF64B5F6).withValues(alpha: 0.5),
              ),
              minimumSize: const Size(0, 44),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: shadowing.userRecordingPath != null
                ? () => shadowing.playUserRecording()
                : null,
            icon: const Icon(Icons.play_circle_outline, size: 18),
            label: const Text('Nghe lại bản ghi'),
            style: OutlinedButton.styleFrom(
              foregroundColor: kDiffCorrect,
              side: BorderSide(color: kDiffCorrect.withValues(alpha: 0.5)),
              minimumSize: const Size(0, 44),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGradeDisplay(ShadowingResult result) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            result.scoreColor.withValues(alpha: 0.25),
            result.scoreColor.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: result.scoreColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: result.scoreColor.withValues(alpha: 0.2),
              border: Border.all(color: result.scoreColor, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${result.overallScorePercent}%',
                  style: TextStyle(
                    color: result.scoreColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  result.overallGrade,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText(result.feedbackMessage),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.uiText(
                    '${result.correctWordCount}/${result.totalWordCount} từ đúng',
                  ),
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Chỉ số âm học hiện có chỉ là MỘT độ tương đồng đường bao sóng âm (cao
  /// độ/năng lượng/nhịp trước đây đều bằng cùng giá trị ⇒ gây hiểu nhầm). Hiện
  /// đúng một chỉ số "tham khảo" + tempo — trung thực với người học.
  Widget _buildScoreBreakdown(ShadowingResult result) {
    final acoustic = result.acousticAnalysis;
    return Row(
      children: [
        Expanded(
          child: _ScoreItem(
            label: 'Độ khớp sóng âm',
            score: acoustic?.overallScore ?? 0.0,
            icon: Icons.graphic_eq,
            color: Colors.purple,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _ScoreItem(
            label: 'Tempo',
            score: result.tempoRatio,
            icon: Icons.speed,
            color: Colors.blue,
          ),
        ),
      ],
    );
  }

  // Widget _buildFeedbacks(List<ShadowingFeedback> feedbacks) { ... } // Tạm thời comment out vì model mới chưa có feedbacks list tương thích

  Widget _buildActions(ShadowingProvider shadowing, PlayerProvider player) {
    switch (shadowing.state) {
      case ShadowingState.idle:
        // SHADOW-FILE-001: cho phép luyện khi có audio — KHÔNG bắt buộc A-B
        // (không có đoạn thì chạy toàn track).
        final hasAudio = player.currentSongPath != null;
        final missingSource =
            player.lastLoadError == AudioLoadErrorKind.missingFile;
        final canPractice = hasAudio && !missingSource;
        return Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: canPractice
                    ? () {
                        HapticFeedback.lightImpact();
                        final index = shadowing.selectedSentenceIndex;
                        if (index >= 0) {
                          shadowing.speakSentence(index);
                        } else {
                          _syncPracticeSource(player, shadowing);
                          shadowing.playOriginal();
                        }
                      }
                    : null,
                icon: const Icon(Icons.headphones, size: 18),
                label: const Text('Nghe mẫu'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: TabPalette.listen.color,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: canPractice
                    ? () {
                        HapticFeedback.mediumImpact();
                        _syncPracticeSource(player, shadowing);
                        // Giữ practiceText hiện tại (đã set từ gợi ý câu).
                        shadowing.startShadowing('');
                      }
                    : null,
                icon: const Icon(Icons.mic, size: 18),
                label: const Text('Ghi âm'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.categoryPhoneme,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        );

      case ShadowingState.playingOriginal:
        return ElevatedButton.icon(
          onPressed: () {
            HapticFeedback.mediumImpact();
            shadowing.stopPlayback();
          },
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Dừng nghe mẫu'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        );

      case ShadowingState.countdown:
        return OutlinedButton.icon(
          onPressed: () {
            HapticFeedback.selectionClick();
            shadowing.reset();
          },
          icon: const Icon(Icons.close),
          label: const Text('Hủy chuẩn bị'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white70,
          ),
        );

      case ShadowingState.recording:
        return ElevatedButton.icon(
          onPressed: () {
            HapticFeedback.mediumImpact();
            shadowing.stopRecording();
          },
          icon: const Icon(Icons.stop),
          label: const Text('Dừng ghi âm'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          ),
        );

      case ShadowingState.showingResults:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  _revealController.reset();
                  shadowing.retry();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  shadowing.reset();
                },
                icon: const Icon(Icons.check),
                label: const Text('Hoàn tất'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                ),
              ),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  String _getStateDescription(ShadowingState state) {
    switch (state) {
      case ShadowingState.idle:
        return 'Luyện cả bài hoặc theo đoạn A-B';
      case ShadowingState.playingOriginal:
        return 'Đang nghe mẫu...';
      case ShadowingState.countdown:
        return 'Đang chuẩn bị micro…';
      case ShadowingState.recording:
        return 'Đang ghi âm';
      case ShadowingState.analyzing:
        return 'Đang phân tích...';
      case ShadowingState.showingResults:
        return 'Kết quả';
      //default:
      //return '';
    }
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes;
    final secs = d.inSeconds % 60;
    final ms = d.inMilliseconds % 1000 ~/ 10;
    return '$mins:${secs.toString().padLeft(2, '0')}.${ms.toString().padLeft(2, '0')}';
  }
}

// Helper widgets
class _RecordingDot extends StatefulWidget {
  const _RecordingDot();

  @override
  State<_RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<_RecordingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.red.withValues(alpha: 0.5 + _controller.value * 0.5),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withValues(alpha: 0.5),
                blurRadius: 8 * _controller.value,
                spreadRadius: 2 * _controller.value,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScoreItem extends StatelessWidget {
  final String label;
  final double score;
  final IconData icon;
  final Color color;

  const _ScoreItem({
    required this.label,
    required this.score,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            context.uiText('${(score * 100).round()}%'),
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveAmplitudePainter extends CustomPainter {
  final double amplitude;
  final List<double> waveform;

  _LiveAmplitudePainter({
    required this.amplitude,
    required this.waveform,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    // Draw recent waveform
    if (waveform.isNotEmpty) {
      final visibleSamples = (size.width / 3).floor();
      final startIdx =
          (waveform.length - visibleSamples).clamp(0, waveform.length);

      for (int i = startIdx; i < waveform.length; i++) {
        final x = (i - startIdx) / visibleSamples * size.width;
        final amp = waveform[i].clamp(0.0, 1.0);
        final barHeight = amp * (size.height * 0.8);

        canvas.drawLine(
          Offset(x, centerY - barHeight / 2),
          Offset(x, centerY + barHeight / 2),
          paint..color = Colors.red.withValues(alpha: 0.3 + amp * 0.7),
        );
      }
    }

    // Draw current amplitude indicator
    final indicatorHeight = amplitude * (size.height * 0.8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width - 10, centerY),
          width: 8,
          height: indicatorHeight,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.red,
    );
  }

  @override
  bool shouldRepaint(covariant _LiveAmplitudePainter oldDelegate) {
    return oldDelegate.amplitude != amplitude ||
        oldDelegate.waveform.length != waveform.length;
  }
}
