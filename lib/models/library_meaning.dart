/// A meaning imported from a Great Library pack. The pack ID and destination
/// language are kept separately from the user's editable primary meaning.
class LibraryMeaning {
  const LibraryMeaning({
    required this.packId,
    required this.targetLanguage,
    required this.text,
  });

  final String packId;
  final String targetLanguage;
  final String text;

  Map<String, String> toJson() => {
        'packId': packId,
        'targetLanguage': targetLanguage,
        'text': text,
      };

  static LibraryMeaning? tryFromJson(Object? value) {
    if (value is! Map) return null;
    final packId = value['packId'];
    final targetLanguage = value['targetLanguage'];
    final text = value['text'];
    if (packId is! String || packId.trim().isEmpty ||
        targetLanguage is! String || targetLanguage.trim().isEmpty ||
        text is! String || text.trim().isEmpty) return null;
    return LibraryMeaning(
      packId: packId,
      targetLanguage: targetLanguage,
      text: text,
    );
  }
}
