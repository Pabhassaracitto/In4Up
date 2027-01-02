// PLAN-065 §13 — DocumentEngineGate: mọi đường hụt đều vắng mặt im lặng
// (null), không loại trừ trường hợp thư viện thật vắng trên máy test. Đường
// nạp thành công cần file native thật nên chứng minh ở workflow Rust.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/services/document_engine_gate.dart';
import 'package:in4up/features/great_library/services/engine_pack_installer.dart';

class _FakeInstaller implements EnginePackInstallerApi {
  _FakeInstaller({this.pack});

  InstalledEnginePack? pack;
  bool installedCalled = false;

  @override
  Future<EnginePackImportResult> importFromBytes(Uint8List bytes) async =>
      EnginePackImportResult.failed(EnginePackImportFailure.ioError);

  @override
  Future<EnginePackImportResult> importFromPath(String path) async =>
      EnginePackImportResult.failed(EnginePackImportFailure.ioError);

  @override
  Future<InstalledEnginePack?> installed() async {
    installedCalled = true;
    return pack;
  }

  @override
  Future<bool> uninstall() async {
    final had = pack != null;
    pack = null;
    return had;
  }
}

InstalledEnginePack _packAt(String path) => InstalledEnginePack(
      engineVersion: '0.14.0',
      platform: 'android',
      abi: 'arm64-v8a',
      apiVersion: 1,
      libraryFileName: 'libin4up_doc_ffi.so',
      libraryPath: path,
    );

void main() {
  group('DocumentEngineGate', () {
    test('nền tảng hỗ trợ đúng danh sách Tier 2', () {
      expect(DocumentEngineGate.isPlatformSupported('android'), isTrue);
      expect(DocumentEngineGate.isPlatformSupported('linux'), isTrue);
      expect(DocumentEngineGate.isPlatformSupported('windows'), isTrue);
      expect(DocumentEngineGate.isPlatformSupported('macos'), isTrue);
      // iOS: sideload không nạp được code tải về — cửa đóng có chủ đích.
      expect(DocumentEngineGate.isPlatformSupported('ios'), isFalse);
    });

    test('nền tảng không hỗ trợ: null ngay, không đụng installer', () async {
      final installer = _FakeInstaller(pack: _packAt('/does/not/matter.so'));
      final gate = DocumentEngineGate(
          installer: installer, operatingSystem: 'ios');
      expect(await gate.tryLoad(), isNull);
      expect(installer.installedCalled, isFalse);
    });

    test('chưa cài gói: null im lặng', () async {
      final gate = DocumentEngineGate(
          installer: _FakeInstaller(), operatingSystem: 'android');
      expect(await gate.tryLoad(), isNull);
    });

    test('gói trỏ tới file không tồn tại: nạp hụt thành null, không ném',
        () async {
      final gate = DocumentEngineGate(
        installer: _FakeInstaller(
            pack: _packAt('/nonexistent-dir-xyz/libin4up_doc_ffi.so')),
        operatingSystem: 'android',
      );
      expect(await gate.tryLoad(), isNull);
    });
  });
}
