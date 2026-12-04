import 'dart:async';

import 'package:flutter/services.dart';

import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/app_radius.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up_ai/in4up_ai.dart';
import '../../widgets/heavy_task_warning_banner.dart';
import 'ai_model_options_sheet.dart';
import 'package:provider/provider.dart';

import '../../features/mascot/mascot_skin_preference.dart';
import '../../features/mascot/mascot_stage_preference.dart';
import '../../features/mascot/widgets/mascot_avatar.dart';
import '../../features/mascot/widgets/sara_live_stage_sheet.dart';
import '../../features/tts/tts_service.dart';
import '../../features/understand_ai/understand_ai_context.dart';
import 'ai_chat_markdown.dart';

/// Màn chat AI dùng chung (Home) và cho Trợ lý hiểu bài (tab Hiểu).
///
/// [context] là ngữ cảnh tab Hiểu — OPTIONAL để caller cũ
/// (`const AiChatScreen()` từ Home) không đổi và vẫn compile. Khi khác null,
/// banner trên cùng hiển thị rõ ngữ cảnh sẽ gửi; người dùng thấy và sửa được
/// câu hỏi (nháp) trước khi bấm gửi. Không tự gửi, không tự upload audio.
class AiChatScreen extends StatefulWidget {
  /// Ngữ cảnh AI Coach từ tab Hiểu. Null = chat chung từ Home.
  final UnderstandAiContext? context;

  /// Nháp câu hỏi có sẵn (quick action) — người dùng duyệt lại trước khi gửi.
  final String? initialDraft;

  const AiChatScreen({super.key, this.context, this.initialDraft});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  /// PSRC-264: ngữ cảnh tab Hiểu chỉ đính vào prompt của lượt ĐẦU tiên.
  /// Banner vẫn hiện suốt, nhưng các câu hỏi sau không bị "dính" ngữ cảnh
  /// cũ nữa — trước đây block ngữ cảnh được nối THẲNG vào MỌI tin ⇒ lịch sử
  /// hội thoại cứ thế lặp lại prompt cũ ở mọi lượt.
  bool _coachContextSent = false;

  @override
  void initState() {
    super.initState();
    MascotSkinPreference.instance.load();
    MascotStagePreference.instance.load();
    // P1-1 (OPT-001): AI init lazy — kích hoạt khi mở màn AI Chat (trước đây
    // chạy eager ở main.dart). initializeAsync() idempotent — no-op nếu đã
    // init; sendMessage cũng tự await init nếu người dùng gửi ngay.
    unawaited(AiServiceFacade().initializeAsync());
    // Nháp từ quick action: hiển thị lại đúng những gì sẽ gửi — người dùng
    // có thể sửa/xoá trước khi bấm gửi (không tự động gửi).
    final draft = widget.initialDraft;
    if (draft != null && draft.isNotEmpty) {
      _controller.text = draft;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    // WP1 (API-002): đóng màn giữa lúc remote đang generate ⇒ hủy request
    // NGAY (đóng socket) — token API không được chảy tiếp sau khi dispose
    // (luật chi phí BYOK). Engine local không bị ảnh hưởng (hàng đợi cũ).
    AiServiceFacade().stopGenerating();
    super.dispose();
  }

  Future<void> _send(AiServiceFacade facade) async {
    final question = _controller.text.trim();
    if (question.isEmpty || facade.isChatLoading || _sending) return;
    final coach = widget.context;
    // PSRC-264: ngữ cảnh đi MỘT LẦN qua `oneShotContext` (lưu RIÊNG khỏi text
    // hiển thị) — bubble chỉ hiện câu hỏi người dùng gõ, và engine KHÔNG tái
    // đính block này vào các lượt sau (lịch sử hội thoại giữ prompt thuần).
    final attachCoach = coach != null && !_coachContextSent;
    final oneShot = attachCoach
        ? '''Ngữ cảnh trợ lý hiểu bài:
Bài: ${coach.sourceTitle ?? 'Không rõ'}
Câu trọng tâm: ${coach.selectedText ?? 'Chưa chọn câu'}
Các câu xung quanh: ${coach.surroundingText ?? 'Không có'}
Đoạn vừa nghe: ${coach.recentText ?? 'Không có'}'''
        : null;
    _controller.clear();
    // The composer blocks a second send without clearing its draft. The
    // facade queue remains intact for callers outside this screen.
    _sending = true;
    try {
      await facade.sendMessage(question, oneShotContext: oneShot);
      // Chỉ đánh dấu đã gửi khi lượt chạy xong mà không ném lỗi.
      if (attachCoach) _coachContextSent = true;
    } finally {
      _sending = false;
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Import model + snackbar kết quả rõ ràng (tên file, dung lượng, lỗi thật).
  Future<void> _importModel(
    BuildContext context,
    AiServiceFacade facade, {
    bool confirmedRisk = false,
  }) async {
    final success = await facade.importModelFromUser(
      userConfirmedRisk: confirmedRisk,
    );
    if (!context.mounted) return;
    final verdict = facade.lastModelFitVerdict;
    if (!success && verdict?.needsConfirmation == true && !confirmedRisk) {
      // Chưa có số liệu RAM (hoặc model lớn): xác nhận rõ ràng thay vì tự nạp.
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(context.uiText('Model lớn hơn ngưỡng gợi ý')),
          content: Text(
            context.uiText(
              'Thiết bị không trả đủ số liệu RAM, hoặc file model lớn hơn '
              'mức khuyến nghị (RAM đỉnh chỉ là ước tính). Nạp model có thể '
              'làm app chậm, nóng máy hoặc bị hệ thống thu hồi. Vẫn thử?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.uiText('Không')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.uiText('Vẫn thử')),
            ),
          ],
        ),
      );
      if (ok == true && context.mounted) {
        await _importModel(context, facade, confirmedRisk: true);
      }
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    if (success) {
      final name = facade.modelFileName ?? '';
      final sizeMb = facade.modelSizeBytes != null
          ? (facade.modelSizeBytes! / (1024 * 1024)).toStringAsFixed(0)
          : null;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('AI local đã sẵn sàng') +
                (name.isNotEmpty ? ' — $name' : '') +
                (sizeMb != null ? ' ($sizeMb MB)' : ''),
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            facade.importError ?? context.uiText('Chưa import được model .gguf.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final coachContext = widget.context;
    // GLASS-SYNC-001: bật gương ⇒ AppBar + nền thủy triều Sara.
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      backgroundColor: glassOn ? Colors.transparent : AppSurfaceTone.base,
      appBar: AppBar(
        title: Text(
          coachContext != null
              ? context.uiText('Trợ lý hiểu bài')
              : context.uiText('I4U AI Chat'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        // GLASS-SYNC-001: AppBar cùng chất kính jade với shell.
        backgroundColor: glassOn ? Colors.transparent : AppSurfaceTone.elevated,
        flexibleSpace: glassOn
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,
        actions: [
          IconButton(
            key: const Key('ai-mascot-stage-button'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            tooltip: context.uiText('Khung cận cảnh khẩu hình Sara'),
            onPressed: () => showSaraLiveStageSheet(context),
            icon: const Icon(Icons.face_rounded, size: 21),
          ),
          IconButton(
            key: const Key('ai-mascot-skin-button'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            tooltip: context.uiText('Đổi diện mạo linh vật'),
            onPressed: () => showMascotSkinPickerSheet(context),
            icon: const MascotAvatar(size: 26),
          ),
          Consumer<AiServiceFacade>(
            builder: (context, facade, _) => IconButton(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              tooltip: context.uiText(
                facade.hasModel
                    ? 'AI model đã sẵn sàng'
                    : 'Import AI model',
              ),
              icon: facade.isImportActive
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      // Có FILE model (dù engine đang nạp/lỗi) ⇒ không hiện
                      // icon "tải về" như thể chưa có gì.
                      facade.hasModel || facade.hasModelFile
                          ? Icons.memory
                          : Icons.download_for_offline_outlined,
                    ),
              onPressed: facade.isImportActive
                  ? null
                  : () => _importModel(context, facade),
            ),
          ),
          Consumer<AiServiceFacade>(
            builder: (context, facade, _) => IconButton(
              key: const Key('ai-model-options-button'),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              tooltip: context.uiText('Chọn model theo thiết bị'),
              icon: const Icon(Icons.tune),
              onPressed: () => showAiModelOptionsSheet(context, facade),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            tooltip: context.uiText('Xóa cuộc trò chuyện'),
            icon: const Icon(Icons.delete_sweep_outlined),
            // PLAN-049 P1-3: hỏi lại trước khi xoá — lịch sử chat persist
            // xuyên restart, một chạm oan là mất cả phiên.
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  backgroundColor: AppSurfaceTone.modal,
                  title: Text(
                    context.uiText('Xóa cuộc trò chuyện'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: Text(context.uiText('Hủy')),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: Text(context.uiText('Xóa')),
                    ),
                  ],
                ),
              );
              if (!context.mounted || confirmed != true) return;
              context.read<AiServiceFacade>().clearChat();
            },
          ),
        ],
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: Column(
          children: [
            // Trạng thái model LUÔN HIỆN — hết cảnh "nạp chưa mà không biết".
            Consumer<AiServiceFacade>(
              builder: (context, facade, _) =>
                  _ModelStatusBanner(facade: facade),
            ),
            // WP1 (API-002): nhãn định tuyến server AI + đếm token (BYOK).
            Consumer<AiServiceFacade>(
              builder: (context, facade, _) =>
                  _RemoteRouteBanner(facade: facade),
            ),
            HeavyTaskWarningBanner(
              message: context.uiText(
                'Đang có nhiều tác vụ AI nặng chạy cùng lúc — máy có thể nóng '
                'và tốn RAM. Đợi một tác vụ xong rồi tiếp tục.',
              ),
            ),
            // A static banner avoids rebuilding message bubbles and GPU fades.
            Consumer<AiServiceFacade>(
              builder: (context, facade, _) => ThinkingIndicator(
                isLoading: facade.isChatLoading,
                messages: facade.chatMessages,
              ),
            ),
            // Trợ lý hiểu bài: hiển thị rõ ngữ cảnh được gắn kèm (chỉ text).
            if (coachContext != null)
              _UnderstandCoachBanner(aiContext: coachContext),
            Expanded(
              child: Consumer<AiServiceFacade>(
                builder: (context, facade, _) {
                  final messages = facade.chatMessages;
                  if (messages.isEmpty) {
                    // PLAN-049 P1-2: chip gợi ý chỉ ĐIỀN chữ vào ô nhập —
                    // người dùng sửa rồi tự bấm gửi (không tự động gửi).
                    return _EmptyChat(
                      onPick: (suggestion) {
                        _controller.text = suggestion;
                        _controller.selection = TextSelection.collapsed(
                          offset: suggestion.length,
                        );
                      },
                    );
                  }
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    itemCount: messages.length,
                    itemBuilder: (_, index) {
                      final msg = messages[index];
                      final isStreamingThis = facade.isChatLoading &&
                          index == messages.length - 1 &&
                          msg.role != ChatRole.user;
                      return _MessageBubble(
                        message: msg,
                        busy: isStreamingThis,
                      );
                    },
                  );
                },
              ),
            ),
            Consumer<AiServiceFacade>(
              builder: (context, facade, _) => Container(
                decoration: BoxDecoration(
                  color: AppSurfaceTone.elevated,
                  border: Border(top: BorderSide(color: AppColors.borderSubtle)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            minLines: 1,
                            maxLines: 5,
                            textInputAction: TextInputAction.newline,
                            onSubmitted: (_) => _send(facade),
                            decoration: InputDecoration(
                              hintText: context.uiText(
                                'Hỏi I4U về từ vựng, ngữ pháp...',
                              ),
                              filled: true,
                              fillColor: AppSurfaceTone.base,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: const BorderSide(
                                  color: AppColors.borderStrong,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: const BorderSide(
                                  color: AppColors.accentPrimary,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: const BorderSide(
                                  color: AppColors.borderStrong,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Remote keeps its Stop action; local blocks a second send.
                        IconButton.filled(
                          constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor:
                                facade.isChatLoading && facade.isRemoteChatActive
                                    ? AppColors.danger
                                    : AppColors.accentPrimary,
                            foregroundColor: Colors.white,
                          ),
                          tooltip: context.uiText(
                              facade.isChatLoading && facade.isRemoteChatActive
                                  ? 'Dừng tạo câu trả lời'
                                  : 'Gửi'),
                          onPressed:
                              facade.isChatLoading && facade.isRemoteChatActive
                                  ? facade.stopGenerating
                                  : facade.isChatLoading
                                      ? null
                                      : () => _send(facade),
                          icon: facade.isChatLoading && facade.isRemoteChatActive
                              ? const Icon(Icons.stop_rounded)
                              : facade.isChatLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.arrow_upward_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Static pre-response indicator. The latest assistant text means the first
/// token (or complete local response) is already visible.
class ThinkingIndicator extends StatelessWidget {
  final bool isLoading;
  final List<ChatMessage> messages;

  const ThinkingIndicator({
    super.key,
    required this.isLoading,
    required this.messages,
  });

  @override
  Widget build(BuildContext context) {
    final last = messages.isEmpty ? null : messages.last;
    final hasAnswer = last?.role == ChatRole.assistant && last!.text.isNotEmpty;
    if (!isLoading || hasAnswer) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: AppSurfaceTone.elevated,
      child: Row(children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(context.uiText('Đang suy nghĩ…'),
            style: const TextStyle(fontSize: 12)),
      ]),
    );
  }
}

/// Banner trạng thái model — các trạng thái rõ ràng:
///   - chưa có model: vàng, bấm được để import
///   - đang copy file: progress 0–100%
///   - đang tải (URL): progress 0–100%
///   - engine lỗi / bị OOM thu hồi: đỏ + "Thử lại" (khởi động lại engine)
///   - đang nạp native: spinner (1–2 phút với file lớn)
///   - sẵn sàng: xanh + tên file + dung lượng
///
/// AI-CHAT-01 (audit B3): "Chưa nạp model AI — import file .gguf" chỉ được
/// hiện khi THẬT SỰ không có file model. Đang generate (state=processing),
/// đang nạp lại sau timeout hay engine vừa bị thu hồi đều KHÔNG được rơi vào
/// nhánh vàng đó — đó chính là cảnh "banner xanh nhảy vàng ngay sau khi gửi".
class _ModelStatusBanner extends StatelessWidget {
  final AiServiceFacade facade;
  const _ModelStatusBanner({required this.facade});

  @override
  Widget build(BuildContext context) {
    final ui = context.uiText;

    // 1) Đang copy file đã chọn — PSRC-23: có nút Huỷ (bắt chước pattern
    // nút Huỷ download ở stt_model_settings_screen.dart:674-681).
    if (facade.importStage == AiImportStage.copying) {
      final pct = (facade.importProgress * 100).toStringAsFixed(0);
      return _banner(
        color: const Color(0xFF1A2440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        context.uiText('${ui('Đang copy model…')} $pct%'),
                        style: const TextStyle(fontSize: 12)),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.cancel, size: 16),
                    label: Text(ui('Huỷ')),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                    onPressed: facade.cancelImport,
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(
              value: facade.importProgress,
              minHeight: 4,
            ),
          ],
        ),
      );
    }

    // 2) Đang tải từ URL — PSRC-23: có nút Huỷ (chỉ huỷ khi downloading,
    // không huỷ khi loading/nạp vào RAM).
    if (facade.importStage == AiImportStage.downloading) {
      final pct = (facade.importProgress * 100).toStringAsFixed(0);
      return _banner(
        color: const Color(0xFF1A2440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        context.uiText('${ui('Đang tải model…')} $pct%'),
                        style: const TextStyle(fontSize: 12)),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.cancel, size: 16),
                    label: Text(ui('Huỷ')),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                    onPressed: facade.cancelImport,
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(
              value: facade.importProgress,
              minHeight: 4,
            ),
          ],
        ),
      );
    }

    // 3) Engine lỗi / bị OOM thu hồi / khởi động lại thất bại — đỏ + "Thử lại".
    // Đứng TRƯỚC nhánh "đang nạp" vì có file model nhưng engine không dùng
    // được thì "đang nạp" sẽ che mất lỗi thật. Trong lúc đang khởi động lại
    // thì KHÔNG hiện lỗi (đang nạp lại — xem nhánh 5).
    if (facade.engineError != null && !facade.isEngineRestarting) {
      return _banner(
        color: const Color(0xFF3A1A22),
        onTap: () => _retryEngine(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.error_outline,
                  size: 18, color: Color(0xFFFF8A9E)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.uiText('${ui('Lỗi')}: ${facade.engineError ?? ''}'),
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFFFFC2CE)),
                ),
              ),
              TextButton(
                onPressed: () => _retryEngine(context),
                child: Text(ui('Thử lại')),
              ),
            ],
          ),
        ),
      );
    }

    // 4) Native đang nạp model
    if (facade.importStage == AiImportStage.loading || facade.isModelLoading) {
      return _banner(
        color: const Color(0xFF1A2440),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ui(
                      'Đang nạp model vào bộ nhớ — có thể mất 1–2 phút cho file lớn'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 5) Lỗi import / tải model
    if (facade.importStage == AiImportStage.failed) {
      return _banner(
        color: const Color(0xFF3A1A22),
        onTap: () => _retryImport(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.error_outline,
                  size: 18, color: Color(0xFFFF8A9E)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.uiText('${ui('Lỗi')}: ${facade.importError ?? ''}'),
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFFFFC2CE)),
                ),
              ),
              TextButton(
                onPressed: () => _retryImport(context),
                child: Text(ui('Thử lại')),
              ),
            ],
          ),
        ),
      );
    }

    // 6) Model sẵn sàng
    if (facade.hasModel) {
      final name = facade.modelFileName ?? '';
      final sizeMb = facade.modelSizeBytes != null
          ? (facade.modelSizeBytes! / (1024 * 1024)).toStringAsFixed(0)
          : null;
      return _banner(
        color: const Color(0xFF10301F),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              const Icon(Icons.check_circle,
                  size: 18, color: Color(0xFF4ADE80)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ui('Model AI đã nạp') +
                      (name.isNotEmpty ? ' — $name' : '') +
                      (sizeMb != null ? ' ($sizeMb MB)' : ''),
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFFA7F3C4)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 7) Có file model nhưng engine chưa sẵn sàng (đang nạp lại / vừa bị thu
    // hồi nhưng chưa phát hiện lỗi). Tuyệt đối KHÔNG rơi xuống nhánh vàng
    // "Chưa nạp model AI" — model đã import rồi.
    if (facade.hasModelFile) {
      return _banner(
        color: const Color(0xFF1A2440),
        onTap: () => _retryEngine(context),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ui(
                      'Đang nạp model vào bộ nhớ — có thể mất 1–2 phút cho file lớn'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => _retryEngine(context),
                child: Text(ui('Thử lại')),
              ),
            ],
          ),
        ),
      );
    }

    // 8) Chưa có model — bấm để import
    return _banner(
      color: const Color(0xFF33270F),
      onTap: () => _retryImport(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.cloud_off,
                size: 18, color: Color(0xFFFFC971)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ui('Chưa nạp model AI — import file .gguf (Gemma ~1.5GB)'),
                style:
                    const TextStyle(fontSize: 12, color: Color(0xFFFFE7B3)),
              ),
            ),
            TextButton(
              onPressed: () => _retryImport(context),
              child: Text(ui('Import')),
            ),
          ],
        ),
      ),
    );
  }

  /// "Thử lại" cho lỗi ENGINE (AI process bị OOM thu hồi / native treo):
  /// khởi động lại engine với model đã có — KHÔNG mở file picker bắt người
  /// dùng chọn lại file 1.5GB (AI-CHAT-01 DoD: "báo lỗi retry được").
  Future<void> _retryEngine(BuildContext context) async {
    final facade = context.read<AiServiceFacade>();
    await facade.restartEngine(reason: facade.engineError);
  }

  /// "Thử lại" cho lỗi IMPORT/TẢI model — giữ nguyên luồng cũ (MODELS-002).
  Future<void> _retryImport(BuildContext context) async {
    await context.read<AiServiceFacade>().importModelFromUser();
  }

  Widget _banner({
    required Color color,
    required Widget child,
    VoidCallback? onTap,
  }) {
    final base = Container(
      width: double.infinity,
      color: color,
      child: child,
    );
    if (onTap == null) return base;
    return GestureDetector(onTap: onTap, child: base);
  }
}

/// Màn trống: icon + tiêu đề + 4 chip gợi ý (PLAN-049 P1-2).
///
/// Chip chỉ **điền chữ** vào ô nhập qua [onPick] — không gửi. Người dùng
/// sửa/xoá tuỳ ý trước khi bấm Gửi, cùng triết lý với [AiChatScreen.initialDraft].
class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.onPick});

  /// Nhận chuỗi gợi ý được chọn để nạp vào ô nhập.
  final ValueChanged<String> onPick;

  /// Gợi ý P1-2 — đã đăng ký i18n (legacy JSON + pack 8 locale).
  static const List<String> _suggestions = <String>[
    'Giải thích ngữ pháp cho mình',
    'Đặt 3 ví dụ với từ mới',
    'Tóm tắt giúp mình một đoạn văn',
    'Sửa lỗi câu tiếng Anh của mình',
  ];

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Tooltip(
                message: context.uiText('Đổi diện mạo linh vật'),
                child: GestureDetector(
                  onTap: () => showMascotSkinPickerSheet(context),
                  onLongPress: () => showSaraLiveStageSheet(context),
                  child: MascotAvatar(
                    size: 108,
                    circularClip: false,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ListenableBuilder(
                listenable: MascotSkinPreference.instance,
                builder: (context, _) {
                  final skin = MascotSkinPreference.instance.skin;
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => showMascotSkinPickerSheet(context),
                    backgroundColor: AppSurfaceTone.elevated,
                    side: BorderSide(
                      color: skin.idleBorderColor.withValues(alpha: 0.45),
                    ),
                    avatar: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: Color(0xFF53D6BD),
                    ),
                    label: Text(
                      context.uiText(skin.titleVi),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                context.uiText('Trợ lý học tập I4U'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Đặt câu hỏi về tiếng Anh hoặc nội dung bạn đang học.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final suggestion in _suggestions)
                    ActionChip(
                      onPressed: () => onPick(suggestion),
                      backgroundColor: AppSurfaceTone.elevated,
                      side: const BorderSide(color: AppColors.borderStrong),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.controlBorder,
                      ),
                      label: Text(
                        context.uiText(suggestion),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}

/// Banner ngữ cảnh tab Hiểu (AI Coach) — hiện NGAY trên đầu chat những gì
/// sẽ được gửi kèm câu hỏi: mode, dòng đang hỏi, câu văn bản. Chỉ text:
/// không audio, không ghi âm, không lịch sử học.
class _UnderstandCoachBanner extends StatelessWidget {
  final UnderstandAiContext aiContext;
  const _UnderstandCoachBanner({required this.aiContext});

  @override
  Widget build(BuildContext context) {
    final ui = context.uiText;
    final isShadowing =
        aiContext.learningMode == UnderstandLearningMode.shadowing;
    final parts = <String>[
      ui('Trợ lý hiểu bài'),
      isShadowing ? 'Shadowing' : ui('Đồng bộ'),
      if (aiContext.focusLineIndex != null)
        ui('Dòng ${aiContext.focusLineIndex! + 1}'),
    ];

    return Container(
      width: double.infinity,
      color: const Color(0xFF231A3D),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.psychology_outlined,
                size: 14,
                color: AppColors.jade,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  parts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD6C7FF),
                  ),
                ),
              ),
            ],
          ),
          if (aiContext.selectedText != null) ...[
            const SizedBox(height: 4),
            Text(
              aiContext.selectedText!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            ui('Chỉ gửi đoạn văn bản này — không gửi audio, không tự ghi âm.'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF9FDCB4)),
          ),
        ],
      ),
    );
  }
}

/// WP1 (API-002): nhãn định tuyến server AI — hiện NHẸ một dòng khi user đã
/// cấu hình provider (màn Server & API, WP0):
/// * remote đứng đầu route: "Đang dùng server AI · <label> · <model>".
/// * remote chỉ là dự phòng: "Server AI dự phòng (AI local được ưu tiên)".
/// * lượt gần nhất có usage: "⚡ N token vào · M token ra" (luật BYOK).
/// * lượt gần nhất lỗi API: dòng đỏ + mã lỗi cấu trúc (branch theo mã,
///   không match chuỗi).
class _RemoteRouteBanner extends StatelessWidget {
  final AiServiceFacade facade;
  const _RemoteRouteBanner({required this.facade});

  @override
  Widget build(BuildContext context) {
    if (!facade.isRemoteChatConfigured) return const SizedBox.shrink();

    final ui = context.uiText;
    final remotePreferred = facade.isRemoteChatPreferred;
    final apiError = facade.lastChatApiError;
    final usage = facade.lastChatUsage;

    return Container(
      width: double.infinity,
      color: remotePreferred ? const Color(0xFF10233A) : const Color(0xFF161C30),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                remotePreferred
                    ? Icons.satellite_alt_outlined
                    : Icons.satellite_alt,
                size: 14,
                color: remotePreferred
                    ? const Color(0xFF7DD3FC)
                    : const Color(0xFF64748B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  remotePreferred
                      ? '${ui('Đang dùng server AI')} · ${facade.chatRouteLabel}'
                      : ui('Server AI dự phòng (AI local được ưu tiên)'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: remotePreferred
                        ? const Color(0xFFBAE6FD)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ),
              if (usage != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    // Template '⚡ {value0} token vào · {value1} token ra' —
                    // chuỗi runtime khớp pattern và dịch theo locale.
                    ui('⚡ ${usage.promptTokens} token vào · ${usage.completionTokens} token ra') +
                        (facade.lastChatModelId != null
                            ? ' · ${facade.lastChatModelId}'
                            : ''),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF7DD3FC)),
                  ),
                ),
            ],
          ),
          if (apiError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 22),
              child: Text(
                context.uiText('${ui('Lỗi API')} (${apiError.code.name}): ${apiError.message}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Color(0xFFFFC2CE)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool busy;
  const _MessageBubble({
    required this.message,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final display = AppUITranslations.containsSource(message.text)
        ? context.uiText(message.text)
        : message.text;
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 620),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      decoration: BoxDecoration(
        color: isUser
            ? AppColors.accentPrimary
            : message.isError
                ? const Color(0xFF572B35)
                : AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(16),
        border: isUser
            ? null
            : Border.all(color: AppColors.borderSubtle),
      ),
      // PSRC-263: bubble của TRỢ LÝ được render qua markdown tối thiểu để
      // không lộ ký hiệu thô (`**`, `*`, backtick, `#`, `-`). Bubble của
      // NGƯỜI DÙNG giữ nguyên Text thường (họ gõ chữ, không phải markdown).
      //
      // PLAN-049 P1-1: bubble trợ lý có nút SAO CHÉP — RichText không chọn
      // được chữ bằng gesture nên copy là con đường duy nhất mang câu trả
      // lời ra ngoài. i18n sẵn có: 'Sao chép' (tooltip) + 'Đã sao chép'.
      child: isUser
          ? Text(display)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                _AssistantMarkdownBody(text: display),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!message.isError && display.trim().isNotEmpty) ...[
                      IconButton(
                        onPressed: () {
                          unawaited(TtsService().speak(display));
                        },
                        tooltip: context.uiText('Đọc'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        iconSize: 16,
                        icon: const Icon(
                          Icons.volume_up_rounded,
                          size: 16,
                          color: AppColors.jade,
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          showSaraLiveStageSheet(
                            context,
                            initialText: display,
                          );
                        },
                        tooltip: context.uiText('Khẩu hình'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        iconSize: 16,
                        icon: const Icon(
                          Icons.face_rounded,
                          size: 16,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                    IconButton(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: display));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text(context.uiText('Đã sao chép')),
                          ),
                        );
                      },
                      tooltip: context.uiText('Sao chép'),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      iconSize: 16,
                      icon: const Icon(Icons.copy_rounded,
                          size: 16, color: Colors.white54),
                    ),
                  ],
                ),
              ],
            ),
    );
    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(
          alignment: Alignment.centerRight,
          child: bubble,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: MascotAvatar(
              size: 30,
              busy: busy,
              speaking: false,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

/// Thân bubble trợ lý — dựng [TextSpan] từ markdown tối thiểu.
///
/// Dùng [RichText] (đã được shim export) nên KHÔNG đụng tới class `Text` shim;
/// `DefaultTextStyle` của bubble vẫn chảy xuống làm style cơ sở cho các span.
class _AssistantMarkdownBody extends StatelessWidget {
  const _AssistantMarkdownBody({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final styles = ChatMarkdownStyles.from(base);
    final mdSpans = ChatMarkdown.parse(text, styles);
    if (mdSpans.isEmpty) {
      return const SizedBox.shrink();
    }
    return RichText(
      text: TextSpan(
        style: base,
        children: [
          for (final s in mdSpans) TextSpan(text: s.text, style: s.style),
        ],
      ),
    );
  }
}
