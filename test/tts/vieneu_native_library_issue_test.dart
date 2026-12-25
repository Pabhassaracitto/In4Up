// test/tts/vieneu_native_library_issue_test.dart — THƯ-32
// VIENEU-DESKTOP-AUDIT-001: Windows/Linux báo "thiếu engine VieNeu-TTS"
// (libvieneu_tts). Nhiệm vụ nghiệm thu: loader + thông báo PHÂN BIỆT được
// thiếu file · thiếu phụ thuộc · sai kiến trúc · lỗi khởi tạo; fallback
// không crash.
//
//   1. `classifyVieneuLibraryOpenError` — hàm thuần phân loại câu lỗi OS
//      của `DynamicLibrary.open` (Windows LoadLibrary / Linux dlerror).
//      Windows dùng CÙNG câu "module could not be found" cho cả thiếu file
//      lẫn thiếu phụ thuộc ⇒ chỉ phân biệt được khi biết file có tồn tại.
//   2. `classifyVieneuNativeLoadError` — lỗi khởi tạo / lỗi nạp thư viện
//      không được gộp vào engineLoadFailed (trước đây mọi thứ đổ về một
//      câu "kiểm tra…", UI không biết thiếu gì).
//   3. Hợp đồng code: probe/worker/ghi chú UI có nối chi tiết phân loại
//      tới người dùng (đọc file — cùng kiểu máy bắt của psrc171/psrc187).
//
// Thuần logic + đọc file — không plugin, không native lib, không isolate.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('THƯ-32 — phân loại lỗi nạp thư viện (thuần)', () {
    test('thiếu file: file không tồn tại + câu lỗi OS phổ biến', () {
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: false,
          osError:
              "Failed to load dynamic library 'vieneu_tts.dll': The "
              'specified module could not be found.',
        ),
        VieneuNativeLibraryIssue.missingFile,
      );
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: false,
          osError:
              'libvieneu_tts.so: cannot open shared object file: No such '
              'file or directory',
        ),
        VieneuNativeLibraryIssue.missingFile,
      );
    });

    test('thiếu phụ thuộc: file CÓ thật nhưng nạp trượt vì DLL/.so phụ', () {
      // Windows error 126 — cùng câu với thiếu file, khác ở fileExists.
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              "Failed to load dynamic library 'vieneu_tts.dll': The "
              'specified module could not be found.',
        ),
        VieneuNativeLibraryIssue.missingDependency,
      );
      // Linux: dlerror nêu đúng .so phụ thuộc còn thiếu.
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              'libaudiocpp.so: cannot open shared object file: No such '
              'file or directory',
        ),
        VieneuNativeLibraryIssue.missingDependency,
      );
    });

    test('sai kiến trúc: ELF class / Win32 application', () {
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              'libvieneu_tts.so: wrong ELF class: ELFCLASS32',
        ),
        VieneuNativeLibraryIssue.wrongArchitecture,
      );
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: false,
          osError: 'libvieneu_tts.so: invalid ELF header',
        ),
        VieneuNativeLibraryIssue.wrongArchitecture,
      );
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              "Failed to load dynamic library 'vieneu_tts.dll': "
              '%1 is not a valid Win32 application.',
        ),
        VieneuNativeLibraryIssue.wrongArchitecture,
      );
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              "Failed to load dynamic library 'vieneu_tts.dll': is not "
              'a valid Win32 application.',
        ),
        VieneuNativeLibraryIssue.wrongArchitecture,
      );
    });

    test('thiếu export khi nạp: procedure/symbol trượt', () {
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError:
              'The specified procedure could not be found.',
        ),
        VieneuNativeLibraryIssue.missingExport,
      );
    });

    test('lỗi lạ giữ lớp loadFailed, không đoán bừa', () {
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError: 'Access is denied.',
        ),
        VieneuNativeLibraryIssue.loadFailed,
      );
      // Lỗi KHÔNG phải file/OS (văn bản lung tung) cũng không rơi nhầm
      // lớp thiếu file khi file vẫn còn.
      expect(
        classifyVieneuLibraryOpenError(
          fileExists: true,
          osError: 'something else entirely',
        ),
        VieneuNativeLibraryIssue.loadFailed,
      );
    });

    test('câu chi tiết nêu đúng lớp + tên thư viện', () {
      final missingFile = vieneuNativeLibraryIssueDetail(
        VieneuNativeLibraryIssue.missingFile,
        libraryName: 'vieneu_tts.dll',
      );
      expect(missingFile, contains('thiếu file'));
      expect(missingFile, contains('vieneu_tts.dll'));

      final missingDep = vieneuNativeLibraryIssueDetail(
        VieneuNativeLibraryIssue.missingDependency,
        libraryName: 'vieneu_tts.dll',
        osError: 'The specified module could not be found.',
      );
      expect(missingDep, contains('thiếu phụ thuộc'));
      expect(missingDep, contains('vieneu_tts.dll'));
      expect(missingDep, contains('specified module'));

      final wrongArch = vieneuNativeLibraryIssueDetail(
        VieneuNativeLibraryIssue.wrongArchitecture,
        libraryName: 'libvieneu_tts.so',
        osError: 'wrong ELF class: ELFCLASS32',
      );
      expect(wrongArch, contains('sai kiến trúc'));
      expect(wrongArch, contains('libvieneu_tts.so'));

      final missingExport = vieneuNativeLibraryIssueDetail(
        VieneuNativeLibraryIssue.missingExport,
        libraryName: 'vieneu_tts.dll',
      );
      expect(missingExport, contains('vieneu_tts_create'));

      // Bốn lớp phải ra bốn câu KHÁC nhau (nghiệm thu: thông báo phân biệt).
      final all = {
        missingFile,
        missingDep,
        wrongArch,
        missingExport,
        vieneuNativeLibraryIssueDetail(
          VieneuNativeLibraryIssue.loadFailed,
          libraryName: 'vieneu_tts.dll',
          osError: 'Access is denied.',
        ),
      };
      expect(all.length, 5, reason: 'mỗi lớp một câu, không dùng chung');
    });

    test('chi tiết không bị cắt mất khi lỗi OS quá dài', () {
      final detail = vieneuNativeLibraryIssueDetail(
        VieneuNativeLibraryIssue.loadFailed,
        libraryName: 'vieneu_tts.dll',
        osError: 'x' * 500,
      );
      expect(detail.length, lessThan(400));
      expect(detail, contains('…'));
    });
  });

  group('THƯ-32 — lỗi nạp thư viện không gộp vào lỗi khởi tạo model', () {
    test('câu của worker/StateError ⇒ noNativeLibrary', () {
      expect(
        classifyVieneuNativeLoadError(
          'Không load được thư viện native libvieneu_tts: thiếu file '
          'vieneu_tts.dll — không thấy cạnh file thực thi',
        ),
        VieneuEngineBlocker.noNativeLibrary,
      );
      expect(
        classifyVieneuNativeLoadError(
          'VieNeu-TTS native library (libvieneu_tts) is not bundled in '
          'this build — thiếu phụ thuộc khi nạp vieneu_tts.dll',
        ),
        VieneuEngineBlocker.noNativeLibrary,
      );
      expect(
        classifyVieneuNativeLoadError(
          "Failed to load dynamic library 'vieneu_tts.dll': The specified "
          'module could not be found.',
        ),
        VieneuEngineBlocker.noNativeLibrary,
      );
    });

    test('câu lỗi nạp MODEL vẫn phân loại như cũ (hồi quy PSRC-171)', () {
      expect(
        classifyVieneuNativeLoadError(
          "vieneu_tts_create: nạp model thất bại: model spec not found "
          "for family 'vietneu_tts'",
        ),
        VieneuEngineBlocker.modelSpecMissing,
      );
      expect(
        classifyVieneuNativeLoadError(
          'vieneu_tts_create: nạp model thất bại: missing sea_g2p.bin '
          'next to the model',
        ),
        VieneuEngineBlocker.noPhonemeDictionary,
      );
      expect(
        classifyVieneuNativeLoadError(
          'Speaker embedding file x must contain exactly 192 float '
          'values, but got 256',
        ),
        VieneuEngineBlocker.voiceDataUnusable,
      );
      expect(
        classifyVieneuNativeLoadError('std::bad_alloc: out of memory'),
        VieneuEngineBlocker.engineLoadFailed,
      );
    });

    test('bốn câu lỗi khởi tạo/model vẫn riêng biệt (không trùng câu)', () {
      final messages = <VieneuEngineBlocker, String>{
        for (final blocker in VieneuEngineBlocker.values)
          blocker: vieneuEngineBlockerMessage(blocker),
      };
      expect(messages.values.toSet().length, VieneuEngineBlocker.values.length);
    });
  });

  group('THƯ-32 — hợp đồng nối chi tiết tới người dùng (đọc code)', () {
    test('core: probe phân loại + worker báo kèm chi tiết', () {
      final core = _read(
          'packages/in4up_stt/lib/tts/vieneu_tts_core.dart');
      expect(core.contains('classifyVieneuLibraryOpenError('), isTrue,
          reason: 'probe phải phân loại, không bắt lỗi về false im lặng');
      expect(core.contains('nativeLibraryIssueDetail'), isTrue,
          reason: 'chi tiết phải expose cho engine/UI');
      expect(
        core.contains(r"'${detail == null ? '' : ': $detail'}'"),
        isTrue,
        reason: 'lỗi worker phải kèm chi tiết đã phân loại (THƯ-32)',
      );
      expect(core.contains('detail == null'), isTrue);
      expect(core.contains('_nativeLibraryIssueDetail'), isTrue,
          reason: 'StateError "not bundled" phải kèm chi tiết');
    });

    test('engine: probe mang nativeIssueDetail + init ghi lastInitError', () {
      final engine =
          _read('lib/features/tts/engines/vieneu_tts_engine.dart');
      expect(engine.contains('this.nativeIssueDetail'), isTrue);
      expect(engine.contains('nativeIssueDetail: nativeBundled'), isTrue);
      expect(engine.contains('_lastInitError = VieneuTtsCore.nativeLibraryIssueDetail'),
          isTrue,
          reason: 'nhánh thiếu thư viện phải để lại chi tiết cho UI/log');
      // Giữ hợp đồng psrc171: phân loại lỗi khởi tạo vẫn chạy.
      expect(engine.contains('classifyVieneuNativeLoadError(_lastInitError!)'),
          isTrue);
    });

    test('settings: hiện chi tiết sau câu dịch qua kênh "Lỗi:" có sẵn', () {
      final settings =
          _read('lib/features/tts/widgets/tts_settings_section.dart');
      expect(settings.contains("suffixKey: detail == null ? null : 'Lỗi: {value0}'"),
          isTrue,
          reason: 'dùng đúng khóa đã dịch 8 locale, không sinh khóa mới');
      expect(settings.contains('probe.nativeIssueDetail'), isTrue);
      // Nối suffix phải có khoảng cách (không dính chữ).
      expect(settings.contains(": '\$text \${fill(suffixKey!, suffixArgs)}'"),
          isTrue,
          reason: 'suffix nối với 1 khoảng trắng');
    });

    test('TtsService: ngoại lệ không sẵn sàng mang chi tiết phân loại', () {
      final service = _read('lib/features/tts/tts_service.dart');
      expect(service.contains('detail: probe.nativeIssueDetail'), isTrue);
    });
  });
}
