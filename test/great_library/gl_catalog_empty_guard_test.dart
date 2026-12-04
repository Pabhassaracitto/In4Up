// test/great_library/gl_catalog_empty_guard_test.dart
//
// GLIB-EMPTY-001 — catalog rỗng "khả nghi" không được ghi đè cache non-empty,
// composite phải ném khi nguồn sống lỗi + nguồn còn lại trả 0 doc, static
// transport thử lần lượt các mirror URL.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in4up/features/great_library/services/gl_catalog_service.dart';
import 'package:in4up/features/great_library/services/gl_catalog_transport_static.dart';

Map<String, dynamic> docOf(String id) => {
      'id': id,
      'type': 'vocab',
      'title': 'Pack $id',
      'description': 'd',
      'srcLang': 'en',
      'dstLang': 'vi',
      'tags': const <String>[],
      'level': 'A2',
      'author': const {'uid': 'seed', 'displayName': 'Seed'},
      'license': 'cc0',
      'version': 1,
      'sizeBytes': 100,
      'entryCount': 5,
      'stats': const {'downloads': 0, 'rating': 0, 'ratings': 0},
      'status': 'published',
      'storage': {'backend': 'https', 'path': '$id.i4upack'},
      'fileSha256': 'abc',
      'fileBytes': 200,
    };

class _FakeTransport implements GlCatalogTransport {
  _FakeTransport(this.docs, {this.throwOnFetch = false});
  List<Map<String, dynamic>> docs;
  bool throwOnFetch;

  @override
  Future<List<Map<String, dynamic>>> fetchPublishedPackDocs() async {
    if (throwOnFetch) throw const GlCatalogException('mạng chập chờn');
    return docs;
  }
}

class _MemoryCache implements GlCatalogCacheStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String snapshotJson) async => value = snapshotJson;
}

void main() {
  test('cache non-empty không bị ghi đè bởi fetch rỗng (bug "chưa có pack")',
      () async {
    final cache = _MemoryCache();
    final transport = _FakeTransport([docOf('p1'), docOf('p2')]);
    final service = GlCatalogService(
        transport: transport, cache: cache, ttl: Duration.zero);

    var entries = await service.getCatalog(forceRefresh: true);
    expect(entries.length, 2);
    expect(service.lastOutcome, GlCatalogLoadOutcome.fresh);

    // CDN hỏng kiểu "nguồn sống trả rỗng": cache phải giữ 2 pack cũ.
    transport.docs = const [];
    entries = await service.getCatalog(forceRefresh: true);
    expect(entries.length, 2, reason: 'KHÔNG được trả rỗng khi có bản cũ');
    expect(service.lastOutcome, GlCatalogLoadOutcome.staleFallback);
    expect(jsonDecode(cache.value!)['entries'].length, 2,
        reason: 'cache không bị ghi rỗng');
  });

  test('rỗng thật sự (chưa từng có gì) → genuinelyEmpty, cache rỗng', () async {
    final service = GlCatalogService(
        transport: _FakeTransport(const []),
        cache: _MemoryCache(),
        ttl: Duration.zero);
    final entries = await service.getCatalog(forceRefresh: true);
    expect(entries, isEmpty);
    expect(service.lastOutcome, GlCatalogLoadOutcome.genuinelyEmpty);
  });

  test('fetch lỗi + có cache → staleFallback thay vì ném', () async {
    final cache = _MemoryCache();
    final transport = _FakeTransport([docOf('p1')]);
    final service = GlCatalogService(
        transport: transport, cache: cache, ttl: Duration.zero);
    await service.getCatalog(forceRefresh: true);
    transport.throwOnFetch = true;
    final entries = await service.getCatalog(forceRefresh: true);
    expect(entries.length, 1);
    expect(service.lastOutcome, GlCatalogLoadOutcome.staleFallback);
  });

  test('composite: nguồn sống lỗi + nguồn còn lại trả 0 doc → NÉM (không trả [])',
      () async {
    final emptyOk = _FakeTransport(const []);
    final failing = _Failing();
    final composite = CompositeGlCatalogTransport([emptyOk, failing]);
    expect(
      () => composite.fetchPublishedPackDocs(),
      throwsA(isA<GlCatalogException>()),
    );
  });

  test('composite: Firestore lỗi → vẫn trả static', () async {
    final staticOk = _FakeTransport([docOf('seed1')]);
    final composite =
        CompositeGlCatalogTransport([staticOk, _Failing()]);
    final docs = await composite.fetchPublishedPackDocs();
    expect(docs.length, 1);
    expect(docs.first['id'], 'seed1');
  });

  test('static transport: mirror URL — nguồn đầu 404 → thử nguồn kế tiếp',
      () async {
    final requested = <Uri>[];
    final client = MockClient((req) async {
      requested.add(req.url);
      if (req.url.host == 'raw.githubusercontent.com') {
        return http.Response.bytes(utf8.encode(jsonEncode([docOf('mir')])), 200);
      }
      return http.Response('nope', 404);
    });
    final t = StaticGlCatalogTransport(
      client: client,
      urls: const [
        'https://github.com/x/y/releases/download/t/catalog_seed.json',
        'https://raw.githubusercontent.com/x/y/gl-seed/catalog_seed.json',
      ],
    );
    final docs = await t.fetchPublishedPackDocs();
    expect(docs.single['id'], 'mir');
    expect(requested.map((u) => u.host).toSet(),
        containsAll(<String>['github.com', 'raw.githubusercontent.com']));
  });
}

class _Failing implements GlCatalogTransport {
  @override
  Future<List<Map<String, dynamic>>> fetchPublishedPackDocs() async =>
      throw const GlCatalogException('firestore 403 (fake)');
}
