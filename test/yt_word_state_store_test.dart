import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/youtube/models/yt_subtitle.dart';
import 'package:in4up/features/youtube/services/yt_word_state_store.dart';

void main() {
  test('serialized per-word writes preserve unrelated legacy and future values', () async {
    var disk = jsonEncode({'old': 'known', 'future': 'new-state'});
    final gate = Completer<void>();
    var writes = 0;
    final store = YtWordStateStore.forTest(
      read: () async => disk,
      write: (value) async {
        writes++;
        if (writes == 1) await gate.future;
        disk = value;
      },
    );
    addTearDown(store.dispose);
    final first = store.setStateFor(' New ', WordState.learning);
    final second = store.setStateFor('other', WordState.ignored);
    await Future<void>.delayed(Duration.zero);
    expect(writes, 1);
    gate.complete();
    await Future.wait([first, second]);
    expect(jsonDecode(disk), {'old': 'known', 'future': 'new-state', 'new': 'learning', 'other': 'ignored'});
    expect(store.stateOf('NEW'), WordState.learning);
    expect(store.stateOf('old'), WordState.known);
    expect(store.stateOf('other'), WordState.ignored);
    await store.setStateFor('New', WordState.unknown);
    expect(jsonDecode(disk), {'old': 'known', 'future': 'new-state', 'other': 'ignored'});
    expect(store.stateOf('new'), WordState.unknown);
  });

  test('corrupt map is never overwritten, failed write is not published and queue recovers', () async {
    var disk = '{bad';
    var fail = false;
    var writes = 0;
    final store = YtWordStateStore.forTest(
      read: () async => disk,
      write: (value) async {
        writes++;
        if (fail) throw StateError('disk full');
        disk = value;
      },
    );
    addTearDown(store.dispose);
    await expectLater(store.setStateFor('word', WordState.known), throwsFormatException);
    expect(writes, 0);
    expect(disk, '{bad');
    disk = '{}';
    fail = true;
    await expectLater(store.setStateFor('word', WordState.known), throwsStateError);
    expect(store.stateOf('word'), WordState.unknown);
    fail = false;
    await store.setStateFor('word', WordState.learning);
    expect(store.stateOf('word'), WordState.learning);
    expect(jsonDecode(disk), {'word': 'learning'});
  });

  test('refresh reads existing states and notifies other consumers', () async {
    var disk = '{"alpha":"known"}';
    final store = YtWordStateStore.forTest(read: () async => disk, write: (v) async { disk = v; });
    addTearDown(store.dispose);
    var notifications = 0;
    store.addListener(() => notifications++);
    await store.refresh();
    expect(store.stateOf('alpha'), WordState.known);
    disk = '{"alpha":"ignored"}';
    await store.refresh();
    expect(store.stateOf('alpha'), WordState.ignored);
    expect(notifications, 2);
  });
}
