// lib/features/great_library/services/engine_pack_installer_io.dart
//
// Bản native của EnginePackInstallerApi (PLAN-065 §13): cài gói engine từ
// file cục bộ vào `extension_packs/doc_engine/<version>/<abi>/` trong
// application support dir — ghi thư mục tạm cùng gốc rồi rename (atomic
// trên cùng filesystem), kèm meta JSON. Mọi đường đọc trạng thái đều không
// ném: thiếu/hỏng thì coi như chưa cài (gate nuốt thành vắng mặt im lặng).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:in4up_docs/in4up_docs.dart' show DocumentEngine;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/pack_manifest.dart' show kPackHardCeilingBytes;
import 'engine_pack_installer.dart';

/// Dựng installer thật: gốc là application support dir của app.
Future<EnginePackInstallerApi> createEnginePackInstaller() async {
  final supportDir = await getApplicationSupportDirectory();
  return IoEnginePackInstaller(supportDir: supportDir);
}

class IoEnginePackInstaller implements EnginePackInstallerApi {
  IoEnginePackInstaller({
    required Directory supportDir,
    String? operatingSystem,
    String? abi,
  })  : _supportDir = supportDir,
        _os = operatingSystem ?? Platform.operatingSystem,
        _abi = abi ??
            abiForPlatform(
              os: Platform.operatingSystem,
              versionString: Platform.version,
            );

  final Directory _supportDir;
  final String _os;
  final String _abi;

  Directory get _root =>
      Directory(p.join(_supportDir.path, kEnginePackRootRelative));

  String _abiDirPath(String engineVersion) =>
      p.join(_root.path, engineVersion, _abi);

  @override
  Future<EnginePackImportResult> importFromPath(String path) async {
    try {
      final file = File(path);
      if (await file.length() > kPackHardCeilingBytes) {
        return EnginePackImportResult.failed(
            EnginePackImportFailure.tooLarge);
      }
      return importFromBytes(await file.readAsBytes());
    } on Object {
      return EnginePackImportResult.failed(EnginePackImportFailure.ioError);
    }
  }

  @override
  Future<EnginePackImportResult> importFromBytes(Uint8List bytes) async {
    final verified = verifyEnginePackBytes(bytes, os: _os, abi: _abi);
    final failure = verified.failure;
    if (failure != null) {
      return EnginePackImportResult.failed(failure, verified.verifyErrors);
    }
    final manifest = verified.manifest!;
    final libraryBytes = verified.libraryBytes!;
    final version = manifest.engineVersion!;
    final entryName = DocumentEngine.libraryFileNameFor(_os);
    final abiDirPath = _abiDirPath(version);
    final installed = InstalledEnginePack(
      engineVersion: version,
      platform: _os,
      abi: _abi,
      apiVersion: manifest.apiVersion ?? 0,
      libraryFileName: entryName,
      libraryPath: p.join(abiDirPath, entryName),
      fileSha256: sha256.convert(bytes).toString(),
      installedAtIso: DateTime.now().toUtc().toIso8601String(),
    );

    Directory? tmpDir;
    try {
      await _root.create(recursive: true);
      tmpDir = Directory(
          p.join(_root.path, '.tmp-${DateTime.now().microsecondsSinceEpoch}'));
      await tmpDir.create(recursive: true);
      await File(p.join(tmpDir.path, entryName))
          .writeAsBytes(libraryBytes, flush: true);
      await File(p.join(tmpDir.path, kEnginePackMetaFile))
          .writeAsString(encodeEnginePackMeta(installed), flush: true);
      final target = Directory(abiDirPath);
      if (await target.exists()) {
        await target.delete(recursive: true);
      }
      // rename(2) đòi thư mục cha của đích tồn tại — <version>/ chưa có khi
      // cài lần đầu (tmpDir chỉ tạo gốc + thư mục tạm).
      await Directory(p.dirname(abiDirPath)).create(recursive: true);
      await tmpDir.rename(target.path);
      tmpDir = null;
      return EnginePackImportResult.success(installed);
    } on Object {
      return EnginePackImportResult.failed(EnginePackImportFailure.ioError);
    } finally {
      final tmp = tmpDir;
      if (tmp != null) {
        try {
          await tmp.delete(recursive: true);
        } on Object {
          // Dọn dẹp best-effort: thư mục .tmp sót lại bị installed() bỏ qua.
        }
      }
    }
  }

  @override
  Future<InstalledEnginePack?> installed() async {
    try {
      final root = _root;
      if (!await root.exists()) return null;
      final candidates = <InstalledEnginePack>[];
      await for (final entry in root.list(followLinks: false)) {
        if (entry is! Directory) continue;
        if (p.basename(entry.path).startsWith('.')) continue;
        final abiDir = Directory(p.join(entry.path, _abi));
        if (!await abiDir.exists()) continue;
        final metaFile = File(p.join(abiDir.path, kEnginePackMetaFile));
        if (!await metaFile.exists()) continue;
        final decoded = jsonDecode(await metaFile.readAsString());
        if (decoded is! Map<String, dynamic>) continue;
        final libName = (decoded['libraryFileName'] as String?) ?? '';
        if (libName.isEmpty) continue;
        final libPath = p.join(abiDir.path, libName);
        if (!await File(libPath).exists()) continue;
        candidates.add(
            InstalledEnginePack.fromMetaJson(decoded, libraryPath: libPath));
      }
      return pickBestEnginePack(candidates, os: _os, abi: _abi);
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> uninstall() async {
    try {
      final current = await installed();
      if (current == null) return false;
      await Directory(p.dirname(current.libraryPath))
          .delete(recursive: true);
      return true;
    } on Object {
      return false;
    }
  }
}
