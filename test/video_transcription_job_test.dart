import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/services/video_transcription_job.dart';
import 'package:in4up_stt/models/stt_result.dart';

SttSegment segment(double start, double end, String text) => SttSegment(
  id: 0, uid: '', startSeconds: start, endSeconds: end,
  text: text, words: const [], avgConfidence: 1,
);

void main() {
  test('segments preserve start/end, clamp to duration, sort and reject invalid', () {
    final cues = VideoTranscriptionJob.cuesFromSegments([
      segment(4, 12, ' later '),
      segment(-1, 2.5, 'first'),
      segment(6, 5, 'invalid'),
      segment(2, 3, '  '),
      segment(double.nan, 3, 'invalid'),
    ], const Duration(seconds: 10));
    expect(cues, hasLength(2));
    expect(cues.first.start, Duration.zero);
    expect(cues.first.end, const Duration(milliseconds: 2500));
    expect(cues.first.text, 'first');
    expect(cues.last.start, const Duration(seconds: 4));
    expect(cues.last.end, const Duration(seconds: 10));
    expect(cues.last.text, 'later');
  });
}
