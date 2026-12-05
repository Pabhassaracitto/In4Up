// lib/features/curated/models/curated_item.dart
//
// CURATED-001 — "Đề xuất từ quản trị" (ADR-0082).
//
// Quản trị viên (cùng danh sách `gl_config/admins` của Thư Viện Chung) đăng
// THƯ MỤC WEB, KÊNH YOUTUBE và PLAYLIST YOUTUBE ngay trong app. Mọi máy có mạng
// tự cập nhật về; người dùng ẩn được từng mục (khôi phục được) hoặc tắt hẳn.
//
// File này THUẦN (không IO, không plugin) ⇒ test CI trực tiếp.

import '../../web_reader/models/web_collection.dart';

/// Loại mục đề xuất. Giá trị `wire` là chuỗi lưu trên Firestore — KHÔNG đổi.
enum CuratedKind {
  webCollection('web_collection'),
  ytChannel('yt_channel'),
  ytPlaylist('yt_playlist');

  const CuratedKind(this.wire);
  final String wire;

  static CuratedKind? fromWire(String? value) {
    for (final k in CuratedKind.values) {
      if (k.wire == value) return k;
    }
    return null;
  }
}

/// Một link trong thư mục web.
class CuratedLink {
  const CuratedLink({required this.title, required this.url, this.note = ''});

  final String title;
  final String url;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'url': url,
        if (note.isNotEmpty) 'note': note,
      };

  static CuratedLink? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final url = (raw['url'] ?? '').toString().trim();
    if (!isHttpUrl(url)) return null;
    final title = (raw['title'] ?? '').toString().trim();
    return CuratedLink(
      title: title.isEmpty ? hostOf(url) : title,
      url: url,
      note: (raw['note'] ?? '').toString().trim(),
    );
  }
}

/// Một mục đề xuất do quản trị viên đăng.
class CuratedItem {
  const CuratedItem({
    required this.id,
    required this.kind,
    required this.title,
    this.description = '',
    this.emoji = '',
    this.links = const <CuratedLink>[],
    this.ytId = '',
    this.ytHandle = '',
    this.createdAt,
    this.updatedAt,
  });

  /// Khoá Firestore (`i4u_curated/{id}`) — cũng là khoá ẩn/đã xem ở máy.
  final String id;
  final CuratedKind kind;
  final String title;
  final String description;
  final String emoji;

  /// Chỉ dùng cho [CuratedKind.webCollection].
  final List<CuratedLink> links;

  /// `UC…` (kênh) hoặc `PL…` (playlist). Rỗng với thư mục web.
  final String ytId;

  /// `@handle` của kênh (chỉ để hiển thị).
  final String ytHandle;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isYouTube =>
      kind == CuratedKind.ytChannel || kind == CuratedKind.ytPlaylist;

  /// Link mở trên YouTube (trình duyệt) — dùng khi cần thoát ra ngoài.
  String get youtubeUrl {
    switch (kind) {
      case CuratedKind.ytChannel:
        return 'https://www.youtube.com/channel/$ytId';
      case CuratedKind.ytPlaylist:
        return 'https://www.youtube.com/playlist?list=$ytId';
      case CuratedKind.webCollection:
        return '';
    }
  }

  /// Mục hợp lệ để hiển thị (dữ liệu hỏng/thiếu thì bỏ, không đoán).
  bool get isValid {
    if (id.trim().isEmpty || title.trim().isEmpty) return false;
    switch (kind) {
      case CuratedKind.webCollection:
        return links.isNotEmpty;
      case CuratedKind.ytChannel:
        return isYtChannelId(ytId);
      case CuratedKind.ytPlaylist:
        return isYtPlaylistId(ytId);
    }
  }

  /// Id dùng trong Tab Web — tiền tố riêng để không đụng preset/nhóm người dùng.
  static const String webCollectionIdPrefix = 'curated-';

  WebCollection toWebCollection() => WebCollection(
        id: '$webCollectionIdPrefix$id',
        title: title,
        description: description,
        emoji: emoji.trim().isEmpty ? '📚' : emoji.trim(),
        isPreset: true, // chỉ đọc ở máy người dùng
        links: [
          for (var i = 0; i < links.length; i++)
            WebCollectionLink(
              id: '$webCollectionIdPrefix$id-$i',
              title: links[i].title,
              url: links[i].url,
              note: links[i].note,
            ),
        ],
      );

  CuratedItem copyWith({
    String? id,
    String? title,
    String? description,
    String? emoji,
    List<CuratedLink>? links,
    String? ytId,
    String? ytHandle,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      CuratedItem(
        id: id ?? this.id,
        kind: kind,
        title: title ?? this.title,
        description: description ?? this.description,
        emoji: emoji ?? this.emoji,
        links: links ?? this.links,
        ytId: ytId ?? this.ytId,
        ytHandle: ytHandle ?? this.ytHandle,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// Fields ghi lên Firestore (đã là Dart thường — transport tự encode).
  Map<String, dynamic> toFields() => <String, dynamic>{
        'kind': kind.wire,
        'title': title.trim(),
        'description': description.trim(),
        'emoji': emoji.trim(),
        if (kind == CuratedKind.webCollection)
          'links': links.map((l) => l.toJson()).toList(),
        if (isYouTube) 'ytId': ytId.trim(),
        if (kind == CuratedKind.ytChannel && ytHandle.trim().isNotEmpty)
          'ytHandle': ytHandle.trim(),
      };

  /// Đọc từ fields Firestore đã decode. Trả `null` khi dữ liệu không dùng được.
  static CuratedItem? fromFields(String id, Map<String, dynamic> f) {
    final kind = CuratedKind.fromWire(f['kind']?.toString());
    if (kind == null) return null;
    final rawLinks = f['links'];
    final item = CuratedItem(
      id: id,
      kind: kind,
      title: (f['title'] ?? '').toString().trim(),
      description: (f['description'] ?? '').toString().trim(),
      emoji: (f['emoji'] ?? '').toString().trim(),
      links: rawLinks is List
          ? rawLinks.map(CuratedLink.fromJson).whereType<CuratedLink>().toList()
          : const <CuratedLink>[],
      ytId: (f['ytId'] ?? '').toString().trim(),
      ytHandle: (f['ytHandle'] ?? '').toString().trim(),
      createdAt: _readTime(f['createdAt']),
      updatedAt: _readTime(f['updatedAt']),
    );
    return item.isValid ? item : null;
  }

  /// JSON cho cache ở máy (khác Firestore: thời gian là chuỗi ISO).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        ...toFields(),
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };

  static CuratedItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final id = (map['id'] ?? '').toString();
    return fromFields(id, map);
  }

  static DateTime? _readTime(Object? v) {
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v);
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    // cloud_firestore Timestamp (nếu sau này đi qua plugin) có toDate().
    try {
      final dynamic d = v;
      final dynamic out = d?.toDate();
      if (out is DateTime) return out;
    } on Object {
      // bỏ qua
    }
    return null;
  }
}

// ─── Hàm thuần đọc ô nhập của quản trị viên ──────────────────────────

final RegExp _kChannelId = RegExp(r'^UC[A-Za-z0-9_-]{22}$');
final RegExp _kPlaylistId = RegExp(r'^(PL|OL|UU|FL|LL)[A-Za-z0-9_-]{10,40}$');

bool isYtChannelId(String id) => _kChannelId.hasMatch(id.trim());
bool isYtPlaylistId(String id) => _kPlaylistId.hasMatch(id.trim());

bool isHttpUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.contains('.');
}

String hostOf(String url) {
  final host = Uri.tryParse(url.trim())?.host ?? '';
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// Lấy ID playlist từ link (`…/playlist?list=PL…`, `watch?v=…&list=PL…`) hoặc
/// ID trần. Không nhận mix tự sinh (`RD…`) vì YouTube đổi nội dung theo người xem.
String? parseYtPlaylistInput(String input) {
  final raw = input.trim();
  if (raw.isEmpty) return null;
  if (isYtPlaylistId(raw)) return raw;
  final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
  final list = uri?.queryParameters['list']?.trim();
  if (list != null && isYtPlaylistId(list)) return list;
  return null;
}

/// Đọc ô "danh sách link" của thư mục web — MỖI DÒNG MỘT LINK:
///
///   `https://suttacentral.net`
///   `SuttaCentral | https://suttacentral.net`
///   `SuttaCentral | https://suttacentral.net | Kinh tạng đa ngôn ngữ`
///
/// Dòng không có URL hợp lệ được trả trong [CuratedLinksParse.rejected] để UI
/// báo lại cho quản trị viên (không âm thầm bỏ). Link trùng chỉ giữ một.
CuratedLinksParse parseCuratedLinksText(String text) {
  final links = <CuratedLink>[];
  final rejected = <String>[];
  final seen = <String>{};
  for (final rawLine in text.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final parts = line.split('|').map((p) => p.trim()).toList();
    // Ưu tiên phần có scheme rõ ràng; chỉ khi không có mới coi `domain.tld`
    // là URL (tên hiển thị như "suttacentral.net" không bị nhận nhầm).
    var urlIndex = parts.indexWhere(
        (p) => (p.startsWith('http://') || p.startsWith('https://')) && isHttpUrl(p));
    if (urlIndex < 0) {
      urlIndex = parts.indexWhere((p) => isHttpUrl(_withScheme(p)));
    }
    if (urlIndex < 0) {
      rejected.add(line);
      continue;
    }
    final url = _withScheme(parts[urlIndex]);
    if (!seen.add(url.toLowerCase())) continue;
    final title = urlIndex > 0 ? parts.sublist(0, urlIndex).join(' | ') : '';
    final note =
        urlIndex + 1 < parts.length ? parts.sublist(urlIndex + 1).join(' | ') : '';
    links.add(CuratedLink(
      title: title.isEmpty ? hostOf(url) : title,
      url: url,
      note: note,
    ));
  }
  return CuratedLinksParse(links, rejected);
}

/// Ngược của [parseCuratedLinksText] — để sửa lại mục đã đăng.
String formatCuratedLinksText(List<CuratedLink> links) => links.map((l) {
      final parts = <String>[l.title, l.url, if (l.note.isNotEmpty) l.note];
      return parts.join(' | ');
    }).join('\n');

String _withScheme(String s) {
  final t = s.trim();
  if (t.startsWith('http://') || t.startsWith('https://')) return t;
  // `example.com/path` (có dấu chấm, không khoảng trắng) ⇒ coi là https.
  if (t.contains('.') && !t.contains(' ') && !t.startsWith('@')) {
    return 'https://$t';
  }
  return t;
}

class CuratedLinksParse {
  const CuratedLinksParse(this.links, this.rejected);
  final List<CuratedLink> links;
  final List<String> rejected;
}
