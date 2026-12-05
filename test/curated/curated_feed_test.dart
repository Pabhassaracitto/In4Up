// CURATED-001 — "Đề xuất từ quản trị" (ADR-0082): model, feed ở máy người dùng,
// transport Firestore REST. Không mạng thật, không plugin.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in4up/features/curated/models/curated_item.dart';
import 'package:in4up/features/curated/services/curated_feed.dart';
import 'package:in4up/features/curated/services/curated_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channelId = 'UCHnyfMqiRRG1u-2MsSQLbXA';
const _playlistId = 'PLFgquLnL59alCl_2TQvOiD5Vgm1hCaGSI';

CuratedItem _web(String id, {DateTime? at}) => CuratedItem(
      id: id,
      kind: CuratedKind.webCollection,
      title: 'Web $id',
      emoji: '🪷',
      links: const [CuratedLink(title: 'SC', url: 'https://suttacentral.net')],
      createdAt: at,
    );

CuratedItem _channel(String id) => CuratedItem(
      id: id,
      kind: CuratedKind.ytChannel,
      title: 'Kênh $id',
      ytId: _channelId,
    );

CuratedItem _playlist(String id) => CuratedItem(
      id: id,
      kind: CuratedKind.ytPlaylist,
      title: 'Playlist $id',
      ytId: _playlistId,
    );

class _FakeTransport implements CuratedTransport {
  List<CuratedItem> items = [];
  Object? error;
  int fetches = 0;

  @override
  Future<List<CuratedItem>> fetchPublished() async {
    fetches++;
    final e = error;
    if (e != null) throw e;
    return List.of(items);
  }

  @override
  Future<String> upsert(CuratedItem item) async => item.id;

  @override
  Future<void> delete(String id) async {}
}

void main() {
  group('parse helpers', () {
    test('links text: URL trần, "Tên | URL", "Tên | URL | ghi chú", trùng, dòng hỏng',
        () {
      final r = parseCuratedLinksText('''
https://suttacentral.net
Dhammatalks | https://www.dhammatalks.org/ | Thanissaro Bhikkhu
accesstoinsight.org

Không phải link
Dhammatalks again | https://www.dhammatalks.org/
''');
      expect(r.links.map((l) => l.url), [
        'https://suttacentral.net',
        'https://www.dhammatalks.org/',
        'https://accesstoinsight.org',
      ]);
      expect(r.links[0].title, 'suttacentral.net');
      expect(r.links[1].title, 'Dhammatalks');
      expect(r.links[1].note, 'Thanissaro Bhikkhu');
      expect(r.rejected, ['Không phải link']);
      // Định dạng ngược lại đọc lại được y nguyên.
      final again = parseCuratedLinksText(formatCuratedLinksText(r.links));
      expect(again.links.map((l) => l.url), r.links.map((l) => l.url));
      expect(again.links[1].note, 'Thanissaro Bhikkhu');
      expect(again.links[0].title, 'suttacentral.net');
      expect(again.links[0].note, isEmpty,
          reason: 'tên là tên miền không được nhận nhầm thành URL');
    });

    test('playlist input: link playlist, watch&list, ID trần; từ chối mix RD và rác', () {
      expect(parseYtPlaylistInput('https://www.youtube.com/playlist?list=$_playlistId'),
          _playlistId);
      expect(
          parseYtPlaylistInput(
              'https://youtube.com/watch?v=abc123def45&list=$_playlistId&index=2'),
          _playlistId);
      expect(parseYtPlaylistInput(_playlistId), _playlistId);
      expect(parseYtPlaylistInput('youtube.com/playlist?list=RDabcdefghijkl'), isNull);
      expect(parseYtPlaylistInput('https://www.youtube.com/@bbc'), isNull);
      expect(parseYtPlaylistInput(''), isNull);
    });
  });

  group('CuratedItem', () {
    test('fields ↔ item, JSON cache ↔ item', () {
      final at = DateTime.utc(2026, 12, 4, 10);
      final web = _web('a', at: at);
      final back = CuratedItem.fromFields('a', {
        ...web.toFields(),
        'createdAt': at,
        'status': 'published',
      });
      expect(back, isNotNull);
      expect(back!.title, 'Web a');
      expect(back.links.single.url, 'https://suttacentral.net');
      expect(back.createdAt, at);

      final cached = CuratedItem.fromJson(_playlist('p').toJson());
      expect(cached!.kind, CuratedKind.ytPlaylist);
      expect(cached.ytId, _playlistId);
      expect(cached.youtubeUrl, contains('list=$_playlistId'));
    });

    test('dữ liệu hỏng bị bỏ, không đoán', () {
      expect(CuratedItem.fromFields('x', {'kind': 'unknown', 'title': 'a'}), isNull);
      expect(
          CuratedItem.fromFields('x', {'kind': 'web_collection', 'title': 'a', 'links': []}),
          isNull);
      expect(
          CuratedItem.fromFields('x', {'kind': 'yt_channel', 'title': 'a', 'ytId': 'bad'}),
          isNull);
      expect(
          CuratedItem.fromFields('x', {'kind': 'yt_playlist', 'title': '', 'ytId': _playlistId}),
          isNull);
    });

    test('thành WebCollection chỉ-đọc với id tiền tố curated-', () {
      final c = _web('abc').toWebCollection();
      expect(c.id, 'curated-abc');
      expect(c.isPreset, isTrue);
      expect(c.links.single.url, 'https://suttacentral.net');
    });
  });

  group('CuratedFeed', () {
    late _FakeTransport transport;
    var clock = DateTime(2026, 12, 4, 9);

    CuratedFeed newFeed() => CuratedFeed(
          transport: transport,
          adminCheck: () async => false,
          now: () => clock,
        );

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      transport = _FakeTransport();
      clock = DateTime(2026, 12, 4, 9);
    });

    test('tự hiện mục mới, phân theo loại, mới đăng trước, có huy hiệu Mới', () async {
      transport.items = [
        _web('old', at: DateTime(2026, 1, 1)),
        _web('new', at: DateTime(2026, 12, 1)),
        _channel('c'),
        _playlist('p'),
      ];
      final feed = newFeed();
      await feed.ensureFresh();
      expect(feed.webCollections.map((i) => i.id), ['new', 'old']);
      expect(feed.ytChannels.single.id, 'c');
      expect(feed.ytPlaylists.single.id, 'p');
      expect(feed.isNew('c'), isTrue);
      expect(feed.newCount(const [CuratedKind.webCollection]), 2);

      await feed.markSeen('new');
      expect(feed.isNew('new'), isFalse);
      expect(feed.newCount(const [CuratedKind.webCollection]), 1);
    });

    test('ẩn → khôi phục được, nhớ qua lần mở app', () async {
      transport.items = [_web('a'), _channel('c')];
      final feed = newFeed();
      await feed.ensureFresh();
      await feed.hide('a');
      expect(feed.webCollections, isEmpty);
      expect(feed.hiddenItems.single.id, 'a');

      final reopened = newFeed();
      await reopened.ensureFresh();
      expect(reopened.isHidden('a'), isTrue);
      expect(reopened.webCollections, isEmpty);

      await reopened.restore('a');
      expect(reopened.webCollections.single.id, 'a');
    });

    test('tắt nhận đề xuất: không hiện, không gọi mạng; bật lại ⇒ cập nhật', () async {
      transport.items = [_web('a')];
      final feed = newFeed();
      await feed.ensureFresh();
      expect(transport.fetches, 1);

      await feed.setEnabled(false);
      expect(feed.visibleItems, isEmpty);
      clock = clock.add(const Duration(days: 1));
      await feed.ensureFresh();
      await feed.refresh();
      expect(transport.fetches, 1, reason: 'đã tắt thì không tải');

      final reopened = newFeed();
      await reopened.ensureFresh();
      expect(reopened.enabled, isFalse);
      expect(transport.fetches, 1);

      await reopened.setEnabled(true);
      await Future<void>.delayed(Duration.zero);
      await reopened.refresh();
      expect(reopened.webCollections.single.id, 'a');
      expect(transport.fetches, greaterThan(1));
    });

    test('offline: giữ bản đã lưu, ghi lỗi, không ném', () async {
      transport.items = [_web('a')];
      final feed = newFeed();
      await feed.ensureFresh();

      transport.error = const CuratedTransportException('network');
      final offline = newFeed();
      clock = clock.add(const Duration(hours: 3)); // quá TTL ⇒ thử mạng
      await offline.ensureFresh();
      expect(offline.webCollections.single.id, 'a');
      expect(offline.lastError, isA<CuratedTransportException>());
    });

    test('TTL: trong 2 giờ không tải lại; admin xoá ⇒ mất ở máy và dọn id ẩn', () async {
      transport.items = [_web('a'), _web('b')];
      final feed = newFeed();
      await feed.ensureFresh();
      await feed.hide('b');
      clock = clock.add(const Duration(minutes: 30));
      await feed.ensureFresh();
      expect(transport.fetches, 1);

      transport.items = [_web('a')]; // admin xoá b
      clock = clock.add(const Duration(hours: 2));
      await feed.ensureFresh();
      expect(transport.fetches, 2);
      expect(feed.allItems.map((i) => i.id), ['a']);
      expect(feed.hiddenItems, isEmpty);
    });
  });

  group('FirestoreCuratedTransport', () {
    test('đọc công khai: runQuery lọc status=published, không cần token', () async {
      late Map<String, dynamic> sentBody;
      late Map<String, String> sentHeaders;
      final client = MockClient((req) async {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        sentHeaders = req.headers;
        // Firestore trả JSON UTF-8 (có tiếng Việt) — mô phỏng đúng header.
        return http.Response.bytes(
          utf8.encode(jsonEncode([
            {
              'document': {
                'name': 'projects/p/databases/(default)/documents/i4u_curated/yt_channel-1',
                'fields': {
                  'kind': {'stringValue': 'yt_channel'},
                  'title': {'stringValue': 'BBC Learning English'},
                  'ytId': {'stringValue': _channelId},
                  'status': {'stringValue': 'published'},
                  'createdAt': {'timestampValue': '2026-12-04T10:00:00Z'},
                },
              },
            },
            {
              'document': {
                'name': 'projects/p/databases/(default)/documents/i4u_curated/bad',
                'fields': {
                  'kind': {'stringValue': 'yt_channel'},
                  'title': {'stringValue': 'Hỏng'},
                  'ytId': {'stringValue': 'nope'},
                },
              },
            },
            {'readTime': '2026-12-04T10:00:00Z'},
          ])),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final t = FirestoreCuratedTransport(
        client: client,
        projectIdOverride: 'p',
        idTokenProvider: () async => null,
        uidProvider: () => null,
      );
      final items = await t.fetchPublished();
      expect(items.single.id, 'yt_channel-1');
      expect(items.single.createdAt, DateTime.utc(2026, 12, 4, 10));
      expect(sentHeaders.containsKey('Authorization'), isFalse);
      final where = sentBody['structuredQuery']['where']['fieldFilter'];
      expect(where['field']['fieldPath'], 'status');
      expect(where['value']['stringValue'], 'published');
      expect(sentBody['structuredQuery']['from'][0]['collectionId'], 'i4u_curated');
    });

    test('admin ghi: PATCH doc với status=published + token; 403 ⇒ permission-denied',
        () async {
      late http.Request sent;
      var status = 200;
      final client = MockClient((req) async {
        sent = req;
        return http.Response('{}', status);
      });
      final t = FirestoreCuratedTransport(
        client: client,
        projectIdOverride: 'p',
        idTokenProvider: () async => 'tok',
        uidProvider: () => 'admin-uid',
      );
      final id = await t.upsert(_web(''));
      expect(id, startsWith('web_collection-'));
      expect(sent.method, 'PATCH');
      expect(sent.url.path, endsWith('/documents/i4u_curated/$id'));
      expect(sent.headers['Authorization'], 'Bearer tok');
      final fields = (jsonDecode(sent.body) as Map)['fields'] as Map;
      expect(fields['status'], {'stringValue': 'published'});
      expect(fields['kind'], {'stringValue': 'web_collection'});
      expect(fields['updatedBy'], {'stringValue': 'admin-uid'});

      await t.delete('abc');
      expect(sent.method, 'DELETE');
      expect(sent.url.path, endsWith('/documents/i4u_curated/abc'));

      status = 403;
      await expectLater(
        t.upsert(_channel('c')),
        throwsA(isA<CuratedTransportException>()
            .having((e) => e.isPermission, 'isPermission', isTrue)),
      );
    });

    test('chưa đăng nhập thì không ghi được', () async {
      final t = FirestoreCuratedTransport(
        client: MockClient((_) async => http.Response('{}', 200)),
        projectIdOverride: 'p',
        idTokenProvider: () async => null,
        uidProvider: () => null,
      );
      await expectLater(
        t.delete('x'),
        throwsA(isA<CuratedTransportException>()
            .having((e) => e.code, 'code', 'not-signed-in')),
      );
    });
  });
}
