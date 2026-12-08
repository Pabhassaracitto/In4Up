import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/material.dart' as material;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import '../services/dictionary_service.dart';
import '../services/dict_entry_links.dart';
import '../services/dict_image_policy.dart';
import '../services/dict_css_policy.dart';
export '../services/dict_css_policy.dart' show safeDictionaryInlineStyle;
import '../services/mdd_reader.dart';
import 'dict_source_images.dart';
import 'dict_source_styles.dart';
import 'dict_source_original.dart';
import 'dict_source_audio.dart';

/// Separate source entries, without the lossy sense limits of the quick view.
/// Safe text subset plus optional bounded MDD images, not a full renderer:
/// no scripts, network, or arbitrary HTML-provided paths are executed.
///
/// Mỗi bộ có [DictViewMode] riêng: `fast` chỉ văn bản, `auto` văn bản + nút mở
/// bản gốc, `original` đưa nút bản gốc lên trước và làm nổi bật. Văn bản sạch
/// luôn còn để dự phòng khi WebView/MDD lỗi.
class DictSourceEntries extends StatelessWidget {
  final List<DictEntry> entries;
  final bool initiallyExpanded;
  final void Function(String word, String dictId)? onLookupWord;

  const DictSourceEntries({
    super.key,
    required this.entries,
    this.initiallyExpanded = false,
    this.onLookupWord,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final infos = DictionaryService.instance.dictionaries;
    final names = <String, String>{
      for (final info in infos) info.id: info.name,
    };
    final viewModes = <String, DictViewMode>{
      for (final info in infos) info.id: info.viewMode,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 16),
        Text(
          context.uiText('Nội dung theo từng từ điển'),
          style: const TextStyle(
            color: Color(0xFF90CAF9),
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.uiText('Ảnh, âm thanh MDD và kiểu chữ CSS thử nghiệm.'),
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        for (final entry in entries)
          _entryTile(context, entry, names, viewModes),
      ],
    );
  }

  Widget _entryTile(
    BuildContext context,
    DictEntry entry,
    Map<String, String> names,
    Map<String, DictViewMode> viewModes,
  ) {
    final name = names[entry.dictId] ?? entry.dictId;
    final viewMode = viewModes[entry.dictId] ?? DictViewMode.auto;
    final showOriginal =
        DictSourceOriginal.supported && viewMode != DictViewMode.fast;
    void openOriginal() {
      material.Navigator.of(context).push(
        material.MaterialPageRoute<void>(
          builder: (_) => DictSourceOriginalPage(
            entry: entry,
            dictionaryName: name,
          ),
        ),
      );
    }

    return ExpansionTile(
      key: ObjectKey(entry),
      initiallyExpanded: initiallyExpanded,
      tilePadding: EdgeInsets.zero,
      collapsedIconColor: Colors.white70,
      iconColor: const Color(0xFF90CAF9),
      title: Text(
        name,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      children: <Widget>[
        if (showOriginal) ...<Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: viewMode == DictViewMode.original
                ? FilledButton.icon(
                    onPressed: openOriginal,
                    icon: const Icon(Icons.open_in_full, size: 16),
                    label: Text(
                      context.uiText('Mở bản gốc (CSS đầy đủ)'),
                    ),
                  )
                : TextButton.icon(
                    onPressed: openOriginal,
                    icon: const Icon(Icons.open_in_full, size: 16),
                    label: Text(
                      context.uiText('Mở bản gốc (CSS đầy đủ)'),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
        ],
        DictSourceStyles(
          dictId: entry.dictId,
          contentBuilder: (context, css) => DictSourceImages(
            dictId: entry.dictId,
            definition: entry.definition,
            contentBuilder: (context, images) {
              final spans = dictionaryTextSpans(
                entry.definition,
                images: images,
                css: css,
                imageError: context.uiText(
                  'Không thể hiển thị một số ảnh từ điển.',
                ),
              );
              const style =
                  TextStyle(color: Colors.white, fontSize: 14.5, height: 1.6);
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                // SelectableText.rich accepts TextSpan only, not WidgetSpan.
                // SelectionArea allows the validated inline image widgets.
                child: images.isEmpty
                    ? SelectableText.rich(spans, style: style)
                    : material.SelectionArea(
                        child: material.Text.rich(spans, style: style),
                      ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        DictSourceAudio(
          dictId: entry.dictId,
          definition: entry.definition,
          audioPath: entry.audioPath,
        ),
        if (onLookupWord != null &&
            DictEntryLinks.extract(entry.definition).isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final target
                    in DictEntryLinks.extract(entry.definition))
                  ActionChip(
                    label: material.Text(target),
                    onPressed: () => onLookupWord!(target, entry.dictId),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Render a safe, non-executable HTML subset as selectable text. No HTML
/// attributes are interpreted except a strict, inert inline typography subset;
/// resource requests and JavaScript are impossible.
/// Whitespace inside preformatted blocks is retained; normal HTML whitespace
/// is collapsed. No sense/example truncation or cross-dictionary deduplication.
TextSpan dictionaryTextSpans(String definition, {
  Map<String, ImageProvider> images = const {},
  String imageError = '',
  DictCssPolicy css = DictCssPolicy.empty,
}) {
  // MDX record terminators are not visible content; older SQLite imports may
  // still contain them even after newer parsers are deployed.
  definition = definition.replaceFirst(RegExp(r'\x00+$'), '');
  if (!RegExp(r'<[a-zA-Z!/][^>]*>').hasMatch(definition)) {
    return TextSpan(text: definition);
  }
  final fragment = html.parseFragment(definition);
  final spans = <InlineSpan>[];
  const blocked = <String>{
    'script', 'style', 'head', 'iframe', 'object', 'embed', 'svg',
    'audio', 'video', 'template', 'form', 'noscript',
  };
  const blocks = <String>{
    'p', 'div', 'section', 'article', 'li', 'tr', 'blockquote', 'pre',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'ul', 'ol', 'table', 'dt', 'dd',
  };
  var breakLevel = 2; // 0 = text, 1 = line, 2 = paragraph
  final listCounters = <int?>[];
  var inlineImages = 0;
  void lineBreak({bool paragraph = false}) {
    final target = paragraph ? 2 : 1;
    if (breakLevel < target) {
      spans.add(TextSpan(text: '\n' * (target - breakLevel)));
      breakLevel = target;
    }
  }

  void addText(String text, TextStyle style) {
    if (text.isEmpty) return;
    spans.add(TextSpan(text: text, style: style));
    breakLevel = text.endsWith('\n\n') ? 2 : text.endsWith('\n') ? 1 : 0;
  }

  void visit(dom.Node node, TextStyle style, bool pre, int depth) {
    if (depth > 100) return;
    if (node is dom.Text) {
      final text = pre ? node.data : node.data.replaceAll(RegExp(r'\s+'), ' ');
      if (text.isNotEmpty && !(breakLevel > 0 && text.trim().isEmpty)) {
        addText(text, style);
      }
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName?.toLowerCase() ?? '';
    if (blocked.contains(tag)) return;
    if (tag == 'img') {
      final key = MddReader.normalizeReference((node.attributes['src'] ?? '').trim());
      final provider = key == null ? null : images[key];
      if (provider != null && inlineImages < DictImagePolicy.maxImages) {
        inlineImages++;
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260, maxHeight: 220),
            child: Image(image: provider, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(imageError)),
          ),
        ));
        breakLevel = 0;
      }
      return;
    }
    if (tag == 'br') {
      lineBreak();
      return;
    }
    if (tag == 'hr') {
      lineBreak(paragraph: true);
      return;
    }
    if (blocks.contains(tag) &&
        !<String>{'li', 'tr', 'dt', 'dd'}.contains(tag)) {
      lineBreak(paragraph: true);
    }
    // Preserve cell boundaries without interpreting untrusted CSS or HTML attributes.
    if (tag == 'td' || tag == 'th') {
      final previous = node.previousElementSibling;
      if (previous != null && (previous.localName == 'td' || previous.localName == 'th')) {
        addText('  |  ', style);
      }
    }
    if (tag == 'ol' || tag == 'ul') {
      listCounters.add(tag == 'ol' ? 0 : null);
    }
    if (tag == 'li') {
      var marker = '• ';
      if (listCounters.isNotEmpty && listCounters.last != null) {
        final next = listCounters.last! + 1;
        listCounters[listCounters.length - 1] = next;
        marker = '$next. ';
      }
      addText('${'    ' * (listCounters.length - 1)}$marker', style);
    }
    final headingSize = <String, double>{
      'h1': 21, 'h2': 19, 'h3': 17, 'h4': 16, 'h5': 15, 'h6': 15,
    }[tag];
    final tagStyle = TextStyle(
      fontWeight: <String>{'b', 'strong', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'th'}.contains(tag)
          ? FontWeight.bold : null,
      fontStyle: <String>{'i', 'em'}.contains(tag) ? FontStyle.italic : null,
      decoration: <String>{'u', 'ins'}.contains(tag) ? TextDecoration.underline : null,
      fontSize: headingSize,
      fontFamily: <String>{'code', 'kbd', 'samp', 'tt'}.contains(tag) ? 'monospace' : null,
      backgroundColor: tag == 'mark' ? const Color(0x38FFC107) : null,
    );
    final inline = safeDictionaryInlineStyle(node.attributes['style']);
    final nextStyle = style.merge(tagStyle).merge(css.styleFor(node)).merge(inline);
    for (final child in node.nodes) {
      visit(child, nextStyle, pre || tag == 'pre', depth + 1);
    }
    if (tag == 'li' || tag == 'tr' || tag == 'dt' || tag == 'dd') {
      lineBreak();
    } else if (blocks.contains(tag)) {
      lineBreak(paragraph: true);
    }
    if (tag == 'ol' || tag == 'ul') listCounters.removeLast();
  }

  for (final node in fragment.nodes) {
    visit(node, const TextStyle(), false, 0);
  }
  return TextSpan(children: spans);
}
