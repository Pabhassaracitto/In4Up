// lib/widgets/shadowing/pronunciation_result.dart
// Widget hiển thị kết quả phát âm đầy đủ

import 'package:in4up/core/language/localized_material.dart';

import '../../../providers/text_provider.dart';
import '../../shadowing/models/shadowing_result.dart';
import 'package:provider/provider.dart';
import 'word_feedback_view.dart';
import '../../../core/theme/app_colors.dart';

class PronunciationResultView extends StatelessWidget {
  final ShadowingResult result;
  final VoidCallback? onTryAgain;
  final VoidCallback? onPlayRecording;

  const PronunciationResultView({
    super.key,
    required this.result,
    this.onTryAgain,
    this.onPlayRecording,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Overall Score Card
          _buildScoreCard(context),

          const SizedBox(height: 20),

          // PRON-DIFF-001: cùng khối "từng từ / từng âm" với tab Nói (kế thừa
          // một widget) — trước đây mỗi từ một thẻ PhonemeDisplay mà mọi âm vị
          // cùng một điểm, không chỉ ra âm nào sai.
          WordFeedbackView(
            items: WordFeedbackItem.fromResult(result),
            phonemeMode: WordFeedbackAnalysis.phonemeModeFor(result.originalText),
            extraWordCount: result.extraWordCount,
            recognizedText: result.recognizedText,
            onSpeakWord: (word) => context.read<TextProvider>().speak(word),
          ),

          const SizedBox(height: 20),

          // Action buttons
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildScoreCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            result.scoreColor.withValues(alpha: 0.2),
            result.scoreColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: result.scoreColor.withValues(alpha: 0.5),
          width: 2,
        ),
      ),
      child: Column(
        children: [
          // Trophy/Star icon
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  result.scoreColor,
                  result.scoreColor.withValues(alpha: 0.7)
                ],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getScoreIcon(),
              size: 40,
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 16),

          // Score
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${result.overallScorePercent}',
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.bold,
                  color: result.scoreColor,
                ),
              ),
              Text(
                '%',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: result.scoreColor.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Grade
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: result.scoreColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Grade: ${result.overallGrade}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Stats row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _StatItem(
                icon: Icons.check_circle,
                label: 'Từ đúng',
                value: '${result.correctWordCount}/${result.totalWordCount}',
                color: AppColors.success,
              ),
              _StatItem(
                icon: Icons.speed,
                label: 'Tempo',
                value: '${result.tempoRatio.toStringAsFixed(1)}x',
                color: Colors.orange,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Feedback
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  _getFeedbackIcon(),
                  color: result.scoreColor,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.uiText(result.feedbackMessage),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Row(
      children: [
        if (onPlayRecording != null)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onPlayRecording,
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Nghe lại bản ghi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.green,
                side: const BorderSide(color: Colors.green),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        if (onPlayRecording != null && onTryAgain != null)
          const SizedBox(width: 12),
        if (onTryAgain != null)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: onTryAgain,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.categoryPhoneme,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
      ],
    );
  }

  IconData _getScoreIcon() {
    if (result.overallScorePercent >= 90) return Icons.emoji_events;
    if (result.overallScorePercent >= 75) return Icons.star;
    if (result.overallScorePercent >= 60) return Icons.thumb_up;
    return Icons.trending_up;
  }

  IconData _getFeedbackIcon() {
    if (result.overallScorePercent >= 90) return Icons.celebration;
    if (result.overallScorePercent >= 75) return Icons.thumb_up;
    if (result.overallScorePercent >= 60) return Icons.psychology;
    return Icons.fitness_center;
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[500],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
