import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finished sessions expose review and both playback paths', () {
    final sessions = File('lib/features/cabin/screens/cabin_sessions_screen.dart')
        .readAsStringSync();
    final review = File('lib/features/cabin/screens/cabin_session_review_screen.dart')
        .readAsStringSync();
    expect(sessions, contains('CabinSessionReviewScreen(session: session)'));
    expect(sessions, contains('unsaved || hasText'));
    expect(review, contains('CabinSessionStore.instance.loadEntries'));
    expect(review, contains('_player.seek(entry.offset)'));
    expect(review, contains('SttsCabinService().replayCaption'));
    expect(review, contains('entry.targetLang ?? session.targetLang'));
    expect(review, contains('entry.translatedText.trim().isEmpty'));
    expect(review, contains('session.hasAudio && File(session.audioPath).existsSync()'));
    expect(review, contains('Giọng máy'));
    expect(review, contains('mutateEntry(widget.session, id'));
    expect(review, contains('mutateEntry(widget.session, id, delete: true)'));
    expect(review, contains('CabinPracticeScreen(session: widget.session, entries: entries,'));
    expect(review, contains('entry.id == null ? null'));
    expect(review, contains('SttsCabinService().isListening'));
    expect(review, contains('Clipboard.setData'));
  });
}
