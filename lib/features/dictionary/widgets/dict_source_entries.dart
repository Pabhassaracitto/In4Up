import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/material.dart' as material;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../models/dict_entry.dart';
import '../models/dict_info.dart';
import '../services/dictionary_service.dart';
import '../services/dict_audio_playback.dart';
import '../services/dict_audio_policy.dart';
import '../services/dict_entry_links.dart';
import '../services/dict_image_policy.dart';
import '../services/dict_css_policy.dart';
export '../services/dict_css_policy.dart' show safeDictionaryInlineStyle;
import '../services/dict_media_issue.dart';
import '../services/mdd_reader.dart';
import 'dict_media_issue_text.dart';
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
///
/// Âm thanh nằm ĐÚNG vị trí `sound://`/`<audio>` trong câu; chỉ khoá audio
/// không xuất hiện trong HTML (ví dụ `audioPath`) mới rơi xuống nút cuối khối.
class DictSourceEntries extends StatefulWidget {
  /// Chặn entry MDX lỗi vài MB làm parse HTML/ảnh/audio lặp nhiều lần trên
  /// UI isolate. Nội dung thật của một entry hiếm khi vượt 512k ký tự.
  static const int maxDisplayDefinitionCharacters = 512 * 1024;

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
  State<DictSourceEntries> createState() => _DictSourceEntriesState();
}

class _DictSourceEntriesState extends State<DictSourceEntries> {
  DictAudioPlayback? _audio;
  String? _audioDictId;
  String? _audioKey;
  DictMediaIssue? _audioIssue;
  String? _audioIssueCode;
  String? _audioIssueDictId;
  int _audioGeneration = 0;

  Future<void> _playAudio(String dictId, String key) async {
    final same = _audio != null && _audioDictId == dictId && _audioKey == key;
    if (same) {
      await _stopAudio();
      return;
    }
    final generation = ++_audioGeneration;
    final previous = _audio;
    _audio = null;
    if (mounted) {
      setState(() {
        _audioDictId = dictId;
        _audioKey = key;
        _audioIssue = null;
        _audioIssueCode = null;
        _audioIssueDictId = null;
      });
    }
    if (previous != null) {
      try {
        await previous.cancel();
      } catch (_) {
        // Previous playback is already gone; the new one may still start.
      }
    }
    if (!mounted || generation != _audioGeneration) return;
    final task = DictAudioPlayback(dictId, key);
    _audio = task;
    try {
      await task.done;
    } catch (error) {
      if (!mounted || generation != _audioGeneration) return;
      setState(() {
        _audioIssue = dictionaryMediaIssue(error);
        _audioIssueCode = dictionaryMediaCode(error);
        _audioIssueDictId = dictId;
      });
    }
    if (!mounted || generation != _audioGeneration) return;
    setState(() {
      _audio = null;
      _audioDictId = null;
      _audioKey = null;
    });
  }

  Future<void> _stopAudio() async {
    _audioGeneration++;
    final task = _audio;
    _audio = null;
    if (mounted) {
      setState(() {
        _audioDictId = null;
        _audioKey = null;
      });
    }
    if (task != null) {
      try {
        await task.cancel();
      } catch (_) {}
    }
  }

  @override
  void didUpdateWidget(covariant DictSourceEntries oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) {
      _audioGeneration++;
      final task = _audio;
      _audio = null;
      _audioDictId = null;
      _audioKey = null;
      if (task != null) unawaited(task.cancel());
    }
  }

  @override
  void dispose() {
    _audioGeneration++;
    final task = _audio;
    _audio = null;
    if (task != null) unawaited(task.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) return const SizedBox.shrink();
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
        // DICT-CONTRAST-001 — chip chọn "Bản gốc" NGAY DƯỚI tiêu đề.
        //
        // Vì sao: nút mở bản gốc đã có trong từng ExpansionTile (luôn hiện
        // kể cả khi thu gọn), NHƯNG khối này nằm trên cùng sheet và có thể
        // dài tới 8 từ điển ⇒ nút quan trọng nhất bị đẩy xuống dưới, người
        // dùng phải kéo mới chọn được. Chip ở đây là đường tắt một chạm.
        //
        // Chỉ hiện từ điển HỖ TRỢ bản gốc và ĐANG CÓ entry cho từ này.
        if (DictSourceOriginal.supported) _originalChips(context, names),
        const SizedBox(height: 4),
        Text(
          context.uiText('Ảnh, âm thanh MDD và kiểu chữ CSS thử nghiệm.'),
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        for (final entry in widget.entries)
          _entryTile(context, entry, names, viewModes),
      ],
    );
  }

  /// Hàng chip mở thẳng "bản gốc" của từng từ điển đang có entry.
  ///
  /// Cuộn ngang để không tràn ở khung 320 dp. Bấm 1 lần là mở trang bản gốc
  /// của đúng từ điển đó (không phải chọn trong danh sách dài bên dưới).
  Widget _originalChips(BuildContext context, Map<String, String> names) {
    // Giữ thứ tự xuất hiện của entries, mỗi từ điển một chip.
    final seen = <String>{};
    final dictIds = <String>[];
    for (final entry in widget.entries) {
      // Chỉ hiện chip cho từ điển ĐÃ ĐĂNG KÝ (có tên hiển thị thật). Từ điển
      // chưa đăng ký chỉ có id thô — hiện id không giúp người dùng chọn, và
      // còn làm trùng nhãn với tiêu đề ExpansionTile bên dưới.
      if (!names.containsKey(entry.dictId)) continue;
      if (seen.add(entry.dictId)) dictIds.add(entry.dictId);
    }
    if (dictIds.isEmpty) return const material.SizedBox.shrink();
    return material.Padding(
      padding: const material.EdgeInsets.only(top: 8),
      child: material.SingleChildScrollView(
        scrollDirection: material.Axis.horizontal,
        child: material.Row(
          children: <material.Widget>[
            for (final dictId in dictIds)
              material.Padding(
                padding: const material.EdgeInsets.only(right: 8),
                child: material.ActionChip(
                  avatar:
                      const material.Icon(material.Icons.open_in_full, size: 16),
                  label: Text(names[dictId] ?? dictId),
                  tooltip: context.uiText('Mở bản gốc (CSS đầy đủ)'),
                  onPressed: () {
                    // Mở entry ĐẦU TIÊN của từ điển này cho từ đang tra.
                    final entry = widget.entries.firstWhere(
                      (candidate) => candidate.dictId == dictId,
                    );
                    material.Navigator.of(context).push(
                      material.MaterialPageRoute<void>(
                        builder: (_) => DictSourceOriginalPage(
                          entry: entry,
                          dictionaryName: names[dictId] ?? dictId,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _inlineAudioButton(
    BuildContext context,
    String dictId,
    String key,
  ) {
    final playing = _audio != null && _audioDictId == dictId && _audioKey == key;
    return material.IconButton(
      tooltip: context.uiText('Phát âm MDD'),
      onPressed: () => _playAudio(dictId, key),
      padding: material.EdgeInsets.zero,
      visualDensity: material.VisualDensity.compact,
      constraints: const material.BoxConstraints.tightFor(
        width: 32,
        height: 32,
      ),
      iconSize: 18,
      icon: playing
          ? const SizedBox(
              width: 14,
              height: 14,
              child: material.CircularProgressIndicator(strokeWidth: 2),
            )
          : const material.Icon(material.Icons.volume_up_outlined),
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
    final definition = entry.definition.length <=
            DictSourceEntries.maxDisplayDefinitionCharacters
        ? entry.definition
        : entry.definition.substring(
            0,
            DictSourceEntries.maxDisplayDefinitionCharacters,
          );
    // Khoá audio có mặt trong HTML sẽ được chèn đúng vị trí; khoá chỉ có ở
    // `audioPath` vẫn dùng nút cuối khối làm dự phòng.
    final inlineAudioKeys = DictAudioPolicy.extract(definition).toSet();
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
      initiallyExpanded:
          widget.initiallyExpanded || viewMode == DictViewMode.original,
      tilePadding: material.EdgeInsets.zero,
      collapsedIconColor: Colors.white70,
      iconColor: const Color(0xFF90CAF9),
      title: material.Row(
        children: <material.Widget>[
          material.Expanded(
            child: Text(
              name,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
          // Nút mở bản gốc luôn thấy được, kể cả khi mục đang thu gọn.
          if (showOriginal)
            material.IconButton(
              tooltip: context.uiText('Mở bản gốc (CSS đầy đủ)'),
              onPressed: openOriginal,
              padding: material.EdgeInsets.zero,
              visualDensity: material.VisualDensity.compact,
              constraints: const material.BoxConstraints.tightFor(
                width: 34,
                height: 34,
              ),
              iconSize: 18,
              icon: const material.Icon(material.Icons.open_in_full),
            ),
        ],
      ),
      children: <Widget>[
        if (showOriginal && viewMode == DictViewMode.original) ...<Widget>[
          material.Align(
            alignment: material.Alignment.centerLeft,
            child: FilledButton.icon(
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
            definition: definition,
            contentBuilder: (context, images) {
              final spans = dictionaryTextSpans(
                definition,
                images: images,
                css: css,
                imageError: context.uiText(
                  'Không thể hiển thị một số ảnh từ điển.',
                ),
                audioButtonBuilder: (key) =>
                    _inlineAudioButton(context, entry.dictId, key),
                inlineAudioKeys: inlineAudioKeys,
              );
              const style =
                  TextStyle(color: Colors.white, fontSize: 14.5, height: 1.6);
              final hasInlineWidgets =
                  images.isNotEmpty || inlineAudioKeys.isNotEmpty;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                // SelectableText.rich accepts TextSpan only, not WidgetSpan.
                // SelectionArea allows the validated inline image/audio widgets.
                child: hasInlineWidgets
                    ? material.SelectionArea(
                        child: material.Text.rich(spans, style: style),
                      )
                    : SelectableText.rich(spans, style: style),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        DictSourceAudio(
          dictId: entry.dictId,
          definition: definition,
          audioPath: entry.audioPath,
          excludeKeys: inlineAudioKeys,
        ),
        if (_audioIssue != null && _audioIssueDictId == entry.dictId)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${dictMediaIssueText(context, _audioIssue!)}'
              '${_audioIssueCode == null ? '' : ' [$_audioIssueCode]'}',
              style: TextStyle(color: Colors.grey[400], fontSize: 12),
            ),
          ),
        if (widget.onLookupWord != null &&
            DictEntryLinks.extract(definition).isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          material.Align(
            alignment: material.Alignment.centerLeft,
            child: material.Wrap(
              spacing: 6,
              runSpacing: 4,
              children: <Widget>[
                for (final target in DictEntryLinks.extract(definition))
                  ActionChip(
                    label: material.Text(target),
                    onPressed: () =>
                        widget.onLookupWord!(target, entry.dictId),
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
TextSpan dictionaryTextSpans(
  String definition, {
  Map<String, ImageProvider> images = const {},
  String imageError = '',
  DictCssPolicy css = DictCssPolicy.empty,
  Widget Function(String key)? audioButtonBuilder,
  Set<String>? inlineAudioKeys,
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
  final playedAudio = <String>{};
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
    // Audio nằm đúng vị trí trong câu, không gom xuống đáy. Chỉ tạo widget
    // khi caller cung cấp builder (màn chi tiết); hàm text thuần vẫn bỏ qua.
    if (tag == 'audio') {
      if (audioButtonBuilder != null) {
        final keys = <String>[];
        final src = DictAudioPolicy.key(node.attributes['src'] ?? '');
        if (src != null) keys.add(src);
        for (final child in node.children) {
          if (child.localName?.toLowerCase() != 'source') continue;
          final nested =
              DictAudioPolicy.key(child.attributes['src'] ?? '');
          if (nested != null) keys.add(nested);
        }
        for (final key in keys) {
          if (!playedAudio.add(key)) continue;
          inlineAudioKeys?.add(key);
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: audioButtonBuilder(key),
          ));
          breakLevel = 0;
        }
      }
      return;
    }
    if (blocked.contains(tag)) return;
    if (tag == 'a') {
      final key = DictAudioPolicy.key(
        node.attributes['href'] ?? '',
        requireScheme: true,
      );
      if (key != null && audioButtonBuilder != null) {
        if (playedAudio.add(key)) {
          inlineAudioKeys?.add(key);
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: audioButtonBuilder(key),
          ));
          breakLevel = 0;
        }
        return;
      }
    }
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
