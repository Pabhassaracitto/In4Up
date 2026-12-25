import '../mascot_dharma_guard.dart';
import '../../tipitaka/widgets/tipitaka_source_link.dart';
// lib/features/mascot/widgets/mascot_chat_sheet.dart
//
// MASCOT-004 — Sheet hội thoại của linh vật Sara (PLAN-053 §8).
//
// Lối vào NHANH của cùng bộ não `AiServiceFacade` — hội thoại thấy được ở đây
// và màn AI Chat đầy đủ (nút "Mở AI Chat" đẩy AiChatScreen cũ, KHÔNG thay thế).
// P1: chat chữ + hành động tự thực thi. P2 (MASCOT-005): hội thoại giọng nói —
// nút mic + banner trạng thái, vòng FSM ở `mascot_voice_loop.dart`, nối IO ở
// `mascot_voice_wiring.dart` (STT/TTS/duck playback — sống theo sheet).
//
// File UI: chỉ import `localized_material.dart` (shim Text — rule #5 AGENTS.md).
// 13 chuỗi chrome mới đã đăng ký đủ en/hi/zh/zh_TW/si trong cùng đợt
// (priority_ui_overrides + generated_legacy_ui_fallbacks + legacy json).

// File UI: chỉ import `localized_material.dart` (re-export material hide Text
// + shim dịch chrome — rule #5 AGENTS.md; import thêm material.dart ⇒ Text
// ambiguous, lỗi compile đã gặp ở P0).

import 'dart:async';

import 'package:in4up_ai/in4up_ai.dart';
import 'package:provider/provider.dart';

import '../../../providers/player_provider.dart';
import '../../../providers/vocabulary_provider.dart';

import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/surface_tone.dart';
import '../../../core/theme/app_glass.dart';
import '../../../core/theme/tab_accent.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../services/storage_service.dart';
import '../../tts/tts_service.dart';
import '../lipsync/domain/viseme_event.dart';
import '../lipsync/services/mascot_lip_sync_settings.dart';
import '../lipsync/services/tts_lip_sync_coordinator.dart';
import '../lipsync/widgets/sara_lip_sync_stage.dart';
import '../lipsync/widgets/sara_mic_vad_cue.dart';
import '../mascot_help_index.dart';
import '../mascot_intent_registry.dart';
import '../mascot_controller.dart';
import '../mascot_conversation_view.dart';
import '../mascot_reply_parser.dart';
import '../mascot_stage_preference.dart';
import '../mascot_skin_preference.dart';
import '../mascot_tour_registry.dart';
import '../mascot_tutor.dart';
import '../mascot_voice_loop.dart';
import '../mascot_voice_wiring.dart';
import '../shell_action_hub.dart';
import 'mascot_avatar.dart';
import 'mascot_conversation_view_controls.dart';
import 'mascot_face_to_face_layout.dart';
import 'mascot_source_citation.dart';
import 'mascot_study_sheet.dart';
import 'sara_live_stage_sheet.dart';

// GLASS-SYNC-001 (owner 2026-11-24): bảng màu của khung chat Sara nay là
// NGUỒN CHUẨN cho toàn bộ hiệu ứng gương — các hằng ở đây là alias của
// `AppColors` để Sara và phần còn lại của app không bao giờ lệch màu.
const Color _kSheetBg = AppColors.glassSheet; // 0xFF0B1B2B
const Color _kCardBg = AppColors.glassCard; // 0xFF12283C
const Color _kIvory = AppColors.ivory; // 0xFFF8F4EA
const Color _kJade = AppColors.jade; // 0xFF53D6BD
const Color _kGold = AppColors.gold; // 0xFFF4C95D

/// Mở sheet hội thoại Sara. Callbacks do main_shell cung cấp (mở palette,
/// đẩy màn AI Chat đầy đủ, ẩn bong bóng, chạy tour).
///
/// MASCOT-007: [initialTutorBlock] + [initialQuestion] — lượt gia sư «giải
/// thích từ đang mở» (nối từ WordActionsSheet): khối trích nguồn đính kèm
/// lượt gửi đầu tiên. MASCOT-008: [onStartTour] — card FAQ mở tour liên quan.
Future<void> showMascotChatSheet(
  BuildContext context, {
  required VoidCallback onOpenPalette,
  required VoidCallback onOpenFullChat,
  required VoidCallback onHideBubble,
  void Function(String tourId)? onStartTour,
  String? initialQuestion,
  String? initialTutorBlock,
  MascotDharmaSource? initialDharmaSource,
  bool enableFaceToFaceBeta = kMascotFaceToFaceBeta,
}) {
  return showAppGlassModalSheet<void>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      // TAB-ACCENT-001: đây là bề mặt CỦA SARA. Cắt accent của tab đang mở
      // (`null`) để jade giữ độc quyền — nếu để lọt accent tab vào thì mở Sara
      // từ tab Đọc sẽ ra khung viền xanh dương, và "màu của Sara" mất nghĩa.
      return TabAccentScope(
        accent: null,
        child: SafeArea(
        top: false,
        child: _MascotChatSheet(
          language: Localizations.localeOf(context).toLanguageTag(),
          onOpenPalette: onOpenPalette,
          onOpenFullChat: onOpenFullChat,
          onHideBubble: onHideBubble,
          onStartTour: onStartTour,
          initialQuestion: initialQuestion,
          initialTutorBlock: initialTutorBlock,
          initialDharmaSource: initialDharmaSource,
          enableFaceToFaceBeta: enableFaceToFaceBeta,
        ),
      ),
      );
    });
}

class _MascotChatSheet extends StatefulWidget {
  final String language;
  final VoidCallback onOpenPalette;
  final VoidCallback onOpenFullChat;
  final VoidCallback onHideBubble;
  final void Function(String tourId)? onStartTour;
  final String? initialQuestion;
  final String? initialTutorBlock;
  final MascotDharmaSource? initialDharmaSource;
  final bool enableFaceToFaceBeta;

  const _MascotChatSheet({
    required this.language,
    required this.onOpenPalette,
    required this.onOpenFullChat,
    required this.onHideBubble,
    this.onStartTour,
    this.initialQuestion,
    this.initialTutorBlock,
    this.initialDharmaSource,
    required this.enableFaceToFaceBeta,
  });

  @override
  State<_MascotChatSheet> createState() => _MascotChatSheetState();
}

class _MascotChatSheetState extends State<_MascotChatSheet> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _listScroll = ScrollController();

  /// MASCOT-005: vòng hội thoại âm thanh — sống theo sheet (tạo lúc mở,
  /// dọn sạch khi đóng; TtsService/PlayerProvider là singleton/provider ở
  /// root nên context.read trong initState an toàn).
  MascotVoiceWiring? _voiceWiring;

  /// MASCOT-007: quiz từ đến hạn đang mở trong sheet.
  bool _quizOpen = false;
  List<MascotTutorWord> _quizWords = const [];

  /// PLAN-065: Khung Sân khấu Streamer cỡ lớn ngay đầu sheet hội thoại Sara.
  bool _heroStageExpanded = false;

  // Presentation only: reuse the existing controller, input and voice loop.
  final _viewStore = const MascotConversationViewStore();
  Future<void> _viewWrite = Future<void>.value();
  MascotConversationView _view = MascotConversationView.chat;
  bool get _faceToFace => _view != MascotConversationView.chat;
  bool get _faceChatVisible => _view == MascotConversationView.split;

  void _setConversationView(MascotConversationView value) {
    if (_view == value) return;
    if (value == MascotConversationView.character) {
      FocusScope.of(context).unfocus();
    }
    setState(() => _view = value);
    // Serialize rapid taps so an older write cannot win after a newer one.
    _viewWrite = _viewWrite.then((_) => _viewStore.save(value));
  }
  bool _didInitDesktopHeroStage = false;

  /// ADR-0100 D5: giữ nhãn từ/viseme 220 ms đồng bộ pha khép miệng cuối câu
  /// (không lật vội khi `speaking` tắt sớm hoặc khi qua khe `sil` giữa mệnh đề).
  String _lastHeroLiveLabel = '';
  Timer? _heroReleaseTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitDesktopHeroStage) {
      _didInitDesktopHeroStage = true;
      final size = MediaQuery.sizeOf(context);
      // Màn hình rộng Windows/Desktop (ví dụ 1280×720+) hoặc người dùng đang bật
      // chế độ Streamer trên màn cao >= 680pt → tự mở sẵn sân khấu Sara lớn!
      // (Giữ tắt mặc định trên màn test 800×600 để không đẩy tin nhắn xuống dưới).
      if (size.height >= 680 &&
          (size.width >= 960 ||
              MascotStagePreference.instance.isStreamerExpanded)) {
        _heroStageExpanded = true;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.enableFaceToFaceBeta) _view = _viewStore.load();
    _voiceWiring = MascotVoiceWiring(
      language: widget.language,
      controller: context.read<MascotController>(),
      player: context.read<PlayerProvider>(),
    );
    _voiceWiring!.controller.attachVoiceLoop(_voiceWiring!.loop);
    // MASCOT-007: lượt gia sư gửi sẵn khi mở sheet (khối trích nguồn đã được
    // main_shell/word sheet xếp hàng trước khi mở).
    if (widget.initialTutorBlock != null) {
      _voiceWiring!.controller.queueTutorBlock(widget.initialTutorBlock!);
    }
    if (widget.initialDharmaSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _voiceWiring!.controller.consultDharma(widget.initialDharmaSource!);
        }
      });
    }
    if (widget.initialQuestion != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
            _voiceWiring!.controller.send(widget.initialQuestion!.trim()));
      });
    }
  }

  @override
  void dispose() {
    _voiceWiring?.controller.cancelActions();
    _voiceWiring?.controller.endDharmaConsultation(notify: false);
    unawaited(_voiceWiring?.dispose());
    _voiceWiring = null;
    _heroReleaseTimer?.cancel();
    _heroReleaseTimer = null;
    _input.dispose();
    _listScroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    context.read<MascotController>().send(text).then((_) {
      if (!mounted) return;
      _scrollToBottom();
      _maybeAnnounceAction();
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listScroll.hasClients) return;
      _listScroll.animateTo(
        _listScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  /// Chip "Đã mở" khi Sara vừa tự thực thi một hành động.
  void _maybeAnnounceAction() {
    final controller = context.read<MascotController>();
    final feedback = controller.actionFeedbackSource;
    if (feedback != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.uiText(feedback)),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: AppleGlassSurface(
        solidColor: _kSheetBg,
        accentTint: _kJade,
        sigma: 24,
        glassAlpha: 0.46,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: const Border(top: BorderSide(color: Color(0x4053D6BD))),
        child: LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            height: (MediaQuery.of(context).size.height *
                    (_faceToFace ? 0.95 : 0.82))
                .clamp(0.0, constraints.maxHeight)
                .toDouble(),
            child: Column(
              children: [
                if (_faceToFace) _buildFaceHeader() else _buildHeader(),
                if (_heroStageExpanded && !_faceToFace) _buildHeroStageBanner(),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
                if (_view != MascotConversationView.character)
                  _buildQuickChips(),
                Expanded(
                  child: _faceToFace
                      ? MascotFaceToFaceLayout(
                          showConversation: _faceChatVisible,
                          portrait: _buildFacePortrait(),
                          conversation: _buildMessages(),
                        )
                      : _buildMessages(),
                ),
                _buildVoiceBanner(),
                if (_view == MascotConversationView.character)
                  _buildCharacterOnlyActions()
                else
                  _buildInput(),
                if (widget.enableFaceToFaceBeta)
                  MascotConversationViewControls(
                    value: _view,
                    onChanged: _setConversationView,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFaceHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: MascotSkinPreference.instance,
              builder: (context, _) => Text(
                context.uiText(MascotSkinPreference.instance.skin.titleVi),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _kIvory,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          TextButton(
            key: const Key('mascot-face-skin-button'),
            onPressed: () => showMascotSkinPickerSheet(context),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.all(AppSpacing.xs),
              foregroundColor: _kJade,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.manage_accounts_outlined, size: 20),
                Text(context.uiText('Đổi nhân vật'),
                    style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
          IconButton(
            tooltip: context.uiText('Đóng'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterOnlyActions() {
    return Consumer2<MascotController, AiServiceFacade>(
      builder: (context, mascot, facade, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildMicButton(),
          if (facade.isChatLoading)
            IconButton(
              tooltip: context.uiText('Dừng'),
              onPressed: mascot.stop,
              icon: const Icon(Icons.stop_circle_outlined),
            ),
          if (mascot.pendingAction != null)
            TextButton(
              onPressed: () => _setConversationView(MascotConversationView.split),
              child: Text(context.uiText('Xem yêu cầu xác nhận')),
            ),
        ],
      ),
    );
  }

  Widget _buildFacePortrait() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final shortest = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        final size = shortest.clamp(0.0, 340.0).toDouble();
        return SaraLipSyncStage(
          key: const Key('mascot-face-portrait'),
          surface: MascotLipSyncSurface.chat,
          size: size,
          circularClip: false,
          showCompanionGestures: false,
          onLongPress: () => showMascotSkinPickerSheet(context),
          fallbackWhenHidden: MascotAvatar(size: size, circularClip: false),
        );
      },
    );
  }

  Widget _buildHeader() {
    final surface = context
        .read<MascotController>()
        .sessionContext
        ?.surface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      child: Row(
        children: [
          SaraLipSyncStage(
            surface: MascotLipSyncSurface.chat,
            size: 42,
            allowModeToggle: true,
            onLongPress: () => showMascotSkinPickerSheet(context),
            fallbackWhenHidden: const MascotAvatar(size: 42),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Sara',
                      style: const TextStyle(
                        color: _kIvory,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (surface != null && surface.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          surface,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  context.uiText('Quản gia · Gia sư · Hướng dẫn'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('mascot-sheet-stage-button'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            tooltip: context.uiText('Khung cận cảnh khẩu hình Sara'),
            onPressed: () {
              setState(() => _heroStageExpanded = !_heroStageExpanded);
            },
            icon: Icon(
              _heroStageExpanded
                  ? Icons.close_fullscreen_rounded
                  : Icons.open_in_full_rounded,
              color: _heroStageExpanded
                  ? _kJade
                  : Colors.white.withValues(alpha: 0.78),
              size: 19,
            ),
          ),
          IconButton(
            key: const Key('mascot-sheet-skin-button'),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            tooltip: context.uiText('Đổi diện mạo linh vật'),
            onPressed: () => showMascotSkinPickerSheet(context),
            icon: Icon(
              Icons.auto_awesome_rounded,
              color: _kJade.withValues(alpha: 0.9),
              size: 20,
            ),
          ),
          IconButton(
            tooltip: context.uiText('Mở nhanh'),
            onPressed: () {
              Navigator.of(context).pop();
              // MASCOT-002/005 nâng cấp 1.31: mở palette qua HUB — đường
              // chắc chắn hoạt động từ MỌI lối vào sheet (trước đây lối vào
              // từ WordActionsSheet truyền callback rỗng ⇒ nút tìm kiếm
              // «chết» — không mở được gì).
              final def = MascotIntentRegistry.byId('mascot_palette');
              if (def != null && ShellActionHub.instance.isAttached) {
                ShellActionHub.instance.execute(def).then((result) {
                  if (result.executed) StorageService().recordQuickActionUsage(def.id);
                });
              } else {
                widget.onOpenPalette();
              }
            },
            icon: Icon(Icons.manage_search_rounded,
                color: Colors.white.withValues(alpha: 0.7)),
          ),
          Consumer<AiServiceFacade>(
            builder: (context, facade, _) {
              if (facade.chatMessages.isEmpty) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: context.uiText('Xoá hội thoại'),
                onPressed: () async {
                  await context.read<MascotController>().clear();
                },
                icon: Icon(Icons.delete_outline_rounded,
                    color: Colors.white.withValues(alpha: 0.7)),
              );
            },
          ),
          ListenableBuilder(
            listenable: MascotLipSyncSettings.instance,
            builder: (context, _) {
              final enabled = MascotLipSyncSettings.instance.chatEnabled;
              return IconButton(
                tooltip: context.uiText(
                  enabled ? 'Tắt khẩu hình Sara' : 'Bật khẩu hình Sara',
                ),
                onPressed: () {
                  MascotLipSyncSettings.instance.setChatEnabled(!enabled);
                },
                icon: Icon(
                  enabled ? Icons.face_rounded : Icons.face_retouching_off,
                  color: enabled
                      ? _kJade
                      : Colors.white.withValues(alpha: 0.55),
                ),
              );
            },
          ),
          IconButton(
            tooltip: context.uiText('Ẩn linh vật'),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onHideBubble();
            },
            icon: Icon(Icons.visibility_off_outlined,
                color: Colors.white.withValues(alpha: 0.7)),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStageBanner() {
    return ListenableBuilder(
      listenable: TtsLipSyncCoordinator.instance,
      builder: (context, _) {
        final coord = TtsLipSyncCoordinator.instance;
        final speaking = coord.isActive && !coord.isPaused;
        final word = coord.currentWord.trim();
        final ev = coord.currentEvent;
        final viseme = ev.viseme.jsonValue.toUpperCase();
        if (coord.isActive) {
          _heroReleaseTimer?.cancel();
          _heroReleaseTimer = null;
          if (ev.viseme != VisemeId.sil) {
            _lastHeroLiveLabel =
                word.isNotEmpty ? '$word · [$viseme]' : '[$viseme]';
          }
        } else if (_lastHeroLiveLabel.isNotEmpty && _heroReleaseTimer == null) {
          _heroReleaseTimer = Timer(const Duration(milliseconds: 220), () {
            _heroReleaseTimer = null;
            if (!mounted) return;
            setState(() => _lastHeroLiveLabel = '');
          });
        }
        final showLive = _lastHeroLiveLabel.isNotEmpty;
        return Container(
          key: const Key('mascot-sheet-hero-stage'),
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _kCardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: speaking
                  ? _kJade.withValues(alpha: 0.85)
                  : _kJade.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              SaraLipSyncStage(
                surface: MascotLipSyncSurface.chat,
                size: 122,
                allowModeToggle: true,
                circularClip: false,
                borderRadius: BorderRadius.circular(16),
                onLongPress: () => showSaraLiveStageSheet(context),
                fallbackWhenHidden: MascotAvatar(
                  size: 122,
                  circularClip: false,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showLive
                          ? _lastHeroLiveLabel
                          : context.uiText('Khung Streamer & Khẩu hình 3D'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: showLive ? _kJade : _kIvory,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.uiText(
                        'Chạm hình Sara để đổi Trực diện ↔ Mặt cắt lưỡi. Bấm loa ở tin nhắn bất kỳ để quan sát khẩu hình thật.',
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 11.5,
                        height: 1.32,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _kJade,
                            side: BorderSide(
                              color: _kJade.withValues(alpha: 0.45),
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          onPressed: () {
                            final msgs = AiServiceFacade().chatMessages;
                            String? lastSay;
                            for (var i = msgs.length - 1; i >= 0; i--) {
                              if (msgs[i].role != ChatRole.user &&
                                  !msgs[i].isError) {
                                lastSay =
                                    parseMascotReply(msgs[i].text).say;
                                break;
                              }
                            }
                            showSaraLiveStageSheet(
                              context,
                              initialText: lastSay,
                            );
                          },
                          icon: const Icon(Icons.slow_motion_video_rounded,
                              size: 15),
                          label: Text(
                            context.uiText('Luyện chậm 0.65×'),
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuickChips() {
    final document = context.watch<MascotController>().liveDocument;
    if (document != null) {
      final selection = document.selection;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(children: [
          Expanded(child: FilledButton.icon(
            icon: const Icon(Icons.psychology_outlined),
            label: Text(context.uiText('Học đoạn này')),
            onPressed: !document.hasStudySelection || selection == null ? null : () {
              final controller = context.read<MascotController>();
              showMascotStudySheet(context, title: document.title, selection: selection,
                onSave: (word, current) => controller.saveStudyWord(document, word, current));
            })),
          PopupMenuButton<String>(
            tooltip: context.uiText('Thêm'),
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => [
              if (selection != null) ...[
                PopupMenuItem(value: 'explain', child: Text(context.uiText('Giải thích theo ngữ cảnh'))),
                PopupMenuItem(value: 'translate', child: Text(context.uiText('Dịch đoạn đang chọn'))),
                PopupMenuItem(value: 'save', child: Text(context.uiText('Lưu từ'))),
              ],
              if (document.canOcr?.call() ?? false)
                PopupMenuItem(value: 'ocr', child: Text(context.uiText('Quét OCR'))),
              PopupMenuItem(value: 'chat', child: Text(context.uiText('Mở AI Chat'))),
            ],
            onSelected: (value) {
              final controller = context.read<MascotController>();
              switch (value) {
                case 'explain': controller.explainDocumentSelection(); break;
                case 'translate': controller.send('translate selection'); break;
                case 'save': controller.send('save selection to vocabulary'); break;
                case 'ocr': controller.send('ocr current page'); break;
                case 'chat': Navigator.of(context).pop(); widget.onOpenFullChat(); break;
              }
            },
          ),
        ]),
      );
    }
    // MASCOT-007: chip Quiz chỉ khi có từ đến hạn (dữ liệu thật).
    final dueCount = context.watch<VocabularyProvider>().dueCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip(
              icon: Icons.auto_stories_rounded,
              label: context.uiText('Ôn từ đến hạn'),
              onTap: () {
                Navigator.of(context).pop();
                final def = MascotIntentRegistry.byId('review');
                if (def != null) {
                  ShellActionHub.instance.execute(def).then((result) {
                    if (result.executed) StorageService().recordQuickActionUsage(def.id);
                  });
                }
              },
            ),
            const SizedBox(width: 8),
            if (dueCount > 0)
              _chip(
                icon: Icons.quiz_outlined,
                label: context.uiText('Quiz từ đến hạn'),
                onTap: () => setState(() {
                  _quizOpen = !_quizOpen;
                  _quizWords = _quizOpen ? List.unmodifiable(_pickQuizWords()) : const [];
                }),
              ),
            if (dueCount > 0) const SizedBox(width: 8),
            _chip(
              icon: Icons.route_outlined,
              label: context.uiText('Hướng dẫn dùng app'),
              onTap: () => _openTourPicker(),
            ),
            const SizedBox(width: 8),
            _chip(
              icon: Icons.chat_bubble_outline_rounded,
              label: context.uiText('Mở AI Chat'),
              onTap: () {
                Navigator.of(context).pop();
                widget.onOpenFullChat();
              },
            ),
          ],
        ),
      ),
    );
  }

  /// MASCOT-008: chọn lộ trình tour — ≥3 lộ trình + onboarding (chạy lại được).
  Future<void> _openTourPicker() async {
    final tours = kMascotTours;
    final picked = await showAppGlassModalSheet<String>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    sheetContext.uiText('Hướng dẫn dùng app'),
                    style: const TextStyle(
                      color: _kGold,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              ...tours.map(
                (tour) => ListTile(
                  leading: const Icon(Icons.map_outlined,
                      color: _kJade, size: 20),
                  title: Text(
                    sheetContext.uiText(tour.title),
                    style: const TextStyle(
                        color: _kIvory, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    sheetContext
                        .uiText('{n} bước — bỏ qua được')
                        .replaceAll('{n}', '${tour.steps.length}'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11.5,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(tour.id),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      });
    if (picked == null || !mounted) return;
    if (widget.onStartTour != null) {
      // Đóng sheet chat trước khi chạy overlay (overlay là root overlay —
      // nhưng giữ thứ tự gọn: sheet lên trước).
      Navigator.of(context).pop();
      widget.onStartTour!(picked);
    }
  }

  Widget _chip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: _kJade),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: _kIvory.withValues(alpha: 0.9),
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages() {
    return Consumer2<MascotController, AiServiceFacade>(
      builder: (context, mascot, facade, _) {
        final help = mascot.lastHelpAnswer;
        final quizWords = _quizOpen ? _quizWords : const <MascotTutorWord>[];
        return Column(
          children: [
            if (mascot.dharmaReceipt case final receipt?)
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('sara-dharma-receipt'),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.uiText(receipt.messageSource)),
                      if (receipt.source case final source?) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(source.citationLabel,
                            style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.sm),
                        // Literal source data: never Markdown/action protocol.
                        SelectableText(source.anchor.selectedText,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(height: 1.5)),
                        TipitakaSourceLink(anchor: source.anchor),
                        Text(context.uiText(receipt.reflectionSource)),
                      ],
                      TextButton(
                        onPressed: () => mascot.endDharmaConsultation(),
                        child: Text(context.uiText('Kết thúc cùng tra')),
                      ),
                    ],
                  ),
                ),
              ),
            if (mascot.actionFeedbackSource != null && _faceToFace)
              Flexible(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      key: const ValueKey('sara-action-receipt'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.uiText(mascot.actionFeedbackSource!)),
                        if (mascot.pendingAction != null) ...[
                          Text(context.uiText(mascot.pendingAction!.label)),
                          TextButton(
                            key: const ValueKey('sara-confirm-action'),
                            onPressed: () => mascot.confirmAction(),
                            child: Text(context.uiText('Xác nhận')),
                          ),
                        ] else if (mascot.actionBusy)
                          TextButton(
                            onPressed: mascot.stop,
                            child: Text(context.uiText('Hủy')),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (mascot.actionFeedbackSource != null && !_faceToFace)
              ListTile(
                key: const ValueKey('sara-action-receipt'),
                title: Text(context.uiText(mascot.actionFeedbackSource!)),
                subtitle: mascot.pendingAction == null ? null :
                    Text(context.uiText(mascot.pendingAction!.label)),
                trailing: mascot.pendingAction != null
                    ? TextButton(
                        key: const ValueKey('sara-confirm-action'),
                        onPressed: () => mascot.confirmAction(),
                        child: Text(context.uiText('Xác nhận')))
                    : mascot.actionBusy ? TextButton(
                        onPressed: mascot.stop,
                        child: Text(context.uiText('Hủy'))) : null,
              ),
            if (mascot.documentResult?.text != null)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RichText(text: TextSpan(
                      text: '${mascot.liveDocument?.title ?? ''} · ${(mascot.documentResult!.pageIndex ?? 0) + 1}',
                      style: Theme.of(context).textTheme.bodySmall)),
                    if (mascot.documentResult!.isDraft)
                      Text(context.uiText('Bản nháp OCR — kiểm tra với trang gốc.')),
                    SelectableText(mascot.documentResult!.text!),
                  ]),
                ),
              ),
            // MASCOT-008 — card FAQ offline: trả lời «cách làm X» KHÔNG qua
            // LLM; có tour liên quan thì mở thẳng.
            if (help != null)
              _MascotHelpCard(
                answer: help,
                onDismiss: () => mascot.dismissHelpAnswer(),
                onStartTour: widget.onStartTour,
              ),
            // MASCOT-007 — quiz từ đến hạn: chấm SM-2 quality qua
            // VocabularyProvider.reviewWord đúng một lần/từ.
            if (quizWords.isNotEmpty)
              MascotQuizCard(
                words: quizWords,
                onGraded: (word, grade) {
                  context
                      .read<VocabularyProvider>()
                      .reviewWord(word.id, grade.quality);
                },
                onClose: () => setState(() => _quizOpen = false),
              ),
            Expanded(child: _buildChatList(facade)),
          ],
        );
      },
    );
  }

  /// Bốc từ đến hạn thật cho quiz (mỗi lần mở quiz một bộ cố định).
  List<MascotTutorWord> _pickQuizWords() {
    final due = context.read<VocabularyProvider>().dueWords;
    final words = due
        .where((w) => w.word.trim().isNotEmpty && w.meaning.trim().isNotEmpty)
        .map((w) => MascotTutorWord(id: w.id, word: w.word, meaning: w.meaning))
        .toList(growable: false);
    return pickMascotQuizWords(words, 5);
  }

  Widget _buildChatList(AiServiceFacade facade) {
    final messages = facade.chatMessages;
    if (messages.isEmpty) {
      if (_faceToFace) {
        return Center(child: Text(context.uiText('Hỏi Sara'),
            textAlign: TextAlign.center));
      }
      return _buildEmpty();
    }
    return ListView.builder(
      controller: _listScroll,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final controller = context.read<MascotController>();
        final citation = controller.citationFor(message.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MessageBubble(
              message: message,
              onSpeakText: (text) {
                setState(() => _heroStageExpanded = true);
                unawaited(TtsService().speak(text, language: widget.language));
              },
              onInspectMouth: (text) {
                showSaraLiveStageSheet(context, initialText: text);
              },
            ),
            if (citation != null)
              MascotSourceCitationView(
                citation: citation,
                onReveal: !controller.canRevealReplySource(message.id)
                    ? null
                    : () async {
                        final revealed =
                            await controller.revealReplySource(message.id);
                        if (revealed && context.mounted) {
                          Navigator.of(context).pop();
                        }
                        return revealed;
                      },
              ),
          ],
        );
      },
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF163148), Color(0xFF06121E)],
                ),
                border: Border.all(color: _kGold.withValues(alpha: 0.75)),
              ),
              child: const Icon(Icons.eco_outlined, color: _kGold, size: 32),
            ),
            const SizedBox(height: 14),
            Text(
              context.uiText('Hỏi Sara'),
              style: const TextStyle(
                color: _kIvory,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.uiText(
                  'Sara dùng chung bộ não AI Chat — hội thoại dài nên mở màn AI Chat.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// MASCOT-005: banner trạng thái hội thoại âm thanh — chỉ hiện khi phiên
  /// đang chạy (listening/thinking/speaking) hoặc unavailable có lý do.
  Widget _buildVoiceBanner() {
    final wiring = _voiceWiring;
    if (wiring == null) return const SizedBox.shrink();
    return _VoiceBanner(loop: wiring.loop);
  }

  Future<void> _toggleVoiceSession() async {
    final wiring = _voiceWiring;
    if (wiring == null) return;
    final loop = wiring.loop;
    switch (loop.phase) {
      case MascotVoicePhase.speaking:
        // Nói đè: dừng TTS ngay + mở lại mic (MASCOT-005 barge-in).
        await loop.interrupt();
        break;
      case MascotVoicePhase.thinking:
        // AI suy nghĩ lâu — bấm mic = HUỶ LỢT + mở lại mic để hỏi lại
        // (không tắt phiên: người dùng chỉ muốn đổi câu hỏi).
        await loop.cancelTurn();
        break;
      case MascotVoicePhase.listening:
      case MascotVoicePhase.unavailable:
        await loop.stopSession();
        break;
      case MascotVoicePhase.idle:
        await loop.startSession();
        break;
    }
    if (mounted && loop.phase == MascotVoicePhase.listening) {
      FocusScope.of(context).unfocus();
    }
  }

  Widget _buildMicButton() {
    final loop = _voiceWiring?.loop;
    return AnimatedBuilder(
      animation: loop!,
      builder: (context, _) {
        final phase = loop.phase;
        final accent = switch (phase) {
          MascotVoicePhase.thinking => AppColors.warning,
          MascotVoicePhase.speaking => const Color(0xFF64B5F6),
          MascotVoicePhase.unavailable => AppColors.danger,
          _ => Colors.white.withValues(alpha: 0.7),
        };
        final tooltip = switch (phase) {
          MascotVoicePhase.speaking =>
            context.uiText('Sara đang nói — nhấn mic để nói đè'),
          MascotVoicePhase.thinking =>
            // AI suy nghĩ lâu — mic = huỷ lượt (không tắt phiên).
            context.uiText('Chạm mic để huỷ lượt này'),
          MascotVoicePhase.listening =>
            context.uiText('Dừng hội thoại giọng nói'),
          _ => context.uiText('Nói chuyện với Sara'),
        };
        return IconButton(
          tooltip: tooltip,
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          onPressed: _toggleVoiceSession,
          icon: phase == MascotVoicePhase.listening
              ? _PulsingDot(color: _kJade, size: 24)
              : Icon(
                  switch (phase) {
                    MascotVoicePhase.thinking =>
                      Icons.hourglass_top_rounded,
                    MascotVoicePhase.unavailable => Icons.mic_off_rounded,
                    _ => Icons.mic_rounded,
                  },
                  color: accent,
                  size: 24,
                ),
        );
      },
    );
  }

  Widget _buildInput() {
    return Consumer<AiServiceFacade>(
      builder: (context, facade, _) {
        final busy = facade.isChatLoading;
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: _kCardBg.withValues(alpha: 0.6),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  maxLines: 1,
                  style: const TextStyle(color: _kIvory, fontSize: 15),
                  cursorColor: _kJade,
                  decoration: InputDecoration(
                    hintText: busy
                        ? context.uiText('Đang trả lời…')
                        : context.uiText('Nhập câu hỏi…'),
                    hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.35)),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _buildMicButton(),
              if (busy)
                IconButton(
                  tooltip: context.uiText('Dừng'),
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  onPressed: () => context.read<MascotController>().stop(),
                  icon: Icon(Icons.stop_circle_outlined,
                      color: AppColors.danger, size: 26),
                )
              else
                IconButton(
                  tooltip: context.uiText('Gửi'),
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  onPressed: _send,
                  icon: const Icon(Icons.arrow_upward_rounded,
                      color: _kJade, size: 26),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final ValueChanged<String>? onSpeakText;
  final ValueChanged<String>? onInspectMouth;

  const _MessageBubble({
    required this.message,
    this.onSpeakText,
    this.onInspectMouth,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final parsed = isUser ? null : parseMascotReply(message.text);
    // A model's tool proposal is not evidence of execution. Keep the raw
    // shared history intact, but never render its claimed success as a receipt.
    final displayText = parsed?.actionId != null
        ? context.uiText('Xác nhận thao tác trước khi Sara thực hiện.')
        : parsed?.say ?? message.text;
    final canSpeak =
        !isUser && !message.isError && displayText.trim().isNotEmpty;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: message.isError
              ? const Color(0xFF3A1A1A)
              : isUser
                  ? const Color(0xFF1B3A54)
                  : _kCardBg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isUser ? 14 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 14),
          ),
          border: isUser
              ? null
              : Border.all(color: _kJade.withValues(alpha: 0.18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayText,
              style: TextStyle(
                color: message.isError
                    ? const Color(0xFFEF9A9A)
                    : _kIvory.withValues(alpha: 0.95),
                fontSize: 14,
                height: 1.35,
              ),
            ),
            if (canSpeak &&
                (onSpeakText != null || onInspectMouth != null)) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  if (onSpeakText != null)
                    InkWell(
                      onTap: () => onSpeakText!(displayText),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.volume_up_rounded,
                              size: 13.5,
                              color: _kJade,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.uiText('Đọc'),
                              style: const TextStyle(
                                color: _kJade,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (onInspectMouth != null) ...[
                    InkWell(
                      onTap: () => onInspectMouth!(displayText),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.face_rounded,
                              size: 13.5,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.uiText('Khẩu hình'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.68),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// MASCOT-005: chấm nhấp nháy — dùng cho trạng thái đang nghe (banner + nút
/// mic). Animation tự lặp, không tốn tài nguyên khi pha khác.
class _PulsingDot extends StatefulWidget {
  final Color color;
  final double size;

  const _PulsingDot({required this.color, this.size = 12});

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_controller),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.4),
              blurRadius: 6,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// MASCOT-008 — Card FAQ «cách làm X» khớp offline: hiển thị câu trả lời từ
/// index nội bộ + nút mở tour liên quan (nếu có). KHÔNG nằm trong lịch sử
/// facade — gạt đi là quay về hội thoại LLM bình thường.
class _MascotHelpCard extends StatelessWidget {
  final MascotHelpAnswer answer;
  final VoidCallback onDismiss;
  final void Function(String tourId)? onStartTour;

  const _MascotHelpCard({
    required this.answer,
    required this.onDismiss,
    this.onStartTour,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mascot-help-card'),
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF53D6BD).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF53D6BD).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tips_and_updates_outlined,
                  size: 15, color: _kGold),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(answer.question),
                  style: const TextStyle(
                    color: _kGold,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onDismiss,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded,
                      size: 14, color: Colors.white.withValues(alpha: 0.55)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              context.uiText(answer.answer),
              style: TextStyle(
                color: _kIvory.withValues(alpha: 0.92),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
          if (answer.tour != null && onStartTour != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onStartTour!(answer.tour!.id);
                },
                icon: const Icon(Icons.route_outlined, size: 15),
                label: Text(
                  context.uiText('Xem hướng dẫn'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// MASCOT-007 — Quiz từ đến hạn: hỏi–đáp chữ DETERMINISTIC (offline, không
/// LLM). Chấm qua `gradeMascotQuizAnswer` (SM-2 quality 0–5) và callback ghi
/// `VocabularyProvider.reviewWord` ĐÚNG MỘT LẦN/từ — không gộp SM-2.
class MascotQuizCard extends StatefulWidget {
  final List<MascotTutorWord> words;
  final void Function(MascotTutorWord word, MascotQuizGrade grade) onGraded;
  final VoidCallback onClose;

  const MascotQuizCard({
    super.key,
    required this.words,
    required this.onGraded,
    required this.onClose,
  });

  @override
  State<MascotQuizCard> createState() => _MascotQuizCardState();
}

class _MascotQuizCardState extends State<MascotQuizCard> {
  late final List<MascotTutorWord> _words;

  @override
  void initState() {
    super.initState();
    _words = List.unmodifiable(widget.words);
  }

  int _index = 0;
  String _answer = '';
  MascotQuizGrade? _grade;

  MascotTutorWord get _current => _words[_index];

  bool get _finished => _index >= _words.length;

  void _submit() {
    if (_grade != null || _answer.trim().isEmpty) return;
    final grade = gradeMascotQuizAnswer(_current.meaning, _answer);
    setState(() => _grade = grade);
    // Chấm xong ghi SM-2 NGAY cho từ này (đúng một lần — nghiệm thu card).
    widget.onGraded(_current, grade);
  }

  void _next() {
    setState(() {
      _index++;
      _answer = '';
      _grade = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mascot-quiz-card'),
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.35),
        ),
      ),
      child: _finished ? _buildSummary(context) : _buildQuestion(context),
    );
  }

  Widget _buildSummary(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.emoji_events_outlined,
                size: 16, color: _kGold),
            const SizedBox(width: 6),
            Text(
              context.uiText('Hoàn thành quiz'),
              style: const TextStyle(
                color: _kGold,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            _CloseIcon(onClose: widget.onClose),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText('Kết quả đã ghi vào nhịp ôn SM-2 của từng từ.'),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final grade = _grade;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.quiz_outlined, size: 16, color: AppColors.warning),
            const SizedBox(width: 6),
            Text(
              context.uiText('Từ này nghĩa là gì?'),
              style: const TextStyle(
                color: AppColors.warning,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            Text(
              '${_index + 1}/${_words.length}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 6),
            _CloseIcon(onClose: widget.onClose),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _current.word,
          style: const TextStyle(
            color: _kIvory,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        if (grade == null) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  autofocus: false,
                  onChanged: (v) => _answer = v,
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(color: _kIvory, fontSize: 14),
                  cursorColor: _kJade,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: context.uiText('Gõ nghĩa của từ…'),
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.06),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF53D6BD),
                  foregroundColor: const Color(0xFF06121E),
                ),
                onPressed: _submit,
                child: Text(context.uiText('Chấm'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ] else ...[
          Row(
            children: [
              Icon(
                grade.correct ? Icons.check_circle_outline : Icons.cancel_outlined,
                size: 16,
                color: grade.correct
                    ? AppColors.success
                    : AppColors.danger,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  grade.correct
                      ? context.uiText('Chính xác! (SM-2 quality {q})')
                          .replaceAll('{q}', '${grade.quality}')
                      : context.uiText('Chưa đúng — đáp án: «{m}»')
                          .replaceAll('{m}', _current.meaning),
                  style: TextStyle(
                    color: grade.correct
                        ? AppColors.success
                        : AppColors.danger,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF53D6BD),
                  foregroundColor: const Color(0xFF06121E),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                ),
                onPressed: _next,
                child: Text(context.uiText('Từ tiếp'),
                    style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CloseIcon extends StatelessWidget {
  final VoidCallback onClose;

  const _CloseIcon({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onClose,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Center(
          child: Icon(Icons.close_rounded,
              size: 16, color: Colors.white.withValues(alpha: 0.65)),
        ),
      ),
    );
  }
}

/// Gợi lệnh giọng nói (MASCOT-006 tinh thần quản gia) — ĐỀU LÀ LỆNH THẬT
/// khớp matcher của `MascotIntentRegistry` (mo pdf / on tu / mo nhanh / nghe
/// / luyen noi). Chuỗi lệnh là NỘI DUNG giọng nói vi+en (DQ2) — KHÔNG dịch.
const List<String> _kMascotVoiceCommandHints = [
  'mở pdf',
  'ôn từ',
  'mở nhanh',
  'nghe',
  'luyện nói',
];

/// MASCOT-005 (nâng cấp 1.31) — banner giọng nói "có sống":
/// • listening: dòng chính + TRANSCRIPT LIVE (người dùng thấy máy nghe bắt
///   đúng từ — hết cảm giác đơ khi ghi âm) + GỢI LỆNH xoay vòng ~4 giây
///   khi chưa nói gì (người dùng không biết gọi lệnh ra sao).
/// • thinking: đếm giây thực + nhắc «chạm mic để huỷ» — AI suy nghĩ lâu
///   người dùng vẫn thấy app còn sống và luôn có lối thoát (cancelTurn).
class _VoiceBanner extends StatefulWidget {
  final MascotVoiceLoop loop;

  const _VoiceBanner({required this.loop});

  @override
  State<_VoiceBanner> createState() => _VoiceBannerState();
}

class _VoiceBannerState extends State<_VoiceBanner> {
  Timer? _ticker;
  int _tick = 0;
  DateTime? _thinkingSince;

  @override
  void initState() {
    super.initState();
    // Nhịp 1 giây: chỉ setState khi banner đang hiện (thinking đếm giây,
    // listening xoay gợi lệnh) — không tốn tài nguyên khi idle/speaking.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final phase = widget.loop.phase;
      if (phase == MascotVoicePhase.thinking ||
          phase == MascotVoicePhase.listening) {
        setState(() => _tick++);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.loop,
      builder: (context, _) {
        final loop = widget.loop;
        final phase = loop.phase;

        // Theo dõi mốc bắt đầu thinking (idempotent giữa các frame build).
        if (phase == MascotVoicePhase.thinking) {
          _thinkingSince ??= DateTime.now();
        } else {
          _thinkingSince = null;
        }
        final elapsed = _thinkingSince == null
            ? 0
            : DateTime.now().difference(_thinkingSince!).inSeconds;

        final bannerText = switch (phase) {
          MascotVoicePhase.listening =>
            context.uiText('Đang nghe — nói tự nhiên, dừng ~2 giây là Sara trả lời'),
          MascotVoicePhase.thinking => context
              .uiText('Sara đang suy nghĩ… {s}s')
              .replaceAll('{s}', '$elapsed'),
          MascotVoicePhase.speaking =>
            context.uiText('Sara đang nói — nhấn mic để nói đè'),
          MascotVoicePhase.unavailable =>
            context.uiText('Không mở được mic trên máy này'),
          MascotVoicePhase.idle => '',
        };
        final visible =
            phase != MascotVoicePhase.idle && bannerText.isNotEmpty;
        if (!visible) return const SizedBox.shrink();
        final accent = switch (phase) {
          MascotVoicePhase.listening => _kJade,
          MascotVoicePhase.thinking => AppColors.warning,
          MascotVoicePhase.speaking => const Color(0xFF64B5F6),
          MascotVoicePhase.unavailable => AppColors.danger,
          // Idle: banner không bao giờ hiện (guard !visible phía trên) —
          // màu placeholder để switch đầy đủ, analyzer bắt buộc exhaustive.
          MascotVoicePhase.idle => _kJade,
        };

        // Dòng phụ "tinh tế" theo pha:
        // • listening + chưa nói gì → gợi lệnh xoay vòng (mỗi 4 giây).
        // • listening + đang nói → transcript live (thấy máy bắt đúng từ).
        // • thinking → nhắc lối thoát (chạm mic = huỷ lượt).
        String? subLine;
        if (phase == MascotVoicePhase.listening) {
          final transcript = loop.liveTranscript.trim();
          if (transcript.isNotEmpty) {
            subLine = context
                .uiText('Đang nghe: «{text}»')
                .replaceAll('{text}', transcript);
          } else {
            final cmd = _kMascotVoiceCommandHints[
                (_tick ~/ 4) % _kMascotVoiceCommandHints.length];
            subLine =
                context.uiText('Thử nói: «{cmd}»').replaceAll('{cmd}', cmd);
          }
        } else if (phase == MascotVoicePhase.thinking) {
          subLine = context.uiText('Chạm mic để huỷ lượt này');
        }

        return Container(
          key: ValueKey('mascot-voice-banner-$phase'),
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              if (phase == MascotVoicePhase.listening)
                _PulsingDot(color: accent)
              else
                Icon(
                  switch (phase) {
                    MascotVoicePhase.thinking => Icons.hourglass_top_rounded,
                    MascotVoicePhase.speaking => Icons.volume_up_rounded,
                    _ => Icons.mic_off_rounded,
                  },
                  size: 16,
                  color: accent,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      bannerText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subLine != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent.withValues(alpha: 0.75),
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                    if (phase == MascotVoicePhase.listening) ...[
                      const SizedBox(height: 6),
                      SaraMicVadCue(
                        amplitude:
                            loop.liveTranscript.trim().isNotEmpty ? 0.65 : 0.08,
                        voiceDetected: loop.liveTranscript.trim().isNotEmpty,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
