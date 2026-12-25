// test/tts/vieneu_render_contract_test.dart
//
// PSRC-VIENEU-SPEED + PSRC-VIENEU-RENDER · ADR-0083 — máy bắt:
//   * VieNeu đọc trực tiếp theo đoạn ~200 ký tự và GHI số đo tốc độ;
//   * "Tạo bản đọc" dùng cùng cách chia đoạn, ghi đoạn an toàn (.part →
//     rename), chạy tiếp được, ghép WAV đúng, phụ đề cạnh file nghe;
//   * Android: foreground service khai báo đúng, plugin được gắn/tháo;
//   * lối vào ở tab Đọc + thẻ VieNeu; chuỗi mới có đủ 8 bản dịch.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_service.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_timeline.dart';
import 'package:in4up/features/tts/vieneu_speed_stats.dart';

String _code(String path) => File(path).readAsStringSync();

Uint8List _wav(int sampleRate, int ms, {int fill = 1}) {
  final data = silenceBytes(ms: ms, sampleRate: sampleRate, channels: 1);
  return Uint8List.fromList([
    ...buildWavHeader(sampleRate: sampleRate, channels: 1, dataBytes: data),
    ...List<int>.filled(data, fill),
  ]);
}

void main() {
  group('PSRC-VIENEU-SPEED — engine', () {
    final engine = _code('lib/features/tts/engines/vieneu_tts_engine.dart');

    test('đọc theo đoạn kVieneuTtsChunkChars (không còn 3000)', () {
      expect(engine, contains('int get maxCharsPerRequest => kVieneuTtsChunkChars;'));
      expect(engine, isNot(contains('maxCharsPerRequest => 3000')));
    });

    test('đo đúng phần tổng hợp và ghi vào VieneuSpeedStats', () {
      final start = engine.indexOf('final watch = Stopwatch()..start();');
      final synth = engine.indexOf('await _core.synthesize(', start);
      final stop = engine.indexOf('watch.stop();', synth);
      final record = engine.indexOf('VieneuSpeedStats.instance.record(', stop);
      expect(start, greaterThan(0));
      expect(synth, greaterThan(start));
      expect(stop, greaterThan(synth));
      expect(record, greaterThan(stop));
      expect(engine, contains('wavDurationMs(result.wavBytes)'));
    });
  });

  group('PSRC-VIENEU-RENDER — service', () {
    final service = _code('lib/features/tts/vieneu_render/vieneu_render_service.dart');

    test('chia đoạn giống hệt đọc trực tiếp ⇒ dùng lại được TtsCache', () {
      // PSRC-RENDER-ANY: độ dài đoạn theo engine (VieNeu 200, Piper 280) —
      // cùng giá trị với đọc trực tiếp của engine đó.
      // TTS-RENDER-REUSE-001: chia THEO DÒNG + làm sạch như tab Đọc (mỗi
      // dòng một lần speak) — không nối cả bài rồi cắt xuyên dòng nữa.
      expect(service, contains('renderChunksFor(source, setup.chunkChars, clean: clean)'));
      expect(service, contains('speechChunksByLine(text, chunkChars, chunkTextForTts, clean: clean)'));
      expect(service, isNot(contains('chunkTextForTts(source, setup.chunkChars)')));
      expect(service, contains('engine == RenderEngine.piper ? kPiperTtsChunkChars : kVieneuTtsChunkChars'));
      expect(service, contains('_cache.get('));
      expect(service, contains('modelVariant: variant.name'));
      expect(service, contains('engineId: setup.engineId'));
    });

    test('đoạn mới ghi NGƯỢC vào TtsCache ở 1,0× (tab Đọc phát ngay)', () {
      expect(service, contains('await _cache.put('));
      expect(service, contains('writtenBackBytes + audio.length <= writeBackBudget'));
      expect(service, contains('speed: kLocalTtsCacheSpeed,'));
      expect(service, contains('pitch: kLocalTtsCachePitch,'));
      expect(service, isNot(contains('_tts.speed')));
      expect(service, isNot(contains('_tts.pitch')));
      expect(service, contains('Future<RenderReuse?> inspectReuse('));
    });

    test('đoạn ghi qua .part rồi rename; job theo renderJobKey ⇒ chạy tiếp', () {
      final part = service.indexOf("File('\$path.part')");
      expect(part, greaterThan(0));
      expect(service.indexOf('await part.rename(path);', part), greaterThan(part));
      expect(service, contains('renderJobKey('));
      expect(service, contains('if (await _isUsableWav(file))'));
    });

    test('dừng đọc trực tiếp trước khi dùng chung engine native', () {
      final prep = service.indexOf('report(VieneuRenderPhase.preparing');
      expect(service.indexOf('await _tts.stop();', prep), greaterThan(prep));
      expect(service.indexOf('await _tts.stop();', prep),
          lessThan(service.indexOf('await _engine.init(', prep)));
    });

    test('MP3 (libmp3lame) → dự phòng AAC/M4A → giữ WAV; huỷ được', () {
      expect(service, contains("'libmp3lame'"));
      expect(service, contains("('m4a', ['-c:a', 'aac', '-b:a', '96k'])"));
      expect(service, contains('FfmpegRunner.isAvailable()'));
      expect(service, contains('token: cancel'));
    });

    test('phụ đề .lrc/.srt cùng tên cạnh file nghe; thêm vào tab Nghe', () {
      // THƯ-43 vòng 3: bộ audio+sidecar được đặt chỗ độc quyền cùng stem
      // (thay cho tên suy từ file đã ghi) — sidecar vẫn cùng tên file nghe.
      expect(service, contains('reserveRenderOutputs('));
      expect(service, contains(r"'$base.lrc'"));
      expect(service, contains(r"'$base.srt'"));
      expect(service, contains('RecentAudioService().addOrUpdate('));
    });

    test('assembleRenderWav ghép tuần tự + chèn khoảng lặng', () async {
      final dir = await Directory.systemTemp.createTemp('vieneu_render_test');
      addTearDown(() => dir.delete(recursive: true));
      final a = File('${dir.path}/a.wav')..writeAsBytesSync(_wav(48000, 1000));
      final b = File('${dir.path}/b.wav')..writeAsBytesSync(_wav(48000, 500, fill: 2));
      final out = '${dir.path}/out.wav';
      final durations = await VieneuRenderService.assembleRenderWav([a.path, b.path], out);
      expect(durations, [1000, 500]);
      final bytes = File(out).readAsBytesSync();
      final info = parseWavPcm(bytes)!;
      expect(info.sampleRate, 48000);
      expect(wavDurationMs(bytes), 1000 + kVieneuRenderGapMs + 500);
      // Khoảng lặng thật sự là 0, đoạn sau giữ nguyên dữ liệu.
      final gapStart = info.dataOffset + 96000;
      expect(bytes.sublist(gapStart, gapStart + 100).every((v) => v == 0), isTrue);
      expect(bytes.last, 2);
    });

    test('assembleRenderWav từ chối đoạn lệch định dạng và xoá nó để tạo lại', () async {
      final dir = await Directory.systemTemp.createTemp('vieneu_render_test');
      addTearDown(() => dir.delete(recursive: true));
      final a = File('${dir.path}/a.wav')..writeAsBytesSync(_wav(48000, 200));
      final b = File('${dir.path}/b.wav')..writeAsBytesSync(_wav(24000, 200));
      await expectLater(
        VieneuRenderService.assembleRenderWav([a.path, b.path], '${dir.path}/o.wav'),
        throwsA(isA<VieneuRenderException>()),
      );
      expect(b.existsSync(), isFalse);
      expect(a.existsSync(), isTrue);
    });
  });

  group('ADR-0083 — Android foreground service', () {
    final manifest = _code('android/app/src/main/AndroidManifest.xml');
    final activity = _code('android/app/src/main/kotlin/com/in4up/MainActivity.kt');
    final fgs = _code('android/app/src/main/kotlin/com/in4up/tts/VieneuRenderService.kt');
    final plugin = _code('android/app/src/main/kotlin/com/in4up/tts/VieneuRenderPlugin.kt');

    test('service không exported, kiểu dataSync|mediaProcessing + quyền', () {
      final block = manifest
          .split('android:name="com.in4up.tts.VieneuRenderService"')[1]
          .split('/>')[0];
      expect(block, contains('android:exported="false"'));
      expect(block, contains('android:foregroundServiceType="dataSync|mediaProcessing"'));
      expect(manifest, contains('android.permission.FOREGROUND_SERVICE_DATA_SYNC'));
      expect(manifest, contains('android.permission.FOREGROUND_SERVICE_MEDIA_PROCESSING'));
    });

    test('startForeground có kiểu theo API; hết hạn mức Android 15 ⇒ huỷ êm', () {
      expect(fgs, contains('FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING'));
      expect(fgs, contains('FOREGROUND_SERVICE_TYPE_DATA_SYNC'));
      expect(fgs, contains('override fun onTimeout(startId: Int, fgsType: Int)'));
      expect(fgs, contains('START_NOT_STICKY'));
      expect(fgs, contains('PendingIntent.FLAG_IMMUTABLE'));
    });

    test('plugin gắn trong configureFlutterEngine và tháo trong onDestroy', () {
      expect(plugin, contains('"in4up/vieneu_render"'));
      expect(plugin, contains('invokeMethod("cancelRequested", null)'));
      expect(activity, contains('VieneuRenderPlugin(this).also {'));
      expect(activity, contains('vieneuRenderPlugin?.detach()'));
    });
  });

  group('lối vào + i18n', () {
    test('tab Đọc (thanh trên + dock), tab Nghe và thẻ VieNeu mở «Tạo bản đọc»', () {
      final topBar = _code('lib/screens/read_mode/widgets/read_top_bar.dart');
      expect(topBar, contains("context.uiText('Tạo bản đọc')"));
      expect(topBar, contains('openVieneuRenderScreen('));
      // PSRC-RENDER-ANY · ADR-0091: bố cục dock ẩn thanh trên ⇒ lối vào phải
      // có trong ngăn «Đọc» của dock và ở tab Nghe, không chỉ Cài đặt.
      final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');
      expect(dock, contains("Key('read-dock-create-rendering')"));
      expect(dock, contains('const ReadRenderEntryTile(),'));
      expect(dock, contains('openVieneuRenderScreen('));
      final listen = _code('lib/screens/listen_mode/widgets/listen_library_screen.dart');
      expect(listen, contains("Key('listen-create-rendering')"));
      expect(listen, contains('await openVieneuRenderScreen('));
      expect(listen, contains('if (mounted) await _load();'));
      final settings = _code('lib/features/tts/widgets/tts_settings_section.dart');
      expect(settings, contains('VieneuSpeedPanel(onCreateRendering: _openVieneuRender)'));
      // Bất biến cũ: bộ chọn giọng vẫn đứng đầu thẻ VieNeu.
      expect(settings.indexOf('const _VieneuVoicePicker(),'),
          lessThan(settings.indexOf('VieneuSpeedPanel(')));
    });

    test('mọi chuỗi giao diện mới có đủ 8 bản dịch', () {
      final sources = <String>[
        _code('lib/features/tts/widgets/vieneu_speed_panel.dart'),
        _code('lib/features/tts/vieneu_render/vieneu_render_screen.dart'),
        _code('lib/features/tts/vieneu_render/vieneu_render_service.dart'),
        _code('lib/features/tts/vieneu_pack_installer.dart'),
        _code('lib/features/tts/widgets/vieneu_pack_card.dart'),
        "'Cả bài thành file nghe + phụ đề (VieNeu hoặc Piper), tự thêm vào tab Nghe'",
      ]
          .join('\n')
          .split('\n')
          // Bỏ chú thích và log kỹ thuật (debugPrint không hiển thị cho người dùng).
          .where((line) => !line.trimLeft().startsWith('//') && !line.contains('debugPrint('))
          .join('\n');
      final vi = RegExp(r'[ăâđêôơưàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵĐ]');
      final literal = RegExp(r"'((?:[^'\\\n]|\\.)+)'");
      final missing = <String>[];
      for (final m in literal.allMatches(sources)) {
        final text = m.group(1)!;
        if (!vi.hasMatch(text)) continue;
        if (text.contains(r'$')) continue; // log debugPrint có nội suy
        final entry = generatedPriorityNativePack[text];
        if (entry == null) {
          missing.add(text);
          continue;
        }
        for (final locale in const ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
          if ((entry[locale] ?? '').trim().isEmpty) missing.add('$text [$locale]');
        }
      }
      expect(missing, isEmpty);
    });
  });
}
