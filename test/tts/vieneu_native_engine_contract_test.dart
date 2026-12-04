// test/tts/vieneu_native_engine_contract_test.dart — BETA-1.29.0 · lane L6
//
// "Máy bắt" cho HỢP ĐỒNG của engine native VieNeu-TTS (audio.cpp + wrapper C):
// engine chỉ thật sự chạy được khi 3 mảnh cùng có mặt — `libvieneu_tts.so`
// (submodule audio.cpp), `libsea_g2p_rs.so` (Rust, jniLibs) và `sea_g2p.bin`
// (từ điển, cạnh model). Test này khoá các bất biến dễ bị merge làm hỏng lại:
//
//   1. VieNeu phát 48 kHz STEREO; hợp đồng FFI của app là MONO float32 ⇒
//      wrapper phải TRỘN KÊNH, không được memcpy thô (mất nửa dữ liệu + phát
//      nhanh gấp đôi).
//   2. Từ điển SEA-G2P phải được truyền khi có mặt; đường dẫn thư viện chỉ
//      override khi người dùng đặt .so cạnh model — mặc định để audio.cpp
//      `dlopen` theo tên (lib nằm trong jniLibs của APK).
//   3. Hai submodule engine phải được khai báo trong `.gitmodules` (gitlink là
//      thứ duy nhất khiến CI tải được mã nguồn audio.cpp / sea-g2p).
//   4. Workflow build engine phải kiểm đủ 3 `.so` trong APK — nếu không, "build
//      xanh" vẫn có thể là APK thiếu engine.
//
// Thuần đọc file — không plugin, không isolate, chạy được trên CI.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// Bỏ dòng comment để source-scan không bắt nhầm chữ nằm trong giải thích.
String _codeOnly(String src) => src
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

/// Như [_codeOnly] nhưng cho CMake/Gradle — bỏ cả comment `#`.
String _codeOnlyHash(String src) => src
    .split('\n')
    .where((line) =>
        !line.trimLeft().startsWith('//') && !line.trimLeft().startsWith('#'))
    .join('\n');

void main() {
  group('VieNeu native engine — hợp đồng build/âm thanh', () {
    final wrapper = _codeOnly(_read('native/tts_vieneu/vieneu_tts.cpp'));

    test('stereo 48 kHz của VieNeu được trộn về mono', () {
      expect(
        wrapper.contains('if (channels > 1)'),
        isTrue,
        reason: 'Thiếu nhánh trộn kênh — PCM stereo sẽ bị cắt nửa và phát 2×',
      );
      expect(
        wrapper.contains('out[i] = acc / static_cast<float>(channels);'),
        isTrue,
        reason: 'Không trộn trung bình các kênh',
      );
      // memcpy thô chỉ còn được phép ở nhánh mono.
      expect(
        wrapper.contains('std::memcpy(out, samples, frames * sizeof(float));'),
        isTrue,
        reason: 'Nhánh mono vẫn phải copy trực tiếp',
      );
      expect(
        RegExp(r'channels\s*>\s*1').hasMatch(wrapper),
        isTrue,
      );
    });

    test('SEA-G2P: truyền từ điển khi có, thư viện chỉ override khi có file', () {
      expect(
        wrapper.contains('const fs::path g2p_dict_path = folder / kG2pDictName;'),
        isTrue,
      );
      expect(
        wrapper.contains('if (file_exists(g2p_dict_path.u8string().c_str()))'),
        isTrue,
        reason: 'Thiếu từ điển thì audio.cpp ném lỗi cần sea_g2p.bin',
      );
      expect(
        wrapper.contains('"vieneu_v3_turbo.g2p_dict_file"'),
        isTrue,
      );
      // PSRC-G2P-LOAD (beta 1.34.0, máy thật): KHÔNG phó mặc audio.cpp
      // `dlopen` theo TÊN rồi nuốt lý do ("could not load the sea-g2p library
      // by name"). Wrapper phải tự dò (cạnh model → cạnh libvieneu_tts.so =
      // nativeLibraryDir → theo tên), `dlopen` thử, truyền đường dẫn TUYỆT ĐỐI
      // và báo nguyên văn `dlerror()` khi hỏng.
      expect(
        wrapper.contains(
            'const G2pLibraryResolution g2p = resolve_g2p_library(folder);'),
        isTrue,
        reason: 'create() phải dò SEA-G2P trước khi tạo session',
      );
      expect(wrapper.contains('own_library_dir()'), isTrue,
          reason: 'Phải tìm libsea_g2p_rs.so cạnh libvieneu_tts.so (jniLibs)');
      expect(wrapper.contains('find_g2p_library(dir)'), isTrue,
          reason: 'Lib người dùng chép cạnh model vẫn được ưu tiên');
      expect(wrapper.contains('dlerror()'), isTrue,
          reason: 'Lỗi nạp phải kèm lý do thật của linker');
      expect(wrapper.contains('"sea_g2p_abi_version"'), isTrue,
          reason: 'Phải từ chối bản build thiếu C ABI (PyO3)');
      expect(
        wrapper.contains('"vieneu_v3_turbo.g2p_library",') &&
            wrapper.contains('g2p.path.c_str()'),
        isTrue,
        reason: 'Đường dẫn đã dò phải được truyền cho audio.cpp',
      );
    });

    // PSRC-VIENEU-LANG (bản 1.34.0, máy thật): "VieNeu-TTS talker unsupported
    // language: vi-VN". audio.cpp (family vieneu_v3_turbo) không có bảng
    // codec_language_id ⇒ talker chỉ nhận "auto". Wrapper chốt "vi*" ở tầng
    // của mình rồi luôn truyền "Auto" cho audio.cpp.
    test('synthesize truyền "Auto" cho audio.cpp, không chuyển vi-VN', () {
      expect(wrapper.contains('const char * kAudiocppTalkerLanguage = "Auto";'),
          isTrue);
      expect(
        wrapper.contains(
            'audiocpp_request_set_text(request, text, kAudiocppTalkerLanguage)'),
        isTrue,
        reason: 'Truyền language của app xuống talker sẽ tái hiện lỗi '
            '"unsupported language: vi-VN"',
      );
      expect(
        wrapper.contains('audiocpp_request_set_text(request, text, language)'),
        isFalse,
      );
      // Chốt chặn "chỉ tiếng Việt" vẫn phải nằm ở wrapper.
      expect(wrapper.contains('std::strncmp(language, "vi", 2) != 0'), isTrue);
    });

    test('workflow PHÁT HÀNH chặn APK thiếu/hỏng lib VieNeu (PSRC-G2P-LOAD)', () {
      const script = 'scripts/ci/verify_vieneu_native_libs.sh';
      final body = _read(script);
      for (final lib in <String>[
        'libvieneu_tts.so',
        'libaudiocpp.so',
        'libsea_g2p_rs.so',
      ]) {
        expect(body.contains(lib), isTrue, reason: '$script phải kiểm $lib');
      }
      // Đúng 7 symbol audio.cpp `bind` trong text_frontend.cpp.
      for (final sym in <String>[
        'sea_g2p_abi_version',
        'sea_g2p_last_error',
        'sea_g2p_open',
        'sea_g2p_close',
        'sea_g2p_string_free',
        'sea_g2p_phonemize',
        'sea_g2p_normalize',
      ]) {
        expect(body.contains(sym), isTrue, reason: '$script phải kiểm $sym');
      }
      expect(body.contains('MIN_ALIGN=16384'), isTrue,
          reason: 'Phải kiểm căn trang 16 KB (Android 15+)');

      final release = _read('.github/workflows/build_final_complete.yml');
      final verifyAt = release.indexOf('bash $script');
      final releaseAt = release.indexOf('Push APKs to GitHub Release');
      expect(verifyAt, greaterThan(0),
          reason: 'build_final_complete.yml phải chạy $script — bản 1.34.0 '
              'lên Release mà không ai kiểm libsea_g2p_rs.so');
      expect(verifyAt, lessThan(releaseAt),
          reason: 'Phải kiểm TRƯỚC khi đẩy APK lên Release');
      expect(
        release.contains(
            'test -s android/app/src/main/jniLibs/arm64-v8a/libsea_g2p_rs.so'),
        isTrue,
        reason: 'Bước cargo-ndk phải fail nếu không tạo ra .so',
      );

      final engine = _read('.github/workflows/vieneu_engine_build.yml');
      expect(engine.contains('bash $script'), isTrue);
    });

    test('hai submodule engine được khai báo trong .gitmodules', () {
      final modules = _read('.gitmodules');
      expect(modules.contains('path = third_party/audio.cpp'), isTrue);
      expect(modules.contains('https://github.com/0xShug0/audio.cpp'), isTrue);
      expect(modules.contains('path = third_party/sea-g2p'), isTrue);
      expect(modules.contains('https://github.com/pnnbao97/sea-g2p'), isTrue);
    });

    test('module :vieneu build engine; :app KHÔNG add audio.cpp (trùng ggml)', () {
      final cmake = _read('android/vieneu/CMakeLists.txt');
      expect(cmake.contains('add_library(vieneu_tts SHARED'), isTrue);
      expect(cmake.contains('native/tts_vieneu/vieneu_tts.cpp'), isTrue);
      expect(cmake.contains('third_party/audio.cpp'), isTrue);
      // `AUDIOCPP_MODEL_SET` / `AUDIOCPP_MODELS` chỉ chọn model được biên dịch
      // (bỏ đi ⇒ build `full` ⇒ latentsync/video.cpp lỗi trên NDK).
      expect(cmake.contains('AUDIOCPP_MODELS'), isTrue);
      // PSRC-171: model spec KHÔNG do hai option trên cấp (bảng spec chỉ đầy
      // khi AUDIOCPP_DEPLOYMENT_BUILD=ON) ⇒ wrapper tự nhúng.
      expect(cmake.contains('vieneu_model_spec.inc'), isTrue);

      // Bất biến then chốt: audio.cpp kéo ggml riêng của nó; llama.cpp của :app
      // cũng kéo ggml ⇒ hai bản trong CÙNG project CMake trùng target
      // `ggml::ggml` (run 43318161013 configure đỏ). :app phải KHÔNG còn
      // add_subdirectory(audio.cpp).
      final appCmake =
          _codeOnlyHash(_read('android/app/src/main/cpp/ai/CMakeLists.txt'));
      expect(
        // Raw string: `${...}` trong Dart sẽ bị nội suy nếu không escape.
        appCmake.contains(r'add_subdirectory(${AUDIOCPP_ROOT}'),
        isFalse,
        reason: 'Thêm lại audio.cpp vào project CMake của :app sẽ tái hiện lỗi '
            'add_library cannot create ALIAS target "ggml::ggml"',
      );

      final settings = _read('android/settings.gradle.kts');
      expect(settings.contains('include(":vieneu")'), isTrue,
          reason: 'Thiếu include ⇒ module không được build');
      final appGradle = _read('android/app/build.gradle.kts');
      expect(appGradle.contains('implementation(project(":vieneu"))'), isTrue,
          reason: 'Thiếu dependency ⇒ .so của module không được đóng gói vào APK');

      final workflow = _read('.github/workflows/vieneu_engine_build.yml');
      for (final lib in <String>[
        'libvieneu_tts.so',
        'libaudiocpp.so',
        'libsea_g2p_rs.so',
      ]) {
        expect(workflow.contains(lib), isTrue,
            reason: 'Workflow phải xác minh $lib có trong APK');
      }
      expect(workflow.contains('--features capi'), isTrue,
          reason: 'SEA-G2P phải build bằng C ABI (không kéo PyO3)');
      expect(workflow.contains('third_party/sea-g2p/Cargo.toml'), isTrue);
    });
  });
}
