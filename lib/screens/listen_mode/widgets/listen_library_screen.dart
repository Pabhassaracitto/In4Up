// ignore_for_file: use_key_in_widget_constructors, prefer_const_constructors, prefer_const_constructors_in_immutables, prefer_const_literals_to_create_immutables, sort_child_properties_last, avoid_unnecessary_containers, sized_box_for_whitespace, use_build_context_synchronously, avoid_print
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../features/dharma/screens/dharma_library_screen.dart';
import '../../../features/home_widgets/services/home_widget_bridge.dart';
import '../../../features/media_tools/media_export_actions.dart';
import '../../../features/tts/vieneu_render/vieneu_render_screen.dart';
import '../../../features/youtube/youtube_explorer_screen.dart';
import '../../../providers/audio_library_provider.dart';
import '../../../providers/player_provider.dart';
import '../../../providers/text_provider.dart';
import '../models/recent_audio.dart';
import '../services/recent_audio_service.dart';
import '../services/unified_audio_import_service.dart';
import 'audio_library_view.dart';
import 'google_drive_browser.dart';
import 'playback_problem_snack.dart';
import 'playback_queue_sheet.dart';
import 'recent_audio_card.dart';
import '../../../core/theme/tab_palette.dart';
class ListenLibraryScreen extends StatefulWidget {
  const ListenLibraryScreen({super.key, this.showBackButton});

  /// LISTEN-LIB-UNIFY-001 (ADR-0054) — khi mở như một route đè lên trình phát
  /// âm thanh (thay vì xóa bài đang phát) thì hiện nút quay lại + thẻ tiếp tục
  /// phát. `null` = tự quyết theo `canPop`.
  final bool? showBackButton;

  @override
  State<ListenLibraryScreen> createState() => _ListenLibraryScreenState();
}

class _ListenLibraryScreenState extends State<ListenLibraryScreen>
    with TickerProviderStateMixin {
  final _service = RecentAudioService();
  List<RecentAudio> _files = [];
  bool _isLoading = true;

  late final AnimationController _fabAnim;
  late final Animation<double> _fabScale;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fabAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fabScale = CurvedAnimation(
      parent: _fabAnim,
      curve: Curves.elasticOut,
    );
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fabAnim.dispose();
    super.dispose();
  }

  // ── Load ─────────────────────────────────────────────────────
  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final files = await _service.getAll();
    if (!mounted) return;
    setState(() {
      _files = files;
      _isLoading = false;
    });
    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) _fabAnim.forward();
  }

  // ── Grouped ──────────────────────────────────────────────────
  List<RecentAudio> get _inProgress =>
      _files.where((f) => f.isInProgress).toList();
  List<RecentAudio> get _newFiles => _files.where((f) => f.isNew).toList();
  List<RecentAudio> get _completed =>
      _files.where((f) => f.isCompleted).toList();

  void _popIfPushedRoute() {
    if (!mounted) return;
    final canPopRoute = widget.showBackButton ?? Navigator.of(context).canPop();
    if (canPopRoute && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // ── Open audio ───────────────────────────────────────────────
  Future<void> _openAudio(RecentAudio audio) async {
    final player = context.read<PlayerProvider>();

    switch (audio.type) {
      case RecentAudioType.local:
        if (audio.localPath == null) return;

        // Resolve and seek atomically inside the player. This view can be
        // disposed as soon as the new track is committed.
        final loaded = await player.loadSong(
          path: audio.localPath!,
          title: audio.title,
          autoPlay: true,
          initialPosition: audio.lastPosition.inSeconds > 5
              ? audio.lastPosition
              : null,
        );
        if (!mounted) return;

        // SHADOW-FILE-001: path cache cũ đã chết (ENOENT) → hiện hướng dẫn
        // chọn lại file (copy persistent), KHÔNG crash/im lặng.
        if (!loaded) {
          if (player.lastLoadError == AudioLoadErrorKind.missingFile) {
            _showMissingFileDialog(audio);
          } else {
            _showSnack(
              icon: Icons.error_outline,
              message: 'Không phát được file này — vui lòng chọn lại audio.',
              color: Colors.orange,
            );
          }
          return;
        }

        // Resume vị trí đã nghe
        if (audio.lastPosition > Duration.zero &&
            audio.lastPosition.inSeconds > 5) {
          // Thông báo resume
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(
                    Icons.history_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    context.uiText('Tiếp tục từ ${_fmtDuration(audio.lastPosition)}'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
              backgroundColor: TabPalette.listen.color,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              duration: const Duration(seconds: 2),
              action: SnackBarAction(
                label: context.uiText('Từ đầu'),
                textColor: Colors.white70,
                onPressed: () => player.seek(Duration.zero),
              ),
            ),
          );
        }

        _popIfPushedRoute();
        break;

      case RecentAudioType.youtube:
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const YoutubeExplorerScreen(),
          ),
        );
        break;
    }
  }

// ★ THÊM helper format duration
  String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  // ── Pick audio file (1 hoặc nhiều file + tự gắn .lrc/.srt cùng tên) ──
  Future<void> _pickAudioFile() async {
    final ok = await UnifiedAudioImportService.instance.pickAndPlayAudio(
      context,
      allowMultiple: true,
      onCompleted: () async {
        if (mounted) await _load();
      },
    );
    if (ok && mounted) {
      _popIfPushedRoute();
    }
  }

  // ── SHADOW-FILE-001: path cũ (cache) gặp ENOENT → hướng dẫn chọn lại ────
  void _showMissingFileDialog(RecentAudio audio) {
    showAppGlassDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppSurfaceTone.glassCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          context.uiText('File không còn tồn tại'),
          style:
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          context.uiText(
            'File này đã bị hệ thống dọn cache hoặc đã bị xóa. Hãy chọn lại file — app sẽ lưu vào thư viện riêng để không bị mất nữa.',
          ),
          style: const TextStyle(color: Colors.white70, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.uiText('Đóng')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _service.remove(audio.id);
              if (mounted) await _load();
            },
            child: Text(
              context.uiText('Xóa khỏi danh sách'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _pickAudioFile();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: TabPalette.listen.color,
            ),
            child: Text(
              context.uiText('Chọn lại file'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ── File options ─────────────────────────────────────────────
  void _showAudioOptions(RecentAudio audio) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(audio.typeEmoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      audio.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(
              color: Colors.white12,
              height: 24,
              indent: 20,
              endIndent: 20,
            ),
            ListTile(
              leading: Icon(Icons.play_circle_outline,
                  color: TabPalette.listen.color),
              title: Text(context.uiText('Phát audio'),
                  style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _openAudio(audio);
              },
            ),
            if (HomeWidgetBridge.instance.isAndroidHost)
              ListTile(
                leading: Icon(
                  Icons.add_to_home_screen_rounded,
                  color: AppColors.success,
                ),
                title: Text(
                  context.uiText('Đưa ra màn hình chính'),
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  context.uiText('Phát tiếp bài nghe này từ màn hình chính'),
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  final ok = await HomeWidgetBridge.instance.pinAudioShortcut(
                    resourceId: audio.id,
                    title: audio.title,
                  );
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        context.uiText(
                          ok
                              ? 'Hãy xác nhận hộp thoại để thêm lối tắt 1 chạm ra màn hình chính'
                              : 'Trình khởi chạy hiện tại không hỗ trợ ghim lối tắt trực tiếp',
                        ),
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              ),
            // AVTOOL-003 (PLAN-047 P2) — chuyển định dạng / lấy âm thanh từ
            // chính file đang có trong "Gần đây" (không cần mở player trước).
            ListTile(
              leading: Icon(Icons.sync_alt_rounded,
                  color: TabPalette.listen.color),
              title: Text(context.uiText('Chuyển định dạng / xuất bản sao'),
                  style: const TextStyle(color: Colors.white)),
              subtitle: Text(
                context.uiText('MP3 · M4A · WAV — giữ nguyên file gốc'),
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
              onTap: () async {
                final path = audio.localPath;
                Navigator.pop(context);
                if (path == null || path.isEmpty) return;
                await exportFullAudio(
                  context,
                  audioPath: path,
                  title: audio.title,
                  knownDuration:
                      audio.totalDuration == Duration.zero ? null : audio.totalDuration,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: Text(context.uiText('Xóa khỏi danh sách'),
                  style: const TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                HapticFeedback.heavyImpact();
                await _service.remove(audio.id);
                if (mounted) await _load();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── Snackbar ─────────────────────────────────────────────────
  void _showSnack({
    required IconData icon,
    required String message,
    required Color color,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.uiText(message),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final showBack = widget.showBackButton ?? Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      // SAFE-EDGE-001: màn này KHÔNG có `AppBar` (header tự dựng) và được mở
      // như route toàn màn hình ⇒ trước đây không có gì chừa status bar: tiêu
      // đề «🎧 Thư viện nghe» và nút Quay lại nằm dưới vùng giờ/pin. Chừa đúng
      // một lần ở đây (header bên trong KHÔNG tự chừa nữa).
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(),
          if (showBack) _buildActivePlaybackBanner(),
          Consumer<PlayerProvider>(builder: (context, player, _) {
            if (player.queueItems.isEmpty || player.currentSongPath != null) {
              return const SizedBox.shrink();
            }
            return ListTile(
              dense: true,
              leading: Icon(
                player.queueFailedIndices.isEmpty ? Icons.queue_music : Icons.error_outline,
                color: player.queueFailedIndices.isEmpty ? Colors.white70 : Colors.orangeAccent,
              ),
              title: Text(context.uiText('Danh sách đang phát'),
                  style: const TextStyle(color: Colors.white70)),
              // PSRC-219: nêu ĐÚNG nguyên nhân (file bị dọn cache / codec /
              // nền tảng không có bộ phát) thay vì câu chung.
              subtitle: player.queueFailedIndices.isEmpty
                  ? null
                  : Text(
                      context.uiText(
                        playbackFailureMessageKey(player.lastLoadError) ??
                            'Không phát được bài này',
                      ),
                      style: const TextStyle(color: Colors.orangeAccent)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () => showPlaybackQueueSheet(context),
            );
          }),
          _buildSourceChipsBar(),
          _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRecentBody(),
                const AudioLibraryView(),
              ],
            ),
          ),
        ],
        ),
      ),
      floatingActionButton: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) {
          final isRecentTab = _tabController.index == 0;
          return ScaleTransition(
            scale: _fabScale,
            child: FloatingActionButton.extended(
              onPressed: isRecentTab ? _pickAudioFile : _scanLibrary,
              backgroundColor: TabPalette.listen.color,
              elevation: 4,
              icon: Icon(
                isRecentTab ? Icons.add_rounded : Icons.refresh_rounded,
                color: Colors.white,
              ),
              label: Text(
                isRecentTab ? 'Thêm audio' : 'Quét thư viện',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivePlaybackBanner() {
    return Consumer<PlayerProvider>(
      builder: (context, player, _) {
        if (player.currentSongPath == null) return const SizedBox.shrink();
        final activeTitle = player.currentSongTitle ??
            player.currentSongPath!.split('/').last;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('listen-library-resume-banner'),
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).maybePop();
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: TabPalette.listen.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: TabPalette.listen.color.withValues(alpha: 0.38),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color:
                              TabPalette.listen.color.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          player.isPlaying
                              ? Icons.equalizer_rounded
                              : Icons.music_note_rounded,
                          color: const Color(0xFFB39DDB),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.uiText('Đang phát · Chạm để quay lại trình phát'),
                              style: const TextStyle(
                                color: Color(0xFFB39DDB),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            material.Text(
                              activeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.play_arrow_rounded,
                        color: Color(0xFFB39DDB),
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSourceChipsBar() {
    return Container(
      width: double.infinity,
      color: AppSurfaceTone.elevated,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _SourceShortcutChip(
              icon: Icons.add_to_drive_rounded,
              label: context.uiText('Drive'),
              color: const Color(0xFF42A5F5),
              onTap: _openDriveSheet,
            ),
            const SizedBox(width: 8),
            _SourceShortcutChip(
              icon: Icons.play_circle_outline_rounded,
              label: context.uiText('YouTube'),
              color: AppColors.danger,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const YoutubeExplorerScreen(),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            _SourceShortcutChip(
              icon: Icons.self_improvement_rounded,
              label: context.uiText('Pháp thoại'),
              color: const Color(0xFFDAAD67),
              onTap: _openDharmaSheet,
            ),
            const SizedBox(width: 8),
            // PSRC-RENDER-ANY · ADR-0091: biến văn bản thành audio nghe lại
            // được — một NGUỒN audio của tab Nghe, cạnh Drive/YouTube.
            _SourceShortcutChip(
              key: const Key('listen-create-rendering'),
              icon: Icons.library_music_outlined,
              label: context.uiText('Tạo bản đọc'),
              color: AppColors.jade,
              onTap: _openRenderScreen,
            ),
          ],
        ),
      ),
    );
  }

  /// Văn bản đang mở ở tab Đọc (nếu có) ⇒ tạo bản đọc cho nó; chưa có ⇒
  /// màn tạo bản đọc cho dán văn bản. Xong thì nạp lại danh sách gần đây
  /// (bản đọc mới được tự thêm vào đó).
  Future<void> _openRenderScreen() async {
    final tp = context.read<TextProvider>();
    await openVieneuRenderScreen(
      context,
      text: tp.lines.map((line) => line.content).join('\n'),
      title: tp.lines.isEmpty ? null : tp.currentDocument?.title,
    );
    if (mounted) await _load();
  }

  void _openDriveSheet() {
    showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => FractionallySizedBox(
        heightFactor: 0.85,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.add_to_drive_rounded,
                      color: Color(0xFF42A5F5),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sheetCtx.uiText('Google Drive'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: sheetCtx.uiText('Đóng'),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              const Expanded(child: GoogleDriveBrowser()),
            ],
          ),
        ),
      ),
    );
  }

  void _openDharmaSheet() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageCtx) => Scaffold(
          backgroundColor: AppSurfaceTone.base,
          appBar: AppBar(
            backgroundColor: AppSurfaceTone.elevated,
            title: Text(pageCtx.uiText('Pháp thoại')),
          ),
          body: const DharmaLibraryScreen(),
        ),
      ),
    );
  }

  /// FAB tab "Thư viện": quét lại MediaStore.
  void _scanLibrary() {
    context.read<AudioLibraryProvider>().scan();
  }

  // ── Tab bar (Gần đây / Thư viện) ─────────────────────────────
  Widget _buildTabBar() {
    return Container(
      color: AppSurfaceTone.elevated,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: TabBar(
        controller: _tabController,
        indicatorColor: TabPalette.listen.color,
        indicatorWeight: 2.5,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white38,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 13),
        tabs: [
          // i18n (rule 5): tab chrome phải localize — locale ≠ vi hiện
          // bản dịch/English, không để tiếng Việt trần.
          Tab(text: context.uiText('Gần đây')),
          Tab(text: context.uiText('Thư viện')),
        ],
      ),
    );
  }

  // ── Header ───────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.07),
          ),
        ),
      ),
      child: Row(
        children: [
          if (widget.showBackButton ?? Navigator.of(context).canPop()) ...[
            IconButton(
              key: const Key('listen-library-back'),
              tooltip: context.uiText('Quay lại'),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🎧 Thư viện nghe',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  context.uiText(_isLoading
                      ? 'Đang tải...'
                      : _files.isEmpty
                          ? 'Chưa có audio nào'
                          : '${_files.length} audio'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.42),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.uiText('Thêm audio'),
            onPressed: _pickAudioFile,
            icon: Icon(
              Icons.library_add_rounded,
              color: TabPalette.listen.color,
            ),
          ),
        ],
      ),
    );
  }

  // ── Body tab "Gần đây" ───────────────────────────────────────
  Widget _buildRecentBody() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: TabPalette.listen.color,
          strokeWidth: 2,
        ),
      );
    }

    if (_files.isEmpty) return _buildEmptyState();

    return RefreshIndicator(
      onRefresh: _load,
      color: TabPalette.listen.color,
      backgroundColor: AppSurfaceTone.glassCard,
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 120),
        children: [
          // ── Đang nghe dang dở
          if (_inProgress.isNotEmpty) ...[
            _SectionHeader(
              emoji: '🎵',
              title: context.uiText('Đang nghe'),
              count: _inProgress.length,
            ),
            ..._inProgress.map((a) => RecentAudioCard(
                  audio: a,
                  onTap: () => _openAudio(a),
                  onLongPress: () => _showAudioOptions(a),
                )),
            const SizedBox(height: 4),
          ],

          // ── Chưa nghe
          if (_newFiles.isNotEmpty) ...[
            _SectionHeader(
              emoji: '🆕',
              title: context.uiText('Chưa nghe'),
              count: _newFiles.length,
            ),
            ..._newFiles.map((a) => RecentAudioCard(
                  audio: a,
                  onTap: () => _openAudio(a),
                  onLongPress: () => _showAudioOptions(a),
                )),
            const SizedBox(height: 4),
          ],

          // ── Đã xong
          if (_completed.isNotEmpty) ...[
            _SectionHeader(
              emoji: '✅',
              title: context.uiText('Đã nghe xong'),
              count: _completed.length,
            ),
            ..._completed.map((a) => RecentAudioCard(
                  audio: a,
                  onTap: () => _openAudio(a),
                  onLongPress: () => _showAudioOptions(a),
                )),
          ],
        ],
      ),
    );
  }

  // ── Empty state ───────────────────────────────────────────────
  // Responsive to avoid yellow-black overflow on small screens
  Widget _buildEmptyState() {
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isVerySmall = constraints.maxWidth < 360;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: isVerySmall ? 20 : 40),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: Text(
                      '🎧',
                      style: TextStyle(fontSize: isVerySmall ? 56 : 72),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Thư viện nghe trống',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isVerySmall ? 18 : 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nhấn "Thêm audio" để bắt đầu\nhoặc vuốt từ phải để mở Thư viện',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.42),
                      fontSize: isVerySmall ? 12 : 14,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.9,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickAudioFile,
                          icon:
                              const Icon(Icons.add_rounded, color: Colors.white),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isVerySmall
                                  ? 'Thêm audio'
                                  : 'Thêm audio đầu tiên',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TabPalette.listen.color,
                            padding: EdgeInsets.symmetric(
                              horizontal: isVerySmall ? 20 : 28,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Section Header ────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String emoji;
  final String title;
  final int count;

  const _SectionHeader({
    required this.emoji,
    required this.title,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              context.uiText('$count'),
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceShortcutChip extends StatelessWidget {
  const _SourceShortcutChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.32)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

