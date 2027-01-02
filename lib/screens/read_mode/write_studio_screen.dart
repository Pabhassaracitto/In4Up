// ignore_for_file: curly_braces_in_flow_control_structures, unnecessary_non_null_assertion, unnecessary_null_comparison
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' as material;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'write_studio_widgets.dart';
import '../../features/tts/language_detector.dart';
import 'package:provider/provider.dart';
import 'package:in4up_ai/in4up_ai.dart';
import '../../core/responsive/app_responsive.dart';
import '../../features/writing/models/writing_assignment.dart';
import '../../features/writing/models/writing_source_request.dart';
import '../../features/writing/services/document_summary_signal_service.dart';
import '../../features/writing/services/writing_draft_store.dart';
import '../../models/text_item.dart';
import '../../models/word_analysis.dart';
import '../../providers/text_provider.dart';
import '../../screens/understand_mode/models/understand_result_store.dart';
import '../../core/theme/tab_palette.dart';
enum _WriteExerciseType {
  dictation,
  clozeInput,
  clozeChoice,
  rewrite,
  summary,

  /// WRITE-TRANSLATE-001 — dịch một câu sang ngôn ngữ đích, so với bản dịch
  /// của engine. Điểm mạnh: app đã có engine dịch offline nên chi phí ~0.
  translate,
}

class WriteStudioScreen extends StatefulWidget {
  final VoidCallback onOpenWebReader;
  final VoidCallback onOpenPdfReader;
  final VoidCallback onOpenQuickActions;

  const WriteStudioScreen({
    super.key,
    required this.onOpenWebReader,
    required this.onOpenPdfReader,
    required this.onOpenQuickActions,
  });

  @override
  State<WriteStudioScreen> createState() => _WriteStudioScreenState();
}

class _WriteStudioScreenState extends State<WriteStudioScreen> {
  final math.Random _random = math.Random();
  final WritingDraftStore _draftStore = WritingDraftStore();
  final TextEditingController _dictationController = TextEditingController();
  final TextEditingController _rewriteController = TextEditingController();
  final TextEditingController _summaryController = TextEditingController();
  Timer? _draftSaveTimer;

  _WriteExerciseType _exerciseType = _WriteExerciseType.dictation;
  WritingAssignment? _assignment;
  String _assignmentSourceKey = '';
  String _sourceKey = '';
  String _lastAiPromptKey = '';
  int _handledWritingSourceVersion = -1;
  int _lineIndex = 0;
  bool _showAnswer = false;

  /// WRITE-TRANSCRIPT-001: mức hiện của câu gốc. `null` = chưa người dùng chọn
  /// ⇒ dùng mặc định theo bài tập (`_defaultTranscriptVisibility`): Cloze mờ
  /// sẵn (owner: «hiện sẵn đáp án thì đâu còn thử thách»), còn lại rõ.
  TranscriptVisibility? _transcriptOverride;

  final TextEditingController _translateController = TextEditingController();
  TranslationExerciseResult? _translateResult;
  bool _translateBusy = false;
  String? _translateError;

  DictationResult? _dictationResult;
  ClozeResult? _clozeResult;
  RewriteResult? _rewriteResult;
  SummaryResult? _summaryResult;
  DocumentSummarySignals? _documentSummarySignals;

  List<TextEditingController> _blankControllers = [];
  List<BlankPrompt> _blankPrompts = [];
  List<List<String>> _choiceOptions = [];
  List<String?> _selectedChoices = [];

  @override
  void dispose() {
    _saveCurrentWorkspaceDraft();
    _dictationController.dispose();
    _rewriteController.dispose();
    _summaryController.dispose();
    _translateController.dispose();
    _disposeBlankControllers();
    super.dispose();
  }

  void _disposeBlankControllers() {
    for (final controller in _blankControllers) {
      controller.dispose();
    }
    _blankControllers = [];
  }

  WritingTaskType get _activeTask => switch (_exerciseType) {
        _WriteExerciseType.dictation => WritingTaskType.dictation,
        _WriteExerciseType.clozeInput => WritingTaskType.cloze,
        _WriteExerciseType.clozeChoice => WritingTaskType.cloze,
        _WriteExerciseType.rewrite => WritingTaskType.rewrite,
        _WriteExerciseType.summary => WritingTaskType.summary,
        _WriteExerciseType.translate => WritingTaskType.translate,
      };

  void _ensureExerciseState(TextProvider textProvider) {
    final writingRequest = textProvider.writingSourceRequest;
    final receivedNewRequest = writingRequest != null &&
        _handledWritingSourceVersion != textProvider.writingSourceVersion;
    if (receivedNewRequest) {
      _exerciseType = switch (writingRequest.task) {
        WritingTaskType.dictation => _WriteExerciseType.dictation,
        WritingTaskType.cloze => _WriteExerciseType.clozeInput,
        WritingTaskType.rewrite => _WriteExerciseType.rewrite,
        WritingTaskType.summary => _WriteExerciseType.summary,
        // Reader không bao giờ handoff «Luyện dịch»; nếu có thì về mặc định.
        WritingTaskType.translate => _WriteExerciseType.dictation,
      };
      _handledWritingSourceVersion = textProvider.writingSourceVersion;
    }

    final newKey = [
      textProvider.currentContextSourceRef ?? '',
      textProvider.currentDocument?.title ?? '',
      textProvider.lines.length,
      writingRequest?.kind.name ?? 'no-handoff',
      writingRequest?.isExcerpt.toString() ?? 'false',
      writingRequest?.sourceLabel ?? '',
      textProvider.fullText,
    ].join('\u0000');

    if (_sourceKey == newKey &&
        textProvider.lines.isNotEmpty &&
        !receivedNewRequest) {
      if (_lineIndex >= textProvider.lines.length) {
        _lineIndex = textProvider.lines.length - 1;
        _resetExerciseForLine(textProvider, regenerateCloze: true);
      } else if (_assignment == null) {
        _assignment = _createAssignment(textProvider);
        _assignmentSourceKey = _sourceKey;
      }
      return;
    }

    _saveCurrentWorkspaceDraft();
    _sourceKey = newKey;
    _lineIndex = textProvider.currentLineIndex >= 0 &&
            textProvider.currentLineIndex < textProvider.lines.length
        ? textProvider.currentLineIndex
        : 0;
    _resetExerciseForLine(
      textProvider,
      regenerateCloze: true,
      saveCurrentDraft: false,
    );
  }

  WritingAssignment _createAssignment(TextProvider textProvider) {
    return WritingAssignment.fromContext(
      context: WritingAssignmentContext(
        sourceKey: _sourceKey,
        sourceTitle:
            textProvider.currentDocument?.title ?? 'Văn bản hiện tại',
        fullText: textProvider.fullText,
        lines: textProvider.lines.map((line) => line.content).toList(),
        lineIndex: _lineIndex,
        request: textProvider.writingSourceRequest,
      ),
      task: _activeTask,
    );
  }

  WritingDraftKey? _currentDraftKey() {
    final assignment = _assignment;
    if (assignment == null || !assignment.isWorkspaceTask) return null;
    return _draftStore.keyFor(
      sourceKey: _assignmentSourceKey,
      assignment: assignment,
    );
  }

  void _saveCurrentWorkspaceDraft() {
    _draftSaveTimer?.cancel();
    final assignment = _assignment;
    final key = _currentDraftKey();
    if (assignment == null || key == null) return;
    final text = switch (assignment.task) {
      WritingTaskType.rewrite => _rewriteController.text,
      WritingTaskType.summary => _summaryController.text,
      WritingTaskType.translate => _translateController.text,
      _ => '',
    };
    _draftStore.save(key, text);
  }

  void _saveWorkspaceDraftForInput(String text) {
    final key = _currentDraftKey();
    if (key == null) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(
      const Duration(milliseconds: 350),
      () => _draftStore.save(key, text),
    );
  }

  void _restoreWorkspaceDraft() {
    final assignment = _assignment;
    final key = _currentDraftKey();
    if (assignment == null || key == null) return;
    final draft = _draftStore.read(key);
    if (assignment.task == WritingTaskType.rewrite) {
      _rewriteController.text = draft;
    } else if (assignment.task == WritingTaskType.summary) {
      _summaryController.text = draft;
    } else if (assignment.task == WritingTaskType.translate) {
      _translateController.text = draft;
    }
  }

  void _clearCurrentWorkspaceDraft() {
    _draftSaveTimer?.cancel();
    final key = _currentDraftKey();
    if (key != null) _draftStore.clear(key);
  }

  void _resetExerciseForLine(
    TextProvider textProvider, {
    required bool regenerateCloze,
    bool saveCurrentDraft = true,
  }) {
    if (saveCurrentDraft) _saveCurrentWorkspaceDraft();
    _dictationController.clear();
    _rewriteController.clear();
    _summaryController.clear();
    _translateController.clear();
    _translateResult = null;
    _translateError = null;
    _dictationResult = null;
    _clozeResult = null;
    _rewriteResult = null;
    _summaryResult = null;
    _documentSummarySignals = null;
    _showAnswer = false;
    // Câu mới ⇒ câu khác nhau, không mang mức mờ của câu trước sang (tránh
    // «vào câu mới mà chữ vẫn mờ mà không rõ vì sao»).
    _transcriptOverride = null;
    _lastAiPromptKey = '';
    _selectedChoices = [];
    _disposeBlankControllers();

    _assignment = _createAssignment(textProvider);
    _assignmentSourceKey = _sourceKey;
    _restoreWorkspaceDraft();

    if (regenerateCloze && textProvider.lines.isNotEmpty) {
      _generateCloze(textProvider);
    } else {
      _blankPrompts = [];
      _choiceOptions = [];
    }
  }

  void _changeLine(TextProvider textProvider, int newIndex) {
    if (textProvider.lines.isEmpty) return;
    final clamped = newIndex.clamp(0, textProvider.lines.length - 1).toInt();
    setState(() {
      _lineIndex = clamped;
      _resetExerciseForLine(textProvider, regenerateCloze: true);
    });
  }

  void _jumpToCurrentLine(TextProvider textProvider) {
    if (textProvider.currentLineIndex < 0 ||
        textProvider.currentLineIndex >= textProvider.lines.length) {
      return;
    }
    _changeLine(textProvider, textProvider.currentLineIndex);
  }

  void _cycleExercise(TextProvider textProvider, _WriteExerciseType type) {
    if (_exerciseType == type) return;
    _saveCurrentWorkspaceDraft();
    setState(() {
      _exerciseType = type;
      _resetExerciseForLine(
        textProvider,
        regenerateCloze: true,
        saveCurrentDraft: false,
      );
    });
  }

  void _generateCloze(TextProvider textProvider) {
    final assignment = _assignment;
    if (textProvider.lines.isEmpty ||
        assignment == null ||
        assignment.sourceText.trim().isEmpty) {
      _blankPrompts = [];
      _choiceOptions = [];
      return;
    }

    final line = assignment.sourceText;
    final tokens = line.split(RegExp(r'\s+'));
    final assignmentLineIndex = assignment.lineIndex;
    final analyzedWords = assignment.origin == AssignmentOrigin.perLine &&
            assignmentLineIndex != null &&
            assignmentLineIndex < textProvider.analyzedLines.length
        ? textProvider.analyzedLines[assignmentLineIndex]
        : const [];

    final candidateIndexes = <RankedCandidate>[];
    for (int i = 0; i < tokens.length; i++) {
      final normalized = _normalizeWord(tokens[i]);
      if (normalized.length < 3) continue;
      if (!_containsLetters(normalized)) continue;

      double score = normalized.length.toDouble();
      final matchIndex = analyzedWords.indexWhere(
        (word) => _normalizeWord(word.originalWord) == normalized,
      );

      if (matchIndex >= 0) {
        final match = analyzedWords[matchIndex];
        if (!match.isStopWord) score += 4;
        // So sánh trực tiếp với enum (KHÔNG dùng `.name`): trên binary
        // hot-reload lẫn phiên bản cũ, object có thể là class WordType/
        // CEFRLevel cũ không có getter `name` → `.name` ném
        // NoSuchMethodError GIỮA BUILD (tab Đọc ở chế độ Viết, màn hình
        // đỏ chữ vàng chớp rồi mất). Switch enum + default an toàn.
        switch (match.wordType) {
          case WordType.noun:
          case WordType.verb:
          case WordType.adjective:
          case WordType.adverb:
            score += 3;
            break;
          default:
            score += 0.5;
        }
        switch (match.cefrLevel) {
          case CEFRLevel.b2:
          case CEFRLevel.c1:
          case CEFRLevel.c2:
            score += 2.5;
            break;
          case CEFRLevel.b1:
            score += 1.5;
            break;
          case CEFRLevel.a2:
            score += 0.5;
            break;
          default:
            break;
        }
      }

      candidateIndexes.add(RankedCandidate(index: i, score: score));
    }

    candidateIndexes.sort((a, b) => b.score.compareTo(a.score));

    final blankCount = tokens.length >= 14
        ? 3
        : tokens.length >= 8
            ? 2
            : 1;

    final selected = <int>[];
    for (final candidate in candidateIndexes) {
      if (selected.length >= blankCount) break;
      final tooClose =
          selected.any((value) => (value - candidate.index).abs() < 2);
      if (tooClose) continue;
      selected.add(candidate.index);
    }

    if (selected.isEmpty && tokens.isNotEmpty) {
      selected.add(0);
    }

    selected.sort();

    final prompts = <BlankPrompt>[];
    for (int i = 0; i < selected.length; i++) {
      final tokenIndex = selected[i];
      prompts.add(
        BlankPrompt(
          number: i + 1,
          tokenIndex: tokenIndex,
          answer: _normalizeWord(tokens[tokenIndex]),
          originalToken: tokens[tokenIndex],
        ),
      );
    }

    final pool =
        _buildChoicePool(textProvider, prompts.map((e) => e.answer).toSet());
    final options = prompts.map((prompt) {
      final distractors = pool.where((word) => word != prompt.answer).toList()
        ..shuffle(_random);
      final set = <String>{prompt.answer};
      for (final word in distractors) {
        if (set.length >= 4) break;
        set.add(word);
      }
      final list = set.toList()..shuffle(_random);
      return list;
    }).toList();

    _blankPrompts = prompts;
    _choiceOptions = options;
    _selectedChoices = List<String?>.filled(prompts.length, null);
    _blankControllers =
        List.generate(prompts.length, (_) => TextEditingController());
  }

  List<String> _buildChoicePool(
      TextProvider textProvider, Set<String> excluded) {
    final pool = <String>{};
    for (final line in textProvider.lines) {
      final words = line.content.split(RegExp(r'\s+'));
      for (final word in words) {
        final normalized = _normalizeWord(word);
        if (normalized.length >= 3 && _containsLetters(normalized)) {
          pool.add(normalized);
        }
      }
    }
    pool.removeWhere(excluded.contains);
    return pool.toList();
  }

  Future<void> _speakCurrentLine(TextProvider textProvider) async {
    final assignment = _assignment;
    if (assignment == null || assignment.sourceText.trim().isEmpty) return;
    // Prefer the source line's language metadata; otherwise detect the full
    // assignment context (more reliable than a very short sentence).
    final index = assignment.lineIndex;
    final sourceCode = index != null && index >= 0 && index < textProvider.lines.length
        ? textProvider.lines[index].sourceLanguageCode
        : null;
    final language = sourceCode != null && sourceCode.trim().isNotEmpty
        ? sourceCode
        : LanguageDetector.detect(assignment.contextText);
    await textProvider.speak(assignment.sourceText, language: language);
    final error = textProvider.ttsError;
    if (mounted && error != null && error.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText(error))),
      );
    }
  }

  /// WRITE-TRANSCRIPT-001 — nhấn giữ 🔊: đọc chậm cho người mới. Hạ tốc độ
  /// xuống [kSlowSpeakRate] (chỉ trong session này), đọc câu, rồi TRẢ LẠI tốc
  /// độ cũ để không âm thầm đổi giọng đọc của cả tab Đọc.
  ///
  /// Vì sao là một hằng số có tên chứ không phải số trần: bản đầu tôi viết
  /// `0.7` trong khi đặc tả (docs/plans/DISCUSSION-read-tab-ux.md §3) ghi
  /// 0.75×, và không có lý do kỹ thuật nào cho việc lệch — chỉ là gõ sai.
  /// Một hằng số dùng chung với test thì lệch kiểu đó không thể tái diễn.
  Future<void> _speakCurrentLineSlowly(TextProvider textProvider) async {
    final previousSpeed = textProvider.ttsSpeed;
    const slow = kSlowSpeakRate;
    if (previousSpeed > slow) {
      await textProvider.setTtsSpeed(slow);
    }
    try {
      await _speakCurrentLine(textProvider);
    } finally {
      if (previousSpeed > slow && mounted) {
        await textProvider.setTtsSpeed(previousSpeed);
      }
    }
  }

  /// Mức hiện của transcript: người dùng đã chọn thì tôn trọng; chưa chọn thì
  /// theo **bản chất bài tập**:
  ///
  /// * `Chép` (dictation) → ẨN. Đề bài là «nghe rồi gõ lại»; hiện câu là
  ///   biến bài tập thành bài nhìn-chép.
  /// * `Điền từ` / `Chọn đáp án` → MỜ. Đọc được cả câu là suy ra từ bằng ngữ
  ///   cảnh, không cần nhớ — đúng điều chủ dự án bác bỏ.
  /// * `Viết lại ý` / `Tóm tắt` → RÕ. Câu gốc CHÍNH LÀ tư liệu để viết lại;
  ///   giấu nó thì không viết được gì.
  TranscriptVisibility get _transcriptVisibility {
    final override = _transcriptOverride;
    if (override != null) return override;
    return switch (_exerciseType) {
      _WriteExerciseType.dictation => TranscriptVisibility.hidden,
      _WriteExerciseType.clozeInput ||
      _WriteExerciseType.clozeChoice =>
        TranscriptVisibility.blurred,
      _WriteExerciseType.rewrite ||
      _WriteExerciseType.summary ||
      _WriteExerciseType.translate =>
        TranscriptVisibility.clear,
    };
  }

  void _cycleTranscriptVisibility() {
    setState(() => _transcriptOverride = _transcriptVisibility.next);
  }

  void _scoreDictation() {
    final assignment = _assignment;
    if (assignment == null || assignment.sourceText.trim().isEmpty) return;

    final expected = assignment.sourceText;
    final actual = _dictationController.text.trim();

    final expectedTokens = _tokenizeNormalized(expected);
    final actualTokens = _tokenizeNormalized(actual);
    final expectedText = expectedTokens.join(' ');
    final actualText = actualTokens.join(' ');

    final lcs = _longestCommonSubsequence(expectedTokens, actualTokens);
    final orderScore =
        expectedTokens.isEmpty ? 0.0 : lcs / expectedTokens.length;
    final charScore = _stringSimilarity(expectedText, actualText);
    final finalScore =
        ((orderScore * 0.7) + (charScore * 0.3)).clamp(0.0, 1.0).toDouble();

    final missing = _subtractMultiset(expectedTokens, actualTokens);
    final extra = _subtractMultiset(actualTokens, expectedTokens);

    setState(() {
      _dictationResult = DictationResult(
        score: finalScore,
        orderScore: orderScore,
        spellingScore: charScore,
        missingWords: missing,
        extraWords: extra,
      );
      _showAnswer = true;
      // Chấm xong là lúc cần ĐỐI CHIẾU: để câu gốc hiện rõ, không bắt người
      // học bấm thêm một lần nữa trên icon ◐.
      _transcriptOverride = TranscriptVisibility.clear;
    });
  }

  // ── WRITE-TRANSLATE-001: Luyện dịch ───────────────────────────────────────

  /// Dịch câu nguồn bằng engine hiện có, rồi so với bài làm của người học.
  ///
  /// Không gọi AI: `TranslationService` đã có sẵn và có cache, nên bấm lại
  /// cùng một câu là gần như tức thì. Nếu engine lỗi, `_translateError` được
  /// hiện dưới card — nút không được "im lặng không phản hồi".
  Future<void> _gradeTranslation(TextProvider textProvider) async {
    final assignment = _assignment;
    final sourceText = assignment?.sourceText.trim() ?? '';
    if (sourceText.isEmpty) return;
    if (_translateBusy) return;

    setState(() {
      _translateBusy = true;
      _translateError = null;
    });

    final target = textProvider.translationTargetLanguage.translationCode;
    final sourceLang = _lineSourceCodeFallback(textProvider, assignment!) ??
        LanguageDetector.detectTranslationCode(
          assignment.contextText.trim().isEmpty
              ? sourceText
              : assignment.contextText,
        );

    try {
      final result = await textProvider.translationService.translateText(
        sourceText,
        sourceLang: sourceLang,
        targetLang: target,
        // Luyện tập không được làm bẩn "Nhịp điệu học tập" của engine.
        recordActivity: false,
      );
      if (!mounted) return;

      if (!result.isSuccess || result.translatedText.trim().isEmpty) {
        setState(() {
          _translateBusy = false;
          _translateError = result.error?.trim().isNotEmpty == true
              ? result.error
              : context.uiText('Không dịch được câu này. Thử lại sau.');
        });
        return;
      }

      final mine = _tokenizeNormalized(_translateController.text);
      final machine = _tokenizeNormalized(result.translatedText);
      final mineSet = mine.toSet();
      final machineSet = machine.toSet();
      if (mine.isEmpty) {
        // Chưa viết gì ⇒ vẫn phải cho thấy bản máy + nói rõ vì sao không so.
        setState(() {
          _translateBusy = false;
          _translateResult = TranslationExerciseResult(
            machineTranslation: result.translatedText.trim(),
            overlap: 0,
            missingWords: machine,
            extraWords: const [],
          );
        });
        return;
      }

      var hits = 0;
      for (final token in machineSet) {
        if (mineSet.contains(token)) hits++;
      }
      final overlap = machineSet.isEmpty ? 0.0 : hits / machineSet.length;
      // Ghi vào kho kết quả THEO CÂU để tab Hiểu hiện được số của cổng
      // «Dịch lại» cho đúng câu này (xem `understand_result_store.dart`).
      UnderstandResultStore.instance.recordRetranslate(sourceText, overlap);
      setState(() {
        _translateBusy = false;
        _translateResult = TranslationExerciseResult(
          machineTranslation: result.translatedText.trim(),
          overlap: overlap,
          missingWords: _subtractMultiset(machine, mine),
          extraWords: _subtractMultiset(mine, machine),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _translateBusy = false;
        _translateError = '$error';
      });
    }
  }

  /// Ngôn ngữ nguồn của dòng đang làm bài (nếu dòng có metadata), để không
  /// phải dò lại bằng thống kê ký tự khi đã biết chắc.
  String? _lineSourceCodeFallback(
    TextProvider textProvider,
    WritingAssignment assignment,
  ) {
    final index = assignment.lineIndex;
    if (index == null || index < 0 || index >= textProvider.lines.length) {
      return null;
    }
    final code = textProvider.lines[index].sourceLanguageCode;
    if (code == null || code.trim().isEmpty) return null;
    return code;
  }

  void _checkCloze() {
    if (_blankPrompts.isEmpty) return;

    int correct = 0;
    final userAnswers = <String>[];

    for (int i = 0; i < _blankPrompts.length; i++) {
      final prompt = _blankPrompts[i];
      final answer = _exerciseType == _WriteExerciseType.clozeChoice
          ? (_selectedChoices[i] ?? '')
          : _blankControllers[i].text;
      final normalized = _normalizeWord(answer);
      userAnswers.add(normalized);
      if (normalized == prompt.answer) correct++;
    }

    setState(() {
      _clozeResult = ClozeResult(
        correctCount: correct,
        totalCount: _blankPrompts.length,
        userAnswers: userAnswers,
      );
      _showAnswer = true;
      // Kiểm tra xong ⇒ câu gốc hiện rõ để thấy từ điền vào đúng ngữ cảnh.
      _transcriptOverride = TranscriptVisibility.clear;
    });
  }

  String _normalizeWord(String input) {
    return input.toLowerCase().replaceAll(RegExp(r"[^a-z0-9']"), '').trim();
  }

  bool _containsLetters(String input) {
    return RegExp(r'[a-z]').hasMatch(input);
  }

  List<String> _tokenizeNormalized(String input) {
    return input
        .split(RegExp(r'\s+'))
        .map(_normalizeWord)
        .where((word) => word.isNotEmpty)
        .toList();
  }

  int _longestCommonSubsequence(List<String> a, List<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    final dp = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
    for (int i = 1; i <= a.length; i++) {
      for (int j = 1; j <= b.length; j++) {
        if (a[i - 1] == b[j - 1]) {
          dp[i][j] = dp[i - 1][j - 1] + 1;
        } else {
          dp[i][j] = math.max(dp[i - 1][j], dp[i][j - 1]);
        }
      }
    }
    return dp[a.length][b.length];
  }

  double _stringSimilarity(String a, String b) {
    if (a == b) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    final distance = _levenshteinDistance(a, b);
    final maxLen = math.max(a.length, b.length);
    return (1 - (distance / maxLen)).clamp(0.0, 1.0).toDouble();
  }

  int _levenshteinDistance(String a, String b) {
    final rows = a.length + 1;
    final cols = b.length + 1;
    final matrix = List.generate(rows, (_) => List.filled(cols, 0));

    for (int i = 0; i < rows; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j < cols; j++) {
      matrix[0][j] = j;
    }

    for (int i = 1; i < rows; i++) {
      for (int j = 1; j < cols; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        matrix[i][j] = [
          matrix[i - 1][j] + 1,
          matrix[i][j - 1] + 1,
          matrix[i - 1][j - 1] + cost,
        ].reduce(math.min);
      }
    }

    return matrix[a.length][b.length];
  }

  List<String> _subtractMultiset(List<String> source, List<String> toRemove) {
    final counts = <String, int>{};
    for (final item in source) {
      counts[item] = (counts[item] ?? 0) + 1;
    }
    for (final item in toRemove) {
      final current = counts[item] ?? 0;
      if (current > 0) counts[item] = current - 1;
    }

    final result = <String>[];
    counts.forEach((key, value) {
      for (int i = 0; i < value; i++) {
        result.add(key);
      }
    });
    return result;
  }

  Set<String> _extractRewriteKeywords(
    TextProvider textProvider,
    WritingAssignment assignment,
  ) {
    final assignmentLineIndex = assignment.lineIndex;
    final analyzedWords = assignment.origin == AssignmentOrigin.perLine &&
            assignmentLineIndex != null &&
            assignmentLineIndex < textProvider.analyzedLines.length
        ? textProvider.analyzedLines[assignmentLineIndex]
        : const [];

    final keywords = <String>{};
    for (final word in analyzedWords) {
      final normalized = _normalizeWord(word.originalWord);
      if (normalized.length < 3 || word.isStopWord) continue;
      switch (word.wordType) {
        case WordType.noun:
        case WordType.verb:
        case WordType.adjective:
        case WordType.adverb:
          keywords.add(normalized);
          break;
        default:
          if (normalized.length >= 5) keywords.add(normalized);
      }
    }

    if (keywords.isNotEmpty) return keywords.take(6).toSet();

    return _tokenizeNormalized(assignment.sourceText)
        .where((word) => word.length >= 4)
        .take(6)
        .toSet();
  }

  List<String> _extractExpectedVerbs(
    TextProvider textProvider,
    WritingAssignment assignment,
  ) {
    final assignmentLineIndex = assignment.lineIndex;
    final analyzedWords = assignment.origin == AssignmentOrigin.perLine &&
            assignmentLineIndex != null &&
            assignmentLineIndex < textProvider.analyzedLines.length
        ? textProvider.analyzedLines[assignmentLineIndex]
        : const [];

    final verbs = analyzedWords
        .where((word) => word.wordType == WordType.verb)
        .map((word) => _normalizeWord(word.originalWord))
        .where((word) => word.isNotEmpty)
        .toSet()
        .toList();

    return verbs;
  }

  double _grammarProxyScore(
      String rawText, List<String> tokens, List<String> expectedVerbs) {
    if (tokens.isEmpty) return 0.0;

    final trimmed = rawText.trim();
    final firstChar = trimmed.isNotEmpty ? trimmed[0] : '';
    final startsUppercase =
        firstChar.isNotEmpty && firstChar.toUpperCase() == firstChar;
    final hasSentenceEnding =
        trimmed.endsWith('.') || trimmed.endsWith('!') || trimmed.endsWith('?');
    final enoughWords = tokens.length >= 4;
    const commonVerbs = {
      'is',
      'are',
      'was',
      'were',
      'be',
      'am',
      'do',
      'does',
      'did',
      'have',
      'has',
      'had',
      'go',
      'goes',
      'went',
      'make',
      'makes',
      'made',
      'say',
      'says',
      'said',
      'get',
      'gets',
      'got',
      'think',
      'thinks',
      'thought',
      'learn',
      'learns',
      'learned',
      'study',
      'studies'
    };
    final hasVerbLike = tokens.any((token) =>
        expectedVerbs.contains(token) || commonVerbs.contains(token));

    double score = 0.0;
    score += enoughWords ? 0.35 : 0.12;
    score += hasVerbLike ? 0.35 : 0.12;
    score += startsUppercase ? 0.15 : 0.05;
    score += hasSentenceEnding ? 0.15 : 0.05;
    return score.clamp(0.0, 1.0).toDouble();
  }

  void _scoreRewrite(TextProvider textProvider) {
    final assignment = _assignment;
    if (assignment == null || assignment.sourceText.trim().isEmpty) return;

    final expected = assignment.sourceText;
    final actual = _rewriteController.text.trim();
    final actualTokens = _tokenizeNormalized(actual);
    if (actualTokens.isEmpty) return;

    final keywords = _extractRewriteKeywords(textProvider, assignment);
    final usedKeywords = actualTokens.where(keywords.contains).toSet().toList()
      ..sort();
    final missingKeywords =
        keywords.where((word) => !usedKeywords.contains(word)).toList()..sort();
    final completenessScore = keywords.isEmpty
        ? _stringSimilarity(
            _tokenizeNormalized(expected).join(' '), actualTokens.join(' '))
        : (usedKeywords.length / keywords.length).clamp(0.0, 1.0).toDouble();

    final similarityToOriginal = _stringSimilarity(
      _tokenizeNormalized(expected).join(' '),
      actualTokens.join(' '),
    );

    double paraphraseScore;
    if (similarityToOriginal >= 0.94) {
      paraphraseScore = 0.18;
    } else if (similarityToOriginal >= 0.82) {
      paraphraseScore = 0.38;
    } else if (similarityToOriginal >= 0.58) {
      paraphraseScore = 0.82;
    } else if (similarityToOriginal >= 0.34) {
      paraphraseScore = completenessScore >= 0.45 ? 0.72 : 0.5;
    } else {
      paraphraseScore = completenessScore >= 0.45 ? 0.64 : 0.28;
    }

    final grammarScore = _grammarProxyScore(
      actual,
      actualTokens,
      _extractExpectedVerbs(textProvider, assignment),
    );

    final overall = ((completenessScore * 0.5) +
            (grammarScore * 0.22) +
            (paraphraseScore * 0.28))
        .clamp(0.0, 1.0)
        .toDouble();

    setState(() {
      _rewriteResult = RewriteResult(
        overallScore: overall,
        completenessScore: completenessScore,
        grammarScore: grammarScore,
        paraphraseScore: paraphraseScore,
        similarityToOriginal: similarityToOriginal,
        usedKeywords: usedKeywords,
        missingKeywords: missingKeywords,
      );
      _showAnswer = true;
    });
  }

  void _scoreSummary(TextProvider textProvider) {
    final assignment = _assignment;
    if (assignment == null || assignment.sourceText.trim().isEmpty) return;

    final expected = assignment.sourceText;
    final actual = _summaryController.text.trim();
    if (actual.isEmpty) return;

    if (assignment.scoringProfile == ScoringProfile.documentSignals) {
      setState(() {
        _summaryResult = null;
        _documentSummarySignals = DocumentSummarySignalService.analyze(
          sourceText: expected,
          draftText: actual,
        );
        _showAnswer = true;
      });
      return;
    }

    final actualTokens = _tokenizeNormalized(actual);
    if (actualTokens.isEmpty) return;
    final expectedTokens = _tokenizeNormalized(expected);
    final keywords = _extractRewriteKeywords(textProvider, assignment);
    final keptKeywords = actualTokens.where(keywords.contains).toSet().toList()
      ..sort();
    final missedKeywords =
        keywords.where((word) => !keptKeywords.contains(word)).toList()..sort();

    final contentRetention = keywords.isEmpty
        ? _stringSimilarity(expectedTokens.join(' '), actualTokens.join(' '))
        : (keptKeywords.length / keywords.length).clamp(0.0, 1.0).toDouble();

    final compressionRatio = expectedTokens.isEmpty
        ? 1.0
        : (actualTokens.length / expectedTokens.length)
            .clamp(0.0, 2.0)
            .toDouble();

    double brevityScore;
    if (compressionRatio <= 0.45) {
      brevityScore = contentRetention >= 0.45 ? 0.92 : 0.5;
    } else if (compressionRatio <= 0.7) {
      brevityScore = 0.82;
    } else if (compressionRatio <= 1.0) {
      brevityScore = 0.64;
    } else {
      brevityScore = 0.32;
    }

    final grammarScore = _grammarProxyScore(
      actual,
      actualTokens,
      _extractExpectedVerbs(textProvider, assignment),
    );

    final overall = ((contentRetention * 0.5) +
            (brevityScore * 0.25) +
            (grammarScore * 0.25))
        .clamp(0.0, 1.0)
        .toDouble();

    setState(() {
      _documentSummarySignals = null;
      _summaryResult = SummaryResult(
        overallScore: overall,
        contentRetentionScore: contentRetention,
        brevityScore: brevityScore,
        grammarScore: grammarScore,
        compressionRatio: compressionRatio,
        keptKeywords: keptKeywords,
        missedKeywords: missedKeywords,
      );
      _showAnswer = true;
    });
  }

  String _buildAiPrompt({
    required String expected,
    required String actual,
    required DictationResult result,
  }) {
    return '''
in4up_WRITE_REVIEW
EXPECTED: $expected
ACTUAL: $actual
TOTAL_SCORE: ${(result.score * 100).round()}
ORDER_SCORE: ${(result.orderScore * 100).round()}
SPELLING_SCORE: ${(result.spellingScore * 100).round()}
MISSING: ${result.missingWords.isEmpty ? 'none' : result.missingWords.join(', ')}
EXTRA: ${result.extraWords.isEmpty ? 'none' : result.extraWords.join(', ')}

Bạn là bộ phản hồi viết offline của in4up.
Hãy trả về JSON hợp lệ với:
- summary: nhận xét ngắn bằng tiếng Việt
- topics: 2-4 nhãn ngắn
- action_items: 2-4 gợi ý luyện tiếp cụ thể
- grammar: nếu có thể, mô tả ngắn subject/verb/object/pattern/explanation_vi
''';
  }

  String _buildRewriteAiPrompt({
    required String expected,
    required String actual,
    required RewriteResult result,
  }) {
    return '''
in4up_REWRITE_REVIEW
EXPECTED: $expected
ACTUAL: $actual
TOTAL_SCORE: ${(result.overallScore * 100).round()}
CONTENT_SCORE: ${(result.completenessScore * 100).round()}
GRAMMAR_SCORE: ${(result.grammarScore * 100).round()}
PARAPHRASE_SCORE: ${(result.paraphraseScore * 100).round()}
MISSING: ${result.missingKeywords.isEmpty ? 'none' : result.missingKeywords.join(', ')}
KEPT: ${result.usedKeywords.isEmpty ? 'none' : result.usedKeywords.join(', ')}

Bạn là bộ phản hồi viết lại ý offline của in4up.
Hãy trả về JSON hợp lệ với:
- summary: nhận xét ngắn bằng tiếng Việt
- topics: 2-4 nhãn ngắn
- action_items: 2-4 gợi ý luyện tiếp cụ thể
- grammar: mô tả nhanh hình dáng câu và phần cần sửa
''';
  }

  String _buildSummaryAiPrompt({
    required String expected,
    required String actual,
    required SummaryResult result,
  }) {
    return '''
in4up_SUMMARY_REVIEW
EXPECTED: $expected
ACTUAL: $actual
TOTAL_SCORE: ${(result.overallScore * 100).round()}
CONTENT_SCORE: ${(result.contentRetentionScore * 100).round()}
BREVITY_SCORE: ${(result.brevityScore * 100).round()}
GRAMMAR_SCORE: ${(result.grammarScore * 100).round()}
COMPRESSION: ${result.compressionLabel}
MISSED: ${result.missedKeywords.isEmpty ? 'none' : result.missedKeywords.join(', ')}
KEPT: ${result.keptKeywords.isEmpty ? 'none' : result.keptKeywords.join(', ')}

Bạn là bộ phản hồi tóm tắt offline của in4up.
Hãy trả về JSON hợp lệ với:
- summary: nhận xét ngắn bằng tiếng Việt
- topics: 2-4 nhãn ngắn
- action_items: 2-4 gợi ý luyện tiếp cụ thể
- grammar: mô tả nhanh độ gọn, độ rõ và hình dáng câu
''';
  }

  Future<void> _runAiReview({
    required TextItem currentLine,
    required DictationResult result,
  }) async {
    final actual = _dictationController.text.trim();
    if (actual.isEmpty) return;

    final facade = context.read<AiServiceFacade>();
    final prompt = _buildAiPrompt(
      expected: currentLine.content,
      actual: actual,
      result: result,
    );

    facade.clearAnalysis();
    setState(() {
      _lastAiPromptKey = prompt;
    });

    await facade.analyzeSentence(sentence: prompt);
    if (mounted) setState(() {});
  }

  Future<void> _runRewriteAiReview({
    required TextItem currentLine,
    required RewriteResult result,
  }) async {
    final actual = _rewriteController.text.trim();
    if (actual.isEmpty) return;

    final facade = context.read<AiServiceFacade>();
    final prompt = _buildRewriteAiPrompt(
      expected: currentLine.content,
      actual: actual,
      result: result,
    );

    facade.clearAnalysis();
    setState(() {
      _lastAiPromptKey = prompt;
    });

    await facade.analyzeSentence(sentence: prompt);
    if (mounted) setState(() {});
  }

  Future<void> _runSummaryAiReview({
    required TextItem currentLine,
    required SummaryResult result,
  }) async {
    final actual = _summaryController.text.trim();
    if (actual.isEmpty) return;

    final facade = context.read<AiServiceFacade>();
    final prompt = _buildSummaryAiPrompt(
      expected: currentLine.content,
      actual: actual,
      result: result,
    );

    facade.clearAnalysis();
    setState(() {
      _lastAiPromptKey = prompt;
    });

    await facade.analyzeSentence(sentence: prompt);
    if (mounted) setState(() {});
  }

  bool _hasMatchingAiAnalysis(AiServiceFacade facade) {
    final analysis = facade.currentAnalysis;
    if (analysis == null || _lastAiPromptKey.isEmpty) return false;
    if (analysis.inputText == _lastAiPromptKey) return true;
    // Old mapper left inputText empty — still show the turn we just requested.
    if (analysis.inputText.isEmpty && analysis.success) return true;
    return _lastAiPromptKey.contains('in4up_WRITE_REVIEW') ||
        _lastAiPromptKey.contains('in4up_REWRITE_REVIEW') ||
        _lastAiPromptKey.contains('in4up_SUMMARY_REVIEW');
  }

  Future<void> _showAiModelSetupDialog(AiServiceFacade facade) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cài đặt AI local'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                'Để dùng phản hồi AI cục bộ, hãy import model .gguf vào thiết bị.'),
            SizedBox(height: 8),
            Text('Khuyến nghị: gemma-2b-it-q4_k_m.gguf (~1.5GB)'),
            SizedBox(height: 8),
            Text(
                'Khi chưa có model, phần Chấm nhanh vẫn hoạt động hoàn toàn offline.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Để sau'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await facade.importModelFromUser();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      Icon(
                        success
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        size: 18,
                        color: success
                            ? const Color(0xFF81C784)
                            : Colors.redAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          success
                              ? 'AI local đã sẵn sàng'
                              : 'Import model thất bại',
                        ),
                      ),
                    ],
                  ),
                ),
              );
              setState(() {});
            },
            child: const Text('Chọn file .gguf'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppSurfaceTone.base,
      child: Consumer<TextProvider>(
        builder: (context, textProvider, _) {
          final hasText = textProvider.hasLyrics;
          if (hasText) {
            _ensureExerciseState(textProvider);
          }

          final source = textProvider.currentTextPath;
          final writingRequest = textProvider.writingSourceRequest;
          final assignment = hasText ? _assignment : null;
          final currentLine = assignment == null
              ? null
              : TextItem(id: assignment.id, content: assignment.sourceText);
          final activeLineIndex = textProvider.currentLineIndex;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
            child: ResponsiveContentFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!hasText) ...[
                    HeroCard(
                      hasText: hasText,
                      source: source,
                      lineCount: textProvider.lines.length,
                    ),
                    const SizedBox(height: 16),
                    EmptyTextCard(
                      onOpenWebReader: widget.onOpenWebReader,
                      onOpenPdfReader: widget.onOpenPdfReader,
                    ),
                  ] else ...[
                    if (writingRequest != null) ...[
                      WritingSourceHandoffCard(request: writingRequest),
                      const SizedBox(height: 10),
                    ],
                    // Thanh chọn dạng bài tập 1 hàng ngang 38pt đưa lên đầu.
                    _buildExerciseSelector(textProvider),
                    const SizedBox(height: 10),
                    // hasText=true ⇒ _assignment đã auto-create
                    // (_ensureExerciseState) ⇒ an toàn dùng !
                    _buildContextCard(
                      assignment: assignment!,
                      totalLines: textProvider.lines.length,
                      activeLineIndex: activeLineIndex,
                      textProvider: textProvider,
                      onJumpToActive:
                          assignment!.showLineNavigator && activeLineIndex >= 0
                              ? () => _jumpToCurrentLine(textProvider)
                              : null,
                    ),
                    if (assignment!.needsContextPreview) ...[
                      const SizedBox(height: 12),
                      _buildReferenceContextCard(assignment!),
                    ],
                    const SizedBox(height: 12),
                    // Kiểu bài chọn thẻ bằng `switch` trên đối tượng kiểu, không
                    // bằng chuỗi `if/else` (mỗi kiểu là một nhánh dữ liệu).
                    _buildExerciseCard(textProvider, currentLine!),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContextCard({
    required WritingAssignment assignment,
    required int totalLines,
    required int activeLineIndex,
    required TextProvider textProvider,
    VoidCallback? onJumpToActive,
  }) {
    final scopeLabel = switch (assignment.origin) {
      AssignmentOrigin.perLine => '${_lineIndex + 1}/$totalLines',
      AssignmentOrigin.excerpt => 'Đoạn trích',
      AssignmentOrigin.fullDocument =>
        'Toàn bài · ${assignment.sourceWordCount} từ',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.article_outlined,
                color: Color(0xFF80DEEA),
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(assignment.sourceTitle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (assignment.showLineNavigator) ...[
                IconButton(
                  tooltip: context.uiText('Trước'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: _lineIndex > 0
                      ? () => _changeLine(textProvider, _lineIndex - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    scopeLabel,
                    style: TextStyle(
                      color: TabPalette.read.color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.uiText('Sau'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: _lineIndex < totalLines - 1
                      ? () => _changeLine(textProvider, _lineIndex + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
                IconButton(
                  tooltip: context.uiText('Ngẫu nhiên'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: totalLines > 1
                      ? () =>
                          _changeLine(textProvider, _random.nextInt(totalLines))
                      : null,
                  icon: const Icon(Icons.shuffle_rounded, size: 16),
                ),
              ] else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.uiText(scopeLabel),
                    style: TextStyle(
                      color: TabPalette.read.color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (onJumpToActive != null && activeLineIndex != _lineIndex)
                IconButton(
                  tooltip: context.uiText(
                    'Dùng dòng đang focus trong tab Đọc (#${activeLineIndex + 1})',
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: onJumpToActive,
                  icon: const Icon(
                    Icons.sync_alt_rounded,
                    size: 16,
                    color: Color(0xFF80DEEA),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            assignment.sourceText,
            maxLines:
                assignment.origin == AssignmentOrigin.fullDocument ? 5 : null,
            overflow: assignment.origin == AssignmentOrigin.fullDocument
                ? TextOverflow.ellipsis
                : null,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (assignment.scoringProfile == ScoringProfile.documentSignals) ...[
            const SizedBox(height: 6),
            const Text(
              'Bài dài: phản hồi offline chỉ hiển thị tín hiệu quan sát, không gán điểm hiểu nghĩa.',
              style: TextStyle(color: Color(0xFFFFD180), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReferenceContextCard(WritingAssignment assignment) {
    final taskInstruction = switch (assignment.task) {
      WritingTaskType.dictation => 'chép lại câu đầu tiên',
      WritingTaskType.cloze => 'làm bài cloze trên câu đầu tiên',
      WritingTaskType.rewrite => 'viết lại câu đầu tiên',
      WritingTaskType.summary => 'tóm tắt câu đầu tiên',
      WritingTaskType.translate => 'dịch câu đầu tiên',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TabPalette.read.color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TabPalette.read.color.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.library_books_outlined,
                  color: Color(0xFF80DEEA), size: 19),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ngữ cảnh tham khảo',
                  style: TextStyle(
                    color: Color(0xFF80DEEA),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText(
              'Đoạn chọn có nhiều câu. Bài hiện tại chỉ yêu cầu $taskInstruction để công thức chấm câu đơn không cho kết quả sai.',
            ),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SelectableText(
            assignment.contextText,
            style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseSelector(TextProvider textProvider) {
    final items = [
      (
        icon: Icons.keyboard_alt_outlined,
        label: 'Chép',
        type: _WriteExerciseType.dictation,
        color: TabPalette.read.color,
      ),
      (
        icon: Icons.space_bar_rounded,
        label: 'Điền từ',
        type: _WriteExerciseType.clozeInput,
        color: AppColors.warning,
      ),
      (
        icon: Icons.checklist_rtl_rounded,
        label: 'Chọn đáp án',
        type: _WriteExerciseType.clozeChoice,
        color: const Color(0xFFAB47BC),
      ),
      (
        icon: Icons.autorenew_rounded,
        label: 'Viết lại ý',
        type: _WriteExerciseType.rewrite,
        color: AppColors.success,
      ),
      (
        icon: Icons.short_text_rounded,
        label: 'Tóm tắt ngắn',
        type: _WriteExerciseType.summary,
        color: const Color(0xFF81C784),
      ),
      // WRITE-TRANSLATE-001 — dạng thứ 6.
      (
        icon: Icons.translate_rounded,
        label: 'Luyện dịch',
        type: _WriteExerciseType.translate,
        color: const Color(0xFF29B6F6),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    ExerciseSelectorChip(
                      icon: items[i].icon,
                      label: items[i].label,
                      selected: _exerciseType == items[i].type,
                      color: items[i].color,
                      onTap: () => _cycleExercise(textProvider, items[i].type),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Web Reader',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            onPressed: widget.onOpenWebReader,
            icon: const Icon(
              Icons.language_rounded,
              size: 17,
              color: Color(0xFF26A69A),
            ),
          ),
          IconButton(
            tooltip: 'PDF Reader',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            onPressed: widget.onOpenPdfReader,
            icon: Icon(
              Icons.picture_as_pdf_rounded,
              size: 17,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }

  /// Chọn thẻ bài theo **kiểu bài**. Thay chuỗi 5 nhánh `if/else` cũ: ở đây
  /// mỗi kiểu là một nhánh của một biểu thức `switch`, đủ kiểu nên không cần
  /// nhánh dự phòng — thêm kiểu mới mà quên thẻ thì `switch` báo ngay.
  Widget _buildExerciseCard(TextProvider textProvider, TextItem currentLine) =>
      switch (_exerciseType) {
        _WriteExerciseType.dictation =>
          _buildDictationCard(textProvider, currentLine),
        _WriteExerciseType.rewrite => _buildRewriteCard(textProvider, currentLine),
        _WriteExerciseType.summary => _buildSummaryCard(textProvider, currentLine),
        _WriteExerciseType.translate =>
          _buildTranslationCard(textProvider, currentLine),
        _WriteExerciseType.clozeInput ||
        _WriteExerciseType.clozeChoice =>
          _buildClozeCard(textProvider, currentLine),
      };

  Widget _buildDictationCard(TextProvider textProvider, TextItem currentLine) {
    final result = _dictationResult;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: TabPalette.read.color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_note, color: TabPalette.read.color),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Chép chính tả / Recall câu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (result != null)
                ScorePill(
                    score: result.score, accent: TabPalette.read.color),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Nghe lại bằng TTS hoặc tự nhìn nhanh rồi gõ lại từ trí nhớ.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          // WRITE-TRANSCRIPT-001: câu gốc tự mang 2 icon (nghe / đổi mức hiện)
          // ngay cạnh chữ — không phải rời mắt xuống hàng nút để nghe.
          TranscriptCard(
            label: context.uiText('Câu gốc'),
            text: currentLine.content,
            visibility: _transcriptVisibility,
            onCycleVisibility: _cycleTranscriptVisibility,
            onListen: () => _speakCurrentLine(textProvider),
            onListenSlow: () => _speakCurrentLineSlowly(textProvider),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // WRITE-FEEDBACK-001: «Hiện đáp án» = CHẤM + DIFF tại chỗ, không
              // phải một boolean chỉ để in lại câu gốc. Bấm là thấy ngay mình
              // thiếu/sai từ nào — rồi bấm lại để ẩn.
              TextButton.icon(
                onPressed: () {
                  if (!_showAnswer) {
                    // Chấm + hiện diff. Nếu chưa có gì để chấm (chưa nhập /
                    // chưa có câu), vẫn phải HIỆN đáp án — nút không được
                    // «bấm mà không có gì xảy ra».
                    _scoreDictation();
                    if (!_showAnswer) {
                      setState(() => _showAnswer = true);
                    }
                    return;
                  }
                  setState(() => _showAnswer = false);
                },
                icon:
                    Icon(_showAnswer ? Icons.visibility_off : Icons.visibility),
                label: Text(_showAnswer ? 'Ẩn đáp án' : 'Hiện đáp án'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _dictationController,
            onChanged: (_) {
              if (_dictationResult != null || _lastAiPromptKey.isNotEmpty) {
                setState(() {
                  _dictationResult = null;
                  _lastAiPromptKey = '';
                });
              }
            },
            minLines: 4,
            maxLines: 6,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: context.uiText('Nhập lại câu bạn nghe hoặc nhớ được...'),
              hintStyle: TextStyle(color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
          // WRITE-FEEDBACK-001: diff nằm NGAY DƯỚI ô vừa gõ — mắt không phải
          // nhảy đi đâu để biết mình sai từ nào.
          if (_showAnswer) ...[
            const SizedBox(height: 10),
            AnswerDiffView(
              expected: currentLine.content,
              actual: _dictationController.text,
              hint: context.uiText('Nghe lại rồi sửa phần gạch chấm đỏ.'),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _scoreDictation,
                  icon: const Icon(Icons.grading_rounded),
                  label: const Text('Chấm nhanh'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _dictationController.clear();
                      _dictationResult = null;
                      _lastAiPromptKey = '';
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Làm lại'),
                ),
              ),
            ],
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: result.feedbackLabel,
              color: result.feedbackColor,
              children: [
                MetricRow(
                    label: 'Thứ tự câu',
                    value: '${(result.orderScore * 100).round()}%'),
                MetricRow(
                    label: 'Độ sát chính tả',
                    value: '${(result.spellingScore * 100).round()}%'),
                MetricRow(
                    label: 'Từ thiếu',
                    value: result.missingWords.isEmpty
                        ? 'Không có'
                        : result.missingWords.join(', ')),
                MetricRow(
                    label: 'Từ dư',
                    value: result.extraWords.isEmpty
                        ? 'Không có'
                        : result.extraWords.join(', ')),
              ],
            ),
            const SizedBox(height: 16),
            _buildAiReviewCard(currentLine: currentLine, result: result),
          ],
        ],
      ),
    );
  }

  Widget _buildAiReviewCard({
    required TextItem currentLine,
    required DictationResult result,
  }) {
    final facade = context.watch<AiServiceFacade>();
    final hasTextInput = _dictationController.text.trim().isNotEmpty;
    final hasMatchingAnalysis = _hasMatchingAiAnalysis(facade);
    final analysis = hasMatchingAnalysis ? facade.currentAnalysis : null;
    final isLoadingCurrent = facade.isLoading && _lastAiPromptKey.isNotEmpty;
    final coach = LocalCoachInsight.fromResult(result);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFF7C4DFF).withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_alt_outlined,
                  color: TabPalette.read.color),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Phản hồi sâu 2 tầng',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: facade.hasModel
                      ? AppColors.success.withValues(alpha: 0.12)
                      : Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  facade.hasModel ? 'Model thật sẵn sàng' : 'Tầng 2 mẫu / chưa có .gguf',
                  style: TextStyle(
                    color: facade.hasModel
                        ? const Color(0xFF81C784)
                        : Colors.orange,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Tầng 1 luôn chạy offline bằng phân tích cục bộ. Tầng 2 dùng AI local để cho phản hồi sâu hơn khi model đã sẵn sàng.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 14),
          FeedbackCard(
            title: 'Tầng 1 · Huấn luyện cục bộ',
            color: coach.color,
            children: [
              MetricRow(
                label: 'Kết luận',
                value: coach.summary,
                localizeValue: true,
              ),
              MetricRow(
                label: 'Thế mạnh',
                value: coach.strength,
                localizeValue: true,
              ),
              MetricRow(
                label: 'Điểm cần sửa',
                value: coach.primaryIssue,
                localizeValue: true,
              ),
              MetricRow(
                label: 'Lượt tiếp theo',
                value: coach.nextStep,
                localizeValue: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: coach.tags
                .map(
                  (tag) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: coach.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        color: coach.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !hasTextInput || isLoadingCurrent
                      ? null
                      : () => _runAiReview(
                          currentLine: currentLine, result: result),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(
                    facade.hasModel ? 'Tầng 2 · AI local' : 'Tầng 2 · phản hồi',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showAiModelSetupDialog(facade),
                  icon: const Icon(Icons.download_outlined),
                  label: Text(facade.hasModel ? 'Đổi model' : 'Cài AI local'),
                ),
              ),
            ],
          ),
          if (isLoadingCurrent) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text(
              'Đang phân tích bằng AI local...',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (analysis != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: 'Tầng 2 · ${facade.modelSourceLabel}',
              color: TabPalette.read.color,
              children: [
                MetricRow(
                  label: 'Tóm tắt',
                  value: analysis.summary.isNotEmpty
                      ? analysis.summary
                      : 'AI chưa trả về phần tóm tắt rõ ràng.',
                ),
                MetricRow(
                  label: 'Chủ điểm',
                  value: analysis.topics.isEmpty
                      ? 'Chưa có'
                      : analysis.topics.join(', '),
                ),
                MetricRow(
                  label: 'Hành động',
                  value: analysis.actionItems.isEmpty
                      ? 'Chưa có gợi ý hành động cụ thể từ AI.'
                      : analysis.actionItems.join(' • '),
                ),
                if (analysis.grammar != null) ...[
                  MetricRow(
                      label: 'Chủ ngữ', value: analysis.grammar!.subject),
                  MetricRow(label: 'Động từ', value: analysis.grammar!.verb),
                  MetricRow(
                      label: 'Mẫu câu', value: analysis.grammar!.pattern),
                ],
              ],
            ),
          ],
          if (facade.lastError != null &&
              !isLoadingCurrent &&
              analysis == null) ...[
            const SizedBox(height: 12),
            Text(
              context.uiText('Lỗi AI: ${facade.lastError}'),
              style: const TextStyle(color: Colors.orange, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  /// WRITE-TRANSLATE-001 — card «Luyện dịch».
  ///
  /// Bố cục theo đúng mô hình đã duyệt: câu gốc (có 2 icon nghe/mờ như các bài
  /// khác) → ô dịch của bạn → Kiểm tra → kết quả so sánh + bản dịch của máy.
  Widget _buildTranslationCard(TextProvider textProvider, TextItem currentLine) {
    final result = _translateResult;
    final target = textProvider.translationTargetLanguage;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFF29B6F6).withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.translate_rounded, color: Color(0xFF29B6F6)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.uiText('Luyện dịch'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF29B6F6).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '→ ${target.flag} ${target.nativeName}',
                  style: const TextStyle(
                    color: Color(0xFF81D4FA),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.uiText(
              'Dịch câu gốc sang ngôn ngữ đích, rồi so với bản dịch của máy.',
            ),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          TranscriptCard(
            label: context.uiText('Câu gốc'),
            text: currentLine.content,
            visibility: _transcriptVisibility,
            onCycleVisibility: _cycleTranscriptVisibility,
            onListen: () => _speakCurrentLine(textProvider),
            onListenSlow: () => _speakCurrentLineSlowly(textProvider),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _translateController,
            onChanged: (_) {
              if (_translateResult != null) {
                setState(() => _translateResult = null);
              }
            },
            minLines: 3,
            maxLines: 6,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: context.uiText('Bản dịch của bạn…'),
              hintStyle: TextStyle(color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _translateBusy
                      ? null
                      : () => _gradeTranslation(textProvider),
                  icon: _translateBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.compare_arrows_rounded),
                  label: Text(context.uiText('Kiểm tra')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _translateController.clear();
                      _translateResult = null;
                      _translateError = null;
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text(context.uiText('Làm lại')),
                ),
              ),
            ],
          ),
          if (_translateError != null) ...[
            const SizedBox(height: 10),
            Text(
              _translateError!,
              style: const TextStyle(color: Color(0xFFFF8A65), fontSize: 12),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 14),
            TranslationFeedbackCard(result: result),
          ],
        ],
      ),
    );
  }

  Widget _buildRewriteCard(TextProvider textProvider, TextItem currentLine) {
    final result = _rewriteResult;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: AppColors.success.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_outlined, color: AppColors.success),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Viết lại ý bằng câu khác',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (result != null)
                ScorePill(
                    score: result.overallScore,
                    accent: AppColors.success),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Giữ lại ý chính của câu gốc nhưng thử diễn đạt lại theo cách của riêng bạn.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              currentLine.content,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _rewriteController,
            onChanged: (value) {
              _saveWorkspaceDraftForInput(value);
              if (_rewriteResult != null || _lastAiPromptKey.isNotEmpty) {
                setState(() {
                  _rewriteResult = null;
                  _lastAiPromptKey = '';
                });
              }
            },
            minLines: 4,
            maxLines: 6,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: context.uiText('Viết lại cùng ý, không cần chép y nguyên câu gốc...'),
              hintStyle: TextStyle(color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _scoreRewrite(textProvider),
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Phân tích bài viết'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    _clearCurrentWorkspaceDraft();
                    setState(() {
                      _rewriteController.clear();
                      _rewriteResult = null;
                      _lastAiPromptKey = '';
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Làm lại'),
                ),
              ),
            ],
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: result.feedbackLabel,
              color: result.feedbackColor,
              children: [
                MetricRow(
                    label: 'Giữ ý',
                    value: '${(result.completenessScore * 100).round()}%'),
                MetricRow(
                    label: 'Hình dáng câu',
                    value: '${(result.grammarScore * 100).round()}%'),
                MetricRow(
                    label: 'Độ viết lại',
                    value: '${(result.paraphraseScore * 100).round()}%'),
                MetricRow(
                    label: 'Từ khóa đã giữ',
                    value: result.usedKeywords.isEmpty
                        ? 'Chưa rõ'
                        : result.usedKeywords.join(', ')),
                MetricRow(
                    label: 'Từ khóa còn thiếu',
                    value: result.missingKeywords.isEmpty
                        ? 'Không có'
                        : result.missingKeywords.join(', ')),
                MetricRow(
                  label: 'Nhận xét',
                  value: result.summary,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Điểm mạnh',
                  value: result.strength,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Điểm cần sửa',
                  value: result.primaryIssue,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Bước tiếp theo',
                  value: result.nextStep,
                  localizeValue: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: result.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: result.feedbackColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: result.feedbackColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            _buildRewriteAiReviewCard(currentLine: currentLine, result: result),
          ],
        ],
      ),
    );
  }

  Widget _buildRewriteAiReviewCard({
    required TextItem currentLine,
    required RewriteResult result,
  }) {
    final facade = context.watch<AiServiceFacade>();
    final hasTextInput = _rewriteController.text.trim().isNotEmpty;
    final hasMatchingAnalysis = _hasMatchingAiAnalysis(facade);
    final analysis = hasMatchingAnalysis ? facade.currentAnalysis : null;
    final isLoadingCurrent = facade.isLoading && _lastAiPromptKey.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFF81C784).withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_fix_high_outlined,
                  color: Color(0xFF81C784)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tầng 2 · AI cho viết lại ý',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: facade.hasModel
                      ? AppColors.success.withValues(alpha: 0.12)
                      : Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  facade.hasModel ? 'AI local sẵn sàng' : 'Chưa có model',
                  style: TextStyle(
                    color: facade.hasModel
                        ? const Color(0xFF81C784)
                        : Colors.orange,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Dùng AI local để xem bài viết lại đã đủ giữ ý, đủ khác câu gốc và đủ tự nhiên hay chưa.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !hasTextInput || isLoadingCurrent
                      ? null
                      : () => _runRewriteAiReview(
                          currentLine: currentLine, result: result),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Phân tích rewrite'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showAiModelSetupDialog(facade),
                  icon: const Icon(Icons.download_outlined),
                  label: Text(facade.hasModel ? 'Đổi model' : 'Cài AI local'),
                ),
              ),
            ],
          ),
          if (isLoadingCurrent) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text(
              'AI local đang phân tích mức độ viết lại và độ tự nhiên của câu...',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (analysis != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: 'AI rewrite · ${facade.modelSourceLabel}',
              color: const Color(0xFF81C784),
              children: [
                MetricRow(
                  label: 'Tóm tắt',
                  value: analysis.summary.isNotEmpty
                      ? analysis.summary
                      : 'AI chưa trả về nhận xét đủ rõ.',
                ),
                MetricRow(
                  label: 'Chủ điểm',
                  value: analysis.topics.isEmpty
                      ? 'Chưa có'
                      : analysis.topics.join(', '),
                ),
                MetricRow(
                  label: 'Gợi ý',
                  value: analysis.actionItems.isEmpty
                      ? 'Chưa có gợi ý cụ thể từ AI.'
                      : analysis.actionItems.join(' • '),
                ),
                if (analysis.grammar != null) ...[
                  MetricRow(
                      label: 'Chủ ngữ', value: analysis.grammar!.subject),
                  MetricRow(label: 'Động từ', value: analysis.grammar!.verb),
                  MetricRow(
                      label: 'Mẫu câu', value: analysis.grammar!.pattern),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(TextProvider textProvider, TextItem currentLine) {
    final result = _summaryResult;
    final signals = _documentSummarySignals;
    final assignment = _assignment!;
    final usesDocumentSignals =
        assignment.scoringProfile == ScoringProfile.documentSignals;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFF81C784).withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.short_text_rounded, color: Color(0xFF81C784)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  usesDocumentSignals
                      ? 'Tóm tắt nội dung dài'
                      : 'Tóm tắt ý bằng câu ngắn',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (result != null)
                ScorePill(
                    score: result.overallScore,
                    accent: const Color(0xFF81C784)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            usesDocumentSignals
                ? 'Viết bản tóm tắt cho toàn bộ nguồn. Phản hồi offline chỉ mô tả độ dài, mức trùng cụm và sự hiện diện từ khóa — không tự nhận là điểm hiểu nghĩa.'
                : 'Hãy rút gọn nội dung câu gốc thành một câu ngắn hơn nhưng vẫn giữ ý chính.',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              currentLine.content,
              maxLines: usesDocumentSignals ? 8 : null,
              overflow: usesDocumentSignals ? TextOverflow.ellipsis : null,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _summaryController,
            onChanged: (value) {
              _saveWorkspaceDraftForInput(value);
              if (_summaryResult != null ||
                  _documentSummarySignals != null ||
                  _lastAiPromptKey.isNotEmpty) {
                setState(() {
                  _summaryResult = null;
                  _documentSummarySignals = null;
                  _lastAiPromptKey = '';
                });
              }
            },
            minLines: usesDocumentSignals ? 7 : 3,
            maxLines: usesDocumentSignals ? 14 : 5,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: context.uiText(
                usesDocumentSignals
                    ? 'Viết bản tóm tắt toàn bài theo cách hiểu của bạn...'
                    : 'Viết một phiên bản ngắn hơn, rõ hơn, giữ đúng ý chính...',
              ),
              hintStyle: TextStyle(color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _scoreSummary(textProvider),
                  icon: const Icon(Icons.compress_outlined),
                  label: Text(
                    usesDocumentSignals ? 'Xem tín hiệu offline' : 'Chấm tóm tắt',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    _clearCurrentWorkspaceDraft();
                    setState(() {
                      _summaryController.clear();
                      _summaryResult = null;
                      _documentSummarySignals = null;
                      _lastAiPromptKey = '';
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Làm lại'),
                ),
              ),
            ],
          ),
          if (signals != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: 'Tín hiệu quan sát · không phải điểm semantic',
              color: AppColors.warning,
              children: [
                MetricRow(
                  label: 'Độ dài',
                  localizeValue: true,
                  value:
                      '${signals.draftWordCount}/${signals.sourceWordCount} từ · ${signals.compressionLabel}',
                ),
                MetricRow(
                  label: 'Cụm trùng',
                  value: signals.copiedPhraseLabel,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Từ khóa',
                  value: signals.keywordPresenceLabel,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Đã xuất hiện',
                  value: signals.presentKeywords.isEmpty
                      ? 'Chưa quan sát thấy'
                      : signals.presentKeywords.join(', '),
                ),
                MetricRow(
                  label: 'Chưa xuất hiện',
                  value: signals.absentKeywords.isEmpty
                      ? 'Không có trong danh sách quan sát'
                      : signals.absentKeywords.join(', '),
                ),
                const MetricRow(
                  label: 'Giới hạn',
                  value:
                      'Các tín hiệu trên không kết luận bản tóm tắt đúng nghĩa, đủ ý hay viết hay. Cần người học hoặc AI semantic kiểm tra riêng.',
                ),
              ],
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: result.feedbackLabel,
              color: result.feedbackColor,
              children: [
                MetricRow(
                    label: 'Giữ ý',
                    value: '${(result.contentRetentionScore * 100).round()}%'),
                MetricRow(
                    label: 'Độ cô đọng',
                    value: '${(result.brevityScore * 100).round()}%'),
                MetricRow(
                    label: 'Hình dáng câu',
                    value: '${(result.grammarScore * 100).round()}%'),
                MetricRow(
                  label: 'Tỉ lệ độ dài',
                  value: context.uiText(result.compressionLabel),
                ),
                MetricRow(
                    label: 'Từ khóa đã giữ',
                    value: result.keptKeywords.isEmpty
                        ? 'Chưa rõ'
                        : result.keptKeywords.join(', ')),
                MetricRow(
                    label: 'Từ khóa còn thiếu',
                    value: result.missedKeywords.isEmpty
                        ? 'Không có'
                        : result.missedKeywords.join(', ')),
                MetricRow(
                  label: 'Nhận xét',
                  value: result.summary,
                  localizeValue: true,
                ),
                MetricRow(
                  label: 'Bước tiếp theo',
                  value: result.nextStep,
                  localizeValue: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSummaryAiReviewCard(currentLine: currentLine, result: result),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryAiReviewCard({
    required TextItem currentLine,
    required SummaryResult result,
  }) {
    final facade = context.watch<AiServiceFacade>();
    final hasTextInput = _summaryController.text.trim().isNotEmpty;
    final hasMatchingAnalysis = _hasMatchingAiAnalysis(facade);
    final analysis = hasMatchingAnalysis ? facade.currentAnalysis : null;
    final isLoadingCurrent = facade.isLoading && _lastAiPromptKey.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: const Color(0xFFA5D6A7).withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_graph_outlined, color: Color(0xFFA5D6A7)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tầng 2 · AI cho tóm tắt',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: facade.hasModel
                      ? AppColors.success.withValues(alpha: 0.12)
                      : Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  facade.hasModel ? 'AI local sẵn sàng' : 'Chưa có model',
                  style: TextStyle(
                    color: facade.hasModel
                        ? const Color(0xFF81C784)
                        : Colors.orange,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Dùng AI local để xem bản tóm tắt có đủ ý chính, đủ ngắn gọn và đủ rõ ràng hay chưa.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !hasTextInput || isLoadingCurrent
                      ? null
                      : () => _runSummaryAiReview(
                          currentLine: currentLine, result: result),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Phân tích tóm tắt'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showAiModelSetupDialog(facade),
                  icon: const Icon(Icons.download_outlined),
                  label: Text(facade.hasModel ? 'Đổi model' : 'Cài AI local'),
                ),
              ),
            ],
          ),
          if (isLoadingCurrent) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text(
              'AI local đang kiểm tra độ cô đọng và mức giữ ý của bản tóm tắt...',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (analysis != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: 'AI summary · ${facade.modelSourceLabel}',
              color: const Color(0xFFA5D6A7),
              children: [
                MetricRow(
                  label: 'Tóm tắt',
                  value: analysis.summary.isNotEmpty
                      ? analysis.summary
                      : 'AI chưa trả về nhận xét đủ rõ.',
                ),
                MetricRow(
                  label: 'Chủ điểm',
                  value: analysis.topics.isEmpty
                      ? 'Chưa có'
                      : analysis.topics.join(', '),
                ),
                MetricRow(
                  label: 'Gợi ý',
                  value: analysis.actionItems.isEmpty
                      ? 'Chưa có gợi ý cụ thể từ AI.'
                      : analysis.actionItems.join(' • '),
                ),
                if (analysis.grammar != null) ...[
                  MetricRow(
                      label: 'Chủ ngữ', value: analysis.grammar!.subject),
                  MetricRow(label: 'Động từ', value: analysis.grammar!.verb),
                  MetricRow(
                      label: 'Mẫu câu', value: analysis.grammar!.pattern),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClozeCard(TextProvider textProvider, TextItem currentLine) {
    final result = _clozeResult;
    final isChoice = _exerciseType == _WriteExerciseType.clozeChoice;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isChoice ? const Color(0xFFAB47BC) : AppColors.warning)
              .withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isChoice ? Icons.quiz_outlined : Icons.rule_folder_outlined,
                color: isChoice
                    ? const Color(0xFFAB47BC)
                    : AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isChoice ? 'Cloze · Chọn đáp án' : 'Cloze · Điền từ',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (result != null)
                ScorePill(
                  score: result.score,
                  accent: isChoice
                      ? const Color(0xFFAB47BC)
                      : AppColors.warning,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isChoice
                ? 'Chọn từ đúng cho từng ô trống để kiểm tra khả năng nhớ theo ngữ cảnh.'
                : 'Điền lại các từ khóa đã được ẩn khỏi câu hiện tại.',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          _buildSentencePreview(textProvider, currentLine.content),
          const SizedBox(height: 14),
          if (isChoice) _buildChoiceInputs() else _buildTypingInputs(),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _blankPrompts.isEmpty ? null : _checkCloze,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Kiểm tra'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final provider = context.read<TextProvider>();
                    setState(() {
                      _resetExerciseForLine(provider, regenerateCloze: true);
                    });
                  },
                  icon: const Icon(Icons.shuffle),
                  label: const Text('Đổi ô trống'),
                ),
              ),
            ],
          ),
          if (_showAnswer && _blankPrompts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.uiText('Đáp án: ${_blankPrompts.map((e) => '${e.number}. ${e.answer}').join('   •   ')}'),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            FeedbackCard(
              title: result.feedbackLabel,
              color: result.feedbackColor,
              children: [
                MetricRow(
                  label: 'Đúng',
                  value: '${result.correctCount}/${result.totalCount}',
                ),
                MetricRow(
                  label: 'Chi tiết',
                  value: result.details(_blankPrompts),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSentencePreview(TextProvider textProvider, String line) {
    final tokens = line.split(RegExp(r'\s+'));
    final blankIndexMap = {
      for (final prompt in _blankPrompts) prompt.tokenIndex: prompt,
    };

    return TranscriptCard(
      label: context.uiText('Câu có ô trống'),
      // WRITE-TRANSCRIPT-001: câu gốc của Cloze MỜ sẵn — đọc được cả câu thì
      // người học suy ra từ bằng ngữ cảnh chứ không nhớ; chỉ khi bí mới bấm
      // ◐ để làm rõ. Icon 🔊 cho nghe cả câu để đoán từ theo âm.
      visibility: _transcriptVisibility,
      onCycleVisibility: _cycleTranscriptVisibility,
      onListen: () => _speakCurrentLine(textProvider),
      onListenSlow: () => _speakCurrentLineSlowly(textProvider),
      trailing: _blankPrompts.isEmpty
          ? null
          : TextButton.icon(
              onPressed: () => setState(() {
                final showing = !_showAnswer;
                _showAnswer = showing;
                // Hiện đáp án mà câu vẫn mờ thì vô nghĩa — mở cả hai cùng lúc.
                if (showing) _transcriptOverride = TranscriptVisibility.clear;
              }),
              icon: Icon(
                _showAnswer ? Icons.visibility_off : Icons.visibility,
                size: 16,
              ),
              label: Text(_showAnswer ? 'Ẩn đáp án' : 'Hiện đáp án'),
            ),
      child: Wrap(
        spacing: 6,
        runSpacing: 10,
        children: [
          for (int i = 0; i < tokens.length; i++)
            if (blankIndexMap.containsKey(i))
              BlankInlineBadge(
                number: blankIndexMap[i]!.number,
                answer: blankIndexMap[i]!.answer,
                reveal: _showAnswer,
                // WRITE-FEEDBACK-002: chấm xong thì badge tự nói đúng/sai.
                userAnswer: _clozeResult != null &&
                        blankIndexMap[i]!.number - 1 <
                            _clozeResult!.userAnswers.length
                    ? _clozeResult!.userAnswers[blankIndexMap[i]!.number - 1]
                    : null,
              )
            else
              // KHÔNG đặt màu ở đây: TranscriptCard bọc DefaultTextStyle để
              // mức «mờ» phủ được cả chữ thường (xem _buildBody). Dùng
              // `material.Text` cho nội dung tài liệu (không qua shim dịch UI).
              material.Text(
                tokens[i],
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
        ],
      ),
    );
  }

  Widget _buildTypingInputs() {
    return Column(
      children: List.generate(_blankPrompts.length, (index) {
        final prompt = _blankPrompts[index];
        final result = _clozeResult;
        final isCorrect =
            result != null && result.userAnswers[index] == prompt.answer;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _blankControllers[index],
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: context.uiText('Ô ${prompt.number}'),
              hintText: context.uiText('Nhập từ cần điền'),
              labelStyle: TextStyle(color: Colors.grey[400]),
              hintStyle: TextStyle(color: Colors.grey[600]),
              suffixIcon: result == null
                  ? null
                  : Icon(
                      isCorrect ? Icons.check_circle : Icons.cancel,
                      color: isCorrect ? Colors.green : Colors.redAccent,
                    ),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildChoiceInputs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(_blankPrompts.length, (index) {
        final prompt = _blankPrompts[index];
        final options = index < _choiceOptions.length
            ? _choiceOptions[index]
            : const <String>[];
        final result = _clozeResult;

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.uiText('Ô ${prompt.number}'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: options.map((option) {
                  final selected = _selectedChoices[index] == option;
                  final isCorrect = result != null && option == prompt.answer;
                  final isWrongPicked =
                      result != null && selected && option != prompt.answer;

                  Color border = Colors.white.withValues(alpha: 0.08);
                  if (isCorrect && result != null) border = Colors.green;
                  if (isWrongPicked) border = Colors.redAccent;

                  return ChoiceChip(
                    selected: selected,
                    label: Text(option),
                    onSelected: (_) {
                      setState(() {
                        _selectedChoices[index] = option;
                        _clozeResult = null;
                      });
                    },
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                    backgroundColor: Colors.white.withValues(alpha: 0.04),
                    selectedColor: const Color(0xFFAB47BC),
                    side: BorderSide(color: border),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }),
    );
  }
}

