import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tab_palette.dart';
import 'dict_audio_policy.dart';
import 'dict_css_policy.dart';
import 'dict_image_policy.dart';
import 'mdd_reader.dart';

/// Builds a self-contained, non-executable HTML document for the optional
/// "original" reader. It keeps dictionary markup and inert CSS so WebView can
/// provide real typography, but removes scripts, navigation and network
/// requests. Only validated MDD PNG/JPEG images and WAV/MP3 audio supplied by
/// the caller become `data:` resources.
class DictOriginalHtml {
  static const int maxDefinitionCharacters = 2 * 1024 * 1024;
  static const int maxStyleCharacters = 2048;
  static const Set<String> _blocked = <String>{
    'script', 'style', 'head', 'iframe', 'object', 'embed', 'form', 'input',
    'button', 'select', 'textarea', 'audio', 'video', 'source', 'track',
    'svg', 'math', 'template', 'noscript', 'link', 'meta', 'base',
  };
  static const Set<String> _allowed = <String>{
    'a', 'b', 'strong', 'i', 'em', 'u', 'ins', 'span', 'div', 'p', 'br',
    'ul', 'ol', 'li', 'table', 'thead', 'tbody', 'tfoot', 'tr', 'td', 'th',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'sup', 'sub', 'blockquote', 'pre',
    'code', 'kbd', 'samp', 'mark', 'small', 'font', 'hr', 'dl', 'dt', 'dd',
  };
  static const Set<String> _void = <String>{'br', 'hr'};

  /// `#RRGGBB` của một `Color` để nội suy vào CSS.
  ///
  /// CSS là chuỗi nên không nhúng được token; đổi lại, mọi mã màu trong khung
  /// bản gốc đều đi qua hàm này từ một token thật ⇒ không có hex tự đặt, và
  /// test `dict_eudic_parity_test.dart` so lại chuỗi sinh ra với token.
  static String cssHex(Color color) {
    String two(double channel) => (channel * 255)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    return '#${two(color.r)}${two(color.g)}${two(color.b)}'.toUpperCase();
  }

  static String build({
    required String definition,
    required String stylesheet,
    Map<String, Uint8List> images = const {},
    Map<String, Uint8List> audio = const {},
    bool darkSurface = true,
  }) {
    if (definition.length > maxDefinitionCharacters) {
      definition = definition.substring(0, maxDefinitionCharacters);
    }
    final fragment = html.parseFragment(definition.replaceFirst(
        RegExp(r'\x00+$'), ''));
    final body = StringBuffer();
    final playedAudio = <String>{};
    for (final node in fragment.nodes) {
      _render(node, body, images, audio, playedAudio, 0);
    }
    // DICT-002-EUDIC-PARITY — nền / chữ / link của khung bản gốc lấy từ TOKEN
    // thay vì ba mã hex tự đặt (`#10151c`, `#e8eef5`, `#90caf9`):
    //   · `#10151C` là tầng nền thứ tư không có trong hệ ba tầng;
    //   · `#E8EEF5` lệch khỏi chữ chính của app (ngà `#F8F4EA`);
    //   · `#90CAF9` là một lam không thuộc bảng nào.
    // Link dùng tab Đọc (lam). Ở theme sáng, chính lam đó chỉ 2.94:1 trên nền
    // trắng nên đi qua `readableOnLightSurface` (đo lại bằng test).
    final linkColor = darkSurface
        ? TabPalette.read.color
        : readableOnLightSurface(TabPalette.read.color);
    final base = darkSurface
        ? 'html{color-scheme:dark}'
            'body{margin:0;padding:12px 12px 28px;'
            'background:${cssHex(AppColors.surfaceModal)};'
            'color:${cssHex(AppColors.textPrimary)};'
            'font:15px/1.55 system-ui,-apple-system,'
            '"Segoe UI",sans-serif;overflow-wrap:anywhere}'
            'a{color:${cssHex(linkColor)}}'
        : 'body{margin:0;padding:12px 12px 28px;'
            'background:#FFFFFF;color:#111111;'
            'font:15px/1.55 system-ui,-apple-system,'
            '"Segoe UI",sans-serif;overflow-wrap:anywhere}'
            'a{color:${cssHex(linkColor)}}';
    final safeCss = DictCssPolicy.sanitizeStylesheet(stylesheet);
    return '<!doctype html><html><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '<meta http-equiv="Content-Security-Policy" '
        "content=\"default-src 'none'; style-src 'unsafe-inline'; "
        "img-src data:; font-src data:; media-src data:; script-src 'none'\">"
        '<style>$base</style><style>$safeCss</style>'
        '<style>img{max-width:100%;height:auto}'
        'audio{max-width:100%;height:34px;vertical-align:middle}'
        'table{border-collapse:collapse}'
        'td,th{padding:2px 6px;vertical-align:top}</style></head>'
        '<body>$body</body></html>';
  }

  static void _render(dom.Node node, StringBuffer out,
      Map<String, Uint8List> images, Map<String, Uint8List> audio,
      Set<String> playedAudio, int depth) {
    if (depth > 100) return;
    if (node is dom.Text) {
      out.write(_escape(node.data));
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName?.toLowerCase() ?? '';
    // Âm thanh MDD: chỉ phát khi người dùng bấm nút native của WebView; không
    // autoplay, không nhận URL mạng. Mỗi khoá chỉ render một player.
    if (tag == 'audio') {
      for (final key in _audioKeys(node)) {
        if (!playedAudio.add(key)) continue;
        final bytes = audio[key];
        if (bytes != null) _writeAudio(out, key, bytes);
      }
      return;
    }
    if (_blocked.contains(tag)) return;
    if (tag == 'a') {
      final key = DictAudioPolicy.key(
        node.attributes['href'] ?? '',
        requireScheme: true,
      );
      if (key != null) {
        if (playedAudio.add(key)) {
          final bytes = audio[key];
          if (bytes != null) _writeAudio(out, key, bytes);
        }
        return;
      }
    }
    if (tag == 'img') {
      final key = MddReader.normalizeReference(
          (node.attributes['src'] ?? '').trim());
      final bytes = key == null ? null : images[key];
      if (bytes == null || bytes.length > DictImagePolicy.maxBytes) return;
      if (DictImagePolicy.inspect(bytes) == null) return;
      final mime = bytes.length > 1 && bytes[0] == 0xff ? 'image/jpeg' : 'image/png';
      out.write('<img src="data:$mime;base64,${base64Encode(bytes)}">');
      return;
    }
    if (!_allowed.contains(tag)) {
      for (final child in node.nodes) {
        _render(child, out, images, audio, playedAudio, depth + 1);
      }
      return;
    }
    final outputTag = tag == 'a' || tag == 'font' ? 'span' : tag;
    final attributes = StringBuffer();
    final classes = (node.attributes['class'] ?? '').trim();
    if (classes.isNotEmpty) {
      final safeClasses = classes
          .split(RegExp(r'\s+'))
          .where((c) => RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(c))
          .take(8)
          .join(' ');
      if (safeClasses.isNotEmpty) {
        attributes.write(' class="${_escapeAttribute(safeClasses)}"');
      }
    }
    final id = (node.attributes['id'] ?? '').trim();
    if (id.isNotEmpty && RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id)) {
      attributes.write(' id="${_escapeAttribute(id)}"');
    }
    var style = _sanitizeInline(node.attributes['style']);
    if (tag == 'font') {
      final color = (node.attributes['color'] ?? '').trim();
      final colorStyle = _sanitizeInline('color:$color');
      if (colorStyle.isNotEmpty) {
        style = style.isEmpty ? colorStyle : '$style;$colorStyle';
      }
    }
    if (style.isNotEmpty) attributes.write(' style="$style"');
    if ((tag == 'td' || tag == 'th') &&
        (node.attributes['colspan'] != null || node.attributes['rowspan'] != null)) {
      for (final name in const ['colspan', 'rowspan']) {
        final raw = int.tryParse(node.attributes[name] ?? '');
        if (raw != null && raw > 0 && raw <= 20) {
          attributes.write(' $name="$raw"');
        }
      }
    }
    out.write('<$outputTag$attributes>');
    if (_void.contains(tag)) return;
    for (final child in node.nodes) {
      _render(child, out, images, audio, playedAudio, depth + 1);
    }
    out.write('</$outputTag>');
  }

  static List<String> _audioKeys(dom.Element node) {
    final keys = <String>[];
    final src = DictAudioPolicy.key(node.attributes['src'] ?? '');
    if (src != null) keys.add(src);
    for (final child in node.children) {
      if (child.localName?.toLowerCase() != 'source') continue;
      final nested = DictAudioPolicy.key(child.attributes['src'] ?? '');
      if (nested != null) keys.add(nested);
    }
    return keys;
  }

  static void _writeAudio(StringBuffer out, String key, Uint8List bytes) {
    if (!DictAudioPolicy.validBytes(key, bytes)) return;
    final mime = key.endsWith('.wav') ? 'audio/wav' : 'audio/mpeg';
    out.write('<audio controls preload="none" '
        'src="data:$mime;base64,${base64Encode(bytes)}"></audio>');
  }

  static String _sanitizeInline(String? raw) {
    if (raw == null || raw.isEmpty || raw.length > maxStyleCharacters) {
      return '';
    }
    const allowedKeys = <String>{
      'color', 'background-color', 'font-weight', 'font-style',
      'text-decoration', 'font-size', 'font-family', 'line-height',
      'text-align', 'margin', 'margin-top', 'margin-bottom', 'padding-left',
    };
    final declarations = <String>[];
    for (final item in raw.split(';').take(32)) {
      final split = item.indexOf(':');
      if (split < 1) continue;
      final key = item.substring(0, split).trim().toLowerCase();
      final value = item.substring(split + 1).trim();
      final lower = value.toLowerCase();
      if (!allowedKeys.contains(key) ||
          lower.contains('url(') ||
          lower.contains('expression') ||
          lower.contains('javascript') ||
          lower.contains('var(') ||
          value.contains('\\') ||
          value.contains('"') ||
          value.contains("'") ||
          value.contains('<') ||
          value.contains('>')) {
        continue;
      }
      declarations.add('$key:$value');
    }
    return declarations.join(';');
  }
}

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _escapeAttribute(String text) => _escape(text).replaceAll('"', '&quot;');
