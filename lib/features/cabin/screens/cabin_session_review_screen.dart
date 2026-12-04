import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'cabin_practice_screen.dart';
import 'package:in4up/models/cabin_source_anchor.dart';
import '../widgets/cabin_study_action.dart';
import '../widgets/cabin_vocab_action.dart';
import '../models/cabin_caption.dart';
import '../models/cabin_session.dart';
import '../models/cabin_text_focus.dart';
import '../widgets/cabin_source_text.dart';
import '../services/cabin_session_store.dart';
import '../services/cabin_playback_queue.dart';
import '../services/stts_cabin_service.dart';
import '../widgets/cabin_save_sheet.dart';

/// Review a finished journal without making a second audio copy.
class CabinSessionReviewScreen extends StatefulWidget {
  const CabinSessionReviewScreen({super.key, required this.session, this.focusSource, this.focusText});

  final CabinSession session;
  final CabinSourceAnchor? focusSource;
  final CabinTextFocus? focusText;

  @override
  State<CabinSessionReviewScreen> createState() => _CabinSessionReviewScreenState();
}

class _CabinSessionReviewScreenState extends State<CabinSessionReviewScreen> {
  final _player = AudioPlayer();
  final _playback = CabinPlaybackQueue();

  Future<void> _stopPlayback() => _playback.run((_) => _player.stop());
  late Future<List<CabinTranscriptEntry>> _entries =
      CabinSessionStore.instance.loadEntries(widget.session);
  String _query = '';
  late bool _focusSource = widget.focusSource != null;

  @override
  void dispose() {
    _playback.close();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _playSource(CabinTranscriptEntry entry) async {
    // Playback through speakers/loopback can become a new captured sentence.
    // Do not silently contaminate an active session with its own recording.
    if (SttsCabinService().isListening || SttsCabinService().isPaused ||
        SttsCabinService().isStartingSystemAudio) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
          'Dừng phiên Cabin trước khi nghe lại bản ghi để tránh thu âm lặp.'))));
      return;
    }
    try {
      await _playback.run((current) async {
        await _player.stop();
        if (!current()) return;
        await _player.setFilePath(widget.session.audioPath);
        if (!current()) return;
        await _player.seek(entry.offset);
        if (!current() || SttsCabinService().isListening ||
            SttsCabinService().isPaused || SttsCabinService().isStartingSystemAudio) return;
        unawaited(_player.play().catchError((Object _) {
          if (mounted && current()) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.uiText('Lỗi'))));
        }));
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))),
        );
      }
    }
  }

  Future<void> _readTranslation(CabinTranscriptEntry entry) async {
    try {
      await _playback.run((current) async {
        await _player.stop();
        if (!current()) return;
        final session = widget.session;
        final played = await SttsCabinService().replayCaption(CabinCaption(
          id: entry.id ?? '',
          timestamp: session.createdAt,
          sourceText: entry.sourceText,
          translatedText: entry.translatedText,
          sourceLang: entry.sourceLang ?? session.sourceLang,
          targetLang: entry.targetLang ?? session.targetLang,
        ));
        if (!played && mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Lỗi'))));
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _edit(CabinTranscriptEntry entry) async {
    final id = entry.id;
    if (id == null) return; // Legacy entries have no stable identity.
    final source = TextEditingController(text: entry.sourceText);
    final target = TextEditingController(text: entry.translatedText);
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Chỉnh sửa')),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: source, maxLines: null,
                decoration: InputDecoration(labelText: dialogContext.uiText('Bản gốc'))),
            TextField(controller: target, maxLines: null,
                decoration: InputDecoration(labelText: dialogContext.uiText('Bản dịch'))),
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.uiText('Huỷ'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.uiText('Lưu'))),
        ],
      ),
    );
    final sourceText = source.text;
    final targetText = target.text;
    source.dispose();
    target.dispose();
    if (save != true || !mounted) return;
    try {
      final saved = await CabinSessionStore.instance.mutateEntry(widget.session, id,
          sourceText: sourceText, translatedText: targetText);
      if (!mounted) return;
      if (saved) {
        setState(() => _entries = CabinSessionStore.instance.loadEntries(widget.session));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Lỗi'))));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _deleteEntry(CabinTranscriptEntry entry) async {
    final id = entry.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.uiText('Xoá câu này?')),
      content: Text(dialogContext.uiText(
          'Câu sẽ bị ẩn khỏi phiên và bản xuất lại; journal vẫn có thể chứa nội dung cũ. Bản sao đã đồng bộ hoặc xuất không thay đổi.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Huỷ'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Xoá'))),
      ],
    ));
    if (confirmed != true || !mounted) return;
    try {
      final removed = await CabinSessionStore.instance.mutateEntry(widget.session, id, delete: true);
      if (!mounted) return;
      if (!removed) throw StateError('Caption not found');
      setState(() => _entries = CabinSessionStore.instance.loadEntries(widget.session));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _openPractice(List<CabinTranscriptEntry> entries,
      List<CabinTranscriptEntry> timeline) async {
    await _stopPlayback();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CabinPracticeScreen(session: widget.session, entries: entries,
          timeline: timeline),
    ));
  }

  Future<void> _showEntryActions(CabinTranscriptEntry entry) async {
    await _stopPlayback();
    if (!mounted) return;
    final session = widget.session;
    await showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,context: context, isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(top: false, child: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CabinStudyAction(session: session, entry: entry,
                beforeOpen: _stopPlayback),
            TextButton.icon(
              onPressed: entry.id == null ? null : () {
                Navigator.pop(sheetContext);
                unawaited(_edit(entry));
              },
              icon: const Icon(Icons.edit_outlined),
              label: Text(context.uiText('Chỉnh sửa')),
            ),
            TextButton.icon(
              onPressed: entry.id == null ? null : () {
                Navigator.pop(sheetContext);
                unawaited(_deleteEntry(entry));
              },
              icon: const Icon(Icons.delete_outline),
              label: Text(context.uiText('Xoá')),
            ),
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(
                  text: '${entry.sourceText}\n${entry.translatedText}')),
              icon: const Icon(Icons.copy),
              label: Text(context.uiText('Sao chép')),
            ),
            TextButton.icon(
              onPressed: entry.translatedText.trim().isEmpty
                  ? null : () => _readTranslation(entry),
              icon: const Icon(Icons.volume_up),
              label: Text('${context.uiText('Bản dịch')} · ${context.uiText('Giọng máy')}'),
            ),
            CabinVocabAction(session: session, entry: entry, beforeOpen: _stopPlayback),
          ],
        )),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final hasAudio = session.hasAudio && File(session.audioPath).existsSync();
    return Scaffold(
      appBar: AppBar(title: Text(session.title)),
      body: FutureBuilder<List<CabinTranscriptEntry>>(
        future: _entries,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text(context.uiText('Lỗi')));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final entries = snapshot.data!.where((entry) {
            if (_focusSource && !widget.focusSource!.matches(id: entry.id,
                milliseconds: entry.offset.inMilliseconds)) return false;
            final query = _query.trim().toLowerCase();
            return query.isEmpty || entry.sourceText.toLowerCase().contains(query) ||
                entry.translatedText.toLowerCase().contains(query);
          }).toList();
          return Column(
            children: [
              if (session.storageIncomplete) Padding(
                padding: const EdgeInsets.all(12),
                child: Text(context.uiText(cabinStorageWarning)),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: context.uiText('Tìm kiếm'),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(context.uiText(
                    'Khuyên dùng tai nghe khi bật phát âm để tránh tiếng dịch lọt ngược vào micro!')),
              ),
              if (_focusSource)
                TextButton(onPressed: () => setState(() => _focusSource = false),
                    child: Text(context.uiText('Xem toàn bộ phiên'))),
              if (entries.any((entry) => entry.sourceText.trim().isNotEmpty &&
                  entry.translatedText.trim().isNotEmpty))
                TextButton.icon(
                  onPressed: () => _openPractice(entries, snapshot.data!),
                  icon: const Icon(Icons.school_outlined),
                  label: Text(context.uiText('Luyện tập')),
                ),
              if (hasAudio)
                TextButton.icon(
                  onPressed: _stopPlayback,
                  icon: const Icon(Icons.stop),
                  label: Text(context.uiText('Dừng nghe')),
                ),
              Expanded(
                child: entries.isEmpty
                    ? Center(child: Text(context.uiText('Chưa có nội dung')))
                    : ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cabinFmtDuration(entry.offset)),
                                  CabinSourceText(text: entry.sourceText,
                                      focus: widget.focusSource?.matches(id: entry.id,
                                          milliseconds: entry.offset.inMilliseconds) == true
                                          ? widget.focusText : null),
                                  if (entry.translatedText.isNotEmpty)
                                    Text(entry.translatedText,
                                        style: const TextStyle(color: Color(0xFF5486D9))),
                                  Wrap(children: [
                                    TextButton.icon(
                                      onPressed: hasAudio ? () => _playSource(entry) : null,
                                      icon: const Icon(Icons.play_arrow),
                                      label: Text(context.uiText('Nghe bản gốc từ mốc này (tiếp tục phát)')),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _showEntryActions(entry),
                                      icon: const Icon(Icons.more_horiz),
                                      label: Text(context.uiText('Tùy chọn')),
                                    ),
                                  ]),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
