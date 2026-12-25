// lib/screens/read_mode/widgets/colored_text_widget.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../features/grammar/models/grammar_category.dart';
import '../../../features/grammar/models/grammar_highlight_settings.dart';
import '../../../features/grammar/models/grammar_palette.dart';
import '../../../features/grammar/services/grammar_style_mapper.dart';
import '../../../models/color_mode.dart';
import '../../../models/read_background.dart';
import '../../../models/word_analysis.dart';
import '../../../models/word_color_style.dart';
import '../../../providers/text_provider.dart';
import '../services/read_text_action_runner.dart';
import '../services/word_range_selection.dart';
import '../services/dictionary_phrase_candidates.dart';
import '../sheets/word_actions_sheet.dart';
import 'read_text_action_hooks.dart';
import 'read_word_ipa.dart';
import 'word_mini_pop.dart';
import '../../../core/theme/tab_palette.dart';
/// Chế độ ô chữ (tô màu / IPA) của tab Đọc — mỗi từ một ô chạm được.
///
/// READ-SELECT-002 (audit 1.e — "chọn nhiều từ thường thất bại"): trước đây
/// KHÔNG có cách nào chọn nhiều từ vì mỗi từ là một `GestureDetector` và cả
/// dòng không có `SelectableText`. Giờ:
///
///  • chạm một từ  → phát âm (giữ nguyên phản xạ cũ);
///  • chạm hai lần → nghĩa nhanh (như cũ);
///  • GIỮ một từ   → vào chế độ chọn, từ đó là mỏ neo (nền đổi rõ ràng);
///  • kéo ngang khi đang giữ, hoặc chạm từ thứ hai → mở rộng vùng chọn;
///  • thanh hành động dưới vùng chọn chạy đúng [ReadTextActionRunner.run]
///    (một đường xử lý duy nhất, không nhánh thứ hai) và ghi vùng chọn vào
///    `TextProvider.selectTextWithOffsets` để phần còn lại của app thấy như
///    một selection thật;
///  • thoát: nút ✕ hoặc chạm ra ngoài (tầng dòng hỏi [WordSelectionState]).
class ColoredTextWidget extends StatefulWidget {
  final List<AnalyzedWord> words;
  final double fontSize;

  /// READ-FONT-001 — `null` = font hệ thống (mặc định).
  final String? fontFamily;

  /// AUDIT v1.30.1 (mục 4) — giãn dòng do người dùng chỉnh (TextStyle.height).
  final double lineHeight;
  final ColorMode colorMode;
  final ReadBackgroundPalette? readingPalette;
  final Color? readingSurface;
  final int lineIndex;

  /// Offset ký tự đầu của dòng trong toàn tài liệu. Truyền từ tầng dòng
  /// (`ReadModeController.getLineStartOffset`) — để widget này không phải tự
  /// đi tìm controller; `null` thì tự tính đúng công thức đó.
  final int? lineStartOffset;

  /// Căn lề của dòng (IN4: dòng dài rớt hàng thì phần rớt bị canh TRÁI
  /// trong khi hàng đầu canh giữa). Dùng để canh **từng hàng** của Wrap.
  final TextAlign textAlign;
  final Map<int, InlineSpan> wordIpa;

  const ColoredTextWidget({
    super.key,
    required this.words,
    required this.fontSize,
    /// READ-FONT-001 — `null` = font hệ thống.
    this.fontFamily,
    this.lineHeight = 1.6,
    required this.colorMode,
    this.readingPalette,
    this.readingSurface,
    required this.lineIndex,
    this.lineStartOffset,
    this.textAlign = TextAlign.left,
    this.wordIpa = const {},
  });

  @override
  State<ColoredTextWidget> createState() => _ColoredTextWidgetState();
}

class _ColoredTextWidgetState extends State<ColoredTextWidget> {
  WordRange? _range;

  /// Một GlobalKey cho mỗi ô từ — dùng để biết con trỏ đang ở từ nào khi kéo
  /// (hình chữ nhật của ô là thứ duy nhất trả lời được câu đó).
  List<GlobalKey> _wordKeys = const [];

  bool get _selecting => _range != null;

  @override
  void dispose() {
    if (WordSelectionState.activeLineIndex == widget.lineIndex) {
      WordSelectionState.deactivate();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(ColoredTextWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dòng đổi nội dung (sửa dòng, đổi tài liệu) ⇒ vùng chọn cũ vô nghĩa.
    // KHÔNG gọi clearSelection() ngay tại đây: didUpdateWidget chạy trong pha
    // build, notifyListeners() lúc này sẽ làm widget khác markNeedsBuild
    // trong lúc build; dọn local trước rồi mới dọn provider ở frame sau.
    final hadSelection = _range != null;
    if (oldWidget.lineIndex != widget.lineIndex ||
        oldWidget.words.length != widget.words.length) {
      _range = null;
      _wordKeys = const [];
      if (WordSelectionState.activeLineIndex == oldWidget.lineIndex) {
        WordSelectionState.deactivate();
      }
      if (hadSelection) {
        final staleLine = oldWidget.lineIndex;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final tp = context.read<TextProvider>();
          if (tp.selectedTextInfo?.lineIndex == staleLine) {
            tp.clearSelection();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) {
      return const SizedBox.shrink();
    }
    if (_wordKeys.length != widget.words.length) {
      _wordKeys = List<GlobalKey>.generate(
        widget.words.length,
        (_) => GlobalKey(),
      );
    }

    // Vùng chọn bị xoá ở nơi khác (nút ✕ của dòng khác, clearSelection từ
    // luồng khác) ⇒ thoát chế độ chọn cho khớp trạng thái thật của app.
    final selectionLine = context.select<TextProvider, int?>(
      (tp) => tp.selectedTextInfo?.lineIndex,
    );
    final range = _range;
    if (range != null && selectionLine != widget.lineIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _range != null) {
          setState(() => _range = null);
        }
      });
    }

    // READ-WORDSTYLE-001: đọc MỘT lần cho cả dòng (không select trong vòng
    // lặp từng từ).
    final colorStyle = context.select<TextProvider, WordColorStyle>(
      (tp) => tp.wordColorStyle,
    );

    final grammarSettings = context.select<TextProvider, GrammarHighlightSettings>(
      (tp) => tp.grammarSettings,
    );
    final palette = context.select<TextProvider, GrammarPalette>(
      (tp) => tp.activeGrammarPalette,
    );
    // Paint AFTER Wrap layout: long groups still break at every word, including
    // IPA/details at large text scales. No nested, unbreakable group Rows.
    final backgrounds = <Color>[];
    final outlines = <Color?>[];
    for (final word in widget.words) {
      final resolved = widget.colorMode == ColorMode.wordType &&
              grammarSettings.enabled
          ? GrammarStyleMapper.resolve(
              category: grammarCategoryForWord(word),
              palette: palette,
              settings: grammarSettings,
              defaultTextColor: Colors.white,
            )
          : null;
      backgrounds.add(colorStyle == WordColorStyle.fill
          ? resolved?.background ?? word.getBackgroundColor(widget.colorMode)
          : Colors.transparent);
      outlines.add(resolved?.outline);
    }
    final wrap = ReadColorWrap(
      alignment: widget.textAlign == TextAlign.center
          ? WrapAlignment.center
          : WrapAlignment.start,
      textDirection: Directionality.of(context),
      backgrounds: backgrounds,
      outlines: outlines,
      children: [
        for (var i = 0; i < widget.words.length; i++)
          _buildWord(context, i, range, colorStyle),
      ],
    );

    if (range == null) {
      // Chưa ở chế độ chọn ⇒ giữ NGUYÊN cây widget như trước (không bọc
      // thêm detector nào để không đổi phản xạ chạm/giữ của người dùng cũ).
      return wrap;
    }

    return GestureDetector(
      // Chạm vào khoảng trống giữa các ô trong vùng này = bỏ chọn; chạm vào
      // ô từ vẫn do detector của ô xử lý (con thắng cha trong gesture arena).
      behavior: HitTestBehavior.opaque,
      onTap: () => _exitSelection(clearProvider: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          wrap,
          const SizedBox(height: 6),
          _buildSelectionBar(context, range),
        ],
      ),
    );
  }

  Widget _buildWord(
    BuildContext context,
    int index,
    WordRange? range,
    WordColorStyle colorStyle,
  ) {
    final selected = range != null && range.contains(index);
    final isAnchor = range != null && range.anchorIndex == index;

    return _ColoredWord(
      key: _wordKeys[index],
      word: widget.words[index],
      ipa: widget.wordIpa[index],
      fontSize: widget.fontSize,
      fontFamily: widget.fontFamily,
      lineHeight: widget.lineHeight,
      colorMode: widget.colorMode,
      readingPalette: widget.readingPalette,
      readingSurface: widget.readingSurface,
      // READ-WORDSTYLE-001: nền màu / chỉ màu chữ / gạch chân.
      colorStyle: colorStyle,
      selected: selected,
      isAnchor: isAnchor,
      selectionActive: range != null,
      // READ-POP-003 (owner 2026-10-25): chạm một từ ⇒ phát âm + pop nhanh
      // trồi lên (không modal). Đang chọn nhiều từ ⇒ chạm từ LIỀN KỀ là mở
      // rộng vùng chọn; chạm chỗ khác là thoát chế độ chọn rồi xử lý như
      // chạm thường.
      onTap: () => _onWordTap(context, index),
      // GIỮ một từ ⇒ vào chế độ chọn nhiều từ (kéo/quẹt để chọn nhanh các
      // từ liền kề). Không còn mở pop bằng nhấn giữ như bản 2026-10-20.
      onLongPressStart: () => _startSelection(index),
      onLongPressMoveUpdate: (position) => _dragTo(position),
    );
  }

  Widget _buildSelectionBar(BuildContext context, WordRange range) {
    final selection = _selectionFor(range);
    if (selection == null) return const SizedBox.shrink();

    final anchorWord = widget.words[range.anchorIndex];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: ReadTextActionBar(
            selectedText: selection.text,
            callbacks: ReadTextActionCallbacks(
              onTranslate: (text) => ReadTextActionRunner.run(
                context,
                ReadTextAction.translate,
                selectedText: text,
              ),
              onGrammar: (text) => ReadTextActionRunner.run(
                context,
                ReadTextAction.grammar,
                selectedText: text,
              ),
              onPronounce: (text) => ReadTextActionRunner.run(
                context,
                ReadTextAction.pronounce,
                selectedText: text,
              ),
              onDictionary: (text) => ReadTextActionRunner.run(
                context,
                ReadTextAction.dictionary,
                selectedText: text,
              ),
            ),
          ),
        ),
        IconButton(
          key: const Key('read-word-selection-details'),
          tooltip: context.uiText('Từ chi tiết'),
          visualDensity: VisualDensity.compact,
          iconSize: 18,
          color: const Color(0xFF64B5F6),
          icon: const Icon(Icons.menu_book_outlined),
          onPressed: () {
            WordActionsSheet.show(
              context,
              anchorWord,
              widget.lineIndex,
              range.anchorIndex,
            );
          },
        ),
        IconButton(
          key: const Key('read-word-selection-exit'),
          tooltip: context.uiText('Thoát chọn'),
          visualDensity: VisualDensity.compact,
          iconSize: 18,
          color: Colors.white70,
          icon: const Icon(Icons.close),
          onPressed: () => _exitSelection(clearProvider: true),
        ),
      ],
    );
  }

  // ── Thao tác ────────────────────────────────────────────────────────────

  /// Chạm một từ.
  ///
  /// READ-SELECT-002 + READ-POP-003: "chế độ chọn nhiều từ THÔNG MINH — chỉ
  /// mở khi người dùng chọn các từ LIỀN KỀ nhau; chọn chỗ khác thì trở lại
  /// bình thường":
  ///   • đang chọn + chạm từ liền kề (trước/sau vùng chọn) ⇒ mở rộng;
  ///   • đang chọn + chạm từ đã nằm trong vùng ⇒ giữ nguyên (không phá);
  ///   • đang chọn + chạm từ CÁCH XA ⇒ thoát chọn rồi chạm thường.
  void _onWordTap(BuildContext context, int index) {
    // Tap nhanh luôn là thao tác đọc/tra từ, kể cả khi đang ở trạng thái
    // chọn nhiều từ. Chỉ nhấn giữ + kéo mới duy trì/mở rộng vùng chọn.
    if (_range != null) _exitSelection(clearProvider: true);
    _speak(index);
    _openMiniPop(context, index);
  }

  void _speak(int index) {
    SafeHaptics.selectionClick();
    final tp = context.read<TextProvider>();
    if (tp.currentLineIndex != widget.lineIndex) {
      tp.setCurrentLine(widget.lineIndex);
    }
    tp.speak(widget.words[index].word);
  }

  /// Mở pop nhỏ cho từ — OVERLAY không barrier, đặt cạnh đúng từ vừa chạm
  /// (owner: "cứ trồi lên như cung cấp thông tin nhanh").
  void _openMiniPop(BuildContext context, int index) {
    WordMiniPop.show(
      context,
      word: widget.words[index],
      lineIndex: widget.lineIndex,
      wordIndex: index,
      anchorRect: _wordRect(index),
      phraseCandidates: dictionaryPhraseCandidates(
        content: widget.lineIndex >= 0 && widget.lineIndex < context.read<TextProvider>().lines.length
            ? context.read<TextProvider>().lines[widget.lineIndex].content
            : '',
        words: widget.words.map((w) => w.word).toList(growable: false),
        wordIndex: index,
      ),
      onSelectMore: () => _startSelection(index),
    );
  }

  /// Hình chữ nhật (toạ độ toàn cục) của ô từ — để pop đặt cạnh từ.
  Rect? _wordRect(int index) {
    if (index < 0 || index >= _wordKeys.length) return null;
    final renderObject = _wordKeys[index].currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  void _startSelection(int index) {
    final range = resolveWordRange(
      anchorIndex: index,
      focusIndex: index,
      wordCount: widget.words.length,
    );
    if (range == null) return;
    // Pop nhanh và chế độ chọn không sống cùng lúc (pop che chữ đang bôi).
    WordMiniPop.dismiss();
    SafeHaptics.selectionClick();
    final tp = context.read<TextProvider>();
    if (tp.currentLineIndex != widget.lineIndex) {
      tp.setCurrentLine(widget.lineIndex);
    }
    WordSelectionState.activate(widget.lineIndex);
    setState(() => _range = range);
    _publishSelection(range);
  }

  void _extendTo(int index) {
    final range = _range;
    if (range == null) return;
    final next = resolveWordRange(
      anchorIndex: range.anchorIndex,
      focusIndex: index,
      wordCount: widget.words.length,
    );
    if (next == null || next.focusIndex == range.focusIndex) return;
    SafeHaptics.selectionClick();
    setState(() => _range = next);
    _publishSelection(next);
  }

  /// Kéo khi vẫn đang giữ: từ dưới con trỏ (hoặc từ gần nhất) là đầu kéo mới.
  void _dragTo(Offset globalPosition) {
    final range = _range;
    if (range == null) return;
    final boxes = <Rect?>[];
    for (final key in _wordKeys) {
      final renderObject = key.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) {
        boxes.add(null);
        continue;
      }
      boxes.add(renderObject.localToGlobal(Offset.zero) & renderObject.size);
    }
    final index = wordIndexAtPoint(boxes: boxes, point: globalPosition);
    if (index == null) return;
    _extendTo(index);
  }

  /// Thoát chế độ chọn; `clearProvider` = xoá luôn selection của app.
  void _exitSelection({required bool clearProvider}) {
    if (WordSelectionState.activeLineIndex == widget.lineIndex) {
      WordSelectionState.deactivate();
    }
    if (_range == null) return;
    WordMiniPop.dismiss();
    if (mounted) {
      setState(() => _range = null);
    } else {
      _range = null;
    }
    if (clearProvider && mounted) {
      context.read<TextProvider>().clearSelection();
    }
  }

  /// Nội dung dòng hiện tại (để tính offset) — rỗng nếu dòng không còn.
  String _lineContent() {
    final tp = context.read<TextProvider>();
    if (widget.lineIndex < 0 || widget.lineIndex >= tp.lines.length) return '';
    return tp.lines[widget.lineIndex].content;
  }

  WordSelectionText? _selectionFor(WordRange range) {
    final selection = buildWordSelectionText(
      words: widget.words,
      start: range.start,
      end: range.end,
      lineContent: _lineContent(),
    );
    return selection;
  }

  /// Ghi vùng chọn vào [TextProvider] — phần còn lại của app (nút Dịch/Ngữ
  /// pháp ở header, lưu từ, hành động của dòng) nhìn thấy như một selection
  /// thật do người dùng bôi chọn.
  void _publishSelection(WordRange range) {
    final selection = _selectionFor(range);
    if (selection == null) return;
    final tp = context.read<TextProvider>();
    final lineStart = _lineStartOffset(tp);
    tp.selectTextWithOffsets(
      text: selection.text,
      startOffset: lineStart + selection.startOffset,
      endOffset: lineStart + selection.endOffset,
      lineIndex: widget.lineIndex,
    );
  }

  /// Offset đầu dòng — tầng dòng truyền sẵn (nguồn duy nhất:
  /// `ReadModeController.getLineStartOffset`); thiếu thì tính đúng công thức
  /// đó tại chỗ để vùng chọn vẫn có offset đúng.
  int _lineStartOffset(TextProvider tp) {
    final provided = widget.lineStartOffset;
    if (provided != null && provided >= 0) return provided;
    var offset = 0;
    for (var i = 0; i < widget.lineIndex && i < tp.lines.length; i++) {
      offset += tp.lines[i].content.length + 1;
    }
    return offset;
  }
}

class _MiniMark extends StatelessWidget {
  final Color color;
  final double width;

  const _MiniMark({required this.color, this.width = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 2,
      margin: const EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}

class _ColoredWord extends StatelessWidget {
  final AnalyzedWord word;
  final double fontSize;

  /// READ-FONT-001 — `null` = font hệ thống (mặc định).
  final String? fontFamily;
  final double lineHeight;
  final ColorMode colorMode;
  final ReadBackgroundPalette? readingPalette;
  final Color? readingSurface;

  /// READ-WORDSTYLE-001 — kiểu hiển thị màu của từ.
  final WordColorStyle colorStyle;

  /// READ-SELECT-002 — trạng thái vùng chọn nhiều từ.
  final bool selected;
  final bool isAnchor;
  final bool selectionActive;

  final InlineSpan? ipa;
  final VoidCallback onTap;
  final VoidCallback onLongPressStart;
  final void Function(Offset globalPosition) onLongPressMoveUpdate;

  const _ColoredWord({
    super.key,
    required this.word,
    this.ipa,
    required this.fontSize,

    /// READ-FONT-001 — `null` = font hệ thống.
    this.fontFamily,
    this.lineHeight = 1.6,
    required this.colorMode,
    this.readingPalette,
    this.readingSurface,
    this.colorStyle = WordColorStyle.textOnly,
    required this.selected,
    required this.isAnchor,
    required this.selectionActive,
    required this.onTap,
    required this.onLongPressStart,
    required this.onLongPressMoveUpdate,
  });

  String _colorModeDetailLabel(AnalyzedWord word, ColorMode mode) {
    switch (mode) {
      case ColorMode.none:
        return '';
      case ColorMode.wordType:
        return grammarCategoryForWord(word).shortCode;
      case ColorMode.cefrLevel:
        return word.cefrLevel.shortLabel;
      case ColorMode.difficulty:
        return word.userDifficulty?.label ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final showModeDetails = context.select<TextProvider, bool>(
      (tp) => tp.showColorModeDetails,
    );
    final grammarSettings =
        context.select<TextProvider, GrammarHighlightSettings>(
      (tp) => tp.grammarSettings,
    );
    final activePalette = context.select<TextProvider, GrammarPalette>(
      (tp) => tp.activeGrammarPalette,
    );
    final hasDifficulty = word.userDifficulty != null;

    final grammarCategory = grammarCategoryForWord(word);
    final useGrammarStyle =
        colorMode == ColorMode.wordType && grammarSettings.enabled;
    final grammarResolved = useGrammarStyle
        ? GrammarStyleMapper.resolve(
            category: grammarCategory,
            palette: activePalette,
            settings: grammarSettings,
            defaultTextColor: Colors.white,
          )
        : null;

    final baseForeground =
        grammarResolved?.foreground ?? word.getColor(colorMode);

    // READ-WORDSTYLE-001: kiểu hiển thị do người dùng chọn ở Cài đặt.
    //  • fill      = shared run background painted by ReadColorWrap
    //  • textOnly  = KHÔNG nền, chỉ đổi màu chữ (dịu mắt khi đọc lâu)
    //  • underline = KHÔNG nền, chữ màu + gạch chân màu (nhẹ nhất)
    final underlined = colorStyle == WordColorStyle.underline;
    final hasNestedUnderline = grammarResolved?.underline != null;

    // Nền vùng chọn phải rõ hơn hẳn nền tô màu từ loại (người dùng đang
    // "giữ" để chọn, không phải đang đọc màu ngữ pháp).
    final bgColor = selected
        ? TabPalette.read.color.withValues(alpha: isAnchor ? 0.45 : 0.30)
        : Colors.transparent;
    final fill = colorStyle == WordColorStyle.fill
        ? (grammarResolved?.background ?? word.getBackgroundColor(colorMode))
        : Colors.transparent;
    final effectiveSurface = readingSurface == null
        ? null
        : Color.alphaBlend(bgColor, Color.alphaBlend(fill, readingSurface!));
    final legacyTextColor =
        selected && grammarResolved == null ? Colors.white : baseForeground;
    final textColor = readingPalette?.readable(legacyTextColor, on: effectiveSurface) ??
        legacyTextColor;
    final decoration = !selected && (underlined || hasNestedUnderline)
        ? TextDecoration.underline
        : null;
    final decorationColor = hasNestedUnderline
        ? grammarResolved?.underline
        : (underlined ? baseForeground : null);

    // Recall metadata remains in the word pop/details, not four competing
    // borders/marks. Selection is an interaction overlay, not a category.
    final Border? border = isAnchor
        ? Border.all(color: TabPalette.read.color, width: 2)
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPressStart: (_) => onLongPressStart(),
      onLongPressMoveUpdate: (details) =>
          onLongPressMoveUpdate(details.globalPosition),
      child: Container(
        // Identical geometry for fill/textOnly/underline; border is painted
        // in the foreground so selecting never shifts word positions.
        padding: const EdgeInsets.symmetric(vertical: 2),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: border,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              word.word,
              style: TextStyle(
                fontSize: fontSize,
                fontFamily: fontFamily,
                color: textColor,
                fontWeight: grammarResolved?.fontWeight ??
                    (hasDifficulty
                        ? FontWeight.bold
                        : FontWeight.normal),
                decoration: decoration,
                decorationColor: decorationColor,
                decorationThickness:
                    decoration != null ? (underlined ? 1.6 : 2) : null,
                height: lineHeight,
              ),
            ),
            if (ipa != null)
              ReadWordIpa(span: ipa!, palette: readingPalette, surface: effectiveSurface),
            if (showModeDetails &&
                colorMode != ColorMode.none &&
                _colorModeDetailLabel(word, colorMode).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  _colorModeDetailLabel(word, colorMode),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: (fontSize * 0.48).clamp(11.0, 24.0).toDouble(),
                    height: 1,
                    color: readingPalette?.readable(
                          baseForeground.withValues(alpha: 0.9), on: effectiveSurface) ??
                        baseForeground.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            // A single secondary signal, never recall + difficulty stacks.
            if (hasDifficulty && colorMode != ColorMode.difficulty)
              _MiniMark(color: word.userDifficulty!.color),
          ],
        ),
      ),
    );
  }
}

/// READ-COLOR-004: one background per adjacent same-color run on each visual
/// row. RenderWrap owns wrapping/hit testing; painting never participates in
/// the gesture arena or changes child constraints/selection GlobalKeys.
class ReadColorWrap extends MultiChildRenderObjectWidget {
  final List<Color> backgrounds;
  final List<Color?> outlines;
  final WrapAlignment alignment;
  final TextDirection textDirection;

  const ReadColorWrap({
    super.key,
    required this.backgrounds,
    required this.outlines,
    required this.alignment,
    required this.textDirection,
    required super.children,
  });

  @override
  RenderReadColorWrap createRenderObject(BuildContext context) =>
      RenderReadColorWrap(
        backgrounds: backgrounds,
        outlines: outlines,
        alignment: alignment,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(BuildContext context, RenderReadColorWrap renderObject) {
    renderObject
      ..backgrounds = backgrounds
      ..outlines = outlines
      ..alignment = alignment
      ..textDirection = textDirection
      ..markNeedsPaint();
  }
}

class RenderReadColorWrap extends RenderWrap {
  List<Color> backgrounds;
  List<Color?> outlines;

  RenderReadColorWrap({
    required this.backgrounds,
    required this.outlines,
    required super.alignment,
    required super.textDirection,
  }) : super(spacing: 3, runSpacing: 4);

  /// Actual painted segments, useful for geometry/count regression tests.
  List<({Rect rect, Color background, Color? outline})> get colorRuns {
    final runs = <({Rect rect, Color background, Color? outline})>[];
    RenderBox? child = firstChild;
    var index = 0;
    while (child != null) {
      final data = child.parentData! as WrapParentData;
      final rect = data.offset & child.size;
      final background = backgrounds[index];
      final outline = outlines[index];
      if (runs.isNotEmpty &&
          runs.last.background == background &&
          runs.last.outline == outline &&
          runs.last.rect.top == rect.top) {
        final previous = runs.removeLast();
        runs.add((rect: previous.rect.expandToInclude(rect),
          background: background, outline: outline));
      } else {
        runs.add((rect: rect, background: background, outline: outline));
      }
      index++;
      child = data.nextSibling;
    }
    return runs;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final run in colorRuns) {
      final shape = RRect.fromRectAndRadius(
        run.rect.shift(offset), const Radius.circular(12));
      if (run.background.a > 0) {
        context.canvas.drawRRect(shape, Paint()..color = run.background);
      }
      if (run.outline case final color?) {
        context.canvas.drawRRect(shape.deflate(0.5), Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
      }
    }
    super.paint(context, offset);
  }
}
