// test/listen_multi_file_queue_test.dart
//
// LISTEN-MULTI-FILE-001 (THƯ-38) — nối nhiều tệp vào hàng đợi tab Nghe
// không làm mất hàng đợi hay trạng thái phát. Đăng ký vào
// `test/listen_playback_queue_test.dart` (có trong ma trận listen_queue_tests.yml
// và app_analyze.yml; `.github/workflows/*` là file nam châm không đổi được).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart' hide RepeatMode;
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/repeat_mode.dart';
import 'package:in4up/providers/player/playback_queue_controller.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/listen_mode/services/recent_audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

void main() => registerListenMultiFileQueueTests();

void registerListenMultiFileQueueTests() {
  AudioQueueItem track(String name) => AudioQueueItem(
        source: 'https://example.test/$name.mp3',
        title: name,
      );

  Future<void> flushEvents() => Future<void>.delayed(Duration.zero);

  Future<void> settleQueue(PlayerProvider player) async {
    await flushEvents();
    await player.queueIdle;
    await flushEvents();
  }

  group('LISTEN-MULTI-FILE-001 — PlaybackQueueController.append', () {
    late List<String> loads;
    late List<String> starts;
    late int changes;
    late PlaybackQueueController queue;

    setUp(() {
      loads = [];
      starts = [];
      changes = 0;
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return isCurrent();
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () => changes++,
      );
    });

    tearDown(() => queue.dispose());

    test('append rỗng / item missing là no-op, không báo đổi', () async {
      await queue.replace([track('a')]);
      final before = changes;
      expect(queue.append(const []), 0);
      expect(queue.append([const AudioQueueItem.missing('gone')]), 0);
      expect(queue.items.map((e) => e.source), ['https://example.test/a.mp3']);
      expect(changes, before);
    });

    test('append giữ nguyên activeIndex/cursor/failedIndices và nối đúng thứ tự',
        () async {
      await queue.replace([track('a'), track('b')], startIndex: 1);
      // Đánh dấu một ô thất bại để chứng minh chỉ số cũ không bị dịch chuyển.
      expect(await queue.advanceAfterPlaybackError(), isFalse);
      expect(queue.failedIndices, {1});
      final before = queue.activeIndex;
      final beforeCursor = queue.cursor;
      final beforeChanges = changes;
      final beforeLoads = List<String>.from(loads);

      expect(queue.append([track('c'), track('d'), track('e')]), 3);

      expect(queue.activeIndex, before);
      expect(queue.cursor, beforeCursor);
      expect(queue.failedIndices, {1});
      expect(queue.canGoNext, isTrue);
      expect(queue.items.map((e) => e.title), ['a', 'b', 'c', 'd', 'e']);
      expect(changes, beforeChanges + 1);
      // Không nạp lại bài hiện tại, không gọi engine.
      expect(loads, beforeLoads);
    });

    test('bài nối tiếp theo phát theo đúng thứ tự khi hết bài / bấm bài sau',
        () async {
      await queue.replace([track('a')]);
      queue.append([track('b'), track('c')]);
      expect(starts, ['https://example.test/a.mp3']);

      expect(await queue.advanceAfterCompletion(), isTrue);
      expect(starts, [
        'https://example.test/a.mp3',
        'https://example.test/b.mp3',
      ]);
      expect(await queue.next(), isTrue);
      expect(starts, [
        'https://example.test/a.mp3',
        'https://example.test/b.mp3',
        'https://example.test/c.mp3',
      ]);
      expect(queue.canGoNext, isFalse);
    });

    test('repeat-all quay vòng bao gồm cả bài vừa nối', () async {
      await queue.replace([track('a'), track('b')]);
      queue.append([track('c')]);
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(starts.last, 'https://example.test/b.mp3');
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(starts.last, 'https://example.test/c.mp3');
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(starts.last, 'https://example.test/a.mp3');
    });

    test('append giữa lúc đang nạp bài không huỷ generation đang chạy',
        () async {
      final gate = Completer<void>();
      final entered = Completer<void>();
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          if (item.source.endsWith('a.mp3')) {
            entered.complete();
            await gate.future;
          }
          return isCurrent();
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () => changes++,
      );

      final pending = queue.replace([track('a')]);
      await entered.future;
      expect(queue.isLoading, isTrue);
      expect(queue.append([track('b'), track('c')]), 2);
      expect(queue.isLoading, isTrue);
      expect(queue.cursor, 0);

      gate.complete();
      expect(await pending, isTrue);
      expect(queue.activeIndex, 0);
      expect(starts, ['https://example.test/a.mp3']);
      expect(queue.items.map((e) => e.title), ['a', 'b', 'c']);
    });

    test('giữ quy tắc hiện có: cùng nguồn có thể đứng ở nhiều vị trí hàng đợi',
        () async {
      await queue.replace([track('a')]);
      expect(queue.append([track('a')]), 1);
      expect(queue.items.map((e) => e.title), ['a', 'a']);
      expect(await queue.advanceAfterCompletion(), isTrue);
      expect(starts, ['https://example.test/a.mp3', 'https://example.test/a.mp3']);
    });

    test('keepCurrentOnly rồi append vẫn nối sau bài hiện tại', () async {
      await queue.replace([track('a'), track('b'), track('c')]);
      queue.keepCurrentOnly();
      expect(queue.items.map((e) => e.title), ['a']);
      expect(queue.append([track('d')]), 1);
      expect(queue.items.map((e) => e.title), ['a', 'd']);
      expect(queue.activeIndex, 0);
      expect(await queue.advanceAfterCompletion(), isTrue);
      expect(starts.last, 'https://example.test/d.mp3');
    });
  });

  group('LISTEN-MULTI-FILE-001 — PlayerProvider.enqueue (engine giả lập)', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    late FakeQueueAudio audio;
    late FakeQueueStorage storage;
    late PlayerProvider player;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final recent = RecentAudioService();
      recent.invalidateCache();
      await recent.clearAll();
      audio = FakeQueueAudio();
      storage = FakeQueueStorage();
      player = PlayerProvider(
        audioService: audio,
        storage: storage,
        initializeSttService: false,
        loadCachedLrc: false,
      );
    });

    tearDown(() async {
      player.dispose();
      await flushEvents();
      await RecentAudioService().clearAll();
    });

    test('thêm khi đang phát: giữ bài hiện tại, trạng thái phát, repeat và lịch sử nạp',
        () async {
      final a = track('a');
      await player.startQueue([a]);
      await settleQueue(player);
      final loadsBefore = List<String>.from(audio.loads);
      final playsBefore = List<String?>.from(audio.plays);
      player.setRepeatMode(RepeatMode.all);
      final added = player.enqueue([track('b'), track('c')]);

      expect(added, 2);
      expect(player.queueItems.map((e) => e.title), ['a', 'b', 'c']);
      expect(player.queueIndex, 0);
      expect(player.currentSongPath, a.source);
      expect(player.repeatMode, RepeatMode.all);
      expect(player.wantsPlayback, isTrue);
      expect(audio.loads, loadsBefore); // KHÔNG nạp lại / KHÔNG dừng bài
      expect(audio.plays, playsBefore);
      expect(audio.stops, 0);

      audio.complete();
      await settleQueue(player);
      expect(player.queueIndex, 1);
      audio.complete();
      await settleQueue(player);
      expect(player.queueIndex, 2);
      audio.complete(); // RepeatMode.all → quay về đầu (đã gồm bài cũ)
      await settleQueue(player);
      expect(player.queueIndex, 0);
      expect(audio.plays, [
        ...playsBefore,
        'https://example.test/b.mp3',
        'https://example.test/c.mp3',
        'https://example.test/a.mp3',
      ]);
    });

    test('enqueue rỗng là no-op; clearUpcomingQueue rồi enqueue an toàn',
        () async {
      final a = track('a');
      await player.startQueue([a, track('old')]);
      await settleQueue(player);
      expect(player.enqueue(const []), 0);
      expect(player.queueItems.map((e) => e.title), ['a', 'old']);

      player.clearUpcomingQueue();
      expect(player.queueItems.map((e) => e.title), ['a']);
      expect(player.enqueue([track('new')]), 1);
      expect(player.queueItems.map((e) => e.title), ['a', 'new']);
      expect(player.queueIndex, 0);
    });

    test('chọn bài trong đoạn vừa nối hoạt động bình thường', () async {
      await player.startQueue([track('a')]);
      await settleQueue(player);
      player.enqueue([track('b'), track('c')]);
      expect(await player.selectQueueItem(2), isTrue);
      await settleQueue(player);
      expect(player.queueIndex, 2);
      expect(player.currentSongPath, 'https://example.test/c.mp3');
    });
  });
}
