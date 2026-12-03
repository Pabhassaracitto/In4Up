// test/cabin/cabin_bg_resume_test.dart
//
// CABIN-BG-RESUME-001 — «Hồi sinh 1 chạm» sau khi app bị Android giết giữa
// phiên thu hệ thống (vuốt tắt app). Hai tầng kiểm:
//
// 1. Contract nguồn Kotlin/Dart: service START_STICKY + ACTION_IDLE + thông
//    báo hồi sinh nở CabinCaptureRequestActivity (xin consent MỚI mà không
//    cần mở app); headless WAV khi Dart chết; plugin gửi ACTION_IDLE thay vì
//    stopService; strings đủ 10 locale; Dart có API nhận+dọn bản thu ngầm.
//
// 2. Hành vi Dart thật (mock method channel + root tạm của
//    CabinSessionStore): `reviveBackgroundSession()` nhập WAV ngầm thành
//    phiên audio-only `recovered`/`unsaved`, sửa header WAV chết, dọn thư
//    mục native và KHÔNG tạo rác khi file thiếu.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/cabin/models/cabin_session.dart';
import 'package:in4up/features/cabin/services/cabin_android_capture.dart';
import 'package:in4up/features/cabin/services/cabin_session_store.dart';
import 'package:in4up/features/cabin/services/cabin_wav_writer.dart';
import 'package:in4up/features/cabin/services/stts_cabin_service.dart';

const _channel = MethodChannel('in4up/cabin_system_audio');

/// WAV "chết vì crash": header ghi data=0 (chưa kịp sửa) nhưng trên đĩa có
/// data thật — đúng trạng thái native headless để file lại cho Dart.
File writeCrashWav(Directory dir, {int dataBytes = 32000}) {
  final file = File('${dir.path}/cabin_headless.wav');
  final sink = file.openSync(mode: FileMode.write);
  sink.writeFromSync(CabinWavWriter.buildHeader(0));
  sink.writeFromSync(Uint8List(dataBytes));
  sink.closeSync();
  return file;
}

void _mockCabinChannel(
    Future<Object?>? Function(MethodCall call)? handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, handler);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // CABIN-BG-RESUME-001 — SttsCabinService() là singleton sống (dùng
  // TranslationService → GlossaryStore → Hive). Khởi tạo Hive vào thư mục
  // tạm trước khi test nào chạm service (pattern của cabin_vocab_bridge_test).
  late Directory hiveRoot;
  setUpAll(() async {
    hiveRoot = await Directory.systemTemp.createTemp('cabin_resume_hive_');
    Hive.init(hiveRoot.path);
  });
  tearDownAll(() async {
    await Hive.close();
    await hiveRoot.delete(recursive: true);
  });

  // ── Tầng 1: contract nguồn ──────────────────────────────────────────────
  group('CABIN-BG-RESUME-001 — contract native', () {
    final service = File(
        'android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioService.kt')
        .readAsStringSync();
    final plugin = File(
        'android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioPlugin.kt')
        .readAsStringSync();
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('service START_STICKY + nhánh restart intent null → hồi sinh', () {
      expect(service, contains('return START_STICKY'),
          reason: 'service phải nở lại sau khi tiến trình bị giết');
      expect(service, contains('if (intent == null)'));
      expect(service, contains('recentlyActive(this)'));
      expect(service, contains('startResumeForeground()'));
      expect(service, contains('fun markActive(context: Context)'));
      expect(service, contains('RESUME_WINDOW_MS'));
    });

    test('ACTION_IDLE — detach giữa phiên KHÔNG stopService', () {
      expect(plugin, contains('CabinSystemAudioService.ACTION_IDLE'));
      expect(plugin, contains('activity.startService('),
          reason: 'detach phải chuyển service sang trạng thái hồi sinh');
      expect(service, contains("intent.action == ACTION_IDLE"));
      expect(service, contains('teardownCapture()'));
      // Nhánh detach cũ gọi stop() → stopService: ngày nay CHỈ được dùng
      // khi người dùng chủ động dừng; ACTION_IDLE không được stopService.
      final idleBlock = service.substring(
          service.indexOf('if (intent.action == ACTION_IDLE)'),
          service.indexOf('if (intent.action != ACTION_START'));
      expect(idleBlock, isNot(contains('stopSelf')));
    });

    test('thông báo hồi sinh nở CabinCaptureRequestActivity trực tiếp', () {
      final resume = service.substring(
          service.indexOf('private fun startResumeForeground()'),
          service.indexOf('private fun teardownCapture()'));
      expect(resume, contains('CabinCaptureRequestActivity::class.java'));
      expect(resume, contains('Intent.FLAG_ACTIVITY_NEW_TASK'));
      expect(resume, contains('PendingIntent.getActivity'));
      expect(resume, contains('R.string.cabin_audio_resume_action'),
          reason: 'action «Tiếp tục thu âm» phải nằm trong thông báo');
      expect(manifest, contains('com.in4up.cabin.CabinCaptureRequestActivity'));
    });

    test('headless: PCM ghi WAV khi Dart chết, có trần dung lượng', () {
      expect(service, contains('const val EXTRA_HEADLESS'));
      expect(service, contains('class HeadlessWavSink'));
      expect(service, contains('HEADLESS_MAX_BYTES'));
      expect(service, contains('headlessSink = HeadlessWavSink(File(filesDir, BG_RESUME_DIR))'));
      // readLoop: listener null ⇒ ghi sink thay vì stopSelf.
      final readLoop = service.substring(
          service.indexOf('private fun readLoop'),
          service.indexOf('private fun fail'));
      expect(readLoop, contains('sink.write(buffer, count)'));
      expect(readLoop, contains('if (sink == null)'));
      // fail() khi headless → thông báo hồi sinh thay vì lỗi mơ hồ.
      expect(service, contains('startResumeForeground() } catch (_: Exception)'));
    });

    test('method channel nhận+dọn bản thu ngầm', () {
      expect(service, contains('fun takeBackgroundResumeWav(context: Context)'));
      expect(service, contains('fun clearBackgroundResumeWav(context: Context)'));
      expect(service, contains('if (isActiveCapture()) return null'),
          reason: 'capture đang chạy thì chưa trả file');
      expect(plugin, contains('"takeBackgroundResumeWav"'));
      expect(plugin, contains('"clearBackgroundResumeWav"'));
      final capture = File(
          'lib/features/cabin/services/cabin_android_capture.dart')
          .readAsStringSync();
      expect(capture, contains('takeBackgroundResumeWav'));
      expect(capture, contains('clearBackgroundResumeWav'));
    });

    test('Dart revive: phiên audio-only recovered qua save sheet', () {
      final stts = File(
          'lib/features/cabin/services/stts_cabin_service.dart')
          .readAsStringSync();
      expect(stts, contains('Future<CabinSession?> reviveBackgroundSession()'));
      expect(stts, contains('recovered: true'));
      expect(stts, contains('CabinWavWriter.repairHeader(session.audioPath)'));
      expect(stts, contains('isListening || isPaused || isStartingSystemAudio'),
          reason: 'đang có phiên sống ⇒ giữ file, không clear');
      final live = File('lib/features/cabin/screens/live_cabin_screen.dart')
          .readAsStringSync();
      expect(live, contains('reviveBackgroundSession()'));
      expect(live, contains('handleFinishedCabinSession(context, revived)'));
    });

    test('strings hồi sinh đủ 10 locale', () {
      for (final locale in ['values', 'values-vi', 'values-hi', 'values-ja',
        'values-my', 'values-si', 'values-th', 'values-zh', 'values-zh-rCN',
        'values-zh-rTW']) {
        final text = File(
            'android/app/src/main/res/$locale/strings_cabin_audio.xml')
            .readAsStringSync();
        expect(text, contains('name="cabin_audio_headless_body"'),
            reason: '$locale: body thu ngầm');
        expect(text, contains('name="cabin_audio_resume_action"'),
            reason: '$locale: action «Tiếp tục thu âm»');
      }
    });
  });

  // ── Tầng 2: hành vi Dart thật ───────────────────────────────────────────
  group('CABIN-BG-RESUME-001 — CabinAndroidCapture.channel', () {
    test('takeBackgroundResumeWav: map ⇒ Map<String,dynamic>', () async {
      _mockCabinChannel((call) async => {'path': '/tmp/x.wav', 'bytes': 123});
      final data = await CabinAndroidCapture.takeBackgroundResumeWav();
      expect(data, isNotNull);
      expect(data!['path'], '/tmp/x.wav');
      expect(data['bytes'], 123);
      _mockCabinChannel(null);
    });

    test('channel chết / sai kiểu ⇒ null, không ném', () async {
      // Không mock ⇒ MissingPluginException bên trong phải được nuốt.
      expect(await CabinAndroidCapture.takeBackgroundResumeWav(), isNull);
      _mockCabinChannel((call) async => 'không phải map');
      expect(await CabinAndroidCapture.takeBackgroundResumeWav(), isNull);
      _mockCabinChannel(null);
    });

    test('clearBackgroundResumeWav gọi đúng method', () async {
      final calls = <String>[];
      _mockCabinChannel((call) async {
        calls.add(call.method);
        return null;
      });
      await CabinAndroidCapture.clearBackgroundResumeWav();
      expect(calls, ['clearBackgroundResumeWav']);
      _mockCabinChannel(null);
    });
  });

  group('CABIN-BG-RESUME-001 — reviveBackgroundSession', () {
    late Directory tmpRoot;
    late Directory nativeDir;
    Object? takeResult;
    final calls = <String>[];

    setUp(() {
      tmpRoot = Directory.systemTemp.createTempSync('cabin_resume_');
      nativeDir = Directory.systemTemp.createTempSync('cabin_native_');
      CabinSessionStore.instance.debugRootOverride = tmpRoot.path;
      calls.clear();
      _mockCabinChannel((call) async {
        calls.add(call.method);
        if (call.method == 'takeBackgroundResumeWav') return takeResult;
        return null; // clearBackgroundResumeWav
      });
    });

    tearDown(() {
      _mockCabinChannel(null);
      CabinSessionStore.instance.debugRootOverride = null;
      tmpRoot.deleteSync(recursive: true);
      nativeDir.deleteSync(recursive: true);
    });

    test('nhập WAV ngầm thành phiên recovered + dọn bản native', () async {
      final wav = writeCrashWav(nativeDir, dataBytes: 32000); // 1 giây
      takeResult = {'path': wav.path, 'bytes': 32000, 'startedAtMs': 5};

      final session = await SttsCabinService().reviveBackgroundSession();

      expect(session, isNotNull);
      expect(session!.recovered, isTrue,
          reason: 'phiên phải mang nhãn khôi phục (save sheet có nhãn sẵn)');
      expect(session.status, CabinSessionStatus.unsaved);
      expect(session.hasAudio, isTrue);
      expect(session.duration, const Duration(seconds: 1));
      expect(session.entryCount, 0);
      expect(session.sourceLang, 'vi');
      expect(session.targetLang, 'en');
      expect(session.title, startsWith('Cabin hồi sinh'));
      // File WAV nằm trong phiên và header đã chữa đúng dung lượng data.
      final bytes = File(session.audioPath).readAsBytesSync();
      expect(bytes.length, CabinWavWriter.headerBytes + 32000);
      expect(ByteData.sublistView(bytes).getUint32(40, Endian.little), 32000);
      // Metadata đã ghi (phiên hiện trong thư viện qua store listing).
      expect(File('${session.dirPath}/session.json').existsSync(), isTrue);
      // Native đã được dọn.
      expect(calls, contains('takeBackgroundResumeWav'));
      expect(calls, contains('clearBackgroundResumeWav'));
    });

    test('file không tồn tại ⇒ null + vẫn dọn, không tạo phiên', () async {
      takeResult = {'path': '${nativeDir.path}/missing.wav', 'bytes': 1000};
      final session = await SttsCabinService().reviveBackgroundSession();
      expect(session, isNull);
      expect(calls, contains('clearBackgroundResumeWav'));
      final root = await CabinSessionStore.instance.rootDir();
      expect(await root.list(followLinks: false).isEmpty, isTrue);
    });

    test('bytes <= 0 ⇒ null + dọn, không tạo phiên', () async {
      final wav = writeCrashWav(nativeDir, dataBytes: 32000);
      takeResult = {'path': wav.path, 'bytes': 0};
      final session = await SttsCabinService().reviveBackgroundSession();
      expect(session, isNull);
      expect(calls, contains('clearBackgroundResumeWav'));
    });
  });
}
