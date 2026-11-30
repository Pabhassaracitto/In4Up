// lib/features/mascot/lipsync/services/mascot_model_gate.dart
//
// LS-P1-2 — `MascotModelGate`: Cổng preflight & tải on-demand model 3D
// `sara_bodhi_v1.glb` theo mẫu `OfflineModelGate` + `VieneuG2pDictionaryService`
// (PLAN-062 D5/D6, ADR-0066):
//   * **0 byte lúc bootstrap**: tuyệt đối KHÔNG mở kết nối mạng khi khởi tạo,
//     `load()`, hay `inspectLocalModel()`. Chỉ tải khi người dùng chủ động gọi
//     `downloadModel(...)` (kiểm được bằng spy `HttpOverrides` trong CI).
//   * Chính sách mạng:
//       - Wi-Fi / Ethernet / VPN → cho phép tải ngay khi user bấm tải.
//       - 4G / Dữ liệu di động (`cellular`) → trả `requiresCellularConsent`
//         trừ khi `allowCellular == true`.
//       - Offline → giữ nguyên `R0-Vector` (`offlineFallbackR0`).
//   * Cổng nền tảng & bộ nhớ (Rủi ro #2 PLAN-062):
//       - Khóa R1 trên Linux / Web (không có embedded WebView) và máy có
//         RAM vật lý < 3 GB hoặc đang chịu `memoryPressure` (`didHaveMemoryPressure`)
//         → tự lùi nóng về `R0-Vector`.
//   * Kiểm vẹn toàn file `.glb` nhị phân (magic `glTF` `0x46546C67` LE, version 2,
//     tổng độ dài header == kích thước file, kích thước hợp lý, SHA-256 tùy chọn)
//     + ghi tạm `.part` rồi `rename` nguyên tử. File lỗi/cắt cụt → lùi về R0.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Tên file model 3D nội bộ/CC0 của Sara (PLAN-062 D5).
const String kSaraBodhiGlbFileName = 'sara_bodhi_v1.glb';

/// Magic header chuẩn glTF 2.0 binary (`'glTF'` = 0x46546C67 little-endian).
const int kGlbMagicLittleEndian = 0x46546C67;

/// Ngưỡng RAM tối thiểu cho R1-3D (3 GB — tránh tranh chấp với Sherpa Piper 378 MB+).
const int kMinR1PhysicalRamBytes = 3 * 1024 * 1024 * 1024;

/// Kích thước tối thiểu của một file `.glb` hợp lệ (header 12B + JSON chunk ≥ 20B).
const int kMinValidGlbBytes = 64;

enum Mascot3dNetworkKind {
  wifiOrWired,
  cellular,
  offline,
}

enum MascotModelIssue {
  none,
  unsupportedPlatform,
  lowRam,
  memoryPressure,
  notInstalled,
  corruptOrInvalidGlb,
  requiresCellularConsent,
  offlineFallbackR0,
  networkDownloadFailed,
  checksumMismatch,
}

class MascotModelVerdict {
  final MascotModelIssue issue;
  final String? localPath;
  final int bytes;
  final String detail;

  const MascotModelVerdict(
    this.issue, {
    this.localPath,
    this.bytes = 0,
    this.detail = '',
  });

  bool get canUseR1 => issue == MascotModelIssue.none && localPath != null;
}

/// Kiểm tra thuần Dart xem mảng bytes có đúng cấu trúc nhị phân glTF 2.0 `.glb` không.
bool isValidGlbBytes(Uint8List bytes) {
  if (bytes.length < kMinValidGlbBytes) return false;
  final bd = ByteData.sublistView(bytes);
  final magic = bd.getUint32(0, Endian.little);
  final version = bd.getUint32(4, Endian.little);
  final totalLength = bd.getUint32(8, Endian.little);
  if (magic != kGlbMagicLittleEndian) return false;
  if (version != 2) return false;
  if (totalLength != bytes.length) return false;
  // Chunk 0 phải là JSON (`0x4E4F534A` = 'JSON').
  if (bytes.length < 20) return false;
  final chunk0Len = bd.getUint32(12, Endian.little);
  final chunk0Type = bd.getUint32(16, Endian.little);
  if (chunk0Type != 0x4E4F534A) return false;
  if (20 + chunk0Len > bytes.length) return false;
  return true;
}

/// Đọc dung lượng RAM vật lý khả dụng trên Linux/Android qua `/proc/meminfo`
/// (trả `null` trên nền tảng không có `/proc/meminfo` — mặc định cho qua nếu
/// không đo được từ thuần Dart).
int? readProcMemTotalBytes() {
  try {
    if (kIsWeb) return null;
    final meminfo = File('/proc/meminfo');
    if (!meminfo.existsSync()) return null;
    final lines = meminfo.readAsLinesSync();
    for (final line in lines) {
      if (line.startsWith('MemTotal:')) {
        final match = RegExp(r'(\d+)').firstMatch(line);
        if (match != null) {
          final kb = int.tryParse(match.group(1)!);
          if (kb != null && kb > 0) return kb * 1024;
        }
      }
    }
  } catch (_) {}
  return null;
}

/// Preflight thuần Dart quyết định có được bật `R1-3D` hay phải giữ `R0-Vector`.
MascotModelVerdict assessMascot3dEligibility({
  required bool platformSupportsWebView,
  required int? totalRamBytes,
  required bool underMemoryPressure,
  required bool fileExists,
  required bool glbValid,
  String? localPath,
  int fileBytes = 0,
}) {
  if (!platformSupportsWebView) {
    return const MascotModelVerdict(MascotModelIssue.unsupportedPlatform);
  }
  if (underMemoryPressure) {
    return const MascotModelVerdict(MascotModelIssue.memoryPressure);
  }
  if (totalRamBytes != null && totalRamBytes < kMinR1PhysicalRamBytes) {
    return MascotModelVerdict(
      MascotModelIssue.lowRam,
      detail: '${totalRamBytes ~/ (1024 * 1024)} MB < 3072 MB',
    );
  }
  if (!fileExists) {
    return const MascotModelVerdict(MascotModelIssue.notInstalled);
  }
  if (!glbValid) {
    return const MascotModelVerdict(MascotModelIssue.corruptOrInvalidGlb);
  }
  return MascotModelVerdict(
    MascotModelIssue.none,
    localPath: localPath,
    bytes: fileBytes,
  );
}

/// Dịch vụ quản lý vòng đời model 3D Sara (`0 byte at bootstrap`).
class MascotModelGate extends ChangeNotifier {
  MascotModelGate({
    Future<Directory> Function()? resolveModelDir,
    Future<Mascot3dNetworkKind> Function()? detectNetwork,
    HttpClient Function()? httpClientFactory,
    bool? platformSupportsWebViewOverride,
    int? Function()? readRamBytes,
  })  : _resolveModelDir = resolveModelDir,
        _detectNetwork = detectNetwork,
        _httpClientFactory = httpClientFactory ?? HttpClient.new,
        _platformOverride = platformSupportsWebViewOverride,
        _readRamBytes = readRamBytes ?? readProcMemTotalBytes;

  static final MascotModelGate instance = MascotModelGate();

  final Future<Directory> Function()? _resolveModelDir;
  final Future<Mascot3dNetworkKind> Function()? _detectNetwork;
  final HttpClient Function() _httpClientFactory;
  final bool? _platformOverride;
  final int? Function() _readRamBytes;

  bool _underMemoryPressure = false;
  bool _isDownloading = false;
  MascotModelVerdict _lastVerdict =
      const MascotModelVerdict(MascotModelIssue.notInstalled);

  bool get underMemoryPressure => _underMemoryPressure;
  bool get isDownloading => _isDownloading;
  MascotModelVerdict get lastVerdict => _lastVerdict;

  /// Android / iOS / Windows có embedded WebView; Linux / Web khóa ở R0 (S0 audit).
  bool get platformSupportsR1 {
    if (_platformOverride != null) return _platformOverride!;
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS || Platform.isWindows;
  }

  /// Báo áp lực bộ nhớ từ `WidgetsBindingObserver.didHaveMemoryPressure` →
  /// hạ nóng ngay từ R1-3D về R0-Vector.
  void onMemoryPressure() {
    if (_underMemoryPressure) return;
    _underMemoryPressure = true;
    _lastVerdict = const MascotModelVerdict(MascotModelIssue.memoryPressure);
    notifyListeners();
  }

  void clearMemoryPressure() {
    if (!_underMemoryPressure) return;
    _underMemoryPressure = false;
    notifyListeners();
  }

  Future<Directory> _modelDir() async {
    if (_resolveModelDir != null) return _resolveModelDir!();
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'mascot_models'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Mascot3dNetworkKind> _currentNetwork() async {
    if (_detectNetwork != null) return _detectNetwork!();
    try {
      final results = await Connectivity().checkConnectivity();
      if (results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet) ||
          results.contains(ConnectivityResult.vpn)) {
        return Mascot3dNetworkKind.wifiOrWired;
      }
      if (results.contains(ConnectivityResult.mobile)) {
        return Mascot3dNetworkKind.cellular;
      }
      return Mascot3dNetworkKind.offline;
    } catch (_) {
      return Mascot3dNetworkKind.offline;
    }
  }

  /// Kiểm tra model trên đĩa cục bộ — TUYỆT ĐỐI KHÔNG GỌI MẠNG (0 byte bootstrap).
  Future<MascotModelVerdict> inspectLocalModel() async {
    final ram = _readRamBytes();
    if (!platformSupportsR1 ||
        _underMemoryPressure ||
        (ram != null && ram < kMinR1PhysicalRamBytes)) {
      _lastVerdict = assessMascot3dEligibility(
        platformSupportsWebView: platformSupportsR1,
        totalRamBytes: ram,
        underMemoryPressure: _underMemoryPressure,
        fileExists: false,
        glbValid: false,
      );
      notifyListeners();
      return _lastVerdict;
    }

    try {
      final dir = await _modelDir();
      final file = File(p.join(dir.path, kSaraBodhiGlbFileName));
      if (!await file.exists()) {
        _lastVerdict = const MascotModelVerdict(MascotModelIssue.notInstalled);
        notifyListeners();
        return _lastVerdict;
      }
      final bytes = await file.readAsBytes();
      final valid = isValidGlbBytes(bytes);
      _lastVerdict = assessMascot3dEligibility(
        platformSupportsWebView: true,
        totalRamBytes: ram,
        underMemoryPressure: _underMemoryPressure,
        fileExists: true,
        glbValid: valid,
        localPath: valid ? file.path : null,
        fileBytes: bytes.length,
      );
      notifyListeners();
      return _lastVerdict;
    } catch (e) {
      _lastVerdict = MascotModelVerdict(
        MascotModelIssue.corruptOrInvalidGlb,
        detail: '$e',
      );
      notifyListeners();
      return _lastVerdict;
    }
  }

  /// Tải model `.glb` on-demand KHI VÀ CHỈ KHI người dùng chủ động yêu cầu.
  ///   * Nếu mạng di động (`cellular`) và `allowCellular == false` → trả
  ///     `requiresCellularConsent` ngay TRƯỚC KHI mở socket HTTP.
  ///   * Nếu offline → trả `offlineFallbackR0` ngay TRƯỚC KHI mở socket HTTP.
  ///   * Kiểm SHA-256 (nếu truyền `expectedSha256`) + cấu trúc nhị phân `glTF`
  ///     trước khi `rename` nguyên tử từ `.part`.
  Future<MascotModelVerdict> downloadOnDemand({
    required Uri url,
    String? expectedSha256,
    bool allowCellular = false,
  }) async {
    final precheck = assessMascot3dEligibility(
      platformSupportsWebView: platformSupportsR1,
      totalRamBytes: _readRamBytes(),
      underMemoryPressure: _underMemoryPressure,
      fileExists: true,
      glbValid: true,
    );
    if (precheck.issue != MascotModelIssue.none) {
      _lastVerdict = precheck;
      notifyListeners();
      return precheck;
    }

    final net = await _currentNetwork();
    if (net == Mascot3dNetworkKind.offline) {
      _lastVerdict = const MascotModelVerdict(MascotModelIssue.offlineFallbackR0);
      notifyListeners();
      return _lastVerdict;
    }
    if (net == Mascot3dNetworkKind.cellular && !allowCellular) {
      _lastVerdict =
          const MascotModelVerdict(MascotModelIssue.requiresCellularConsent);
      notifyListeners();
      return _lastVerdict;
    }

    _isDownloading = true;
    notifyListeners();

    HttpClient? client;
    File? partFile;
    try {
      final dir = await _modelDir();
      final targetPath = p.join(dir.path, kSaraBodhiGlbFileName);
      partFile = File('$targetPath.part');
      if (await partFile.exists()) {
        await partFile.delete();
      }

      client = _httpClientFactory();
      final req = await client.getUrl(url);
      final resp = await req.close();
      if (resp.statusCode != 200) {
        _lastVerdict = MascotModelVerdict(
          MascotModelIssue.networkDownloadFailed,
          detail: 'HTTP ${resp.statusCode}',
        );
        return _lastVerdict;
      }

      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp) {
        builder.add(chunk);
      }
      final raw = builder.takeBytes();

      if (expectedSha256 != null && expectedSha256.trim().isNotEmpty) {
        final actual = sha256.convert(raw).toString().toLowerCase();
        if (actual != expectedSha256.trim().toLowerCase()) {
          _lastVerdict = MascotModelVerdict(
            MascotModelIssue.checksumMismatch,
            detail: actual,
          );
          return _lastVerdict;
        }
      }

      if (!isValidGlbBytes(raw)) {
        _lastVerdict =
            const MascotModelVerdict(MascotModelIssue.corruptOrInvalidGlb);
        return _lastVerdict;
      }

      await partFile.writeAsBytes(raw, flush: true);
      final finalFile = await partFile.rename(targetPath);
      _lastVerdict = MascotModelVerdict(
        MascotModelIssue.none,
        localPath: finalFile.path,
        bytes: raw.length,
      );
      return _lastVerdict;
    } catch (e) {
      try {
        if (partFile != null && await partFile.exists()) {
          await partFile.delete();
        }
      } catch (_) {}
      _lastVerdict = MascotModelVerdict(
        MascotModelIssue.networkDownloadFailed,
        detail: '$e',
      );
      return _lastVerdict;
    } finally {
      client?.close(force: true);
      _isDownloading = false;
      notifyListeners();
    }
  }
}
