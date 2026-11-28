// lib/features/mascot/mascot_controller.dart
//
// MASCOT-003 — Bộ não phiên chat của linh vật Sara (PLAN-053 §5/§8,
// ADR-0041 D1/D4).
//
// NGUYÊN TẮC "MỘT BỘ NÃO": controller KHÔNG nhân bản engine chat — mọi tin
// nhắn đi qua `AiServiceFacade` (giữ epoch/stop/queue/persist/history như AI
// Chat màn hình cũ). Sara chỉ thêm: persona + ngữ cảnh tab (oneShotContext —
// PSRC-264: chỉ đính một lần) + bóc hành động từ câu trả lời rồi thực thi qua
// `ShellActionHub` (tab/mode/tool; playback chưa nối ở P1).
//
// Đăng ký ở `lib/main.dart` NGAY SAU provider `AiServiceFacade` (cần facade
// sẵn — đọc bằng context.read trong create).

import 'package:flutter/foundation.dart';

import 'package:in4up_ai/in4up_ai.dart';

import '../../services/storage_service.dart';
import 'mascot_context_builder.dart';
import 'mascot_help_index.dart';
import 'mascot_intent_registry.dart';
import 'mascot_prompts.dart';
import 'mascot_reply_parser.dart';
import 'mascot_tutor.dart';
import 'mascot_voice_loop.dart';
import 'shell_action_hub.dart';

/// Controller phiên chat Sara — ChangeNotifier cho sheet lắng nghe.
class MascotController extends ChangeNotifier {
  MascotController({required AiServiceFacade facade}) : _facade = facade;

  final AiServiceFacade _facade;

  AiServiceFacade get facade => _facade;

  MascotContextData? _sessionContext;

  MascotContextData? get sessionContext => _sessionContext;

  /// Kết quả parse LƯỢT TRẢ LỜI GẦN NHẤT (null khi chưa hỏi gì).
  MascotParsedReply? get lastParsedReply => _lastParsedReply;
  MascotParsedReply? _lastParsedReply;

  /// Hành động vừa được thực thi sau lượt trả lời gần nhất (null nếu không có
  /// hoặc model yêu cầu id không hợp lệ — UI hiện "không chạy được").
  MascotActionDef? get lastExecutedAction => _lastExecutedAction;
  MascotActionDef? _lastExecutedAction;

  String? _lastExecutionError;
  String? get lastExecutionError => _lastExecutionError;

  /// MASCOT-005: vòng hội thoại âm thanh đang gắn vào phiên này (wiring tạo
  /// khi mở sheet, gỡ khi đóng — xem `mascot_voice_wiring.dart`). Không
  /// notifyListeners: getter này chưa bị widget nào nghe — tránh
  /// markNeedsBuild giữa frame build/unmount của sheet.
  MascotVoiceLoop? _voiceLoop;
  MascotVoiceLoop? get voiceLoop => _voiceLoop;

  void attachVoiceLoop(MascotVoiceLoop loop) {
    _voiceLoop = loop;
  }

  void detachVoiceLoop() {
    _voiceLoop = null;
  }

  /// MASCOT-008: câu trả lời FAQ offline gần nhất (null = lượt hiện tại đi
  /// qua LLM như thường). Sheet hiện card riêng — KHÔNG đưa vào lịch sử
  /// facade (hợp đồng «một bộ não» không đổi).
  MascotHelpAnswer? get lastHelpAnswer => _lastHelpAnswer;
  MascotHelpAnswer? _lastHelpAnswer;

  void dismissHelpAnswer() {
    if (_lastHelpAnswer == null) return;
    _lastHelpAnswer = null;
    notifyListeners();
  }

  /// MASCOT-007: khối gia sư chờ đính kèm lượt gửi kế tiếp (nối từ
  /// WordActionsSheet — trích nguồn đang mở). send() tiêu thụ rồi xoá.
  String? _pendingTutorBlock;

  void queueTutorBlock(String block) {
    _pendingTutorBlock = block.trim().isEmpty ? null : block.trim();
  }

  String? takePendingTutorBlock() {
    final block = _pendingTutorBlock;
    _pendingTutorBlock = null;
    return block;
  }


  /// Bắt đầu/mở lại phiên với ngữ cảnh tab hiện tại — main_shell gọi trước
  /// khi mở sheet (thu thập từ provider THẬT, không hardcode).
  void beginSession(MascotContextData data) {
    _sessionContext = data;
    notifyListeners();
  }

  /// Gửi câu hỏi người dùng. Sau khi facade xử lý xong (streaming kết thúc),
  /// parse lượt trả lời cuối và tự thực thi hành động nếu hợp lệ.
  Future<void> send(String message) async {
    final text = message.trim();
    if (text.isEmpty) return;

    _lastExecutedAction = null;
    _lastExecutionError = null;
    _lastHelpAnswer = null; // MASCOT-008: reset mỗi lượt — không stale
    notifyListeners();

    // MASCOT-008 — FAQ «cách làm X» khớp OFFLINE TRƯỚC (PLAN-053 §6.3):
    // khớp index nội bộ ⇒ trả lời liền, KHÔNG tốn lượt LLM. Không khớp mới
    // rơi xuống LLM như thường (câu này không vào lịch sử facade).
    final help = matchMascotHelp(text);
    if (help != null) {
      _lastParsedReply = null; // vòng giọng đọc [lastHelpAnswer], không stale
      _lastHelpAnswer = help;
      notifyListeners();
      return;
    }

    final context = _sessionContext;
    final tutorBlock = takePendingTutorBlock();
    final oneShot = context == null
        ? null
        : tutorBlock == null
            ? buildMascotOneShotContext(
                context,
                systemPrompt: buildMascotDefaultSystemPrompt(),
              )
            // MASCOT-007 — lượt gia sư: khối trích nguồn đang mở ưu tiên
            // trước ngữ cảnh app chung.
            : buildMascotTutorOneShotContext(
                context,
                systemPrompt: buildMascotDefaultSystemPrompt(),
                tutorBlock: tutorBlock,
              );

    // await = đợi LƯỢT NÀY xử lý xong (facade `sendMessage` hoàn tất cùng
    // `item.done.future` — hàng đợi tuần tự, không cần listener dò streaming).
    await _facade.sendMessage(text, oneShotContext: oneShot);

    // Bóc hành động từ lượt trả lời TRỰC THUỘC lượt này: tin assistant cuối
    // trong lịch sử facade (lỗi thì bỏ qua — không thực thi trên câu lỗi).
    ChatMessage? lastAssistant;
    for (final message in _facade.chatMessages) {
      if (message.role == ChatRole.assistant) lastAssistant = message;
    }
    if (lastAssistant == null || lastAssistant.isError) {
      _lastParsedReply = null;
      notifyListeners();
      return;
    }

    final parsed = parseMascotReply(lastAssistant.text);
    _lastParsedReply = parsed;

    final actionId = parsed.actionId;
    if (actionId != null && actionId.isNotEmpty) {
      final def = MascotIntentRegistry.byId(actionId);
      if (def == null) {
        _lastExecutionError = actionId;
      } else if (def.group == MascotActionGroup.playback) {
        // P1 chưa nối executor playback — không thực thi, không báo lỗi giả.
        _lastExecutionError = null;
      } else {
        final result = await ShellActionHub.instance.execute(def);
        if (result.executed) {
          _lastExecutedAction = def;
          if (def.group == MascotActionGroup.tool) {
            await StorageService().recordQuickActionUsage(def.id);
          }
        } else {
          _lastExecutionError = result.reason ?? def.id;
        }
      }
    }
    notifyListeners();
  }

  /// Dừng lượt đang streaming (nút Dừng trong sheet — facade guard sẵn).
  void stop() {
    _facade.stopGenerating();
    notifyListeners();
  }

  /// Xoá hội thoại (cùng epoch của facade — màn AI Chat cũng thấy xoá, đúng
  /// hợp đồng "một bộ não").
  Future<void> clear() async {
    await _facade.clearChat();
    _lastParsedReply = null;
    _lastExecutedAction = null;
    _lastExecutionError = null;
    _lastHelpAnswer = null;
    notifyListeners();
  }
}
