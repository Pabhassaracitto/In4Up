// lib/features/great_library/services/engine_pack_installer_stub.dart
//
// Bản web/stub của engine pack installer (PLAN-065 §13): không dart:io →
// không ghi đĩa, không nạp được thư viện native. Mọi thao tác báo
// unsupportedPlatform để UI hiện ghi chú thay vì nút nhập không ăn.

import 'dart:typed_data';

import 'engine_pack_installer.dart';

/// Dựng installer stub cho nền tảng không có dart:io.
Future<EnginePackInstallerApi> createEnginePackInstaller() async =>
    StubEnginePackInstaller();

class StubEnginePackInstaller implements EnginePackInstallerApi {
  static final EnginePackImportResult _unsupported =
      EnginePackImportResult.failed(
          EnginePackImportFailure.unsupportedPlatform);

  @override
  Future<EnginePackImportResult> importFromBytes(Uint8List bytes) async =>
      _unsupported;

  @override
  Future<EnginePackImportResult> importFromPath(String path) async =>
      _unsupported;

  @override
  Future<InstalledEnginePack?> installed() async => null;

  @override
  Future<bool> uninstall() async => false;
}
