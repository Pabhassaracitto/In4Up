import 'package:in4up/core/language/localized_material.dart';

import 'dictionary_screen.dart';

/// Never silently cut a selection: a four-word headword must stay four words.
const int maxDictionarySelectionRunes = 256;

String? dictionarySelectionQuery(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty ||
      trimmed.runes.take(maxDictionarySelectionRunes + 1).length >
          maxDictionarySelectionRunes) return null;
  return trimmed;
}

/// User-initiated lookup only. The selected source remains unchanged.
///
/// [language] — THƯ-52: ngôn ngữ của chữ đã chạm. Có giá trị thì màn Từ điển
/// chỉ tra các bộ khai `sourceLang` khớp ngôn ngữ đó; `null` giữ hành vi cũ
/// (mọi bộ đang bật).
void openDictionarySelection(
  BuildContext context,
  String text, {
  required String source,
  String? language,
}) {
  final query = dictionarySelectionQuery(text);
  if (query == null) {
    if (text.trim().isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(context.uiText('Chọn tối đa 256 ký tự để tra từ điển.')),
      ));
    }
    return;
  }
  DictionaryScreen.open(context, query: query, source: source, language: language);
}
