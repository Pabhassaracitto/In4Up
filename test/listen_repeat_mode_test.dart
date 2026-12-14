// test/listen_repeat_mode_test.dart
//
// LISTEN-REPEAT-001 (THU-18) — nút lặp ba trạng thái tab Nghe: không lặp /
// lặp một bài / lặp toàn danh sách. Nguồn phát giả lập (FakeQueueAudio) như
// các test Listen khác: kiểm engine THẬT chứ không mock icon.
//
// Hợp đồng được test ở đây:
//   1. Ba trạng thái chuyển đủ vòng + đồng bộ với menu cũ (setLoopCount).
//   2. Hết bài theo từng trạng thái: đi tiếp/dừng, lặp bài, quay đầu hàng.
//   3. An toàn: hàng rỗng, một bài, đổi hàng giữa chừng, hủy callback cũ.
//   4. Tương tác A–B / số lần hữu hạn / khoảng lặng — không hai chế độ mâu thuẫn.
//   5. Bài trước/bài sau hoạt động hợp lý theo trạng thái.

import 'package:flutter_test/flutter_test.dart' hide RepeatMode;
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/playback_state.dart';
import 'package:in4up/models/repeat_mode.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/listen_mode/services/recent_audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

/// Đăng ký vào `listen_playback_queue_test.dart` — ma trận CI chỉ chạy các
/// file liệt kê sẵn và `.github/workflows/*` là nam châm (không thêm được).
/// Nhóm ngoài cùng để setUp/tearDown chỉ áp cho nhóm test này.
void main() => registerListenRepeatModeTests();

void registerListenRepeatModeTests() {
  group('LISTEN-REPEAT-001 — lặp theo trạng thái (engine thật)', () {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Helper nội bộ — không khai top-level để không đè `track()` của file host.
  AudioQueueItem track(String name) => AudioQueueItem(
        source: 'https://example.test/$name.mp3',
        title: name,
      );

  late FakeQueueAudio audio;
  late FakeQueueStorage storage;
  late PlayerProvider player;
  var playerDisposed = false;

  Future<void> flushEvents() => Future<void>.delayed(Duration.zero);

  Future<void> settleQueue() async {
    await flushEvents();
    await player.queueIdle;
    await flushEvents();
  }

  /// Chờ một vòng lặp bài hoàn tất (delay 150 ms trong handleRepeatTrack).
  Future<void> settleRepeat() =>
      Future<void>.delayed(const Duration(milliseconds: 180));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final recent = RecentAudioService();
    recent.invalidateCache();
    await recent.clearAll();
    audio = FakeQueueAudio();
    storage = FakeQueueStorage();
    playerDisposed = false;
    player = PlayerProvider(
      audioService: audio,
      storage: storage,
      initializeSttService: false,
      loadCachedLrc: false,
    );
  });

  tearDown(() async {
    if (!playerDisposed) player.dispose();
    await Future<void>.delayed(Duration.zero);
    await RecentAudioService().clearAll();
  });

  group('1 — chuyển đủ ba trạng thái (một nguồn sự thật)', () {
    test('cycleRepeatMode vòng tắt → một bài → toàn danh sách → tắt', () async {
      expect(player.repeatMode, RepeatMode.off);
      expect(player.repeatTrack, isFalse); // alias cũ đọc cùng nguồn

      player.cycleRepeatMode();
      expect(player.repeatMode, RepeatMode.one);
      expect(player.repeatTrack, isTrue);

      player.cycleRepeatMode();
      expect(player.repeatMode, RepeatMode.all);

      player.cycleRepeatMode();
      expect(player.repeatMode, RepeatMode.off);
      expect(player.repeatTrack, isFalse);
    });

    test('menu cũ setLoopCount đồng bộ với repeatMode (0 / 2 / -1)', () async {
      player.setLoopCount(2);
      expect(player.repeatMode, RepeatMode.one);
      expect(player.maxLoopCount, 2);

      player.setLoopCount(-1); // chip ∞ cũ
      expect(player.repeatMode, RepeatMode.one);
      expect(player.maxLoopCount, -1);

      player.setLoopCount(0); // chip Tắt cũ
      expect(player.repeatMode, RepeatMode.off);
      expect(player.maxLoopCount, 0);
    });

    test('setRepeatMode(one) từ nút dọn số lần hữu hạn cũ', () async {
      player.setLoopCount(3);
      expect(player.maxLoopCount, 3);
      player.setRepeatMode(RepeatMode.off);
      player.setMaxLoopCount(3); // bộ đếm idle (popup A–B)
      player.setRepeatMode(RepeatMode.one);
      expect(player.repeatMode, RepeatMode.one);
      expect(player.maxLoopCount, 0); // nút "một bài" = phiên vô hạn
      expect(player.loopCount, 0);
    });

    test('trạng thái sống sót qua đổi bài và đổi hàng đợi', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await player.nextTrack();
      expect(player.currentSongPath, b.source);
      expect(player.repeatMode, RepeatMode.one);

      await player.startQueue([track('c')]);
      expect(player.repeatMode, RepeatMode.one);
    });
  });

  group('2 — hết bài theo từng trạng thái', () {
    test('off: đi tiếp rồi dừng ở bài cuối (hành vi cũ giữ nguyên)', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      await flushEvents();
      audio.complete();
      await settleQueue();
      expect(player.queueIndex, 1);
      audio.complete();
      await settleQueue();
      expect(player.queueIndex, 1);
      expect(player.wantsPlayback, isFalse);
      expect(audio.plays, [a.source, b.source]);
    });

    test('one: hết bài tự phát lại bài hiện tại, kể cả ở bài cuối',
        () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete();
      await settleRepeat();
      expect(player.queueIndex, 0); // không chuyển bài
      expect(audio.plays, [a.source, a.source]);

      audio.complete();
      await settleRepeat();
      expect(player.queueIndex, 0);
      expect(audio.plays, [a.source, a.source, a.source]);

      // Ở bài CUỐI của hàng đợi vẫn lặp, không dừng.
      await player.nextTrack();
      expect(player.queueIndex, 1);
      await flushEvents();
      audio.complete();
      await settleRepeat();
      expect(player.queueIndex, 1);
      expect(audio.plays.last, b.source);
    });

    test('all: hết bài cuối quay về đầu hàng đợi và tiếp tục', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.all);
      expect(player.canGoNextTrack, isTrue); // hàng đợi thành vòng
      await flushEvents();

      audio.complete(); // a → b
      await settleQueue();
      expect(player.queueIndex, 1);
      expect(audio.plays, [a.source, b.source]);

      audio.complete(); // b → quay đầu
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(audio.plays, [a.source, b.source, a.source]);
      expect(player.currentSongPath, a.source);
      expect(player.wantsPlayback, isTrue);
    });

    test('all: hàng một bài quay về chính nó — an toàn, không kẹt', () async {
      final solo = track('solo');
      await player.startQueue([solo]);
      player.setRepeatMode(RepeatMode.all);
      await flushEvents();

      audio.complete();
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(audio.plays, [solo.source, solo.source]);
      expect(player.wantsPlayback, isTrue);
    });
  });

  group('3 — an toàn: rỗng / đổi hàng / hủy callback cũ', () {
    test('hàng đợi rỗng: bật lặp không crash, không có gì để phát', () async {
      expect(await player.startQueue(const []), isFalse);
      player.cycleRepeatMode(); // → one
      player.cycleRepeatMode(); // → all
      player.cycleRepeatMode(); // → off
      await flushEvents();
      expect(player.queueItems, isEmpty);
      expect(player.wantsPlayback, isFalse);
      expect(player.canGoNextTrack, isFalse);
      expect(player.canGoPreviousTrack, isFalse);
    });

    test('đổi hàng giữa lúc lặp một bài đang chờ: callback cũ bị hủy',
        () async {
      final a = track('a');
      final b = track('b');
      final c = track('c');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete(); // bắt đầu delay150 ms của handleRepeatTrack
      await flushEvents();
      expect(await player.startQueue([c]), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 220));

      // Không có lần "phát lại a" nào của callback cũ; chỉ c phát một lần.
      expect(audio.plays, [a.source, c.source]);
      expect(player.currentSongPath, c.source);
      expect(player.queueIndex, 0);
      expect(player.repeatMode, RepeatMode.one); // chế độ vẫn giữ
    });

    test('dừng trong lúc delay lặp: không tự phát lại', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete();
      await flushEvents();
      await player.pause();
      await Future<void>.delayed(const Duration(milliseconds: 220));

      expect(audio.plays, [a.source]);
      expect(player.wantsPlayback, isFalse);
      expect(audio.currentState.status, isNot(PlaybackStatus.playing));
    });
  });

  group('4 — tương tác A–B / số lần hữu hạn / khoảng lặng', () {
    test('lặp hữu hạn 2×: hết 2 vòng thì về off và chuyển bài', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setLoopCount(2);
      expect(player.repeatMode, RepeatMode.one);
      expect(player.maxLoopCount, 2);
      await flushEvents();

      audio.complete(); // vòng 1
      await settleRepeat();
      expect(player.queueIndex, 0);
      expect(audio.plays, [a.source, a.source]);
      expect(player.repeatMode, RepeatMode.one);

      audio.complete(); // vòng 2 đạt giới hạn → off → chuyển bài
      await settleQueue();
      expect(player.queueIndex, 1);
      expect(audio.plays.last, b.source);
      expect(player.repeatMode, RepeatMode.off);
      expect(player.maxLoopCount, 0);
    });

    test('A–B có ưu tiên: lặp toàn danh sách không quấy vòng A–B', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setLoop(
        const Duration(seconds: 10),
        const Duration(seconds: 20),
        startImmediately: false,
      );
      player.setRepeatMode(RepeatMode.all);
      await flushEvents();

      // Completion trong lúc A–B đang chạy: không chuyển bài, không quay đầu.
      audio.complete();
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(audio.plays, [a.source]);

      // Vượt mốc B: A–B tự quay về A — chế độ lặp không giành quyền.
      audio.position(const Duration(seconds: 21));
      await flushEvents();
      expect(player.isWaitingGap, isFalse); // gap = 0 ⇒ seek thẳng
      expect(audio.seeks.last, const Duration(seconds: 10));
      expect(player.queueIndex, 0);
      expect(player.repeatMode, RepeatMode.all); // trạng thái không bị xoá
    });

    test('khoảng lặng + lặp một bài: chờ gap rồi mới phát lại', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setGapDuration(0.05);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete();
      await flushEvents();
      expect(player.isWaitingGap, isTrue); // đang chờ khoảng lặng
      // gap 50 ms + delay 150 ms của handleRepeatTrack ≈ 200 ms.
      await Future<void>.delayed(const Duration(milliseconds: 280));
      expect(player.isWaitingGap, isFalse);
      expect(audio.plays, [a.source, a.source]);
      expect(player.queueIndex, 0);
      expect(player.repeatMode, RepeatMode.one);
    });
  });

  group('5 — bài trước / bài sau theo trạng thái', () {
    test('all: trước ở đầu quay về cuối, sau ở cuối quay về đầu', () async {
      final a = track('a');
      final b = track('b');
      final c = track('c');
      await player.startQueue([a, b, c]);
      player.setRepeatMode(RepeatMode.all);
      await flushEvents();

      expect(player.canGoPreviousTrack, isTrue); // đầu hàng + all ⇒ vòng tròn
      expect(await player.previousTrack(), isTrue);
      expect(player.queueIndex, 2);

      expect(player.canGoNextTrack, isTrue); // cuối hàng + all
      expect(await player.nextTrack(), isTrue);
      expect(player.queueIndex, 0);
    });

    test('one: nút trước/sau điều hướng bình thường như cũ', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      expect(player.canGoNextTrack, isTrue);
      expect(await player.nextTrack(), isTrue);
      expect(player.queueIndex, 1);
      // Ở bài cuối + lặp MỘT bài: không phải vòng hàng đợi ⇒ giữ tắt.
      expect(player.canGoNextTrack, isFalse);
      expect(await player.nextTrack(), isFalse);
      expect(player.queueIndex, 1);

      expect(await player.previousTrack(), isTrue);
      expect(player.queueIndex, 0);
      expect(player.canGoPreviousTrack, isFalse);
    });
  });

  group('6 — hủy callback cũ khi đổi chế độ giữa chừng', () {
    test('one→all giữa delay: không replay bài cũ, đi tiếp bài sau', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete(); // dispatch lặp một bài → cửa sổ chờ ~150 ms
      await Future<void>.delayed(const Duration(milliseconds: 10));
      player.setRepeatMode(RepeatMode.all); // đổi chế độ trong cửa sổ chờ
      await settleRepeat(); // callback cũ tự hủy khi chạm checkpoint
      await settleQueue(); // xử lý lại theo `all`: đi tiếp bài sau

      expect(player.queueIndex, 1);
      expect(player.currentSongPath, b.source);
      expect(audio.plays, [a.source, b.source]); // a KHÔNG phát lại lần 2
      expect(player.wantsPlayback, isTrue);
    });

    test('one→all giữa delay ở bài cuối: quay vòng, không replay', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await player.nextTrack();
      expect(player.queueIndex, 1);
      await flushEvents();

      audio.complete(); // hết bài CUỐI ở chế độ one → chờ replay
      await Future<void>.delayed(const Duration(milliseconds: 10));
      player.setRepeatMode(RepeatMode.all);
      await settleRepeat();
      await settleQueue();

      expect(player.queueIndex, 0); // quay vòng theo all
      expect(player.currentSongPath, a.source);
      expect(audio.plays, [a.source, b.source, a.source]); // b chỉ phát 1 lần
      expect(player.wantsPlayback, isTrue);
    });

    test('one→off giữa delay: đi tiếp bài sau, không kẹt bài đã hết', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      player.setRepeatMode(RepeatMode.off);
      await settleRepeat();
      await settleQueue();

      expect(player.queueIndex, 1);
      expect(audio.plays, [a.source, b.source]);
      expect(player.wantsPlayback, isTrue);
    });

    test('one→all trong khoảng lặng: hủy replay cũ, đi tiếp bài sau', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setGapDuration(0.05);
      player.setRepeatMode(RepeatMode.one);
      await flushEvents();

      audio.complete();
      await flushEvents();
      expect(player.isWaitingGap, isTrue); // đang trong gap của lặp một bài
      player.setRepeatMode(RepeatMode.all); // đổi chế độ giữa gap
      await settleRepeat();
      await settleQueue();

      expect(player.isWaitingGap, isFalse);
      expect(player.queueIndex, 1); // đi tiếp theo all, không replay a
      expect(audio.plays, [a.source, b.source]);
      expect(player.wantsPlayback, isTrue);
    });
  });

  group('7 — lỗi khi lặp toàn danh sách (LISTEN-REPEAT-001)', () {
    test('repeat-all: lỗi giữa hàng đi tiếp bài sau, không quay vòng', () async {
      final a = track('a');
      final b = track('b');
      final c = track('c');
      await player.startQueue([a, b, c]);
      player.setRepeatMode(RepeatMode.all);
      await player.nextTrack(); // → b
      await flushEvents();

      audio.playbackError();
      await settleQueue();
      expect(player.queueIndex, 2); // đi tiếp c — lỗi giữa hàng không quay vòng
      expect(player.currentSongPath, c.source);
      expect(player.wantsPlayback, isTrue);
      expect(audio.plays, [a.source, b.source, c.source]);
    });

    test('repeat-all: lỗi ở bài cuối quay vòng về đầu, không bỏ vòng', () async {
      final a = track('a');
      final b = track('b');
      await player.startQueue([a, b]);
      player.setRepeatMode(RepeatMode.all);
      await player.nextTrack(); // → b (bài cuối)
      await flushEvents();

      audio.playbackError();
      await settleQueue();
      // "Bài trước" theo vòng tròn của repeat-all = bài đầu — phải quay về đó.
      expect(player.queueIndex, 0);
      expect(player.currentSongPath, a.source);
      expect(player.wantsPlayback, isTrue);
      expect(audio.plays, [a.source, b.source, a.source]);
      expect(player.queueFailedIndices, {1});
    });

    test('repeat-all: lỗi cuối lặp lại quá một vòng ngân sách thì dừng', () async {
      final solo = track('solo');
      await player.startQueue([solo]);
      player.setRepeatMode(RepeatMode.all);
      await flushEvents();

      audio.playbackError(); // lỗi ở bài cuối (duy nhất) → quay vòng lần 1
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(player.wantsPlayback, isTrue); // còn ngân sách
      expect(audio.plays.last, solo.source);

      audio.playbackError(); // hết ngân sách → dừng, không quay tiếp
      await settleQueue();
      expect(player.wantsPlayback, isFalse);
      expect(player.queueIndex, 0);
    });

    test('repeat-all: C lỗi nạp sau completion tại B ⇒ quay về A (ca HUB)',
        () async {
      final a = track('a');
      final b = track('b');
      final c = track('c');
      audio.failures.add(c.source); // c lỗi nạp
      await player.startQueue([a, b, c]);
      player.setRepeatMode(RepeatMode.all);
      await player.nextTrack(); // đang ở b
      await flushEvents();

      audio.complete(); // b hết bài → quét vòng: c lỗi nạp → quay a
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(player.currentSongPath, a.source);
      expect(player.wantsPlayback, isTrue);
      expect(audio.plays, [a.source, b.source, a.source]);
      expect(player.queueFailedIndices, contains(2));
    });

    test('repeat-all: lỗi playback giữa hàng khi phần sau lỗi nạp ⇒ quay A',
        () async {
      final a = track('a');
      final b = track('b');
      final c = track('c');
      audio.failures.add(c.source); // c lỗi nạp
      await player.startQueue([a, b, c]);
      player.setRepeatMode(RepeatMode.all);
      await player.nextTrack(); // đang ở b
      await flushEvents();

      audio.playbackError(); // lỗi decoder tại b
      await settleQueue();
      expect(player.queueIndex, 0);
      expect(player.currentSongPath, a.source);
      expect(player.wantsPlayback, isTrue);
      expect(audio.plays, [a.source, b.source, a.source]);
      expect(player.queueFailedIndices, containsAll([1, 2]));
    });
  });
  });
}
