import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:html/dom.dart' as dom;

import '../../../core/theme/app_colors.dart';
import '../models/dict_info.dart';
import 'dict_mdd_resources.dart';

/// Bounded block-level presentation. Only alignment and small spacing are
/// accepted; no layout, positioning, visibility or external resources.
class DictBlockStyle {
  final TextAlign? align;
  final double marginTop;
  final double marginBottom;
  final double paddingLeft;
  const DictBlockStyle({
    this.align,
    this.marginTop = 0,
    this.marginBottom = 0,
    this.paddingLeft = 0,
  });
  static const empty = DictBlockStyle();
  bool get isEmpty =>
      align == null && marginTop == 0 && marginBottom == 0 && paddingLeft == 0;
  DictBlockStyle merge(DictBlockStyle other) => DictBlockStyle(
        align: other.align ?? align,
        marginTop: other.marginTop != 0 ? other.marginTop : marginTop,
        marginBottom:
            other.marginBottom != 0 ? other.marginBottom : marginBottom,
        paddingLeft: other.paddingLeft != 0 ? other.paddingLeft : paddingLeft,
      );
}

/// A deliberately small subset, not a browser or a general CSS parser.
class DictCssPolicy {
  static const maxFiles = 4;
  static const maxFileBytes = 256 * 1024;
  static const maxRules = 512;
  final List<_Rule> _rules;
  const DictCssPolicy._(this._rules);
  static const empty = DictCssPolicy._([]);
  bool get hasRules => _rules.isNotEmpty;

  /// Only registered CSS paths; never resolve a path from HTML or CSS.
  static Future<DictCssPolicy> load(DictInfo info) async =>
      parse(await _readSheets(info));

  /// Raw registered stylesheets for the sandboxed original-HTML reader. The
  /// result is filtered (no imports, urls, scripts or bindings), not parsed.
  static Future<String> loadText(DictInfo info) async =>
      sanitizeStylesheet((await _readSheets(info)).join('\n'));

  static Future<List<String>> _readSheets(DictInfo info) async {
    if (info.cssPaths.length > maxFiles) {
      throw const FormatException('Too many dictionary stylesheets');
    }
    final sheets = <String>[];
    for (final location in info.cssPaths) {
      final source = await DictMddResources.openLocation(location);
      try {
        final length = await source.length;
        if (length < 0 || length > maxFileBytes) {
          throw const FormatException('Dictionary stylesheet too large');
        }
        final bytes = await source.read(length);
        if (bytes.length != length) {
          throw const FormatException('Truncated stylesheet');
        }
        sheets.add(utf8.decode(bytes).replaceFirst('\uFEFF', ''));
      } finally {
        await source.close();
      }
    }
    return sheets;
  }

  /// Remove anything that can fetch, execute or escape the local document.
  /// WebView's own CSS engine still handles the remaining bounded sheet.
  static String sanitizeStylesheet(String css) {
    if (css.length > 1024 * 1024) css = css.substring(0, 1024 * 1024);
    var value = css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    // Keep the stylesheet inside its <style> element.
    value = value.replaceAll('<', '').replaceAll('>', '');
    value = value.replaceAll(
        RegExp(r'@(?:import|charset|namespace)\s[^;]*;', caseSensitive: false), '');
    value = value.replaceAll(
        RegExp(r'@font-face\s*\{[^}]*\}', caseSensitive: false), '');
    value = value.replaceAll(
        RegExp(r'url\s*\([^)]*\)', caseSensitive: false), 'none');
    value = value.replaceAll(
        RegExp(r'expression\s*\([^)]*\)', caseSensitive: false), 'none');
    value = value.replaceAll(RegExp(r'javascript\s*:', caseSensitive: false), '');
    value = value.replaceAll(RegExp(r'-moz-binding\s*:[^;]*;?', caseSensitive: false), '');
    value = value.replaceAll(RegExp(r'behavior\s*:[^;]*;?', caseSensitive: false), '');
    return value;
  }

  /// Bounded type/class/id compound and descendant selectors; no executable
  /// CSS, attribute selectors, pseudo-selectors, sibling/child combinators,
  /// external resources, nested rules or at-rules.
  static DictCssPolicy parse(List<String> sheets) {
    if (sheets.length > maxFiles || sheets.any((s) => utf8.encode(s).length > maxFileBytes)) {
      throw const FormatException('Dictionary stylesheet exceeds limits');
    }
    final rules = <_Rule>[];
    for (final sheet in sheets) {
      final css = sheet.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
      var pos = 0;
      while (pos < css.length && rules.length < maxRules) {
        final open = css.indexOf('{', pos);
        if (open < 0) break;
        var depth = 1;
        var close = open + 1;
        while (close < css.length && depth > 0) {
          if (css[close] == '{') depth++;
          if (css[close] == '}') depth--;
          close++;
        }
        if (depth != 0) break;
        var selectors = css.substring(pos, open).trim();
        final declarations = css.substring(open + 1, close - 1);
        pos = close;
        // Discard statement at-rules such as @charset and @import, without
        // letting their URLs or subsequent selectors be interpreted as paths.
        final lastStatement = selectors.lastIndexOf(';');
        if (lastStatement >= 0) selectors = selectors.substring(lastStatement + 1).trim();
        if (selectors.contains('@') || declarations.contains('{')) continue;
        final parsed = _parseDeclarations(declarations);
        if (parsed.text == const TextStyle() && parsed.block.isEmpty) continue;
        for (final item in selectors.split(',')) {
          final selector = _Selector.parse(item.trim());
          if (selector == null) continue;
          rules.add(_Rule(selector, parsed.text, parsed.block, rules.length));
          if (rules.length >= maxRules) break;
        }
      }
    }
    rules.sort((a, b) {
      final bySpecificity = a.selector.specificity.compareTo(b.selector.specificity);
      return bySpecificity != 0 ? bySpecificity : a.order.compareTo(b.order);
    });
    return DictCssPolicy._(List.unmodifiable(rules));
  }

  TextStyle styleFor(dom.Element element) {
    var style = const TextStyle();
    for (final rule in _rules) {
      if (rule.selector.matches(element)) style = style.merge(rule.style);
    }
    return style;
  }

  DictBlockStyle blockStyleFor(dom.Element element) {
    var style = DictBlockStyle.empty;
    for (final rule in _rules) {
      if (rule.selector.matches(element)) style = style.merge(rule.block);
    }
    return style;
  }
}

class _Selector {
  static final _partPattern = RegExp(
      r'^(?:[A-Za-z][A-Za-z0-9_-]*)?(?:[.#][A-Za-z_][A-Za-z0-9_-]*)*$');
  static final _tokenPattern = RegExp(r'[.#]?[A-Za-z_][A-Za-z0-9_-]*');
  final List<List<String>> parts;
  final int specificity;
  const _Selector(this.parts, this.specificity);

  static _Selector? parse(String value) {
    if (value.isEmpty || value.length > 256) return null;
    final segments = value.split(RegExp(r'\s+'));
    if (segments.length > 4) return null;
    final parts = <List<String>>[];
    var ids = 0, classes = 0, tags = 0;
    for (final segment in segments) {
      if (!_partPattern.hasMatch(segment)) return null;
      final tokens = _tokenPattern.allMatches(segment).map((m) => m.group(0)!).toList();
      if (tokens.isEmpty || tokens.length > 8) return null;
      for (final token in tokens) {
        if (token.startsWith('#')) { ids++; }
        else if (token.startsWith('.')) { classes++; }
        else { tags++; }
      }
      parts.add(tokens);
    }
    return _Selector(parts, ids * 10000 + classes * 100 + tags);
  }

  static bool _matchesPart(dom.Element element, List<String> tokens) {
    for (final token in tokens) {
      if (token.startsWith('.')) {
        if (!element.classes.contains(token.substring(1))) return false;
      } else if (token.startsWith('#')) {
        if (element.id != token.substring(1)) return false;
      } else if (element.localName != token.toLowerCase()) {
        return false;
      }
    }
    return true;
  }

  bool matches(dom.Element element) {
    if (!_matchesPart(element, parts.last)) return false;
    var ancestor = element.parent;
    var traversed = 0;
    for (var i = parts.length - 2; i >= 0; i--) {
      while (ancestor != null && traversed < 32 && !_matchesPart(ancestor, parts[i])) {
        ancestor = ancestor.parent;
        traversed++;
      }
      if (ancestor == null || traversed >= 32) return false;
      ancestor = ancestor.parent;
      traversed++;
    }
    return true;
  }
}

class _Rule {
  final _Selector selector;
  final TextStyle style;
  final DictBlockStyle block;
  final int order;
  const _Rule(this.selector, this.style, this.block, this.order);
}

/// Only inert presentation declarations. Never interpret URLs, escapes,
/// scripts, colours with alpha syntax, custom fonts, layout or positioning.
TextStyle safeDictionaryInlineStyle(String? css) =>
    _parseDeclarations(css ?? '', maxLength: 1024).text;

class _ParsedStyle {
  final TextStyle text;
  final DictBlockStyle block;
  const _ParsedStyle(this.text, this.block);
}

const _emptyParsed = _ParsedStyle(TextStyle(), DictBlockStyle.empty);

_ParsedStyle _parseDeclarations(String css, {int maxLength = 4096}) {
  if (css.isEmpty || css.length > maxLength) return _emptyParsed;
  FontWeight? weight;
  FontStyle? fontStyle;
  TextDecoration? decoration;
  Color? color;
  Color? background;
  double? fontSize;
  String? fontFamily;
  double? lineHeight;
  TextAlign? align;
  var marginTop = 0.0, marginBottom = 0.0, paddingLeft = 0.0;
  for (final raw in css.split(';').take(64)) {
    var declaration = raw.trim();
    final important = declaration.indexOf('!');
    if (important >= 0) declaration = declaration.substring(0, important).trim();
    final split = declaration.indexOf(':');
    if (split < 1) continue;
    final key = declaration.substring(0, split).trim().toLowerCase();
    final value = declaration.substring(split + 1).trim().toLowerCase();
    if (value.isEmpty || value.contains('url(') || value.contains('expression') ||
        value.contains('var(') || value.contains('\\')) continue;
    switch (key) {
      case 'font-weight':
        final numeric = int.tryParse(value);
        if (value == 'bold') {
          weight = FontWeight.bold;
        } else if (value == 'normal') {
          weight = FontWeight.normal;
        } else if (numeric != null && numeric >= 100 && numeric <= 900) {
          weight = FontWeight.values[(numeric ~/ 100).clamp(1, 9).toInt() - 1];
        }
        break;
      case 'font-style':
        if (value == 'italic' || value == 'oblique') {
          fontStyle = FontStyle.italic;
        } else if (value == 'normal') {
          fontStyle = FontStyle.normal;
        }
        break;
      case 'text-decoration':
        final first = value.split(RegExp(r'\s+')).first;
        if (first == 'underline') decoration = TextDecoration.underline;
        if (first == 'line-through') decoration = TextDecoration.lineThrough;
        if (first == 'none') decoration = TextDecoration.none;
        break;
      case 'color':
        final parsed = _cssColor(value);
        if (parsed != null) color = readableOnDarkSurface(parsed);
        break;
      case 'background-color':
        final parsed = _cssColor(value);
        // A full opaque CSS background would hide text or replace the app
        // surface; keep only a low-alpha highlight.
        if (parsed != null) background = parsed.withAlpha(56);
        break;
      case 'font-size':
        final parsed = _cssLength(value, base: 14, min: 9, max: 30);
        if (parsed != null) fontSize = parsed;
        break;
      case 'font-family':
        final family = _genericFont(value);
        if (family != null) fontFamily = family;
        break;
      case 'line-height':
        final parsed = _cssLineHeight(value);
        if (parsed != null) lineHeight = parsed;
        break;
      case 'text-align':
        if (value == 'left' || value == 'start') align = TextAlign.left;
        if (value == 'center') align = TextAlign.center;
        if (value == 'right' || value == 'end') align = TextAlign.right;
        if (value == 'justify') align = TextAlign.justify;
        break;
      case 'margin':
        final parts = value.split(RegExp(r'\s+'));
        if (parts.isNotEmpty) {
          marginTop = _cssLength(parts.first, base: 14, min: 0, max: 24) ?? 0;
          marginBottom = _cssLength(parts.length > 2 ? parts[2] : parts.first,
                  base: 14, min: 0, max: 24) ??
              0;
        }
        break;
      case 'margin-top':
        marginTop = _cssLength(value, base: 14, min: 0, max: 24) ?? 0;
        break;
      case 'margin-bottom':
        marginBottom = _cssLength(value, base: 14, min: 0, max: 24) ?? 0;
        break;
      case 'padding-left':
        paddingLeft = _cssLength(value, base: 14, min: 0, max: 48) ?? 0;
        break;
    }
  }
  return _ParsedStyle(
    TextStyle(
      fontWeight: weight,
      fontStyle: fontStyle,
      decoration: decoration,
      color: color,
      backgroundColor: background,
      fontSize: fontSize,
      fontFamily: fontFamily,
      height: lineHeight,
    ),
    DictBlockStyle(
      align: align,
      marginTop: marginTop,
      marginBottom: marginBottom,
      paddingLeft: paddingLeft,
    ),
  );
}

double? _cssLength(String value, {required double base, required double min, required double max}) {
  final match = RegExp(r'^(-?\d+(?:\.\d+)?)(px|pt|em|rem|%)?$').firstMatch(value);
  if (match == null) return null;
  final number = double.tryParse(match.group(1)!);
  if (number == null || number < 0) return null;
  final unit = match.group(2) ?? 'px';
  final double result;
  switch (unit) {
    case 'pt':
      result = number * 4 / 3;
      break;
    case 'em':
      result = number * base;
      break;
    case 'rem':
      result = number * 16;
      break;
    case '%':
      result = number * base / 100;
      break;
    default:
      result = number;
  }
  if (result.isNaN || result.isInfinite) return null;
  return result.clamp(min, max).toDouble();
}

double? _cssLineHeight(String value) {
  final number = double.tryParse(value);
  if (number != null && number >= 0.9 && number <= 2.4) return number;
  final px = _cssLength(value, base: 14, min: 12, max: 48);
  if (px == null) return null;
  return (px / 14).clamp(0.9, 2.4).toDouble();
}

Color? _cssColor(String value) {
  const named = <String, int>{
    'black': 0x000000,
    'white': 0xffffff,
    'gray': 0x808080,
    'grey': 0x808080,
    'silver': 0xc0c0c0,
    'red': 0xff0000,
    'maroon': 0x800000,
    'orange': 0xffa500,
    'yellow': 0xffff00,
    'green': 0x008000,
    'teal': 0x008080,
    'blue': 0x0000ff,
    'navy': 0x000080,
    'purple': 0x800080,
    'pink': 0xffc0cb,
    'brown': 0xa52a2a,
  };
  final name = named[value];
  if (name != null) return Color(0xff000000 | name);
  final hex = RegExp(r'^#([0-9a-f]{3}|[0-9a-f]{6})$').firstMatch(value);
  if (hex != null) {
    var digits = hex.group(1)!;
    if (digits.length == 3) {
      digits = digits.split('').map((c) => '$c$c').join();
    }
    return Color(0xff000000 | int.parse(digits, radix: 16));
  }
  final rgb = RegExp(r'^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$')
      .firstMatch(value);
  if (rgb != null) {
    final channels = [for (var i = 1; i <= 3; i++) int.parse(rgb.group(i)!)];
    if (channels.any((c) => c > 255)) return null;
    return Color.fromARGB(255, channels[0], channels[1], channels[2]);
  }
  return null;
}

/// Nền thật của khung "bản gốc" — DICT-002-EUDIC-PARITY: nay là **token**
/// `AppColors.surfaceModal`, không còn mã `#10151C` tự đặt.
///
/// Vì sao đổi: `#10151C` là **tầng nền thứ tư** không có trong hệ ba tầng
/// (`bgBase` / `surfaceElevated` / `surfaceModal`) — đúng thứ design skill cấm
/// ("ba bậc, hết"). Khung bản gốc là một màn hình modal nên thuộc tầng 2.
/// Hàm này và `DictOriginalHtml.build` phải cùng một giá trị; nếu không, mọi
/// bảo đảm tương phản ở đây đo trên nền khác với nền thật.
const Color _darkSurfaceColor = AppColors.surfaceModal;

/// Màu chữ mặc định của khung bản gốc — chốt cuối khi mọi cách đều thất bại.
const Color _defaultDarkTextColor = AppColors.textPrimary;

/// Tương phản tối thiểu theo WCAG AA cho chữ thường.
const double _minContrastRatio = 4.5;

/// Tỉ lệ tương phản WCAG giữa hai độ sáng tương đối (0..1).
///
/// Công thức chuẩn: `(Llight + 0.05) / (Ldark + 0.05)`.
double contrastRatioOfLuminance(double a, double b) {
  final hi = a > b ? a : b;
  final lo = a > b ? b : a;
  return (hi + 0.05) / (lo + 0.05);
}

/// Tỉ lệ tương phản giữa [foreground] và [background] (cả hai là `Color`).
double contrastRatio(Color foreground, Color background) =>
    contrastRatioOfLuminance(foreground.computeLuminance(),
        background.computeLuminance());

/// Đưa một màu chữ về đủ tương phản trên nền tối mà **giữ nguyên huệ màu**.
///
/// Vì sao không pha trắng (bản cũ `lerp(..., 0.55)`):
///  * Pha trắng làm **mọi** màu tiến về xám ⇒ từ điển mất phân biệt
///    (đỏ/lam/lục đều thành xám nhạt) — đúng lỗi "màu bị khó nhìn".
///  * Ngưỡng luminance `0.35` không liên quan tới tương phản thật: màu có
///    luminance 0.36–0.44 vẫn chìm trên nền `#10151c` vẫn được giữ nguyên.
///
/// Cách làm: giữ nguyên hue + saturation, **tăng dần độ sáng** (HSL
/// lightness) theo bước cho tới khi đạt [_minContrastRatio]. Đạt rồi thì
/// dừng — màu vốn đã đủ tốt được trả về **nguyên bản**.
///
/// Bảo đảm: màu trả về **luôn** đạt >= 4.5 so với nền tối (chốt bằng màu chữ
/// mặc định sau 10 bước, nên không có nhánh "không đạt").
Color readableOnDarkSurface(Color color, {Color surface = _darkSurfaceColor}) {
  final surfaceLuminance = surface.computeLuminance();
  final original = color.computeLuminance();
  if (contrastRatioOfLuminance(original, surfaceLuminance) >=
      _minContrastRatio) {
    return color;
  }
  final hsl = HSLColor.fromColor(color);
  // Màu gần như vô sắc (xám/đen) không có huệ để giữ ⇒ chỉ cần sáng lên.
  for (var step = 1; step <= 10; step++) {
    final lightness = (hsl.lightness + step * 0.08).clamp(0.0, 1.0);
    final candidate = hsl.withLightness(lightness).toColor();
    if (contrastRatioOfLuminance(
            candidate.computeLuminance(), surfaceLuminance) >=
        _minContrastRatio) {
      return candidate;
    }
  }
  // Chốt cuối: màu chữ mặc định của khung (luôn đạt trên nền này).
  return _defaultDarkTextColor;
}

/// Đưa một màu chữ về đủ tương phản trên nền **SÁNG** mà giữ nguyên huệ màu.
///
/// DICT-002-EUDIC-PARITY — cặp đối xứng của [readableOnDarkSurface] cho các bề
/// mặt trắng (`WordAnalysisSheet`, khung bản gốc ở theme sáng).
///
/// Vì sao cần: token của app được thiết kế cho nền tối. Đo trên `#FFFFFF`:
/// vàng Bodhi **1.57:1**, cam cảnh báo **2.79:1**, lam tab Đọc **2.94:1**, lục
/// tab Nhớ **2.93:1** — tất cả dưới AA. Dùng lại y nguyên là chữ không đọc
/// được, còn thêm mã hex mới cho nền sáng là nhân đôi bảng màu.
///
/// Cách làm giống hệt bản tối: giữ hue + saturation, HẠ độ sáng HSL theo bước
/// 0.06 tới khi đạt [min]. Bước cuối là L=0 nên hàm **luôn** trả về một màu
/// thoả ngưỡng — không có nhánh "không sửa được".
Color readableOnLightSurface(
  Color color, {
  Color surface = const Color(0xFFFFFFFF),
  double min = 4.5,
}) {
  final surfaceLuminance = surface.computeLuminance();
  if (contrastRatioOfLuminance(color.computeLuminance(), surfaceLuminance) >=
      min) {
    return color;
  }
  final hsl = HSLColor.fromColor(color);
  for (var step = 1; step <= 16; step++) {
    final lightness = (hsl.lightness - step * 0.06).clamp(0.0, 1.0);
    final candidate = hsl.withLightness(lightness).toColor();
    if (contrastRatioOfLuminance(
            candidate.computeLuminance(), surfaceLuminance) >=
        min) {
      return candidate;
    }
  }
  return const Color(0xFF111111);
}

String? _genericFont(String value) {
  final first = value.split(',').first.replaceAll(RegExp(r'''["']'''), '').trim();
  if (first.isEmpty || first.length > 48) return null;
  if (first.contains('mono') || first.contains('courier') || first == 'consolas') {
    return 'monospace';
  }
  if (first.contains('serif') || first.contains('times') || first.contains('georgia')) {
    return 'serif';
  }
  if (first.contains('sans') || first.contains('arial') || first.contains('helvetica')) {
    return 'sans-serif';
  }
  return null;
}
