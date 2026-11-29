// lib/screens/read_mode/write_studio_widgets.dart
//
// PHASE-2 (OPT-001): tách các widget thuần của WriteStudioScreen ra khỏi
// write_studio_screen.dart (file > 3.5K dòng). Widget KHÔNG phụ thuộc state
// ngoài — chỉ nhận dữ liệu qua constructor. Tên công khai (không _) vì
// private identifier là library-scoped. Chỉ di chuyển UI; hành vi không đổi.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../../features/writing/models/writing_source_request.dart';

class HeroCard extends StatelessWidget {
  final bool hasText;
  final String? source;
  final int lineCount;

  const HeroCard({
    required this.hasText,
    required this.source,
    required this.lineCount,
  });

  @override
  Widget build(BuildContext context) {
    final currentSource = source ?? context.uiText('văn bản đang mở');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF26C6DA).withValues(alpha: 0.24),
            const Color(0xFF2196F3).withValues(alpha: 0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF26C6DA).withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.edit_square,
                  color: Color(0xFF80DEEA),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Viết · Writing Studio',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Chép, điền từ và kiểm tra khả năng nhớ theo ngữ cảnh.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  hasText ? Icons.description_outlined : Icons.warning_amber,
                  size: 18,
                  color: hasText ? const Color(0xFF4CAF50) : Colors.orange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.uiText(hasText
                        ? 'Nguồn hiện tại: $currentSource · $lineCount dòng.'
                        : 'Chưa có văn bản hoạt động. Hãy mở PDF hoặc Web Reader để chuẩn bị bài viết.'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WritingSourceHandoffCard extends StatelessWidget {
  final WritingSourceRequest request;

  const WritingSourceHandoffCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final sourceIcon = switch (request.kind) {
      WritingSourceKind.web => Icons.language_rounded,
      WritingSourceKind.pdf => Icons.picture_as_pdf_rounded,
      WritingSourceKind.text => Icons.description_outlined,
    };
    final taskLabel = switch (request.task) {
      WritingTaskType.dictation => 'Chép chính tả',
      WritingTaskType.cloze => 'Điền từ',
      WritingTaskType.rewrite => 'Viết lại ý',
      WritingTaskType.summary => 'Tóm tắt ngắn',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF4CAF50).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF4CAF50).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFF4CAF50).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(sourceIcon, color: const Color(0xFF81C784), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.isExcerpt
                      ? context.uiText('Đã nhận đoạn chọn để luyện Viết')
                      : context.uiText('Đã nhận nội dung để luyện Viết'),
                  style: const TextStyle(
                    color: Color(0xFFB9F6CA),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  request.sourceLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 7),
                Text(
                  context.uiText(
                    'Đã mở sẵn bài “$taskLabel”. Bạn vẫn có thể đổi dạng bài bên dưới.',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF81C784),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_downward_rounded,
              color: Color(0xFF81C784), size: 18),
        ],
      ),
    );
  }
}

class EmptyTextCard extends StatelessWidget {
  final VoidCallback onOpenWebReader;
  final VoidCallback onOpenPdfReader;

  const EmptyTextCard({
    required this.onOpenWebReader,
    required this.onOpenPdfReader,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          const Icon(Icons.menu_book_outlined, size: 42, color: Colors.white54),
          const SizedBox(height: 12),
          const Text(
            'Cần nguồn văn bản để bắt đầu luyện viết',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Bạn có thể nhập một bài web hoặc file PDF trước, sau đó các dạng bài viết sẽ dùng chính nội dung đó.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onOpenWebReader,
                icon: const Icon(Icons.language),
                label: const Text('Mở Web Reader'),
              ),
              ElevatedButton.icon(
                onPressed: onOpenPdfReader,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Mở PDF Reader'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ExerciseSelectorChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const ExerciseSelectorChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.35)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? color : Colors.grey[400],
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? color : Colors.grey[400],
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BlankInlineBadge extends StatelessWidget {
  final int number;
  final String answer;
  final bool reveal;

  const BlankInlineBadge({
    required this.number,
    required this.answer,
    required this.reveal,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: reveal
            ? const Color(0xFF4CAF50).withValues(alpha: 0.16)
            : const Color(0xFFFFB300).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: reveal
              ? const Color(0xFF4CAF50).withValues(alpha: 0.3)
              : const Color(0xFFFFB300).withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        reveal ? answer : '[$number]',
        style: TextStyle(
          color: reveal ? const Color(0xFF81C784) : const Color(0xFFFFB300),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class ScorePill extends StatelessWidget {
  final double score;
  final Color accent;

  const ScorePill({required this.score, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.uiText('${(score * 100).round()}%'),
        style: TextStyle(
          color: accent,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class FeedbackCard extends StatelessWidget {
  final String title;
  final Color color;
  final List<Widget> children;

  const FeedbackCard({
    required this.title,
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText(title),
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class MetricRow extends StatelessWidget {
  final String label;
  final String value;
  final bool localizeValue;

  const MetricRow({
    required this.label,
    required this.value,
    this.localizeValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              context.uiText(label),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              localizeValue ? context.uiText(value) : value,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class BlankPrompt {
  final int number;
  final int tokenIndex;
  final String answer;
  final String originalToken;

  const BlankPrompt({
    required this.number,
    required this.tokenIndex,
    required this.answer,
    required this.originalToken,
  });
}

class RankedCandidate {
  final int index;
  final double score;

  const RankedCandidate({required this.index, required this.score});
}

class DictationResult {
  final double score;
  final double orderScore;
  final double spellingScore;
  final List<String> missingWords;
  final List<String> extraWords;

  const DictationResult({
    required this.score,
    required this.orderScore,
    required this.spellingScore,
    required this.missingWords,
    required this.extraWords,
  });

  String get feedbackLabel {
    if (score >= 0.9) return 'Rất tốt · bám câu gần như hoàn chỉnh';
    if (score >= 0.75) return 'Tốt · đã nắm được phần lớn nội dung';
    if (score >= 0.55) return 'Khá · cần luyện thêm thứ tự hoặc chính tả';
    return 'Cần lặp lại · nên nghe/chép thêm vài vòng';
  }

  Color get feedbackColor {
    if (score >= 0.9) return const Color(0xFF4CAF50);
    if (score >= 0.75) return const Color(0xFF81C784);
    if (score >= 0.55) return const Color(0xFFFFB300);
    return const Color(0xFFFF7043);
  }
}

class LocalCoachInsight {
  final String summary;
  final String strength;
  final String primaryIssue;
  final String nextStep;
  final List<String> tags;
  final Color color;

  const LocalCoachInsight({
    required this.summary,
    required this.strength,
    required this.primaryIssue,
    required this.nextStep,
    required this.tags,
    required this.color,
  });

  factory LocalCoachInsight.fromResult(DictationResult result) {
    final tags = <String>[];

    String strength;
    if (result.score >= 0.9) {
      strength = 'Bạn đã giữ được gần như toàn bộ cấu trúc và nội dung câu.';
      tags.add('Giữ câu tốt');
    } else if (result.orderScore >= 0.75) {
      strength = 'Thứ tự ý trong câu khá ổn, nền recall đang tốt.';
      tags.add('Bám trật tự');
    } else if (result.spellingScore >= 0.75) {
      strength =
          'Bạn nghe/nhớ được âm tương đối tốt nhưng cần chắc hơn về cấu trúc.';
      tags.add('Nghe âm ổn');
    } else {
      strength =
          'Bạn đã bắt đầu bám được một phần câu, cần chia nhỏ bài luyện hơn.';
      tags.add('Đang xây nền');
    }

    String issue;
    String nextStep;

    if (result.missingWords.isNotEmpty && result.orderScore < 0.65) {
      issue =
          'Đang rơi cả từ khóa lẫn thứ tự cụm, nên luyện theo chunk ngắn 3–5 từ.';
      nextStep =
          'Nghe lại 2 vòng, dừng sau từng cụm nhỏ rồi chép từng phần trước khi ghép cả câu.';
      tags.add('Thiếu từ khóa');
      tags.add('Vỡ cấu trúc');
    } else if (result.missingWords.isNotEmpty) {
      issue =
          'Bạn bỏ sót một số từ khóa quan trọng: ${result.missingWords.join(', ')}.';
      nextStep =
          'Giữ nguyên tốc độ nhưng nhìn đáp án 1 lần, sau đó che lại và chép thêm 1 vòng tập trung vào từ khóa thiếu.';
      tags.add('Thiếu từ');
    } else if (result.extraWords.isNotEmpty) {
      issue =
          'Bạn thêm từ ngoài câu gốc, dấu hiệu đoán theo ý hơn là bám âm thanh.';
      nextStep =
          'Giảm tốc độ nghe hoặc đọc TTS, tập trung chép đúng những gì thực sự nghe được thay vì suy diễn thêm.';
      tags.add('Thêm từ');
    } else if (result.spellingScore < 0.7) {
      issue = 'Nội dung gần đúng nhưng chính tả/độ sát từng từ còn yếu.';
      nextStep =
          'Mở đáp án, chép lại đúng chính tả 1 vòng rồi làm lại ngay cùng câu để khóa chính xác mặt chữ.';
      tags.add('Chính tả');
    } else {
      issue =
          'Sai số còn nhỏ, chủ yếu ở độ mượt và độ ổn định giữa các lần chép.';
      nextStep =
          'Tăng độ khó bằng cách chuyển sang câu kế tiếp hoặc thử chế độ điền từ để ép recall chủ động hơn.';
      tags.add('Sẵn sàng tăng độ khó');
    }

    if (result.score >= 0.9) {
      tags.add('Qua câu mới');
    } else if (result.score >= 0.7) {
      tags.add('Lặp thêm 1 vòng');
    } else {
      tags.add('Giảm tải');
    }

    return LocalCoachInsight(
      summary: result.feedbackLabel,
      strength: strength,
      primaryIssue: issue,
      nextStep: nextStep,
      tags: tags,
      color: result.feedbackColor,
    );
  }
}

class RewriteResult {
  final double overallScore;
  final double completenessScore;
  final double grammarScore;
  final double paraphraseScore;
  final double similarityToOriginal;
  final List<String> usedKeywords;
  final List<String> missingKeywords;

  const RewriteResult({
    required this.overallScore,
    required this.completenessScore,
    required this.grammarScore,
    required this.paraphraseScore,
    required this.similarityToOriginal,
    required this.usedKeywords,
    required this.missingKeywords,
  });

  String get feedbackLabel {
    if (overallScore >= 0.85)
      return 'Viết lại tốt · giữ ý mà vẫn có dấu ấn riêng';
    if (overallScore >= 0.68)
      return 'Khá ổn · bắt đầu có paraphrase và giữ được ý chính';
    if (overallScore >= 0.48)
      return 'Đang lên · giữ được một phần ý nhưng cần viết tự nhiên hơn';
    return 'Cần làm lại · ý hoặc cấu trúc câu chưa đủ rõ';
  }

  Color get feedbackColor {
    if (overallScore >= 0.85) return const Color(0xFF4CAF50);
    if (overallScore >= 0.68) return const Color(0xFF81C784);
    if (overallScore >= 0.48) return const Color(0xFFFFB300);
    return const Color(0xFFFF7043);
  }

  String get summary {
    if (completenessScore < 0.45) {
      return 'Bài viết lại đang thiếu nhiều ý chính so với câu gốc.';
    }
    if (paraphraseScore < 0.4) {
      return 'Bạn giữ ý được nhưng đang bám quá sát câu gốc, chưa thật sự viết lại.';
    }
    if (grammarScore < 0.45) {
      return 'Ý có mặt nhưng câu trả lời chưa thành một phát biểu đủ tự nhiên.';
    }
    return 'Bài viết lại khá cân bằng giữa giữ ý, đổi cách diễn đạt và độ trọn câu.';
  }

  String get strength {
    if (paraphraseScore >= 0.7 && completenessScore >= 0.65) {
      return 'Bạn đã diễn đạt lại mà vẫn giữ được hầu hết từ khóa trọng tâm.';
    }
    if (completenessScore >= 0.75) {
      return 'Khả năng giữ ý chính tốt, nền hiểu bài tương đối chắc.';
    }
    if (grammarScore >= 0.7) {
      return 'Câu trả lời có hình dáng câu khá ổn và dễ đọc.';
    }
    return 'Bạn đã bắt đầu chuyển từ chép sang tự tạo đầu ra, đây là bước rất quan trọng.';
  }

  String get primaryIssue {
    if (completenessScore < 0.45) {
      return 'Thiếu ý chính hoặc bỏ rơi quá nhiều từ khóa trọng tâm.';
    }
    if (paraphraseScore < 0.4) {
      return 'Quá giống câu gốc, nên thay đổi cấu trúc hoặc chọn cách nói khác.';
    }
    if (grammarScore < 0.45) {
      return 'Câu chưa đủ trọn vẹn về hình thức: có thể thiếu động từ, quá ngắn hoặc chưa kết thúc tự nhiên.';
    }
    return 'Sai số còn lại chủ yếu là tinh chỉnh để câu tự nhiên và gọn hơn.';
  }

  String get nextStep {
    if (completenessScore < 0.45) {
      return 'Đọc lại câu gốc, gạch 3–5 từ khóa chính rồi viết lại chỉ với các từ khóa đó trong đầu.';
    }
    if (paraphraseScore < 0.4) {
      return 'Thử đổi trật tự cụm từ hoặc thay ít nhất 1 phần mở đầu/kết thúc trước khi nộp lại.';
    }
    if (grammarScore < 0.45) {
      return 'Viết thành câu dài hơn 4 từ, ưu tiên có một động từ rõ và kết thúc bằng dấu câu.';
    }
    return 'Tăng độ khó bằng cách viết ngắn gọn hơn hoặc diễn đạt cùng ý theo văn phong khác.';
  }

  List<String> get tags {
    final tags = <String>[];
    if (completenessScore >= 0.7) tags.add('Giữ ý tốt');
    if (completenessScore < 0.45) tags.add('Thiếu ý');
    if (paraphraseScore >= 0.7) tags.add('Paraphrase ổn');
    if (paraphraseScore < 0.4) tags.add('Quá sát câu gốc');
    if (grammarScore >= 0.7) tags.add('Câu tự nhiên');
    if (grammarScore < 0.45) tags.add('Câu chưa trọn');
    if (similarityToOriginal > 0.9) tags.add('Cần đổi cấu trúc');
    return tags;
  }
}

class SummaryResult {
  final double overallScore;
  final double contentRetentionScore;
  final double brevityScore;
  final double grammarScore;
  final double compressionRatio;
  final List<String> keptKeywords;
  final List<String> missedKeywords;

  const SummaryResult({
    required this.overallScore,
    required this.contentRetentionScore,
    required this.brevityScore,
    required this.grammarScore,
    required this.compressionRatio,
    required this.keptKeywords,
    required this.missedKeywords,
  });

  String get feedbackLabel {
    if (overallScore >= 0.85) return 'Tóm tắt tốt · ngắn mà vẫn giữ được ý';
    if (overallScore >= 0.68)
      return 'Khá ổn · đã cô đọng nhưng còn có thể gọn hơn';
    if (overallScore >= 0.48)
      return 'Tạm được · giữ ý một phần nhưng chưa thật sự gói gọn';
    return 'Cần làm lại · đang thiếu ý hoặc chưa đủ cô đọng';
  }

  Color get feedbackColor {
    if (overallScore >= 0.85) return const Color(0xFF4CAF50);
    if (overallScore >= 0.68) return const Color(0xFF81C784);
    if (overallScore >= 0.48) return const Color(0xFFFFB300);
    return const Color(0xFFFF7043);
  }

  String get compressionLabel {
    return '${(compressionRatio * 100).round()}% độ dài câu gốc';
  }

  String get summary {
    if (contentRetentionScore < 0.45) {
      return 'Bản tóm tắt đang rơi mất khá nhiều ý chính.';
    }
    if (brevityScore < 0.45) {
      return 'Bạn giữ ý được nhưng chưa rút gọn đủ so với câu gốc.';
    }
    if (grammarScore < 0.45) {
      return 'Bản tóm tắt còn thiếu hình dáng một câu ngắn, gọn và tự nhiên.';
    }
    return 'Bản tóm tắt khá cân bằng giữa ngắn gọn, giữ ý và dễ đọc.';
  }

  String get nextStep {
    if (contentRetentionScore < 0.45) {
      return 'Giữ lại 2–3 từ khóa trọng tâm nhất rồi viết lại đúng 1 câu ngắn xoay quanh các từ đó.';
    }
    if (brevityScore < 0.45) {
      return 'Lược bớt cụm phụ, trạng từ hoặc giải thích phụ để câu ngắn và bén hơn.';
    }
    if (grammarScore < 0.45) {
      return 'Đảm bảo câu có ít nhất một động từ chính và kết thúc rõ ràng bằng dấu câu.';
    }
    return 'Thử tóm tắt lại ngắn hơn nữa nhưng vẫn giữ nguyên 2 từ khóa cốt lõi.';
  }
}

class ClozeResult {
  final int correctCount;
  final int totalCount;
  final List<String> userAnswers;

  const ClozeResult({
    required this.correctCount,
    required this.totalCount,
    required this.userAnswers,
  });

  double get score => totalCount == 0 ? 0.0 : correctCount / totalCount;

  String get feedbackLabel {
    if (score >= 1.0) return 'Chính xác hoàn toàn';
    if (score >= 0.67) return 'Ổn · đã nhớ được phần lớn từ khóa';
    if (score > 0.0) return 'Đang lên · thử lại thêm một vòng';
    return 'Chưa khớp · nên xem lại ngữ cảnh';
  }

  Color get feedbackColor {
    if (score >= 1.0) return const Color(0xFF4CAF50);
    if (score >= 0.67) return const Color(0xFF81C784);
    if (score > 0.0) return const Color(0xFFFFB300);
    return const Color(0xFFFF7043);
  }

  String details(List<BlankPrompt> prompts) {
    final chunks = <String>[];
    for (int i = 0; i < prompts.length; i++) {
      final expected = prompts[i].answer;
      final actual = i < userAnswers.length ? userAnswers[i] : '';
      chunks.add(
          '${prompts[i].number}) ${actual.isEmpty ? '∅' : actual} → $expected');
    }
    return chunks.join('   •   ');
  }
}
