// lib/features/epub_reader/services/epub_markup.dart
//
// READER-EPUB-001 — Biến XHTML/OPF/NCX thành dữ liệu tĩnh.
//
// An toàn theo thiết kế: tệp chỉ được PHÂN TÍCH thành cây rồi rút chữ và tên
// ảnh. Không có WebView, không chạy script, không áp CSS, không giải thực thể
// tự khai trong DOCTYPE, và không có đường nào phát sinh yêu cầu mạng.

import 'dart:convert';
import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../epub_models.dart';
import 'epub_archive.dart';

/// Thẻ HTML rỗng: `<br/>` giữ nguyên, còn `<title/>` phải tách thành cặp.
const Set<String> _voidTags = <String>{
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'image', 'input', //
  'keygen', 'link', 'meta', 'param', 'source', 'track', 'wbr',
};

/// Thẻ mà HTML cho phép bỏ thẻ đóng; không tính vào độ sâu.
const Set<String> _optionalEndTags = <String>{
  'p', 'li', 'dt', 'dd', 'tr', 'td', 'th', 'thead', 'tbody', 'tfoot', //
  'colgroup', 'option', 'optgroup', 'rt', 'rp', 'body', 'html', 'head',
};

/// Không bao giờ đọc nội dung của các thẻ này.
const Set<String> _skippedTags = <String>{
  'script', 'style', 'head', 'title', 'template', 'noscript', 'iframe', //
  'embed', 'applet', 'audio', 'video', 'canvas', 'map', 'input', 'button',
  'select', 'textarea', 'link', 'meta',
};

/// Thẻ không phải khối chữ nhưng vẫn đứng riêng một khối.
const Set<String> _standaloneTags = <String>{'img', 'svg', 'hr'};

const Set<String> _blockTags = <String>{
  'address', 'article', 'aside', 'blockquote', 'body', 'center', 'dd', //
  'details', 'dir', 'div', 'dl', 'dt', 'fieldset', 'figcaption', 'figure',
  'footer', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hgroup',
  'li', 'main', 'menu', 'nav', 'ol', 'p', 'pre', 'section', 'summary',
  'table', 'tr', 'ul',
};

/// Giải mã byte của một tệp chữ trong EPUB (UTF-8, UTF-16 có BOM, Latin-1).
String decodeEpubText(Uint8List bytes) {
  if (bytes.length >= 2) {
    final little = bytes[0] == 0xFF && bytes[1] == 0xFE;
    final big = bytes[0] == 0xFE && bytes[1] == 0xFF;
    if (little || big) {
      final units = Uint16List((bytes.length - 2) ~/ 2);
      for (var i = 0; i < units.length; i++) {
        final a = bytes[2 + i * 2];
        final b = bytes[3 + i * 2];
        units[i] = little ? a | (b << 8) : (a << 8) | b;
      }
      return String.fromCharCodes(units);
    }
  }
  final hasBom = bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF;
  final body = hasBom ? Uint8List.sublistView(bytes, 3) : bytes;
  try {
    return utf8.decode(body);
  } on FormatException {
    final head = latin1
        .decode(body.sublist(0, body.length < 200 ? body.length : 200))
        .toLowerCase();
    final western = head.contains('iso-8859-1') ||
        head.contains('windows-1252') ||
        head.contains('us-ascii');
    return western ? latin1.decode(body) : utf8.decode(body, allowMalformed: true);
  }
}

/// Phân tích XML/XHTML bằng bộ phân tích HTML5 khoan dung.
///
/// HTML5 bỏ qua dấu `/` của thẻ tự đóng nên `<title/>` hay `<script/>` hợp lệ
/// trong XHTML sẽ nuốt sạch phần còn lại của chương. [_expandSelfClosing] sửa
/// đúng chỗ đó, đồng thời chặn tài liệu lồng thẻ quá sâu.
dom.Document parseEpubMarkup(String source) =>
    html.parse(_expandSelfClosing(source));

String _expandSelfClosing(String source) {
  final out = StringBuffer();
  var depth = 0;
  var i = 0;
  while (i < source.length) {
    final open = source.indexOf('<', i);
    if (open < 0) {
      out.write(source.substring(i));
      break;
    }
    out.write(source.substring(i, open));

    if (source.startsWith('<!--', open)) {
      final end = source.indexOf('-->', open + 4);
      i = end < 0 ? source.length : end + 3;
      continue;
    }
    if (source.startsWith('<![CDATA[', open)) {
      final end = source.indexOf(']]>', open + 9);
      final text = source.substring(open + 9, end < 0 ? source.length : end);
      out.write(const HtmlEscape(HtmlEscapeMode.element).convert(text));
      i = end < 0 ? source.length : end + 3;
      continue;
    }

    final next = open + 1 < source.length ? source.codeUnitAt(open + 1) : 0;
    if (!_startsTag(next)) {
      out.write('&lt;');
      i = open + 1;
      continue;
    }
    final end = _tagEnd(source, open);
    if (end < 0) break;
    if (next == 0x21 || next == 0x3F) {
      // `<!DOCTYPE …>` và `<?xml …?>`: bỏ hẳn, kể cả thực thể tự khai.
      i = end + 1;
      continue;
    }

    final tag = source.substring(open, end + 1);
    final closing = next == 0x2F;
    final name = _tagName(tag, closing ? 2 : 1);
    if (name.isEmpty) {
      i = end + 1;
      continue;
    }
    if (!closing && tag.endsWith('/>') && !_voidTags.contains(name)) {
      out
        ..write(tag.substring(0, tag.length - 2))
        ..write('></')
        ..write(name)
        ..write('>');
    } else {
      out.write(tag);
      if (!_voidTags.contains(name) &&
          !_optionalEndTags.contains(_localName(name)) &&
          !tag.endsWith('/>')) {
        depth += closing ? (depth > 0 ? -1 : 0) : 1;
        if (depth > EpubLimits.maxMarkupDepth) {
          throw const EpubException(EpubIssue.corrupt);
        }
      }
    }
    i = end + 1;
  }
  return out.toString();
}

/// `<` chỉ mở thẻ khi theo sau là chữ cái, `/`, `!` hoặc `?`.
bool _startsTag(int c) =>
    (c >= 0x61 && c <= 0x7A) ||
    (c >= 0x41 && c <= 0x5A) ||
    c == 0x2F ||
    c == 0x21 ||
    c == 0x3F;

/// Vị trí `>` kết thúc thẻ mở tại [open], có tôn trọng nháy và `[...]` của
/// DOCTYPE; -1 khi thẻ không đóng.
int _tagEnd(String source, int open) {
  var quote = 0;
  var bracket = 0;
  final declaration = source.startsWith('<!', open);
  for (var i = open + 1; i < source.length; i++) {
    final c = source.codeUnitAt(i);
    if (quote != 0) {
      if (c == quote) quote = 0;
    } else if (c == 0x22 || c == 0x27) {
      quote = c;
    } else if (declaration && c == 0x5B) {
      bracket++;
    } else if (declaration && c == 0x5D) {
      bracket--;
    } else if (c == 0x3E && bracket <= 0) {
      return i;
    }
  }
  return -1;
}

String _tagName(String tag, int from) {
  var end = from;
  while (end < tag.length) {
    final c = tag.codeUnitAt(end);
    final ok = (c >= 0x61 && c <= 0x7A) ||
        (c >= 0x41 && c <= 0x5A) ||
        (end > from &&
            ((c >= 0x30 && c <= 0x39) ||
                c == 0x3A ||
                c == 0x2D ||
                c == 0x2E ||
                c == 0x5F));
    if (!ok) break;
    end++;
  }
  return tag.substring(from, end).toLowerCase();
}

String _localName(String name) => name.substring(name.lastIndexOf(':') + 1);

/// Tên thẻ chữ thường, đã bỏ tiền tố namespace (`opf:item` → `item`).
String localNameOf(dom.Element element) =>
    _localName((element.localName ?? '').toLowerCase());

/// Thuộc tính theo tên đầy đủ hoặc tên bỏ tiền tố, không phân biệt hoa thường.
String? attributeOf(dom.Element element, String name) {
  for (final entry in element.attributes.entries) {
    final key = entry.key.toString().toLowerCase();
    if (key == name || _localName(key) == name) return entry.value;
  }
  return null;
}

/// Mọi phần tử con cháu theo thứ tự tài liệu (duyệt lặp, không đệ quy).
Iterable<dom.Element> descendantsOf(dom.Node root) sync* {
  final stack = <dom.Node>[...root.nodes.reversed];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    if (node is dom.Element) yield node;
    stack.addAll(node.nodes.reversed);
  }
}

String collapseWhitespace(String text) =>
    text.replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ').trim();

/// Giải `href` trong [baseFile] thành đích trong gói.
///
/// null khi là liên kết ngoài (có scheme hoặc `//`) hoặc thoát khỏi gói.
EpubLinkTarget? resolveEpubHref(String baseFile, String href) {
  var path = href.trim();
  if (path.isEmpty) return null;
  String? fragment;
  final hash = path.indexOf('#');
  if (hash >= 0) {
    final raw = _percentDecode(path.substring(hash + 1));
    fragment = raw.isEmpty ? null : raw;
    path = path.substring(0, hash);
  }
  if (path.isEmpty) return EpubLinkTarget(path: baseFile, fragment: fragment);

  if (RegExp(r'^[A-Za-z][A-Za-z0-9+.\-]*:').hasMatch(path)) return null;
  final query = path.indexOf('?');
  if (query >= 0) path = path.substring(0, query);
  path = _percentDecode(path).replaceAll(r'\', '/');
  if (path.startsWith('/') || path.contains('\u0000')) return null;

  final segments = baseFile.split('/')..removeLast();
  for (final segment in path.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      if (segments.isEmpty) return null;
      segments.removeLast();
    } else {
      segments.add(segment);
    }
  }
  if (segments.isEmpty) return null;
  return EpubLinkTarget(path: segments.join('/'), fragment: fragment);
}

String _percentDecode(String value) {
  if (!value.contains('%')) return value;
  try {
    return Uri.decodeComponent(value);
  } catch (_) {
    return value;
  }
}

/// Chuyển một tài liệu XHTML của [chapterPath] thành khối hiển thị.
EpubChapterContent buildEpubChapter({
  required String source,
  required String chapterPath,
  required bool Function(String path) hasEntry,
}) {
  final document = parseEpubMarkup(source);
  final builder = _BlockBuilder(chapterPath, hasEntry);
  final body = document.body;
  if (body != null) builder.walk(body, const _Style(), 0);
  return builder.finish();
}

class _Style {
  const _Style({
    this.kind = EpubTextKind.paragraph,
    this.level = 0,
    this.indent = 0,
    this.bold = false,
    this.italic = false,
    this.monospace = false,
    this.small = false,
    this.inCell = false,
    this.link,
  });

  final EpubTextKind kind;
  final int level;
  final int indent;
  final bool bold;
  final bool italic;
  final bool monospace;
  final bool small;
  final bool inCell;
  final EpubLinkTarget? link;

  bool get preformatted => kind == EpubTextKind.preformatted;

  _Style copyWith({
    EpubTextKind? kind,
    int? level,
    int? indent,
    bool? bold,
    bool? italic,
    bool? monospace,
    bool? small,
    bool? inCell,
    EpubLinkTarget? link,
  }) =>
      _Style(
        kind: kind ?? this.kind,
        level: level ?? this.level,
        indent: indent ?? this.indent,
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        monospace: monospace ?? this.monospace,
        small: small ?? this.small,
        inCell: inCell ?? this.inCell,
        link: link ?? this.link,
      );
}

/// Gom chữ liên tiếp cùng kiểu; nối bằng [StringBuffer] để một đoạn có hàng
/// nghìn `<span>` không thành phép nối chuỗi bậc hai.
class _RunBuffer {
  _RunBuffer(this.style, String text) {
    append(text);
  }

  final _Style style;
  final StringBuffer _text = StringBuffer();
  bool endsWithSpace = false;
  bool _isBreak = false;

  bool canExtend(_Style next) =>
      !_isBreak &&
      style.bold == next.bold &&
      style.italic == next.italic &&
      style.monospace == next.monospace &&
      style.small == next.small &&
      identical(style.link, next.link);

  void append(String text) {
    _text.write(text);
    endsWithSpace = text.endsWith(' ') || text.endsWith('\n');
    _isBreak = text == '\n';
  }

  EpubTextRun build() => EpubTextRun(
        _text.toString(),
        bold: style.bold,
        italic: style.italic,
        monospace: style.monospace,
        small: style.small,
        link: style.link,
      );
}

class _BlockBuilder {
  _BlockBuilder(this.chapterPath, this.hasEntry);

  final String chapterPath;
  final bool Function(String path) hasEntry;

  /// Một đoạn dài hơn mức này được cắt để danh sách cuộn không phải dàn trang
  /// cả trăm nghìn chữ một lần.
  static const int _maxBlockChars = 3000;

  final List<EpubBlock> _blocks = <EpubBlock>[];
  final Map<String, int> _anchors = <String, int>{};
  final List<_RunBuffer> _runs = <_RunBuffer>[];
  final List<int> _orderedCounters = <int>[];
  _Style _blockStyle = const _Style();
  String? _pendingMarker;

  EpubChapterContent finish() {
    _flush();
    final last = _blocks.isEmpty ? 0 : _blocks.length - 1;
    return EpubChapterContent(
      blocks: _blocks,
      anchors: <String, int>{
        for (final entry in _anchors.entries)
          entry.key: entry.value > last ? last : entry.value,
      },
    );
  }

  void walk(dom.Node node, _Style style, int depth) {
    if (depth > EpubLimits.maxMarkupDepth + 64) return;
    for (final child in node.nodes) {
      if (child is dom.Text) {
        _addText(child.data, style);
      } else if (child is dom.Element) {
        _element(child, style, depth + 1);
      }
    }
  }

  void _element(dom.Element element, _Style style, int depth) {
    final name = localNameOf(element);
    if (_skippedTags.contains(name)) return;
    if (attributeOf(element, 'hidden') != null) return;
    // Khép khối đang dở trước, để neo của thẻ khối/ảnh trỏ đúng khối MỚI.
    if (_standaloneTags.contains(name) ||
        (!style.inCell && _blockTags.contains(name))) {
      _flush();
    }
    _registerAnchor(element, name);

    switch (name) {
      case 'br':
        _runs.add(_RunBuffer(style, '\n'));
        return;
      case 'hr':
        _blocks.add(const EpubRuleBlock());
        return;
      case 'img':
        _image(attributeOf(element, 'src'), attributeOf(element, 'alt'));
        return;
      case 'svg':
        // Trang bìa EPUB hay bọc ảnh thật trong `<svg><image/></svg>`. Hình vẽ
        // SVG thuần chưa hỗ trợ: để lại ô báo thay vì lặng lẽ bỏ qua.
        final images = descendantsOf(element)
            .where((item) => const {'image', 'img'}.contains(localNameOf(item)))
            .toList();
        for (final item in images) {
          _image(attributeOf(item, 'href') ?? attributeOf(item, 'src'), null);
        }
        if (images.isEmpty) _image(null, attributeOf(element, 'aria-label'));
        return;
      case 'td' || 'th':
        _cell(element, name, style, depth);
        return;
      case 'rt':
        // Có `<rp>` thì ngoặc đã nằm sẵn trong chữ.
        final hasParenthesis = element.parent?.children
                .any((sibling) => localNameOf(sibling) == 'rp') ??
            false;
        if (!hasParenthesis) _addText('(', style);
        walk(element, style, depth);
        if (!hasParenthesis) _addText(')', style);
        return;
    }

    if (_blockTags.contains(name)) {
      _block(element, _styleForBlock(name, style), depth, name: name);
      return;
    }
    walk(element, _styleForInline(element, name, style), depth);
  }

  void _block(
    dom.Element element,
    _Style style,
    int depth, {
    String name = '',
  }) {
    if (style.inCell) {
      _addText(' ', style);
      walk(element, style, depth);
      _addText(' ', style);
      return;
    }

    final outerStyle = _blockStyle;
    final ordered = name == 'ol';
    if (ordered) {
      final start = int.tryParse(attributeOf(element, 'start') ?? '') ?? 1;
      _orderedCounters.add(start);
    } else if (name == 'ul' || name == 'dir' || name == 'menu') {
      _orderedCounters.add(-1);
    } else if (name == 'li') {
      final counter = _orderedCounters.isEmpty ? -1 : _orderedCounters.last;
      if (counter < 0) {
        _pendingMarker = '•';
      } else {
        _pendingMarker = '$counter.';
        _orderedCounters.last = counter + 1;
      }
    }

    _blockStyle = style;
    walk(element, style, depth);
    _flush();
    if (ordered || name == 'ul' || name == 'dir' || name == 'menu') {
      _orderedCounters.removeLast();
    }
    if (name == 'li') _pendingMarker = null;
    _blockStyle = outerStyle;
  }

  void _cell(dom.Element element, String name, _Style style, int depth) {
    // Bảng dùng để dàn trang (cả chương nằm trong một ô) phải giữ đoạn văn;
    // bảng dữ liệu thì gộp một hàng thành một dòng.
    final layoutCell = !style.inCell &&
        element.children.any((child) => _blockTags.contains(localNameOf(child)));
    if (layoutCell) {
      final outerStyle = _blockStyle;
      _flush();
      _blockStyle = style;
      walk(element, style, depth);
      _flush();
      _blockStyle = outerStyle;
      return;
    }
    if (_runs.isNotEmpty) _runs.add(_RunBuffer(const _Style(), ' | '));
    walk(
      element,
      style.copyWith(inCell: true, bold: name == 'th' ? true : null),
      depth,
    );
  }

  _Style _styleForBlock(String name, _Style style) {
    switch (name) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        return style.copyWith(
          kind: EpubTextKind.heading,
          level: int.parse(name.substring(1)),
        );
      case 'blockquote':
        return style.copyWith(
          kind: EpubTextKind.quote,
          indent: style.indent + 1,
        );
      case 'pre':
        return style.copyWith(
          kind: EpubTextKind.preformatted,
          monospace: true,
        );
      case 'li' || 'dd':
        return style.copyWith(indent: style.indent + 1);
      case 'dt':
        return style.copyWith(bold: true);
      default:
        return style;
    }
  }

  _Style _styleForInline(dom.Element element, String name, _Style style) {
    switch (name) {
      case 'b' || 'strong':
        return style.copyWith(bold: true);
      case 'i' || 'em' || 'cite' || 'dfn' || 'var':
        return style.copyWith(italic: true);
      case 'code' || 'tt' || 'kbd' || 'samp':
        return style.copyWith(monospace: true);
      case 'sup' || 'sub':
        return style.copyWith(small: true);
      case 'a':
        final href = attributeOf(element, 'href');
        final target = href == null ? null : resolveEpubHref(chapterPath, href);
        return target != null && hasEntry(target.path)
            ? style.copyWith(link: target)
            : style;
      default:
        return style;
    }
  }

  void _registerAnchor(dom.Element element, String name) {
    final ids = <String?>[
      attributeOf(element, 'id'),
      if (name == 'a') attributeOf(element, 'name'),
    ];
    for (final id in ids) {
      if (id != null && id.isNotEmpty) {
        _anchors.putIfAbsent(id, () => _blocks.length);
      }
    }
  }

  void _image(String? source, String? alt) {
    final target = source == null ? null : resolveEpubHref(chapterPath, source);
    _blocks.add(
      EpubImageBlock(
        path: target != null && hasEntry(target.path) ? target.path : null,
        alt: collapseWhitespace(alt ?? ''),
      ),
    );
  }

  void _addText(String raw, _Style style) {
    if (raw.isEmpty) return;
    var text = raw;
    if (style.preformatted) {
      text = text.replaceAll('\r\n', '\n').replaceAll('\t', '    ');
    } else {
      text = text.replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ');
      if (text.startsWith(' ') && _endsWithSpace) text = text.substring(1);
      if (text.isEmpty) return;
    }

    if (_runs.isNotEmpty && _runs.last.canExtend(style)) {
      _runs.last.append(text);
    } else {
      _runs.add(_RunBuffer(style, text));
    }
  }

  bool get _endsWithSpace => _runs.isEmpty || _runs.last.endsWithSpace;

  static EpubTextRun _copyRun(EpubTextRun run, String text) => EpubTextRun(
        text,
        bold: run.bold,
        italic: run.italic,
        monospace: run.monospace,
        small: run.small,
        link: run.link,
      );

  void _flush() {
    if (_runs.isEmpty) return;
    final runs = <EpubTextRun>[for (final run in _runs) run.build()];
    _runs.clear();
    while (runs.isNotEmpty && runs.first.text.trim().isEmpty) {
      runs.removeAt(0);
    }
    while (runs.isNotEmpty && runs.last.text.trim().isEmpty) {
      runs.removeLast();
    }
    if (runs.isEmpty) return;
    if (_blockStyle.kind != EpubTextKind.preformatted) {
      runs.first = _copyRun(runs.first, runs.first.text.trimLeft());
    }
    runs.last = _copyRun(runs.last, runs.last.text.trimRight());

    var first = true;
    for (final piece in _split(runs)) {
      _blocks.add(
        EpubTextBlock(
          kind: _blockStyle.kind,
          runs: piece,
          level: _blockStyle.level,
          indent: _blockStyle.indent,
          marker: first ? _pendingMarker : null,
          continuation: !first,
        ),
      );
      first = false;
    }
    _pendingMarker = null;
  }

  static List<List<EpubTextRun>> _split(List<EpubTextRun> runs) {
    final pieces = <List<EpubTextRun>>[<EpubTextRun>[]];
    var room = _maxBlockChars;
    for (final run in runs) {
      var text = run.text;
      while (text.length > room) {
        var cut = text.lastIndexOf(RegExp(r'\s'), room);
        // Không có khoảng trắng gần đó (CJK, Thái, Miến): cắt cứng nhưng không
        // xẻ đôi cặp surrogate.
        if (cut <= 0) {
          if (pieces.last.isNotEmpty) {
            pieces.add(<EpubTextRun>[]);
            room = _maxBlockChars;
            continue;
          }
          cut = room;
          if ((text.codeUnitAt(cut) & 0xFC00) == 0xDC00) cut--;
        }
        pieces.last.add(_copyRun(run, text.substring(0, cut)));
        text = text.substring(cut).trimLeft();
        pieces.add(<EpubTextRun>[]);
        room = _maxBlockChars;
      }
      if (text.isEmpty) continue;
      pieces.last.add(_copyRun(run, text));
      room -= text.length;
    }
    return pieces.where((piece) => piece.isNotEmpty).toList();
  }
}
