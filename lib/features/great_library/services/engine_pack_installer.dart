// lib/features/great_library/services/engine_pack_installer.dart
//
// PLAN-065 §13 Tier 2 — cài gói Document Engine (`.i4upack` native-engine)
// từ file cục bộ người dùng chọn, song song với đường tải từ mạng cùng đích
// đến. File này là phần THUẦN (không dart:io): kiểm chứng bytes bằng
// PackFile.verify (zip-slip + sha256 đi kèm sẵn), quy ước thư mục cài
// `extension_packs/doc_engine/<engineVersion>/<abi>/`, và phép chọn bản đã
// cài tốt nhất. Phần chạm đĩa nằm ở engine_pack_installer_io.dart; web dùng
// stub (không hỗ trợ nạp thư viện native).
//
// Kỷ luật Tier 2: cài đặt atomic (ghi thư mục tạm cùng gốc rồi rename),
// khoá nền tảng/ABI/phiên bản kiểm trước khi nút ghi nào được bấm, và mọi
// đường đọc "đã cài gì" đều không ném — thiếu/sai thì coi như chưa cài.

import 'dart:convert';
import 'dart:typed_data';

import 'package:in4up_docs/in4up_docs.dart' show DocumentEngine;

import '../models/pack_manifest.dart';
import 'pack_file.dart';

/// Thư mục gốc (tương đối trong application support) chứa các gói engine.
const String kEnginePackRootRelative = 'extension_packs/doc_engine';

/// Tên file meta ghi trong thư mục ABI sau khi cài xong.
const String kEnginePackMetaFile = 'engine-pack-meta.json';

/// Vì sao một lần nhập gói thất bại — UI dịch qua [messageKey].
enum EnginePackImportFailure {
  tooLarge('Tệp gói quá lớn'),
  corruptPack('Tệp gói bị hỏng hoặc không đúng định dạng'),
  manifestInvalid('Gói không hợp lệ'),
  notEnginePack('Đây không phải gói Document Engine'),
  platformMismatch('Gói dành cho nền tảng khác với thiết bị này'),
  abiMismatch('Gói không tương thích với thiết bị này'),
  entryMissing('Gói thiếu thư viện engine'),
  unsafeVersion('Thông tin phiên bản engine trong gói không hợp lệ'),
  ioError('Không đọc được tệp gói'),
  unsupportedPlatform('Nền tảng này chưa hỗ trợ Document Engine');

  const EnginePackImportFailure(this.messageKey);

  /// Khóa thông điệp tiếng Việt cho `uiText` ở tầng UI.
  final String messageKey;
}

/// Gói engine đã cài (bản ghi trong đĩa + đường dẫn thư viện tuyệt đối).
class InstalledEnginePack {
  const InstalledEnginePack({
    required this.engineVersion,
    required this.platform,
    required this.abi,
    required this.apiVersion,
    required this.libraryFileName,
    required this.libraryPath,
    this.fileSha256 = '',
    this.installedAtIso = '',
  });

  final String engineVersion;
  final String platform;
  final String abi;
  final int apiVersion;
  final String libraryFileName;

  /// Đường dẫn tuyệt đối tới file thư viện (để DocumentEngine.load nạp).
  final String libraryPath;

  /// sha256 của toàn bộ file .i4upack đã cài (chẩn đoán/xác minh lại).
  final String fileSha256;
  final String installedAtIso;

  Map<String, dynamic> toMetaJson() => <String, dynamic>{
        'engineVersion': engineVersion,
        'platform': platform,
        'abi': abi,
        'apiVersion': apiVersion,
        'libraryFileName': libraryFileName,
        'fileSha256': fileSha256,
        'installedAt': installedAtIso,
      };

  /// Đọc meta; [libraryPath] do phía io tính từ vị trí thư mục thật.
  factory InstalledEnginePack.fromMetaJson(
    Map<String, dynamic> json, {
    required String libraryPath,
  }) =>
      InstalledEnginePack(
        engineVersion: (json['engineVersion'] as String?) ?? '',
        platform: (json['platform'] as String?) ?? '',
        abi: (json['abi'] as String?) ?? '',
        apiVersion: (json['apiVersion'] as num?)?.toInt() ?? 0,
        libraryFileName: (json['libraryFileName'] as String?) ?? '',
        libraryPath: libraryPath,
        fileSha256: (json['fileSha256'] as String?) ?? '',
        installedAtIso: (json['installedAt'] as String?) ?? '',
      );
}

/// Kết quả cú pháp kiểm chứng bytes của một gói engine.
class EnginePackVerifyResult {
  const EnginePackVerifyResult._({
    this.manifest,
    this.libraryBytes,
    this.failure,
    this.verifyErrors = const <String>[],
  });

  factory EnginePackVerifyResult.ok(
          PackManifest manifest, Uint8List libraryBytes) =>
      EnginePackVerifyResult._(manifest: manifest, libraryBytes: libraryBytes);

  factory EnginePackVerifyResult.failed(
    EnginePackImportFailure failure, [
    List<String> verifyErrors = const <String>[],
  ]) =>
      EnginePackVerifyResult._(failure: failure, verifyErrors: verifyErrors);

  final PackManifest? manifest;
  final Uint8List? libraryBytes;
  final EnginePackImportFailure? failure;

  /// Mã lỗi gốc của PackFile.verify (chẩn đoán), rỗng khi đạt tới tầng kiểm
  /// riêng (platform/abi/entry).
  final List<String> verifyErrors;

  bool get ok => failure == null;
}

/// Kết quả một lần cài đặt (nhập file cục bộ hoặc — Phase sau — tải mạng).
class EnginePackImportResult {
  const EnginePackImportResult._({
    required this.ok,
    this.installed,
    this.failure,
    this.verifyErrors = const <String>[],
  });

  factory EnginePackImportResult.success(InstalledEnginePack installed) =>
      EnginePackImportResult._(ok: true, installed: installed);

  factory EnginePackImportResult.failed(
    EnginePackImportFailure failure, [
    List<String> verifyErrors = const <String>[],
  ]) =>
      EnginePackImportResult._(
          ok: false, failure: failure, verifyErrors: verifyErrors);

  final bool ok;
  final InstalledEnginePack? installed;
  final EnginePackImportFailure? failure;
  final List<String> verifyErrors;
}

/// Hợp đồng cài đặt gói engine — io thật ở `engine_pack_installer_io.dart`,
/// stub web ở `engine_pack_installer_stub.dart`.
abstract class EnginePackInstallerApi {
  /// Nhập từ bytes đã đọc sẵn trong RAM (đường web/picker trả bytes).
  Future<EnginePackImportResult> importFromBytes(Uint8List bytes);

  /// Nhập từ đường dẫn file cục bộ (đường chính trên native — tránh giữ
  /// ~37MB trong RAM qua picker).
  Future<EnginePackImportResult> importFromPath(String path);

  /// Gói tốt nhất đã cài tương thích [os/abi hiện tại], hoặc null nếu chưa
  /// có gì dùng được. Không bao giờ ném.
  Future<InstalledEnginePack?> installed();

  /// Gỡ bản tốt nhất đang cài. Trả false khi không có gì để gỡ/lỗi đĩa.
  Future<bool> uninstall();
}

/// EngineVersion của gói sẽ thành tên thư mục — phải là một đoạn đường dẫn
/// an toàn (chống `..`, dấu gạch chéo) dù gói đến từ file người dùng chọn.
bool isSafeEngineVersionSegment(String value) {
  if (value.isEmpty || value.length > 64 || value.contains('..')) {
    return false;
  }
  return RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').hasMatch(value);
}

/// So sánh phiên bản chấm-numeric ('0.14.0' < '0.15.0'); đoạn không phải số
/// so sánh theo từ điển. Trả >0 khi [a] mới hơn [b].
int compareEngineVersions(String a, String b) {
  final pa = a.split('.');
  final pb = b.split('.');
  final length = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < length; i++) {
    final sa = i < pa.length ? pa[i] : '0';
    final sb = i < pb.length ? pb[i] : '0';
    final na = int.tryParse(sa);
    final nb = int.tryParse(sb);
    final cmp = (na != null && nb != null) ? na.compareTo(nb) : sa.compareTo(sb);
    if (cmp != 0) return cmp;
  }
  return 0;
}

/// ABI thư viện mà thiết bị hiện tại cần, suy từ OS + chuỗi phiên bản VM
/// ([versionString] như `Platform.version`). Android của app chỉ đóng gói
/// arm64-v8a (abiFilters) nên cố định; các nền tảng desktop suy từ VM.
String abiForPlatform({
  required String os,
  required String versionString,
}) {
  switch (os) {
    case 'android':
      return 'arm64-v8a';
    case 'windows':
      return 'x86_64';
    case 'linux':
      return (versionString.contains('arm64') ||
              versionString.contains('aarch64'))
          ? 'aarch64'
          : 'x86_64';
    case 'macos':
      return versionString.contains('arm64') ? 'arm64' : 'x86_64';
    case 'ios':
      return 'arm64';
    default:
      return 'x86_64';
  }
}

/// Chọn gói đã cài dùng được nhất cho [os]/[abi]: khớp cả hai, rồi cao nhất
/// theo engineVersion. (Thuần — io impl quét đĩa rồi gọi hàm này.)
InstalledEnginePack? pickBestEnginePack(
  List<InstalledEnginePack> candidates, {
  required String os,
  required String abi,
}) {
  InstalledEnginePack? best;
  for (final candidate in candidates) {
    if (candidate.platform != os || candidate.abi != abi) continue;
    if (candidate.libraryPath.isEmpty) continue;
    final current = best;
    if (current == null ||
        compareEngineVersions(candidate.engineVersion, current.engineVersion) >
            0) {
      best = candidate;
    }
  }
  return best;
}

/// Kiểm chứng toàn bộ một gói engine từ bytes — dùng chung cho cả nhập cục
/// bộ lẫn (sau này) đường tải từ mạng: verify zip+payload của PackFile,
/// đúng loại native-engine, an toàn tên thư mục, khớp platform/ABI, có thư
/// viện đúng tên theo OS trong data/.
EnginePackVerifyResult verifyEnginePackBytes(
  Uint8List bytes, {
  required String os,
  required String abi,
}) {
  if (bytes.length > kPackHardCeilingBytes) {
    return EnginePackVerifyResult.failed(EnginePackImportFailure.tooLarge);
  }
  final errors = PackFile.verify(bytes);
  if (errors.isNotEmpty) {
    final manifestProblem = errors.any((e) =>
        e.startsWith('manifest-invalid') || e == 'payload-sha256-missing');
    return EnginePackVerifyResult.failed(
      manifestProblem
          ? EnginePackImportFailure.manifestInvalid
          : EnginePackImportFailure.corruptPack,
      errors,
    );
  }
  final manifest = PackFile.readManifest(bytes);
  if (manifest.type != PackType.nativeEngine) {
    return EnginePackVerifyResult.failed(
        EnginePackImportFailure.notEnginePack);
  }
  if (!isSafeEngineVersionSegment(manifest.engineVersion ?? '')) {
    return EnginePackVerifyResult.failed(EnginePackImportFailure.unsafeVersion);
  }
  if (manifest.platform != os) {
    return EnginePackVerifyResult.failed(
        EnginePackImportFailure.platformMismatch);
  }
  if (manifest.abi != abi) {
    return EnginePackVerifyResult.failed(EnginePackImportFailure.abiMismatch);
  }
  final PackContents contents;
  try {
    contents = PackFile.extract(bytes);
  } on Object {
    return EnginePackVerifyResult.failed(EnginePackImportFailure.corruptPack);
  }
  final libraryBytes =
      contents.dataFiles[DocumentEngine.libraryFileNameFor(os)];
  if (libraryBytes == null) {
    return EnginePackVerifyResult.failed(EnginePackImportFailure.entryMissing);
  }
  return EnginePackVerifyResult.ok(manifest, libraryBytes);
}

/// Encode meta của gói đã cài (io impl ghi ra đĩa).
String encodeEnginePackMeta(InstalledEnginePack pack) =>
    jsonEncode(pack.toMetaJson());
