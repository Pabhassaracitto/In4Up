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
import 'mascot_dharma_guard.dart';
import 'mascot_voice_loop.dart';
import 'shell_action_hub.dart';
import 'mascot_action_policy.dart';
import 'mascot_pdf_request.dart';
import 'mascot_live_document.dart';
import 'mascot_source_study.dart';

/// Controller phiên chat Sara — ChangeNotifier cho sheet lắng nghe.
class MascotController extends ChangeNotifier {
  MascotController({required AiServiceFacade facade}) : _facade = facade;

  final AiServiceFacade _facade;
  MascotDharmaReceipt? _dharmaReceipt;
  MascotDharmaReceipt? get dharmaReceipt => _dharmaReceipt;
  bool _dharmaScope = false;

  /// Explicit reader capability: no LLM, no action parsing, no auto speech.
  void consultDharma(MascotDharmaSource source) {
    cancelActions();
    _pendingTutorBlock = null;
    _lastHelpAnswer = null;
    _lastExecution = null;
    _lastExecutionError = null;
    _dharmaScope = true;
    _pendingCitation = null;
    _dharmaReceipt = MascotDharmaReceipt.consult(source);
    notifyListeners();
  }

  void endDharmaConsultation({bool notify = true}) {
    _dharmaReceipt = null;
    _dharmaScope = false;
    if (notify) notifyListeners();
  }

  MascotLiveDocument? _liveDocument;
  MascotLiveDocument? get liveDocument => _liveDocument;
  MascotDocumentResult? _documentResult;
  MascotDocumentResult? get documentResult => _documentResult;

  void beginDocumentSession(MascotContextData data, MascotLiveDocument document) {
    beginSession(data);
    _liveDocument = document;
  }

  void endDocumentSession(MascotLiveDocument document) {
    if (!identical(_liveDocument, document)) return;
    cancelActions();
    _citationHosts.removeWhere((_, host) => identical(host, document));
    _liveDocument?.dispose();
    _liveDocument = null;
  }

  Future<void> _executeDocument(MascotDocumentCommand command, int epoch) async {
    bool current() => !_disposed && epoch == _actionEpoch;
    final action = MascotIntentRegistry.byId('pdf_reader')!;
    _actionBusy = true;
    _lastExecution = MascotActionExecution.outcome(action, MascotActionStatus.waiting);
    notifyListeners();
    final host = _liveDocument;
    final result = host == null
        ? const MascotDocumentResult(MascotActionStatus.unsupported)
        : await host.execute(command, isCurrent: current);
    if (!current()) return;
    _actionBusy = false;
    _documentResult = result;
    _lastExecution = MascotActionExecution.outcome(action, result.status);
    notifyListeners();
  }

  final Map<String, MascotSourceCitation> _replyCitations = {};
  final Map<String, MascotLiveDocument> _citationHosts = {};
  MascotSourceCitation? citationFor(String replyId) => _replyCitations[replyId];
  MascotSourceCitation? _pendingCitation;

  Future<void> explainDocumentSelection() async {
    final host = _liveDocument;
    final selection = host?.selection;
    if (host == null || !host.hasStudySelection || selection == null) return;
    final citation = MascotSourceCitation.fromSelection(host.title, selection);
    queueTutorBlock(buildMascotTutorExplainBlock(word: citation.excerpt,
      sourceTitle: '${truncateAtSentenceBoundary(citation.title, 120)} · ${citation.context.pageIndexHint! + 1}'));
    _pendingCitation = citation;
    await send('Explain only the attached excerpt in its source context. Distinguish interpretation from quotation.');
  }

  bool canRevealReplySource(String replyId) =>
      identical(_citationHosts[replyId], _liveDocument) &&
      (_liveDocument?.hasStudySelection ?? false) && _liveDocument?.revealSource != null;

  Future<bool> revealReplySource(String replyId) async {
    final host = _citationHosts[replyId];
    final selection = host?.selection;
    if (host == null || selection == null || !identical(host, _liveDocument)) return false;
    final epoch = _actionEpoch;
    return host.reveal(selection, isCurrent: () => !_disposed &&
      epoch == _actionEpoch && identical(host, _liveDocument));
  }

  Future<MascotActionStatus> saveStudyWord(MascotLiveDocument host, String word,
      bool Function() isCurrent) {
    final epoch = _actionEpoch;
    return host.saveReviewedWord(word, isCurrent: () => !_disposed &&
      epoch == _actionEpoch && identical(host, _liveDocument) && isCurrent());
  }

  int _actionEpoch = 0;
  bool _disposed = false;
  MascotActionExecution? _lastExecution;
  MascotActionExecution? get lastExecution => _lastExecution;
  MascotActionDef? _pendingAction;
  MascotActionDef? get pendingAction => _pendingAction;
  bool _actionBusy = false;
  bool get actionBusy => _actionBusy;
  String? get actionFeedbackSource => _pendingAction != null
      ? 'Xác nhận thao tác trước khi Sara thực hiện.'
      : _lastExecution?.feedbackSource ?? (_lastExecutionError == null ? null :
          'Không thực hiện được thao tác. Hãy kiểm tra rồi thử lại.');

  void cancelActions() {
    _liveDocument?.cancelPending();
    _documentResult = null;
    _actionEpoch++;
    _pendingAction = null;
    _actionBusy = false;
    _lastParsedReply = null;
  }

  Future<void> confirmAction() async {
    final action = _pendingAction;
    if (action == null || _actionBusy || _disposed) return;
    _pendingAction = null;
    await _executeAction(action, _actionEpoch);
  }

  Future<void> _executeAction(MascotActionDef action, int epoch,
      {MascotPdfRequest? pdfRequest}) async {
    bool current() => !_disposed && epoch == _actionEpoch;
    if (!current()) return;
    _actionBusy = true;
    _lastExecution = MascotActionExecution.outcome(action, MascotActionStatus.waiting);
    notifyListeners();
    try {
      final result = await ShellActionHub.instance.execute(action, isCurrent: current, pdfRequest: pdfRequest);
      if (!current()) return;
      _lastExecution = result;
      _lastExecutedAction = result.executed ? action : null;
      _lastExecutionError = result.executed || result.status == MascotActionStatus.cancelled
          ? null : result.reason ?? action.id;
      if (result.executed && action.group == MascotActionGroup.tool) {
        try { await StorageService().recordQuickActionUsage(action.id); } catch (_) {}
      }
    } finally {
      if (current()) { _actionBusy = false; notifyListeners(); }
    }
  }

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
    _pendingCitation = null;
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
    cancelActions();
    _liveDocument?.dispose();
    _liveDocument = null;
    _pendingCitation = null;
    _pendingTutorBlock = null;
    _citationHosts.clear();
    _lastExecution = null;
    _lastExecutedAction = null;
    _lastExecutionError = null;
    _lastHelpAnswer = null;
    _sessionContext = data;
    _dharmaReceipt = null;
    _dharmaScope = false;
    notifyListeners();
  }

  /// Gửi câu hỏi người dùng. Sau khi facade xử lý xong (streaming kết thúc),
  /// parse lượt trả lời cuối và tự thực thi hành động nếu hợp lệ.
  Future<void> send(String message) async {
    final text = message.trim();
    if (text.isEmpty || _disposed) return;
    _liveDocument?.cancelPending();
    _documentResult = null;
    final epoch = ++_actionEpoch;
    _pendingAction = null;
    _lastExecution = null;
    _actionBusy = false;
    _lastParsedReply = null;

    _lastExecutedAction = null;
    _lastExecutionError = null;
    _lastHelpAnswer = null; // MASCOT-008: reset mỗi lượt — không stale
    _dharmaReceipt = null;
    notifyListeners();

    // Explicit, exact commands use the same host without waiting for a model.
    // Tutor source blocks must be consumed only by the tutor, not as commands.
    final documentCommand = _pendingTutorBlock == null ? MascotDocumentCommand.parse(text) : null;
    if (documentCommand != null) {
      await _executeDocument(documentCommand, epoch);
      return;
    }
    final pdfRequest = _pendingTutorBlock == null ? MascotPdfRequest.parse(text) : null;
    if (pdfRequest != null) {
      await _executeAction(MascotIntentRegistry.byId('pdf_reader')!, epoch, pdfRequest: pdfRequest);
      return;
    }
    final direct = _pendingTutorBlock == null ? MascotActionPolicy.direct(text) : null;
    if (direct != null) {
      await _executeAction(direct, epoch);
      return;
    }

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

    // Bounded Dharma flow fails closed before any streaming model output can
    // reach shared history. Previous evidence is never reused as a new answer.
    if (_dharmaScope || isMascotDharmaQuestion(text)) {
      _pendingTutorBlock = null;
      _pendingCitation = null;
      _dharmaScope = true;
      _dharmaReceipt = MascotDharmaReceipt.consult(null);
      notifyListeners();
      return;
    }

    final context = _sessionContext;
    final tutorBlock = takePendingTutorBlock();
    final citation = _pendingCitation;
    final citationHost = _liveDocument;
    _pendingCitation = null;
    final oneShot = context == null
        ? buildMascotDefaultSystemPrompt()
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

    ChatMessage? reply;
    await _facade.sendMessage(text, oneShotContext: oneShot,
      onReply: (message) => reply = message);
    if (_disposed || epoch != _actionEpoch) return;
    if (reply == null || reply!.isError) {
      _lastParsedReply = null;
      notifyListeners();
      return;
    }
    if (citation != null && oneShot.contains(citation.excerpt) && citationHost != null && identical(citationHost, _liveDocument) && citationHost.isAlive) {
      _replyCitations[reply!.id] = citation;
      _citationHosts[reply!.id] = citationHost;
      // Bounded ephemeral provenance; never infer citations for restored history.
      if (_replyCitations.length > 40) {
        final oldest = _replyCitations.keys.first;
        _replyCitations.remove(oldest);
        _citationHosts.remove(oldest);
      }
    }
    final parsed = parseMascotReply(reply!.text);
    _lastParsedReply = parsed;
    final id = parsed.actionId;
    if (id != null) {
      final action = MascotIntentRegistry.byId(id);
      if (action == null) {
        _lastExecutionError = id;
      } else {
        // AI output is a proposal, not authority. Current non-exact requests
        // require a visible user confirmation (also blocks excerpt injection).
        _pendingAction = action;
      }
    }
    notifyListeners();
  }

  /// Dừng lượt đang streaming (nút Dừng trong sheet — facade guard sẵn).
  void stop() {
    // Cancellation cannot undo or relabel an already committed action.
    final action = _actionBusy ? _lastExecution?.action : _pendingAction;
    cancelActions();
    if (action != null) _lastExecution = MascotActionExecution.outcome(action, MascotActionStatus.cancelled);
    _facade.stopGenerating();
    if (!_disposed) notifyListeners();
  }

  /// Xoá hội thoại (cùng epoch của facade — màn AI Chat cũng thấy xoá, đúng
  /// hợp đồng "một bộ não").
  Future<void> clear() async {
    cancelActions();
    _pendingCitation = null;
    _replyCitations.clear();
    _citationHosts.clear();
    _lastExecution = null;
    _pendingTutorBlock = null;
    _dharmaReceipt = null;
    _dharmaScope = false;
    await _facade.clearChat();
    if (_disposed) return;
    _lastParsedReply = null;
    _lastExecutedAction = null;
    _lastExecutionError = null;
    _lastHelpAnswer = null;
    notifyListeners();
  }
  @override
  void dispose() {
    cancelActions();
    _liveDocument?.dispose();
    _liveDocument = null;
    _disposed = true;
    super.dispose();
  }

}
