// lib/features/epub_reader/services/epub_loader.dart
//
// READER-EPUB-001 — Mở sách, đọc từng chương và từng ảnh.
//
// Mọi việc nặng (đọc đĩa, giải nén, phân tích) chạy trong isolate nền. Lỗi trả
// về luôn là [EpubException] với một [EpubIssue]; không ghi tên sách hay nội
// dung vào log.

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:html/dom.dart' as dom;

import '../epub_models.dart';
import 'epub_archive.dart';
import 'epub_markup.dart';

/// Thuật toán che phông chữ (không phải DRM nội dung). Trình đọc không dùng
/// phông của sách nên bỏ qua an toàn.
const Set<String> _fontObfuscation = <String>{
  'http://www.idpf.org/2008/embedding',
  'http://ns.adobe.com/pdf/enc#rc',
};

class EpubLoader {
  const EpubLoader({this.inBackground = true});

  static EpubLoader _instance = const EpubLoader();

  /// Bộ nạp dùng chung cho cổng nhập và màn đọc.
  static EpubLoader get instance => _instance;

  /// `testWidgets` chạy đồng hồ giả nên không đợi được isolate thật.
  @visibleForTesting
  static set instance(EpubLoader loader) => _instance = loader;

  final bool inBackground;

  Future<EpubBook> open(String path) => _run(() => openEpubSync(path));

  Future<EpubChapterContent> loadChapter(EpubBook book, int index) =>
      _run(() => loadEpubChapterSync(book, index));

  Future<Uint8List> loadImage(EpubBook book, String path) => _run(
        () => EpubArchive.ofBook(book)
            .readSync(path, maxBytes: EpubLimits.maxImageBytes),
      );

  Future<T> _run<T>(T Function() task) async {
    try {
      return inBackground ? await Isolate.run(task) : task();
    } on EpubException {
      rethrow;
    } catch (_) {
      // Lỗi ngoài dự kiến khi phân tích một tệp lạ: coi như tệp hỏng, không để
      // chi tiết (có thể chứa nội dung sách) lọt ra ngoài.
      throw const EpubException(EpubIssue.corrupt);
    }
  }
}

EpubBook openEpubSync(String path) {
  final archive = EpubArchive.openSync(path);
  if (!archive.has('META-INF/container.xml')) {
    throw EpubException(
      archive.has('mimetype') ? EpubIssue.corrupt : EpubIssue.notEpub,
    );
  }
  _rejectDrm(archive);

  final opfPath = _packagePath(archive);
  final package = _parse(archive, opfPath).toList();

  final manifest = <String, ({String path, String type, String properties})>{};
  for (final item in package.where((e) => localNameOf(e) == 'item')) {
    final id = attributeOf(item, 'id');
    final href = attributeOf(item, 'href');
    if (id == null || href == null) continue;
    final target = resolveEpubHref(opfPath, href);
    if (target == null || !archive.has(target.path)) continue;
    manifest[id] = (
      path: target.path,
      type: (attributeOf(item, 'media-type') ?? '').toLowerCase().trim(),
      properties: attributeOf(item, 'properties') ?? '',
    );
  }

  final order = <String>{};
  for (final item in package.where((e) => localNameOf(e) == 'itemref')) {
    final entry = manifest[attributeOf(item, 'idref')];
    if (entry != null && _isReadableDocument(entry.path, entry.type)) {
      order.add(entry.path);
    }
  }
  final spine = order.toList();
  if (spine.isEmpty) throw const EpubException(EpubIssue.noReadableContent);

  final toc = _readToc(archive, manifest.values, spine);
  final titles = <int, String>{};
  for (final entry in toc) {
    titles.putIfAbsent(entry.chapterIndex, () => entry.title);
  }

  String? metadata(String name) {
    for (final element in package) {
      if ((element.localName ?? '').toLowerCase() != 'dc:$name') continue;
      final text = _clip(collapseWhitespace(element.text));
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  return EpubBook(
    filePath: path,
    fileLength: archive.length,
    fingerprint: archive.fingerprint,
    entries: archive.entries,
    title: metadata('title'),
    author: metadata('creator'),
    chapters: <EpubChapterRef>[
      for (var i = 0; i < spine.length; i++)
        EpubChapterRef(path: spine[i], title: titles[i]),
    ],
    toc: toc,
  );
}

EpubChapterContent loadEpubChapterSync(EpubBook book, int index) {
  final path = book.chapters[index].path;
  final bytes = EpubArchive.ofBook(book)
      .readSync(path, maxBytes: EpubLimits.maxChapterBytes);
  return buildEpubChapter(
    source: decodeEpubText(bytes),
    chapterPath: path,
    hasEntry: book.entries.containsKey,
  );
}

Iterable<dom.Element> _parse(EpubArchive archive, String path) {
  final bytes = archive.readSync(path, maxBytes: EpubLimits.maxPackageBytes);
  return descendantsOf(parseEpubMarkup(decodeEpubText(bytes)));
}

String _packagePath(EpubArchive archive) {
  String? fallback;
  for (final element in _parse(archive, 'META-INF/container.xml')) {
    if (localNameOf(element) != 'rootfile') continue;
    final target =
        resolveEpubHref('', attributeOf(element, 'full-path') ?? '');
    if (target == null || !archive.has(target.path)) continue;
    final type = (attributeOf(element, 'media-type') ?? '').toLowerCase();
    if (type == 'application/oebps-package+xml') return target.path;
    fallback ??= target.path;
  }
  if (fallback == null) throw const EpubException(EpubIssue.corrupt);
  return fallback;
}

/// Từ chối sách có khoá. Chỉ nhận diện, không đọc khoá và không thử giải mã.
void _rejectDrm(EpubArchive archive) {
  if (archive.has('META-INF/sinf.xml') ||
      archive.has('META-INF/license.lcpl')) {
    throw const EpubException(EpubIssue.drmProtected);
  }
  if (!archive.has('META-INF/encryption.xml')) return;

  var hasEncryptedData = false;
  var methods = 0;
  for (final element in _parse(archive, 'META-INF/encryption.xml')) {
    final name = localNameOf(element);
    if (name == 'encrypteddata') hasEncryptedData = true;
    if (name != 'encryptionmethod') continue;
    methods++;
    final algorithm =
        (attributeOf(element, 'algorithm') ?? '').trim().toLowerCase();
    if (!_fontObfuscation.contains(algorithm)) {
      throw const EpubException(EpubIssue.drmProtected);
    }
  }
  if (hasEncryptedData && methods == 0) {
    throw const EpubException(EpubIssue.drmProtected);
  }
}

bool _isReadableDocument(String path, String type) {
  if (type == 'application/xhtml+xml' || type == 'text/html') return true;
  if (type.startsWith('image/')) return false;
  final lower = path.toLowerCase();
  return lower.endsWith('.xhtml') ||
      lower.endsWith('.html') ||
      lower.endsWith('.htm');
}

/// Mục lục EPUB 3 (`nav`) rồi tới EPUB 2 (NCX). Mục lục hỏng không được làm
/// hỏng việc đọc sách: trả danh sách rỗng, UI tự liệt kê theo số chương.
List<EpubTocEntry> _readToc(
  EpubArchive archive,
  Iterable<({String path, String type, String properties})> manifest,
  List<String> spine,
) {
  final chapterOf = <String, int>{
    for (var i = 0; i < spine.length; i++) spine[i]: i,
  };
  for (final item in manifest) {
    if (!item.properties.split(RegExp(r'\s+')).contains('nav')) continue;
    final entries = _tryToc(() => _navToc(archive, item.path, chapterOf));
    if (entries.isNotEmpty) return entries;
  }
  for (final item in manifest) {
    if (item.type != 'application/x-dtbncx+xml' &&
        !item.path.toLowerCase().endsWith('.ncx')) {
      continue;
    }
    final entries = _tryToc(() => _ncxToc(archive, item.path, chapterOf));
    if (entries.isNotEmpty) return entries;
  }
  return const <EpubTocEntry>[];
}

List<EpubTocEntry> _tryToc(List<EpubTocEntry> Function() read) {
  try {
    return read();
  } on EpubException {
    return const <EpubTocEntry>[];
  }
}

List<EpubTocEntry> _navToc(
  EpubArchive archive,
  String path,
  Map<String, int> chapterOf,
) {
  final navs = _parse(archive, path)
      .where((element) => localNameOf(element) == 'nav')
      .toList();
  if (navs.isEmpty) return const <EpubTocEntry>[];
  final nav = navs.firstWhere(
    (element) => (attributeOf(element, 'type') ?? '')
        .split(RegExp(r'\s+'))
        .contains('toc'),
    orElse: () => navs.first,
  );

  final entries = <EpubTocEntry>[];
  for (final link in descendantsOf(nav)) {
    if (localNameOf(link) != 'a') continue;
    var depth = -1;
    for (dom.Node? node = link.parentNode;
        node != null && !identical(node, nav);
        node = node.parentNode) {
      if (node is dom.Element && localNameOf(node) == 'ol') depth++;
    }
    _addTocEntry(
      entries,
      base: path,
      href: attributeOf(link, 'href'),
      title: link.text,
      depth: depth,
      chapterOf: chapterOf,
    );
  }
  return entries;
}

List<EpubTocEntry> _ncxToc(
  EpubArchive archive,
  String path,
  Map<String, int> chapterOf,
) {
  final entries = <EpubTocEntry>[];
  for (final point in _parse(archive, path)) {
    if (localNameOf(point) != 'navpoint') continue;
    dom.Element? child(String name) {
      for (final element in point.children) {
        if (localNameOf(element) == name) return element;
      }
      return null;
    }

    var depth = 0;
    for (dom.Node? node = point.parentNode;
        node != null;
        node = node.parentNode) {
      if (node is dom.Element && localNameOf(node) == 'navpoint') depth++;
    }
    final content = child('content');
    _addTocEntry(
      entries,
      base: path,
      href: content == null ? null : attributeOf(content, 'src'),
      title: child('navlabel')?.text ?? '',
      depth: depth,
      chapterOf: chapterOf,
    );
  }
  return entries;
}

void _addTocEntry(
  List<EpubTocEntry> entries, {
  required String base,
  required String? href,
  required String title,
  required int depth,
  required Map<String, int> chapterOf,
}) {
  final target = href == null ? null : resolveEpubHref(base, href);
  final chapter = target == null ? null : chapterOf[target.path];
  final label = _clip(collapseWhitespace(title));
  if (target == null || chapter == null || label.isEmpty) return;
  entries.add(
    EpubTocEntry(
      title: label,
      chapterIndex: chapter,
      depth: depth.clamp(0, 6).toInt(),
      fragment: target.fragment,
    ),
  );
}

String _clip(String text) =>
    text.length > 300 ? '${text.substring(0, 300)}…' : text;
