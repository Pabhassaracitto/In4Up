import 'package:in4up/core/language/localized_material.dart';
import '../services/vocabulary/local_expression_lexicon.dart';

/// Dictionary-like learning content stays in its original language. Chrome is
/// localized. Never treats a possible literal/idiomatic reading as certainty.
class LocalExpressionSuggestions extends StatelessWidget {
  const LocalExpressionSuggestions({super.key, required this.text,
    required this.language, this.onSelected});
  final String text;
  final String language;
  final ValueChanged<LocalExpression>? onSelected;

  @override
  Widget build(BuildContext context) {
    final matches = LocalExpressionLexicon.detect(text, language: language);
    if (matches.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      title: const Text('Nghĩa cụm từ từ dữ liệu cục bộ'),
      children: [
        const Text('Chỉ là nghĩa có thể có, không phải kết luận. Hãy kiểm tra ngữ cảnh. Từ điển Anh nhỏ, không dùng mạng.'),
        for (final match in matches) ListTile(
          title: Text(match.surface),
          subtitle: Text('${match.entry.kind} · ${match.entry.gloss}\n${match.entry.provenance}'),
          trailing: onSelected != null && match.start == 0 && match.end == text.length
              ? IconButton(
                  tooltip: context.uiText('Chọn nghĩa cụm này'),
                  icon: const Icon(Icons.add_task),
                  onPressed: () => onSelected!(match.entry),
                ) : null,
        ),
      ],
    );
  }
}
