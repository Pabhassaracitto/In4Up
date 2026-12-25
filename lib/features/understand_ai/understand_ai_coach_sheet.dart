// lib/features/understand_ai/understand_ai_coach_sheet.dart
//
// I4U — Prompt Agent 2: sheet "Trợ lý hiểu bài" (action trong header workspace
// tab Hiểu, KHÔNG phải mode thứ ba).
//
// Nguyên tắc:
//   1. Sheet là SNAPSHOT: nhận UnderstandAiContext + lines sẵn có, không đọc
//      provider khi mở — đóng sheet/chat không thể làm mất audio position,
//      current line, mode Đồng bộ/Shadowing hay state UnderstandProvider.
//   2. Trước khi gửi, context hiện rõ trong card "Ngữ cảnh sẽ gửi cho AI".
//   3. Không ghi âm, không upload audio — toàn bộ flow chỉ làm việc với text.
//   4. Quick action → mở lại AiChatScreen hiện có với nháp câu hỏi; người
//      dùng thấy và sửa được trước khi bấm gửi.

// NOTE: chỉ import localized_material.dart (export material + Text shim +
// uiText). Import thêm material trực tiếp sẽ làm tên `Text` ambiguous.
import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/orchestrator/study_orchestrator.dart';
import 'package:in4up/core/orchestrator/workflow_state.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../../screens/ai_chat/ai_chat_screen.dart';
import 'understand_ai_context.dart';
import 'understand_ai_prompts.dart';

/// Callback khi người dùng bấm một quick action (optional — thay cho hành vi
/// mặc định là mở AiChatScreen với nháp câu hỏi).
typedef UnderstandAiAskCallback = void Function(
  UnderstandAiQuickAction action,
  UnderstandAiContext aiContext,
);

/// Mở sheet "Trợ lý hiểu bài".
///
/// [onAsk]/[onOpenChat] là callback optional (dùng cho test / caller đặc
/// biệt). Mặc định: đóng sheet rồi push [AiChatScreen] kèm context + nháp.
Future<void> showUnderstandAiCoachSheet({
  required BuildContext context,
  required UnderstandAiContext aiContext,
  List<String> lines = const [],
  UnderstandAiAskCallback? onAsk,
  VoidCallback? onOpenChat,
}) async {
  await showAppGlassModalSheet(
    context: context,
    backgroundColor: AppSurfaceTone.modal,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => UnderstandAiCoachSheet(
      aiContext: aiContext,
      lines: lines,
      onAsk: onAsk,
      onOpenChat: onOpenChat,
    ),
  );
}

class UnderstandAiCoachSheet extends StatefulWidget {
  final UnderstandAiContext aiContext;

  /// Toàn bộ dòng lyric của bài (text thuần) — để người dùng dịch chuyển
  /// câu đang hỏi bằng ◀ ▶ mà không đụng vào player.
  final List<String> lines;

  /// Optional: thay hành vi mặc định (push AiChatScreen) khi bấm quick action.
  final UnderstandAiAskCallback? onAsk;

  /// Optional: thay hành vi mặc định khi bấm "Mở AI Chat".
  final VoidCallback? onOpenChat;

  const UnderstandAiCoachSheet({
    super.key,
    required this.aiContext,
    required this.lines,
    this.onAsk,
    this.onOpenChat,
  });

  @override
  State<UnderstandAiCoachSheet> createState() => _UnderstandAiCoachSheetState();
}

class _UnderstandAiCoachSheetState extends State<UnderstandAiCoachSheet> {
  late int _focusIndex;

  // ORCH-001: lượt chuẩn bị ngữ cảnh/câu hỏi chạy qua StudyOrchestrator
  // tuần tự (có timeout + mã lỗi + retry cục bộ). Trạng thái từng bước
  // hiện trong sheet ở [_WorkflowStatusPanel] — không spinner toàn màn.
  StudyOrchestrator? _orchestrator;
  StudyWorkflow? _workflow;
  UnderstandAiQuickAction? _pendingAction;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    // Mặc định hỏi về dòng đang phát; audio chưa chạy thì về dòng đầu.
    _focusIndex =
        widget.aiContext.focusLineIndex ?? (widget.lines.isEmpty ? -1 : 0);
  }

  UnderstandAiContext _currentContext() {
    return UnderstandAiContext.fromLineTexts(
      lines: widget.lines,
      currentLineIndex: widget.aiContext.currentLineIndex ?? -1,
      focusLineIndex: _focusIndex,
      sourceTitle: widget.aiContext.sourceTitle,
      learningMode: widget.aiContext.learningMode,
      targetLanguage: widget.aiContext.targetLanguage,
      learnerLevel: widget.aiContext.learnerLevel,
    );
  }

  void _moveFocus(int delta) {
    final next = _focusIndex + delta;
    if (next < 0 || next >= widget.lines.length) return;
    setState(() => _focusIndex = next);
  }

  // ORCH-001: dựng context + prompt thành hai bước tuần tự qua
  // StudyOrchestrator. Bước nào lỗi thì sheet giữ nguyên trạng thái của
  // bước đó (kèm mã lỗi trong workflow) và hiện nút thử lại — retry chỉ
  // chạy lại từ bước failed, output của bước đã completed được dùng lại.
  // Cả hai bước này đều nhẹ (thuần text) nên không khai báo heavyKind;
  // tác vụ AI nặng ở lượt chat vẫn do AiServiceFacade tự bọc
  // HeavyTaskMonitor như trước.
  Future<void> _handleAsk(UnderstandAiQuickAction action) async {
    if (_running) return;
    final orchestrator = StudyOrchestrator(
      onChanged: (workflow) {
        if (mounted) setState(() => _workflow = workflow);
      },
    );
    _orchestrator = orchestrator;
    setState(() {
      _pendingAction = action;
      _running = true;
    });
    final workflow = await orchestrator.run(
      id: 'understand-ai-${action.name}',
      steps: [
        StudyStepDefinition(
          id: 'build_context',
          body: (outputs) async {
            final aiContext = _currentContext();
            outputs['build_context'] = aiContext;
            return aiContext;
          },
        ),
        StudyStepDefinition(
          id: 'build_prompt',
          body: (outputs) async {
            final aiContext = outputs['build_context'] as UnderstandAiContext;
            final prompt = buildUnderstandQuickPrompt(action, aiContext);
            outputs['build_prompt'] = prompt;
            return prompt;
          },
        ),
      ],
    );
    if (!mounted) return;
    setState(() => _running = false);
    // Còn bước failed: ở lại sheet để người dùng bấm thử lại.
    if (workflow.hasFailure) return;
    _openChatFromOutputs(action, orchestrator);
  }

  /// Retry cục bộ: chỉ chạy lại từ bước failed đầu tiên của lượt vừa rồi.
  Future<void> _handleRetry() async {
    final orchestrator = _orchestrator;
    if (orchestrator == null || _running) return;
    setState(() => _running = true);
    final workflow = await orchestrator.retryFailed();
    if (!mounted) return;
    setState(() => _running = false);
    if (workflow == null || workflow.hasFailure) return;
    final action = _pendingAction;
    if (action == null) return;
    _openChatFromOutputs(action, orchestrator);
  }

  void _openChatFromOutputs(
    UnderstandAiQuickAction action,
    StudyOrchestrator orchestrator,
  ) {
    _openChat(
      action,
      orchestrator.outputs['build_context'] as UnderstandAiContext,
      orchestrator.outputs['build_prompt'] as String,
    );
  }

  // Đóng sheet rồi mở chat. Navigator được giữ TRƯỚC khi pop để không phải
  // giữ context của sheet sau khi nó bị dispose.
  void _openChat(
    UnderstandAiQuickAction action,
    UnderstandAiContext aiContext,
    String prompt,
  ) {
    final callback = widget.onAsk;
    final navigator = Navigator.of(context);
    navigator.pop();
    if (callback != null) {
      callback(action, aiContext);
      return;
    }
    navigator.push(
      MaterialPageRoute(
        builder: (_) => AiChatScreen(context: aiContext, initialDraft: prompt),
      ),
    );
  }

  void _handleOpenChat() {
    final aiContext = _currentContext();
    final callback = widget.onOpenChat;
    final navigator = Navigator.of(context);
    navigator.pop();
    if (callback != null) {
      callback();
      return;
    }
    navigator.push(
      MaterialPageRoute(builder: (_) => AiChatScreen(context: aiContext)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aiContext = _currentContext();
    // Quick action cần lyric thì chỉ bật khi context có text; gợi ý luôn bật.
    // Khi orchestrator đang chạy thì khóa mọi quick action để không mở hai
    // lượt chuẩn bị chồng nhau trong cùng một sheet.
    bool enabledFor(UnderstandAiQuickAction action) =>
        !_running && (!action.requiresLyrics || aiContext.hasText);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    color: AppColors.jade,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.uiText('Trợ lý hiểu bài'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.uiText('Đóng'),
                    icon: const Icon(Icons.close, size: 20),
                    color: Colors.white54,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _ContextPreviewCard(
                aiContext: aiContext,
                lines: widget.lines,
                focusIndex: _focusIndex,
                onMoveFocus: _moveFocus,
              ),
              // ORCH-001: trạng thái theo bước hiện ngay trong sheet (khu
              // vực của chính sheet, không spinner toàn màn). Panel chỉ
              // xuất hiện sau lượt chuẩn bị đầu tiên; nút thử lại chỉ
              // hiện khi có bước failed.
              if (_workflow != null) ...[
                const SizedBox(height: 14),
                _WorkflowStatusPanel(
                  workflow: _workflow!,
                  running: _running,
                  onRetry: _handleRetry,
                ),
              ],
              const SizedBox(height: 14),
              _QuickActionTile(
                icon: Icons.lightbulb_outline,
                label: context.uiText('Giải thích câu này'),
                color: AppColors.jade,
                enabled: enabledFor(UnderstandAiQuickAction.explainSentence),
                onTap: () => unawaited(
                  _handleAsk(UnderstandAiQuickAction.explainSentence),
                ),
              ),
              const SizedBox(height: 8),
              _QuickActionTile(
                icon: Icons.summarize_outlined,
                label: context.uiText('Tóm tắt đoạn vừa nghe'),
                color: const Color(0xFF7DD3FC),
                enabled: enabledFor(UnderstandAiQuickAction.summarizeRecent),
                onTap: () => unawaited(
                  _handleAsk(UnderstandAiQuickAction.summarizeRecent),
                ),
              ),
              const SizedBox(height: 8),
              _QuickActionTile(
                icon: Icons.quiz_outlined,
                label: context.uiText('Kiểm tra hiểu bài'),
                color: const Color(0xFF4ADE80),
                enabled: enabledFor(UnderstandAiQuickAction.checkComprehension),
                onTap: () => unawaited(
                  _handleAsk(UnderstandAiQuickAction.checkComprehension),
                ),
              ),
              const SizedBox(height: 8),
              _QuickActionTile(
                icon: Icons.tips_and_updates_outlined,
                label: context.uiText('Cho tôi một gợi ý'),
                color: AppColors.warning,
                enabled: enabledFor(UnderstandAiQuickAction.giveHint),
                onTap: () =>
                    unawaited(_handleAsk(UnderstandAiQuickAction.giveHint)),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: _handleOpenChat,
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: Text(context.uiText('Mở AI Chat')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card hiển thị NGUYÊN VĂN những gì sẽ gửi cho AI — người dùng thấy trước
/// khi bấm bất kỳ quick action nào.
class _ContextPreviewCard extends StatelessWidget {
  final UnderstandAiContext aiContext;
  final List<String> lines;
  final int focusIndex;
  final void Function(int delta) onMoveFocus;

  const _ContextPreviewCard({
    required this.aiContext,
    required this.lines,
    required this.focusIndex,
    required this.onMoveFocus,
  });

  @override
  Widget build(BuildContext context) {
    final modeLabel = aiContext.learningMode == UnderstandLearningMode.shadowing
        ? 'Shadowing'
        : context.uiText('Đồng bộ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.jade.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.article_outlined,
                size: 14,
                color: Color(0xFF7DD3FC),
              ),
              const SizedBox(width: 6),
              Text(
                context.uiText('Ngữ cảnh sẽ gửi cho AI'),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ContextChip(
                icon: aiContext.learningMode ==
                        UnderstandLearningMode.shadowing
                    ? Icons.record_voice_over
                    : Icons.sync,
                label: modeLabel,
              ),
              if (aiContext.focusLineIndex != null)
                _ContextChip(
                  icon: Icons.format_list_numbered,
                  label: context.uiText(
                    'Dòng ${aiContext.focusLineIndex! + 1}',
                  ),
                ),
            ],
          ),
          if (aiContext.sourceTitle != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.audiotrack_outlined,
                  size: 12,
                  color: Colors.white38,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    aiContext.sourceTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (lines.isEmpty)
            Text(
              context.uiText('Chưa có câu nào đang phát'),
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            )
          else
            Row(
              children: [
                _StepperButton(
                  tooltip: context.uiText('Câu trước'),
                  icon: Icons.chevron_left,
                  onPressed: focusIndex > 0 ? () => onMoveFocus(-1) : null,
                ),
                Expanded(
                  child: Text(
                    aiContext.selectedText ?? '',
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
                _StepperButton(
                  tooltip: context.uiText('Câu kế tiếp'),
                  icon: Icons.chevron_right,
                  onPressed: focusIndex < lines.length - 1
                      ? () => onMoveFocus(1)
                      : null,
                ),
              ],
            ),
          if (aiContext.surroundingText != null) ...[
            const SizedBox(height: 6),
            Text(
              aiContext.surroundingText!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 12,
                color: Color(0xFF4ADE80),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(
                    'Chỉ gửi đoạn văn bản này — không gửi audio, không tự ghi âm.',
                  ),
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Nút ◀ ▶ nhỏ gọn cho việc chọn câu hỏi trong card ngữ cảnh.
class _StepperButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  const _StepperButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: 18,
      color: Colors.white54,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
      onPressed: onPressed,
    );
  }
}

class _ContextChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ContextChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white54),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// ORCH-001: trạng thái từng bước của lượt chuẩn bị (context → prompt),
/// hiện ngay trong sheet. Nút "Thử lại" chỉ xuất hiện khi workflow có
/// bước failed; retry chạy lại từ bước đó (xem StudyOrchestrator).
class _WorkflowStatusPanel extends StatelessWidget {
  final StudyWorkflow workflow;
  final bool running;
  final VoidCallback onRetry;

  const _WorkflowStatusPanel({
    required this.workflow,
    required this.running,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final step in workflow.steps) _stepRow(context, step),
          if (workflow.canRetry) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: running ? null : onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(context.uiText('Thử lại')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepRow(BuildContext context, WorkflowStep step) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          _statusIcon(step.status),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText(_stepLabel(step.id)),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            context.uiText(_statusLabel(step.status)),
            style: TextStyle(
              color: _statusColor(step.status),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusIcon(WorkflowStatus status) => switch (status) {
        WorkflowStatus.running => const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        WorkflowStatus.completed => const Icon(Icons.check_circle_outline,
            size: 16, color: AppColors.success),
        WorkflowStatus.failed =>
          const Icon(Icons.error_outline, size: 16, color: AppColors.danger),
        WorkflowStatus.skipped => const Icon(Icons.skip_next_outlined,
            size: 16, color: Colors.white38),
        WorkflowStatus.pending => const Icon(Icons.circle_outlined,
            size: 16, color: Colors.white38),
      };

  // Màu theo token AppColors (design_lint cấm hex "gào" ngoài baseline).
  Color _statusColor(WorkflowStatus status) => switch (status) {
        WorkflowStatus.completed => AppColors.success,
        WorkflowStatus.failed => AppColors.danger,
        WorkflowStatus.running => AppColors.accentPrimary,
        _ => Colors.white38,
      };

  // Nhãn bước theo id ổn định của orchestrator; mọi chữ hiển thị đều qua
  // uiText ở nơi dựng (xem _stepRow).
  String _stepLabel(String stepId) => switch (stepId) {
        'build_context' => 'Chuẩn bị ngữ cảnh',
        'build_prompt' => 'Chuẩn bị câu hỏi',
        _ => stepId,
      };

  String _statusLabel(WorkflowStatus status) => switch (status) {
        WorkflowStatus.pending => 'Đang chờ',
        WorkflowStatus.running => 'Đang chuẩn bị',
        WorkflowStatus.completed => 'Đã xong',
        WorkflowStatus.failed => 'Thất bại',
        WorkflowStatus.skipped => 'Bỏ qua',
      };
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.38,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
