// test/tts/vieneu_state_contract_test.dart — PSRC-183..186
//
// "Máy bắt" cấu trúc: các bất biến đã sửa phải CÒN trong code, không bị
// merge/commit sau đó đưa ngược lại lỗi cũ. Thuần đọc file — không plugin,
// không isolate, chạy được ngay trên CI.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/vieneu_l6_checks.dart';
import 'support/vieneu_voice_info_checks.dart';
import 'support/vieneu_v132_checks.dart';
import 'support/vieneu_voice_folder_checks.dart';

String _read(String path) => File(path).readAsStringSync();

/// Bỏ comment nguyên dòng để source-scan không bắt nhầm tên biến cũ nằm
/// trong comment giải thích (ví dụ `_modelResolved` ở PSRC-183).
String _codeOnly(String src) => src
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

/// Ký tự chỉ có trong tiếng Việt (tránh flag nhầm fr/es/pt/it).
final RegExp _viOnly = RegExp(
  r'[đĐơƠưƯ]|[ảạằắẳẵặầấẩẫậẻẽẹềếểễệỉĩịỏọồốổỗộờớởỡợủũụừứửữựỳỷỹỵ]',
);

void main() {
  registerVieneuV132Checks();
  // THƯ-45 (VIENEU-VOICE-INFO-001): metadata giới tính/miền/phong cách — nối
  // vào file test ĐÃ chạy trong CI (`psrc-183-186-tests`) nên không phải sửa
  // workflow (file của hub).
  registerVieneuVoiceInfoChecks();
  group('VieNeu direct preview regression', () {
    final service = _codeOnly(_read('lib/features/tts/tts_service.dart'));
    final settings = _codeOnly(_read('lib/features/tts/widgets/tts_settings_section.dart'));
    test('preview synthesizes with VieNeu only and bypasses fallback/cache', () {
      final start = service.indexOf('Future<void> previewVieneuVoice(');
      final end = service.indexOf('Future<bool> _trySpeakOffline', start);
      final preview = service.substring(start, end);
      expect(preview, contains('VieneuTtsEngine.instance'));
      expect(preview, contains('await engine.synthesize('));
      expect(preview, contains('await engine.probe('));
      expect(preview, contains('!engine.isInitialized'));
      expect(preview, contains("language: 'vi-VN'"));
      expect(preview, contains('playbackSpeed: 1.0'));
      expect(preview, isNot(contains('_cache.')));
      expect(preview, isNot(contains('_trySpeak')));
      expect(preview, contains('isStaleEpoch(epoch)'));
      expect(preview.indexOf('++_playbackEpoch'), lessThan(preview.indexOf('await ')));
      expect(preview, contains('await preview.delete()'));
    });
    test('voice picker is discoverable and selection is independent of native readiness', () {
      expect(settings.indexOf('const _VieneuVoicePicker(),'),
          lessThan(settings.indexOf('_VieneuModelImportSection(')));
      final start = settings.indexOf('Future<void> _selectVoice(String voiceId)');
      final end = settings.indexOf('Future<void> _previewVoice()', start);
      final selection = settings.substring(start, end);
      expect(selection, contains('setSelectedVieneuVoiceId(voiceId)'));
      expect(selection, isNot(contains('engine.selectVoice')));
      expect(selection, isNot(contains('configure(voiceId:')));
      expect(settings, contains('previewVieneuVoice(voiceId)'));
      expect(settings, contains("'Nghe thử VieNeu-TTS'"));
      expect(settings, contains('if (_actionError != null)'));
    });
    test('sample encoding failure is not swallowed as a successful selection', () {
      final engine = _read('lib/features/tts/engines/vieneu_tts_engine.dart');
      final start = engine.indexOf('Future<_VoiceFiles?> _materializeSample');
      final end = engine.indexOf('Future<void> selectVoice(', start);
      final materialize = engine.substring(start, end);
      final catchBody = materialize.substring(materialize.indexOf('catch (e)'));
      expect(catchBody, contains('rethrow;'));
      expect(catchBody, isNot(contains('return files;')));
    });
    test('new preview chrome has eight reviewed locale translations', () {
      final pack = jsonDecode(_read('tool/priority_native_pack.json')) as Map;
      for (final key in [
        'Nghe thử VieNeu-TTS',
        'Chọn giọng rồi nghe thử trực tiếp bằng VieNeu, không dùng giọng thay thế.',
        'Không phát được VieNeu-TTS. Kiểm tra model, từ điển và mẫu giọng.',
      ]) {
        for (final locale in ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja']) {
          expect((pack[key] as Map)[locale], isNotEmpty);
        }
      }
    });
  });

  // BETA-1.29.0 · lane L6 — PSRC-214…218 (máy bắt của bốn issue còn lại).
  registerVieneuL6Checks();
  // TTS-001-VOICE-FOLDER — chuẩn hoá mẫu WAV, quét thư mục tạo nhiều giọng & UI/i18n.
  registerVieneuVoiceFolderChecks();
  // TTS-001-CLONE-ARTIFACT — gốc của "âm thanh kỳ lạ, ngắt quãng" (1.40.1).
  registerVieneuCloneArtifactChecks();

  group('worker protocol — PSRC-183/184', () {
    final core = _codeOnly(_read('packages/in4up_stt/lib/tts/vieneu_tts_core.dart'));
    test('response đi qua replyPort của main isolate', () {
      expect(core.contains('replyPort.send(response);'), isTrue);
      expect(core.contains('mainPort.sendPort.send(_respond'), isFalse,
          reason: 'Không được gửi response ngược lại vào port của worker');
      expect(
          core.contains(
              '<SendPort>[commandPort.sendPort, responsePort.sendPort]'),
          isTrue);
    });

    test('isInitialized chỉ true sau khi native init trả ok', () {
      expect(core.contains('bool get isInitialized => _ready;'), isTrue);
      expect(core.contains('_ready = true;'), isTrue);
      expect(core.contains('await _awaitReady();'), isTrue,
          reason: 'clone/synthesize phải chờ init đang bay');
    });

    test('dispose reset trạng thái và kill isolate', () {
      expect(core.contains('_workerIsolate?.kill('), isTrue);
      expect(core.contains('_ready = false;'), isTrue);
    });
  });

  group('một nguồn sự thật cho model/engine — PSRC-183', () {
    final service = _codeOnly(_read('lib/features/tts/tts_service.dart'));
    final engine =
        _codeOnly(_read('lib/features/tts/engines/vieneu_tts_engine.dart'));

    test('biến thể lưu trong prefs được đối chiếu với file thật', () {
      expect(service.contains('getAvailableVariants()'), isTrue);
      expect(service.contains('voicesRevision.value++'), isTrue);
      expect(service.contains('VieneuTtsEngine.instance.invalidate()'), isTrue);
    });

    test('isAvailable không cache trạng thái sai', () {
      expect(engine.contains('_modelResolved'), isFalse,
          reason: 'Bản cũ cache false → true ở lần gọi sau');
      expect(engine.contains('bool get isInitialized =>'), isTrue);
    });

    test('liệt kê giọng KHÔNG nạp model 170 MB', () {
      final start = engine.indexOf('Future<List<TtsVoice>> getAvailableVoices');
      final end = engine.indexOf('Future<void> init(', start);
      expect(start, greaterThan(-1));
      expect(end, greaterThan(start));
      final body = engine.substring(start, end);
      expect(body.contains('_core.init('), isFalse);
      expect(body.contains('await _readManifest('), isTrue);
    });
  });

  group('import giọng / mẫu — PSRC-185/186', () {
    final service = _codeOnly(_read('lib/features/tts/tts_service.dart'));
    final settings =
        _codeOnly(_read('lib/features/tts/widgets/tts_settings_section.dart'));
    final clone = _codeOnly(_read('lib/features/tts/widgets/voice_clone_section.dart'));
    final cpp = _codeOnly(_read('native/tts_vieneu/vieneu_tts.cpp'));

    test('dò voices/ kèm GGUF qua nhiều ứng viên', () {
      expect(service.contains('bundledVoiceDirCandidates(ggufPath)'), isTrue);
      expect(service.contains('importVieneuBundleFromDirectory'), isTrue);
      expect(service.contains('importVieneuVoiceFiles'), isTrue);
    });

    test('mẫu chỉ nhận WAV ở cả Dart lẫn native', () {
      expect(service.contains('isVieneuVoiceSampleFile'), isTrue);
      final cloneStart = cpp.indexOf('vieneu_tts_clone_voice');
      final cloneEnd = cpp.indexOf('vieneu_tts_language_supported', cloneStart);
      expect(cloneStart, greaterThan(-1));
      expect(cloneEnd, greaterThan(cloneStart));
      final cloneFn = cpp.substring(cloneStart, cloneEnd);
      expect(cloneFn.contains('std::tolower'), isTrue);
      expect(cloneFn.contains('.u8string()'), isFalse,
          reason: 'C++20 `u8string()` không so sánh được với const char*');
    });

    test('picker lắng nghe revision riêng, không reload theo playback', () {
      final start = settings.indexOf('class _VieneuVoicePickerState');
      final end = settings.indexOf('class _LicenseSection', start);
      expect(start, greaterThan(-1));
      expect(end, greaterThan(start));
      final picker = settings.substring(start, end);
      expect(picker.contains('voicesRevision.addListener'), isTrue);
      expect(picker.contains('TtsService().addListener'), isFalse);
      expect(picker.contains('await engine.init('), isFalse);
    });

    test('clone chờ worker, giữ mẫu khi lỗi, dọn khi thành công', () {
      expect(clone.contains('ensureVieneuWorkerReady()'), isTrue);
      expect(clone.contains('_clearTempSamples()'), isTrue);
      expect(clone.contains('_countTempSamples()'), isTrue);
      expect(clone.contains('notifyVoicesChanged()'), isTrue);
      expect(clone.contains('sanitizeVieneuVoiceId'), isTrue);
      expect(clone.contains('vieneuTempSamplesDirName'), isTrue);
      expect(clone.contains('importVieneuSampleFiles('), isTrue);
      // Không kéo singleton TtsService vào initState (just_audio platform
      // channel làm văng test widget thuần).
      expect(clone.contains('TtsService().getVieneuSampleCount()'), isFalse);
    });

    test('status import lưu key nguồn, dịch lại khi đổi locale', () {
      expect(settings.contains('class _ImportStatus'), isTrue);
      expect(settings.contains('_status!.localize(context)'), isTrue);
      expect(settings.contains('context.uiText(_statusMessage!)'), isFalse);
      // Các nhãn có interpolation phải opt-in `uiText` (Text shim dùng
      // translateExact, template bị tắt).
      expect(RegExp(r"context\.uiText\(\s*'Đã import · ").hasMatch(settings),
          isTrue);
      expect(settings.contains("context.uiText('Đường dẫn: "), isTrue);
      expect(
          settings.contains("tooltip: context.uiText('Tải lại danh sách giọng')"),
          isTrue);
      expect(
          settings.contains("'\${context.uiText(subtitle)} · \$license'"),
          isTrue);
    });
  });

  group('Rule #5 — chrome VieNeu có English fallback', () {
    const newKeys = <String>[
      'Import giọng từ thư mục',
      'Import trọn bộ từ thư mục',
      'Thêm mẫu từ thư mục',
      'Khởi tạo engine',
      'Engine đã sẵn sàng',
      'Model đã có · engine nạp khi bắt đầu đọc',
      'Đã import {value0} mẫu WAV',
      'Đã import {value0} giọng từ thư mục',
      'Đã import {value0} · {value1} giọng mẫu',
      'Import {value0}',
      'Chọn thư mục chứa bộ model VieNeu-TTS',
      'Chọn file dữ liệu giọng VieNeu-TTS',
      'Giọng mẫu',
      'Đã clone',
    ];
    final overrides =
        jsonDecode(_read('tool/legacy_ui_english_overrides.json')) as Map;
    final generated =
        _read('lib/core/language/generated_legacy_ui_fallbacks.dart');
    final arbVi = jsonDecode(_read('lib/l10n/app_vi.arb')) as Map;
    final arbValues = arbVi.entries
        .where((e) => !e.key.toString().startsWith('@') && e.value is String)
        .map((e) => e.value as String)
        .toSet();

    test('mọi chuỗi mới có bản dịch en, không còn ký tự Việt', () {
      for (final key in newKeys) {
        expect(overrides.containsKey(key), isTrue,
            reason: 'Thiếu English override cho $key');
        final english = overrides[key] as String;
        expect(_viOnly.hasMatch(english), isFalse,
            reason: 'English fallback còn tiếng Việt: $key → $english');
        expect(generated.contains("'$key':"), isTrue,
            reason: 'Thiếu entry sinh ra cho $key');
      }
    });

    test('label đã có ARB không bị đưa vào legacy catalog (nợ generator)', () {
      for (final key in newKeys) {
        expect(arbValues.contains(key), isFalse,
            reason: '$key đã có ARB — không thuộc legacy overrides');
      }
      // Hai label ARB-backed từng bị quét nhầm ở v1 audit.
      expect(overrides.containsKey('Phiên bản mô hình'), isFalse);
      expect(overrides.containsKey(
              'Q8_0 (~170 MB) là mặc định, cân bằng chất lượng và dung lượng; bf16 (~292 MB) chất lượng cao hơn, file lớn hơn.'),
          isFalse);
    });
  });
}
