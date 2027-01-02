import 'dart:async';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../services/cabin_android_capture.dart';
// sherpa_model_manager re-export cả asr_model_routing (profile + router).
import 'package:in4up_stt/sherpa_model_manager.dart';

import 'package:in4up/screens/settings/stt_model_settings_screen.dart';

import '../models/cabin_caption.dart';
import '../models/cabin_control_state.dart';
import '../models/cabin_session.dart';
import '../services/cabin_asr_plan.dart';
import '../services/cabin_new_session_flow.dart';
import '../services/stts_cabin_service.dart';
import '../../translation/engines/hymt_engine.dart';
import '../../translation/translation_toolbar.dart';
import '../../translation/translation_service.dart';
import '../services/cabin_session_settings.dart';
import '../services/cabin_session_store.dart';
import '../widgets/cabin_save_sheet.dart';
import '../widgets/cabin_expandable_caption_text.dart';
import 'cabin_sessions_screen.dart';
import '../../../core/theme/tab_palette.dart';

enum _CabinOverflowAction {
  newSession,
  savedSessions,
  copyTranscript,
  clearVisibleTranscript,
}

class LiveCabinScreen extends StatefulWidget {
  const LiveCabinScreen({super.key});

  @override
  State<LiveCabinScreen> createState() => _LiveCabinScreenState();
}

class _LiveCabinScreenState extends State<LiveCabinScreen>
    with SingleTickerProviderStateMixin {
  final SttsCabinService _service = SttsCabinService();
  final ScrollController _scrollController = ScrollController();
  final SherpaModelManager _modelManager = SherpaModelManager();

  /// State cài đặt model (để đánh dấu ngôn ngữ nào chưa có model offline).
  SherpaAsrInfo _asrInfo = const SherpaAsrInfo();
  StreamSubscription<SherpaAsrInfo>? _asrSub;

  late AnimationController _pulseController;
  bool _showHeadphoneBanner = false;
  Timer? _bannerTimer;

  /// CABIN-BG-EXIT-001 — phiên trước bị dừng vì người dùng THOÁT app (vuốt
  /// tắt khỏi đa nhiệm): hiện banner giải thích + nói rõ bản ghi đã lưu,
  /// thay vì để "Không thu được âm thanh hệ thống" gây hiểu nhầm lỗi thiết bị.
  bool _bgExitNotice = false;

  // CABIN-SAVE-001
  Timer? _recTicker;

  /// CABIN-SESSION-RESET-001 (THƯ-48, HUB mục 1): nhiều lời gọi **đồng thời**
  /// (listener sau mỗi lần notify + nút «Phiên mới») phải dùng CHUNG một luồng
  /// lưu và nhận cùng bằng chứng, không chạy hai sheet song song.
  final CabinSharedTask<CabinSaveOutcome> _pendingRun =
      CabinSharedTask<CabinSaveOutcome>();

  /// Chặn bấm «Phiên mới» hai lần liền — lần bấm sau nhập chung lần đang chạy.
  final CabinSharedTask<bool> _newSessionRun = CabinSharedTask<bool>();

  bool get _startingNewSession => _newSessionRun.isRunning;

  /// CABIN-SESSION-RESET-001 (round 4, HUB mục 2): kết quả luồng lưu **theo đúng
  /// session id**. Đĩa không có record không tự chứng minh user đã bấm «Bỏ phiên»
  /// — có thể phiên chưa kịp ghi, hoặc lỗi lưu bị tầng dưới che, hoặc listener
  /// cạnh tranh chạy sheet cho MỘT PHIÊN KHÁC. Chỉ `discarded`/`failed` ghi ở đây
  /// cho đúng id mới được coi là bằng chứng.
  final Map<String, CabinSaveOutcome> _saveOutcomes = {};

  /// Danh sách ngôn ngữ của dropdown (nguồn dịch + đích dịch).
  ///
  /// PARAKEET-002: KHÔNG hardcode nữa — `cabinLanguageOptions()` cộng thêm mọi
  /// ngôn ngữ có model offline (25 ngôn ngữ của Parakeet), nếu không thì import
  /// Parakeet xong user vẫn không chọn được es/it/pt/ru/uk/…
  final Map<String, String> _supportedLanguages = cabinLanguageOptions();

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceUpdate);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _asrInfo = _modelManager.asrInfo;
    _modelManager.ensureFresh().then((_) {
      if (mounted) setState(() => _asrInfo = _modelManager.asrInfo);
    }).catchError((_) {});
    _asrSub = _modelManager.watchAsr().listen((info) {
      if (mounted) setState(() => _asrInfo = info);
    });
    // CABIN-SAVE-001: nạp cài đặt lưu + khôi phục phiên bị tắt ngang +
    // xử lý phiên vừa dừng từ bong bóng nổi khi màn này chưa mở.
    CabinSessionSettings.instance.ensureLoaded();
    _recTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _service.sessionRecorder != null) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await CabinSessionStore.instance.recoverInterrupted(
        activeId: _service.sessionRecorder?.session.id,
      );
      // CABIN-BG-RESUME-001 P1-lite — capture ngầm NATIVE còn chạy (mở lại app
      // trong lúc thu ngầm, như bong bóng dịch): dừng ĐỒNG BỘ rồi revive.
      if (await CabinAndroidCapture.isOrphanCaptureRunning()) {
        await CabinAndroidCapture.stopOrphanCapture();
      }
      // CABIN-BG-RESUME-001 — save sheet cho phiên từ bong bóng mở trước.
      final hadPending = _service.pendingSession != null;
      await _checkPendingSession();
      // CABIN-SESSION-RESET-001 (THƯ-48) — đường "ra/vào màn": service là
      // singleton nên chữ của phiên ĐÃ đóng vẫn treo khi quay lại. Không có gì
      // đang ghi, không còn phiên chờ lưu VÀ service xác nhận các caption đó đã
      // nằm trong journal của một phiên (`visibleContentBacked`) ⇒ dọn màn hình
      // không phá bản duy nhất. Thiếu bằng chứng thì GIỮ chữ (HUB mục 2).
      if (mounted && !hadPending && !_service.isListening &&
          !_service.isPaused && !_service.isStarting && _hasVisibleTranscript &&
          _service.visibleContentBacked) {
        _service.clearHistory();
      }
      // CABIN-BG-EXIT-001 — phiên trước bị dừng khi thoát app → giải thích.
      final bgExitAt = await CabinAndroidCapture.consumeBackgroundExitMarker();
      // CABIN-BG-RESUME-001 — «Hồi sinh 1 chạm»: native đã thu ngầm PCM→WAV
      // (+ STT native nếu có model) trong lúc Dart chết; nhập lại thành phiên
      // và mở save sheet. Bỏ qua nếu phiên bong bóng vừa xử lý.
      if (mounted && !hadPending) {
        final revived = await _service.reviveBackgroundSession();
        if (mounted && revived != null) {
          await handleFinishedCabinSession(context, revived);
        }
      }
      if (!mounted || bgExitAt == null) return;
      setState(() => _bgExitNotice = true);
    });
  }

  /// CABIN-SAVE-001: phiên vừa dừng → hỏi lưu (hoặc tự lưu theo cài đặt).
  ///
  /// CABIN-SESSION-RESET-001 (HUB mục 1): chạy qua [CabinSharedTask] nên listener
  /// và nút «Phiên mới» gọi cùng lúc chỉ mở MỘT sheet, và trả về **kết quả thật**
  /// của luồng lưu (`none` = không có phiên nào chờ lưu ở lượt này).
  Future<CabinSaveOutcome> _checkPendingSession() =>
      _pendingRun.runOnce(() async {
        var outcome = CabinSaveOutcome.none;
        // Vòng lặp: trong lúc sheet mở, service có thể nhận thêm phiên (bong
        // bóng nổi) ⇒ không được bỏ sót phiên nào chờ lưu.
        while (mounted) {
          final session = _service.takePendingSession();
          if (session == null) break;
          final sessionOutcome =
              await handleFinishedCabinSession(context, session);
          // Ghi bằng chứng THEO ID: nút «Phiên mới» chỉ tin kết quả của đúng
          // phiên nó vừa đóng (round 4, HUB mục 2). Giữ tối đa một mục trước mặt
          // để map không lớn vô hạn trong phiên dài.
          _saveOutcomes[session.id] = sessionOutcome;
          while (_saveOutcomes.length > 8) {
            _saveOutcomes.remove(_saveOutcomes.keys.first);
          }
          outcome = sessionOutcome;
        }
        return outcome;
      });

  Widget _buildRecIndicator() {
    final rec = _service.sessionRecorder;
    if (rec == null) return const SizedBox.shrink();
    final audio = rec.hasAudio;
    final color = audio ? AppColors.danger : Colors.white70;
    return Tooltip(
      message: audio
          ? context.uiText('Đang ghi âm')
          : context.uiText(!_service.canRecordAudio
              ? 'Chỉ lưu được văn bản — chuyển sang engine Offline để ghi âm'
              : CabinSessionSettings.instance.recordAudio
                  ? 'Không thể bắt đầu hoặc lưu bản ghi âm. Hãy thử lại.'
                  : 'Chỉ lưu văn bản; ghi âm đang tắt'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(audio ? Icons.fiber_manual_record : Icons.notes_rounded,
                color: color, size: audio ? 12 : 16),
            const SizedBox(width: 4),
            Text(
              cabinFmtDuration(rec.elapsed),
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _recTicker?.cancel();
    _asrSub?.cancel();
    _service.removeListener(_onServiceUpdate);
    _pulseController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onServiceUpdate() {
    if (!mounted) return;
    setState(() {});
    if (_service.pendingSession != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _checkPendingSession());
    }
    // Auto-scroll to bottom on new finalized caption
    if (_service.displayMode == CabinDisplayMode.fullTranscript &&
        _scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _chooseAudioSource(CabinAudioSource source) async {
    if (_service.isListening || _service.isPaused || _service.isStarting) return;
    if (source == CabinAudioSource.systemAudio && !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        if (!await CabinAndroidCapture.isSupported()) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.uiText('Cần Android 10 trở lên'))),
          );
          return;
        }
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Không thu được âm thanh hệ thống'))),
        );
        return;
      }
    }
    _service.setAudioSource(source);
  }

  Future<bool> _ensureOverlayPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android ||
        !_service.systemOverlay) {
      return true;
    }
    try {
      if (await CabinAndroidCapture.hasOverlayPermission()) return true;
    } catch (_) { return false; }
    if (!mounted) return false;
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Cấp quyền hiển thị trên ứng dụng khác')),
        content: Text(dialogContext.uiText('Mở cài đặt rồi cho phép In4Up hiển thị trên ứng dụng khác.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.uiText('Hủy'))),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.uiText('Cài đặt'))),
        ],
      ),
    );
    if (open == true) {
      try { await CabinAndroidCapture.requestOverlayPermission(); } catch (_) {}
    }
    // User returns from Settings and explicitly presses Start again.
    return false;
  }

  void _toggleDubbing() {
    final next = !_service.isDubbingEnabled;
    _service.setDubbing(next);

    if (next) {
      // Show headphone reminder banner
      _bannerTimer?.cancel();
      setState(() => _showHeadphoneBanner = true);
      _bannerTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _showHeadphoneBanner = false);
      });
    } else {
      setState(() => _showHeadphoneBanner = false);
    }
  }

  void _showLanguagePicker({required bool isSource}) {
    if (isSource && (_service.isListening || _service.isPaused || _service.isStarting)) return;
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  context.uiText(isSource ? 'Chọn ngôn ngữ nói (Gốc)' : 'Chọn ngôn ngữ dịch (Đích)'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  children: _supportedLanguages.entries.map((entry) {
                    final selected = isSource
                        ? _service.sourceLanguage == entry.key
                        : _service.targetLanguage == entry.key;
                    // Đánh dấu ngôn ngữ CHƯA có model offline khi engine
                    // đang là Sherpa (CABIN-ASR-002: không dẫn user vào ngõ cụt).
                    final offlineNote = isSource &&
                            _service.sttEngineType ==
                                CabinSttEngineType.sherpaOffline
                        ? _offlineModelNoteFor(entry.key)
                        : null;
                    final unavailableOffline = offlineNote != null;

                    return ListTile(
                      leading: Icon(
                        selected ? Icons.check_circle : Icons.circle_outlined,
                        color: selected ? AppColors.success : Colors.grey,
                      ),
                      title: Text(
                        entry.value,
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: offlineNote == null
                          ? null
                          : Text(
                              context.uiText(offlineNote),
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 11,
                              ),
                            ),
                      trailing: Text(
                        entry.key.toUpperCase(),
                        style: TextStyle(
                          color: unavailableOffline
                              ? Colors.orangeAccent
                              : Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () async {
                        Navigator.pop(ctx);
                        if (isSource) {
                          _service.setSourceLanguage(entry.key);
                          if (_service.sttEngineType ==
                              CabinSttEngineType.sherpaOffline) {
                            try {
                              await _modelManager.ensureFresh();
                            } catch (_) {}
                            final selection = AsrModelRouter.resolve(
                              entry.key,
                              isInstalled: _modelManager.isAsrProfileInstalled,
                            );
                            if (!selection.isReady && mounted) {
                              await _showMissingModelDialog(selection);
                            }
                          }
                        } else {
                          _service.setTargetLanguage(entry.key);
                        }
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Ghi chú cho dropdown ngôn ngữ nguồn khi engine Offline:
  /// `null` = đã có model, ngược lại là message hiển thị.
  String? _offlineModelNoteFor(String language) {
    final profile = AsrModelRouter.profileForLanguage(language);
    if (profile == null) {
      return 'Chưa hỗ trợ offline — chỉ Engine Hệ thống';
    }
    if (!_asrInfo.isReady(profile.id)) {
      // PARAKEET-002: nêu ĐÚNG tên model cần tải (Zipformer hay Parakeet) —
      // bản cũ luôn nói "Zipformer" nên user đi tìm sai model.
      return profile.isMultilingual
          ? 'Chưa cài model Parakeet (đa ngữ) — mở Quản lý Model AI'
          : 'Chưa cài model Zipformer — mở Quản lý Model AI';
    }
    return null;
  }

  Future<void> _confirmClearVisibleTranscript() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Xóa khỏi màn hình?')),
        content: Text(dialogContext.uiText(
          'Thao tác này chỉ xóa transcript khỏi màn hình hiện tại. Phiên đã lưu và bản ghi âm không bị xóa.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.uiText('Hủy')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.uiText('Xóa khỏi màn hình')),
          ),
        ],
      ),
    );
    if (shouldClear == true && mounted) {
      _service.clearHistory();
      HapticFeedback.lightImpact();
    }
  }

  /// Có gì trên màn hình không (caption đã chốt HOẶC câu đang nhận dở).
  bool get _hasVisibleTranscript =>
      _service.history.isNotEmpty || _service.activeCaption != null;

  /// CABIN-SESSION-RESET-001 (THƯ-48) — «Phiên mới» nhìn thấy được.
  ///
  /// Hiện trạng chủ: dừng phiên xong chữ cũ vẫn treo, HUB chỉ có "Xóa khỏi màn
  /// hình" trong menu ba chấm ⇒ người dùng không tìm ra và không tin là đã sửa.
  /// Ở đây có nút riêng, luôn giải thích trước khi dọn và KHÔNG âm thầm xóa.
  ///
  /// HUB mục 1+2 (rà `30ea283`) + round 4 (rà `572e4875`): thứ tự thao tác nằm
  /// trong [CabinNewSessionRunner] (logic thuần, test hành vi bằng fake được);
  /// chỗ này chỉ là adapter nối runner với service/widget. Hai bất cập round 4
  /// đã vá:
  ///   • **Hủy ⇒ return trước mọi stop/lưu/quyền/start** — bản cũ dừng phiên rồi
  ///     mới abort, tức bấm Hủy vẫn giết phiên đang thu âm;
  ///   • `discarded` phải là **Bỏ có chứng cứ theo đúng session id**
  ///     ([_saveOutcomes]) chứ không suy ra từ "đĩa không có record".
  /// Đã lưu / còn `unsaved` trên đĩa / Bỏ có chứng cứ (kèm «Bắt đầu ngay») ⇒ dọn +
  /// start. Dừng luôn đi qua `stopCabin()` (flush câu đang nhận + drain hàng đợi
  /// dịch theo CABIN-FLUSH-001 ⇒ không mất câu cuối).
  Future<bool> _confirmStartNewSession() => _newSessionRun.runOnce(() async {
    final live =
        _service.isListening || _service.isPaused || _service.isStarting;
    final hasContent =
        _hasVisibleTranscript || _service.pendingSession != null;
    // Chụp ĐỊNH DANH phiên đang ghi TRƯỚC khi dừng: đây là thứ sẽ được đối
    // chiếu trên đĩa, không phụ thuộc ai lấy mất `_pendingSession` (listener có
    // thể đã mở sheet trước khi tới đây).
    final closing = _service.sessionRecorder?.session;
    final result = await CabinNewSessionRunner.run(
      live: live,
      hasVisibleContent: hasContent,
      askChoice: _askNewSessionChoice,
      stopRecording: () async {
        await _service.stopCabin();
      },
      runSaveFlow: () async => await _checkPendingSession(),
      readEvidence: (flowOutcome) async =>
          await _saveEvidenceFor(closing, flowOutcome),
      captionsBackedOnDisk: () => _service.visibleContentBacked,
      stillMounted: () => mounted,
      ensurePermission: _ensureOverlayPermission,
      startNewSession: () async => await _service.startCabin(),
      onKeepContent: () {
        // Chưa có bằng chứng lưu ⇒ giữ màn hình, giữ khả năng lưu lại.
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context
                .uiText('Chưa lưu được — giữ nguyên nội dung trên màn hình.')),
            duration: const Duration(seconds: 3),
          ),
        );
      },
      onStarted: () {
        if (!mounted) return;
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiText('Đã bắt đầu phiên mới')),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
    return result == CabinNewSessionResult.started;
  });

  /// Bằng chứng **đọc từ đĩa** cho ĐÚNG phiên vừa đóng, ghép với kết quả luồng lưu
  /// ghi theo session id ([_saveOutcomes]). Round 4 (HUB mục 2): đĩa không có
  /// record **không** được suy ra là "user đã Bỏ phiên" — thiếu record còn xảy ra
  /// khi phiên chưa kịp ghi, khi `save` trả null bị tầng dưới che, hoặc khi listener
  /// chạy sheet cho MỘT PHIÊN KHÁC. Không có record + không có xác nhận Bỏ cho đúng
  /// id ⇒ `none` (hoặc `failed`), tức [CabinNewSessionFlow.decide] giữ nội dung.
  Future<CabinSaveOutcome> _saveEvidenceFor(
    CabinSession? closing,
    CabinSaveOutcome flowOutcome,
  ) async {
    final backed = _service.visibleContentBacked;
    if (closing == null) {
      return CabinSaveEvidence.from(
        hasClosingSession: false,
        disk: CabinDiskRecord.absent,
        provenPerSession: null,
        flowOutcome: flowOutcome,
        captionsBackedOnDisk: backed,
      );
    }
    // Chỉ tin kết quả Bỏ/lưu khi nó thuộc ĐÚNG session đang xét — listener cạnh
    // tranh có thể đã chạy sheet cho phiên khác.
    final proven = _saveOutcomes[closing.id];
    CabinDiskRecord disk;
    try {
      final onDisk = await CabinSessionStore.instance.list();
      final match = onDisk.where((s) => s.id == closing.id);
      disk = match.isEmpty
          ? CabinDiskRecord.absent
          : switch (match.first.status) {
              CabinSessionStatus.saved => CabinDiskRecord.saved,
              CabinSessionStatus.unsaved => CabinDiskRecord.stillUnsaved,
              // Chưa đóng thật ⇒ chưa có bản ổn định trên đĩa.
              CabinSessionStatus.recording => CabinDiskRecord.notClosed,
            };
    } catch (_) {
      disk = CabinDiskRecord.unreadable;
    }
    return CabinSaveEvidence.from(
      hasClosingSession: true,
      disk: disk,
      provenPerSession: proven,
      flowOutcome: flowOutcome,
      captionsBackedOnDisk: backed,
    );
  }

  Future<CabinNewSessionChoice?> _askNewSessionChoice() {
    return showDialog<CabinNewSessionChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Bắt đầu phiên mới?')),
        content: Text(dialogContext.uiText(
          'Chữ trên màn hình sẽ được dọn. Nội dung đã lưu và bản ghi âm không bị xóa; nếu phiên chưa lưu, hãy chọn "Lưu trước".',
        )),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, CabinNewSessionChoice.cancel),
            child: Text(dialogContext.uiText('Hủy')),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, CabinNewSessionChoice.startNow),
            child: Text(dialogContext.uiText('Bắt đầu ngay')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, CabinNewSessionChoice.saveFirst),
            child: Text(dialogContext.uiText('Lưu trước')),
          ),
        ],
      ),
    );
  }

  void _copyAllTranscript() {
    if (_service.history.isEmpty) return;
    final buffer = StringBuffer();
    for (final c in _service.history) {
      buffer.writeln('[${c.sourceLang.toUpperCase()}] ${c.sourceText}');
      buffer.writeln('[${c.targetLang.toUpperCase()}] ${c.translatedText}');
      buffer.writeln('');
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Đã sao chép toàn bộ nội dung dịch cabin vào bộ nhớ tạm!')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // GLASS-SYNC-001: phiên Cabin trực tiếp cũng theo công tắc gương.
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      backgroundColor: glassOn ? Colors.transparent : const Color(0xFF0A0E21),
      appBar: AppBar(
        backgroundColor: glassOn
            ? Colors.transparent
            : const Color(0xFF141A32),
        flexibleSpace: glassOn
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.interpreter_mode_rounded, color: AppColors.success, size: 22),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.uiText('Dịch Live Cabin'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: MediaQuery.sizeOf(context).width < 400 ? 15 : 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        actions: [
          _buildRecIndicator(),
          // CABIN-SESSION-RESET-001 (THƯ-48): cơ chế bắt đầu phiên mới phải NHÌN
          // THẤY, không nằm sau menu ba chấm. Tắt khi màn hình đã trống và không
          // đang ghi — bấm lúc đó chẳng có gì để dọn.
          IconButton(
            tooltip: context.uiText('Phiên mới'),
            icon: const Icon(Icons.note_add_rounded, size: 20),
            onPressed: !_startingNewSession &&
                    (_service.isListening || _service.isPaused ||
                        _service.isStarting || _hasVisibleTranscript)
                ? () => unawaited(_confirmStartNewSession())
                : null,
          ),
          IconButton(
            tooltip: context.uiText('Cài đặt lưu phiên'),
            icon: const Icon(Icons.save_alt_rounded, size: 20),
            onPressed: () => showCabinSaveSettingsSheet(context),
          ),
          if (MediaQuery.sizeOf(context).width >= 400)
            IconButton(
              tooltip: context.uiText('Phiên đã lưu'),
              icon: const Icon(Icons.folder_open_rounded, size: 20),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CabinSessionsScreen()),
              ),
            ),
          PopupMenuButton<_CabinOverflowAction>(
            tooltip: context.uiText('Thêm tùy chọn'),
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (action) {
              switch (action) {
                case _CabinOverflowAction.newSession:
                  unawaited(_confirmStartNewSession());
                  break;
                case _CabinOverflowAction.savedSessions:
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CabinSessionsScreen()),
                  );
                  break;
                case _CabinOverflowAction.copyTranscript:
                  _copyAllTranscript();
                  break;
                case _CabinOverflowAction.clearVisibleTranscript:
                  unawaited(_confirmClearVisibleTranscript());
                  break;
              }
            },
            itemBuilder: (menuContext) => [
              PopupMenuItem(
                value: _CabinOverflowAction.newSession,
                enabled: !_startingNewSession,
                child: Text(menuContext.uiText('Phiên mới')),
              ),
              if (MediaQuery.sizeOf(context).width < 400)
                PopupMenuItem(
                  value: _CabinOverflowAction.savedSessions,
                  child: Text(menuContext.uiText('Phiên đã lưu')),
                ),
              PopupMenuItem(
                value: _CabinOverflowAction.copyTranscript,
                enabled: _service.history.isNotEmpty,
                child: Text(menuContext.uiText('Sao chép văn bản')),
              ),
              PopupMenuItem(
                value: _CabinOverflowAction.clearVisibleTranscript,
                enabled: _hasVisibleTranscript,
                child: Text(menuContext.uiText('Xóa khỏi màn hình')),
              ),
            ],
          ),
        ],
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: SafeArea(
          child: Column(
            children: [
              // Setup keeps the complete configuration visible. During capture,
              // collapse it to a compact summary and put advanced controls in a sheet.
              if (_service.isListening || _service.isPaused || _service.isStarting)
                _buildLiveSessionSummary()
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
                  child: SingleChildScrollView(child: _buildLanguageAndModeBar()),
                ),

              // Headphone Warning Banner
              if (_showHeadphoneBanner) _buildHeadphoneReminder(),

              // CABIN-BG-EXIT-001 — phiên trước dừng vì thoát app (giải thích
              // tử tế, đặt TRÊN error banner vì 2 thứ có thể cùng xuất hiện).
              if (_bgExitNotice) _buildBackgroundExitBanner(),

              // Error banner if any
              if (_service.lastError != null) _buildErrorBanner(),

              // Main Visualizer & Transcript Area
              Expanded(
                child: _buildMainContent(),
              ),

              // Bottom Control Toolbar
              _buildBottomControlBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiveSessionSummary() {
    final sourceName = _supportedLanguages[_service.sourceLanguage] ??
        _service.sourceLanguage.toUpperCase();
    final targetName = _supportedLanguages[_service.targetLanguage] ??
        _service.targetLanguage.toUpperCase();
    final audioSourceLabel = _service.audioSource == CabinAudioSource.microphone
        ? 'Micro'
        : 'Âm thanh hệ thống';
    final statusLabel = _service.isPaused
        ? context.uiText('Tạm dừng')
        : _service.isStarting
            ? context.uiText('Đang khởi động')
            : context.uiText('Đang nghe');

    Widget languagePair() => Row(
          children: [
            Flexible(
              child: Text(
                '$sourceName (${_service.sourceLanguage.toUpperCase()})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.arrow_forward_rounded,
                  size: 15, color: Colors.white54),
            ),
            Flexible(
              child: Text(
                '$targetName (${_service.targetLanguage.toUpperCase()})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );

    final status = Semantics(
      liveRegion: true,
      label: statusLabel,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _service.isPaused ? Icons.pause_circle_outline_rounded : Icons.circle,
            color: _service.isPaused ? AppColors.warning : AppColors.success,
            size: 12,
          ),
          const SizedBox(width: 6),
          Text(
            statusLabel,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
    final source = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          _service.audioSource == CabinAudioSource.microphone
              ? Icons.mic_none_rounded
              : Icons.graphic_eq_rounded,
          size: 15,
          color: AppColors.success,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            context.uiText(audioSourceLabel),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ),
      ],
    );
    final settingsAction = IconButton(
      tooltip: context.uiText('Cài đặt phiên'),
      onPressed: _showSessionSettings,
      icon: const Icon(Icons.tune_rounded),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 480;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, compact ? 8 : 10, 12, compact ? 8 : 10),
          decoration: const BoxDecoration(
            color: Color(0xFF141A32),
            border: Border(bottom: BorderSide(color: Colors.white10)),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: languagePair()),
                        const SizedBox(width: 4),
                        settingsAction,
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        status,
                        const SizedBox(width: 12),
                        Expanded(child: source),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    status,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [languagePair(), const SizedBox(height: 4), source],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showSessionSettings,
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(context.uiText('Cài đặt phiên')),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  void _showSessionSettings() {
    showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        sheetContext.uiText('Cài đặt phiên'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: sheetContext.uiText('Đóng'),
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: _buildLanguageAndModeBar(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageAndModeBar() {
    final srcName = _supportedLanguages[_service.sourceLanguage] ?? _service.sourceLanguage.toUpperCase();
    final tgtName = _supportedLanguages[_service.targetLanguage] ?? _service.targetLanguage.toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF141A32),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Source Lang Button
              Expanded(
                child: InkWell(
                  onTap: _service.isListening || _service.isPaused || _service.isStarting
                      ? null : () => _showLanguagePicker(isSource: true),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2847),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            srcName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 18),
                      ],
                    ),
                  ),
                ),
              ),

              // Swap Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: IconButton(
                  icon: Icon(Icons.swap_horiz_rounded, color: AppColors.success),
                  onPressed: _service.isListening || _service.isPaused || _service.isStarting
                      ? null : () {
                    HapticFeedback.selectionClick();
                    _service.swapLanguages();
                  },
                ),
              ),

              // Target Lang Button
              Expanded(
                child: InkWell(
                  onTap: () => _showLanguagePicker(isSource: false),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2847),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            tgtName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Display Mode Segmented Control
          Row(
            children: [
              _buildModeChip(context.uiText('Từ cuối'), CabinDisplayMode.oneWord),
              const SizedBox(width: 8),
              _buildModeChip(context.uiText('Phụ đề'), CabinDisplayMode.oneLine),
              const SizedBox(width: 8),
              _buildModeChip(context.uiText('Bản chép lời'), CabinDisplayMode.fullTranscript),
            ],
          ),
          const SizedBox(height: 8),

          if (_service.supportsSystemAudio) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(context.uiText('Micro')),
                  selected: _service.audioSource == CabinAudioSource.microphone,
                  onSelected: _service.isListening || _service.isPaused || _service.isStarting
                      ? null : (_) => _chooseAudioSource(CabinAudioSource.microphone),
                ),
                ChoiceChip(
                  label: Text(context.uiText('Âm thanh hệ thống')),
                  selected: _service.audioSource == CabinAudioSource.systemAudio,
                  onSelected: _service.isListening || _service.isPaused || _service.isStarting
                      ? null : (_) => _chooseAudioSource(CabinAudioSource.systemAudio),
                ),
                FilterChip(
                    label: Text(context.uiText('Bong bóng toàn hệ thống')),
                    selected: _service.systemOverlay,
                    onSelected: _service.isListening || _service.isPaused || _service.isStarting
                        ? null : _service.setSystemOverlay,
                  ),
              ],
            ),
            if (_service.audioSource == CabinAudioSource.systemAudio)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  context.uiText('Một số ứng dụng có thể chặn thu âm. Khi đọc bản dịch, nhận diện và ghi âm nguồn tạm dừng.'),
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            // CABIN-BG-EXIT-001 — kỳ vọng "chạy ngầm khi thoát app": giải
            // thích giới hạn Android ngay tại chỗ chọn bong bóng, kèm mẹo.
            if (_service.supportsSystemAudio && _service.systemOverlay)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text(
                  context.uiText(
                    'Bong bóng vẫn chạy khi bạn thu nhỏ app hoặc sang ứng dụng khác. '
                    'Vuốt tắt app khỏi đa nhiệm sẽ dừng phiên (giới hạn Android) — '
                    'bản ghi vẫn được lưu và app sẽ nhắc lưu ở lần mở sau.',
                  ),
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ),
            const SizedBox(height: 8),
          ],

          // STT Engine Switcher (System vs Offline Sherpa Zipformer) + Dịch Engine
          Row(
            children: [
              _buildEngineChip('Hệ thống', CabinSttEngineType.system, Icons.phone_android_rounded),
              const SizedBox(width: 8),
              _buildEngineChip('Offline (sherpa)', CabinSttEngineType.sherpaOffline, Icons.offline_bolt_rounded),
              const SizedBox(width: 8),
              _buildTranslationEngineButton(),
            ],
          ),
        ],
      ),
    );
  }

  /// Chọn engine mic. Engine Offline cần model cho ngôn ngữ nguồn — thiếu thì
  /// báo RÕ + dẫn đường (Quản lý Model AI) hoặc hỏi xác nhận fallback.
  Future<void> _handleEngineTap(CabinSttEngineType type) async {
    HapticFeedback.selectionClick();
    if (type == CabinSttEngineType.sherpaOffline) {
      try {
        await _modelManager.ensureFresh();
      } catch (_) {}
      final language = _service.sourceLanguage;
      final selection = AsrModelRouter.resolve(
        language,
        isInstalled: _modelManager.isAsrProfileInstalled,
      );
      if (!selection.isReady && mounted) {
        await _showMissingModelDialog(selection);
      }
    }
    await _service.setSttEngineType(type);
  }

  /// Tiêu đề dialog thiếu model — nêu ĐÚNG họ model cần tải (Zipformer hay
  /// Parakeet), thay vì luôn nói "Zipformer" như bản cũ (PARAKEET-002).
  String _missingModelTitle(AsrModelSelection selection) {
    final language = selection.requestedLanguage.toUpperCase();
    final profile = selection.profile;
    return profile != null && profile.isMultilingual
        ? 'Chưa cài model Parakeet cho $language'
        : 'Chưa cài model Zipformer cho $language';
  }

  /// Dialog thiếu model Zipformer: mở Quản lý Model AI, hoặc xác nhận dùng
  /// ngôn ngữ đã cài (KHÔNG tự đổi sau lưng user).
  Future<void> _showMissingModelDialog(AsrModelSelection selection) async {
    final fallback = selection.fallbackLanguage;
    final language = selection.requestedLanguage.toUpperCase();
    final languageNote = fallback?.toUpperCase() ?? '';
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          dialogContext.uiText(
            selection.issue == AsrModelIssue.noProfileForLanguage
                ? 'Chưa hỗ trợ nhận diện offline cho $language'
                : _missingModelTitle(selection),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dialogContext.uiText(
                selection.issue == AsrModelIssue.noProfileForLanguage
                    // PARAKEET-002: nói rõ Parakeet phủ 25 ngôn ngữ châu Âu —
                    // bản cũ chỉ nói VI/EN nên user tưởng import Parakeet vô ích.
                    ? 'Offline chỉ có Tiếng Việt, English (streaming) và Parakeet (25 ngôn ngữ châu Âu). Hãy chọn ngôn ngữ trong danh sách đó hoặc dùng Engine "Hệ thống".'
                    : 'Cabin chỉ nhận diện $language khi model đã có trên máy. Thiếu model, app KHÔNG tự nhận $language bằng model ngôn ngữ khác.',
              ),
            ),
            if (fallback != null) ...[
              const SizedBox(height: 8),
              Text(
                dialogContext.uiText(
                  'Máy đang có $languageNote — cần bạn xác nhận mới dùng thay.',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'manage'),
            child: Text(dialogContext.uiText('Quản lý Model AI')),
          ),
          if (fallback != null)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'fallback'),
              child: Text(
                dialogContext.uiText('Dùng ${fallback.toUpperCase()} (đã cài)'),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, null),
            child: Text(dialogContext.uiText('Để sau')),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (choice == 'manage') {
      await _openModelManager();
    } else if (choice == 'fallback') {
      await _service.confirmFallbackToInstalledLanguage();
    }
  }

  Future<void> _openModelManager() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SttModelSettingsScreen()),
    );
    // Về từ màn quản lý model → state có thể vừa đổi (import/tải xong).
    try {
      await _modelManager.ensureFresh();
    } catch (_) {}
    _service.clearModelBlocker();
    if (mounted) setState(() => _asrInfo = _modelManager.asrInfo);
  }

  Widget _buildTranslationEngineButton() {
    final transService = TranslationService();
    final pref = transService.offlineEnginePref;
    final isOfflineOnly = transService.offlineOnly;
    final label = isOfflineOnly
        ? 'Dịch: ${pref == HyMtOfflinePreference.hymt ? "Hy-MT" : pref == HyMtOfflinePreference.mlkit ? "ML Kit" : "Offline"}'
        : 'Dịch: Online';

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        showAppGlassModalSheet(
          context: context,
          backgroundColor: AppSurfaceTone.modal,
          isScrollControlled: true,
          useSafeArea: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => SafeArea(
            top: false,
            child: TranslationEngineSettingsSheet(
              service: transService,
              accentColor: AppColors.success,
            ),
          ),
        ).then((_) {
          if (mounted) setState(() {});
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.success.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 14,
              color: AppColors.success,
            ),
            const SizedBox(width: 4),
            Text(
              context.uiText(label),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.success,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEngineChip(String label, CabinSttEngineType type, IconData icon) {
    final isSelected = _service.sttEngineType == type;
    return Expanded(
      child: InkWell(
        onTap: _service.isListening || _service.isPaused || _service.isStarting ||
                (_service.audioSource == CabinAudioSource.systemAudio && type == CabinSttEngineType.system)
            ? null : () => _handleEngineTap(type),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? TabPalette.listen.color.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? TabPalette.listen.color.withValues(alpha: 0.7)
                  : Colors.white10,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? const Color(0xFF9E95FF) : Colors.white60,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  context.uiText(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? const Color(0xFF9E95FF) : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeChip(String label, CabinDisplayMode mode) {
    final isSelected = _service.displayMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          _service.setDisplayMode(mode);
        },
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.success.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.success.withValues(alpha: 0.6) : Colors.white10,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? AppColors.success : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeadphoneReminder() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF2E1C0C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.headphones_rounded, color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.uiText(_service.audioSource == CabinAudioSource.systemAudio
                  ? 'Một số ứng dụng có thể chặn thu âm. Khi đọc bản dịch, nhận diện và ghi âm nguồn tạm dừng.'
                  : 'Khuyên dùng tai nghe khi bật phát âm để tránh tiếng dịch lọt ngược vào micro!'),
              style: const TextStyle(color: AppColors.warning, fontSize: 11, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  /// CABIN-BG-EXIT-001 — banner giải thích phiên dừng khi THOÁT app.
  Widget _buildBackgroundExitBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Colors.lightBlueAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText(
                'Phiên trước đã dừng khi bạn thoát app — Android ngắt tiến trình '
                'nên không thu âm tiếp được. Bản ghi & transcript đã được lưu; '
                'nhấn Bắt đầu để chạy lại. Khi chỉ thu nhỏ app thì phiên vẫn chạy bình thường.',
              ),
              style: const TextStyle(
                  color: Colors.lightBlueAccent, fontSize: 12),
            ),
          ),
          InkWell(
            onTap: () => setState(() => _bgExitNotice = false),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 0, 0),
              child: Icon(Icons.close_rounded,
                  color: Colors.lightBlueAccent, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorBannerText(),
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
          if (_service.hasModelBlocker)
            TextButton(
              onPressed: _openModelManager,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 28),
              ),
              child: Text(
                context.uiText('Mở Quản lý Model AI'),
                style: const TextStyle(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  /// Message lỗi đã bản địa hoá: ưu tiên mô tả trạng thái THIẾU MODEL
  /// (có dẫn đường), còn lại hiện lỗi kỹ thuật từ service.
  String _errorBannerText() {
    if (_service.hasModelBlocker) {
      final language = (_service.missingModelLanguage ?? '').toUpperCase();
      final fallback = _service.suggestedFallbackLanguage?.toUpperCase();
      if (!_service.missingModelHasOfflineProfile) {
        return context.uiText(
          'App chưa hỗ trợ nhận diện offline cho $language — chọn Tiếng Việt/English hoặc dùng Engine "Hệ thống".',
        );
      }
      // PARAKEET-002: tiêu đề đúng họ model (Parakeet đa ngữ vs Zipformer).
      final modelName =
          _service.missingModelIsMultilingual ? 'Parakeet' : 'Zipformer';
      final base = context.uiText(
        'Chưa cài model $modelName cho $language. Mở Quản lý Model AI để tải/import.',
      );
      if (fallback == null) return base;
      return '$base ${context.uiText('Hoặc dùng $fallback (đã cài) sau khi xác nhận.')}';
    }
    if (_service.lastError == cabinStorageWarning) return context.uiText(cabinStorageWarning);
    if (_service.lastError == 'Không thể điều khiển bong bóng. Hãy kiểm tra quyền và thử lại.') {
      return context.uiText('Không thể điều khiển bong bóng. Hãy kiểm tra quyền và thử lại.');
    }
    if (_service.audioSource == CabinAudioSource.systemAudio && _service.lastError != null) {
      if (_service.lastError == 'Cần cấp quyền micro để thu âm thanh hệ thống') {
        return context.uiText('Cần cấp quyền micro để thu âm thanh hệ thống');
      }
      return context.uiText('Không thu được âm thanh hệ thống');
    }
    return _service.lastError ?? '';
  }

  Widget _buildMainContent() {
    if (_service.displayMode == CabinDisplayMode.oneWord) {
      return _buildOneWordView();
    }
    if (_service.displayMode == CabinDisplayMode.oneLine) {
      return _buildOneLineView();
    }
    return _buildFullTranscriptView();
  }

  Widget _buildOneWordView() {
    final active = _service.activeCaption;
    final lastWord = active?.sourceText.split(RegExp(r'\s+')).lastWhere((w) => w.isNotEmpty, orElse: () => '') ?? '...';
    final translated = active?.translatedText ?? '';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_service.isListening)
              FadeTransition(
                opacity: Tween(begin: 0.4, end: 1.0).animate(_pulseController),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.mic, color: AppColors.success, size: 16),
                      const SizedBox(width: 6),
                      Text(context.uiText('Đang nghe trực tiếp...'), style: const TextStyle(color: AppColors.success, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 30),
            Text(
              lastWord.isNotEmpty ? lastWord : '...',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 42,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 16),
            if (translated.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF141A32),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                ),
                child: Text(
                  translated,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOneLineView() {
    final active = _service.activeCaption;

    return SingleChildScrollView(
      child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Original Speech Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF141A32),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _service.isListening
                    ? TabPalette.listen.color.withValues(alpha: 0.6)
                    : Colors.white12,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.record_voice_over_rounded, color: TabPalette.listen.color, size: 18),
                        const SizedBox(width: 6),
                      Text(
                        '${context.uiText('GỐC')} (${_service.sourceLanguage.toUpperCase()})',
                        style: TextStyle(color: TabPalette.listen.color, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ],
                  ),
                  if (_service.isListening)
                    FadeTransition(
                      opacity: Tween(begin: 0.3, end: 1.0).animate(_pulseController),
                      child: const Row(
                        children: [
                          Icon(Icons.circle, color: AppColors.success, size: 8),
                          SizedBox(width: 4),
                          Text('Live', style: TextStyle(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                active?.sourceText.isNotEmpty == true
                    ? active!.sourceText
                    : context.uiText(_service.audioSource == CabinAudioSource.systemAudio
                        ? 'Phát âm thanh trên thiết bị để bắt đầu dịch...'
                        : 'Nói vào microphone để bắt đầu dịch cabin...'),
                style: TextStyle(
                  color: active?.sourceText.isNotEmpty == true ? Colors.white : Colors.white38,
                  fontSize: 18,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Translated Output Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF13222E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.success.withValues(alpha: 0.4),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.translate_rounded, color: AppColors.success, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        '${context.uiText('BẢN DỊCH')} (${_service.targetLanguage.toUpperCase()})',
                        style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ],
                  ),
                  if (active?.translatedText.isNotEmpty == true)
                    IconButton(
                      icon: Icon(Icons.volume_up_rounded, color: AppColors.success, size: 20),
                      onPressed: () => _service.replayCaption(active!),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                active?.translatedText.isNotEmpty == true
                    ? active!.translatedText
                    : context.uiText('Bản dịch thời gian thực sẽ hiển thị tại đây...'),
                style: TextStyle(
                  color: active?.translatedText.isNotEmpty == true
                      ? const Color(0xFFE8F5E9)
                      : Colors.white30,
                  fontSize: 19,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildFullTranscriptView() {
    if (_service.history.isEmpty && _service.activeCaption == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.mic_none_rounded, size: 64, color: Colors.white.withValues(alpha: 0.15)),
            const SizedBox(height: 16),
            Text(
              context.uiText(_service.audioSource == CabinAudioSource.systemAudio
                  ? 'Phát âm thanh trên thiết bị để bắt đầu dịch...'
                  : 'Chưa có dữ liệu hội thoại.\nBấm nút Micro để bắt đầu phiên dịch cabin.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white38, fontSize: 14, height: 1.5),
            ),
          ],
        ),
      );
    }

    final items = [..._service.history];
    if (_service.activeCaption != null && !_service.activeCaption!.isFinal) {
      items.add(_service.activeCaption!);
    }

    final compact = MediaQuery.sizeOf(context).width < 480;
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 8 : 12,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final caption = items[index];
        return _buildTranscriptCard(caption, index);
      },
    );
  }

  Future<void> _editCaption(CabinCaption caption) async {
    final source = TextEditingController(text: caption.sourceText);
    final target = TextEditingController(text: caption.translatedText);
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.uiText('Chỉnh sửa')),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: source, maxLines: null,
                decoration: InputDecoration(labelText: ctx.uiText('Câu gốc'))),
            TextField(controller: target, maxLines: null,
                decoration: InputDecoration(labelText: ctx.uiText('Bản dịch'))),
          ],
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.uiText('Huỷ'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, (source.text, target.text)),
              child: Text(ctx.uiText('Lưu'))),
        ],
      ),
    );
    source.dispose();
    target.dispose();
    if (result == null || !mounted) return;
    await _mutateCaption(caption.id,
        sourceText: result.$1, translatedText: result.$2);
  }

  Future<void> _mutateCaption(String id, {
    String? sourceText,
    String? translatedText,
    bool delete = false,
  }) async {
    var ok = false;
    try {
      ok = await _service.mutateCaption(id, sourceText: sourceText,
          translatedText: translatedText, delete: delete);
    } catch (error) {
      debugPrint('Cabin caption update: $error');
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Lỗi'))),
      );
    }
  }

  void _copyCaption(CabinCaption caption) {
    Clipboard.setData(
      ClipboardData(text: '${caption.sourceText}\n${caption.translatedText}'),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText('Đã chép câu dịch!')),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Widget _buildTranscriptCard(CabinCaption caption, int index) {
    // CABIN-STAGE-001 (port từ nhánh c26 `fb3c1261`): badge giai đoạn xử lý.
    // Đây là "cơ chế xác nhận" owner thấy chuyên nghiệp hơn: nhìn 1 cái là biết
    // câu đang ĐANG NHẬN (partial) / ĐÃ CHỐT (final, chưa có bản dịch) /
    // ĐÃ DỊCH — thay vì chỉ phân biệt bằng màu viền mờ.
    final stageLabel = caption.translatedText.trim().isNotEmpty
        ? context.uiText('ĐÃ DỊCH')
        : caption.isFinal
            ? context.uiText('ĐÃ CHỐT')
            : context.uiText('ĐANG NHẬN');
    final stageColor = caption.translatedText.trim().isNotEmpty
        ? AppColors.success
        : caption.isFinal
            ? const Color(0xFF64B5F6)
            : AppColors.warning;
    final compact = MediaQuery.sizeOf(context).width < 480;

    return Container(
      margin: EdgeInsets.only(bottom: compact ? 8 : 12),
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFF141A32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: caption.isFinal ? Colors.white10 : AppColors.success.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: stageColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: stageColor.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        stageLabel,
                        style: TextStyle(
                          color: stageColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      context.uiText('#${index + 1} · ${_fmtTime(caption.timestamp)}'),
                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (compact)
                PopupMenuButton<String>(
                  tooltip: context.uiText('Thêm tùy chọn'),
                  icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        unawaited(_editCaption(caption));
                        break;
                      case 'delete':
                        unawaited(_mutateCaption(caption.id, delete: true));
                        break;
                      case 'replay':
                        unawaited(
                          _service.replayCaption(caption).then<void>((_) {}),
                        );
                        break;
                      case 'copy':
                        _copyCaption(caption);
                        break;
                    }
                  },
                  itemBuilder: (menuContext) => [
                    if (caption.isFinal)
                      PopupMenuItem(value: 'edit', child: Text(menuContext.uiText('Chỉnh sửa'))),
                    if (caption.isFinal)
                      PopupMenuItem(value: 'delete', child: Text(menuContext.uiText('Xoá'))),
                    if (caption.translatedText.isNotEmpty)
                      PopupMenuItem(value: 'replay', child: Text(menuContext.uiText('Nghe lại'))),
                    PopupMenuItem(value: 'copy', child: Text(menuContext.uiText('Sao chép văn bản'))),
                  ],
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (caption.isFinal) ...[
                      IconButton(
                        tooltip: context.uiText('Chỉnh sửa'),
                        icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.grey),
                        onPressed: () => _editCaption(caption),
                      ),
                      IconButton(
                        tooltip: context.uiText('Xoá'),
                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.grey),
                        onPressed: () => _mutateCaption(caption.id, delete: true),
                      ),
                    ],
                    if (caption.translatedText.isNotEmpty)
                      IconButton(
                        tooltip: context.uiText('Nghe lại'),
                        icon: Icon(Icons.volume_up_rounded, size: 16, color: AppColors.success),
                        onPressed: () => _service.replayCaption(caption),
                      ),
                    IconButton(
                      tooltip: context.uiText('Sao chép văn bản'),
                      icon: const Icon(Icons.copy_rounded, size: 15, color: Colors.grey),
                      onPressed: () => _copyCaption(caption),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          CabinExpandableCaptionText(
            key: ValueKey(caption.id),
            text: caption.sourceText,
            secondaryText: caption.translatedText.isNotEmpty
                ? caption.translatedText
                : null,
            compact: MediaQuery.sizeOf(context).width < 480,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
            secondaryStyle: const TextStyle(
              color: AppColors.success,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControlBar() {
    final controls = CabinControlState.from(
      state: _service.state,
      isStarting: _service.isStarting,
    );
    final isListening = _service.isListening;
    final isPaused = controls.isPaused;
    final isStarting = controls.primaryAction == CabinPrimaryAction.disabled;
    final primaryLabel = context.uiText(
      isStarting
          ? 'Đang khởi động'
          : controls.primaryAction == CabinPrimaryAction.stop
              ? 'Dừng phiên'
              : 'Bắt đầu',
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        color: Color(0xFF141A32),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Dubbing Switch (Phát âm bản dịch)
          InkWell(
            onTap: _toggleDubbing,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _service.isDubbingEnabled
                    ? AppColors.success.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _service.isDubbingEnabled ? AppColors.success : Colors.white12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _service.isDubbingEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    color: _service.isDubbingEnabled ? AppColors.success : Colors.grey,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    context.uiText('Đọc dịch'),
                    style: TextStyle(
                      color: _service.isDubbingEnabled ? AppColors.success : Colors.grey,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Primary transport action: Start only when stopped, Stop even while paused.
          Tooltip(
            message: primaryLabel,
            child: Semantics(
              button: true,
              enabled: !isStarting,
              label: primaryLabel,
              child: GestureDetector(
                onTap: isStarting ? null : () async {
                  HapticFeedback.heavyImpact();
                  if (controls.primaryAction == CabinPrimaryAction.stop) {
                    await _service.stopCabin();
                  } else {
                    if (!await _ensureOverlayPermission()) return;
                    await _service.startCabin();
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isStarting
                        ? Colors.white24
                        : controls.primaryAction == CabinPrimaryAction.stop
                            ? AppColors.danger
                            : AppColors.success,
                    boxShadow: isStarting ? const [] : [
                      BoxShadow(
                        color: (controls.primaryAction == CabinPrimaryAction.stop
                            ? AppColors.danger : AppColors.success)
                            .withValues(alpha: 0.4),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    isStarting
                        ? Icons.hourglass_top_rounded
                        : controls.primaryAction == CabinPrimaryAction.stop
                            ? Icons.stop_rounded
                            : (_service.audioSource == CabinAudioSource.systemAudio
                                ? Icons.graphic_eq_rounded : Icons.mic_rounded),
                    color: Colors.black,
                    size: 32,
                  ),
                ),
              ),
            ),
          ),

          // Pause / Resume remains a distinct secondary action.
          IconButton(
            tooltip: context.uiText(isPaused ? 'Tiếp tục nghe' : 'Tạm dừng nghe'),
            icon: Icon(
              isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: isListening || isPaused ? Colors.white : Colors.white30,
              size: 28,
            ),
            onPressed: !_service.isStarting && (isListening || isPaused)
                ? () {
                    HapticFeedback.mediumImpact();
                    _service.togglePause();
                  }
                : null,
          ),
        ],
      ),
    );
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}
