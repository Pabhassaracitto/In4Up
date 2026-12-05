// lib/models/translation_display_mode.dart
enum TranslationDisplayMode {
  /// Hide translation
  hidden,

  /// Original text above, translation below (1 column)
  stackedBelow,

  /// 2 columns: original | translation
  sideBySide,

  /// I4U-20-80 — trộn 80/20: 80% nền là ngôn ngữ quen, 20% từ khóa của
  /// ngôn ngữ mới được chèn vào đúng ngữ cảnh (theo chiều nền do
  /// [TextProvider.mixed8020Inverse] định).
  mixed8020,
}
