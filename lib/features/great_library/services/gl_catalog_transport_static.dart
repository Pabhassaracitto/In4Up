// lib/features/great_library/services/gl_catalog_transport_static.dart
//
// GLIB-008b — catalog tĩnh (read-only): tải `catalog_seed.json` (release
// asset GitHub, CI build kèm pack). Dùng khi Firestore rules chưa deploy /
// project không Blaze — app P0 đọc được seed catalog mà không cần Console.
//
// Mỗi entry trong JSON là doc gl_packs trải phẳng (khớp
// GlPackEntry.fromCatalogDoc).

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'gl_catalog_service.dart';
import 'pack_storage_http.dart';

class StaticGlCatalogTransport implements GlCatalogTransport {
  StaticGlCatalogTransport({
    http.Client? client,
    String? url,
    List<String>? urls,
    this.requestTimeout = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        urls = urls ??
            <String>[
              if (url != null) url,
              ...kDefaultSeedCatalogUrls,
            ];

  /// GLIB-SEED-MIRROR-001 — nhiều nguồn cho catalog tĩnh, thử theo thứ tự:
  /// 1. GitHub Release asset (kênh chính, CI upload);
  /// 2. raw.githubusercontent branch `gl-seed` (CI cũng push catalog lên
  ///    đây — qua được khi release-asset CDN bị nghẽn/chặn);
  /// 3. jsDelivr CDN của cùng branch (mirror toàn cầu, thường còn thông khi
  ///    đường GitHub chính áp băng thông).
  static const List<String> kDefaultSeedCatalogUrls = <String>[
    '${HttpPackStorage.kDefaultSeedBaseUrl}/catalog_seed.json',
    'https://raw.githubusercontent.com/Pabhassaracitto/In4Up/gl-seed/catalog_seed.json',
    'https://cdn.jsdelivr.net/gh/Pabhassaracitto/In4Up@gl-seed/catalog_seed.json',
  ];

  final http.Client _client;
  final bool _ownsClient;

  /// Các URL thử lần lượt — nguồn đầu tiên trả 200 thắng.
  final List<String> urls;
  final Duration requestTimeout;

  @override
  Future<List<Map<String, dynamic>>> fetchPublishedPackDocs() async {
    Object? lastError;
    for (final candidate in urls) {
      try {
        return await _fetchOne(candidate);
      } on GlCatalogException catch (e) {
        lastError = e;
      }
    }
    throw lastError ??
        const GlCatalogException('catalog tĩnh: không có URL nào');
  }

  Future<List<Map<String, dynamic>>> _fetchOne(String url) async {
    final http.Response response;
    try {
      response =
          await _client.get(Uri.parse(url)).timeout(requestTimeout);
    } on TimeoutException {
      throw const GlCatalogException('timeout khi tải catalog tĩnh');
    } on http.ClientException catch (e) {
      throw GlCatalogException('lỗi mạng khi tải catalog tĩnh', cause: e);
    }
    if (response.statusCode != 200) {
      throw GlCatalogException('catalog tĩnh http ${response.statusCode}');
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const GlCatalogException('catalog tĩnh sai định dạng');
      }
      return decoded
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList(growable: false);
    } on FormatException {
      throw const GlCatalogException('catalog tĩnh sai định dạng');
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}

/// Gộp nhiều nguồn catalog (static seed + Firestore khi rules đã deploy).
/// Nguồn lỗi bị bỏ qua — chỉ ném khi TẤT CẢ cùng lỗi. Trùng id: nguồn sau
/// ghi đè (Firestore thắng static khi cùng pack).
///
/// GLIB-EMPTY-001 (2026-12-02): nếu kết quả gộp RỖNG nhưng có nguồn LỖI thì
/// NÉM lỗi thay vì trả [] — một nguồn "thành công với 0 doc" (Firestore chưa
/// publish gì) không được che lỗi của nguồn sống (static fail vì CDN chặn),
/// kẻo catalog-cache bị ghi rỗng ⇒ app báo "Chưa có pack nào" oan.
class CompositeGlCatalogTransport implements GlCatalogTransport {
  CompositeGlCatalogTransport(this._transports);

  final List<GlCatalogTransport> _transports;

  @override
  Future<List<Map<String, dynamic>>> fetchPublishedPackDocs() async {
    final byId = <String, Map<String, dynamic>>{};
    Object? lastError;
    var ok = 0;
    for (final t in _transports) {
      try {
        for (final doc in await t.fetchPublishedPackDocs()) {
          final id = (doc['id'] as String?) ?? '';
          if (id.isNotEmpty) byId[id] = doc;
        }
        ok++;
      } on Object catch (e) {
        lastError = e;
      }
    }
    if (ok == 0) {
      throw lastError ??
          const GlCatalogException('mọi nguồn catalog đều lỗi');
    }
    if (byId.isEmpty && lastError != null) {
      // Ít nhất 1 nguồn lỗi + nguồn sống không cho doc nào ⇒ coi như lỗi.
      throw GlCatalogException(
          'catalog rỗng và có nguồn lỗi (chi tiết: $lastError)',
          cause: lastError);
    }
    return byId.values.toList(growable: false);
  }
}
