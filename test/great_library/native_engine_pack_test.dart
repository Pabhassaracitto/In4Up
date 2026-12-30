// PLAN-065 §13 — pack native-engine: manifest nới lỏng đúng phạm vi, verify
// bytes của gói engine, và vòng đời cài đặt tại chỗ của installer io
// (nhập bytes → installed() tìm thấy → gỡ). Pack giả do PackFile.build tạo
// với thư viện rỗng — kiểm chứng đường gói, không kiểm chứng engine thật.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/great_library/models/pack_manifest.dart';
import 'package:in4up/features/great_library/services/engine_pack_installer.dart';
import 'package:in4up/features/great_library/services/engine_pack_installer_io.dart';
import 'package:in4up/features/great_library/services/pack_file.dart';

PackManifest engineManifest({
  String platform = 'android',
  String abi = 'arm64-v8a',
  String engineVersion = '0.14.0',
  int apiVersion = 1,
  String? minAppVersion,
  PackType type = PackType.nativeEngine,
}) =>
    PackManifest(
      id: 'doc-engine',
      type: type,
      title: 'Document Engine',
      platform: platform,
      abi: abi,
      engineVersion: engineVersion,
      apiVersion: apiVersion,
      minAppVersion: minAppVersion,
      version: 1,
      status: PackStatus.published,
    );

Uint8List buildEnginePack({
  PackManifest? manifest,
  String entryName = 'libin4up_doc_ffi.so',
  List<int> libraryBytes = const [1, 2, 3, 4],
}) {
  final result = PackFile.build(
    manifest: manifest ?? engineManifest(),
    dataFiles: {entryName: libraryBytes},
  );
  return result.bytes;
}

void main() {
  group('PackManifest native-engine', () {
    test('hợp lệ mà không cần trường nội dung học', () {
      expect(engineManifest().validate(), isEmpty);
    });

    test('thiếu khóa tương thích thì báo đúng mã', () {
      final noPlatform = engineManifest(platform: '');
      expect(noPlatform.validate(), contains('engine-platform-empty'));
      final noAbi = engineManifest(abi: '');
      expect(noAbi.validate(), contains('engine-abi-empty'));
      final badVersion = engineManifest(engineVersion: '');
      expect(badVersion.validate(), contains('engine-version-empty'));
      final badApi = engineManifest(apiVersion: 0);
      expect(badApi.validate(), contains('engine-api-version-invalid'));
    });

    test('pack nội dung vẫn bị ràng buộc cũ (không nới nhầm)', () {
      final vocab = PackManifest(
        id: 'vocab-1',
        type: PackType.vocab,
        title: 'Từ vựng',
      );
      final errors = vocab.validate();
      expect(errors, contains('license-missing-or-unknown'));
      expect(errors, contains('srcLang-empty'));
      expect(errors, isNot(contains('engine-platform-empty')));
    });

    test('JSON round-trip giữ khóa engine, pack cũ thiếu khóa vẫn đọc được',
        () {
      final manifest = engineManifest(minAppVersion: '1.41.0');
      final restored = PackManifest.fromJson(manifest.toJson());
      expect(restored.type, PackType.nativeEngine);
      expect(restored.platform, 'android');
      expect(restored.abi, 'arm64-v8a');
      expect(restored.engineVersion, '0.14.0');
      expect(restored.apiVersion, 1);
      expect(restored.minAppVersion, '1.41.0');

      final legacy = PackManifest.fromJson({
        'schemaVersion': 1,
        'id': 'vocab-1',
        'type': 'vocab',
        'title': 'Từ',
        'srcLang': 'en',
        'dstLang': 'vi',
        'license': 'cc0',
        'author': {'uid': '', 'displayName': 'A'},
      });
      expect(legacy.platform, isNull);
      expect(legacy.apiVersion, isNull);
    });
  });

  group('verifyEnginePackBytes', () {
    test('gói đúng chuẩn đạt', () {
      final result = verifyEnginePackBytes(
        buildEnginePack(),
        os: 'android',
        abi: 'arm64-v8a',
      );
      expect(result.ok, isTrue);
      expect(result.manifest!.engineVersion, '0.14.0');
      expect(result.libraryBytes, [1, 2, 3, 4]);
    });

    test('sai nền tảng / sai ABI bị chặn đúng lý do', () {
      final bytes = buildEnginePack();
      expect(
        verifyEnginePackBytes(bytes, os: 'linux', abi: 'arm64-v8a').failure,
        EnginePackImportFailure.platformMismatch,
      );
      expect(
        verifyEnginePackBytes(bytes, os: 'android', abi: 'x86_64').failure,
        EnginePackImportFailure.abiMismatch,
      );
    });

    test('pack nội dung không phải engine bị từ chối theo loại', () {
      final vocabManifest = PackManifest(
        id: 'vocab-1',
        type: PackType.vocab,
        title: 'Từ vựng',
        srcLang: 'en',
        dstLang: 'vi',
        license: PackLicense.cc0,
        author: const PackAuthor(uid: '', displayName: 'Tác giả'),
      );
      final bytes = PackFile.build(
        manifest: vocabManifest,
        dataFiles: {
          'vocab.json': [1, 2],
        },
      ).bytes;
      final result = verifyEnginePackBytes(bytes,
          os: 'android', abi: 'arm64-v8a');
      expect(result.failure, EnginePackImportFailure.notEnginePack);
    });

    test('thiếu thư viện trong gói → entryMissing', () {
      final bytes = buildEnginePack(entryName: 'khac.bin');
      final result = verifyEnginePackBytes(bytes,
          os: 'android', abi: 'arm64-v8a');
      expect(result.failure, EnginePackImportFailure.entryMissing);
    });

    test('bytes hỏng (cắt cụt) → corruptPack', () {
      final bytes = buildEnginePack();
      final truncated = Uint8List.fromList(bytes.sublist(0, bytes.length ~/ 2));
      final result = verifyEnginePackBytes(truncated,
          os: 'android', abi: 'arm64-v8a');
      expect(result.failure, EnginePackImportFailure.corruptPack);
    });

    test('engineVersion nguy hiểm bị chặn trước khi thành tên thư mục', () {
      final bytes =
          buildEnginePack(manifest: engineManifest(engineVersion: '../evil'));
      // Manifest vẫn qua validate (chỉ kiểm rỗng) — tầng verify chặn segment.
      final result = verifyEnginePackBytes(bytes,
          os: 'android', abi: 'arm64-v8a');
      expect(result.failure, EnginePackImportFailure.unsafeVersion);
    });
  });

  group('hàm thuần phụ trợ', () {
    test('compareEngineVersions theo đoạn số', () {
      expect(compareEngineVersions('0.14.0', '0.9.9'), greaterThan(0));
      expect(compareEngineVersions('1.0', '1.0.0'), 0);
      expect(compareEngineVersions('0.14.0', '0.15.0'), lessThan(0));
      expect(compareEngineVersions('2', '10'), lessThan(0));
    });

    test('isSafeEngineVersionSegment', () {
      expect(isSafeEngineVersionSegment('0.14.0'), isTrue);
      expect(isSafeEngineVersionSegment('1.0-beta_2'), isTrue);
      expect(isSafeEngineVersionSegment('../evil'), isFalse);
      expect(isSafeEngineVersionSegment('a/b'), isFalse);
      expect(isSafeEngineVersionSegment(''), isFalse);
      expect(isSafeEngineVersionSegment('.hidden'), isFalse);
    });

    test('abiForPlatform', () {
      expect(abiForPlatform(os: 'android', versionString: ''), 'arm64-v8a');
      expect(abiForPlatform(os: 'windows', versionString: ''), 'x86_64');
      expect(
        abiForPlatform(os: 'linux', versionString: '3.x on "linux_arm64"'),
        'aarch64',
      );
      expect(
        abiForPlatform(os: 'linux', versionString: '3.x on "linux_x64"'),
        'x86_64',
      );
      expect(
        abiForPlatform(os: 'macos', versionString: '3.x on "macos_arm64"'),
        'arm64',
      );
    });

    test('pickBestEnginePack lọc khớp và chọn bản mới nhất', () {
      InstalledEnginePack pack(String v, String abi) => InstalledEnginePack(
            engineVersion: v,
            platform: 'android',
            abi: abi,
            apiVersion: 1,
            libraryFileName: 'libin4up_doc_ffi.so',
            libraryPath: '/x/$v/$abi.so',
          );
      final picked = pickBestEnginePack(
        [pack('0.14.0', 'arm64-v8a'), pack('0.15.1', 'arm64-v8a'), pack('9.9.9', 'x86_64')],
        os: 'android',
        abi: 'arm64-v8a',
      );
      expect(picked!.engineVersion, '0.15.1');
      expect(
        pickBestEnginePack(const [], os: 'android', abi: 'arm64-v8a'),
        isNull,
      );
    });
  });

  group('IoEnginePackInstaller vòng đời tại chỗ', () {
    late Directory supportDir;
    late IoEnginePackInstaller installer;

    setUp(() async {
      supportDir = await Directory.systemTemp.createTemp('engine_pack_test_');
      installer = IoEnginePackInstaller(
        supportDir: supportDir,
        operatingSystem: 'android',
        abi: 'arm64-v8a',
      );
    });

    tearDown(() async {
      if (await supportDir.exists()) {
        await supportDir.delete(recursive: true);
      }
    });

    test('chưa cài gì → installed() null; cài → tìm thấy; gỡ → sạch', () async {
      expect(await installer.installed(), isNull);

      final result = await installer.importFromBytes(buildEnginePack());
      expect(result.ok, isTrue);
      expect(result.installed!.engineVersion, '0.14.0');
      expect(await File(result.installed!.libraryPath).readAsBytes(),
          [1, 2, 3, 4]);

      final found = await installer.installed();
      expect(found, isNotNull);
      expect(found!.libraryPath, result.installed!.libraryPath);
      expect(found.apiVersion, 1);

      expect(await installer.uninstall(), isTrue);
      expect(await installer.installed(), isNull);
      expect(await installer.uninstall(), isFalse);
    });

    test('cài bản mới hơn: installed() chọn bản mới; gỡ rơi về bản cũ',
        () async {
      expect(
          (await installer.importFromBytes(buildEnginePack())).ok, isTrue);
      expect(
        (await installer.importFromBytes(
                buildEnginePack(
                    manifest: engineManifest(engineVersion: '0.15.0'))))
            .ok,
        isTrue,
      );
      expect((await installer.installed())!.engineVersion, '0.15.0');

      expect(await installer.uninstall(), isTrue);
      expect((await installer.installed())!.engineVersion, '0.14.0');
    });

    test('gói sai ABI không cài được và không ghi gì lên đĩa', () async {
      final result = await installer.importFromBytes(
          buildEnginePack(manifest: engineManifest(abi: 'x86_64')));
      expect(result.ok, isFalse);
      expect(result.failure, EnginePackImportFailure.abiMismatch);
      expect(await installer.installed(), isNull);
    });
  });
}
