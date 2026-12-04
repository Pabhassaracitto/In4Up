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

    test('P1-lite — ACTION_ORPHAN: Dart chết ⇒ capture TIẾP TỤC chạy ngầm', () {
      // detach KHÔNG dừng capture (tiến trình sống, consent còn hiệu lực):
      // PCM→WAV + STT native cập nhật bong bóng — như bong bóng dịch.
      expect(plugin, contains('CabinSystemAudioService.ACTION_ORPHAN'));
      expect(plugin, contains('activity.startService('),
          reason: 'detach chuyển service sang trạng thái thu ngầm');
      expect(service, contains('const val ACTION_ORPHAN'));
      final orphanBlock = service.substring(
          service.indexOf('if (intent.action == ACTION_ORPHAN)'),
          service.indexOf('if (intent.action == ACTION_END_ORPHAN)'));
      expect(orphanBlock, contains('enterHeadlessMode()'),
          reason: 'capture vẫn chạy — KHÔNG teardown');
      expect(orphanBlock, isNot(contains('teardownCapture()')));
      // END_ORPHAN — Dart mở lại app yêu cầu dừng đồng bộ.
      final endBlock = service.substring(
          service.indexOf('if (intent.action == ACTION_END_ORPHAN)'),
          service.indexOf('if (intent.action != ACTION_START'));
      expect(endBlock, contains('teardownCapture()'));
      expect(endBlock, contains('stopSelf()'));
      // Sau khi tiến trình bị giết thật (intent null) ⇒ thông báo hồi sinh
      // (consent đã chết cùng tiến trình — đường Plan A giữ nguyên).
      expect(service, contains('startResumeForeground()'));
    });

    test('P1-lite — STT native headless (CabinHeadlessAsr + sherpa vendored)',
        () {
      final asr = File(
          'android/app/src/main/kotlin/com/in4up/cabin/CabinHeadlessAsr.kt')
          .readAsStringSync();
      // Vendored kotlin-api giữ nguyên package để khớp JNI symbol của .so.
      final vendored = Directory(
          'android/app/src/main/kotlin/com/k2fsa/sherpa/onnx');
      expect(vendored.existsSync(), isTrue);
      for (final f in ['OnlineRecognizer.kt', 'OnlineStream.kt',
        'OfflineRecognizer.kt', 'OfflineStream.kt', 'Vad.kt', 'FeatureConfig.kt']) {
        expect(File('${vendored.path}/$f').existsSync(), isTrue, reason: f);
      }
      expect(File('${vendored.path}/OnlineRecognizer.kt').readAsStringSync(),
          contains('package com.k2fsa.sherpa.onnx'));
      // Hai đường STT: streaming (EN) + offline VAD (VI); Parakeet bị chối.
      expect(asr, contains('fromConfigFile'));
      expect(asr, contains('OnlineRecognizer('));
      expect(asr, contains('SileroVadModelConfig'));
      expect(asr, contains('"parakeet") return null'),
          reason: 'KHÔNG nạp Parakeet ~670MB trong service');
      // Service nạp ASR nền + feed PCM từ readLoop.
      expect(service, contains('ensureHeadlessAsr()'));
      expect(service, contains('headlessAsr?.feed(buffer, count)'));
      expect(service, contains('CabinHeadlessAsr.fromConfigFile'));
    });

    test('P1-lite — Dart ghi asr_config.json + đọc cờ orphan', () {
      final stts = File('lib/features/cabin/services/stts_cabin_service.dart')
          .readAsStringSync();
      expect(stts, contains("asr_config.json"));
      expect(stts, contains('_writeHeadlessAsrConfig()'));
      expect(stts, contains("'family': paths.family.name"),
          reason: 'Kotlin dựa family để TỪ CHỐI Parakeet');
      final capture = File(
          'lib/features/cabin/services/cabin_android_capture.dart')
          .readAsStringSync();
      expect(capture, contains('isOrphanCaptureRunning'));
      expect(capture, contains('stopOrphanCapture'));
      final live = File('lib/features/cabin/screens/live_cabin_screen.dart')
          .readAsStringSync();
      expect(live, contains('isOrphanCaptureRunning()'));
      expect(live, contains('stopOrphanCapture()'));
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

    test('method channel nhận+dọn bản thu ngầm (+ journal P1-lite)', () {
      expect(service, contains('fun takeBackgroundResumeWav(context: Context)'));
      expect(service, contains('fun clearBackgroundResumeWav(context: Context)'));
      expect(service, contains('if (isActiveCapture()) return null'),
          reason: 'capture đang chạy thì chưa trả file');
      expect(service, contains('"journal" to'),
          reason: 'metadata phải kèm journal STT native ghép cặp WAV');
      expect(plugin, contains('"isOrphanCaptureRunning"'));
      expect(plugin, contains('"stopOrphanCapture"'));
      expect(plugin, contains('"takeBackgroundResumeWav"'));
      expect(plugin, contains('"clearBackgroundResumeWav"'));
      final capture = File(
          'lib/features/cabin/services/cabin_android_capture.dart')
          .readAsStringSync();
      expect(capture, contains('takeBackgroundResumeWav'));
      expect(capture, contains('clearBackgroundResumeWav'));
    });

    test('P2/P3 — dịch native ML Kit + TTS đọc bản dịch khi thu ngầm', () {
      final asr = File(
          'android/app/src/main/kotlin/com/in4up/cabin/CabinHeadlessAsr.kt')
          .readAsStringSync();
      final translate = File(
          'android/app/src/main/kotlin/com/in4up/cabin/CabinNativeTranslate.kt')
          .readAsStringSync();
      final tts = File(
          'android/app/src/main/kotlin/com/in4up/cabin/CabinNativeTts.kt')
          .readAsStringSync();
      final service = File(
          'android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioService.kt')
          .readAsStringSync();
      // P2 — ML Kit on-device, tuần tự qua executor, journal có tgt.
      // API thật 17.0.3: Builder.setSourceLanguage/setTargetLanguage (BCP-47).
      expect(translate, contains('Translation.getClient'));
      expect(translate, contains('TranslatorOptions.Builder()'));
      expect(translate, contains('.setSourceLanguage('));
      expect(translate, contains('.setTargetLanguage('));
      expect(translate, isNot(contains('setSourceLanguageCode')),
          reason: 'tên method Code không tồn tại trong ML Kit 17.0.3');
      expect(translate, contains('downloadModelIfNeeded'));
      expect(translate, contains('CountDownLatch'),
          reason: 'translate chặn trên executor thread, không main');
      expect(asr, contains('CabinNativeTranslate'));
      expect(asr, contains('onPair'));
      expect(asr, contains('entry.put("tgt"'),
          reason: 'journal native phải ghi cả bản dịch');
      expect(asr, contains('post.shutdown()'),
          reason: 'close chờ hàng đợi translate/journal chạy xong mới đóng file');
      // P3 — system TTS + anti-feedback ghi im lặng.
      expect(tts, contains('TextToSpeech'));
      expect(tts, contains('UtteranceProgressListener'));
      expect(tts, contains('QUEUE_ADD'));
      expect(asr, contains('tts?.speak(tgt)'));
      expect(service, contains('CabinNativeTranslate.create'));
      expect(service, contains('awaitNativeTts'));
      expect(service, contains('headlessTtsSpeaking'));
      expect(service, contains('sink.write(ByteArray(count), count)'),
          reason: 'anti-feedback: ghi im lặng giữ offset, bỏ feed ASR');
      expect(service, contains('headlessTts?.shutdown()'));
      // Config Dart: cờ tts theo dubbing; gradle: dependency ML Kit.
      final stts = File('lib/features/cabin/services/stts_cabin_service.dart')
          .readAsStringSync();
      expect(stts, contains("'tts': _isDubbingEnabled"));
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('com.google.mlkit:translate'));
      // CI stub ML Kit (mỗi file Kotlin một package).
      final ci = File('.github/workflows/cabin-android-native.yml')
          .readAsStringSync();
      expect(ci, contains('GmsTasksStub.kt'));
      expect(ci, contains('MlKitTranslateStub.kt'));
      expect(ci, contains('CabinNativeTranslate.kt'));
      expect(ci, contains('CabinNativeTts.kt'));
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
        expect(text, contains('name="cabin_audio_open_app"'),
            reason: '$locale: action «Mở lại app» của thu ngầm');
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

    test('P1-lite — journal STT native nhập thành transcript của phiên', () async {
      final wav = writeCrashWav(nativeDir, dataBytes: 64000); // 2 giây
      // Journal JSONL do CabinHeadlessAsr ghi — format khớp CabinTranscriptEntry.
      final journal = File('${nativeDir.path}/'
          '${wav.uri.pathSegments.last.replaceAll('.wav', '')}.jsonl');
      await journal.writeAsString(
        '{"ms":0,"endMs":2400,"src":"Xin chào thế giới","sourceLang":"vi","targetLang":"en"}\n'
        '{"ms":2400,"endMs":6000,"src":"Second line","sourceLang":"vi","targetLang":"en"}\n',
        flush: true,
      );
      takeResult = {'path': wav.path, 'bytes': 64000, 'startedAtMs': 5, 'journal': journal.path};

      final session = await SttsCabinService().reviveBackgroundSession();

      expect(session, isNotNull);
      expect(session!.entryCount, 2,
          reason: 'transcript thu ngầm native phải vào phiên');
      final stored = File(session.journalPath).readAsStringSync();
      expect(stored, contains('Xin chào thế giới'));
      expect(stored, contains('"tgt":""'));
      // Transcripts xuất bản đã ghi (xem/sửa trong review).
      expect(await CabinSessionStore.instance.loadEntries(session), hasLength(2));
      expect(calls, contains('clearBackgroundResumeWav'));
    });

    test('P1-lite — journal hỏng ⇒ vẫn tạo phiên (audio-only), không crash',
        () async {
      final wav = writeCrashWav(nativeDir, dataBytes: 32000);
      final journal = File('${nativeDir.path}/broken.jsonl');
      await journal.writeAsString('không phải json\n', flush: true);
      takeResult = {'path': wav.path, 'bytes': 32000, 'startedAtMs': 5, 'journal': journal.path};
      final session = await SttsCabinService().reviveBackgroundSession();
      expect(session, isNotNull);
      expect(session!.entryCount, 0);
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
