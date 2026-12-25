// test/listen_ab_advance_test.dart
//
// LISTEN-AB-CONTEXT-001 (THƯ-39) — lặp A–B theo ngữ cảnh qua ENGINE player
// thật (`PlayerProvider.advanceLoopToNext`, đường production mà nút UI gọi),
// không chỉ hàm thuần: trong câu vẫn theo câu, ba chế độ, khoảng lặng đang
// chờ, lời xuất hiện giữa phiên, đổi bài không nhiễm mốc bài cũ, và các hợp
// đồng THƯ-18 (lặp bài) không bị luồng lặp tiếp giẫm lên.
//
// Đăng ký vào `listen_playback_queue_test.dart` — ma trận CI chỉ chạy các
// file liệt kê sẵn và workflow là nam châm (không thêm được).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart' hide RepeatMode;
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/loop_advance.dart';
import 'package:in4up/models/repeat_mode.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/screens/listen_mode/services/recent_audio_service.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

void main() => registerListenAbAdvanceTests();

void registerListenAbAdvanceTests() {
  group('LISTEN-AB-CONTEXT-001 — advanceLoopToNext (engine thật)', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    Duration s(num seconds) =>
        Duration(milliseconds: (seconds * 1000).round());

    AudioQueueItem track(String name) => AudioQueueItem(
          source: 'https://example.test/$name.mp3',
          title: name,
        );

    late FakeQueueAudio audio;
    late FakeQueueStorage storage;
    late UnderstandProvider understand;
    late PlayerProvider player;

    List<LrcLine> linesAt(List<num> seconds) => [
          for (final sec in seconds)
            LrcLine(timestamp: s(sec), text: 'Câu mốc $sec'),
        ];

    /// Mốc của bài ĐANG PHÁT tại thời điểm bấm — đúng cách UI production đọc.
    List<Duration> currentLineStarts() =>
        [for (final line in understand.lrcLines) line.timestamp];

    Future<void> settleQueue() async {
      await Future<void>.delayed(Duration.zero);
      await player.queueIdle;
      await Future<void>.delayed(Duration.zero);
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

    Future<void> startOneTrack() async {
      await player.startQueue([track('a')]);
      await settleQueue();
    }

    test('preview không di chuyển vùng; advance trong câu ra câu kế tiếp',
        () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18), startImmediately: false);

      final preview = player.previewNextLoopAdvance(currentLineStarts());
      expect(preview, isNotNull);
      expect(preview!.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(12));
      expect(player.loopEnd, s(18));

      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));
      expect(audio.seeks, contains(s(20)));
    });

    test('Theo câu + không lời ⇒ giữ vùng, không seek, basis rõ ràng', () async {
      await startOneTrack();
      player.setLoopAdvanceMode(LoopAdvanceMode.sentence);
      player.setLoop(s(5), s(8), startImmediately: false);
      final seeksBefore = audio.seeks.length;

      final result = player.advanceLoopToNext(currentLineStarts());

      expect(result.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(player.loopStart, s(5));
      expect(player.loopEnd, s(8));
      expect(audio.seeks.length, seeksBefore);
    });

    test('Theo khoảng: có lời vẫn theo đúng B−A; chế độ giữ qua clearLoop',
        () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoopAdvanceMode(LoopAdvanceMode.interval);
      player.setLoop(s(12), s(18), startImmediately: false);

      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));

      // Lựa chọn của phiên: clearLoop (kể cả qua đổi bài) không resets nó,
      // và một player mới luôn bắt đầu ở Tự động — không lưu qua khởi động.
      player.clearLoop();
      expect(player.loopAdvanceMode, LoopAdvanceMode.interval);
      final fresh = PlayerProvider(
        audioService: FakeQueueAudio(),
        storage: FakeQueueStorage(),
        initializeSttService: false,
        loadCachedLrc: false,
      );
      addTearDown(fresh.dispose);
      expect(fresh.loopAdvanceMode, LoopAdvanceMode.auto);
    });

    test('lời xuất hiện giữa phiên: không tự đổi vùng, áp từ lần bấm tiếp',
        () async {
      await startOneTrack();
      player.setLoop(s(2), s(5), startImmediately: false);

      // Chưa có lời: Tự động đi theo khoảng như cũ.
      var result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(5));
      expect(player.loopEnd, s(8));

      // STT xong giữa phiên: nạp lời — vùng đang lặp giữ nguyên tuyệt đối.
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      expect(player.loopStart, s(5));
      expect(player.loopEnd, s(8));

      // Lần bấm tiếp theo mới theo câu (A=5 nằm gọn trong câu 0–10 ⇒ 10–20).
      result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(10));
      expect(player.loopEnd, s(20));
    });

    test('lời bị xóa giữa phiên: lần bấm tới theo khoảng, không mốc giả',
        () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18), startImmediately: false);

      understand.clear();
      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(result.hasValidSentenceMarkers, isFalse);
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    test('đổi bài: mốc bài cũ không nhiễm bài mới', () async {
      await player.startQueue([track('a'), track('b')]);
      await settleQueue();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18), startImmediately: false);

      await player.nextTrack();
      await settleQueue();
      expect(player.currentSongPath, contains('b.mp3'));
      // Player clear UnderstandProvider khi đổi bài (đường production).
      expect(understand.lrcLines, isEmpty);

      player.setLoop(s(12), s(18), startImmediately: false);
      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));
    });

    test('đang chờ khoảng lặng: advance vẫn ra câu kế tiếp, không kẹt gap',
        () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setGapDuration(0.1);
      player.setLoop(s(12), s(18), gapSeconds: 0.1, startImmediately: false);

      // Chạm B ⇒ engine vào khoảng lặng chờ.
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(player.isWaitingGap, isFalse);
    });

    test('lòng câu cuối: giữ vùng + lastSentence (mọi chế độ theo câu)',
        () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(42), s(48), startImmediately: false);

      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.lastSentence);
      expect(result.reachedEnd, isTrue);
      expect(player.loopStart, s(42));
      expect(player.loopEnd, s(48));
    });

    test('không giẫm lên lặp bài THƯ-18 khi advance A–B', () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setRepeatMode(RepeatMode.one);
      player.setLoop(s(12), s(18), startImmediately: false);

      player.advanceLoopToNext(currentLineStarts());

      expect(player.loopStart, s(20));
      expect(player.repeatMode, RepeatMode.one);
      expect(player.repeatTrack, isTrue);
    });

    // ── Nghiệm thu Hub THƯ-39 (2026-12-24) ────────────────────────────────

    test('advance giữ số lần + khoảng lặng đã chọn; bộ đếm đoạn mới về 0',
        () async {
      await startOneTrack();
      player.setLoop(s(12), s(18),
          repeatCount: 5, gapSeconds: 0, startImmediately: false);
      // Đếm 2 vòng qua đường engine thật (gap 0 ⇒ seek về A, không chờ).
      player.checkLoopPosition(s(18), s(17.9));
      await Future<void>.delayed(Duration.zero);
      player.checkLoopPosition(s(18), s(17.9));
      await Future<void>.delayed(Duration.zero);
      expect(player.loopCount, 2);

      player.setGapDuration(2); // khác mặc định của mode (0) — phải giữ
      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.reachedEnd, isFalse);
      expect(player.maxLoopCount, 5);
      expect(player.gapDuration, 2.0);
      // Quy ước đã chốt: đoạn mới là phiên đếm mới (_loopCount reset).
      expect(player.loopCount, 0);
    });

    test('advance giữ vô hạn (0 lần) — setLoop không áp mặc định lên lựa '
        'chọn của người dùng', () async {
      await startOneTrack();
      player.setLoop(s(12), s(18),
          repeatCount: 5, gapSeconds: 0, startImmediately: false);
      player.setMaxLoopCount(0);

      player.advanceLoopToNext(currentLineStarts());

      expect(player.maxLoopCount, 0);
    });

    test('span ngắn theo khoảng giữ đúng B−A qua player (1.0–1.2 ⇒ '
        '1.2–1.4, không nới 400 ms)', () async {
      await startOneTrack();
      player.setLoop(s(1), s(1.2), startImmediately: false);

      final result = player.advanceLoopToNext(currentLineStarts());

      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(1.2));
      expect(player.loopEnd, s(1.4));
    });

    test('dữ liệu không đủ tin cậy qua player: vùng trải nhiều câu ⇒ '
        'khoảng khai rõ; mốc đơn + Theo câu ⇒ dừng', () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(25), startImmediately: false);

      var result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(result.hasValidSentenceMarkers, isTrue);
      expect(player.loopStart, s(25));
      expect(player.loopEnd, s(38));

      understand.loadLrcLines(linesAt([10]));
      player.setLoopAdvanceMode(LoopAdvanceMode.sentence);
      player.setLoop(s(12), s(18), startImmediately: false);
      result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(player.loopStart, s(12));
      expect(player.loopEnd, s(18));
    });

    test('đang chờ khoảng lặng bấm lặp tiếp: không seek A cũ, phát tiếp '
        'từ A mới, timer cũ bị hủy', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.3, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);
      final seekCountBefore = audio.seeks.length;
      final playsBefore = audio.plays.length;

      final result = player.advanceLoopToNext(currentLineStarts());

      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      // Đường cũ qua toggleLoopPause seek về A cũ (12) trước rồi mới tới
      // A mới — đường an toàn chỉ seek A mới.
      expect(audio.seeks.sublist(seekCountBefore), [s(20)]);
      await Future<void>.delayed(Duration.zero);
      expect(audio.plays.length, greaterThan(playsBefore));

      // Timer gap cũ (0.3 s) đã bị hủy: chờ quá hạn không seek thêm.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(audio.seeks.sublist(seekCountBefore), [s(20)]);
      expect(player.loopStart, s(20));
      expect(player.isWaitingGap, isFalse);
    });

    test('race gap: seek cũ treo completer, advance xong hoàn tất muộn '
        'không ghi đè vị trí, không play sai', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      // Người dùng bỏ qua khoảng lặng: _onGapEnded bắt đầu seek A cũ
      // nhưng seek bị treo trên completer để điều khiển thứ tự hoàn thành.
      final gate = Completer<void>();
      audio.seekGate = gate;
      player.toggleLoopPause();
      await Future<void>.delayed(Duration.zero);
      expect(audio.seeks, contains(s(12)));
      expect(player.isWaitingGap, isFalse);

      // Bấm lặp tiếp khi seek cũ đang treo:
      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      await Future<void>.delayed(Duration.zero);
      expect(audio.currentState.position, s(20));
      final playsBefore = audio.plays.length;

      // Seek cũ hoàn tất MUỘN (đảo thứ tự): callback cũ đã bị vô hiệu —
      // không ghi đè vị trí về 12, không tự play thêm.
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.currentState.position, s(20));
      expect(audio.plays.length, playsBefore);
      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));
    });

    test('race gap khi advance không di chuyển: callback cũ bị vô hiệu, '
        'không play thừa', () async {
      await startOneTrack();
      await player.play();
      player.setLoopAdvanceMode(LoopAdvanceMode.sentence);
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      final gate = Completer<void>();
      audio.seekGate = gate;
      player.toggleLoopPause();
      await Future<void>.delayed(Duration.zero);

      final playsBefore = audio.plays.length;
      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(player.loopStart, s(12));
      await Future<void>.delayed(Duration.zero);
      // Kết thúc khoảng lặng an toàn đã phát tiếp đúng một lần từ A.
      expect(audio.plays.length, playsBefore + 1);
      expect(audio.currentState.position, s(12));

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.plays.length, playsBefore + 1);
      expect(audio.currentState.position, s(12));
    });

    test('pause trong gap rồi advance: không tự phát lại', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);
      await player.pause();
      final playsBefore = audio.plays.length;

      final result = player.advanceLoopToNext(currentLineStarts());

      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.plays.length, playsBefore);
    });

    // ── Nghiệm thu Hub vòng 2: lời từng phần (partial STT) ────────────────
    // Callback production (`onPartialResult`/`partialResultStream`) nạp
    // partial qua `loadLrcLines(..., complete: false)` dưới guard
    // `_isCurrentAudio(path, generation)`; test đi qua đúng đường ghi đó
    // vào UnderstandProvider rồi qua player/UI-path thật.

    test('partial [0,10] đang chạy: Tự động theo khoảng (không câu cuối), '
        'Theo câu báo chưa đủ', () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      expect(understand.lrcLinesComplete, isFalse);
      player.setLoop(s(12), s(18), startImmediately: false);

      var result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(18));
      expect(player.loopEnd, s(24));

      player.setLoopAdvanceMode(LoopAdvanceMode.sentence);
      player.setLoop(s(12), s(18), startImmediately: false);
      result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(player.loopStart, s(12));
      expect(player.loopEnd, s(18));
    });

    test('hoàn tất bổ sung câu: áp căn cứ mới từ lần bấm tiếp; hoàn tất '
        'thật ở câu cuối mới báo lastSentence', () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      player.setLoop(s(12), s(18), startImmediately: false);

      // STT hoàn tất: nạp toàn bộ lời (complete mặc định) — vùng không tự đổi.
      understand.loadLrcLines(linesAt([0, 10, 20, 30]));
      expect(understand.lrcLinesComplete, isTrue);
      expect(player.loopStart, s(12));
      expect(player.loopEnd, s(18));

      var result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      expect(player.loopEnd, s(30));

      // Hoàn tất thật và A nằm trong câu cuối (30–) ⇒ lastSentence hợp lệ.
      player.setLoop(s(32), s(38), startImmediately: false);
      result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.lastSentence);
      expect(player.loopStart, s(32));
      expect(player.loopEnd, s(38));
    });

    test('hủy STT giữa chừng: lời từng phần vẫn chưa hoàn chỉnh, không '
        'thành câu cuối', () async {
      await startOneTrack();
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      // Hủy job: không có lần nạp hoàn chỉnh nào — cờ giữ nguyên false.
      expect(understand.lrcLinesComplete, isFalse);
      player.setLoop(s(12), s(18), startImmediately: false);

      final result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(18));
    });

    test('đổi bài: cờ hoàn chỉnh reset theo bài mới; mốc partial của bài '
        'cũ không tạo tuyên bố câu cuối', () async {
      await player.startQueue([track('a'), track('b')]);
      await settleQueue();
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      expect(understand.lrcLinesComplete, isFalse);

      await player.nextTrack();
      await settleQueue();
      expect(player.currentSongPath, contains('b.mp3'));
      // Đường production clear UnderstandProvider khi đổi bài (kể cả cờ).
      expect(understand.lrcLines, isEmpty);
      expect(understand.lrcLinesComplete, isFalse);

      // Late partial của job cũ (đã qua guard ở nơi gọi) vẫn chỉ là
      // partial: Tự động theo khoảng, tuyệt đối không lastSentence.
      understand.loadLrcLines(linesAt([0, 10]), complete: false);
      player.setLoop(s(12), s(18), startImmediately: false);
      final result = player.advanceLoopToNext(
        currentLineStarts(),
        markersComplete: understand.lrcLinesComplete,
      );
      expect(result.basis, LoopAdvanceBasis.interval);
      expect(player.loopStart, s(18));
    });

    // ── Nghiệm thu Hub vòng 2: thứ tự seek mới → play khi chờ gap ────────

    test('gap: completer treo seek MỚI — không play trước khi seek xong, '
        'xong thì play tại A mới', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      final gate = Completer<void>();
      audio.seekGate = gate;
      final playsBefore = audio.plays.length;

      final result = player.advanceLoopToNext(currentLineStarts());
      expect(result.basis, LoopAdvanceBasis.sentence);
      expect(player.loopStart, s(20));
      await Future<void>.delayed(Duration.zero);
      // Seek tới A mới đang treo: chưa được phát (đường cũ play ngay).
      expect(audio.plays.length, playsBefore);

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.plays.length, playsBefore + 1);
      expect(audio.currentState.position, s(20));
    });

    test('gap: pause trong lúc seek mới đang treo — hoàn tất seek không '
        'tự phát', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      final gate = Completer<void>();
      audio.seekGate = gate;
      player.advanceLoopToNext(currentLineStarts());
      await Future<void>.delayed(Duration.zero);
      await player.pause();
      final playsBefore = audio.plays.length;

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.plays.length, playsBefore);
      expect(audio.currentState.position, s(20));
    });

    test('gap: đổi bài trong lúc seek mới đang treo — hoàn tất muộn '
        'không tự phát trên bài mới', () async {
      await startOneTrack();
      await player.play();
      understand.loadLrcLines(linesAt([0, 10, 20, 30, 40]));
      player.setLoop(s(12), s(18),
          gapSeconds: 0.5, repeatCount: 5, startImmediately: false);
      player.checkLoopPosition(s(18), s(17.9));
      expect(player.isWaitingGap, isTrue);

      final gate = Completer<void>();
      audio.seekGate = gate;
      player.advanceLoopToNext(currentLineStarts());
      await Future<void>.delayed(Duration.zero);

      await player.startQueue([track('z')]);
      await settleQueue();
      final playsBefore = audio.plays.length;

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(audio.plays.length, playsBefore);
    });
  });
}
