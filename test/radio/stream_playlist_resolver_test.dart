// test/radio/stream_playlist_resolver_test.dart
// OMNI-002 — bộ phân giải playlist của đài (PLAN-065 §7, ADR-0103 D1/D2).
//
// Toàn bộ test chạy OFFLINE: lớp sản phẩm không tự tải gì, mọi phản hồi mạng
// được tiêm qua [PlaylistFetcher] giả. Không có test nào cần quyền mạng.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/radio/services/stream_playlist_resolver.dart';

/// Nguồn tải giả: trả theo bảng URL → phản hồi, ghi lại URL đã bị gọi.
class _FakeFetcher {
  _FakeFetcher();

  final Map<String, PlaylistFetch> responses = <String, PlaylistFetch>{};
  final List<Uri> calls = <Uri>[];
  Object? throwThis;

  Future<PlaylistFetch> call(Uri uri) async {
    calls.add(uri);
    if (throwThis != null) throw throwThis!;
    final PlaylistFetch? response = responses[uri.toString()];
    if (response == null) {
      throw StateError('không có phản hồi giả cho $uri');
    }
    return response;
  }

  PlaylistFetcher get fetcher => call;
}

Future<StreamResolveException> _expectFailure(
  Future<ResolvedStream> future,
) async {
  try {
    await future;
  } on StreamResolveException catch (error) {
    return error;
  }
  fail('phải ném StreamResolveException nhưng lại phân giải thành công');
}

void main() {
  group('kindOf — nhận kiểu từ URL', () {
    StreamPlaylistKind kind(String url) =>
        StreamPlaylistResolver.kindOf(Uri.parse(url));

    test('đuôi file', () {
      expect(kind('http://a.fm/s.pls'), StreamPlaylistKind.pls);
      expect(kind('http://a.fm/s.m3u'), StreamPlaylistKind.m3u);
      expect(kind('http://a.fm/s.m3u8'), StreamPlaylistKind.hls);
      expect(kind('http://a.fm/s.xspf'), StreamPlaylistKind.xspf);
      expect(kind('http://a.fm/s.asx'), StreamPlaylistKind.asx);
      expect(kind('http://a.fm/s.wax'), StreamPlaylistKind.asx);
      expect(kind('http://a.fm/s.wmx'), StreamPlaylistKind.asx);
      expect(kind('http://a.fm/s.mpd'), StreamPlaylistKind.dash);
      expect(kind('http://a.fm/live'), StreamPlaylistKind.direct);
    });

    test('.m3u8 thắng .m3u (đuôi lồng nhau) và không phân biệt hoa/thường', () {
      expect(kind('http://a.fm/S.M3U8'), StreamPlaylistKind.hls);
      expect(kind('http://a.fm/S.PLS?x=1'), StreamPlaylistKind.pls);
    });

    test('dấu đường dẫn /xspf/ không cần đuôi file', () {
      expect(kind('http://a.fm/xspf/station7'), StreamPlaylistKind.xspf);
    });
  });

  group('resolveReference — cổng chặn scheme', () {
    final Uri base = Uri.parse('http://a.fm/dir/s.pls');

    test('tương đối và tuyệt đối', () {
      expect(StreamPlaylistResolver.resolveReference(base, 'live.mp3').toString(),
          'http://a.fm/dir/live.mp3');
      expect(StreamPlaylistResolver.resolveReference(base, '/live.mp3').toString(),
          'http://a.fm/live.mp3');
      expect(
          StreamPlaylistResolver.resolveReference(base, 'https://b.fm/x')
              .toString(),
          'https://b.fm/x');
      expect(
          StreamPlaylistResolver.resolveReference(base, '//b.fm/x').toString(),
          'http://b.fm/x');
    });

    test('scheme lạ bị từ chối', () {
      for (final String bad in <String>[
        'file:///etc/passwd',
        'javascript:alert(1)',
        'data:text/plain,hi',
        'mms://a.fm/live',
        'rtsp://a.fm/live',
        'http://',
        '',
        '   ',
      ]) {
        expect(StreamPlaylistResolver.resolveReference(base, bad), isNull,
            reason: 'phải từ chối "$bad"');
      }
    });

    test('rác HTML/JSON bị từ chối thay vì ghép thành URL', () {
      expect(StreamPlaylistResolver.resolveReference(base, '<html>'), isNull);
      expect(
          StreamPlaylistResolver.resolveReference(base, '{"error":"nope"}'),
          isNull);
      expect(
          StreamPlaylistResolver.resolveReference(base, 'Not Found'),
          isNull);
    });
  });

  group('parse từng định dạng (hàm thuần)', () {
    test('PLS: FileN theo đúng thứ tự số, kèm bitrateN', () {
      const String body = '''
; ví dụ
[playlist]
NumberOfEntries=3
File1=http://a.fm/one.mp3
Title1=One
Length1=-1
bitrate1=128 kbps
File2=http://a.fm/two.mp3
File10=http://a.fm/ten.mp3
Version=2
''';
      final List<StreamCandidate> candidates =
          StreamPlaylistResolver.plsCandidates(body);
      expect(candidates.map((StreamCandidate c) => c.raw).toList(), <String>[
        'http://a.fm/one.mp3',
        'http://a.fm/two.mp3',
        'http://a.fm/ten.mp3',
      ]);
      expect(candidates.first.bitrateKbps, 128);
      expect(candidates[1].bitrateKbps, isNull);
    });

    test('PLS: dòng rác không làm sập', () {
      final List<StreamCandidate> candidates =
          StreamPlaylistResolver.plsCandidates('không có dấu bằng\n=2');
      expect(candidates, isEmpty);
    });

    test('M3U: bỏ chú thích và dòng trống', () {
      const String body = '#EXTM3U\r\n#EXTINF:-1,Radio\r\n\r\nhttp://a.fm/x.mp3\r\n';
      final List<StreamCandidate> candidates =
          StreamPlaylistResolver.m3uCandidates(body);
      expect(candidates.map((StreamCandidate c) => c.raw).toList(),
          <String>['http://a.fm/x.mp3']);
    });

    test('XSPF: namespace tuỳ ý + giải entity', () {
      const String body = '''
<?xml version="1.0"?>
<playlist xmlns="http://xspf.org/ns/0/" version="1">
  <trackList><track>
    <location>http://a.fm/live?x=1&amp;y=2</location>
  </track></trackList>
</playlist>''';
      final List<StreamCandidate> candidates =
          StreamPlaylistResolver.xspfCandidates(body);
      expect(candidates.single.raw, 'http://a.fm/live?x=1&y=2');
    });

    test('ASX: href một nháy và hai nháy', () {
      const String body = '''
<asx version="3.0"><entry>
  <ref href='http://a.fm/one.asx'/>
  <ref HREF="http://a.fm/two"></ref>
</entry></asx>''';
      final List<StreamCandidate> candidates =
          StreamPlaylistResolver.asxCandidates(body);
      expect(candidates.map((StreamCandidate c) => c.raw).toList(),
          <String>['http://a.fm/one.asx', 'http://a.fm/two']);
    });

    test('parseBitrate và Content-Type', () {
      expect(StreamPlaylistResolver.parseBitrate('128 kbps'), 128);
      expect(StreamPlaylistResolver.parseBitrate('0'), isNull);
      expect(StreamPlaylistResolver.parseBitrate('abc'), isNull);
      expect(StreamPlaylistResolver.parseBitrate(null), isNull);

      expect(
          StreamPlaylistResolver.isPlaylistContentType(
              'audio/x-scpls; charset=utf-8'),
          isTrue);
      expect(StreamPlaylistResolver.isPlaylistContentType('audio/mpeg'),
          isFalse);
      expect(StreamPlaylistResolver.isPlaylistContentType(null), isFalse);
    });
  });

  group('resolve — hành vi đầy đủ', () {
    test('HLS/DASH trả nguyên URL, KHÔNG gọi mạng', () async {
      final _FakeFetcher fake = _FakeFetcher();
      final StreamPlaylistResolver resolver =
          StreamPlaylistResolver(fetch: fake.fetcher);

      final ResolvedStream hls =
          await resolver.resolve(Uri.parse('http://a.fm/s.m3u8'));
      expect(hls.kind, StreamPlaylistKind.hls);
      expect(hls.uri.toString(), 'http://a.fm/s.m3u8');

      final ResolvedStream dash =
          await resolver.resolve(Uri.parse('http://a.fm/s.mpd'));
      expect(dash.kind, StreamPlaylistKind.dash);

      expect(fake.calls, isEmpty);
    });

    test('URL luồng + không có fetcher ⇒ đưa nguyên cho player', () async {
      const StreamPlaylistResolver resolver = StreamPlaylistResolver();
      final ResolvedStream result =
          await resolver.resolve(Uri.parse('http://a.fm/live'));
      expect(result.kind, StreamPlaylistKind.direct);
      expect(result.uri.toString(), 'http://a.fm/live');
    });

    test('không có fetcher mà URL là playlist ⇒ fetchFailed', () async {
      const StreamPlaylistResolver resolver = StreamPlaylistResolver();
      final StreamResolveException error = await _expectFailure(
          resolver.resolve(Uri.parse('http://a.fm/s.pls')));
      expect(error.reason, StreamResolveFailure.fetchFailed);
    });

    test('PLS tải về ⇒ URL trong File1 + bitrate', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/s.pls'] = const PlaylistFetch(
          body: '[playlist]\nFile1=/stream/one\nbitrate1=128\n',
          contentType: 'audio/x-scpls',
        );
      final StreamPlaylistResolver resolver =
          StreamPlaylistResolver(fetch: fake.fetcher);

      final ResolvedStream result =
          await resolver.resolve(Uri.parse('http://a.fm/s.pls'));
      expect(result.uri.toString(), 'http://a.fm/stream/one');
      expect(result.kind, StreamPlaylistKind.pls);
      expect(result.bitrateKbps, 128);
    });

    test('URL không đuôi nhưng Content-Type là playlist ⇒ đọc nội dung', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/st7'] = const PlaylistFetch(
          body: '#EXTM3U\n#EXTINF:-1,St\nhttp://a.fm/st7.mp3\n',
          contentType: 'audio/x-mpegurl',
        );
      final ResolvedStream result = await StreamPlaylistResolver(fetch: fake.fetcher)
          .resolve(Uri.parse('http://a.fm/st7'));
      expect(result.uri.toString(), 'http://a.fm/st7.mp3');
      expect(result.kind, StreamPlaylistKind.m3u);
      expect(result.bitrateKbps, isNull);
    });

    test('URL không đuôi nhưng trả audio/* ⇒ coi là luồng, lấy icy-br', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/stream'] = const PlaylistFetch(
          body: 'binary…',
          contentType: 'audio/mpeg',
          icyBitrateKbps: 192,
        );
      final ResolvedStream result = await StreamPlaylistResolver(fetch: fake.fetcher)
          .resolve(Uri.parse('http://a.fm/stream'));
      expect(result.kind, StreamPlaylistKind.direct);
      expect(result.uri.toString(), 'http://a.fm/stream');
      expect(result.bitrateKbps, 192);
    });

    test('đoán nội dung khi mất cả đuôi lẫn Content-Type', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/weird'] = const PlaylistFetch(
          body: '[playlist]\nFile1=http://a.fm/ok.mp3\n',
        );
      final ResolvedStream result = await StreamPlaylistResolver(fetch: fake.fetcher)
          .resolve(Uri.parse('http://a.fm/weird'));
      expect(result.kind, StreamPlaylistKind.pls);
      expect(result.uri.toString(), 'http://a.fm/ok.mp3');
    });

    test('playlist chỉ có mms:// ⇒ noStreamUrl (không phát bằng player được)', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/old.asx'] = const PlaylistFetch(
          body: '<asx><entry><ref href="mms://a.fm/x"/></entry></asx>',
        );
      final StreamResolveException error = await _expectFailure(
          StreamPlaylistResolver(fetch: fake.fetcher)
              .resolve(Uri.parse('http://a.fm/old.asx')));
      expect(error.reason, StreamResolveFailure.noStreamUrl);
    });

    test('playlist rỗng ⇒ emptyPlaylist', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/s.m3u'] = const PlaylistFetch(body: '#EXTM3U\n');
      final StreamResolveException error = await _expectFailure(
          StreamPlaylistResolver(fetch: fake.fetcher)
              .resolve(Uri.parse('http://a.fm/s.m3u')));
      expect(error.reason, StreamResolveFailure.emptyPlaylist);
    });

    test('nội dung quá lớn ⇒ tooLarge (không phải playlist)', () async {
      final _FakeFetcher fake = _FakeFetcher()
        ..responses['http://a.fm/big.m3u'] =
            PlaylistFetch(body: 'x' * 1024);
      final StreamResolveException error = await _expectFailure(
          StreamPlaylistResolver(fetch: fake.fetcher, maxPlaylistBytes: 512)
              .resolve(Uri.parse('http://a.fm/big.m3u')));
      expect(error.reason, StreamResolveFailure.tooLarge);
    });

    test('fetcher ném lỗi ⇒ fetchFailed, không rò lỗi thô ra ngoài', () async {
      final _FakeFetcher fake = _FakeFetcher()..throwThis = StateError('mất mạng');
      final StreamResolveException error = await _expectFailure(
          StreamPlaylistResolver(fetch: fake.fetcher)
              .resolve(Uri.parse('http://a.fm/s.pls')));
      expect(error.reason, StreamResolveFailure.fetchFailed);
    });

    test('URL nguồn không phải http/https ⇒ unsupportedScheme', () async {
      for (final String bad in <String>[
        'file:///tmp/s.pls',
        'ftp://a.fm/s.pls',
      ]) {
        final StreamResolveException error = await _expectFailure(
            const StreamPlaylistResolver().resolve(Uri.parse(bad)));
        expect(error.reason, StreamResolveFailure.unsupportedScheme);
      }
    });
  });
}
