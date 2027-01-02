// lib/features/great_library/services/doc_engine_tool_runner.dart
//
// PLAN-065 Phase 1 (lát cắt đầu): đường chạy tool headless của Document
// Engine cho tầng app — mở tài liệu bằng engine đã cài (qua cổng Tier 2),
// chạy MỘT tool chỉ-đọc đã whitelist hai lớp, đóng mọi thứ. Chưa đụng
// viewer: reader pdfrx giữ nguyên; các thao tác ghi/phá huỷ (gộp/tách/
// trang/mật khẩu/đốt ghi chú...) sẽ có đường riêng tường minh ở các lát
// cắt sau, KHÔNG đi qua runner này.
//
// Kỷ luật vắng mặt (§13): engine chưa cài hoặc nền tảng không hỗ trợ →
// trả null trong im lặng, đúng như DocumentEngineGate. Lỗi engine thật
// (notWhitelisted, engine...) được ném lên dạng DocEngineException để
// tầng gọi map bằng messageKey — không nuốt thành null.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:in4up_docs/in4up_docs.dart';

import 'document_engine_gate.dart';
import 'engine_pack_wiring.dart';

/// Mặt tối thiểu của một phiên Document Engine cho runner — tách interface
/// để test thuần giả lập được mà không cần thư viện native.
abstract interface class DocToolSession {
  /// Mở [path]; trả id tài liệu. [password] cho file mã hoá.
  int open(String path, {String? password});

  /// Chạy tool CHỈ-ĐỌC đã whitelist; trả JSON thô của engine.
  String executeReadOnly(String name, Map<String, Object?> args);

  void close(int doc);

  void dispose();
}

class _LiveDocToolSession implements DocToolSession {
  _LiveDocToolSession(this._session);

  final DocumentSession _session;

  @override
  int open(String path, {String? password}) =>
      _session.open(path, password: password).id;

  @override
  String executeReadOnly(String name, Map<String, Object?> args) =>
      _session.executeReadOnly(name, args);

  @override
  void close(int doc) => _session.close(doc);

  @override
  void dispose() => _session.dispose();
}

/// Nhà cung cấp phiên: null = engine vắng mặt (chưa cài/không hỗ trợ API).
typedef DocToolSessionOpener = Future<DocToolSession?> Function();

/// Chạy tool chỉ-đọc của Document Engine trên một file, trọn vòng đời
/// session trong một lần gọi. API cố ý mỏng: lớp trên (sheet công cụ)
/// quyết tool nào, args nào; runner chỉ lo cổng Tier 2 + whitelist +
/// dọn dẹp.
class DocEngineToolRunner {
  DocEngineToolRunner({DocToolSessionOpener? opener})
      : _opener = opener ?? _gateOpener;

  final DocToolSessionOpener _opener;

  static Future<DocToolSession?> _gateOpener() async {
    final installer = await createEnginePackInstaller();
    final gate = DocumentEngineGate(
      installer: installer,
      operatingSystem: _operatingSystemName(),
    );
    final engine = await gate.tryLoad();
    if (engine == null) return null;
    return _LiveDocToolSession(engine.createSession());
  }

  /// Tên hệ điều hành kiểu `Platform.operatingSystem` nhưng suy từ
  /// [defaultTargetPlatform] để file này biên dịch được cho web (nơi gate
  /// luôn đóng vì mọi giá trị đều không khớp danh sách hỗ trợ).
  static String _operatingSystemName() => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        TargetPlatform.linux => 'linux',
        TargetPlatform.windows => 'windows',
        TargetPlatform.macOS => 'macos',
        _ => 'unknown',
      };

  /// Mở [path] (kèm [password] khi có), chạy tool chỉ-đọc [tool] với args
  /// do [argsFor] dựng từ id tài liệu, trả JSON của engine đã decode
  /// (Map/List/String...). Trả null khi engine vắng mặt. Mọi lỗi engine
  /// được ném nguyên dạng [DocEngineException] sau khi đã đóng tài liệu
  /// và huỷ phiên.
  Future<Object?> runReadOnlyTool({
    required String path,
    String? password,
    required String tool,
    required Map<String, Object?> Function(int docId) argsFor,
  }) async {
    final session = await _opener();
    if (session == null) return null;
    try {
      final docId = session.open(path, password: password);
      try {
        final raw = session.executeReadOnly(tool, argsFor(docId));
        return jsonDecode(raw);
      } finally {
        session.close(docId);
      }
    } finally {
      session.dispose();
    }
  }

  /// Như [runReadOnlyTool] nhưng mở HAI tài liệu trong cùng một phiên để
  /// chạy tool chỉ-đọc cần cả hai id (hiện tại: `doc_compare` với `doc` là
  /// bản mới và `other` là bản cũ). Cả [path] và [otherPath] phải TUYỆT
  /// ĐỐI. Đóng đủ cả hai tài liệu rồi huỷ phiên ngay cả khi mở/chạy lỗi.
  Future<Object?> runReadOnlyToolWithOther({
    required String path,
    String? password,
    required String otherPath,
    String? otherPassword,
    required String tool,
    required Map<String, Object?> Function(int docId, int otherId) argsFor,
  }) async {
    final session = await _opener();
    if (session == null) return null;
    try {
      final docId = session.open(path, password: password);
      try {
        final otherId = session.open(otherPath, password: otherPassword);
        try {
          final raw = session.executeReadOnly(tool, argsFor(docId, otherId));
          return jsonDecode(raw);
        } finally {
          session.close(otherId);
        }
      } finally {
        session.close(docId);
      }
    } finally {
      session.dispose();
    }
  }
}
