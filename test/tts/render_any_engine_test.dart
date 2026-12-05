// test/tts/render_any_engine_test.dart
//
// PSRC-RENDER-ANY + PSRC-VIENEU-PACK + PSRC-VIENEU-WIN · ADR-0089 — máy bắt:
//   * «Tạo bản đọc» chọn được Piper (app quốc tế), mặc định đúng theo ngôn
//     ngữ văn bản; độ dài đoạn theo engine;
//   * gói tiếng Việt VieNeu tải theo nhu cầu: URL đúng repo audio.cpp ghim,
//     tiếp tục bằng Range, chỉ gợi ý khi máy có engine;
//   * câu báo "thiếu engine" tách 2 trường hợp (bản cài hỏng vs nền tảng chưa
//     hỗ trợ) — không còn câu sai "Bản cài này chưa kèm engine" trên Windows;
//   * wrapper native dựng được cho Windows (LoadLibraryW, đường dẫn UTF-8) và
//     CI chặn bản Windows thiếu DLL.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/engines/tts_engine.dart';
import 'package:in4up/features/tts/tts_text_chunker.dart';
import 'package:in4up/features/tts/vieneu_pack_installer.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_screen.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_service.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';

String _code(String path) => File(path).readAsStringSync();

TtsVoice _voice(String id, String language) => TtsVoice(
      id: id,
      name: id,
      language: language,
      gender: 'female',
      engine: 'piper_tts',
    );

void main() {
  group('PSRC-RENDER-ANY — engine mặc định', () {
    test('tiếng Việt + VieNeu sẵn sàng ⇒ VieNeu', () {
      expect(
        defaultRenderEngine(
            textLanguage: 'vi-VN', vieneuReady: true, piperHasLanguage: true),
        RenderEngine.vieneu,
      );
    });

    test('ngôn ngữ khác ⇒ Piper, kể cả lần trước chọn VieNeu', () {
      expect(
        defaultRenderEngine(
          textLanguage: 'en-US',
          vieneuReady: true,
          piperHasLanguage: true,
          previous: RenderEngine.vieneu,
        ),
        RenderEngine.piper,
      );
    });

    test('tôn trọng lựa chọn lần trước khi còn dùng được', () {
      expect(
        defaultRenderEngine(
          textLanguage: 'vi-VN',
          vieneuReady: true,
          piperHasLanguage: true,
          previous: RenderEngine.piper,
        ),
        RenderEngine.piper,
      );
    });

    test('VieNeu chưa sẵn sàng ⇒ Piper nếu có giọng tiếng Việt', () {
      expect(
        defaultRenderEngine(
            textLanguage: 'vi', vieneuReady: false, piperHasLanguage: true),
        RenderEngine.piper,
      );
      // Không có gì ⇒ VieNeu (màn hiện thẻ cài gói tiếng Việt).
      expect(
        defaultRenderEngine(
            textLanguage: 'vi', vieneuReady: false, piperHasLanguage: false),
        RenderEngine.vieneu,
      );
    });
  });

  group('PSRC-RENDER-ANY — ngôn ngữ/giọng Piper', () {
    final voices = [
      _voice('en_US-amy', 'en-US'),
      _voice('en_US-ryan', 'en-US'),
      _voice('de_DE-thorsten', 'de-DE'),
      _voice('zh_CN-huayan', 'zh-CN'),
    ];

    test('danh sách ngôn ngữ giữ thứ tự, bỏ trùng', () {
      expect(piperRenderLanguages(voices), ['en-US', 'de-DE', 'zh-CN']);
    });

    test('khớp locale, rồi mã 2 ký tự; zh không khớp chéo giản/phồn', () {
      final langs = piperRenderLanguages(voices);
      expect(matchPiperRenderLanguage('en-US', langs), 'en-US');
      expect(matchPiperRenderLanguage('en-GB', langs), 'en-US');
      expect(matchPiperRenderLanguage('de', langs), 'de-DE');
      expect(matchPiperRenderLanguage('zh-TW', langs), isNull);
      expect(matchPiperRenderLanguage('ja-JP', langs), isNull);
      expect(matchPiperRenderLanguage('en-US', const []), isNull);
    });

    test('độ dài đoạn = đọc trực tiếp của từng engine', () {
      expect(const RenderVoiceChoice.vieneu().chunkChars, kVieneuTtsChunkChars);
      expect(
        const RenderVoiceChoice.piper(language: 'en-US').chunkChars,
        kPiperTtsChunkChars,
      );
      expect(const RenderVoiceChoice.vieneu().language, 'vi-VN');
    });

    test('job Piper không đụng job VieNeu (tiền tố engine)', () {
      final service = _code('lib/features/tts/vieneu_render/vieneu_render_service.dart');
      expect(service, contains("'\${setup.engineId}:\${setup.voiceId}'"));
      expect(service, contains('_piper.resolveVoiceName(language, voiceId: voice.voiceId)'));
    });
  });

  group('PSRC-VIENEU-PACK — gói tiếng Việt tải theo nhu cầu', () {
    test('URL đúng repo tác giả (khớp audio.cpp model_specs) và thư mục gguf/', () {
      expect(kVieneuPackRepo, 'pnnbao-ump/VieNeu-TTS-v3-Turbo');
      expect(
        vieneuPackUrl('vieneu-v3-turbo-q8_0.gguf'),
        'https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo/resolve/main/gguf/vieneu-v3-turbo-q8_0.gguf',
      );
      final files = kVieneuPackFiles.map((f) => f.remote).toList();
      expect(files.last, VieneuTtsCore.modelFileName,
          reason: 'model lớn nhất tải cuối');
      expect(files, contains('voices/manifest.json'));
      expect(files, contains('voices/minh_quan_pro/ref_codes.txt'));
      expect(files, contains('voices/minh_quan_pro/speaker.emb.txt'));
    });

    test('tiếp tục bằng Range chỉ khi server trả 206', () {
      expect(vieneuResumeOffset(partBytes: 1000, statusCode: 206), 1000);
      expect(vieneuResumeOffset(partBytes: 1000, statusCode: 200), 0);
      expect(vieneuResumeOffset(partBytes: 0, statusCode: 206), 0);
    });

    test('chỉ gợi ý cài khi nền tảng có engine và engine nạp được', () {
      const ready = VieneuPackStatus(
        engineShips: true,
        nativeLibrary: true,
        model: false,
        dictionary: false,
        defaultVoice: false,
      );
      expect(ready.canOffer, isTrue);
      const unsupported = VieneuPackStatus(
        engineShips: false,
        nativeLibrary: false,
        model: false,
        dictionary: false,
        defaultVoice: false,
      );
      expect(unsupported.canOffer, isFalse);
      const done = VieneuPackStatus(
        engineShips: true,
        nativeLibrary: true,
        model: true,
        dictionary: true,
        defaultVoice: false,
      );
      expect(done.installed, isTrue);
      expect(done.canOffer, isFalse);
    });

    test('không tải ngầm: chỉ cài sau khi người dùng xác nhận', () {
      final card = _code('lib/features/tts/widgets/vieneu_pack_card.dart');
      final confirm = card.indexOf('showAppGlassDialog<bool>(');
      final install = card.indexOf('VieneuPackInstaller.instance.install(');
      expect(confirm, greaterThan(0));
      expect(install, greaterThan(confirm));
      expect(card, contains('if (ok != true || !mounted) return;'));
      // Đăng ký model qua đúng đường import (kiểm GGUF + hỏi lại engine).
      final installer = _code('lib/features/tts/vieneu_pack_installer.dart');
      expect(installer, contains('TtsService().importVieneuModel(modelFile)'));
      expect(installer, contains("'\${target.path}.part'"));
      expect(installer, contains("request.headers['Range'] = 'bytes=\$existing-'"));
    });

    test('thẻ gói có trong Cài đặt › VieNeu và màn «Tạo bản đọc»', () {
      final settings = _code('lib/features/tts/widgets/tts_settings_section.dart');
      expect(settings, contains("Key('settings-vieneu-pack')"));
      final screen = _code('lib/features/tts/vieneu_render/vieneu_render_screen.dart');
      expect(screen, contains('VieneuPackCard(onInstalled:'));
    });
  });

  group('PSRC-VIENEU-WIN — câu báo + đóng gói Windows', () {
    test('thiếu engine: bản cài hỏng vs nền tảng chưa hỗ trợ', () {
      expect(
        vieneuEngineBlockerMessage(VieneuEngineBlocker.noNativeLibrary),
        kVieneuEngineMissingFromInstall,
      );
      expect(
        vieneuEngineBlockerMessage(VieneuEngineBlocker.noNativeLibrary,
            engineShipsOnPlatform: false),
        kVieneuEngineUnsupportedPlatform,
      );
      for (final message in [
        kVieneuEngineMissingFromInstall,
        kVieneuEngineUnsupportedPlatform,
      ]) {
        expect(message, contains('VieNeu'));
        expect(message, isNot(contains('Bản cài này chưa kèm')));
      }
    });

    test('wrapper native biên dịch được cho Windows', () {
      final wrapper = _code('native/tts_vieneu/vieneu_tts.cpp');
      expect(wrapper, contains('#include <windows.h>'));
      expect(wrapper, contains('LoadLibraryW('));
      expect(wrapper, contains('GetModuleHandleExW('));
      expect(wrapper, contains('fs::u8path('));
      expect(wrapper, contains('GetShortPathNameW('));
      expect(wrapper, contains('engine_path('));
    });

    test('CI dựng + chặn bản Windows thiếu DLL VieNeu', () {
      final script = _code('scripts/build_vieneu_windows.ps1');
      expect(script, contains('--no-default-features --features capi'));
      expect(script, contains('cmake -S android/vieneu'));
      final verify = _code('scripts/ci/verify_vieneu_windows_dlls.ps1');
      for (final dll in ['vieneu_tts.dll', 'audiocpp.dll', 'sea_g2p_rs.dll']) {
        expect(script, contains(dll));
        expect(verify, contains(dll));
      }
      expect(verify, contains('sea_g2p_abi_version'));
      expect(verify, contains('vieneu_tts_create'));
      final release = _code('.github/workflows/build_final_complete.yml');
      final build = release.indexOf('./scripts/build_vieneu_windows.ps1 -OutDir windows/libs');
      final flutter = release.indexOf('- name: Build Windows Release');
      final check = release.indexOf('./scripts/ci/verify_vieneu_windows_dlls.ps1');
      expect(build, greaterThan(0));
      expect(flutter, greaterThan(build));
      expect(check, greaterThan(flutter));
      final workflow = _code('.github/workflows/vieneu-engine-windows.yml');
      expect(workflow, contains('ilammy/msvc-dev-cmd@v1'));
      expect(workflow, contains('./scripts/build_vieneu_windows.ps1'));
    });

    test('engine đóng gói trên Android + Windows', () {
      final core = _code('packages/in4up_stt/lib/tts/vieneu_tts_core.dart');
      expect(core, contains('Platform.isAndroid || Platform.isWindows'));
      expect(core, contains("candidates.add('vieneu_tts.dll')"));
    });
  });
}
