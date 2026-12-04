import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';

import '../../../features/shadowing/widgets/shadowing_analysis_notice.dart';
import '../../../features/shadowing/widgets/word_speak_check.dart';
import '../../../features/tts/tts_service.dart';

/// Recording practice for a review word. STT text is not an acoustic
/// pronunciation assessment; never present its match as a phoneme score.
class ReviewSpeechPractice extends StatefulWidget {
  const ReviewSpeechPractice({
    super.key,
    required this.word,
    required this.language,
  });

  final String word;
  final String language;

  @override
  State<ReviewSpeechPractice> createState() => _ReviewSpeechPracticeState();
}

class _ReviewSpeechPracticeState extends State<ReviewSpeechPractice> {
  late WordSpeakCheckController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _newController();
  }

  WordSpeakCheckController _newController() => WordSpeakCheckController(
        transcriptOnly: true,
        language: widget.language,
      );

  @override
  void didUpdateWidget(covariant ReviewSpeechPractice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.word != widget.word || oldWidget.language != widget.language) {
      _controller.dispose();
      _controller = _newController();
    }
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
      builder: (context, _) {
        final phase = _controller.phase;
        final recording = phase == WordSpeakCheckPhase.recording;
        final analyzing = phase == WordSpeakCheckPhase.analyzing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              key: const Key('review-speech-record'),
              onPressed: analyzing
                  ? null
                  : () => _controller.toggle(
                        widget.word,
                        beforeRecord: () => TtsService().stop(),
                      ),
              icon: Icon(recording ? Icons.stop : Icons.mic_none),
              label: Text(context.uiText(recording
                  ? 'Dừng ghi âm'
                  : 'Ghi âm và xem lời nhận dạng')),
            ),
            Text(
              context.uiText('Lời nhận dạng chỉ để tham khảo, không đánh giá độ chính xác phát âm.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (analyzing)
              Text(context.uiText('Đang nhận dạng…')),
            if (phase == WordSpeakCheckPhase.error)
              ShadowingAnalysisNotice(
                code: _controller.errorCode ?? 'recognition_error',
              ),
            if (phase == WordSpeakCheckPhase.result &&
                _controller.transcript != null)
              ReviewSpeechTranscript(
                transcript: _controller.transcript!,
                onPlayRecording: _controller.hasRecording
                    ? _controller.playRecording
                    : null,
              ),
          ],
        );
      },
    );
  }
}

/// Displays verbatim user content separately from localized UI chrome.
class ReviewSpeechTranscript extends StatelessWidget {
  const ReviewSpeechTranscript({
    super.key,
    required this.transcript,
    this.onPlayRecording,
  });

  final String transcript;
  final VoidCallback? onPlayRecording;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.uiText('Máy nhận dạng:')),
          material.Text(transcript, key: const Key('review-speech-transcript')),
          if (onPlayRecording != null)
            TextButton.icon(
              onPressed: onPlayRecording,
              icon: const Icon(Icons.play_arrow),
              label: Text(context.uiText('Nghe lại bản ghi')),
            ),
        ],
      );
}
