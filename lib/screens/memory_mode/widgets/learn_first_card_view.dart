// lib/screens/memory_mode/widgets/learn_first_card_view.dart
//
// THƯ-35 · VOCAB-LEARN-FIRST-001 — «Học thẻ trước khi kiểm tra».
//
// Bước học trình bày dữ liệu ĐÃ CÓ của thẻ (từ, phiên âm, nghĩa, ví dụ,
// ngữ cảnh/nguồn, audio clip) để người học xem và nghe trước khi chủ động
// chuyển sang kiểm tra. Đây là màn hình chỉ-đọc (read-only):
//   • KHÔNG gọi grade/markCorrect/markIncorrect → không tính đúng/sai;
//   • KHÔNG tạo lịch ôn, KHÔNG ghi tiến độ, KHÔNG đụng MemoryItem;
//   • chỉ luồng đánh giá hiện có (`MemoryController.gradeCurrentCard`)
//     mới cập nhật SRS, và nó chỉ dựng ở giai đoạn KIỂM TRA.
// Fallback khi thiếu dữ liệu: nghĩa/ví dụ trống hiện nhãn «Chưa có …»;
// audio thiếu thì nút TTS vẫn dùng engine người dùng đã chọn (không tự
// chọn engine, không gửi dữ liệu ra mạng).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../providers/vocabulary_provider.dart';
import '../models/memory_context_audio_logic.dart';
import '../models/memory_item.dart';
// Extension MemoryStageExtension (emoji/primaryColor) — bắt buộc import
// trực tiếp, import chéo qua memory_item không đưa extension vào scope.
import '../models/memory_stage.dart';
import '../services/memory_source_launcher.dart';
import '../services/memory_vocab_audio.dart';

/// Màn hình học một thẻ: xem từ + nghĩa + ví dụ/nguồn + nghe, rồi bấm
/// «Chuyển sang kiểm tra». Không chấm điểm, không ghi SRS.
class LearnFirstCardView extends StatelessWidget {
  final MemoryItem item;

  /// Người học chủ động chuyển sang giai đoạn kiểm tra (setState ở presenter).
  final VoidCallback onStartTest;

  const LearnFirstCardView({
    super.key,
    required this.item,
    required this.onStartTest,
  });

  @override
  Widget build(BuildContext context) {
    final stage = item.stage;
    final meaning = (item.meaning ?? '').trim();
    final example = (item.example ?? '').trim();
    final contextLine = (item.context ?? '').trim();
    final phonetic = (item.phonetic ?? '').trim();
    final linked =
        Provider.of<VocabularyProvider?>(context, listen: false)
            ?.findByWord(item.word);
    final clip = resolveMemoryAudioClip(item, entry: linked);
    final source = resolveMemorySourceDescriptor(item, entry: linked);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Từ + phiên âm (mặt trước của bước học) ──
                Text(
                  stage.emoji,
                  style: const TextStyle(fontSize: 28),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  item.word,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: stage.primaryColor,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (phonetic.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    phonetic,
                    style: TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  context.uiText(
                    'Xem nghĩa, nghe phát âm, rồi chủ động chuyển sang kiểm tra.',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // ── Nghĩa (fallback: nhãn «Chưa có nghĩa») ──
                if (meaning.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      meaning,
                      style: const TextStyle(
                        fontSize: 16,
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  Text(
                    context.uiText('Chưa có nghĩa'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                    ),
                    textAlign: TextAlign.center,
                  ),

                // ── Ví dụ (fallback: nhãn «Chưa có ví dụ») ──
                if (example.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    context.uiText('"$example"'),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  Text(
                    context.uiText('Chưa có ví dụ'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],

                // ── Nguồn / ngữ cảnh (mở lại được nếu có) ──
                if (contextLine.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    context.uiText('📖 $contextLine'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      height: 1.5,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
                if (clip != null || source != null) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (clip != null)
                        OutlinedButton.icon(
                          key: const Key('memory-learn-play-clip'),
                          onPressed: () async {
                            final ok = await MemoryVocabAudio.instance
                                .playContextClip(clip);
                            if (!ok) {
                              await MemoryVocabAudio.instance.speakOnce(
                                item.word,
                                languageCode: linked?.language,
                              );
                            }
                          },
                          icon:
                              const Icon(Icons.graphic_eq_rounded, size: 16),
                          label: Text(
                            clip.formattedRange != null
                                ? '${context.uiText('Nghe câu gốc')} (${clip.formattedRange})'
                                : context.uiText('Nghe câu gốc'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accentRemember,
                            side: BorderSide(
                              color: AppColors.accentRemember
                                  .withValues(alpha: 0.35),
                            ),
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                      if (source != null)
                        OutlinedButton.icon(
                          key: const Key('memory-learn-open-source'),
                          onPressed: () => MemorySourceLauncher.open(
                            context,
                            descriptor: source,
                            item: item,
                          ),
                          icon: const Icon(
                            Icons.open_in_new_rounded,
                            size: 16,
                          ),
                          label: Text(
                            context.uiText(source.actionLabel),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70,
                            side: const BorderSide(
                              color: AppColors.borderSubtle,
                            ),
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),

        // ── CTA duy nhất: người học chủ động chuyển sang kiểm tra ──
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const Key('memory-learn-start-test'),
              onPressed: () {
                HapticFeedback.mediumImpact();
                onStartTest();
              },
              icon: const Icon(Icons.quiz_outlined),
              label: Text(
                context.uiText('Chuyển sang kiểm tra'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
        // Chừa đáy do FlashcardPresenter lo (SafeArea đáy) — không pad đôi.
        const SizedBox(height: 4),
      ],
    );
  }
}
