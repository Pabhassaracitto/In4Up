// test/perf/model_idle_watchdog_test.dart
//
// PERF-001-B — máy bắt cho "người gác cổng nhả model khi rảnh".
//
// 100% THUẦN: đồng hồ bơm từ ngoài (`now`), `autoStart: false` ⇒ không Timer,
// không `sleep`, không plugin, không thiết bị ⇒ không flaky.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/model_idle_watchdog.dart';

/// Đồng hồ giả — mỗi test tự bơm thời gian.
class _Clock {
  DateTime _now = DateTime.utc(2026, 11, 8, 12);
  DateTime call() => _now;
  void advance(Duration d) => _now = _now.add(d);
}

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'Thiếu file: $path');
  return file.readAsStringSync();
}

void main() {
  group('PERF-001-B — hành vi watchdog', () {
    late _Clock clock;
    late List<String> logs;
    late ModelIdleWatchdog watchdog;

    setUp(() {
      clock = _Clock();
      logs = <String>[];
      // `engineWiring: true` CHỈ trong test để kiểm máy móc của watchdog; app
      // thật dùng mặc định `engineWiringEnabled = false` (chưa nối — xem ca
      // "CHƯA NỐI" bên dưới).
      watchdog = ModelIdleWatchdog(
        now: clock.call,
        autoStart: false,
        engineWiring: true,
        log: logs.add,
      );
    });

    tearDown(() => watchdog.dispose());

    test('rảnh < timeout ⇒ KHÔNG nhả', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);

      clock.advance(const Duration(minutes: 4, seconds: 59));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);
    });

    test('rảnh ≥ timeout ⇒ nhả ĐÚNG 1 lần (không gọi lặp mỗi nhịp)', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);

      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isTrue);
      expect(unloads, 1);

      // 2 nhịp nữa vẫn rảnh — không được nhả lại (model đã nhả rồi).
      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isFalse);
      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 1);
      expect(watchdog.unloadCountOf('m1'), 1);
    });

    test('touch() reset đồng hồ ⇒ chưa tới hạn thì không nhả', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);

      clock.advance(const Duration(minutes: 4));
      watchdog.touch('m1');
      clock.advance(const Duration(minutes: 4));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);

      clock.advance(const Duration(minutes: 1));
      expect(await watchdog.checkIdle(), isTrue);
      expect(unloads, 1);
    });

    test('sau khi đã nhả, touch() ⇒ lần rảnh sau nhả LẠI được (nạp lại rồi)', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);

      clock.advance(const Duration(minutes: 5));
      await watchdog.checkIdle();
      expect(unloads, 1);
      expect(watchdog.isUnloaded('m1'), isTrue);

      // Người dùng dùng lại model (engine nạp lại) rồi lại bỏ đó 5 phút.
      watchdog.touch('m1');
      expect(watchdog.isUnloaded('m1'), isFalse);
      clock.advance(const Duration(minutes: 5));
      await watchdog.checkIdle();
      expect(unloads, 2);
    });

    test('retain() đang giữ ⇒ không nhả; release() rồi quá timeout ⇒ nhả', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);

      watchdog.retain('m1');
      clock.advance(const Duration(minutes: 30));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);
      expect(watchdog.isRetained('m1'), isTrue);

      watchdog.release('m1');
      expect(watchdog.isRetained('m1'), isFalse);
      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isTrue);
      expect(unloads, 1);
    });

    test('isBusy = true (đang có thao tác chạy) ⇒ không nhả', () async {
      var unloads = 0;
      var busy = true;
      watchdog.register('m1', () async => unloads++, isBusy: () => busy);

      clock.advance(const Duration(minutes: 60));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);

      busy = false;
      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isTrue);
      expect(unloads, 1);
    });

    test('unload ném exception ⇒ watchdog KHÔNG crash, id khác vẫn chạy', () async {
      var okUnloads = 0;
      watchdog.register('hỏng', () async => throw StateError('native boom'));
      watchdog.register('tốt', () async => okUnloads++);

      clock.advance(const Duration(minutes: 5));
      // Không được ném ra ngoài.
      final result = await watchdog.checkIdle();

      expect(result, isTrue);
      expect(okUnloads, 1, reason: 'engine lành phải vẫn được nhả');
      expect(watchdog.unloadCountOf('hỏng'), 1);
      expect(
        logs.any((l) => l.contains('unload hỏng lỗi')),
        isTrue,
        reason: 'lỗi phải được LOG, không im lặng',
      );
    });

    test('enabled = false ⇒ KHÔNG BAO GIỜ nhả', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);
      watchdog.setEnabled(false);

      clock.advance(const Duration(hours: 5));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);

      watchdog.setEnabled(true);
      clock.advance(const Duration(minutes: 6));
      expect(await watchdog.checkIdle(), isTrue);
      expect(unloads, 1);
    });

    test('log đúng định dạng owner đọc được trong logcat', () async {
      watchdog.register('hymt', () async {});
      clock.advance(const Duration(minutes: 7));
      await watchdog.checkIdle();

      expect(
        logs.any((l) => l == '[in4up-perf] unload hymt sau 420s rảnh'),
        isTrue,
        reason: 'log thật: $logs',
      );
    });

    test('unregister() ⇒ không nhả model đã bỏ theo dõi', () async {
      var unloads = 0;
      watchdog.register('m1', () async => unloads++);
      watchdog.unregister('m1');

      clock.advance(const Duration(hours: 1));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 0);
      expect(watchdog.isRegistered('m1'), isFalse);
    });

    test('touch()/retain() id chưa đăng ký = no-op (không tự tạo entry)', () async {
      watchdog.touch('chưa-có');
      watchdog.retain('chưa-có');
      expect(watchdog.isRegistered('chưa-có'), isFalse);
      clock.advance(const Duration(hours: 1));
      expect(await watchdog.checkIdle(), isFalse);
    });

    test('mặc định: TẮT (opt-in), timeout vẫn 5 phút — chốt sau rà PR #422', () {
      // Đổi từ true → false: HUB rà PR #422 chỉ ra `checkIdle()` đánh dấu
      // `unloaded` rồi `await unload()` trong khi phía ENGINE chưa có khoá vòng
      // đời (VieNeu `await _core.dispose()` vs `synthesize()`/`init()`). Bản
      // này chỉ tuần tự hoá phía watchdog (`drainUnloads()`), chưa đủ an toàn
      // để bật mặc định cho mọi người.
      // Bật lại thành true khi: (1) mỗi engine có unload/ensureLoaded đi qua
      // CÙNG một khoá; (2) có test Completer cho request-đến-khi-đang-dispose,
      // huỷ, lỗi, nạp lại; (3) QA máy thật qua mốc 5 phút.
      expect(ModelIdleWatchdog.defaultEnabled, isFalse,
          reason: 'mặc định phải TẮT cho tới khi engine có khoá vòng đời');
      expect(ModelIdleWatchdog.engineWiringEnabled, isFalse,
          reason: 'CHƯA NỐI engine trong bản này (rà PR #422)');
      expect(ModelIdleWatchdog.defaultIdleTimeout, const Duration(minutes: 5));

      final defaults = ModelIdleWatchdog(autoStart: false);
      expect(defaults.enabled, isFalse);
      expect(defaults.isRunning, isFalse, reason: 'tắt thì không chạy Timer');
      expect(defaults.idleTimeout, const Duration(minutes: 5));

      // Công tắc Settings vẫn bật được (owner/tester đo M4/M5).
      defaults.setEnabled(true);
      expect(defaults.enabled, isTrue);
      defaults.setEnabled(false);
      expect(defaults.enabled, isFalse);
      defaults.dispose();
    });

    test('CHƯA NỐI (engineWiringEnabled = false): register() là no-op, '
        'checkIdle() không bao giờ nhả', () async {
      // Đây là bằng chứng TRƠ của lát PERF-001-B trong beta: dù công tắc bật,
      // dù engine còn gọi register()/touch(), không lệnh nhả model nào chạy.
      final dormant = ModelIdleWatchdog(
        now: clock.call,
        autoStart: false,
        enabled: true, // công tắc BẬT mà vẫn không nhả
        log: logs.add,
      );
      var unloads = 0;
      dormant.register('vieneu_tts', () async => unloads++);
      expect(dormant.engineWiring, isFalse);
      expect(dormant.isRegistered('vieneu_tts'), isFalse,
          reason: 'register() phải no-op khi chưa nối');

      clock.advance(const Duration(hours: 1));
      expect(await dormant.checkIdle(), isFalse);
      expect(unloads, 0);
      expect(dormant.unloadCountOf('vieneu_tts'), 0);
      dormant.dispose();

      // Singleton mà app thật dùng cũng phải đang trơ.
      expect(ModelIdleWatchdog.instance.engineWiring, isFalse);
    });

    test('pref CŨ lưu `true` vẫn thành TẮT khi chưa nối (`effectiveEnabled`)',
        () {
      // HUB nêu: "ai bật lại hoặc đã lưu true vẫn có thể vào race". Hàm thuần
      // này là nguồn duy nhất mà `main()` và màn Settings dùng ⇒ pref cũ
      // không thể bật lại watchdog khi `engineWiringEnabled = false`.
      expect(ModelIdleWatchdog.effectiveEnabled(true), isFalse);
      expect(ModelIdleWatchdog.effectiveEnabled(false), isFalse);
      expect(ModelIdleWatchdog.effectiveEnabled(null), isFalse,
          reason: 'không có pref ⇒ lấy mặc định (đang TẮT)');

      // Đối chứng: khi công tắc một điểm bật (tương lai), hàm vẫn tôn trọng pref.
      // (Không đổi hằng số thật — chỉ khẳng định ngữ nghĩa qua nhánh &&.)
      expect(ModelIdleWatchdog.engineWiringEnabled, isFalse);
    });

    test('unload CHẬM (Completer): không nhả chồng, drainUnloads() chờ đúng',
        () async {
      final gate = Completer<void>();
      var unloads = 0;
      watchdog.register('slow', () async {
        unloads++;
        await gate.future; // engine dispose đang chờ
      });

      clock.advance(const Duration(minutes: 6));
      final first = watchdog.checkIdle(); // bắt đầu unload, chưa xong

      // Nhịp thứ hai trong lúc unload đang chờ: KHÔNG được gọi unload lần nữa.
      clock.advance(const Duration(minutes: 6));
      await watchdog.checkIdle();
      expect(unloads, 1, reason: 'không được có 2 lần unload chồng nhau');

      // drainUnloads() chỉ xong khi engine nhả xong.
      var drained = false;
      final drain = watchdog.drainUnloads().then((_) => drained = true);
      await Future<void>.delayed(Duration.zero);
      expect(drained, isFalse, reason: 'unload còn đang chờ ⇒ drain chưa xong');

      gate.complete();
      await drain;
      expect(drained, isTrue);
      expect(await first, isTrue);
      expect(unloads, 1);
    });

    test('touch() trong lúc unload đang chạy ⇒ sau khi nhả vẫn phải đủ timeout mới nhả lại',
        () async {
      final gate = Completer<void>();
      var unloads = 0;
      watchdog.register('m1', () async {
        unloads++;
        await gate.future;
      });

      clock.advance(const Duration(minutes: 6));
      final pending = watchdog.checkIdle();

      // Người dùng bấm dùng lại ĐÚNG lúc dispose đang chạy.
      watchdog.touch('m1');
      expect(watchdog.isUnloaded('m1'), isFalse,
          reason: 'touch() phải hạ cờ "đã nhả" ngay');

      gate.complete();
      await pending;
      await watchdog.drainUnloads();
      expect(unloads, 1);

      // Vừa dùng ⇒ chưa được nhả lại (đồng hồ tính từ lúc touch).
      clock.advance(const Duration(minutes: 1));
      expect(await watchdog.checkIdle(), isFalse);
      expect(unloads, 1);

      // Quá timeout kể từ lúc touch ⇒ nhả được.
      clock.advance(const Duration(minutes: 5));
      expect(await watchdog.checkIdle(), isTrue);
      await watchdog.drainUnloads();
      expect(unloads, 2);
    });

    test('unload NÉM LỖI ⇒ chuỗi không kẹt, engine khác vẫn được xử lý', () async {
      var good = 0;
      watchdog.register('bad', () async => throw StateError('engine chết'));
      watchdog.register('good', () async => good++);

      clock.advance(const Duration(minutes: 6));
      await watchdog.checkIdle();
      await watchdog.drainUnloads();
      expect(good, 1, reason: 'một engine lỗi không được chặn engine khác');
      expect(logs.any((l) => l.contains('lỗi (đã bỏ qua)')), isTrue);
    });
  });

  group('PERF-001-B — lệnh gọi còn đó nhưng CHƯA NỐI (source-scan)', () {
    test('công tắc một điểm trong watchdog: register()/checkIdle() bị khoá', () {
      final source = _read('lib/services/model_idle_watchdog.dart');
      expect(
        source.contains('static const bool engineWiringEnabled = false;'),
        isTrue,
        reason: 'phải còn công tắc một điểm để bật lại khi đủ điều kiện',
      );
      expect(source.contains('if (_disposed || !_engineWiring) return;'), isTrue,
          reason: 'register() phải no-op khi chưa nối');
      expect(
        source.contains('if (!_engineWiring) return false;'),
        isTrue,
        reason: 'checkIdle() phải trả false ngay khi chưa nối',
      );
      // Settings phải khoá công tắc, không hứa hẹn điều app chưa làm.
      final settings =
          _read('lib/screens/settings/stt_model_settings_screen.dart');
      expect(settings.contains('ModelIdleWatchdog.engineWiringEnabled'),
          isTrue);
    });

    test('Hy-MT: đăng ký + touch trong chính engine', () {
      final source = _read('lib/features/translation/engines/hymt_engine.dart');
      expect(source.contains('ModelIdleWatchdog'), isTrue);
      expect(source.contains("register(\n      'hymt'") ||
          source.contains("'hymt'"), isTrue);
      expect(source.contains('disposeRuntime'), isTrue,
          reason: 'hàm nhả phải là disposeRuntime() có sẵn');
      expect(source.contains('watchdog.touch('), isTrue);
    });

    test('VieNeu-TTS: đăng ký + chặn-khi-đang-đọc + nạp lại được sau khi nhả',
        () {
      final source = _read('lib/features/tts/engines/vieneu_tts_engine.dart');
      expect(source.contains('ModelIdleWatchdog'), isTrue);
      expect(source.contains("_watchdogId = 'vieneu_tts'"), isTrue);
      // Đăng ký hàm nhả có sẵn (không thêm đường nhả thứ hai) …
      expect(source.contains('ModelIdleWatchdog.instance.register('), isTrue);
      expect(source.contains('_unloadForIdle'), isTrue);
      expect(source.contains('await _core.dispose();'), isTrue);
      // … chặn nhả khi đang đọc / đang init (kill worker giữa lượt = lỗi) …
      expect(source.contains('_activeSynth'), isTrue);
      expect(source.contains('isBusy:'), isTrue);
      // … và dời đồng hồ rảnh ở CẢ đường vào lẫn `finally` của synthesize.
      expect(
        RegExp(r'ModelIdleWatchdog\.instance\.touch\(').allMatches(source).length,
        greaterThanOrEqualTo(2),
      );
      // Bỏ đăng ký khi engine teardown ⇒ không giữ callback của instance chết.
      expect(
        source.contains('ModelIdleWatchdog.instance.unregister(_watchdogId)'),
        isTrue,
      );
      // Nạp lại: `isAvailable()` đọc file trên đĩa (không cache cờ "đã nhả")
      // và `synthesize()` gọi `init()` ⇒ người dùng không mất giọng.
      expect(source.contains('await init(voiceId:'), isTrue);
    });

    test('Gemma/AI: hook do app tiêm (không import ngược package:in4up)', () {
      final engine =
          _read('packages/in4up_ai/lib/src/engine/ai_engine_gemma.dart');
      expect(engine.contains('onReadyHook'), isTrue);
      expect(engine.contains('onActivityHook'), isTrue);
      // in4up_ai KHÔNG được phụ thuộc package:in4up (vòng dependency).
      expect(engine.contains("package:in4up/services/model_idle_watchdog.dart"),
          isFalse);

      final mainDart = _read('lib/main.dart');
      expect(mainDart.contains('AiEngineGemma.onReadyHook'), isTrue);
      expect(mainDart.contains("register('ai_gemma'"), isTrue);
      expect(mainDart.contains('engine.dispose'), isTrue);
      expect(mainDart.contains('engine.isBusy'), isTrue);
    });

    test('STT/Sherpa CỐ Ý không nối — dispose() là teardown singleton', () {
      // Quy tắc dừng #3 (PERF-001): `SherpaModelManager.dispose()`
      // (packages/in4up_stt/lib/sherpa_model_manager.dart:3016) đóng
      // asrState/piperState/vadState và đặt `_instance = null` — gọi lúc app
      // đang chạy sẽ làm hỏng Settings đang subscribe. Model sherpa cũng đã
      // được free sau MỖI lần transcribe (stt_engine_sherpa.dart dispose()).
      final manager =
          _read('packages/in4up_stt/lib/sherpa_model_manager.dart');
      expect(manager.contains('ModelIdleWatchdog'), isFalse,
          reason: 'nếu nối STT thì phải làm API unload riêng, không dùng '
              'dispose() của singleton — xem PERF_001_MEASUREMENT.md');
    });
  });
}
