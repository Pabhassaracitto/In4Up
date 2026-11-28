import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:html/dom.dart' as dom;

import '../models/dict_info.dart';
import 'dict_mdd_resources.dart';

/// A deliberately small subset, not a browser or a general CSS parser.
class DictCssPolicy {
  static const maxFiles = 4;
  static const maxFileBytes = 64 * 1024;
  static const maxRules = 256;
  final List<_Rule> _rules;
  const DictCssPolicy._(this._rules);
  static const empty = DictCssPolicy._([]);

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

  /// Accept only simple tag, .class and #id selectors and inert typography.
  /// No nested rules, at-rules, attributes, pseudo-selectors, combinators,
  /// url(), layout or visibility. CSS cascade is limited to these selectors.
  static DictCssPolicy parse(List<String> sheets) {
    if (sheets.length > maxFiles || sheets.any((s) => utf8.encode(s).length > maxFileBytes)) {
      throw const FormatException('Dictionary stylesheet exceeds limits');
    }
    final rules = <_Rule>[];
    final selectorPattern = RegExp(r'^(?:[A-Za-z][A-Za-z0-9_-]*|[.#][A-Za-z_][A-Za-z0-9_-]*)$');
    for (final sheet in sheets) {
      final css = sheet.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
      var pos = 0;
      while (pos < css.length && rules.length < maxRules) {
        final open = css.indexOf('{', pos);
        if (open < 0) break;
        final close = css.indexOf('}', open + 1);
        if (close < 0) break;
        final selectors = css.substring(pos, open).trim();
        final declarations = css.substring(open + 1, close);
        pos = close + 1;
        if (selectors.contains('@') || declarations.contains('{')) continue;
        final style = safeDictionaryInlineStyle(declarations);
        if (style == const TextStyle()) continue;
        for (final item in selectors.split(',')) {
          final selector = item.trim();
          if (!selectorPattern.hasMatch(selector)) continue;
          rules.add(_Rule(selector, style, rules.length));
          if (rules.length >= maxRules) break;
        }
      }
    }
    rules.sort((a, b) {
      final bySpecificity = a.specificity.compareTo(b.specificity);
      return bySpecificity != 0 ? bySpecificity : a.order.compareTo(b.order);
    });
    return DictCssPolicy._(List.unmodifiable(rules));
  }

  TextStyle styleFor(dom.Element element) {
    var style = const TextStyle();
    for (final rule in _rules) {
      final selector = rule.selector;
      final matches = selector.startsWith('.')
          ? element.classes.contains(selector.substring(1))
          : selector.startsWith('#')
              ? element.id == selector.substring(1)
              : element.localName == selector.toLowerCase();
      if (matches) style = style.merge(rule.style);
    }
    return style;
  }
}

class _Rule {
  final String selector;
  final TextStyle style;
  final int order;
  const _Rule(this.selector, this.style, this.order);
  int get specificity => selector.startsWith('#') ? 100 : selector.startsWith('.') ? 10 : 1;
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
