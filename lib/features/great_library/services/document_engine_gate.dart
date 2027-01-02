// lib/features/great_library/services/document_engine_gate.dart
//
// PLAN-065 §13 — cổng Tier 2 cho Document Engine: `isAvailable()` kiểu
// ML Kit (`mlkit_engine.dart` là tiền lệ gating). File này THUẦN về quyết
// định: nền tảng có hỗ trợ không, gói đã cài chưa, nạp được không, API khớp
// không. Mọi đường hụt đều trả null trong im lặng — tính năng vắng mặt phải
// vô hình với người dùng chưa cài gói (như §13 đã chốt).
//
// Không import dart:io: [operatingSystem] được truyền vào từ tầng io hoá
// (`Platform.operatingSystem` ở nơi gọi trên native), để file này và cả
// package in4up_docs vẫn biên dịch được cho web (nơi gate luôn đóng).

import 'package:in4up_docs/in4up_docs.dart';

import 'engine_pack_installer.dart';

class DocumentEngineGate {
  DocumentEngineGate({
    required this.installer,
    required this.operatingSystem,
  });

  final EnginePackInstallerApi installer;

  /// Giá trị kiểu `Platform.operatingSystem` ('android', 'linux', …).
  final String operatingSystem;

  /// Nền tảng nạp được thư viện native tải về. iOS cố ý vắng: sideload không
  /// codesign không dlopen được code tải ngoài app (chốt sau S6 — §13.7).
  static bool isPlatformSupported(String os) =>
      os == 'android' || os == 'linux' || os == 'windows' || os == 'macos';

  bool get isSupported => isPlatformSupported(operatingSystem);

  /// Thử nạp Document Engine đã cài. Trả null khi: nền tảng không hỗ trợ,
  /// chưa cài gói, nạp thất bại (sai ABI/thiếu symbol…), hoặc phiên bản
  /// giao thức C-ABI lệch. Không bao giờ ném.
  Future<DocumentEngine?> tryLoad() async {
    if (!isSupported) return null;
    final installed = await installer.installed();
    if (installed == null) return null;
    try {
      final engine = DocumentEngine.load(installed.libraryPath);
      if (!DocumentEngine.isSupportedApiVersion(engine.apiVersion)) {
        return null;
      }
      return engine;
    } on Object {
      return null;
    }
  }
}
