// lib/features/curated/services/curated_transport.dart
//
// CURATED-001 — nguồn dữ liệu "Đề xuất từ quản trị" (ADR-0082).
//
// Firestore collection `i4u_curated/{id}` (rules: docs/curated_feed_firestore.md):
//   • ĐỌC công khai (kể cả chưa đăng nhập) khi `status == 'published'`.
//   • GHI/XOÁ chỉ admin — `glIsAdmin()` dùng chung `gl_config/admins` của Thư
//     Viện Chung (owner chọn 2026-12-04: một danh sách admin cho cả app).
//
// Bảo mật thật nằm ở rules; app chỉ ẩn/hiện nút quản trị.
//
// Đi qua Firestore REST (giống gl_catalog_transport_firestore) ⇒ chạy trên mọi
// nền tảng kể cả Linux, không thêm plugin.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../services/auth_service.dart';
import '../../../services/firestore_rest_client.dart';
import '../models/curated_item.dart';

class CuratedTransportException implements Exception {
  const CuratedTransportException(this.code, [this.detail]);

  /// `not-signed-in` · `permission-denied` · `timeout` · `network` · `http-<n>`.
  final String code;
  final Object? detail;

  bool get isPermission => code == 'permission-denied';

  @override
  String toString() =>
      'CuratedTransportException($code${detail != null ? ': $detail' : ''})';
}

/// Cổng dữ liệu (pluggable cho test).
abstract class CuratedTransport {
  /// Mọi mục đang công khai. Lỗi mạng ⇒ ném [CuratedTransportException].
  Future<List<CuratedItem>> fetchPublished();

  /// Admin: tạo mới (id rỗng ⇒ server sinh) hoặc ghi đè. Trả id thật.
  Future<String> upsert(CuratedItem item);

  /// Admin: xoá hẳn. Máy người dùng bỏ mục ở lần cập nhật kế tiếp.
  Future<void> delete(String id);
}

class FirestoreCuratedTransport implements CuratedTransport {
  FirestoreCuratedTransport({
    http.Client? client,
    String? projectIdOverride,
    Future<String?> Function()? idTokenProvider,
    String? Function()? uidProvider,
    this.requestTimeout = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _projectIdOverride = projectIdOverride,
        _idTokenProvider = idTokenProvider,
        _uidProvider = uidProvider;

  static const String collection = 'i4u_curated';

  final http.Client _client;
  final String? _projectIdOverride;
  final Future<String?> Function()? _idTokenProvider;
  final String? Function()? _uidProvider;
  final Duration requestTimeout;

  String get _projectId =>
      _projectIdOverride ?? FirestoreRestClient().projectId;

  String get _documentsPath =>
      '/v1/projects/$_projectId/databases/(default)/documents';

  Future<String?> _safeToken() async {
    try {
      final provider = _idTokenProvider;
      if (provider != null) return await provider();
      return await AuthService().getIdToken();
    } on Object {
      return null;
    }
  }

  String? _uid() {
    try {
      final provider = _uidProvider;
      if (provider != null) return provider();
      return AuthService().userId;
    } on Object {
      return null;
    }
  }

  Future<String> _requireToken() async {
    final token = await _safeToken();
    if (token == null || token.isEmpty) {
      throw const CuratedTransportException('not-signed-in');
    }
    return token;
  }

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(requestTimeout);
    } on TimeoutException {
      throw const CuratedTransportException('timeout');
    } on http.ClientException catch (e) {
      throw CuratedTransportException('network', e.message);
    }
  }

  CuratedTransportException _httpError(http.Response r) =>
      r.statusCode == 403 || r.statusCode == 401
          ? CuratedTransportException('permission-denied', r.body)
          : CuratedTransportException('http-${r.statusCode}', r.body);

  @override
  Future<List<CuratedItem>> fetchPublished() async {
    // where status == 'published' — BẮT BUỘC để rules đọc công khai chấp nhận
    // LIST (Firestore đòi query chỉ chạm doc được phép đọc).
    final body = <String, dynamic>{
      'structuredQuery': <String, dynamic>{
        'from': <Map<String, dynamic>>[
          <String, dynamic>{'collectionId': collection},
        ],
        'where': <String, dynamic>{
          'fieldFilter': <String, dynamic>{
            'field': <String, dynamic>{'fieldPath': 'status'},
            'op': 'EQUAL',
            'value': <String, dynamic>{'stringValue': 'published'},
          },
        },
      },
    };
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await _safeToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final response = await _send(_client.post(
      Uri.https('firestore.googleapis.com', '$_documentsPath:runQuery'),
      headers: headers,
      body: jsonEncode(body),
    ));
    if (response.statusCode != 200) throw _httpError(response);
    return parseRunQueryResponse(response.body);
  }

  @override
  Future<String> upsert(CuratedItem item) async {
    final token = await _requireToken();
    final now = DateTime.now().toUtc();
    final id = item.id.trim().isEmpty ? newCuratedId(item.kind, now) : item.id;
    final fields = <String, dynamic>{
      ...item.toFields(),
      'status': 'published',
      'createdAt': (item.createdAt ?? now).toUtc(),
      'updatedAt': now,
      'updatedBy': _uid() ?? '',
    };
    // PATCH không updateMask = ghi đè cả doc (tạo nếu chưa có).
    final response = await _send(_client.patch(
      Uri.https('firestore.googleapis.com', '$_documentsPath/$collection/$id'),
      headers: <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(<String, dynamic>{
        'fields': FirestoreRestClient().encodeFields(fields),
      }),
    ));
    if (response.statusCode != 200) throw _httpError(response);
    return id;
  }

  @override
  Future<void> delete(String id) async {
    final token = await _requireToken();
    final response = await _send(_client.delete(
      Uri.https('firestore.googleapis.com', '$_documentsPath/$collection/$id'),
      headers: <String, String>{'Authorization': 'Bearer $token'},
    ));
    if (response.statusCode != 200) throw _httpError(response);
  }
}

/// Đọc phản hồi `documents:runQuery` (thuần — test trực tiếp).
List<CuratedItem> parseRunQueryResponse(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on Object catch (e) {
    throw CuratedTransportException('bad-json', e);
  }
  if (decoded is! List) return const <CuratedItem>[];
  final decoder = FirestoreRestClient(); // chỉ mượn decodeFields (thuần)
  final out = <CuratedItem>[];
  for (final row in decoded) {
    if (row is! Map) continue;
    final doc = row['document'];
    if (doc is! Map) continue;
    final name = (doc['name'] ?? '').toString();
    final id = name.split('/').last;
    final fields = decoder.decodeFields(
      doc['fields'] is Map
          ? Map<String, dynamic>.from(doc['fields'] as Map)
          : null,
    );
    final item = CuratedItem.fromFields(id, fields);
    if (item != null) out.add(item);
  }
  return out;
}

/// Id dễ đọc trong Console: `yt_channel-1733312345678`.
String newCuratedId(CuratedKind kind, DateTime now) =>
    '${kind.wire}-${now.millisecondsSinceEpoch}';
