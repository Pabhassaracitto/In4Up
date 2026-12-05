import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:just_audio/just_audio.dart';

import '../models/cabin_session.dart';
import 'cabin_session_review_screen.dart';
import 'cabin_audio_import_screen.dart';
import '../services/cabin_audio_import.dart';
import '../services/cabin_read_bridge.dart';
import '../services/cabin_listen_bridge.dart';
import '../services/cabin_session_store.dart';
import '../services/stts_cabin_service.dart';
import '../widgets/cabin_save_sheet.dart';

/// CABIN-SAVE-001 — danh sách phiên Cabin đã lưu / chưa lưu: nghe lại, mở
/// trong Tab Đọc, chia sẻ, đổi tên, xoá.
class CabinSessionsScreen extends StatefulWidget {
  const CabinSessionsScreen({super.key});

  @override
  State<CabinSessionsScreen> createState() => _CabinSessionsScreenState();
}

class _CabinSessionsScreenState extends State<CabinSessionsScreen> {
  final _store = CabinSessionStore.instance;
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;
  List<CabinSession>? _sessions;
  String? _playingId;
  String? _syncingId;
  Map<String, int> _sizes = {};
  List<CabinIncompleteImport> _incompleteImports = [];

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen((st) {
      if (st.processingState == ProcessingState.completed && mounted) {
        setState(() => _playingId = null);
      }
    });
    _reload();
  }

  @override
  void dispose() {
    _playerSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final activeId = SttsCabinService().sessionRecorder?.session.id;
    await _store.recoverInterrupted(activeId: activeId);
    final list = await _store.list(excludeId: activeId);
    final sizes = await Future.wait(list.map(_store.sessionBytes));
    final incomplete = await CabinAudioImport.incompleteImports();
    if (mounted) setState(() {
      _incompleteImports = incomplete;
      _sessions = list;
      _sizes = {for (var i = 0; i < list.length; i++) list[i].id: sizes[i]};
    });
  }

  Future<void> _togglePlay(CabinSession s) async {
    if (_playingId == s.id) {
      await _player.stop();
      setState(() => _playingId = null);
      return;
    }
    if (SttsCabinService().isListening || SttsCabinService().isPaused ||
        SttsCabinService().isStartingSystemAudio) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
          'Dừng phiên Cabin trước khi nghe lại bản ghi để tránh thu âm lặp.'))));
      return;
    }
    try {
      await _player.stop();
      await _player.setFilePath(s.audioPath);
      setState(() => _playingId = s.id);
      unawaited(_player.play());
    } catch (e) {
      debugPrint('⚠️ CabinSessionsScreen play: $e');
      if (mounted) setState(() => _playingId = null);
    }
  }

  Future<void> _rename(CabinSession s) async {
    final ctrl = TextEditingController(text: s.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.uiText('Đổi tên')),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(ctx.uiText('Lưu')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (title == null || title.trim().isEmpty) return;
    await _store.rename(s, title.trim());
    await _reload();
  }

  Future<void> _delete(CabinSession s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.uiText('Xoá phiên này?')),
        content: Text(s.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.uiText('Huỷ')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.uiText('Xoá')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (_playingId == s.id) await _player.stop();
      await _store.delete(s);
      await _reload();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _cleanupImports() async {
    final candidates = List<CabinIncompleteImport>.of(_incompleteImports);
    if (candidates.isEmpty) return;
    final bytes = candidates.fold<int>(0, (total, item) => total + item.bytes);
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.uiText('Xoá tệp nhập dở?')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(dialogContext.uiText('Chỉ xoá dữ liệu nhập chưa hoàn tất; tệp gốc và phiên đã tạo không bị xoá.')),
        Text('${candidates.length} · ${(bytes / (1024 * 1024)).toStringAsFixed(2)} MiB'),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Huỷ'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Xoá'))),
      ],
    ));
    if (confirmed != true || !mounted) return;
    try {
      for (final candidate in candidates) {
        await CabinAudioImport.discardIncomplete(candidate);
      }
      await _reload();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
      if (mounted) await _reload();
    }
  }

  Future<void> _removeAudio(CabinSession session) async {
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.uiText('Xoá ghi âm của phiên?')),
      content: Text(dialogContext.uiText(
          'Văn bản được giữ lại. Bản sao đã đồng bộ sang Nghe hoặc đã xuất không bị xoá.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Huỷ'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Xoá'))),
      ],
    ));
    if (confirmed != true || !mounted) return;
    try {
      if (_playingId == session.id) {
        await _player.stop();
        if (mounted) setState(() => _playingId = null);
      }
      if (await _store.removeAudio(session) == null) throw StateError('Not removable');
      await _reload();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _openRead(CabinSession s) async {
    await _player.stop();
    if (!mounted) return;
    final ok = await CabinReadBridge.openInRead(context, s);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.uiText('Không mở được văn bản trong Tab Đọc')),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _syncListen(CabinSession session) async {
    if (_syncingId != null) return;
    setState(() => _syncingId = session.id);
    var ok = false;
    try {
      await CabinListenBridge().sync(session);
      ok = true;
    } catch (error) {
      debugPrint('Cabin Listen sync: $error');
    } finally {
      if (mounted) setState(() => _syncingId = null);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(ok ? 'Đã lưu' : 'Lỗi')),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _review(CabinSession session) async {
    await _player.stop();
    if (!mounted) return;
    setState(() => _playingId = null);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CabinSessionReviewScreen(session: session),
    ));
    if (mounted) await _reload();
  }

  Future<void> _finishUnsaved(CabinSession s) async {
    await handleFinishedCabinSession(context, s);
    await _reload();
  }

  String _fmtDate(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final sessions = _sessions;
    // GLASS-SYNC-001: màn này cũng theo công tắc gương.
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      backgroundColor: glassOn ? Colors.transparent : AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: glassOn
            ? Colors.transparent
            : AppSurfaceTone.elevated,
        flexibleSpace: glassOn
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,

        title: Text(context.uiText('Phiên đã lưu')),
        actions: [
          if (_incompleteImports.isNotEmpty)
            IconButton(
              tooltip: context.uiText('Xoá tệp nhập dở?'),
              onPressed: _cleanupImports,
              icon: const Icon(Icons.cleaning_services_outlined),
            ),
          IconButton(
            tooltip: context.uiText('Nhập ghi âm WAV'),
            icon: const Icon(Icons.audio_file_outlined),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const CabinAudioImportScreen(),
              ));
              if (mounted) await _reload();
            },
          ),
        ],
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: sessions == null
            ? const Center(child: CircularProgressIndicator())
            : sessions.isEmpty
                ? Center(
                    child: Text(
                      context.uiText('Chưa có phiên nào'),
                      style: const TextStyle(color: Colors.white54),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: sessions.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _tile(sessions[i]),
                    ),
                  ),
      ),
    );
  }

  Widget _tile(CabinSession s) {
    final hasAudio = s.hasAudio && File(s.audioPath).existsSync();
    final hasText = File(s.lrcPath).existsSync();
    final playing = _playingId == s.id;
    final unsaved = s.status != CabinSessionStatus.saved;
    return Card(
      color: const Color(0xFF141A32),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (s.storageIncomplete) Text(context.uiText(cabinStorageWarning)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                if (unsaved)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      context.uiText('Chưa lưu'),
                      style: const TextStyle(
                          color: Colors.orangeAccent, fontSize: 11),
                    ),
                  ),
                PopupMenuButton<String>(
                  iconColor: Colors.white70,
                  onSelected: (v) {
                    switch (v) {
                      case 'rename':
                        _rename(s);
                      case 'export':
                        showCabinExportSheet(context, s);
                      case 'share':
                        shareCabinSession(s);
                      case 'removeAudio':
                        _removeAudio(s);
                      case 'delete':
                        _delete(s);
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                        value: 'rename', child: Text(ctx.uiText('Đổi tên'))),
                    PopupMenuItem(
                        value: 'export', child: Text(ctx.uiText('Xuất tệp'))),
                    PopupMenuItem(
                        value: 'share', child: Text(ctx.uiText('Chia sẻ'))),
                    if (hasAudio && s.entryCount > 0 && File(s.journalPath).existsSync())
                      PopupMenuItem(value: 'removeAudio',
                          child: Text(ctx.uiText('Xoá ghi âm của phiên?'))),
                    PopupMenuItem(
                        value: 'delete', child: Text(ctx.uiText('Xoá'))),
                  ],
                ),
              ],
            ),
            Text(
              context.uiText('${_fmtDate(s.createdAt)} · ${s.sourceLang.toUpperCase()}→'
              '${s.targetLang.toUpperCase()} · ${cabinFmtDuration(s.duration)}'
              ' · ${s.entryCount}'),
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            if (_sizes[s.id] != null)
              Text('${(_sizes[s.id]! / (1024 * 1024)).toStringAsFixed(2)} MiB',
                  style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                if (s.entryCount > 0 && (unsaved || hasText))
                  TextButton.icon(
                    onPressed: () => _review(s),
                    icon: const Icon(Icons.notes_rounded),
                    label: Text(context.uiText('Văn bản')),
                  ),
                if (hasAudio)
                  TextButton.icon(
                    onPressed: () => _togglePlay(s),
                    icon: Icon(playing
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline_rounded),
                    label: Text(context.uiText(playing ? 'Dừng nghe' : 'Nghe lại')),
                  ),
                if (hasAudio && !unsaved)
                  TextButton.icon(
                    onPressed: _syncingId != null ? null : () => _syncListen(s),
                    icon: const Icon(Icons.sync_rounded),
                    label: Text('${context.uiText('Đồng bộ')} · ${context.uiText('Nghe')}'),
                  ),
                if (hasText)
                  TextButton.icon(
                    onPressed: () => _openRead(s),
                    icon: const Icon(Icons.chrome_reader_mode_outlined),
                    label: Text(context.uiText('Mở trong Tab Đọc')),
                  ),
                if (hasAudio || hasText)
                  TextButton.icon(
                    onPressed: () => showCabinExportSheet(context, s),
                    icon: const Icon(Icons.file_download_outlined),
                    label: Text(context.uiText('Xuất tệp')),
                  ),
                if (unsaved)
                  TextButton.icon(
                    onPressed: () => _finishUnsaved(s),
                    icon: const Icon(Icons.save_alt_rounded),
                    label: Text(context.uiText('Lưu')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
