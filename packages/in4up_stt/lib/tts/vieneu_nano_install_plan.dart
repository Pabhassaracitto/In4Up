// VieNeu Nano — lập kế hoạch cài model on-demand (THU-46 WP1, lát installer).
// Thuần Dart, không mạng, không đụng hệ thống tệp: chỉ quyết định và kiểm
// checksum. Tải thật, ghi tệp và UI nằm ở lớp sau.
//
// Nguyên tắc: không tải khi chưa có consent; không tải khi thiếu dung lượng;
// không cài tệp chưa ghim checksum; mọi tệp phải khớp trước khi được dùng.
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Một tệp trong gói Nano.
class NanoModelFile {
  const NanoModelFile({
    required this.name,
    required this.bytes,
    this.sha256Hex,
    this.gitBlobSha1Hex,
  });

  /// Tên tệp, ví dụ `text_encoder.onnx`.
  final String name;

  /// Dung lượng khai báo của tệp (bytes).
  final int bytes;

  /// SHA-256 đã ghim (64 ký tự hex thường). Null nếu chỉ có Git blob ID.
  final String? sha256Hex;

  /// Git blob ID đã ghim (40 ký tự hex thường). Dùng cho `config.json`.
  final String? gitBlobSha1Hex;
}

/// Lý do từ chối cài đặt.
enum NanoInstallRefusal {
  /// Người dùng chưa đồng ý tải.
  noConsent,

  /// Dung lượng trống không đủ (kèm số liệu trong [NanoInstallDecision]).
  insufficientDisk,

  /// Có tệp chưa ghim bất kỳ checksum nào.
  unpinnedFile,

  /// Manifest rỗng hoặc tên trùng.
  invalidManifest,
}

class NanoInstallDecision {
  const NanoInstallDecision._(
    this.allowed,
    this.refusal,
    this.totalBytes,
    this.requiredBytes,
    this.freeDiskBytes,
    this.offendingFile,
  );

  factory NanoInstallDecision.allow({
    required int totalBytes,
    required int requiredBytes,
    required int freeDiskBytes,
  }) =>
      NanoInstallDecision._(true, null, totalBytes, requiredBytes, freeDiskBytes, null);

  factory NanoInstallDecision.refuse(
    NanoInstallRefusal refusal, {
    int totalBytes = 0,
    int requiredBytes = 0,
    int freeDiskBytes = 0,
    String? offendingFile,
  }) =>
      NanoInstallDecision._(
        false,
        refusal,
        totalBytes,
        requiredBytes,
        freeDiskBytes,
        offendingFile,
      );

  final bool allowed;
  final NanoInstallRefusal? refusal;

  /// Tổng dung lượng các tệp trong manifest (để hiển thị cho người dùng).
  final int totalBytes;

  /// Dung lượng cần trống = tổng + biên an toàn.
  final int requiredBytes;

  final int freeDiskBytes;

  /// Tệp gây lỗi (nếu có).
  final String? offendingFile;
}

/// Biên an toàn dung lượng trống, để không lấp đầy đĩa khi ghi tệp tạm.
const int kNanoInstallSafetyMarginBytes = 64 * 1024 * 1024;

/// Quyết định có được cài hay không. Thứ tự kiểm: consent → manifest →
/// checksum đã ghim → dung lượng.
NanoInstallDecision planNanoInstall({
  required List<NanoModelFile> files,
  required bool consentGiven,
  required int freeDiskBytes,
  int safetyMarginBytes = kNanoInstallSafetyMarginBytes,
}) {
  if (!consentGiven) {
    return NanoInstallDecision.refuse(NanoInstallRefusal.noConsent);
  }
  if (files.isEmpty) {
    return NanoInstallDecision.refuse(NanoInstallRefusal.invalidManifest);
  }
  final names = <String>{};
  var total = 0;
  for (final f in files) {
    if (f.name.isEmpty || !names.add(f.name) || f.bytes <= 0) {
      return NanoInstallDecision.refuse(
        NanoInstallRefusal.invalidManifest,
        offendingFile: f.name,
      );
    }
    final hasSha = f.sha256Hex != null && isSha256Hex(f.sha256Hex!);
    final hasBlob = f.gitBlobSha1Hex != null && isGitBlobSha1Hex(f.gitBlobSha1Hex!);
    if (!hasSha && !hasBlob) {
      return NanoInstallDecision.refuse(
        NanoInstallRefusal.unpinnedFile,
        offendingFile: f.name,
      );
    }
    total += f.bytes;
  }
  final required = total + safetyMarginBytes;
  if (freeDiskBytes < required) {
    return NanoInstallDecision.refuse(
      NanoInstallRefusal.insufficientDisk,
      totalBytes: total,
      requiredBytes: required,
      freeDiskBytes: freeDiskBytes,
    );
  }
  return NanoInstallDecision.allow(
    totalBytes: total,
    requiredBytes: required,
    freeDiskBytes: freeDiskBytes,
  );
}

bool isSha256Hex(String s) => RegExp(r'^[0-9a-f]{64}$').hasMatch(s);

bool isGitBlobSha1Hex(String s) => RegExp(r'^[0-9a-f]{40}$').hasMatch(s);

/// Kiểm SHA-256 của bytes so với giá trị ghim. Không so sánh chuỗi không
/// chuẩn hoá: giá trị ghim phải là hex thường.
bool verifyNanoSha256(Uint8List bytes, String pinnedHex) {
  if (!isSha256Hex(pinnedHex)) return false;
  return sha256.convert(bytes).toString() == pinnedHex;
}

/// Git blob ID = SHA-1 của `blob <len>\0` + bytes.
bool verifyNanoGitBlobSha1(Uint8List bytes, String pinnedHex) {
  if (!isGitBlobSha1Hex(pinnedHex)) return false;
  final header = Uint8List.fromList('blob ${bytes.length}\u0000'.codeUnits);
  final builder = BytesBuilder(copy: false)
    ..add(header)
    ..add(bytes);
  return sha1.convert(builder.takeBytes()).toString() == pinnedHex;
}

/// Kiểm một tệp theo checksum đã ghim (ưu tiên SHA-256).
bool verifyNanoFile(NanoModelFile file, Uint8List bytes) {
  if (bytes.length != file.bytes) return false;
  if (file.sha256Hex != null) return verifyNanoSha256(bytes, file.sha256Hex!);
  if (file.gitBlobSha1Hex != null) {
    return verifyNanoGitBlobSha1(bytes, file.gitBlobSha1Hex!);
  }
  return false;
}

/// Tiến độ tải, kẹp vào [0, 1]. Tổng không xác định (<=0) trả 0.
double nanoDownloadFraction(int doneBytes, int totalBytes) {
  if (totalBytes <= 0) return 0;
  final f = doneBytes / totalBytes;
  if (f.isNaN) return 0;
  return f < 0 ? 0 : (f > 1 ? 1 : f);
}

/// Token hủy một lần, dùng chung giữa UI và bộ tải.
class NanoCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}
