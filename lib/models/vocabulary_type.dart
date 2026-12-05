import 'package:flutter/material.dart';
import 'package:in4up/l10n/app_localizations.dart';
import '../core/theme/app_colors.dart';
/// Phân loại thực thể từ vựng theo cấp bậc:
///   Sentence ⊃ Phrase ⊃ Word
enum VocabularyType {
  word,
  phrase,
  sentence,
  paragraph;

  String label(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case VocabularyType.word:
        return l10n.vocabWord;
      case VocabularyType.phrase:
        return l10n.vocabPhrase;
      case VocabularyType.sentence:
        return l10n.vocabSentence;
      case VocabularyType.paragraph:
        return l10n.vocabParagraph;
    }
  }

  String get labelEn {
    switch (this) {
      case VocabularyType.word:
        return 'Word';
      case VocabularyType.phrase:
        return 'Phrase';
      case VocabularyType.sentence:
        return 'Sentence';
      case VocabularyType.paragraph:
        return 'Paragraph';
    }
  }

  /// Màu theo ĐỘ DÀI ĐƠN VỊ — một dãy liên tục, không phải bốn màu rời.
  ///
  /// GLASS-TAB-001: trước đây bốn bậc dùng bốn màu không liên quan
  /// (`#4CAF50` xanh lá · jade · `#FF9800` cam · `#9C27B0` tím). Đọc ra như
  /// bốn thương hiệu khác nhau, và tím cuối dãy trùng vùng tab Nghe.
  /// Nay: lạnh → ấm theo độ dài, cùng chroma, dùng lại màu cấp 3 đã đo.
  Color get color {
    switch (this) {
      case VocabularyType.word:
        return AppColors.jade; // ngắn nhất — chất Sara
      case VocabularyType.phrase:
        return AppColors.success; // lam ngọc
      case VocabularyType.sentence:
        return AppColors.categoryVideo; // cam đất
      case VocabularyType.paragraph:
        return AppColors.categoryGrammar; // hồng san hô
    }
  }

  Color get bgColor {
    switch (this) {
      case VocabularyType.word:
        return AppColors.jade.withValues(alpha: 0.12);
      case VocabularyType.phrase:
        return AppColors.success.withValues(alpha: 0.12);
      case VocabularyType.sentence:
        return AppColors.categoryVideo.withValues(alpha: 0.12);
      case VocabularyType.paragraph:
        return AppColors.categoryGrammar.withValues(alpha: 0.12);
    }
  }

  IconData get icon {
    switch (this) {
      case VocabularyType.word:
        return Icons.text_fields;
      case VocabularyType.phrase:
        return Icons.short_text;
      case VocabularyType.sentence:
        return Icons.notes;
      case VocabularyType.paragraph:
        return Icons.view_headline;
    }
  }

  String get badge {
    switch (this) {
      case VocabularyType.word:
        return 'W';
      case VocabularyType.phrase:
        return 'P';
      case VocabularyType.sentence:
        return 'S';
      case VocabularyType.paragraph:
        return 'D';
    }
  }
}
