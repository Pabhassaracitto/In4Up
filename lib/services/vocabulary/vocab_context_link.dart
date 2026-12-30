import '../../models/vocab_context.dart';
import '../../models/vocabulary_type.dart';
import '../vocab_classifier.dart';
import 'vocab_phrase_analyzer.dart';

/// Một từ/cụm nằm trong câu đang lưu. Gợi ý thôi — không phải nghĩa.
///
/// [startOffset]/[endOffset] là offset UTF-16 trong câu đã trim, chỉ khi
/// span xuất hiện đúng một lần. Nhiều lần hoặc không tìm thấy ⇒ null,
/// không bịa lần xuất hiện.
class VocabRelatedSpan {
  final String text;
  final VocabularyType type;
  final int? startOffset;
  final int? endOffset;

  const VocabRelatedSpan({
    required this.text,
    required this.type,
    this.startOffset,
    this.endOffset,
  });

  bool get hasLocatedRange =>
      startOffset != null &&
      endOffset != null &&
      endOffset! > startOffset!;
}

/// VOCAB-CONTEXT-LINK-001 — nối câu/cụm vừa lưu với từ người dùng chọn.
///
/// Tái dùng [VocabClassifier.decompose] và [VocabPhraseAnalyzer]. Không
/// mở mạng, không bịa nghĩa, không bịa vị trí nguồn.
class VocabContextLink {
  VocabContextLink._();

  static const int maxSuggestions = 40;

  static const String chooseHint =
      'Không tự lưu. Chọn từ muốn giữ cùng câu này. Không bịa nghĩa. '
      'Từ đã có chỉ gắn ngữ cảnh, không ghi đè nghĩa hay lịch sử ôn.';

  static const String alreadySavedLabel = 'Đã lưu sẵn';

  static String unavailableSourceMessage(String? sourceRefType) {
    switch (sourceRefType) {
      case 'pdfPath':
        return 'Không còn file PDF trên máy. Câu đã lưu vẫn được giữ.';
      case 'localText':
      case 'ocrImage':
      case 'ocrDocument':
        return 'Không còn tệp nguồn trên thiết bị này. Câu đã lưu vẫn được giữ.';
      default:
        return 'Không mở được nguồn này trên thiết bị. Câu đã lưu vẫn được giữ.';
    }
  }

  static String selectionKey(VocabRelatedSpan span) =>
      span.text.trim().toLowerCase();

  /// Gợi ý từ/cụm trong [text]. Câu một từ ⇒ rỗng. Không chọn sẵn.
  static List<VocabRelatedSpan> suggest(String text, {String language = 'en'}) {
    final sentence = text.trim();
    if (sentence.isEmpty) return const [];
    final type = VocabClassifier.classify(sentence);
    if (type == VocabularyType.word) return const [];

    final found = <String, VocabRelatedSpan>{};

    void put(VocabRelatedSpan span) {
      final key = selectionKey(span);
      if (key.length < 2 || key == sentence.toLowerCase()) return;
      final previous = found[key];
      if (previous == null ||
          (!previous.hasLocatedRange && span.hasLocatedRange)) {
        found[key] = span;
      }
    }

    try {
      for (final phrase in VocabPhraseAnalyzer.detect(
        sentence,
        language: language,
      )) {
        if (phrase.endOffset <= phrase.startOffset ||
            phrase.startOffset < 0 ||
            phrase.endOffset > sentence.length) {
          continue;
        }
        final surface = phrase.textIn(sentence);
        if (surface.trim().isEmpty) continue;
        if (sentence.substring(phrase.startOffset, phrase.endOffset) !=
            surface) {
          continue;
        }
        final trimmed = surface.trim();
        final lead = surface.indexOf(trimmed);
        if (lead < 0) continue;
        put(VocabRelatedSpan(
          text: trimmed,
          type: VocabularyType.phrase,
          startOffset: phrase.startOffset + lead,
          endOffset: phrase.startOffset + lead + trimmed.length,
        ));
      }
    } catch (_) {
      // Bộ ngữ pháp là gợi ý. Lỗi cục bộ không được chặn lưu câu.
    }

    final decomposed = VocabClassifier.decompose(sentence, type);
    for (final phrase in decomposed.phrases) {
      put(_spanFromToken(sentence, phrase, VocabularyType.phrase));
    }
    for (final word in decomposed.words) {
      put(_spanFromToken(sentence, word, VocabularyType.word));
    }

    final spans = found.values.toList()
      ..sort((a, b) {
        final as = a.startOffset ?? 1 << 30;
        final bs = b.startOffset ?? 1 << 30;
        final byOffset = as.compareTo(bs);
        if (byOffset != 0) return byOffset;
        return a.text.toLowerCase().compareTo(b.text.toLowerCase());
      });
    return spans;
  }

  static VocabRelatedSpan _spanFromToken(
    String sentence,
    String token,
    VocabularyType type,
  ) {
    final needle = token.trim();
    final range = _uniqueRange(sentence, needle);
    if (range == null) {
      return VocabRelatedSpan(text: needle, type: type);
    }
    return VocabRelatedSpan(
      text: sentence.substring(range.start, range.end),
      type: type,
      startOffset: range.start,
      endOffset: range.end,
    );
  }

  /// Ngữ cảnh của từ con: câu gốc + nguồn của câu khi thực sự có.
  /// Offset nguồn chỉ khi span nằm trọn trong vùng offset của câu.
  static VocabContext contextForRelated({
    required String sentence,
    required VocabRelatedSpan span,
    VocabContext? parent,
  }) {
    final original = sentence.trim();
    final anchor = span.text.trim();
    int? sourceStart;
    int? sourceEnd;
    if (span.hasLocatedRange &&
        parent != null &&
        parent.hasTextRangeHint &&
        _parentRangeCoversSentence(parent, original)) {
      final start = parent.textStartOffset! + span.startOffset!;
      final end = parent.textStartOffset! + span.endOffset!;
      if (start >= parent.textStartOffset! &&
          end <= parent.textEndOffset! &&
          end > start) {
        sourceStart = start;
        sourceEnd = end;
      }
    }

    final ref = _present(parent?.sourceRef);
    final refType = ref == null ? null : _present(parent?.sourceRefType);
    final locatedAnchor = span.hasLocatedRange &&
            span.startOffset! >= 0 &&
            span.endOffset! <= original.length
        ? original.substring(span.startOffset!, span.endOffset!)
        : (anchor.isEmpty ? null : anchor);

    return VocabContext(
      id: _contextId(parent, span, sourceStart, sourceEnd),
      sourceType: _present(parent?.sourceType) ?? 'manual',
      sourceName: _present(parent?.sourceName),
      pageOrPosition: _present(parent?.pageOrPosition),
      sourceRef: ref,
      sourceRefType: refType,
      surroundingText: original,
      encounteredAt: DateTime.now(),
      anchorText: locatedAnchor,
      pageIndexHint: parent?.pageIndexHint,
      lineIndexHint: parent?.lineIndexHint,
      textStartOffset: sourceStart,
      textEndOffset: sourceEnd,
      scrollProgressHint: parent?.scrollProgressHint,
      audioPath: _present(parent?.audioPath),
      audioStartMs: parent?.audioStartMs,
      audioEndMs: parent?.audioEndMs,
    );
  }

  static bool _parentRangeCoversSentence(VocabContext parent, String sentence) {
    final anchor = (parent.anchorText ?? '').trim();
    final surrounding = parent.surroundingText.trim();
    return anchor == sentence || surrounding == sentence;
  }

  static String _contextId(
    VocabContext? parent,
    VocabRelatedSpan span,
    int? start,
    int? end,
  ) {
    final key = selectionKey(span).replaceAll(RegExp(r'\s+'), '_');
    return 'ctx_rel_${parent?.id ?? 'manual'}_${key}_${start ?? 'na'}_${end ?? 'na'}';
  }

  static String? _present(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static _Range? _uniqueRange(String sentence, String needle) {
    final n = needle.trim().toLowerCase();
    if (n.isEmpty) return null;
    final hay = sentence.toLowerCase();
    int? only;
    var from = 0;
    while (from <= hay.length - n.length) {
      final at = hay.indexOf(n, from);
      if (at < 0) break;
      final end = at + n.length;
      if (_bounded(sentence, at, end)) {
        if (only != null) return null;
        only = at;
      }
      from = at + 1;
    }
    if (only == null) return null;
    return _Range(only, only + n.length);
  }

  static bool _bounded(String text, int start, int end) {
    return _isEdge(text, start - 1) && _isEdge(text, end);
  }

  static bool _isEdge(String text, int index) {
    if (index < 0 || index >= text.length) return true;
    final ch = text[index];
    if (RegExp(r'\s').hasMatch(ch)) return true;
    return '.,!?;:"\'()[]{}«»“”‘’–—'.contains(ch);
  }
}

class _Range {
  final int start;
  final int end;
  const _Range(this.start, this.end);
}
