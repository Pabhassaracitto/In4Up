// lib/features/radio/services/stream_playlist_resolver.dart
//
// OMNI-002 — PLAN-065 §7, ADR-0103 D1/D2. Lớp "đường dẫn phát" của một đài:
// nhận URL mà người dùng (hoặc danh mục) đưa vào, trả về URL phát được thật.
//
// Vì sao cần: đài công khai thường đưa **file playlist** (`station.pls`) chứ
// không đưa URL luồng, còn player chỉ ăn URL luồng (hoặc `.m3u8`/`.mpd`).
// Trước lớp này, `lib/` KHÔNG có chỗ nào đọc `.pls/.m3u/.xspf/.asx` — kể cả cho
// playlist cục bộ của người dùng (kiểm 2026-12-31: grep 0 kết quả).
//
// Viết lại ĐỘC LẬP từ đặc tả mở, KHÔNG chép mã OmniBeat (AGPL-3.0) — ADR-0103 D1:
//   PLS  : kiểu INI, mục `[playlist]`, khoá `File1=…`, `Title1=…`, `Length1=…`,
//          `NumberOfEntries=…`, `Version=2`, `bitrate1=128`
//   M3U  : mỗi dòng là một URL; dòng trống hoặc bắt đầu `#` là chú thích
//   XSPF : XML, `playlist/trackList/track/location` (có thể có namespace)
//   ASX  : XML, `asx/entry/ref href="…"` (`.wax`, `.wmx` cùng họ)
//   M3U8 : HLS (RFC 8216) — KHÔNG phân giải, đưa nguyên cho player
//   MPD  : DASH — như trên
//
// Ba luật an toàn (không thương lượng):
//   1. **Chỉ http/https.** Playlist là dữ liệu do người lạ viết; nó có thể chứa
//      `file://`, `javascript:`, `data:` ⇒ mọi ứng viên đi qua
//      [StreamPlaylistResolver.resolveReference] và bị từ chối nếu sai scheme.
//      193.201 dòng playlist độc hại không được phép biến thành đường dẫn hệ thống.
//   2. **Hàm thuần, không tự tải.** Việc tải do [PlaylistFetcher] tiêm từ ngoài
//      (wiring ở OMNI-003 dùng `package:http`). Nhờ vậy lớp này chỉ import
//      `dart:core`, test chạy offline, và không có timeout/redirect ngầm.
//   3. **Không phân tích XML bằng bộ phân tích thật.** Bóc bằng biểu thức chính
//      quy trên chuỗi đã cắt trần ([maxPlaylistBytes]) ⇒ không có XXE, không có
//      "billion laughs", không có tải thêm tài nguyên ngoài.
//
// Ghi chú phạm vi: lớp này KHÔNG quyết định đài còn sống hay không, KHÔNG phát,
// KHÔNG lưu gì. Nó chỉ nói "với URL này, URL phát được là gì".

/// Kiểu nguồn phát nhận ra được. Append-only (đừng chèn vào giữa).
enum StreamPlaylistKind {
  /// URL luồng trực tiếp (MP3/AAC/OGG… hoặc không rõ, để player tự thử).
  direct,

  /// Playlist PLS (INI).
  pls,

  /// Playlist M3U (danh sách URL).
  m3u,

  /// HLS — player tự lo (media3/AVPlayer/libmpv đều có).
  hls,

  /// Playlist XSPF (XML).
  xspf,

  /// Playlist ASX/WAX/WMX (XML).
  asx,

  /// DASH — player tự lo.
  dash,
}

/// Vì sao không phân giải được.
enum StreamResolveFailure {
  /// URL không phải http/https.
  unsupportedScheme,

  /// Playlist rỗng hoặc không có ứng viên nào.
  emptyPlaylist,

  /// Có ứng viên nhưng không cái nào là http/https hợp lệ.
  noStreamUrl,

  /// Chưa cấu hình [PlaylistFetcher] hoặc fetcher ném lỗi.
  fetchFailed,

  /// Nội dung tải về vượt trần [StreamPlaylistResolver.maxPlaylistBytes].
  tooLarge,
}

/// Lỗi phân giải — luôn kèm lý do máy đọc được để UI chọn câu thông báo.
class StreamResolveException implements Exception {
  const StreamResolveException(this.reason, this.message);

  final StreamResolveFailure reason;
  final String message;

  @override
  String toString() => 'StreamResolveException(${reason.name}): $message';
}

/// Kết quả phân giải: URL phát được + kiểu + bitrate nếu biết.
class ResolvedStream {
  const ResolvedStream({
    required this.uri,
    required this.kind,
    this.bitrateKbps,
  });

  final Uri uri;
  final StreamPlaylistKind kind;

  /// Bitrate khai trong playlist, hoặc `icy-br` của luồng. Có thể null.
  final int? bitrateKbps;

  @override
  String toString() => 'ResolvedStream($uri, ${kind.name}, ${bitrateKbps}kbps)';
}

/// Phản hồi của một lần tải playlist — tách khỏi thư viện HTTP để test offline.
class PlaylistFetch {
  const PlaylistFetch({required this.body, this.contentType, this.icyBitrateKbps});

  final String body;

  /// `Content-Type` thô (có thể kèm `; charset=…`).
  final String? contentType;

  /// Giá trị header `icy-br` nếu có (một số đài chỉ nói bitrate ở đây).
  final int? icyBitrateKbps;
}

/// Nguồn tải playlist. Ném lỗi gì cũng được — [StreamPlaylistResolver.resolve]
/// bọc lại thành [StreamResolveFailure.fetchFailed].
typedef PlaylistFetcher = Future<PlaylistFetch> Function(Uri uri);

/// Một ứng viên đọc được từ playlist: chuỗi thô + bitrate kèm theo (PLS có,
/// M3U/XSPF/ASX thì thường không). Công khai để test và tầng trên kiểm được.
class StreamCandidate {
  const StreamCandidate(this.raw, {this.bitrateKbps});

  final String raw;
  final int? bitrateKbps;

  @override
  String toString() => 'StreamCandidate($raw, ${bitrateKbps ?? "-"}kbps)';
}

/// Bộ phân giải playlist của đài. Xem đầu file để biết vì sao và an toàn ở đâu.
class StreamPlaylistResolver {
  const StreamPlaylistResolver({
    this.fetch,
    this.maxPlaylistBytes = 256 * 1024,
  });

  /// Nguồn tải playlist. `null` ⇒ chỉ phân giải được URL luồng/HLS/DASH.
  final PlaylistFetcher? fetch;

  /// Trần dung lượng playlist. Playlist thật dài nhất cũng chỉ vài chục KB;
  /// 256 KB là đủ rộng và đủ nhỏ để không bao giờ tải nhầm cả một luồng audio.
  final int maxPlaylistBytes;

  /// Content-Type của **playlist** (không phải luồng audio).
  static const Set<String> playlistContentTypes = <String>{
    'audio/x-scpls',
    'audio/scpls',
    'audio/mpegurl',
    'audio/x-mpegurl',
    'audio/vnd.apple.mpegurl',
    'application/vnd.apple.mpegurl',
    'application/xspf+xml',
    'application/pls+xml',
  };

  /// Nhận ra kiểu nguồn từ URL (đuôi file hoặc dấu đường dẫn).
  static StreamPlaylistKind kindOf(Uri uri) {
    final String path = uri.path.toLowerCase();
    if (path.endsWith('.m3u8')) return StreamPlaylistKind.hls;
    if (path.endsWith('.m3u')) return StreamPlaylistKind.m3u;
    if (path.endsWith('.pls')) return StreamPlaylistKind.pls;
    if (path.endsWith('.xspf') || path.contains('/xspf/')) {
      return StreamPlaylistKind.xspf;
    }
    if (path.endsWith('.asx') ||
        path.endsWith('.wax') ||
        path.endsWith('.wmx')) {
      return StreamPlaylistKind.asx;
    }
    if (path.endsWith('.mpd')) return StreamPlaylistKind.dash;
    return StreamPlaylistKind.direct;
  }

  /// Nhận ra kiểu playlist từ `Content-Type`. Trả `null` nếu không phải playlist.
  static StreamPlaylistKind? kindOfContentType(String? contentType) {
    final String? value = normalizeContentType(contentType);
    if (value == null) return null;
    if (!playlistContentTypes.contains(value)) return null;
    switch (value) {
      case 'audio/x-scpls':
      case 'audio/scpls':
      case 'application/pls+xml':
        return StreamPlaylistKind.pls;
      case 'audio/mpegurl':
      case 'audio/x-mpegurl':
      case 'audio/vnd.apple.mpegurl':
      case 'application/vnd.apple.mpegurl':
        // `.m3u` và `.m3u8` dùng chung Content-Type ở rất nhiều đài; nội dung
        // mới là thứ phân biệt (`#EXT-X-` ⇒ HLS), xem [_sniff].
        return StreamPlaylistKind.m3u;
      case 'application/xspf+xml':
        return StreamPlaylistKind.xspf;
      default:
        return null;
    }
  }

  /// `Content-Type` về dạng thường, bỏ tham số. `null`/rỗng ⇒ `null`.
  static String? normalizeContentType(String? contentType) {
    if (contentType == null) return null;
    final String value =
        contentType.split(';').first.trim().toLowerCase();
    return value.isEmpty ? null : value;
  }

  /// `true` nếu Content-Type là **playlist** (không phải luồng audio).
  static bool isPlaylistContentType(String? contentType) =>
      kindOfContentType(contentType) != null;

  /// Số nguyên dương đầu tiên trong chuỗi (`"128 kbps"` ⇒ 128). Sai ⇒ `null`.
  static int? parseBitrate(String? raw) {
    if (raw == null) return null;
    final Match? match = RegExp(r'\d+').firstMatch(raw);
    if (match == null) return null;
    final int? value = int.tryParse(match.group(0)!);
    if (value == null || value <= 0) return null;
    return value;
  }

  /// Phân giải một địa chỉ thành URL phát được.
  ///
  /// Ném [StreamResolveException] khi không phân giải được — không trả `null`,
  /// để chỗ gọi buộc phải xử lý lý do (UI cần câu thông báo khác nhau).
  Future<ResolvedStream> resolve(Uri source) async {
    _requireHttpScheme(source);

    final StreamPlaylistKind kindFromUrl = kindOf(source);

    // HLS/DASH: player tự lo, không tải, không phân giải.
    if (kindFromUrl == StreamPlaylistKind.hls ||
        kindFromUrl == StreamPlaylistKind.dash) {
      return ResolvedStream(uri: source, kind: kindFromUrl);
    }

    final PlaylistFetcher? fetcher = fetch;
    if (fetcher == null) {
      // Không có fetcher mà URL trông như luồng trực tiếp ⇒ cứ đưa cho player.
      if (kindFromUrl == StreamPlaylistKind.direct) {
        return ResolvedStream(uri: source, kind: StreamPlaylistKind.direct);
      }
      throw const StreamResolveException(
        StreamResolveFailure.fetchFailed,
        'Chưa cấu hình PlaylistFetcher nên không đọc được playlist.',
      );
    }

    final PlaylistFetch response;
    try {
      response = await fetcher(source);
    } catch (error) {
      throw StreamResolveException(
        StreamResolveFailure.fetchFailed,
        'Tải playlist thất bại: $error',
      );
    }

    if (response.body.length > maxPlaylistBytes) {
      throw StreamResolveException(
        StreamResolveFailure.tooLarge,
        'Playlist vượt trần ${maxPlaylistBytes}B '
        '(${response.body.length}B) — nhiều khả năng đây không phải playlist.',
      );
    }

    final String? contentType = normalizeContentType(response.contentType);

    // Đài trả thẳng luồng audio (rất hay gặp với URL không có đuôi).
    if (contentType != null &&
        contentType.startsWith('audio/') &&
        !isPlaylistContentType(contentType)) {
      return ResolvedStream(
        uri: source,
        kind: StreamPlaylistKind.direct,
        bitrateKbps: response.icyBitrateKbps,
      );
    }

    final StreamPlaylistKind kind;
    if (kindFromUrl != StreamPlaylistKind.direct) {
      kind = kindFromUrl;
    } else {
      kind = kindOfContentType(contentType) ?? _sniff(response.body);
    }

    final List<StreamCandidate> candidates = _candidates(kind, response.body);
    if (candidates.isEmpty) {
      throw StreamResolveException(
        StreamResolveFailure.emptyPlaylist,
        'Playlist ${kind.name} không có mục nào.',
      );
    }

    for (final StreamCandidate candidate in candidates) {
      final Uri? resolved = resolveReference(source, candidate.raw);
      if (resolved == null) continue;
      return ResolvedStream(
        uri: resolved,
        kind: kind,
        bitrateKbps: candidate.bitrateKbps ?? response.icyBitrateKbps,
      );
    }

    throw StreamResolveException(
      StreamResolveFailure.noStreamUrl,
      'Playlist ${kind.name} có ${candidates.length} mục nhưng không mục nào '
      'là http/https hợp lệ.',
    );
  }

  /// Ghép một mục (có thể tương đối) vào URL gốc. `null` nếu không dùng được.
  ///
  /// Đây là cổng chặn scheme: `file://`, `javascript:`, `data:`… đều bị loại.
  static Uri? resolveReference(Uri base, String reference) {
    final String raw = reference.trim();
    if (raw.isEmpty) return null;
    // Trang lỗi HTML/JSON hay bị đoán nhầm thành M3U. URL thật không bao giờ có
    // khoảng trắng, ngoặc nhọn, ngoặc kép, `{`, `}`, `|`, `^`, backtick hay `\`.
    if (RegExp(r'[\s<>"{}|\\^`]').hasMatch(raw)) return null;

    Uri? candidate;
    if (raw.startsWith('//')) {
      // Tham chiếu "protocol-relative": //host/path
      candidate = Uri.tryParse('${base.scheme}:$raw');
    } else {
      try {
        candidate = base.resolve(raw);
      } on FormatException {
        candidate = null;
      }
    }
    if (candidate == null) return null;
    if (!_isHttp(candidate)) return null;
    if (candidate.host.isEmpty) return null;
    return candidate;
  }

  /// Ứng viên của PLS: `FileN=…` kèm `bitrateN=…` cùng chỉ số.
  static List<StreamCandidate> plsCandidates(String body) {
    final Map<String, String> values = <String, String>{};
    for (final String line in body.split(RegExp(r'\r?\n'))) {
      final String trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith(';')) continue;
      final int equals = trimmed.indexOf('=');
      if (equals <= 0) continue;
      final String key = trimmed.substring(0, equals).trim().toLowerCase();
      final String value = trimmed.substring(equals + 1).trim();
      if (value.isEmpty) continue;
      values[key] = value;
    }

    final List<String> keys = values.keys
        .where((String key) => RegExp(r'^file\d+$').hasMatch(key))
        .toList()
      ..sort((String a, String b) =>
          _indexOfKey(a).compareTo(_indexOfKey(b)));

    final List<StreamCandidate> out = <StreamCandidate>[];
    for (final String key in keys) {
      final String? url = values[key];
      if (url == null) continue;
      final String suffix = key.substring(4); // sau "file"
      out.add(StreamCandidate(url, bitrateKbps: parseBitrate(values['bitrate$suffix'])));
    }
    return out;
  }

  /// Ứng viên của M3U: mọi dòng không trống và không bắt đầu `#`.
  static List<StreamCandidate> m3uCandidates(String body) {
    final List<StreamCandidate> out = <StreamCandidate>[];
    for (final String line in body.split(RegExp(r'\r?\n'))) {
      final String trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      out.add(StreamCandidate(trimmed));
    }
    return out;
  }

  /// Ứng viên của XSPF: nội dung của mọi `<location>` (namespace nào cũng được).
  static List<StreamCandidate> xspfCandidates(String body) {
    final Iterable<RegExpMatch> matches = RegExp(
      r'<(?:[A-Za-z0-9_.-]+:)?location\b[^>]*>(.*?)</(?:[A-Za-z0-9_.-]+:)?location\s*>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(body);
    final List<StreamCandidate> out = <StreamCandidate>[];
    for (final RegExpMatch match in matches) {
      final String value = _unescapeXml(match.group(1) ?? '').trim();
      if (value.isEmpty) continue;
      out.add(StreamCandidate(value));
    }
    return out;
  }

  /// Ứng viên của ASX/WAX/WMX: thuộc tính `href` của `<ref>`.
  static List<StreamCandidate> asxCandidates(String body) {
    final RegExp pattern = RegExp(
      r'<\s*(?:[A-Za-z0-9_.-]+:)?ref\b[^>]*?\bhref\s*=\s*(?:"([^"]*)"|'
      r"'([^']*)')",
      caseSensitive: false,
      dotAll: true,
    );
    final List<StreamCandidate> out = <StreamCandidate>[];
    for (final RegExpMatch match in pattern.allMatches(body)) {
      final String value =
          _unescapeXml(match.group(1) ?? match.group(2) ?? '').trim();
      if (value.isEmpty) continue;
      out.add(StreamCandidate(value));
    }
    return out;
  }

  List<StreamCandidate> _candidates(StreamPlaylistKind kind, String body) {
    switch (kind) {
      case StreamPlaylistKind.pls:
        return plsCandidates(body);
      case StreamPlaylistKind.xspf:
        return xspfCandidates(body);
      case StreamPlaylistKind.asx:
        return asxCandidates(body);
      case StreamPlaylistKind.m3u:
      case StreamPlaylistKind.hls:
        return m3uCandidates(body);
      case StreamPlaylistKind.dash:
      case StreamPlaylistKind.direct:
        return const <StreamCandidate>[];
    }
  }

  /// Đoán kiểu khi URL không có đuôi và Content-Type không nói gì.
  static StreamPlaylistKind _sniff(String body) {
    final String head = body.trimLeft();
    final String lower = head.toLowerCase();
    if (lower.startsWith('#extm3u')) {
      // `#EXT-X-` ⇒ HLS thật; còn lại là M3U thường.
      return lower.contains('#ext-x-')
          ? StreamPlaylistKind.hls
          : StreamPlaylistKind.m3u;
    }
    if (lower.contains('[playlist]')) return StreamPlaylistKind.pls;
    if (lower.contains('<playlist') || lower.contains('<location')) {
      return StreamPlaylistKind.xspf;
    }
    if (lower.contains('<asx')) return StreamPlaylistKind.asx;
    if (lower.contains('<mpd')) return StreamPlaylistKind.dash;
    return StreamPlaylistKind.m3u;
  }

  static int _indexOfKey(String key) {
    final Match? match = RegExp(r'\d+$').firstMatch(key);
    return int.tryParse(match?.group(0) ?? '') ?? 0;
  }

  static String _unescapeXml(String value) => value
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'");

  static bool _isHttp(Uri uri) =>
      uri.isScheme('http') || uri.isScheme('https');

  static void _requireHttpScheme(Uri uri) {
    if (!_isHttp(uri) || uri.host.isEmpty) {
      throw StreamResolveException(
        StreamResolveFailure.unsupportedScheme,
        'Chỉ nhận http/https: "$uri".',
      );
    }
  }
}
