import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/cabin_caption.dart';
import '../models/cabin_practice_deck.dart';
import '../models/cabin_session.dart';
import '../services/stts_cabin_service.dart';
import '../widgets/cabin_save_sheet.dart';

/// Listen, recall, and reveal; playback is optional and is never scored.
class CabinPracticeScreen extends StatefulWidget {
  const CabinPracticeScreen({super.key, required this.session, required this.entries});
  final CabinSession session;
  final List<CabinTranscriptEntry> entries;

  @override
  State<CabinPracticeScreen> createState() => _CabinPracticeScreenState();
}

class _CabinPracticeScreenState extends State<CabinPracticeScreen> {
  late final CabinPracticeDeck _deck = CabinPracticeDeck(widget.entries);
  final AudioPlayer _player = AudioPlayer();
  bool _showSource = true;

  @override
  void dispose() {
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
      await _player.stop();
      await _player.setFilePath(widget.session.audioPath);
      await _player.seek(entry.offset);
      unawaited(_player.play().catchError((Object _) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Lỗi'))));
      }));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    }
  }

  Future<void> _playTranslation(CabinTranscriptEntry entry) async {
    await _player.stop();
    final session = widget.session;
    final played = await SttsCabinService().replayCaption(CabinCaption(
      id: entry.id ?? '', timestamp: session.createdAt,
      sourceText: entry.sourceText, translatedText: entry.translatedText,
      sourceLang: entry.sourceLang ?? session.sourceLang,
      targetLang: entry.targetLang ?? session.targetLang,
    ));
    if (!played && mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Lỗi'))));
  }

  void _move(bool forward) {
    unawaited(_player.stop());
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
              OutlinedButton.icon(
                onPressed: hasAudio ? () => _playSource(entry) : null,
                icon: const Icon(Icons.play_arrow),
                label: Text(context.uiText('Nghe bản gốc từ mốc này (tiếp tục phát)')),
              ),
              if (hasAudio) TextButton.icon(
                onPressed: () => _player.stop(), icon: const Icon(Icons.stop),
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
