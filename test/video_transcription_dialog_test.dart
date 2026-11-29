import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/video/models/video_info.dart';
import 'package:in4up/features/video/services/video_transcription_job.dart';
import 'package:in4up/features/video/widgets/video_transcript_confirmation.dart';
import 'package:in4up/features/video/widgets/video_transcription_dialog.dart';
import 'package:in4up_stt/models/stt_config.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up_stt/stt_service_facade.dart';

class MissingModelSession implements VideoTranscriptionSession {
  bool disposed = false;
  @override
  Future<void> initialize() async {}
  @override
  WhisperModelLevel? bestModel(String language) => null;
  @override
  bool modelReady(WhisperModelLevel level) => false;
  @override
  Stream<SttProgress> get progress => const Stream.empty();
  @override
  Future<SttTranscribeOutput> transcribe(String path, SttConfig config) =>
      throw StateError('Should not transcribe without a model');
  @override
  void cancel() {}
  @override
  void dispose() { disposed = true; }
}

void main() {
  testWidgets('replacement needs explicit confirmation; dismissal cancels', (tester) async {
    bool? decision;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
        TextButton(onPressed: () async { decision = await confirmVideoTranscriptReplacement(context); },
            child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Create a new transcript?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(decision, isFalse);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(decision, isTrue);
  });

  testWidgets('missing model offers a working route to model management', (tester) async {
    final session = MissingModelSession();
    var completed = false;
    final video = VideoInfo(id: 'id', title: 'video', filePath: '/video',
        duration: const Duration(seconds: 10), addedAt: DateTime(2026));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
        TextButton(onPressed: () async {
          final cues = await showVideoTranscriptionDialog(context, video,
              jobFactory: () => VideoTranscriptionJob(session: session),
              modelManagerBuilder: (_) => Scaffold(
                appBar: AppBar(), body: const Text('Model manager test page')));
          completed = cues == null;
        }, child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(session.disposed, isTrue);
    await tester.tap(find.text('Open Manage AI Models'));
    await tester.pumpAndSettle();
    expect(find.text('Model manager test page'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });
}
