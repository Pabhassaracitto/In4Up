import 'dart:async';
import 'dart:io';

import 'package:in4up/core/language/localized_material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/cabin_caption.dart';
import '../models/cabin_session.dart';
import '../services/cabin_session_store.dart';
import '../services/stts_cabin_service.dart';
import '../widgets/cabin_save_sheet.dart';

/// Review a finished journal without changing its data or copying its audio.
class CabinSessionReviewScreen extends StatefulWidget {
  const CabinSessionReviewScreen({super.key, required this.session});

  final CabinSession session;

  @override
  State<CabinSessionReviewScreen> createState() => _CabinSessionReviewScreenState();
}

class _CabinSessionReviewScreenState extends State<CabinSessionReviewScreen> {
  final _player = AudioPlayer();
  late final Future<List<CabinTranscriptEntry>> _entries =
      CabinSessionStore.instance.loadEntries(widget.session);
  String _query = '';

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _playSource(CabinTranscriptEntry entry) async {
    try {
      await _player.stop();
      await _player.setFilePath(widget.session.audioPath);
      await _player.seek(entry.offset);
      unawaited(_player.play());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))),
        );
      }
    }
  }

  Future<void> _readTranslation(CabinTranscriptEntry entry) async {
    await _player.stop();
    if (!mounted) return;
    final session = widget.session;
    await SttsCabinService().replayCaption(CabinCaption(
      id: entry.id ?? '',
      timestamp: session.createdAt,
      sourceText: entry.sourceText,
      translatedText: entry.translatedText,
      sourceLang: entry.sourceLang ?? session.sourceLang,
      targetLang: entry.targetLang ?? session.targetLang,
    ));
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
            final query = _query.trim().toLowerCase();
            return query.isEmpty || entry.sourceText.toLowerCase().contains(query) ||
                entry.translatedText.toLowerCase().contains(query);
          }).toList();
          return Column(
            children: [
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
              if (hasAudio)
                TextButton.icon(
                  onPressed: () => _player.stop(),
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
                                  Text(entry.sourceText),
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
                                      onPressed: entry.translatedText.trim().isEmpty
                                          ? null : () => _readTranslation(entry),
                                      icon: const Icon(Icons.volume_up),
                                      label: Text('${context.uiText('Bản dịch')} · ${context.uiText('Giọng máy')}'),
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
