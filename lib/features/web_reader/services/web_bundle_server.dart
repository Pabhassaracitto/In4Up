// lib/features/web_reader/services/web_bundle_server.dart
//
// PLAN-064 — Local HTTP server phục vụ một web bundle.
//
// Sau khi bundle được giải nén vào app documents, Web Reader khởi động
// HttpServer **chỉ bind `127.0.0.1`** (không mở ra mạng), phục vụ đúng
// thư mục bundle. WebView load `http://127.0.0.1:<port>/<entry>` — link
// tương đối, frame, ảnh, CSS hoạt động đúng trên mọi nền tảng.
//
// Bảo mật:
//  - Chỉ bind loopback.
//  - Giải mã URL, chặn path traversal (`..`), chỉ phục vụ trong root.
//  - Content-Type theo đuôi; directory request → serve index.html (hoặc
//    entry theo manifest).
//  - Chặn request phương pháp khác GET/HEAD.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'web_bundle.dart';

class WebBundleServerException implements Exception {
  const WebBundleServerException(this.message);
  final String message;
  @override
  String toString() => message;
}

class WebBundleServer {
  WebBundleServer._(this._server, this._root, this._port);

  final HttpServer _server;
  final String _root;
  final int _port;

  /// Khởi động server phục vụ thư mục bundle.
  ///
  /// [root] là thư mục chứa các file web + manifest.json. [entry] là
  /// trang đầu (đã có trong manifest — truyền vào để resolve directory).
  static Future<WebBundleServer> start({
    required String root,
    required String entry,
  }) async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    final instance = WebBundleServer._(server, root, server.port);
    server.listen(instance._handleRequest, onError: (Object error) {
      // Một request lỗi không nên sập server.
      // ignore: avoid_print
      print('[WebBundleServer] request error: $error');
    });
    return instance;
  }

  int get port => _port;

  /// URL cơ sở cho WebView load.
  String get baseUrl => 'http://127.0.0.1:$_port/';

  /// URL của trang đầu.
  String entryUrl(String entry) => '$baseUrl${_encodePath(entry)}';

  Future<void> stop() async {
    await _server.close(force: true);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.method != 'GET' && request.method != 'HEAD') {
        response
          ..statusCode = HttpStatus.methodNotAllowed
          ..headers.contentType = const ContentType.text.plainCharsetUtf8;
        await response.close();
        return;
      }

      final rawPath = request.uri.path;
      final decoded = _decodePath(rawPath);
      if (decoded == null) {
        await _send(response, HttpStatus.badRequest, 'bad-path',
            contentType: ContentType.text.plainCharsetUtf8);
        return;
      }

      final target = p.normalize(p.join(_root, decoded));
      final normalizedRoot = p.normalize(_root);
      if (!target.startsWith(normalizedRoot)) {
        await _send(response, HttpStatus.forbidden, 'forbidden',
            contentType: ContentType.text.plainCharsetUtf8);
        return;
      }

      final file = File(target);
      if (await file.isFile()) {
        await _sendFile(response, file, decoded, headOnly: request.method == 'HEAD');
        return;
      }

      // Directory (hoặc root) → serve entry (index.html hoặc manifest.entry).
      final indexFile = File(p.join(target, 'index.html'));
      if (await indexFile.isFile()) {
        await _sendFile(response, indexFile, 'index.html',
            headOnly: request.method == 'HEAD');
        return;
      }

      // Root đặc biệt: serve trang đầu của bundle.
      if (p.normalize(target) == normalizedRoot) {
        final entryFile = File(p.join(_root, entry));
        if (await entryFile.isFile()) {
          await _sendFile(response, entryFile, entry,
              headOnly: request.method == 'HEAD');
          return;
        }
      }

      await _send(response, HttpStatus.notFound, 'not-found',
          contentType: ContentType.text.plainCharsetUtf8);
    } catch (e) {
      if (!response.isClosed) {
        await _send(response, HttpStatus.internalServerError, 'server-error',
            contentType: ContentType.text.plainCharsetUtf8);
      }
    }
  }

  Future<void> _sendFile(
    HttpResponse response,
    File file,
    String relativePath, {
    bool headOnly = false,
  }) async {
    final bytes = await file.readAsBytes();
    response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = _contentTypeFor(relativePath)
      ..headers.setContentLength(bytes.length)
      ..headers.setHeader('Cache-Control', 'no-store');
    if (headOnly) {
      await response.close();
      return;
    }
    await response.add(bytes);
    await response.close();
  }

  Future<void> _send(
    HttpResponse response,
    int status,
    String body, {
    ContentType contentType = const ContentType.text.plain,
  }) async {
    response
      ..statusCode = status
      ..headers.contentType = contentType;
    await response.add(utf8.encode(body));
    await response.close();
  }

  static String? _decodePath(String rawPath) {
    try {
      return Uri.decodeFull(rawPath);
    } catch (_) {
      return null;
    }
  }

  static String _encodePath(String path) {
    final encoded = Uri(path: path).toRawPath;
    return encoded.startsWith('/') ? encoded : '/$encoded';
  }

  static ContentType _contentTypeFor(String path) {
    final ext = p.extension(path).toLowerCase();
    return switch (ext) {
      '.html' || '.htm' => const ContentType.text.html,
      '.css' => const ContentType(
          'text', 'css', charset: 'utf-8'),
      '.js' => const ContentType.text.javascript,
      '.json' => const ContentType.application.json,
      '.svg' => const ContentType('image', 'svg+xml'),
      '.png' => const ContentType('image', 'png'),
      '.jpg' || '.jpeg' => const ContentType('image', 'jpeg'),
      '.gif' => const ContentType('image', 'gif'),
      '.webp' => const ContentType('image', 'webp'),
      '.ico' => const ContentType('image', 'x-icon'),
      '.woff' => const ContentType('font', 'woff'),
      '.woff2' => const ContentType('font', 'woff2'),
      '.ttf' => const ContentType('font', 'ttf'),
      '.otf' => const ContentType('font', 'otf'),
      '.mp4' => const ContentType('video', 'mp4'),
      '.webm' => const ContentType('video', 'webm'),
      '.mp3' => const ContentType.audio.mpeg,
      '.ogg' => const ContentType.audio.ogg,
      '.pdf' => const ContentType.application.pdf,
      '.txt' => const ContentType.text.plainCharsetUtf8,
      _ => const ContentType.text.plainCharsetUtf8,
    };
  }
}
