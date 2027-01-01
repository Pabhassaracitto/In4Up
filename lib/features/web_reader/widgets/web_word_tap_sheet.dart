import '../../../core/theme/app_colors.dart';
import '../../../core/theme/surface_tone.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/utils/system_insets.dart';
import 'package:flutter/services.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../models/word_analysis.dart';
import '../../../providers/text_provider.dart';
import '../../../providers/vocabulary_provider.dart';
import '../../../models/vocabulary_type.dart';
import '../../../screens/read_mode/sheets/read_selection_sheets.dart';
import '../../../widgets/unified_knowledge_sheet.dart';
import '../../../widgets/vocab_entry_meta.dart';
import '../../../widgets/vocab_quick_save_sheet.dart';
import '../web_reader_controller.dart';
import '../../../core/theme/tab_palette.dart';
/// Bottom sheet hiện khi tap vào từ trong Web Reader
class WebWordTapSheet extends StatelessWidget {
  final String word;
  final AnalyzedWord? analyzed;
  final WebReaderController controller;

  const WebWordTapSheet({
    super.key,
    required this.word,
    this.analyzed,
    required this.controller,
  });

  Future<void> _saveWithDetails(
    BuildContext context,
    String cleanWord,
    String? existingMeaning,
    String? existingPhonetic,
    String? existingExample,
    VocabularyType? existingType,
  ) async {
    final sourceContext = controller.suggestedExampleForWord();
    final details = await VocabQuickSaveSheet.show(
      context,
      word: cleanWord,
      meaning: (existingMeaning ?? '').trim().isNotEmpty
          ? existingMeaning!.trim()
          : analyzed?.meaning ?? '',
      phonetic: (existingPhonetic ?? '').trim().isNotEmpty
          ? existingPhonetic!.trim()
          : analyzed?.phonetic ?? '',
      example: (existingExample ?? '').trim().isNotEmpty
          ? existingExample!.trim()
          : analyzed?.example ?? sourceContext,
      sourceContext: sourceContext,
      initialType: existingType,
    );
    if (details == null || !context.mounted) return;

    final added = controller.saveWordToWordList(
      cleanWord,
      analyzed: analyzed,
      surroundingText: sourceContext,
      meaningOverride: details.meaning,
      phoneticOverride: details.phonetic,
      exampleOverride: details.example,
      canonicalText: details.canonicalText,
      forceType: details.type,
      applyTypeToExisting: details.applyTypeToExisting,
      forceIndependent: details.type != VocabularyType.word,
      imageUrl: details.imageUrl,
    );
    final message = context.uiText(added
        ? '📚 Đã thêm "$cleanWord" vào WordList'
        : '📚 Đã bổ sung ngữ cảnh cho "$cleanWord" trong WordList');
    final messenger = ScaffoldMessenger.of(context);
    HapticFeedback.mediumImpact();
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static void show(
    BuildContext context,
    String word,
    AnalyzedWord? analyzed,
    WebReaderController controller,
  ) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => WebWordTapSheet(
        word: word,
        analyzed: analyzed,
        controller: controller,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // WEB-THUA-TU-PHAP-001: dùng khoá chuẩn hoá dùng chung (Unicode) thay vì
    // regex ASCII — regex cũ cắt dấu nên "dhammadānaṃ" thành khoá sai và
    // không khớp từ đã lưu, đúng lỗi trang Thừa Tự Pháp hay gặp (Pāḷi/Việt).
    final cleanWord = normalizeVocabKey(word);

    return Consumer<VocabularyProvider>(
      builder: (context, provider, _) {
        final existing = provider.resolveSurfaceForm(cleanWord);
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            // SAFE-EDGE-001: `max(nav, bàn phím)` — sheet có ô nhập nghĩa;
            // đọc mỗi `padding.bottom` thì khi bàn phím mở nội dung cuối bị che,
            // còn khi bàn phím đóng lại thiếu chỗ cho gesture bar.
            bottom: keyboardAwareBottomOffset(context, 16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Word + Phonetic ───────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (analyzed?.phonetic != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        analyzed!.phonetic!,
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // CEFR + WordType tags
                    if (analyzed != null)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Tag(
                            label: analyzed!.cefrLevel.shortLabel,
                            color: _cefrColor(analyzed!.cefrLevel),
                          ),
                          if (analyzed!.wordType != WordType.unknown)
                            _Tag(
                              label: analyzed!.wordType.labelVi,
                              color: analyzed!.wordType.color,
                            ),
                        ],
                      ),
                  ],
                ),
              ),

              // Speak button
              GestureDetector(
                onTap: () => controller.speakWord(cleanWord),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: TabPalette.read.color.withValues(alpha: 0.15),
                    border: Border.all(
                        color: TabPalette.read.color.withValues(alpha: 0.3)),
                  ),
                  child: Icon(Icons.volume_up_rounded,
                      color: TabPalette.read.color, size: 20),
                ),
              ),
            ],
          ),

          // ── Meaning ──────────────────────────────────────
          if (analyzed?.meaning != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Text('💡 ', style: TextStyle(fontSize: 16)),
                  Expanded(
                    child: Text(
                      analyzed!.meaning!,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final textProvider = context.read<TextProvider>();
                ReadSelectionTranslateSheet.show(
                  context,
                  text: word,
                  titleText: 'Dịch từ',
                  targetCode:
                      textProvider.translationTargetLanguage.translationCode,
                  sourceCode: textProvider.translationSourceIsPinned
                      ? textProvider.translationSourceLanguage.translationCode
                      : null,
                );
              },
              icon: const Icon(Icons.translate_rounded, size: 17),
              label: Text(context.uiText('Dịch từ')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF81C784),
                side: BorderSide(
                  color: const Color(0xFF81C784).withValues(alpha: 0.3),
                ),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),

          // ── CEFR level description ────────────────────────
          if (analyzed != null && analyzed!.cefrLevel != CEFRLevel.unknown) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _cefrColor(analyzed!.cefrLevel),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${analyzed!.cefrLevel.shortLabel} — ${context.uiText(_cefrDescVi(analyzed!.cefrLevel))}',
                  style: TextStyle(
                      color: _cefrColor(analyzed!.cefrLevel)
                          .withValues(alpha: 0.9),
                      fontSize: 12),
                ),
              ],
            ),
          ],

          if (analyzed?.userDifficulty != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.flag_rounded,
                    color: analyzed!.userDifficulty!.color, size: 14),
                const SizedBox(width: 6),
                Text(
                  context.uiText(
                    'Độ khó đã lưu: ${context.uiText(analyzed!.userDifficulty!.label)}',
                  ),
                  style: TextStyle(
                    color: analyzed!.userDifficulty!.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],

          if (analyzed?.isSaved == true ||
              analyzed?.hasSavedNotes == true ||
              analyzed?.hasDueReview == true) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (analyzed?.isSaved == true)
                  const _Tag(label: 'Đã lưu', color: AppColors.success),
                if (analyzed?.hasSavedNotes == true)
                  const _Tag(label: 'Có ghi chú', color: Colors.amber),
                if (analyzed?.hasDueReview == true)
                  const _Tag(label: 'Đến kỳ ôn', color: Colors.redAccent),
                if ((analyzed?.encounterCount ?? 0) > 1)
                  _Tag(
                    label: '${analyzed!.encounterCount} lần gặp',
                    color: const Color(0xFF64B5F6),
                  ),
              ],
            ),
          ],

          if (existing != null) ...[
            const SizedBox(height: 10),
            // READ-630-02: thông tin đầy đủ (IPA, loại, chủ đề, ngôn ngữ)
            // + sửa ngay tại đây — không mất word/context
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.2),
                ),
              ),
              child: VocabEntryMetaInfo(
                entry: existing,
                sourceWord: word,
                onEdit: () => VocabEntryEditSheet.show(context, existing),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  UnifiedKnowledgeSheet.show(context, word: existing);
                },
                icon: const Icon(Icons.hub_outlined, size: 18),
                label: const Text('Mở hồ sơ tri thức hợp nhất'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: BorderSide(
                    color: AppColors.success.withValues(alpha: 0.35),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),
          const Text(
            'Đánh dấu độ khó:',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: DifficultyLevel.values.map((level) {
              final isSelected = analyzed?.userDifficulty == level;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: GestureDetector(
                    onTap: () {
                      controller.markWordDifficulty(
                        cleanWord,
                        level,
                        analyzed: analyzed,
                      );
                      HapticFeedback.selectionClick();
                      final message = context.uiText(
                        '"$cleanWord" → ${context.uiText(level.label)}',
                      );
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.pop(context);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(message),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: level.color.withValues(alpha: isSelected ? 0.24 : 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? level.color
                              : level.color.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.flag_rounded, color: level.color, size: 14),
                          const SizedBox(height: 2),
                          Text(
                            level.label,
                            style: TextStyle(color: level.color, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // ── Actions ──────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    controller.saveWordToMemory(cleanWord, analyzed: analyzed);
                    HapticFeedback.mediumImpact();
                    final message = context.uiText(
                      '✅ Đã lưu "$cleanWord" vào Vườn Nhớ',
                    );
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(context);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(message),
                        backgroundColor: TabPalette.read.color,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: TabPalette.read.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: TabPalette.read.color.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.psychology,
                            color: TabPalette.read.color, size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Vườn Nhớ',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: TabPalette.read.color,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    final added = controller.saveWordToWordList(
                      cleanWord,
                      analyzed: analyzed,
                    );
                    HapticFeedback.mediumImpact();
                    final message = context.uiText(added
                        ? '📚 Đã thêm "$cleanWord" vào WordList'
                        : '📚 Đã bổ sung ngữ cảnh cho "$cleanWord" trong WordList');
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(context);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(message),
                        backgroundColor: const Color(0xFF2E7D32),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF43A047).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF43A047).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.library_add,
                            color: Color(0xFF43A047), size: 16),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'WordList',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFF43A047),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => _saveWithDetails(
                context,
                cleanWord,
                existing?.meaning,
                existing?.phonetic,
                existing?.example,
                existing?.vocabType,
              ),
              icon: const Icon(Icons.edit_note, size: 17),
              label: Text(context.uiText(existing == null
                  ? 'Lưu kèm IPA và ví dụ…'
                  : 'Bổ sung IPA / ví dụ…')),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF81C784),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _IconBtn(
                icon: Icons.open_in_new,
                tooltip: 'Oxford',
                onTap: () {
                  launchUrl(
                    Uri.parse(
                        'https://www.oxfordlearnersdictionaries.com/definition/english/$cleanWord'),
                    mode: LaunchMode.externalApplication,
                  );
                },
              ),
              const SizedBox(width: 6),
              _IconBtn(
                icon: Icons.copy,
                tooltip: 'Copy',
                onTap: () {
                  Clipboard.setData(ClipboardData(text: word));
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ],
      ),
        );
      },
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  const _Tag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        context.uiText(label),
        style:
            TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _IconBtn(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.uiText(tooltip),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white60, size: 18),
        ),
      ),
    );
  }
}

// Helper functions dùng explicit extension override
// tránh ambiguous_extension_member_access với CEFRLevelExtra

Color _cefrColor(CEFRLevel level) {
  switch (level) {
    case CEFRLevel.a1:
      return const Color(0xFF78909C);
    case CEFRLevel.a2:
      return const Color(0xFF42A5F5);
    case CEFRLevel.b1:
      return const Color(0xFF66BB6A);
    case CEFRLevel.b2:
      return AppColors.warning;
    case CEFRLevel.c1:
      return const Color(0xFFFF7043);
    case CEFRLevel.c2:
      return AppColors.danger;
    case CEFRLevel.unknown:
      return Colors.grey;
  }
}

String _cefrDescVi(CEFRLevel level) {
  switch (level) {
    case CEFRLevel.a1:
      return 'Sơ cấp';
    case CEFRLevel.a2:
      return 'Căn bản';
    case CEFRLevel.b1:
      return 'Trung cấp';
    case CEFRLevel.b2:
      return 'Khá';
    case CEFRLevel.c1:
      return 'Nâng cao';
    case CEFRLevel.c2:
      return 'Thành thạo';
    case CEFRLevel.unknown:
      return 'Không rõ';
  }
}
