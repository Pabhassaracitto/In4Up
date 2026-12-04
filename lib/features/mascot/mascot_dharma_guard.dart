import '../../models/tipitaka_source_anchor.dart';
import 'mascot_intent_registry.dart' show mascotFoldVietnameseAccents;

/// App-supplied evidence, never a citation invented by a model. P0 deliberately
/// quotes only: a valid citation cannot prove a generated interpretation.
class MascotDharmaSource {
  final String title;
  final TipitakaSourceAnchor anchor;
  final TipitakaContextSnapshot snapshot;

  const MascotDharmaSource({
    required this.title,
    required this.anchor,
    required this.snapshot,
  });

  String get citationLabel {
    final reference = anchor.reference.trim();
    final location = reference.isNotEmpty ? reference
        : anchor.paragraphNo == null ? '' : '§ ${anchor.paragraphNo}';
    return location.isEmpty ? title : '$title · $location';
  }

  bool get isValid {
    final text = anchor.selectedText;
    return anchor.isRangeValid &&
        text.trim().isNotEmpty &&
        anchor.sourceDatabaseId != 'tipitaka:missing' &&
        anchor.sourceDatabaseId.trim().isNotEmpty &&
        title.trim().isNotEmpty &&
        anchor.endOffset - anchor.startOffset == text.length &&
        [snapshot.paliText, snapshot.translationText].any((body) =>
            anchor.endOffset <= body.length &&
            body.substring(anchor.startOffset, anchor.endOffset) == text);
  }
}

/// Structured receipt, separate from raw model history (same seam as FAQ).
/// Never send [source] to the action parser or automatically to TTS.
class MascotDharmaReceipt {
  final MascotDharmaSource? source;
  const MascotDharmaReceipt._(this.source);

  factory MascotDharmaReceipt.consult(MascotDharmaSource? source) =>
      MascotDharmaReceipt._(source?.isValid == true ? source : null);

  String get messageSource => source == null
      ? 'Sara chưa đủ căn cứ để trả lời pháp. Hãy chọn một đoạn kinh rồi cùng tra.'
      : 'Đây là nguyên văn đoạn bạn chọn, chưa phải kết luận hay diễn giải giáo lý.';

  String get reflectionSource => 'Bạn hiểu câu nào trong đoạn này, và câu nào cần cùng tra thêm?';
}

/// Best-effort routing backstop, NOT a semantic safety classifier. The explicit
/// reader consultation is the guaranteed P0 boundary. Sticky session scope in
/// the controller protects follow-ups that omit religious keywords.
bool isMascotDharmaQuestion(String text) {
  final folded = mascotFoldVietnameseAccents(text).toLowerCase();
  return RegExp(
    r'\b(phat|phap|kinh|nghiep|nie[t]? ban|vo nga|vo thuong|tu dieu de|bat chanh dao|thien|giac ngo|luan hoi|buddha|buddhism|buddhist|dhamma|dharma|sutta|sutra|tipitaka|karma|kamma|nibbana|nirvana|rebirth|enlightenment|meditation|impermanence|anatta|anicca|dukkha|emptiness|four noble truths|dependent origination)\b',
  ).hasMatch(folded) ||
      RegExp(r'佛|法义|法義|涅槃|业力|業力|无我|無我|बुद्ध|धर्म|निर्वाण|कर्म|බුදු|ධර්ම|නිවන්|කර්ම').hasMatch(text);
}
