import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:just_audio/just_audio.dart';

import '../../tts/tts_service.dart';
import 'cabin_shadowing_screen.dart';
import '../services/cabin_shadowing_audio.dart';
import '../services/cabin_shadowing_controller.dart';
import '../models/cabin_caption.dart';
import '../widgets/cabin_study_action.dart';
import '../widgets/cabin_vocab_action.dart';
import '../models/cabin_practice_deck.dart';
import '../models/cabin_session.dart';
import '../services/stts_cabin_service.dart';
import '../services/cabin_playback_queue.dart';
import '../widgets/cabin_save_sheet.dart';

/// Listen, recall, and reveal; playback is optional and is never scored.
class CabinPracticeScreen extends StatefulWidget {
  const CabinPracticeScreen({super.key, required this.session, required this.entries,
      required this.timeline});
  final CabinSession session;
  final List<CabinTranscriptEntry> entries;
  final List<CabinTranscriptEntry> timeline;

  @override
  State<CabinPracticeScreen> createState() => _CabinPracticeScreenState();
}

class _CabinPracticeScreenState extends State<CabinPracticeScreen> {
  late final CabinPracticeDeck _deck = CabinPracticeDeck(widget.entries);
  final AudioPlayer _player = AudioPlayer();
  bool _showSource = true;
  bool _repeat = false;
  final _playback = CabinPlaybackQueue();

  Future<void> _stopPlayback() => _playback.run((_) => _player.stop());

  @override
  void dispose() {
    _playback.close();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _playSource(CabinTranscriptEntry entry) async {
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
        // setFilePath can retain a previous clip; always clear it before seek.
        await _player.setClip();
        if (!current()) return;
        final end = _deck.repeatEnd(widget.timeline, widget.session.duration);
        if (_repeat && end != null) {
          await _player.setClip(start: entry.offset, end: end);
          if (!current()) return;
          await _player.setLoopMode(LoopMode.one);
          if (!current()) return;
          await _player.seek(Duration.zero);
        } else {
          await _player.setLoopMode(LoopMode.off);
          if (!current()) return;
          await _player.seek(entry.offset);
        }
        if (!current() || SttsCabinService().isListening ||
            SttsCabinService().isPaused || SttsCabinService().isStartingSystemAudio) return;
        unawaited(_player.play().catchError((Object _) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.uiText('Lỗi'))));
        }));
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _playTranslation(CabinTranscriptEntry entry) async {
    try {
      await _playback.run((current) async {
        await _player.stop();
        if (!current()) return;
        final session = widget.session;
        final played = await SttsCabinService().replayCaption(CabinCaption(
          id: entry.id ?? '', timestamp: session.createdAt,
          sourceText: entry.sourceText, translatedText: entry.translatedText,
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

  Future<void> _shadow(CabinTranscriptEntry entry) async {
    final cabin = SttsCabinService();
    if (!cabin.reservePracticeAudio()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
          'Dừng phiên Cabin trước khi nghe lại bản ghi để tránh thu âm lặp.'))));
      return;
    }
    CabinShadowingController? controller;
    TtsPlaybackLease? ttsLease;
    var closedSafely = true;
    try {
      // Blocks other tabs/previews too, before waiting for the local player.
      ttsLease = await TtsService().blockPlayback();
      await _stopPlayback();
      if (!mounted) return;
      controller = CabinShadowingController(
        recorder: CabinLocalShadowingRecorder(),
        playback: CabinLocalShadowingPlayback(),
        createFiles: CabinLocalShadowingFiles.create,
        captureBusy: () => cabin.captureBusy,
      );
      final end = _deck.repeatEnd(widget.timeline, widget.session.duration);
      final hasAudio = widget.session.hasAudio && File(widget.session.audioPath).existsSync();
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
          CabinShadowingScreen(controller: controller!, sourceText: entry.sourceText,
              audioPath: hasAudio && end != null ? widget.session.audioPath : null,
              start: entry.offset, end: end)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    } finally {
      try {
        if (controller != null) {
          closedSafely = await controller.close();
          controller.dispose();
        }
      } finally {
        ttsLease?.release();
        cabin.releasePracticeAudio();
      }
      if (!closedSafely && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.uiText(controller?.failure == CabinShadowingFailure.cleanup
              ? 'Không thể xóa bản thu tạm. Hãy kiểm tra bộ nhớ đệm của ứng dụng.'
              : 'Không thể hoàn tất. Hãy dừng phiên Cabin, kiểm tra micro và thử lại.'))));
    }
  }

  void _move(bool forward) {
    unawaited(_stopPlayback());
    setState(() {
      if (forward) {
        _deck.next();
      } else {
        _deck.previous();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = _deck.current;
    final hasAudio = widget.session.hasAudio && File(widget.session.audioPath).existsSync();
    final repeatEnd = _deck.repeatEnd(widget.timeline, widget.session.duration);
    return Scaffold(
      appBar: AppBar(title: Text(context.uiText('Luyện tập'))),
      body: entry == null
          ? Center(child: Text(context.uiText('Chưa có nội dung')))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${_deck.index + 1} / ${_deck.entries.length} · ${cabinFmtDuration(entry.offset)}'),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.uiText('Bản gốc')),
                value: _showSource,
                onChanged: (value) => setState(() => _showSource = value),
              ),
              if (_showSource)
                SelectableText(entry.sourceText, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (hasAudio) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.uiText('Lặp lại')),
                  subtitle: Text(context.uiText(_deck.hasReportedEnd(widget.session.duration)
                      ? 'Lặp theo mốc cuối do STT cung cấp; ranh giới câu vẫn là ước lượng.'
                      : 'Lặp từ mốc này đến mốc tiếp theo hoặc hết bản ghi; ranh giới câu chỉ gần đúng.')),
                  value: _repeat && repeatEnd != null,
                  onChanged: repeatEnd == null ? null : (value) {
                    unawaited(_stopPlayback());
                    setState(() => _repeat = value);
                  },
                ),
                if (_repeat && repeatEnd != null)
                  Text('${cabinFmtDuration(entry.offset)} – ${cabinFmtDuration(repeatEnd)}'),
              ],
              OutlinedButton.icon(
                onPressed: hasAudio ? () => _playSource(entry) : null,
                icon: const Icon(Icons.play_arrow),
                label: Text(context.uiText(_repeat && repeatEnd != null
                    ? 'Nghe lại' : 'Nghe bản gốc từ mốc này (tiếp tục phát)')),
              ),
              if (hasAudio) TextButton.icon(
                onPressed: _stopPlayback,
                icon: const Icon(Icons.stop),
                label: Text(context.uiText('Dừng nghe')),
              ),
              FilledButton(
                onPressed: () => setState(_deck.toggleAnswer),
                child: Text(context.uiText(_deck.revealed ? 'Ẩn đáp án' : 'Hiện đáp án')),
              ),
              if (_deck.revealed) ...[
                Text(context.uiText('Bản dịch'), style: Theme.of(context).textTheme.labelLarge),
                SelectableText(entry.translatedText, style: Theme.of(context).textTheme.titleLarge),
                TextButton.icon(
                  onPressed: () => _playTranslation(entry), icon: const Icon(Icons.volume_up),
                  label: Text('${context.uiText('Bản dịch')} · ${context.uiText('Giọng máy')}'),
                ),
              ],
              TextButton.icon(
                onPressed: () => _shadow(entry),
                icon: const Icon(Icons.mic),
                label: Text(context.uiText('Luyện nói và nghe lại')),
              ),
              CabinStudyAction(session: widget.session, entry: entry,
                  beforeOpen: _stopPlayback),
              CabinVocabAction(session: widget.session, entry: entry,
                  beforeOpen: _stopPlayback),
              Text(context.uiText('Khuyên dùng tai nghe khi bật phát âm để tránh tiếng dịch lọt ngược vào micro!')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(
                  onPressed: _deck.canGoBack ? () => _move(false) : null,
                  child: Text(context.uiText('Trước')),
                )),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(
                  onPressed: _deck.canGoForward ? () => _move(true) : null,
                  child: Text(context.uiText('Tiếp theo')),
                )),
              ]),
            ]),
    );
  }
}
