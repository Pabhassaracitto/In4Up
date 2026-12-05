// Tương tự QuickLibrarySheet nhưng cho audio

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../providers/player_provider.dart';
import '../models/recent_audio.dart';
import '../services/recent_audio_service.dart';
import 'listen_library_screen.dart';
import '../../../core/theme/tab_palette.dart';
class QuickAudioSheet extends StatefulWidget {
  const QuickAudioSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAppGlassModalSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const SafeArea(
        top: false,
        child: QuickAudioSheet(),
      ),
    );
  }

  @override
  State<QuickAudioSheet> createState() => _QuickAudioSheetState();
}

class _QuickAudioSheetState extends State<QuickAudioSheet> {
  final _service = RecentAudioService();
  List<RecentAudio> _files = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await _service.getAll();
    if (!mounted) return;
    setState(() {
      _files = all.take(5).toList();
      _isLoading = false;
    });
  }

  // ── Mở audio ─────────────────────────────────────────────────
  Future<void> _openAudio(RecentAudio audio) async {
    final player = context.read<PlayerProvider>();
    final nav = Navigator.of(context);

    nav.pop(); // Đóng sheet trước

    if (audio.type == RecentAudioType.local && audio.localPath != null) {
      // The sheet is already closed: seek before playback inside the provider
      // rather than depending on this widget still being mounted afterward.
      await player.loadSong(
        path: audio.localPath!,
        title: audio.title,
        autoPlay: true,
        initialPosition: audio.lastPosition > Duration.zero
            ? audio.lastPosition
            : null,
      );
    }
  }

  // ── Về thư viện đầy đủ (không cắt nhạc đang phát — ADR-0054) ──
  void _openFullLibrary() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ListenLibraryScreen(showBackButton: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppleGlassSurface(
      // GLASS-SYNC-001: khung kính Sara (nền đại dương + vân jade)
      // khi bật gương; tắt gương ⇒ nền đặc y như trước.
      layer: AppGlassLayer.sheet,
      solidColor: AppSurfaceTone.modal,
      borderRadius: const BorderRadius.vertical(
          top: Radius.circular(22)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHandle(),
          _buildHeader(),
          const Divider(color: Colors.white12, height: 1),
          _buildBody(),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
      child: Row(
        children: [
          const Text('🎧', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đổi audio',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Gần đây nhất',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close, color: Colors.white54, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(
            color: TabPalette.listen.color,
            strokeWidth: 2,
          ),
        ),
      );
    }

    if (_files.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            Icon(Icons.music_off,
                color: Colors.white.withValues(alpha: 0.2), size: 36),
            const SizedBox(height: 8),
            Text(
              'Chưa có audio nào',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: _files.length,
      separatorBuilder: (_, __) => const Divider(
        color: Colors.white10,
        height: 1,
        indent: 72,
      ),
      itemBuilder: (_, i) => _AudioRow(
        audio: _files[i],
        onTap: () => _openAudio(_files[i]),
      ),
    );
  }

  Widget _buildFooter() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: GestureDetector(
          onTap: _openFullLibrary,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              color: TabPalette.listen.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TabPalette.listen.color.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.grid_view_rounded,
                    color: TabPalette.listen.color, size: 16),
                SizedBox(width: 6),
                Text(
                  'Xem tất cả',
                  style: TextStyle(
                    color: TabPalette.listen.color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Audio Row ─────────────────────────────────────────────────
class _AudioRow extends StatelessWidget {
  final RecentAudio audio;
  final VoidCallback onTap;

  const _AudioRow({required this.audio, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            // Thumbnail
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: audio.type == RecentAudioType.youtube
                      ? [const Color(0xFF8B0000), const Color(0xFFCC0000)]
                      : [const Color(0xFF1A0D3F), TabPalette.listen.color],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  audio.thumbnailEmoji ?? audio.typeEmoji,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    audio.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    audio.progressText,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            // Circular progress
            if (audio.totalDuration != Duration.zero) ...[
              const SizedBox(width: 10),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  value: audio.listenProgress.clamp(0.0, 1.0),
                  strokeWidth: 2.5,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    TabPalette.listen.color,
                  ),
                ),
              ),
            ],

            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              size: 16,
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ],
        ),
      ),
    );
  }
}
