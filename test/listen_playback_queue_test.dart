import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/audio_library_entry.dart';
import 'package:in4up/models/audio_playlist.dart';
import 'package:in4up/providers/player/playback_queue_controller.dart';

import 'listen_ab_advance_test.dart';
import 'listen_multi_file_queue_test.dart';
import 'listen_repeat_mode_test.dart';

AudioQueueItem track(String name) => AudioQueueItem(source: name, title: name);

void main() {
  test('saved playlist snapshot retains order and missing IDs', () {
    final playlist = AudioPlaylist.create('ordered')
      ..trackIds.addAll(['b', 'missing', 'a']);
    AudioLibraryEntry entry(String id) => AudioLibraryEntry(
      libraryId: id,
      uri: 'content://media/$id',
      title: id,
      addedAt: DateTime(2026),
    );
    final snapshot = AudioQueueItem.fromPlaylist(playlist, [entry('a'), entry('b')]);
    playlist.reorder(0, 3);
    expect(snapshot.map((item) => item.libraryId), ['b', 'missing', 'a']);
    expect(snapshot[1].isMissing, isTrue);
    expect(snapshot[0].source, 'content://media/b');
    expect(playlist.trackIds, ['missing', 'a', 'b']);
  });

  group('PlaybackQueueController', () {
    late List<String> loads;
    late List<String> starts;
    late List<bool> resumes;
    late PlaybackQueueController queue;

    setUp(() {
      loads = [];
      starts = [];
      resumes = [];
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          resumes.add(resume);
          return isCurrent();
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
    });

    tearDown(() => queue.dispose());

    test('empty and single-track queues have no neighbours', () async {
      expect(await queue.replace([]), isFalse);
      expect(queue.items, isEmpty);
      expect(queue.canGoPrevious, isFalse);
      expect(queue.canGoNext, isFalse);

      expect(await queue.replace([track('a')]), isTrue);
      expect(queue.activeIndex, 0);
      expect(queue.canGoPrevious, isFalse);
      expect(queue.canGoNext, isFalse);
      expect(await queue.advanceAfterCompletion(), isFalse);
      expect(starts, ['a']);
    });

    test('snapshot, next, previous and direct selection have clear policies',
        () async {
      final selected = [track('a'), track('b'), track('c')];
      expect(await queue.replace(selected, startIndex: 1), isTrue);
      selected.clear();
      expect(queue.items.length, 3);
      expect(queue.activeIndex, 1);
      expect(queue.canGoPrevious, isTrue);
      expect(queue.canGoNext, isTrue);

      expect(await queue.next(), isTrue);
      expect(queue.activeIndex, 2);
      expect(queue.canGoNext, isFalse);
      expect(await queue.previous(), isTrue);
      expect(queue.activeIndex, 1);
      expect(await queue.select(0), isTrue);
      expect(queue.canGoPrevious, isFalse);
      expect(loads, ['b', 'c', 'b', 'a']);
      expect(resumes, [true, false, false, true]);
    });

    test('the same source may occupy different queue positions', () async {
      expect(await queue.replace([track('a'), track('a')]), isTrue);
      expect(await queue.next(), isTrue);
      expect(queue.activeIndex, 1);
      expect(starts, ['a', 'a']);
    });

    test('automatic completion skips unavailable tracks without wrapping',
        () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return !item.isMissing && item.source != 'broken';
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      final items = [
        track('a'),
        const AudioQueueItem.missing('removed-id'),
        track('broken'),
        track('d'),
      ];
      expect(await queue.replace(items), isTrue);
      expect(await queue.advanceAfterCompletion(), isTrue);
      expect(queue.activeIndex, 3);
      expect(queue.failedIndices, {1, 2});
      expect(loads, ['a', '', 'broken', 'd']);
      expect(starts, ['a', 'd']);
      expect(await queue.advanceAfterCompletion(), isFalse);
    });

    test('repeat-all wraps to the head once per completion event', () async {
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      expect(await queue.advanceAfterCompletion(), isTrue); // a → b
      expect(await queue.advanceAfterCompletion(), isTrue); // b → c
      expect(queue.activeIndex, 2);
      expect(queue.canGoNext, isFalse);

      // LISTEN-REPEAT-001: hết bài cuối với lặp toàn danh sách ⇒ quay đầu.
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(queue.activeIndex, 0);
      expect(queue.cursor, 0);
      // Quay vòng vẫn bắt đầu từ đầu bài, không khôi phục vị trí cũ.
      expect(resumes.last, isFalse);

      // Một completion nữa lại đi tiếp bình thường (vòng mới, không tự quay).
      expect(await queue.advanceAfterCompletion(), isTrue);
      expect(queue.activeIndex, 1);
    });

    test('wrap on a single-track queue restarts that track, never spins',
        () async {
      expect(await queue.replace([track('solo')]), isTrue);
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(queue.activeIndex, 0);
      expect(loads, ['solo', 'solo']);
      expect(resumes, [true, false]);
      expect(queue.isLoading, isFalse);
    });

    test('wrap without an active item (empty or all failed) stops safely',
        () async {
      expect(await queue.replace([]), isFalse);
      expect(await queue.advanceAfterCompletion(wrap: true), isFalse);

      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return false;
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b')]), isFalse);
      expect(queue.activeIndex, -1);
      // Không có bài hoạt động ⇒ trả false ngay, không quét, không vòng
      // gọi vô tận kể cả khi bật lặp toàn danh sách.
      expect(await queue.advanceAfterCompletion(wrap: true), isFalse);
      expect(queue.isLoading, isFalse);
    });

    test('repeat-all error-wrap stops when the lap cannot load anything',
        () async {
      queue.dispose();
      final seen = <String>{};
      queue = PlaybackQueueController(
        // Lần đầu mỗi bài OK, mọi lần sau hỏng — quét một vòng là hết.
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return seen.add(item.source);
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      await queue.advanceAfterCompletion(); // a → b
      await queue.advanceAfterCompletion(); // b → c (bài cuối)
      expect(queue.activeIndex, 2);

      // Quay vòng lỗi: a, b, c đều hết "lần đầu" ⇒ quét hết một vòng, trả false.
      expect(await queue.advanceAfterPlaybackError(wrap: true), isFalse);
      expect(queue.activeIndex, -1);
      expect(queue.isLoading, isFalse);
      expect(queue.failedIndices, {0, 1, 2});
      // Không có bài hoạt động ⇒ lần sau trả false NGAY, không quét, không vòng.
      expect(await queue.advanceAfterPlaybackError(wrap: true), isFalse);
      expect(loads.length, 6); // 3 lần đầu + 3 lần quét — không thêm
    });

    test('repeat-all completion laps back to a good track before the failure',
        () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return item.source != 'c'; // c lỗi nạp vĩnh viễn
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      await queue.advanceAfterCompletion(); // → b
      expect(queue.activeIndex, 1);

      // Ca HUB: [A tốt, B xong, C lỗi nạp] — quét vòng phải tìm A,
      // không chết ở cuối hàng.
      expect(await queue.advanceAfterCompletion(wrap: true), isTrue);
      expect(queue.activeIndex, 0);
      expect(queue.failedIndices, contains(2));
      expect(loads, ['a', 'b', 'c', 'a']);
      expect(queue.isLoading, isFalse);
    });

    test('repeat-all playback error mid-queue laps to the good track before',
        () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return item.source != 'c';
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      await queue.advanceAfterCompletion(); // → b
      expect(queue.activeIndex, 1);

      expect(await queue.advanceAfterPlaybackError(wrap: true), isTrue);
      expect(queue.activeIndex, 0);
      expect(queue.failedIndices, containsAll([1, 2]));
      expect(loads, ['a', 'b', 'c', 'a']);
      expect(queue.isLoading, isFalse);
    });

    test('without wrap a mid-queue failure still ends at the tail (no lap)',
        () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return item.source != 'c';
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      await queue.advanceAfterCompletion(); // → b

      expect(await queue.advanceAfterCompletion(), isFalse);
      expect(queue.activeIndex, -1);
      expect(loads, ['a', 'b', 'c']); // không quay lại a
      expect(queue.isLoading, isFalse);
    });

    test('a lap is cancelled when the intent changes mid-scan', () async {
      queue.dispose();
      final gate = Completer<void>();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          if (item.source == 'c') await gate.future;
          return item.source != 'c';
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      expect(await queue.replace([track('a'), track('b'), track('c')]), isTrue);
      await queue.advanceAfterCompletion(); // → b

      final pending = queue.advanceAfterCompletion(wrap: true);
      await pumpEventQueue(); // vòng quét đã tới c và bị kẹp ở gate
      queue.cancelPending(); // đổi/hủy intent giữa chừng
      gate.complete();
      expect(await pending, isFalse);
      expect(loads, ['a', 'b', 'c']); // không tải thêm sau khi hủy
      expect(queue.isLoading, isFalse);
    });

    test('all remaining files failing terminates and leaves errors visible',
        () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          loads.add(item.source);
          return item.source == 'a';
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      await queue.replace([track('a'), track('b'), track('c')]);
      expect(await queue.advanceAfterCompletion(), isFalse);
      expect(loads, ['a', 'b', 'c']);
      expect(queue.failedIndices, {1, 2});
      expect(queue.activeIndex, -1);
      expect(queue.cursor, 2);
      expect(queue.isLoading, isFalse);
      expect(queue.canGoNext, isFalse);
    });

    test('a manual failure does not silently select another item', () async {
      queue.dispose();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async => item.source != 'b',
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      await queue.replace([track('a'), track('b'), track('c')]);
      expect(await queue.next(), isFalse);
      expect(queue.cursor, 1);
      expect(queue.activeIndex, -1);
      expect(queue.failedIndices, {1});
      expect(starts, ['a']);
      expect(await queue.next(), isTrue);
      expect(starts, ['a', 'c']);
    });

    test('rapid requests serialize loading and only the latest can start',
        () async {
      queue.dispose();
      final waiting = Completer<bool>();
      final entered = Completer<void>();
      var activeLoads = 0;
      var maxActiveLoads = 0;
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          activeLoads++;
          if (activeLoads > maxActiveLoads) maxActiveLoads = activeLoads;
          loads.add(item.source);
          if (item.source == 'b') {
            entered.complete();
            await waiting.future;
          }
          activeLoads--;
          return isCurrent();
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      await queue.replace([track('a'), track('b'), track('c')]);
      final first = queue.next();
      await entered.future;
      final second = queue.next();
      expect(queue.cursor, 2);
      waiting.complete(true);
      expect(await first, isFalse);
      expect(await second, isTrue);
      expect(loads, ['a', 'b', 'c']);
      expect(starts, ['a', 'c']);
      expect(maxActiveLoads, 1);
      expect(queue.activeIndex, 2);
    });

    test('clear invalidates an in-flight load and preserves no queue', () async {
      queue.dispose();
      final waiting = Completer<bool>();
      final entered = Completer<void>();
      queue = PlaybackQueueController(
        loadTrack: (item, resume, initial, isCurrent) async {
          entered.complete();
          await waiting.future;
          return isCurrent();
        },
        onLoaded: (item) => starts.add(item.source),
        onChanged: () {},
      );
      final pending = queue.replace([track('a')]);
      await entered.future;
      queue.clear();
      waiting.complete(true);
      expect(await pending, isFalse);
      await queue.whenIdle;
      expect(queue.items, isEmpty);
      expect(queue.activeIndex, -1);
      expect(starts, isEmpty);
    });
  });

  // LISTEN-REPEAT-001: nhóm lặp đăng ký từ file riêng (CI chạy host này).
  registerListenRepeatModeTests();

  // LISTEN-AB-CONTEXT-001 (THƯ-39): nhóm lặp A–B theo ngữ cảnh (engine thật).
  registerListenAbAdvanceTests();

  // LISTEN-MULTI-FILE-001: nối nhiều tệp vào hàng đợi (CI chạy host này).
  registerListenMultiFileQueueTests();
}
