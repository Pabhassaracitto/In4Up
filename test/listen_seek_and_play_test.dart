// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — một hành động "nhảy tới mốc + phát".
//
// HUB rà 2027-01-02: `seek()` chỉ chuyển tiếp `_audioService.seek`, còn
// `play()` có `_intentGeneration` riêng ⇒ `await seek(); await play();` có thể
// để lời gọi `play()` CŨ ghi đè một ý định MỚI HƠN (pause / đổi bài). Bộ kiểm
// này khoá `PlayerProvider.seekAndPlay`:
//   • seek đúng mốc rồi phát, trả `true`;
//   • pause chen giữa ⇒ KHÔNG phát, trả `false`;
//   • đổi bài chen giữa ⇒ KHÔNG phát bài mới, trả `false`;
//   • không có nguồn ⇒ không seek bừa;
//   • kẹp mốc âm / vượt độ dài;
//   • `expectedSource` lệch ⇒ không làm gì;
//   • KHÔNG xoá vùng A–B đang đặt.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/playback_state.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/screens/listen_mode/services/recent_audio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

Duration s(num seconds) =>
    Duration(milliseconds: (seconds * 1000).round());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AudioQueueItem track(String name) => AudioQueueItem(
        source: 'https://example.test/$name.mp3',
        title: name,
      );

  late FakeQueueAudio audio;
  late FakeQueueStorage storage;
  late UnderstandProvider understand;
  late PlayerProvider player;

  Future<void> settleQueue() async {
    await Future<void>.delayed(Duration.zero);
    await player.queueIdle;
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> startOneTrack([String name = 'a']) async {
    await player.startQueue([track(name)]);
    await settleQueue();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final recent = RecentAudioService();
    recent.invalidateCache();
    await recent.clearAll();
    audio = FakeQueueAudio();
    storage = FakeQueueStorage();
    understand = UnderstandProvider();
    player = PlayerProvider(
      understandProvider: understand,
      audioService: audio,
      storage: storage,
      initializeSttService: false,
      loadCachedLrc: false,
    );
  });

  tearDown(() async {
    player.dispose();
    understand.dispose();
    await Future<void>.delayed(Duration.zero);
    await RecentAudioService().clearAll();
  });

  test('seek đúng mốc rồi phát, trả true', () async {
    await startOneTrack();
    final playsBefore = audio.plays.length;

    expect(await player.seekAndPlay(s(5)), isTrue);

    expect(audio.seeks.last, s(5));
    expect(audio.plays.length, playsBefore + 1);
    expect(audio.currentState.status.name, 'playing');
  });

  test('PAUSE chen giữa seek ⇒ không phát, trả false', () async {
    await startOneTrack();
    final playsBefore = audio.plays.length;

    // `FakeQueueAudio.seek()` tự lấy và XOÁ `seekGate` khi bắt đầu seek, nên
    // phải giữ tham chiếu của chính mình để mở cổng sau.
    final gate = Completer<void>();
    audio.seekGate = gate;
    final pending = player.seekAndPlay(s(30));
    await Future<void>.delayed(Duration.zero);

    // Người dùng bấm pause khi seek còn đang treo.
    await player.pause();

    gate.complete();
    await gate.future;

    expect(await pending, isFalse, reason: 'ý định pause mới hơn phải thắng');
    expect(audio.plays.length, playsBefore, reason: 'không được tự phát lại');
  });

  test('ĐỔI BÀI chen giữa seek ⇒ không phát nhầm bài mới, trả false', () async {
    await startOneTrack('a');

    final gate = Completer<void>();
    audio.seekGate = gate;
    final pending = player.seekAndPlay(s(20), expectedSource: track('a').source);
    await Future<void>.delayed(Duration.zero);

    await player.startQueue([track('b')], autoPlay: false);
    await settleQueue();

    gate.complete();
    await gate.future;

    expect(await pending, isFalse);
    expect(
      audio.plays.where((path) => path != null && path.contains('b.mp3')),
      isEmpty,
      reason: 'seekAndPlay của bài cũ không được phát bài mới',
    );
  });

  test('SEEK KHÁC chen giữa lúc đang chờ ⇒ lệnh cũ không phát, mốc mới thắng',
      () async {
    await startOneTrack();
    final playsBefore = audio.plays.length;

    final gate = Completer<void>();
    audio.seekGate = gate;
    final pending = player.seekAndPlay(s(40));
    await Future<void>.delayed(Duration.zero);

    // Người dùng kéo thanh/sóng sang mốc khác (seek thường, KHÔNG đổi
    // `_intentGeneration`): chỉ bộ đếm seek riêng mới phát hiện được.
    await player.seek(s(7));

    gate.complete();
    await gate.future;

    expect(await pending, isFalse);
    expect(audio.plays.length, playsBefore);
    expect(audio.seeks.last, s(7), reason: 'mốc người dùng chọn phải thắng');
  });

  test('PAUSE chen ĐÚNG lúc `play` đang chờ ⇒ trả false; nói thật: lời gọi '
      'native đã gửi thì không rút lại được', () async {
    await startOneTrack();
    final playsBefore = audio.plays.length;

    final gate = Completer<void>();
    audio.playGate = gate;
    final pending = player.seekAndPlay(s(9));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    await player.pause();
    gate.complete();
    await gate.future;

    expect(await pending, isFalse);
    // GHI CHÚ: play() đã được gọi trước khi pause ⇒ tác dụng phụ native đã
    // xảy ra. Guard chỉ ngăn state/lời gọi phía sau, KHÔNG rút lại được thiết
    // bị đã phát — đây là giới hạn đã nêu trong doc của `seekAndPlay`.
    expect(audio.plays.length, playsBefore + 1);
  });

  test('seek lỗi ⇒ trả false, không ném, không phát', () async {
    await startOneTrack();
    final playsBefore = audio.plays.length;
    audio.seekThrows = true;

    expect(await player.seekAndPlay(s(5)), isFalse);
    expect(audio.plays.length, playsBefore);
  });

  test('bài đã hoàn tất ⇒ seekAndPlay phát lại được từ mốc mới', () async {
    await startOneTrack();
    audio.complete();
    await Future<void>.delayed(Duration.zero);
    expect(audio.currentState.status, PlaybackStatus.completed);

    expect(await player.seekAndPlay(Duration.zero), isTrue);
    expect(audio.currentState.status, PlaybackStatus.playing);
    expect(audio.seeks.last, Duration.zero);
  });

  test('không có nguồn ⇒ không seek bừa', () async {
    expect(player.currentSongPath, isNull);

    expect(await player.seekAndPlay(s(3)), isFalse);
    expect(audio.seeks, isEmpty);
    expect(audio.plays, isEmpty);
  });

  test('kẹp mốc: âm ⇒ 0, vượt độ dài ⇒ đúng độ dài bài', () async {
    await startOneTrack();
    final duration = player.state.duration;
    expect(duration, greaterThan(Duration.zero));

    expect(await player.seekAndPlay(const Duration(seconds: -30)), isTrue);
    expect(audio.seeks.last, Duration.zero);

    expect(await player.seekAndPlay(Duration(minutes: 5)), isTrue);
    expect(audio.seeks.last, duration);
  });

  test('`expectedSource` lệch bài hiện tại ⇒ không làm gì', () async {
    await startOneTrack('a');

    expect(
      await player.seekAndPlay(s(10), expectedSource: track('b').source),
      isFalse,
    );
    expect(audio.seeks, isEmpty);
  });

  test('KHÔNG xoá vùng A–B đang đặt', () async {
    await startOneTrack();
    player.setLoop(s(12), s(18), startImmediately: false);
    expect(player.loopStart, s(12));

    expect(await player.seekAndPlay(s(30)), isTrue);

    expect(player.loopStart, s(12));
    expect(player.loopEnd, s(18));
  });
}
