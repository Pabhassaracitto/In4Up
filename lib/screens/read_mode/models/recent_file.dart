// lib/screens/read_mode/models/recent_file.dart

import 'dart:convert';

import 'package:crypto/crypto.dart';

enum RecentFileType { localText, localPdf, cloud, localEpub }

class RecentFile {
  final String id;
  final String title;
  final String? subtitle;
  final RecentFileType type;
  final String? localPath;
  final String? cloudId;
  final String? category;
  final DateTime lastOpened;
  final int totalLines;
  final int lastReadLine;
  final String? thumbnailEmoji;

  const RecentFile({
    required this.id,
    required this.title,
    this.subtitle,
    required this.type,
    this.localPath,
    this.cloudId,
    this.category,
    required this.lastOpened,
    this.totalLines = 0,
    this.lastReadLine = 0,
    this.thumbnailEmoji,
  });

  // ── Computed getters ────────────────────────────────────────
  double get readProgress =>
      totalLines > 0 ? (lastReadLine / totalLines).clamp(0.0, 1.0) : 0.0;

  bool get isNew => lastReadLine == 0 && totalLines == 0;

  bool get isCompleted => totalLines > 0 && lastReadLine >= totalLines - 1;

  bool get isInProgress => !isNew && !isCompleted;

  String get progressText {
    if (totalLines == 0) return 'Chưa đọc';
    if (lastReadLine == 0) return 'Mới thêm';
    if (isCompleted) return 'Đã đọc xong ✓';
    // EPUB chảy theo cỡ chữ nên không có số dòng cố định: ghi phần trăm.
    if (type == RecentFileType.localEpub) {
      return '${(readProgress * 100).round()}%';
    }
    return 'Dòng $lastReadLine / $totalLines';
  }

  String get typeLabel {
    switch (type) {
      case RecentFileType.localPdf:
        return 'PDF';
      case RecentFileType.localEpub:
        return 'EPUB';
      case RecentFileType.cloud:
        return 'Cloud';
      case RecentFileType.localText:
        return 'Văn bản';
    }
  }

  String get typeEmoji {
    switch (type) {
      case RecentFileType.localPdf:
        return '📄';
      case RecentFileType.localEpub:
        return '📖';
      case RecentFileType.cloud:
        return '☁️';
      case RecentFileType.localText:
        return '📝';
    }
  }

  // ── Serialization ───────────────────────────────────────────
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'type': type.name,
        'localPath': localPath,
        'cloudId': cloudId,
        'category': category,
        'lastOpened': lastOpened.toIso8601String(),
        'totalLines': totalLines,
        'lastReadLine': lastReadLine,
        'thumbnailEmoji': thumbnailEmoji,
      };

  factory RecentFile.fromJson(Map<String, dynamic> json) {
    return RecentFile(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Không có tên',
      subtitle: json['subtitle'] as String?,
      type: RecentFileType.values.firstWhere(
        (e) => e.name == (json['type'] as String? ?? ''),
        orElse: () => RecentFileType.localText,
      ),
      localPath: json['localPath'] as String?,
      cloudId: json['cloudId'] as String?,
      category: json['category'] as String?,
      lastOpened: DateTime.tryParse(json['lastOpened'] as String? ?? '') ??
          DateTime.now(),
      totalLines: json['totalLines'] as int? ?? 0,
      lastReadLine: json['lastReadLine'] as int? ?? 0,
      thumbnailEmoji: json['thumbnailEmoji'] as String?,
    );
  }

  // ── CopyWith ────────────────────────────────────────────────
  RecentFile copyWith({
    String? title,
    String? subtitle,
    String? localPath,
    int? lastReadLine,
    int? totalLines,
    DateTime? lastOpened,
    String? thumbnailEmoji,
  }) =>
      RecentFile(
        id: id,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        type: type,
        localPath: localPath ?? this.localPath,
        cloudId: cloudId,
        category: category,
        lastOpened: lastOpened ?? this.lastOpened,
        totalLines: totalLines ?? this.totalLines,
        lastReadLine: lastReadLine ?? this.lastReadLine,
        thumbnailEmoji: thumbnailEmoji ?? this.thumbnailEmoji,
      );

  // ── Factory helpers ──────────────────────────────────────────

  /// Từ file text local (.txt / .lrc / .srt)
  factory RecentFile.fromLocalText(String path) {
    final normalizedPath = path.replaceAll("\\", "/");
    final name = normalizedPath.split('/').last;
    final title =
        name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
    return RecentFile(
      id: 'local_${md5.convert(utf8.encode(normalizedPath.toLowerCase())).toString().substring(0, 12)}',
      title: title,
      subtitle: normalizedPath,
      type: RecentFileType.localText,
      localPath: normalizedPath,
      lastOpened: DateTime.now(),
      thumbnailEmoji: '📝',
    );
  }

  /// Từ file PDF local
  factory RecentFile.fromLocalPdf(String path) {
    final normalizedPath = path.replaceAll("\\", "/");
    final name = normalizedPath.split('/').last;
    final title =
        name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
    return RecentFile(
      id: 'pdf_${md5.convert(utf8.encode(normalizedPath.toLowerCase())).toString().substring(0, 12)}',
      title: title,
      subtitle: normalizedPath,
      type: RecentFileType.localPdf,
      localPath: normalizedPath,
      lastOpened: DateTime.now(),
      thumbnailEmoji: '📄',
    );
  }

  /// Từ sách EPUB local. [title]/[author] lấy từ siêu dữ liệu của sách.
  factory RecentFile.fromLocalEpub(
    String path, {
    String? title,
    String? author,
  }) {
    final normalizedPath = path.replaceAll("\\", "/");
    final name = normalizedPath.split('/').last;
    return RecentFile(
      id: 'epub_${md5.convert(utf8.encode(normalizedPath.toLowerCase())).toString().substring(0, 12)}',
      title: title ??
          (name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name),
      subtitle: author ?? normalizedPath,
      type: RecentFileType.localEpub,
      localPath: normalizedPath,
      lastOpened: DateTime.now(),
      thumbnailEmoji: '📖',
    );
  }

  /// Từ Cloud (TextLibraryEntry)
  factory RecentFile.fromCloud({
    required String id,
    required String title,
    String? category,
    int totalLines = 0,
  }) =>
      RecentFile(
        id: 'cloud_$id',
        title: title,
        subtitle: category,
        type: RecentFileType.cloud,
        cloudId: id,
        category: category,
        lastOpened: DateTime.now(),
        totalLines: totalLines,
        thumbnailEmoji: '☁️',
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is RecentFile && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'RecentFile($id, $title, ${type.name})';
}
