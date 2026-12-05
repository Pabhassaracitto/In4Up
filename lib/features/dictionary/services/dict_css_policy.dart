import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:html/dom.dart' as dom;

import '../models/dict_info.dart';
import 'dict_mdd_resources.dart';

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
  static Future<DictCssPolicy> load(DictInfo info) async {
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
        if (bytes.length != length) throw const FormatException('Truncated stylesheet');
        sheets.add(utf8.decode(bytes).replaceFirst('\uFEFF', ''));
      } finally {
        await source.close();
      }
    }
    return parse(sheets);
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
        final style = safeDictionaryInlineStyle(declarations);
        if (style == const TextStyle()) continue;
        for (final item in selectors.split(',')) {
          final selector = _Selector.parse(item.trim());
          if (selector == null) continue;
          rules.add(_Rule(selector, style, rules.length));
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
  final int order;
  const _Rule(this.selector, this.style, this.order);
}

/// Only inert typography declarations. Never interpret URLs, escapes,
/// colors, fonts, sizing, layout, visibility or external resources.
TextStyle safeDictionaryInlineStyle(String? css) {
  if (css == null || css.length > 1024) return const TextStyle();
  FontWeight? weight;
  FontStyle? fontStyle;
  TextDecoration? decoration;
  for (final declaration in css.split(';').take(32)) {
    final split = declaration.indexOf(':');
    if (split < 1) continue;
    final key = declaration.substring(0, split).trim().toLowerCase();
    final value = declaration.substring(split + 1).trim().toLowerCase();
    switch (key) {
      case 'font-weight':
        if (value == 'bold' || value == '700') weight = FontWeight.bold;
        if (value == 'normal' || value == '400') weight = FontWeight.normal;
        break;
      case 'font-style':
        if (value == 'italic') fontStyle = FontStyle.italic;
        if (value == 'normal') fontStyle = FontStyle.normal;
        break;
      case 'text-decoration':
        if (value == 'underline') decoration = TextDecoration.underline;
        if (value == 'line-through') decoration = TextDecoration.lineThrough;
        if (value == 'none') decoration = TextDecoration.none;
        break;
    }
  }
  return TextStyle(fontWeight: weight, fontStyle: fontStyle, decoration: decoration);
}
