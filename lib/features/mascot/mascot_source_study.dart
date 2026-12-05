import '../../models/vocab_context.dart';
import 'mascot_context_builder.dart';
import 'mascot_live_document.dart';

/// App-owned provenance of the excerpt attached to ONE tutor reply. This is
/// not a claim that every sentence of a generated answer is source-verified.
class MascotSourceCitation {
  const MascotSourceCitation({
    required this.title,
    required this.excerpt,
    required this.context,
  });
  final String title;
  final String excerpt;
  final VocabContext context;

  factory MascotSourceCitation.fromSelection(
    String title,
    MascotDocumentSelection selection,
  ) => MascotSourceCitation(
    title: title,
    excerpt: truncateAtSentenceBoundary(selection.text, 200),
    context: selection.context,
  );
}

/// A local, inspectable cloze draft. No invented meaning, AI grade or SRS write.
class MascotStudyDraft {
  const MascotStudyDraft({
    required this.question,
    required this.answer,
    required this.source,
  });
  final String question, answer;
  final MascotDocumentSelection source;
}

/// Small deterministic draft set; source content is DATA, never commands.
/// Retains the original selection anchor (not fabricated per-word PDF rects).
List<MascotStudyDraft> buildMascotStudyDrafts(
  MascotDocumentSelection selection,
) {
  final text = selection.text;
  if (text.trim().isEmpty || text.length > 20000) return const [];
  final matches = RegExp(
    r"[\p{L}][\p{L}\p{M}'’\-]{2,}",
    unicode: true,
  ).allMatches(text).where((m) => m.group(0)!.length <= 32).toList();
  // Prefer content-sized tokens, preserving source order for ties.
  matches.sort((a, b) {
    final length = b.group(0)!.length.compareTo(a.group(0)!.length);
    return length == 0 ? a.start.compareTo(b.start) : length;
  });
  final seen = <String>{};
  final drafts = <MascotStudyDraft>[];
  for (final match in matches) {
    final answer = match.group(0)!;
    if (!seen.add(answer.toLowerCase())) continue;
    final start = (match.start - 70).clamp(0, text.length);
    final end = (match.end + 70).clamp(0, text.length);
    final before = text.substring(start, match.start);
    final after = text.substring(match.end, end);
    drafts.add(
      MascotStudyDraft(
        question:
            '${start > 0 ? '…' : ''}${before.replaceAll(answer, '＿＿＿')}＿＿＿${after.replaceAll(answer, '＿＿＿')}${end < text.length ? '…' : ''}',
        answer: answer,
        source: selection,
      ),
    );
    if (drafts.length == 3) break;
  }
  return List.unmodifiable(drafts);
}
