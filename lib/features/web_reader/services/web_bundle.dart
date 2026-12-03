// lib/features/web_reader/services/web_bundle.dart
//
// PLAN-064 — Offline Web Bundle (OWB).
//
// Một bundle là **ZIP chuẩn** (đuôi `.i4ubnd`, hoặc `.zip` có manifest bên
// trong), bên trong là folder các file web (HTML/CSS/JS/ảnh) + `manifest.json`
// ở gốc. App import/tải gói → `WebBundleStore` giải nén + verify checksum →
// lưu vào app documents `in4up_web_bundles/<id>/` → Web Reader render qua
// local HTTP server (xem web_bundle_server.dart).
//
// Quy ước checksum (mô phỏng GLIB-001 / ADR-0036 D1):
//  - `sha256` TRONG manifest = hash toàn bộ payload (tất cả file web, sort
//    theo path) — bất biến theo cách nén ZIP.
//  - `files[<path>].sha256` = hash từng file — verify khi giải nén.
//
// Thuần Dart + `archive`/`crypto` (đã có trong pubspec) cho phần parse/verify;
// phần IO (dart:io) tách ra để unit test dùng temp dir được.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Schema version của manifest — tăng khi đổi format không tương thích ngược.
const int kWebBundleSchemaVersion = 1;

/// Đuôi gói đề xuất (nội dung vẫn là ZIP chuẩn).
const String kWebBundleExtension = '.i4ubnd';

/// Tên entry manifest bắt buộc ở gốc ZIP.
const String kWebBundleManifestEntry = 'manifest.json';

/// Thư mục con bền vững trong app documents.
const String kWebBundleStorageFolder = 'in4up_web_bundles';

/// Giới hạn phòng thủ khi giải nén (chống zip bomb / tệp lỗi).
const int kWebBundleMaxEntries = 5000;
const int kWebBundleMaxManifestBytes = 256 * 1024;
const int kWebBundleMaxZipBytes = 500 * 1024 * 1024;

/// Mô hình manifest của một web bundle.
class WebBundleManifest {
  const WebBundleManifest({
    required this.schema,
    required this.id,
    required this.title,
    required this.entry,
    required this.version,
    required this.updatedAt,
    required this.sourceUrl,
    required this.sha256,
    required this.files,
  });

  final int schema;
  final String id;
  final String title;

  /// Trang đầu (path tương đối trong bundle, ví dụ `index.html`).
  final String entry;

  final String version;
  final String updatedAt;
  final String sourceUrl;

  /// Hash toàn bộ payload (sort theo path).
  final String sha256;

  /// `path → sha256` của từng file web.
  final Map<String, String> files;

  WebBundleManifest copyWith({
    int? schema,
    String? id,
    String? title,
    String? entry,
    String? version,
    String? updatedAt,
    String? sourceUrl,
    String? sha256,
    Map<String, String>? files,
  }) {
    return WebBundleManifest(
      schema: schema ?? this.schema,
      id: id ?? this.id,
      title: title ?? this.title,
      entry: entry ?? this.entry,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sha256: sha256 ?? this.sha256,
      files: files ?? this.files,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schema': schema,
        'id': id,
        'title': title,
        'entry': entry,
        'version': version,
        'updatedAt': updatedAt,
        'sourceUrl': sourceUrl,
        'sha256': sha256,
        'files': files.entries
            .map((e) => MapEntry<String, dynamic>(
                e.key, <String, dynamic>{'path': e.key, 'sha256': e.value}))
            .toList(),
      };

  factory WebBundleManifest.fromJson(Map<String, dynamic> json) {
    final filesRaw = json['files'];
    final files = <String, String>{};
    if (filesRaw is List) {
      for (final item in filesRaw) {
        if (item is Map) {
          final path = (item['path'] ?? '').toString();
          final hash = (item['sha256'] ?? '').toString();
          if (path.isNotEmpty && hash.isNotEmpty) files[path] = hash;
        }
      }
    }
    return WebBundleManifest(
      schema: (json['schema'] as num?)?.toInt() ?? 0,
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      entry: (json['entry'] ?? '').toString(),
      version: (json['version'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      sourceUrl: (json['sourceUrl'] ?? '').toString(),
      sha256: (json['sha256'] ?? '').toString(),
      files: files,
    );
  }

  factory WebBundleManifest.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('web-bundle-manifest-not-object');
    }
    return WebBundleManifest.fromJson(
        decoded.cast<String, dynamic>());
  }

  /// Kiểm tra sơ bộ. Trả về danh sách mã lỗi (rỗng = hợp lệ).
  List<String> validate() {
    final errors = <String>[];
    if (schema != kWebBundleSchemaVersion) {
      errors.add('schema-version:$schema');
    }
    if (id.trim().isEmpty) errors.add('id-empty');
    if (title.trim().isEmpty) errors.add('title-empty');
    if (entry.trim().isEmpty) errors.add('entry-empty');
    if (version.trim().isEmpty) errors.add('version-empty');
    if (sha256.trim().isEmpty) errors.add('sha256-empty');
    if (files.isEmpty) errors.add('files-empty');
    if (!files.containsKey(entry)) errors.add('entry-not-in-files');
    for (final path in files.keys) {
      if (path.contains('..') || path.startsWith('/') ||
          path.contains('\\')) {
        errors.add('file-unsafe:$path');
      }
    }
    return errors;
  }
}

/// Thông tin một bundle đã install trên máy.
class WebBundleInfo {
  const WebBundleInfo({
    required this.manifest,
    required this.directory,
  });

  final WebBundleManifest manifest;

  /// Thư mục chứa các file web (bên trong app documents).
  final String directory;

  String get id => manifest.id;
  String get title => manifest.title;
  String get version => manifest.version;
  String get entry => manifest.entry;
  String get sourceUrl => manifest.sourceUrl;
  DateTime? get updatedAt => DateTime.tryParse(manifest.updatedAt);

  String get displayVersion => version.trim().isEmpty ? '—' : version;
}

class WebBundleStore {
  WebBundleStore._();

  static final WebBundleStore instance = WebBundleStore._();

  /// Thư mục gốc lưu các bundle (app documents/in4up_web_bundles).
  Future<Directory> bundlesRoot() async {
    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path,
          kWebBundleStorageFolder),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Đọc manifest từ một thư mục bundle đã giải nén.
  static WebBundleManifest readManifestFromDir(String directory) {
    final file = File(p.join(directory, kWebBundleManifestEntry));
    if (!file.existsSync()) {
      throw const FormatException('web-bundle-manifest-missing');
    }
    final raw = file.readAsStringSync();
    if (raw.length > kWebBundleMaxManifestBytes) {
      throw const FormatException('web-bundle-manifest-too-large');
    }
    return WebBundleManifest.fromJsonString(raw);
  }

  /// Danh sách các bundle đã install (có manifest hợp lệ).
  Future<List<WebBundleInfo>> listBundles() async {
    final root = await bundlesRoot();
    final result = <WebBundleInfo>[];
    for (final entry in root.listSync()) {
      if (entry is! Directory) continue;
      try {
        final manifest = readManifestFromDir(entry.path);
        if (manifest.validate().isEmpty) {
          result.add(WebBundleInfo(manifest: manifest, directory: entry.path));
        }
      } catch (_) {
        // Thư mục không phải bundle (hoặc manifest hỏng) — bỏ qua.
      }
    }
    result.sort((a, b) => b.manifest.updatedAt.compareTo(a.manifest.updatedAt));
    return result;
  }

  /// Tìm bundle theo id.
  Future<WebBundleInfo?> findBundle(String id) async {
    final root = await bundlesRoot();
    final dir = Directory(p.join(root.path, id));
    if (!dir.existsSync()) return null;
    try {
      final manifest = readManifestFromDir(dir.path);
      if (manifest.validate().isNotEmpty) return null;
      return WebBundleInfo(manifest: manifest, directory: dir.path);
    } catch (_) {
      return null;
    }
  }

  /// Xoá bundle (cả thư mục + file zip gốc nếu có).
  Future<void> deleteBundle(WebBundleInfo bundle) async {
    final dir = Directory(bundle.directory);
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }

  /// Import một gói từ file ZIP (`.i4ubnd` / `.zip` có manifest).
  ///
  /// Giải nén → verify manifest + per-file sha256 + payload sha256 → lưu vào
  /// `in4up_web_bundles/<id>/` (atomic swap nếu đã có bản cũ).
  ///
  /// Ném [FormatException] khi gói không hợp lệ.
  Future<WebBundleInfo> installFromZip(File zipFile) async {
    final bytes = await _readZipBytes(zipFile);
    final archive = _decode(bytes);

    if (archive.files.length > kWebBundleMaxEntries) {
      throw const FormatException('web-bundle-entry-too-many');
    }

    final manifestFile = _findManifest(archive);
    final manifestRaw = manifestFile.content as List<int>;
    if (manifestRaw.length > kWebBundleMaxManifestBytes) {
      throw const FormatException('web-bundle-manifest-too-large');
    }
    final manifest = WebBundleManifest.fromJsonString(
        utf8.decode(manifestRaw));

    final manifestErrors = manifest.validate();
    if (manifestErrors.isNotEmpty) {
      throw FormatException('web-bundle-manifest-invalid:'
          '${manifestErrors.join(',')}');
    }

    // Giải nén vào temp dir để verify trước khi swap.
    final root = await bundlesRoot();
    final staging = Directory(p.join(root.path, '.staging', manifest.id));
    if (staging.existsSync()) {
      await staging.delete(recursive: true);
    }
    await staging.create(recursive: true);

    final extracted = <String>[];
    try {
      for (final file in archive.files) {
        if (!file.isFile) continue;
        final name = file.name;
        if (name == kWebBundleManifestEntry) continue;
        _assertSafeEntryName(name);
        final content = file.content as List<int>;
        final target = File(p.join(staging.path, name));
        await target.parent.create(recursive: true);
        await target.writeAsBytes(content, flush: true);
        extracted.add(name);
      }

      if (extracted.isEmpty) {
        throw const FormatException('web-bundle-empty');
      }

      // Verify per-file sha256 + payload sha256.
      final actualPayload = _hashPayload(staging.path, extracted);
      if (actualPayload != manifest.sha256) {
        throw const FormatException('web-bundle-payload-mismatch');
      }
      for (final name in extracted) {
        final declared = manifest.files[name];
        if (declared == null) {
          throw FormatException('web-bundle-file-not-declared:$name');
        }
        final fileHash = _hashFile(File(p.join(staging.path, name)));
        if (fileHash != declared) {
          throw FormatException('web-bundle-file-mismatch:$name');
        }
      }

      // Atomic swap: <id>.new → <id>, đẩy bản cũ sang <id>.old.
      final finalDir = Directory(p.join(root.path, manifest.id));
      final newDir = Directory(p.join(root.path, '${manifest.id}.new'));
      final oldDir = Directory(p.join(root.path, '${manifest.id}.old'));
      if (newDir.existsSync()) {
        await newDir.delete(recursive: true);
      }
      await staging.rename(newDir.path);
      if (finalDir.existsSync()) {
        if (oldDir.existsSync()) {
          await oldDir.delete(recursive: true);
        }
        await finalDir.rename(oldDir.path);
      }
      await newDir.rename(finalDir.path);
      if (oldDir.existsSync()) {
        await oldDir.delete(recursive: true);
      }

      return WebBundleInfo(manifest: manifest, directory: finalDir.path);
    } catch (e) {
      // Cleanup staging khi thất bại.
      try {
        if (staging.existsSync()) {
          await staging.delete(recursive: true);
        }
      } catch (_) {}
      rethrow;
    }
  }

  Future<List<int>> _readZipBytes(File zipFile) async {
    final length = await zipFile.length();
    if (length > kWebBundleMaxZipBytes) {
      throw const FormatException('web-bundle-zip-too-large');
    }
    return zipFile.readAsBytes();
  }

  static Archive _decode(List<int> zipBytes) {
    try {
      return ZipDecoder().decodeBytes(zipBytes);
    } on Object {
      throw const FormatException('web-bundle-corrupt-zip');
    }
  }

  static ArchiveFile _findManifest(Archive archive) {
    for (final file in archive.files) {
      if (file.isFile && file.name == kWebBundleManifestEntry) return file;
    }
    throw const FormatException('web-bundle-manifest-missing');
  }

  static void _assertSafeEntryName(String name) {
    if (name.isEmpty || name.contains('..') || name.startsWith('/') ||
        name.contains('\\')) {
      throw FormatException('web-bundle-entry-unsafe:$name');
    }
  }

  /// Hash payload: sort theo path, mỗi file `path\nsize\n` + bytes.
  /// Khớp với tool/chm_to_bundle.py để verify được từ hai phía.
  static String _hashPayload(String stagingDir, List<String> names) {
    final sorted = names.toList()..sort();
    final sink = _DigestSink();
    final input = sha256.startChunkedConversion(sink);
    for (final name in sorted) {
      final bytes = File(p.join(stagingDir, name)).readAsBytesSync();
      input..add(utf8.encode('$name\n${bytes.length}\n'))..add(bytes);
    }
    input.close();
    return sink.value!.toString();
  }

  static String _hashFile(File file) {
    final sink = _DigestSink();
    final input = sha256.startChunkedConversion(sink);
    input.add(file.readAsBytesSync());
    input.close();
    return sink.value!.toString();
  }
}

/// Sink nhỏ bắt Digest từ chunked conversion của crypto (mẫu trong pack_file).
class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
