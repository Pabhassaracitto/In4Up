// ignore_for_file: use_build_context_synchronously, deprecated_member_use
// lib/features/translation/translation_toolbar.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' as material;
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:provider/provider.dart';

import '../../core/language/app_language.dart';
import '../../core/language/translation_ui_labels.dart';
import '../../providers/text_provider.dart';
import '../../screens/read_mode/services/playback_controller.dart';
import 'engines/deeplx_endpoint.dart';
import 'engines/deeplx_engine.dart';
import 'engines/hymt_engine.dart';
import 'engines/mlkit_engine.dart';
import 'glossary/glossary_sheet.dart';
import 'mixed_language_8020.dart';
import 'mlkit_pack_catalog.dart';
import 'mlkit_pack_downloads.dart';
import 'role_swap_controls.dart';
import '../iconize/widgets/iconize_toggle_button.dart';
import 'translation_display_mode.dart';
import 'translation_language_picker.dart';
import 'translation_service.dart';
import 'widgets/engine_sheet_section.dart';
import 'widgets/translation_engine_controls.dart';

/// SHELL-GEAR-001: seam log điểm nhấn gear "Cài đặt engine dịch" (ứng viên
/// gear #2 trong card — gear #1 là drawer "Giao diện shell" ở main_shell).
/// `Listener` là raw pointer listener — KHÔNG tham gia gesture arena, KHÔNG
/// đổi hành vi nút (tap mở sheet, giữ hiện tooltip như cũ). Logcat
/// `grep SHELL-GEAR-001` cho biết owner đang giữ đúng gear nào và bao lâu
/// (down→up ≥ 500ms = long-press) để đối chứng hypothesis orphaned Ink
/// trước khi cân nhắc thay InkWell bằng highlight tự vẽ.
void _shellGearPointerLog(String phase) {
  if (kDebugMode) {
    debugPrint('[SHELL-GEAR-001] translation-toolbar-gear: pointer-$phase');
  }
}

class TranslationToolbar extends StatelessWidget {
  final Color primaryColor;

  const TranslationToolbar({
    super.key,
    this.primaryColor = AppColors.jade,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<TextProvider>(
      builder: (context, textProvider, _) => AnimatedBuilder(
        animation: textProvider.translationService,
        builder: (context, _) {
          final isTranslating = textProvider.isTranslating;
          final hasTranslations = textProvider.translatedLineCount > 0;
          final displayMode = textProvider.translationDisplayMode;
          final progress = textProvider.translationProgress;
          // PSRC-238: nguồn HIỆU DỤNG (người dùng chọn, hoặc tự nhận diện).
          final sourceLanguage = textProvider.translationSourceLanguage;
          final targetLanguage = textProvider.translationTargetLanguage;
          final sameLanguage = textProvider.translationPairUsesSameLanguage;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              border: Border(
                bottom: BorderSide(
                  color: primaryColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final translateButton = _TranslateButton(
                      isTranslating: isTranslating,
                      hasTranslations: hasTranslations,
                      pipelineStale: textProvider.translationPipelineStale,
                      primaryColor: primaryColor,
                      progress: progress,
                      totalLines: textProvider.lines.length,
                      translatedLines: textProvider.translatedLineCount,
                      requiresLanguageChoice: sameLanguage,
                      onTap: () async {
                        if (isTranslating) {
                          textProvider.cancelTranslation();
                        } else if (_blockedWhileSwapped(
                            context, textProvider)) {
                          // PSRC-237: đã báo lý do — không dịch đè văn bản gốc.
                        } else if (sameLanguage) {
                          // PSRC-238: bảng mở sẵn ở phía đích kèm một đích
                          // được đề nghị; chọn xong thì dịch luôn (người dùng
                          // vừa bấm «Dịch»).
                          await _openLanguagePair(
                            context,
                            textProvider,
                            translateAfter: true,
                          );
                        } else {
                          // Engine vừa đổi thì translateAll tự chọn lại mọi
                          // dòng; bản đệm của engine mới vẫn được dùng.
                          await textProvider.translateAll();
                        }
                      },
                      onLongPress: () =>
                          _showTranslationOptions(context, textProvider),
                    );
                    final languageButton = TranslationLanguagePickerButton(
                      sourceLanguage: sourceLanguage,
                      targetLanguage: targetLanguage,
                      sourceIsAuto: !textProvider.translationSourceIsPinned,
                      accentColor: primaryColor,
                      onPressed: () => _openLanguagePair(context, textProvider),
                    );
                    final settingsButton = Listener(
                      // SHELL-GEAR-001: raw pointer log — không đổi gesture.
                      onPointerDown: (_) => _shellGearPointerLog('down'),
                      onPointerUp: (_) => _shellGearPointerLog('up'),
                      onPointerCancel: (_) => _shellGearPointerLog('cancel'),
                      child: IconButton(
                        onPressed: () =>
                            _showServerSettings(context, textProvider),
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        color: Colors.grey[500],
                        tooltip: context.uiText('Cài đặt engine dịch'),
                        constraints:
                            const BoxConstraints(minWidth: 40, minHeight: 40),
                        padding: EdgeInsets.zero,
                      ),
                    );
                    final blurButton = IconButton(
                      tooltip: context.uiText('Làm mờ bản dịch'),
                      isSelected: textProvider.blurTranslations,
                      onPressed: displayMode == TranslationDisplayMode.hidden
                          ? null
                          : () => textProvider.setBlurTranslations(
                              !textProvider.blurTranslations),
                      icon: Icon(textProvider.blurTranslations
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      color: textProvider.blurTranslations
                          ? primaryColor
                          : Colors.grey,
                      visualDensity: VisualDensity.compact,
                    );
                    // PSRC-237 / ADR-0031: đưa bản dịch lên làm văn bản chính
                    // để IPA / tô màu / tra từ chạy được trên nó.
                    final roleSwapButton =
                        RoleSwapButton(primaryColor: primaryColor);
                    final layoutSelector = _LayoutSelector(
                      displayMode: displayMode,
                      primaryColor: primaryColor,
                      onChanged: textProvider.setTranslationDisplayMode,
                    );
                    // I4U-20-80: chiều nền của Trộn 80/20 (chỉ hiện khi đang
                    // ở chế độ này).
                    final mixedDirectionButton = displayMode ==
                            TranslationDisplayMode.mixed8020
                        ? Mixed8020DirectionButton(primaryColor: primaryColor)
                        : null;
                    // I4U-20-80: chế độ trộn — chèn hay thay thế (chỉ hiện khi
                    // đang ở chế độ Trộn 80/20).
                    final mixedReplaceButton = displayMode ==
                            TranslationDisplayMode.mixed8020
                        ? Mixed8020ReplaceButton(primaryColor: primaryColor)
                        : null;

                    if (constraints.maxWidth < 560) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              translateButton,
                              const SizedBox(width: 8),
                              languageButton,
                              const Spacer(),
                              // READ-ICONIZE-002: toggle Icon hóa cho Tab
                              // Đọc — cùng widget với panel dịch PDF.
                              const IconizeToggleButton(),
                              const SizedBox(width: 4),
                              settingsButton,
                            ],
                          ),
                          if (hasTranslations) ...[
                            const SizedBox(height: 7),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  layoutSelector,
                                  if (mixedDirectionButton != null) ...[
                                    const SizedBox(width: 4),
                                    mixedDirectionButton!,
                                  ],
                                  if (mixedReplaceButton != null) ...[
                                    const SizedBox(width: 4),
                                    mixedReplaceButton!,
                                  ],
                                  blurButton,
                                  roleSwapButton,
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    }

                    return Row(
                      children: [
                        translateButton,
                        const SizedBox(width: 8),
                        languageButton,
                        if (hasTranslations) ...[
                          const Spacer(),
                          layoutSelector,
                          if (mixedDirectionButton != null) ...[
                            const SizedBox(width: 4),
                            mixedDirectionButton!,
                          ],
                          if (mixedReplaceButton != null) ...[
                            const SizedBox(width: 4),
                            mixedReplaceButton!,
                          ],
                          blurButton,
                          roleSwapButton,
                        ] else
                          const Spacer(),
                        const SizedBox(width: 4),
                        // READ-ICONIZE-002: toggle Icon hóa cho Tab Đọc.
                        const IconizeToggleButton(),
                        const SizedBox(width: 4),
                        settingsButton,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                TranslationEnginePicker(
                  service: textProvider.translationService,
                  enabled: !isTranslating,
                ),
                TranslationRunStatusPanel(
                  document: textProvider,
                  onRetry: isTranslating || textProvider.rolesSwapped
                      ? null
                      : textProvider.retryTranslation,
                ),
                if (isTranslating) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                        minHeight: 2),
                  ),
                  // HYMT-002: báo rõ đang dùng Hy-MT OFFLINE (có thể chậm) —
                  // kết thúc luôn ở success/error hữu hạn (isTranslating=false
                  // khi xong; mọi timeout của engine đều hữu hạn).
                  ValueListenableBuilder<String?>(
                    valueListenable: textProvider.translationEngineNotifier,
                    builder: (context, engineName, _) {
                      if (engineName == null || !engineName.contains('Hy-MT')) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          context.uiText(
                              'Đang dịch bằng Hy-MT offline, có thể chậm'),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white70),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ],
                if (textProvider.translationBlockedBySamePair)
                  // PSRC-238: nguồn trùng đích ⇒ đề nghị một đích khác ngay
                  // tại chỗ thay cho dòng lỗi đỏ.
                  _SamePairSuggestion(
                    suggestion: textProvider.suggestedTranslationTarget(
                      uiLanguageCode:
                          Localizations.localeOf(context).toLanguageTag(),
                    ),
                    primaryColor: primaryColor,
                    onAccept: (language) => _applyLanguagePair(
                      context,
                      textProvider,
                      TranslationPairChoice(target: language),
                      translateAfter: true,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// PSRC-238: mở bảng chọn cả ngôn ngữ nguồn lẫn ngôn ngữ đích.
  Future<void> _openLanguagePair(
    BuildContext context,
    TextProvider textProvider, {
    bool translateAfter = false,
  }) async {
    // Đang đổi vai ⇒ không đổi được cặp; nói lý do TRƯỚC khi mở bảng.
    if (_blockedWhileSwapped(context, textProvider)) return;
    final choice = await showTranslationPairPicker(
      context,
      detectedSource: textProvider.detectedSourceLanguage,
      pinnedSourceCode: textProvider.translationSourceIsPinned
          ? textProvider.translationSourceLanguage.translationCode
          : null,
      currentTarget: textProvider.translationTargetLanguage,
      accentColor: primaryColor,
    );
    if (choice == null || !context.mounted) return;
    await _applyLanguagePair(
      context,
      textProvider,
      choice,
      translateAfter: translateAfter,
    );
  }

  Future<void> _applyLanguagePair(
    BuildContext context,
    TextProvider textProvider,
    TranslationPairChoice choice, {
    bool translateAfter = false,
  }) async {
    if (_blockedWhileSwapped(context, textProvider)) return;
    final playback = context.read<PlaybackController>();
    if (playback.isRunning) {
      playback.stop(fileId: textProvider.currentDocument?.id ?? 'unknown');
    }
    await textProvider.stopSpeaking();
    final targetBefore = textProvider.translationTargetLanguage.translationCode;
    final changed = await textProvider.setTranslationLanguagePair(
      sourceCode: choice.sourceCode,
      targetCode: choice.target?.translationCode,
      retranslateExisting: true,
    );
    if (!context.mounted) return;
    if (changed) {
      final target = textProvider.translationTargetLanguage;
      final source = textProvider.translationSourceLanguage;
      final sourceLabel = '${source.flag} ${source.nativeName}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            target.translationCode != targetBefore
                ? context.uiText(
                    '${target.flag} Đã đổi bản dịch và giọng đọc sang ${target.nativeName}')
                : context.uiText('Ngôn ngữ nguồn: $sourceLabel'),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
    if (translateAfter && !textProvider.translationPairUsesSameLanguage) {
      await textProvider.translateAll();
    }
  }

  /// PSRC-237 / ADR-0031 D2: đang đổi vai ⇒ dòng dịch đang giữ văn bản GỐC.
  /// Dịch / đổi ngôn ngữ sẽ ghi đè lên nó ⇒ chặn và nói rõ cách làm.
  bool _blockedWhileSwapped(BuildContext context, TextProvider textProvider) {
    if (!textProvider.rolesSwapped) return false;
    ScaffoldMessenger.of(context).showSnackBar(roleSwapGuardSnackBar(context));
    return true;
  }

  void _showTranslationOptions(
      BuildContext context, TextProvider textProvider) {
    showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (textProvider.canSwapRoles)
              ListTile(
                key: const Key('translation-options-role-swap'),
                leading: Icon(Icons.swap_vert, color: primaryColor),
                title: Text(
                  textProvider.rolesSwapped
                      ? 'Đổi lại'
                      : 'Đổi vai văn bản ⇄ bản dịch',
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  toggleReadRoleSwap(context);
                },
              ),
            ListTile(
              leading: Icon(Icons.translate, color: primaryColor),
              title: const Text('Dịch tất cả (bỏ qua đã có)',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                if (_blockedWhileSwapped(context, textProvider)) return;
                textProvider.translateAll();
              },
            ),
            ListTile(
              leading: const Icon(Icons.refresh, color: Colors.orange),
              title: const Text('Dịch lại tất cả',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                if (_blockedWhileSwapped(context, textProvider)) return;
                textProvider.translateAll(forceRetranslate: true);
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Xóa tất cả bản dịch',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                textProvider.clearAllTranslations();
              },
            ),
          ],
        ),
        ),
      ),
    );
  }

  void _showServerSettings(
    BuildContext context,
    TextProvider textProvider,
  ) {
    // ★ SỬA 1: Tạo instance, không dùng static
    final service = textProvider.translationService;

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
          service: service,
          accentColor: primaryColor,
        ),
      ),
    ).whenComplete(textProvider.refreshTranslationChrome);
  }
}

/// Sheet "Cài đặt engine dịch": DeepLX URL + gói ML Kit offline (tải khi
/// user bấm — không auto-download) + chế độ chỉ-offline + màn Thuật ngữ.
class TranslationEngineSettingsSheet extends StatefulWidget {
  final TranslationService service;
  final Color accentColor;

  const TranslationEngineSettingsSheet({
    super.key,
    required this.service,
    required this.accentColor,
  });

  @override
  State<TranslationEngineSettingsSheet> createState() =>
      _TranslationEngineSettingsSheetState();
}

class _TranslationEngineSettingsSheetState
    extends State<TranslationEngineSettingsSheet> {
  late final TextEditingController _urlController =
      TextEditingController(text: widget.service.deeplxUrl ?? '');
  bool _urlEdited = false;

  /// PSRC-28: danh sách gói ML Kit = 3 ngôn ngữ phổ biến hiện sẵn + phần còn
  /// lại trong 26 ngôn ngữ của app (mở bằng "Thêm ngôn ngữ").
  late final MlKitPackCatalog _catalog = MlKitPackCatalog(
    supported: MlKitEngine.supportsTranslationCode,
  );

  /// Đã bấm "Thêm ngôn ngữ" chưa. KHÔNG lưu bền: mở lại sheet về trạng thái
  /// gọn (owner: "danh sách thu gọn, mở khi cần").
  bool _showAllLanguages = false;
  bool? _offlineOnly;
  HyMtOfflinePreference _enginePref = HyMtOfflinePreference.auto;
  bool _hymtHas = false;

  /// Lý do cụ thể khi model hiện có KHÔNG dùng được (null = không có vấn đề).
  String? _hymtIssue;

  /// File 2-bit cũ còn chiếm chỗ (~601 MB) và KHÔNG load được — mời xoá.
  bool _hymtLegacy = false;
  bool _hymtBusy = false;
  double _hymtProgress = 0;

  // XLAT-DEEPLX-001: trạng thái nút "Thử kết nối" DeepLX (dịch câu mẫu ngay
  // trong sheet — hết cảnh dán URL xong im lặng rơi về Google Free).
  bool _testingDeeplx = false;
  bool _deeplxTestOk = false;
  String? _deeplxTestMessage;

  // WP3 (API-004): trạng thái engine LLM (provider + routing). Future tạo
  // MỘT lần trong initState (FutureBuilder trong build không tạo lại).
  Future<(AiProviderConfig?, AiRouteMode)>? _llmInfo;

  // XLAT-SCR-005 (owner 24/10) — "engine nào đang THỰC SỰ chạy?".
  // Trước đây màn này chỉ có nút tải model + công tắc; người dùng không có
  // cách nào biết lượt dịch kế tiếp sẽ đi qua engine nào (online? Hy-MT? ML
  // Kit?) nên tưởng tính năng hỏng khi bản dịch chậm/missing model.
  bool _probing = false;
  bool _probeOk = false;
  String? _probeMessage;

  /// PSRC-188: nguồn sự thật của "gói nào đã tải / đang tải" là registry
  /// trong [TranslationService] — KHÔNG phải State này. Nhờ vậy đóng sheet
  /// giữa chừng thì lượt tải vẫn chạy và mở lại thấy đúng trạng thái.
  MlKitPackDownloads get _packs => widget.service.mlkitPacks;

  @override
  void initState() {
    super.initState();
    _packs.addListener(_onPacksChanged);
    widget.service.addListener(_onRoutingChanged);
    widget.service.activeEngineNotifier.addListener(_onRoutingChanged);
    _offlineOnly = widget.service.offlineOnly;
    _enginePref = widget.service.offlineEnginePref;
    _llmInfo = _loadLlmInfo();
    _loadModels();
    // AUDIT-1.21.0 #6: URL DeepLX đã lưu từ bản cũ là link bài hướng dẫn ⇒
    // báo ngay khi mở sheet thay vì để user bấm "Thử kết nối" rồi kẹt.
    final rejected = widget.service.deeplxConfigError;
    if (rejected != null) {
      _deeplxTestOk = false;
      _deeplxTestMessage = '❌ $rejected';
    }
  }

  Future<(AiProviderConfig?, AiRouteMode)> _loadLlmInfo() async {
    final llm = widget.service.llmMt;
    if (llm == null) {
      return (null, AiRouteMode.offlineFirst);
    }
    try {
      final provider = await llm.currentProvider();
      return (provider, await llm.routeMode());
    } catch (_) {
      // Đọc cấu hình lỗi → hiển thị "chưa cấu hình" (an toàn, không crash).
      return (null, AiRouteMode.offlineFirst);
    }
  }

  @override
  void dispose() {
    _packs.removeListener(_onPacksChanged);
    widget.service.removeListener(_onRoutingChanged);
    widget.service.activeEngineNotifier.removeListener(_onRoutingChanged);
    _urlController.dispose();
    super.dispose();
  }

  void _onRoutingChanged() {
    if (!mounted) return;
    setState(() {
      _offlineOnly = widget.service.offlineOnly;
      _enginePref = widget.service.offlineEnginePref;
      if (!_urlEdited) {
        final url = widget.service.deeplxUrl ?? '';
        if (_urlController.text != url) _urlController.text = url;
      }
    });
  }

  /// Registry đổi trạng thái (kể cả khi lượt tải chạy tiếp sau khi sheet đã
  /// đóng rồi mở lại) ⇒ vẽ lại. Không `setState` khi đã unmount.
  void _onPacksChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _loadModels() async {
    final hymt = widget.service.hymt;
    if (hymt != null) {
      _hymtHas = await hymt.hasModel;
      _hymtIssue = _hymtHas ? null : await hymt.modelIssue();
      _hymtLegacy = (await hymt.legacyModelFile()) != null;
    }
    // PSRC-188: hỏi registry (sống ngoài sheet) thay vì tự đọc máy rồi lưu
    // vào State. Gói ĐANG TẢI thì registry giữ nguyên `downloading` — mở lại
    // sheet giữa chừng vẫn thấy "Đang tải…" chứ không quay về "Chưa tải".
    if (MlKitEngine.platformSupported) {
      await _packs.refresh(_mlkitBCPCodes());
    }
    if (mounted) setState(() {});
  }

  /// Mã BCP-47 của MỌI ngôn ngữ có thể tải (cả nhóm đang ẩn) — refresh một
  /// lần cho cả danh sách để mở "Thêm ngôn ngữ" là thấy trạng thái đúng ngay.
  List<String> _mlkitBCPCodes() => <String>[
        for (final language in _catalog.all)
          if (MlKitEngine.languageForCode(language.translationCode) != null)
            MlKitEngine.languageForCode(language.translationCode)!.bcpCode,
      ];

  /// PSRC-188 — tải gói KHÔNG còn gắn với vòng đời sheet.
  ///
  /// Toàn bộ việc tải nằm trong [MlKitPackDownloads] (do
  /// [TranslationService] giữ): đóng sheet ⇒ future vẫn chạy, mở lại ⇒ thấy
  /// `downloading` hoặc `ready`. Ở đây chỉ: gọi registry + báo bằng snackbar
  /// NẾU sheet còn mở.
  Future<void> _downloadModel(String code) async {
    final language = MlKitEngine.languageForCode(code);
    if (language == null) return;
    final messenger = ScaffoldMessenger.of(context);
    // Không `await` trong setState: hàng UI đổi màu ngay nhờ listener của
    // registry (bấm xong thấy "Đang tải…" tức thì, kể cả khi chậm 1 nhịp).
    final future = _packs.start(language.bcpCode);
    final status = await future;
    if (!mounted) {
      // Sheet đã đóng: lượt tải vẫn xong (registry đã cập nhật). Không báo
      // snackbar lên một cây widget đã tháo.
      return;
    }
    if (status.isReady) {
      messenger.showSnackBar(
        SnackBar(content: Text(context.uiText('Đã tải gói $code'))),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(context.uiText('Lỗi tải gói $code')),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _deleteModel(String code) async {
    final language = MlKitEngine.languageForCode(code);
    if (language == null) return;
    // PSRC-182: đọc lại trạng thái THẬT sau khi xoá (plugin trả `false`
    // không có nghĩa là gói vẫn còn) — hàng UI luôn khớp với máy. Registry
    // làm việc đó và phát cho mọi nơi đang xem.
    await _packs.removed(
      language.bcpCode,
      (bcpCode) => widget.service.mlkit.deleteModel(bcpCode),
    );
  }

  /// Nhãn ngôn ngữ trong hàng gói: tên bản ngữ ("日本語") là thứ người dùng
  /// nhận ra nhanh nhất, không phụ thuộc locale UI.
  ///
  /// PSRC-28: trước đây hard-code EN/VI/HI; nay lấy từ danh mục 26 ngôn ngữ để
  /// 16 ngôn ngữ mới thêm cũng có nhãn đúng.
  String _modelLabel(String code) {
    final language = AppLanguageCatalog.maybeFromCode(code);
    return language?.nativeName ?? code;
  }

  @override
  Widget build(BuildContext context) {
    final mlkitSupported = MlKitEngine.platformSupported;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Đầu sheet: tiêu đề + trạng thái engine ĐANG chạy ────────
            // PSRC-191: trước đây tiêu đề + khối trạng thái + DeepLX + 3 nhóm
            // model + công tắc + glossary + nút Lưu nằm cùng một cột, cùng cỡ
            // chữ, cùng khoảng cách ⇒ user không biết đọc từ đâu. Nay mỗi nhóm
            // là một thẻ có tiêu đề; nhóm nâng cao thu gọn.
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.uiText('⚙️ Engine dịch thuật'),
                    style: const TextStyle(
                      fontSize: 18,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.uiText('Đóng')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildLiveEngineStatus(),
            const SizedBox(height: 12),
            _buildEnginePrioritySection(),

            // ── Nhóm THƯỜNG DÙNG (mở sẵn) ────────────────────────────
            EngineSheetSection(
              title: context.uiText('Gói dịch offline'),
              subtitle: context.uiText(
                'Dịch không cần mạng — chỉ tải khi bạn bấm.',
              ),
              icon: Icons.cloud_download_outlined,
              accentColor: widget.accentColor,
              initiallyExpanded: true,
              trailing: _offlinePackBadge(),
              children: _buildOfflinePackChildren(mlkitSupported),
            ),
            _buildOfflineOnlyCard(),
            _buildHymtSection(),
            _buildLlmSection(),
            _buildDeeplxSection(),
            _buildGlossaryCard(),

            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: _saveAndClose,
                style: ElevatedButton.styleFrom(
                    backgroundColor: widget.accentColor),
                child: Text(context.uiText('Lưu')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnginePrioritySection() => EngineSheetSection(
        title: context.uiText(TranslationUiLabels.order),
        subtitle: widget.service.selectedEngineName,
        icon: Icons.reorder,
        accentColor: widget.accentColor,
        children: [
          TranslationEngineOrderList(
            service: widget.service,
            accentColor: widget.accentColor,
          ),
        ],
      );

  /// Badge trên tiêu đề nhóm gói offline: cho biết NGAY đã tải được mấy gói
  /// mà không phải mở thẻ.
  Widget? _offlinePackBadge() {
    if (!MlKitEngine.platformSupported) {
      return Text(
        context.uiText('Không hỗ trợ'),
        style: TextStyle(color: Colors.grey[600], fontSize: 11),
      );
    }
    final ready = _catalog.all
        .where((language) =>
            _packs.statusOf(_bcpOf(language.translationCode)).isReady)
        .length;
    final downloading = _catalog.all.any(
      (language) =>
          _packs.statusOf(_bcpOf(language.translationCode)).isDownloading,
    );
    final label = downloading
        ? context.uiText('Đang tải ngầm...')
        : ready == 0
            ? context.uiText('Chưa tải')
            : '$ready/${_catalog.all.length}';
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Text(
        label,
        style: TextStyle(
          color: downloading
              ? Colors.amberAccent
              : ready == 0
                  ? Colors.grey[600]
                  : Colors.green,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Nội dung thẻ "Gói dịch offline": danh sách gói + nút mở rộng ngôn ngữ.
  List<Widget> _buildOfflinePackChildren(bool mlkitSupported) {
    if (!mlkitSupported) {
      return <Widget>[
        EngineSheetHint(context.uiText('ML Kit chỉ chạy trên Android/iOS.')),
      ];
    }
    return <Widget>[
      // PSRC-28: 3 ngôn ngữ phổ biến hiện sẵn; phần còn lại (tới 19 ngôn ngữ
      // ML Kit nằm trong danh mục app) chỉ hiện khi user bấm "Thêm ngôn ngữ"
      // ⇒ danh sách vẫn gọn như bản 1.27.0 nhưng không còn giấu mất 16 ngôn ngữ.
      for (final language in _catalog.primary)
        _modelRow(language.translationCode),
      if (_showAllLanguages)
        for (final language in _catalog.extra)
          _modelRow(language.translationCode),
      if (_catalog.hasExtra)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _showAllLanguages = !_showAllLanguages),
            icon: Icon(
              _showAllLanguages
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
              size: 18,
            ),
            label: Text(
              _showAllLanguages
                  ? context.uiText('Ẩn bớt ngôn ngữ')
                  : '${context.uiText('Thêm ngôn ngữ')} (${_catalog.extra.length})',
            ),
          ),
        ),
      EngineSheetHint(
        context.uiText('Chỉ tải khi bạn bấm — không tự tải lúc mở app.'),
      ),
    ];
  }

  /// Công tắc "chỉ dùng dịch offline" — nhóm riêng, mở sẵn vì ảnh hưởng ngay
  /// tới mọi lượt dịch tiếp theo.
  Widget _buildOfflineOnlyCard() {
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 10),
      decoration: BoxDecoration(
        color: (_offlineOnly ?? false)
            ? widget.accentColor.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (_offlineOnly ?? false)
              ? widget.accentColor.withValues(alpha: 0.55)
              : Colors.grey.withValues(alpha: 0.25),
        ),
      ),
      // The Material must be ABOVE this card's decoration so ListTile ink
      // remains visible (and Flutter 3.44's ListTile assertion stays satisfied).
      child: Material(
        type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        dense: true,
        title: Text(
          context.uiText('Chỉ dùng dịch offline'),
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        subtitle: Text(
          context.uiText('Bỏ qua engine online (Hy-MT / ML Kit + từ điển).'),
          style: TextStyle(color: Colors.grey[600], fontSize: 11),
        ),
        value: _offlineOnly ?? false,
        // I4U-SWITCH-TONE-001: bỏ `activeColor` — nó đổi THUMB chứ không đổi
        // track; thumb accent trên track jade của `SwitchThemeData` chỉ
        // đạt 1.64:1. Để theme lo: thumb `glassDeep` trên jade = 10.53:1.
        onChanged: (v) {
          setState(() => _offlineOnly = v);
          widget.service.offlineOnly = v;
        },
      ),
      ),
    );
  }

  /// Nhóm Hy-MT (GGUF): thông tin + import/tải/xoá + chọn engine offline.
  Widget _buildHymtSection() {
    return EngineSheetSection(
      title: context.uiText('Hy-MT 1.5 (GGUF ~1,1 GB, 33 ngôn ngữ)'),
      subtitle: _hymtHas
          ? context.uiText('Đã có model.')
          : context.uiText('Tải hoặc Import file .gguf để dịch offline.'),
      icon: Icons.memory,
      accentColor: widget.accentColor,
      trailing: Text(
        _hymtHas ? context.uiText('Đã tải') : context.uiText('Chưa tải'),
        style: TextStyle(
          color: _hymtHas ? Colors.green : Colors.grey[600],
          fontSize: 11,
        ),
      ),
      children: [
        EngineSheetHint(
          _hymtHas
              ? context.uiText('Đã có model. Import lại nếu muốn đổi file.')
              : context.uiText(
                  'Tải bản HY-MT1.5-1.8B-GGUF (Q4_K_M, ~1,1 GB) rồi Import, hoặc bấm Tải về. Không tự tải lúc mở app.',
                ),
        ),
        // HYMT-003: nêu ĐÚNG lý do model hiện tại không dùng được (quant chưa
        // có kernel / sai kiến trúc / file cắt).
        if (_hymtLegacy)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.uiText(
                      'Còn file 2-bit cũ (~601 MB) không dùng được — xoá để lấy lại dung lượng.',
                    ),
                    style: const TextStyle(
                      color: Colors.orangeAccent,
                      fontSize: 11,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _hymtBusy ? null : _deleteLegacyHymt,
                  child: Text(
                    context.uiText('Xoá'),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        if (!_hymtHas && _hymtIssue != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _hymtIssue!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 11),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          context.uiText('Engine offline ưu tiên'),
          style: TextStyle(color: Colors.grey[500], fontSize: 11),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final entry in <(HyMtOfflinePreference, String)>[
              (HyMtOfflinePreference.auto, 'Tự chọn'),
              (HyMtOfflinePreference.hymt, 'Hy-MT'),
              (HyMtOfflinePreference.mlkit, 'ML Kit'),
            ])
              ChoiceChip(
                label: Text(context.uiText(entry.$2)),
                selected: _enginePref == entry.$1,
                onSelected: (_) {
                  setState(() => _enginePref = entry.$1);
                  widget.service.offlineEnginePref = entry.$1;
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_hymtBusy)
          LinearProgressIndicator(
            value: _hymtProgress > 0 ? _hymtProgress : null,
            minHeight: 4,
          ),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: _hymtBusy ? null : _importHymt,
              icon: const Icon(Icons.folder_open, size: 16),
              label: Text(context.uiText('Import .gguf')),
            ),
            TextButton.icon(
              onPressed: _hymtBusy ? null : _downloadHymt,
              icon: const Icon(Icons.download, size: 16),
              label: Text(context.uiText('Tải về')),
            ),
            if (_hymtHas)
              IconButton(
                onPressed: _hymtBusy ? null : _deleteHymt,
                icon: const Icon(Icons.delete_outline, size: 16),
                color: Colors.grey,
                tooltip: context.uiText('Xóa gói'),
              ),
          ],
        ),
      ],
    );
  }

  /// Nhóm LLM API (WP3/API-004) — chỉ đọc cấu hình, mở khi cần xem routing.
  Widget _buildLlmSection() {
    return EngineSheetSection(
      title: context.uiText('Dịch bằng LLM (Server & API)'),
      subtitle: context.uiText('Cấu hình provider trong Cài đặt → Model AI.'),
      icon: Icons.api,
      accentColor: widget.accentColor,
      children: [
        FutureBuilder<(AiProviderConfig?, AiRouteMode)>(
          future: _llmInfo,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            final info = snapshot.data;
            final provider = info?.$1;
            final mode = info?.$2 ?? AiRouteMode.offlineFirst;
            if (provider == null) {
              return EngineSheetHint(
                context.uiText(
                  'Chưa cấu hình — thêm provider trong Cài đặt → Quản lý Model AI → Server & API.',
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle,
                        size: 14, color: widget.accentColor),
                    const SizedBox(width: 4),
                    // Label/model là dữ liệu user nhập — không dịch.
                    Expanded(
                      child: Text(
                        context.uiText(
                            '${provider.label} · ${provider.chatModel ?? ''}'),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                EngineSheetHint(
                  widget.service.savedEnginePriority != null
                      ? context.uiText(TranslationUiLabels.policyHint)
                      : mode == AiRouteMode.onlineFirst
                      ? context.uiText(
                          'Routing Dịch: Ưu tiên online — LLM chạy trước các engine miễn phí.',
                        )
                      : context.uiText(
                          'Routing Dịch: Ưu tiên offline — LLM chạy sau Hy-MT/ML Kit, trước từ điển.',
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// Nhóm DeepLX — trước đây chiếm nửa sheet dù phần lớn user để trống.
  Widget _buildDeeplxSection() {
    return EngineSheetSection(
      title: context.uiText('DeepLX Server URL (tùy chọn)'),
      subtitle: context.uiText('Để trống → dùng Google Free.'),
      icon: Icons.dns_outlined,
      accentColor: widget.accentColor,
      children: [
        TextField(
          controller: _urlController,
          onChanged: (_) => _urlEdited = true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: context.uiText('Để trống → dùng Google Free'),
            hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 4),
        EngineSheetHint(
          context.uiText(
            'Chỉ dán host cũng được — app tự nối /translate (vd: https://xxx.hf.space/translate).',
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _testingDeeplx ? null : _testDeeplxConnection,
            icon: _testingDeeplx
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.network_check, size: 16),
            label: Text(context.uiText('Thử kết nối DeepLX')),
          ),
        ),
        if (_deeplxTestMessage != null)
          Text(
            _deeplxTestMessage!,
            style: TextStyle(
              color: _deeplxTestOk ? Colors.greenAccent : Colors.redAccent,
              fontSize: 12,
            ),
          ),
      ],
    );
  }

  /// Glossary — một dòng bấm được, đúng bản chất "điều hướng".
  Widget _buildGlossaryCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
      ),
      child: Material(
        type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(Icons.bookmark_border, color: widget.accentColor),
        title: Text(
          context.uiText('Thuật ngữ dịch (glossary)'),
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        subtitle: Text(
            context
                .uiText('Khóa thuật ngữ Phật học/Pali — engine không được đè.'),
          style: TextStyle(color: Colors.grey[600], fontSize: 11),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () async {
          await showGlossarySheet(context, accentColor: widget.accentColor);
          if (mounted) setState(() {});
        },
      ),
      ),
    );
  }

  /// Lưu URL DeepLX (nếu hợp lệ) rồi đóng sheet.
  ///
  /// Tách khỏi `build` để PSRC-191 không phải nhúng một closure 20 dòng vào
  /// cuối cây widget.
  void _saveAndClose() {
    final raw = _urlController.text.trim();
    final verdict = assessDeepLXEndpoint(raw);
    // AUDIT-1.21.0 #6: đừng lưu link bài hướng dẫn/forum làm endpoint. Nói rõ
    // ngay trong sheet (không pop im lặng).
    if (!verdict.isValid &&
        verdict.issue != DeepLXEndpointIssue.notConfigured) {
      setState(() {
        _deeplxTestOk = false;
        // verdict.message đã là English canonical (rule #5), không cần uiText
        // cho một template chỉ có 1 placeholder.
        _deeplxTestMessage = '❌ ${verdict.message}';
      });
      return;
    }
    widget.service.configure(deeplxUrl: raw);
    Navigator.pop(context);
  }

  /// XLAT-DEEPLX-001: thử kết nối DeepLX với URL đang nhập — dịch câu mẫu
  /// "Hello" → VI và hiện kết quả inline (xanh = OK, đỏ = lỗi kèm lý do).
  Future<void> _testDeeplxConnection() async {
    final raw = _urlController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _deeplxTestOk = false;
        _deeplxTestMessage = context.uiText('Chưa nhập URL DeepLX.');
      });
      return;
    }
    setState(() {
      _testingDeeplx = true;
      _deeplxTestMessage = null;
    });
    // AUDIT-1.21.0 #6: link bài hướng dẫn/forum (vd linux.do/t/topic/…) bị
    // từ chối NGAY ở tầng thuần ⇒ không POST lên HTML, không quay 20s.
    // Mọi ngoại lệ được gom thành một `DeepLXProbeResult` thất bại, rồi cờ
    // `_testingDeeplx` được hạ trong CÙNG setState cuối ⇒ nút "Thử kết nối"
    // KHÔNG BAO GIỜ kẹt ở trạng thái đang thử dù probe ném lỗi bất ngờ.
    DeepLXProbeResult probe;
    try {
      // Engine tự chuẩn hoá URL (host trần → /translate).
      final engine = DeepLXEngine(serverUrl: raw);
      probe = await engine.probe(text: 'Hello', targetLang: 'VI');
    } catch (error) {
      probe = DeepLXProbeResult(ok: false, error: error.toString());
    }
    if (!mounted) return;
    setState(() {
      _deeplxTestOk = probe.ok;
      if (probe.ok) {
        _deeplxTestMessage = context.uiText(
          '✅ DeepLX hoạt động — dịch thử: “${probe.sample ?? ''}” (${probe.responseTime.inMilliseconds} ms)',
        );
      } else if (probe.statusCode != null) {
        _deeplxTestMessage = context.uiText(
          '❌ Lỗi HTTP ${probe.statusCode}: ${_shortError(probe.error)}',
        );
      } else {
        _deeplxTestMessage = context.uiText(
          '❌ Không kết nối được server: ${_shortError(probe.error)} — kiểm tra Space/serve đang chạy (HF Space ngủ sau ~48h không dùng).',
        );
      }
      // Hạ cờ trong CÙNG setState với thông báo: không có nhánh nào (kể cả
      // lỗi format ở trên) có thể bỏ qua và làm nút kẹt "đang thử" mãi.
      _testingDeeplx = false;
    });
  }

  String _shortError(String? text) {
    final value = (text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (value.isEmpty) return '—';
    return value.length > 160 ? '${value.substring(0, 160)}…' : value;
  }

  /// Dịch thử MỘT câu (bỏ cache) để trả lời chính xác "engine nào đang chạy".
  ///
  /// Vì sao không suy luận từ cấu hình: chuỗi engine có fallback (online lỗi →
  /// Hy-MT → ML Kit → từ điển), nên chỉ có một lượt dịch thật mới biết engine
  /// nào trả lời. Probe KHÔNG ghi "Nhịp điệu học tập" và KHÔNG lưu cache.
  Future<void> _probeEngine() async {
    if (_probing) return;
    setState(() {
      _probing = true;
      _probeMessage = null;
    });
    final stopwatch = Stopwatch()..start();
    try {
      final result = await widget.service.translateText(
        'Good morning, how are you today?',
        sourceLang: 'EN',
        targetLang: widget.service.targetLang,
        skipCache: true,
        recordActivity: false,
      );
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _probing = false;
        _probeOk = result.isSuccess && result.translatedText.trim().isNotEmpty;
        if (_probeOk) {
          final engine = result.engineName.trim();
          _probeMessage = engine.isEmpty
              ? context.uiText('Đã dịch được — không rõ engine')
              : '${context.uiText('Đã dịch bằng')} $engine · '
                  '${stopwatch.elapsedMilliseconds} ms';
        } else {
          final reason = (result.error ?? '').trim();
          _probeMessage = reason.isEmpty
              ? context.uiText('Không engine nào trả được bản dịch')
              : '${context.uiText('Không engine nào trả được bản dịch')}: $reason';
        }
      });
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() {
        _probing = false;
        _probeOk = false;
        _probeMessage =
            '${context.uiText('Không engine nào trả được bản dịch')}: $e';
      });
    }
  }

  /// Khối "engine đang hiện hành" — CHỈ đọc trạng thái thật của service.
  Widget _buildLiveEngineStatus() {
    final service = widget.service;
    final online = !service.offlineOnly;
    final routing = service.routingOrder;
    final active = service.activeEngineName?.trim() ?? '';
    final lastUsed = service.lastUsedEngineLabel.trim();
    // PSRC-188: trạng thái gói lấy từ registry ngoài sheet — đóng/mở sheet
    // không làm mất dấu "đang tải".
    // PSRC-28: chỉ đếm 3 ngôn ngữ PHỔ BIẾN trên pill trạng thái — liệt kê cả
    // 19 mã sẽ tràn dòng và không đọc được.
    final mlkitReady = <String>[
      for (final language in _catalog.primary)
        if (_packs.statusOf(_bcpOf(language.translationCode)).isReady)
          language.translationCode,
    ];
    final mlkitDownloading = _catalog.all.any(
      (language) =>
          _packs.statusOf(_bcpOf(language.translationCode)).isDownloading,
    );
    final grey = TextStyle(color: Colors.grey[500], fontSize: 11);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt, size: 16, color: widget.accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText('Engine đang hiện hành'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Chip(
                label: Text(
                  online
                      ? context.uiText('Online')
                      : context.uiText('Chỉ offline'),
                  style: const TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor:
                    (online ? Colors.green : Colors.orange).withValues(
                  alpha: 0.18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TranslationEnginePicker(service: service),
          const SizedBox(height: 6),
          Text(
            context.uiText('Thứ tự ưu tiên'),
            style: grey,
          ),
          Text(
            routing.join(' → '),
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (active.isNotEmpty)
                _StatusPill(
                  text: '${context.uiText('Đang dịch bằng')}: $active',
                  color: Colors.lightBlueAccent,
                ),
              _StatusPill(
                text: lastUsed.isEmpty
                    ? context.uiText('Chưa dịch gì trong phiên này')
                    : '${context.uiText('Lần trước')}: $lastUsed',
                color: Colors.tealAccent,
              ),
              // Model offline: nói RÕ có hay chưa — "không dịch được" phần lớn
              // là do thiếu gói, không phải app hỏng.
              if (service.hymt != null)
                _StatusPill(
                  text: _hymtHas
                      ? 'Hy-MT · ${context.uiText('Đã tải')}'
                      : 'Hy-MT · ${context.uiText('Chưa tải')}',
                  color: Colors.deepPurpleAccent,
                ),
              if (MlKitEngine.platformSupported)
                _StatusPill(
                  text: mlkitDownloading
                      ? 'ML Kit · ${context.uiText('Đang tải ngầm...')}'
                      : mlkitReady.isEmpty
                          ? 'ML Kit · ${context.uiText('Chưa tải')}'
                          : 'ML Kit · ${mlkitReady.join(', ')}',
                  color: Colors.amberAccent,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: _probing ? null : _probeEngine,
                icon: _probing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.science_outlined, size: 16),
                label: Text(context.uiText('Kiểm tra engine ngay')),
              ),
              const SizedBox(height: 4),
              Text(
                  _probeMessage ??
                      context.uiText(
                        'Dịch thử một câu để biết engine nào thực sự trả lời.',
                      ),
                  style: TextStyle(
                    color: _probeMessage == null
                        ? Colors.grey[600]
                        : (_probeOk ? Colors.greenAccent : Colors.redAccent),
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _importHymt() async {
    final hymt = widget.service.hymt;
    if (hymt == null) return;
    setState(() => _hymtBusy = true);
    final err = await hymt.importFromUser();
    if (!mounted) return;
    _hymtHas = await hymt.hasModel;
    _hymtIssue = _hymtHas ? null : await hymt.modelIssue();
    _hymtLegacy = (await hymt.legacyModelFile()) != null;
    if (!mounted) return;
    setState(() => _hymtBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(err ?? 'Đã import Hy-MT')),
      backgroundColor: err == null ? null : Colors.redAccent,
    ));
  }

  Future<void> _downloadHymt() async {
    final hymt = widget.service.hymt;
    if (hymt == null) return;
    setState(() {
      _hymtBusy = true;
      _hymtProgress = 0;
    });
    final timer = Stream.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted) setState(() => _hymtProgress = hymt.downloadProgress);
    }).listen((_) {});
    final err = await hymt.downloadModel();
    await timer.cancel();
    if (!mounted) return;
    _hymtHas = await hymt.hasModel;
    _hymtIssue = _hymtHas ? null : await hymt.modelIssue();
    _hymtLegacy = (await hymt.legacyModelFile()) != null;
    if (!mounted) return;
    setState(() => _hymtBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(err ?? 'Đã tải Hy-MT')),
      backgroundColor: err == null ? null : Colors.redAccent,
    ));
  }

  Future<void> _deleteLegacyHymt() async {
    final hymt = widget.service.hymt;
    if (hymt == null) return;
    await hymt.deleteLegacyModel();
    if (!mounted) return;
    setState(() => _hymtLegacy = false);
  }

  Future<void> _deleteHymt() async {
    final hymt = widget.service.hymt;
    if (hymt == null) return;
    await hymt.deleteModel();
    if (!mounted) return;
    setState(() {
      _hymtHas = false;
      _hymtIssue = null;
      _hymtLegacy = false;
    });
  }

  /// Mã BCP-47 của ML Kit cho mã ngôn ngữ app ("VI" → "vi").
  String _bcpOf(String code) =>
      MlKitEngine.languageForCode(code)?.bcpCode ?? code.toLowerCase();

  Widget _modelRow(String code) {
    final supported = MlKitEngine.supportsTranslationCode(code);
    // PSRC-188: trạng thái đọc từ registry sống ngoài sheet, không từ State.
    final pack = _packs.statusOf(_bcpOf(code));
    final downloaded = pack.isReady;
    final downloading = pack.isDownloading;
    final failed = pack.hasFailed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: downloading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    downloaded
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 14,
                    color: downloaded ? Colors.green : Colors.grey,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText('${_modelLabel(code)} ($code)'),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                Text(
                  !supported
                      ? context.uiText('Chưa hỗ trợ')
                      : downloaded
                          ? context.uiText('Đã tải')
                          : downloading
                              // PSRC-188: nói rõ "vẫn đang chạy" để user
                              // đóng/mở sheet không tưởng là mất tiến trình.
                              ? context.uiText('Đang tải ngầm...')
                              : failed
                                  ? context.uiText('Lỗi tải gói')
                                  : context.uiText('Chưa tải'),
                  // PSRC-182: trạng thái đọc được bằng mắt — gói đã tải
                  // hiện chữ xanh, không còn lẫn với nút "Tải về".
                  style: TextStyle(
                    color: supported && downloaded
                        ? Colors.green
                        : failed
                            ? Colors.redAccent
                            : Colors.grey[600],
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          // PSRC-182 (owner 2026-11-10): gói ĐÃ TẢI không được hiện nút
          // "Tải về" nữa — trước đây nút luôn hiện, user phân vân không biết
          // gói đã tải xong chưa. Gói đã tải ⇒ chỉ còn dấu ✓ xanh + chữ
          // "Đã tải" (icon + chữ) ở cột trạng thái, và nút xoá gói.
          // Gói CHƯA tải ⇒ nút có BIỂU TƯỢNG tải xuống + chữ "Tải về".
          if (supported && !downloaded)
            TextButton.icon(
              onPressed: downloading ? null : () => _downloadModel(code),
              icon: downloading
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 16),
              label: Text(
                downloading
                    ? context.uiText('Đang tải...')
                    : context.uiText('Tải về'),
              ),
            ),
          if (supported && downloaded)
            IconButton(
              onPressed: () => _deleteModel(code),
              icon: const Icon(Icons.delete_outline, size: 16),
              tooltip: context.uiText('Xóa gói'),
              color: Colors.grey,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }
}

class _TranslateButton extends StatelessWidget {
  final bool isTranslating;
  final bool hasTranslations;
  final bool pipelineStale;
  final Color primaryColor;
  final double progress;
  final int totalLines;
  final int translatedLines;
  final bool requiresLanguageChoice;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _TranslateButton({
    required this.isTranslating,
    required this.hasTranslations,
    required this.pipelineStale,
    required this.primaryColor,
    required this.progress,
    required this.totalLines,
    required this.translatedLines,
    required this.requiresLanguageChoice,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isComplete = hasTranslations && translatedLines >= totalLines;
    final String label;
    final IconData icon;
    final Color color;
    if (isTranslating) {
      label = 'Dừng';
      icon = Icons.stop_circle_outlined;
      color = Colors.orange;
    } else if (requiresLanguageChoice) {
      label = 'Chọn đích';
      icon = Icons.language_rounded;
      color = Colors.amber;
    } else if (pipelineStale) {
      label = 'Dịch lại';
      icon = Icons.refresh;
      color = Colors.orange;
    } else if (isComplete) {
      label = 'Đã dịch';
      icon = Icons.check_circle_outline;
      color = Colors.green;
    } else {
      label = 'Dịch';
      icon = Icons.translate;
      color = primaryColor;
    }

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            if (isTranslating)
              SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      value: progress > 0 ? progress : null,
                      strokeWidth: 2,
                      color: color))
            else
              Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _LayoutSelector extends StatelessWidget {
  final TranslationDisplayMode displayMode;
  final Color primaryColor;
  final ValueChanged<TranslationDisplayMode> onChanged;

  const _LayoutSelector(
      {required this.displayMode,
      required this.primaryColor,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ModeChip(
            icon: Icons.visibility_off_outlined,
            label: 'Ẩn',
            isSelected: displayMode == TranslationDisplayMode.hidden,
            color: primaryColor,
            onTap: () => onChanged(TranslationDisplayMode.hidden)),
        const SizedBox(width: 4),
        _ModeChip(
            icon: Icons.view_agenda_outlined,
            label: 'Dưới',
            isSelected: displayMode == TranslationDisplayMode.stackedBelow,
            color: primaryColor,
            onTap: () => onChanged(TranslationDisplayMode.stackedBelow)),
        const SizedBox(width: 4),
        _ModeChip(
            icon: Icons.view_column_outlined,
            label: 'Cột',
            isSelected: displayMode == TranslationDisplayMode.sideBySide,
            color: primaryColor,
            onTap: () => onChanged(TranslationDisplayMode.sideBySide)),
        const SizedBox(width: 4),
        Tooltip(
          message: context.uiText(
            'Trộn 80/20: nền 80% + từ chèn 20%',
          ),
          child: _ModeChip(
            icon: Icons.blur_on_outlined,
            label: context.uiText('Trộn'),
            isSelected: displayMode == TranslationDisplayMode.mixed8020,
            color: primaryColor,
            onTap: () => onChanged(TranslationDisplayMode.mixed8020),
          ),
        ),
      ],
    );
  }
}

/// I4U-20-80 — nút đảo chiều Trộn 80/20: nền = bản dịch ↔ nền = văn bản gốc.
/// Chỉ hiện khi đang ở chế độ Trộn 80/20 (xem [_LayoutSelector]).
class Mixed8020DirectionButton extends StatelessWidget {
  final Color primaryColor;

  const Mixed8020DirectionButton({super.key, required this.primaryColor});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    return IconButton(
      key: const Key('translation-mixed-8020-direction-button'),
      tooltip: context.uiText('Đổi chiều nền và từ chèn'),
      isSelected: tp.mixed8020Inverse,
      onPressed: () => tp.setMixed8020Inverse(!tp.mixed8020Inverse),
      icon: const Icon(Icons.swap_horiz),
      color: tp.mixed8020Inverse ? primaryColor : Colors.grey,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// I4U-20-80 — nút chọn chế độ trộn: chèn (chèn từ mới cạnh từ nền) ↔ thay
/// thế (từ mới ghi đè từ nền tại vị trí tương ứng). Chỉ hiện khi đang ở
/// chế độ Trộn 80/20 (xem [_LayoutSelector]).
class Mixed8020ReplaceButton extends StatelessWidget {
  final Color primaryColor;

  const Mixed8020ReplaceButton({super.key, required this.primaryColor});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    return IconButton(
      key: const Key('translation-mixed-8020-replace-button'),
      tooltip: context.uiText('Trộn: thay thế từ hay chèn từ'),
      isSelected: tp.mixed8020Replace,
      onPressed: () => tp.setMixed8020Replace(!tp.mixed8020Replace),
      icon: const Icon(Icons.format_size),
      color: tp.mixed8020Replace ? primaryColor : Colors.grey,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _ModeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _ModeChip(
      {required this.icon,
      required this.label,
      required this.isSelected,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : AppColors.textMuted),
        ),
        child: Row(
          children: [
            Icon(icon, size: 12, color: isSelected ? color : Colors.grey),
            const SizedBox(width: 3),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: isSelected ? color : Colors.grey,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}

class TranslationLineDisplay extends StatelessWidget {
  final String originalText;
  final String? translatedText;
  final TranslationDisplayMode displayMode;
  final Widget originalWidget;
  final TextStyle? translationStyle;
  final TextAlign? textAlign;
  final bool blurTranslation;
  final AppLanguage? targetLanguage;

  /// I4U-20-80 — chiều nền của chế độ Trộn 80/20 (false = nền là văn bản
  /// gốc, chèn từ bản dịch; true = nền là bản dịch, chèn từ văn bản gốc).
  final bool mixed8020Inverse;

  /// I4U-20-80 — chế độ trộn: chèn từ mới cạnh từ nền (false) hay thay
  /// thế từ nền bằng từ mới tại vị trí tương ứng (true).
  final bool mixed8020Replace;

  /// Màu tô các từ khóa đã chèn trong chế độ Trộn 80/20 (mặc định jade).
  final Color? mixedKeywordColor;

  /// Foreground of the surrounding reader surface; null keeps legacy white.
  final Color? mixedBaseColor;

  const TranslationLineDisplay({
    super.key,
    required this.originalText,
    this.translatedText,
    required this.displayMode,
    required this.originalWidget,
    this.translationStyle,
    this.textAlign,
    this.blurTranslation = false,
    this.targetLanguage,
    this.mixed8020Inverse = false,
    this.mixed8020Replace = false,
    this.mixedKeywordColor,
    this.mixedBaseColor,
  });

  @override
  Widget build(BuildContext context) {
    final hasTranslation = translatedText != null && translatedText!.isNotEmpty;
    final targetLanguage = this.targetLanguage ?? TranslationService().targetLanguage;

    if (displayMode == TranslationDisplayMode.hidden) return originalWidget;

    if (displayMode == TranslationDisplayMode.mixed8020) {
      return _MixedTranslationText(
        originalText: originalText,
        translatedText: translatedText,
        inverse: mixed8020Inverse,
        replace: mixed8020Replace,
        blurTranslation: blurTranslation,
        originalWidget: originalWidget,
        keywordColor: mixedKeywordColor ?? AppColors.jade,
        baseColor: mixedBaseColor,
        translationStyle: translationStyle,
        textAlign: textAlign,
        targetLanguage: targetLanguage,
      );
    }

    if (displayMode == TranslationDisplayMode.stackedBelow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          originalWidget,
          if (hasTranslation) ...[
            const SizedBox(height: 6),
            _TranslationText(
              text: translatedText!,
              blurred: blurTranslation,
              language: targetLanguage,
              style: translationStyle,
              textAlign: textAlign,
            ),
          ],
        ],
      );
    }

    // Side by side
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: originalWidget),
          Container(
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              color: Colors.white10),
          Expanded(
            child: hasTranslation
                ? _TranslationText(
                    text: translatedText!,
                    blurred: blurTranslation,
                    language: targetLanguage,
                    style: translationStyle,
                    textAlign: textAlign,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _TranslationText extends StatefulWidget {
  final String text;
  final bool blurred;
  final AppLanguage language;
  final TextStyle? style;
  final TextAlign? textAlign;

  const _TranslationText({
    required this.text,
    this.blurred = false,
    required this.language,
    this.style,
    this.textAlign,
  });

  @override
  State<_TranslationText> createState() => _TranslationTextState();
}

class _TranslationTextState extends State<_TranslationText> {
  bool _revealed = false;

  @override
  void didUpdateWidget(covariant _TranslationText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.blurred != widget.blurred) {
      _revealed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = widget.language.translationCode == 'AR';
    final hidden = widget.blurred && !_revealed;
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.035)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.language.flag, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              widget.text,
              textDirection: isRtl ? TextDirection.rtl : null,
              textAlign: isRtl ? TextAlign.right : widget.textAlign,
              style: hidden
                  ? (widget.style ?? const TextStyle(fontSize: 13)).copyWith(
                      color: const Color(0x33FFFFFF),
                      shadows: const [Shadow(color: Colors.white70, blurRadius: 7),
                        Shadow(color: Colors.white70, blurRadius: 7)],
                    )
                  : widget.style ??
                  TextStyle(
                    fontSize: 13,
                    color: Colors.grey[400],
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
            ),
          ),
        ],
      ),
    );
    if (!widget.blurred) return content;
    return Semantics(
      button: true,
      label: context.uiText(hidden
          ? 'Bấm để hiện bản dịch.' : 'Bấm để làm mờ bản dịch.'),
      child: InkWell(
        onTap: () => setState(() => _revealed = !_revealed),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            hidden ? ExcludeSemantics(child: content) : content,
            Text(context.uiText(hidden
                ? 'Bấm để hiện bản dịch.' : 'Bấm để làm mờ bản dịch.'),
                style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}


/// I4U-20-80 — hiển thị dòng trộn 80/20.
///
/// Trình bày: dòng trộn là nội dung chính, các từ khóa của ngôn ngữ mới được
/// tô màu nổi bật; chạm dòng để hiện nguyên bản + bản dịch phía dưới (kiểu
/// "bật – tắt" như làm mờ bản dịch) — theo phương pháp "quen thuộc lây cho
/// xa lạ": ý nghĩa, âm thanh và chữ viết của từ mới xuất hiện cùng ngữ cảnh
/// nhiều lần.
class _MixedTranslationText extends StatefulWidget {
  final String originalText;
  final String? translatedText;
  final bool inverse;

  /// true = từ mới thay thế (ghi đè) từ nền tại vị trí tương ứng;
  /// false = chèn từ mới cạnh từ nền.
  final bool replace;
  final bool blurTranslation;
  final Widget originalWidget;
  final Color keywordColor;
  final Color? baseColor;
  final TextStyle? translationStyle;
  final TextAlign? textAlign;
  final AppLanguage targetLanguage;

  const _MixedTranslationText({
    required this.originalText,
    required this.translatedText,
    required this.inverse,
    required this.replace,
    required this.blurTranslation,
    required this.originalWidget,
    required this.keywordColor,
    this.baseColor,
    this.translationStyle,
    this.textAlign,
    required this.targetLanguage,
  });

  @override
  State<_MixedTranslationText> createState() => _MixedTranslationTextState();
}

class _MixedTranslationTextState extends State<_MixedTranslationText> {
  bool _revealed = false;

  @override
  void didUpdateWidget(covariant _MixedTranslationText oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Thay đổi nguồn hoặc chiều ⇒ bỏ trạng thái bật đã cũ.
    if (oldWidget.originalText != widget.originalText ||
        oldWidget.translatedText != widget.translatedText ||
        oldWidget.inverse != widget.inverse ||
        oldWidget.replace != widget.replace) {
      _revealed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.inverse ? widget.translatedText : widget.originalText;
    final inserted = widget.inverse ? widget.originalText : widget.translatedText;

    final bg = background?.trim() ?? '';
    final ins = inserted?.trim() ?? '';
    if (bg.isEmpty || ins.isEmpty) return widget.originalWidget;

    // I4U-20-80 — ANDROID-1.37.0-TRỘN-TRẮNG: trên thiết bị thật, chọn «Trộn»
    // hiện nền trắng tinh che hết chữ. Truyền thống: một exception KHÔNG
    // được bắt trong build ⇒ release mode (không assert) hiện frame trắng
    // phủ kín cả màn. Dữ liệu thật có thể chạm rìa mà test widget không
    // phủ (độ dài bất thường, ký tự đặc biệt, span lệch) ⇒ bọc toàn bộ
    // dựng dòng trộn trong try/catch + KIỂM TRA span: có gì sai ⇒ FALLBACK
    // về nguyên bản (widget đã biết tốt) thay vì phá hỏng cây build.
    final result = _buildMixedSafely(bg, ins, replace: widget.replace);
    if (result == null || !result.hasKeywords) return widget.originalWidget;

    final baseStyle = TextStyle(
      fontSize: 15,
      color: widget.baseColor ?? Colors.white,
      height: 1.5,
    );
    final keywordStyle = baseStyle.copyWith(
      color: widget.keywordColor,
      fontWeight: FontWeight.w700,
    );
    // Làm mờ bản dịch ⇒ từ chèn cũng mờ theo (chế độ ôn: chỉ nền, không
    // xem từ mới), chạm để hiện lại.
    final blurredKeywordStyle = baseStyle.copyWith(
      color: widget.keywordColor.withValues(alpha: 0.35),
      fontWeight: FontWeight.w700,
      shadows: const [
        Shadow(color: Colors.white70, blurRadius: 7),
        Shadow(color: Colors.white70, blurRadius: 7),
      ],
    );

    final children = <InlineSpan>[];
    var cursor = 0;
    for (final span in result.keywords) {
      if (span.start > cursor) {
        children.add(TextSpan(
          text: result.text.substring(cursor, span.start),
          style: baseStyle,
        ));
      }
      children.add(TextSpan(
        text: result.text.substring(span.start, span.end),
        style: widget.blurTranslation ? blurredKeywordStyle : keywordStyle,
      ));
      cursor = span.end;
    }
    if (cursor < result.text.length) {
      children.add(TextSpan(
        text: result.text.substring(cursor),
        style: baseStyle,
      ));
    }

    final mixedView = InkWell(
      onTap: () => setState(() => _revealed = !_revealed),
      child: material.Text.rich(
        TextSpan(children: children, style: baseStyle),
        textAlign: widget.textAlign,
      ),
    );

    if (!_revealed) {
      return Semantics(
        button: true,
        label: context.uiText(
          widget.blurTranslation
              ? 'Bấm để hiện từ chèn.'
              : 'Bấm để hiện nguyên bản và bản dịch.',
        ),
        child: widget.blurTranslation
            ? ExcludeSemantics(child: mixedView)
            : mixedView,
      );
    }

    // Đã bật: dòng trộn + nguyên bản + bản dịch cùng hiện (lặp lại nhiều
    // lần theo phương pháp «quen thuộc lây cho xa lạ»); chạm dòng trộn để
    // thu lại.
    final revealedMixedView = Semantics(
      button: true,
      label: context.uiText('Bấm để ẩn nguyên bản và bản dịch.'),
      child: mixedView,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        revealedMixedView,
        const SizedBox(height: 6),
        widget.originalWidget,
        if (widget.translatedText != null &&
            widget.translatedText!.isNotEmpty) ...[
          const SizedBox(height: 6),
          _TranslationText(
            text: widget.translatedText!,
            blurred: widget.blurTranslation,
            language: widget.targetLanguage,
            style: widget.translationStyle,
            textAlign: widget.textAlign,
          ),
        ],
      ],
    );
  }

  /// I4U-20-80 — dựng dòng trộn an toàn: bọc `buildMixed8020` trong try/catch
  /// và KIỂM TRA các span trước khi dùng. Bất kỳ rủi ro nào (data thật chạm
  /// rìa: độ dài bất thường / ký tự đặc biệt / span lệch vị trí) ⇒ trả null
  /// để caller FALLBACK về `widget.originalWidget`, không để exception phá
  /// hỏng cây build (release mode hiện frame trắng — ANDROID-1.37.0-TRỘN-TRẮNG).
  MixedLanguage8020Result? _buildMixedSafely(
    String bg,
    String ins, {
    bool replace = false,
  }) {
    MixedLanguage8020Result? result;
    try {
      result = buildMixed8020(bg, ins, replace: replace);
    } catch (_) {
      return null;
    }
    if (!result.hasKeywords) return result;
    // Validate: span phải nằm trong text, có độ dài > 0, và không chồng lấn
    // hay ngược thứ tự (substring(cursor, span.start) sẽ throw RangeError
    // nếu span.start < cursor hoặc vượt độ dài text).
    final text = result.text;
    final valid = <MixedKeywordSpan>[];
    var cursor = 0;
    for (final span in result.keywords) {
      if (span.start < cursor ||
          span.end <= span.start ||
          span.end > text.length) {
        return null;
      }
      valid.add(span);
      cursor = span.end;
    }
    return MixedLanguage8020Result(text: text, keywords: valid);
  }
}

/// Nhãn nhỏ trong khối "Engine đang hiện hành" (trạng thái thật, không phải
/// nút bấm) — tách ra để ba dòng trạng thái không phải lặp code trang trí.
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }
}

/// PSRC-238 / ADR-0031 (3b): nguồn trùng đích ⇒ một dòng đề nghị kèm nút,
/// thay cho dòng lỗi đỏ mà người dùng không biết làm gì tiếp.
class _SamePairSuggestion extends StatelessWidget {
  final AppLanguage suggestion;
  final Color primaryColor;
  final ValueChanged<AppLanguage> onAccept;

  const _SamePairSuggestion({
    required this.suggestion,
    required this.primaryColor,
    required this.onAccept,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('translation-same-pair-suggestion'),
      padding: const EdgeInsets.only(top: 4),
      // Wrap: màn hẹp (320 dp) hoặc tên ngôn ngữ dài thì nút tự xuống dòng,
      // không cắt cụt câu giải thích.
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info_outline, size: 14, color: Colors.amber),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  context.uiText(
                    'Ngôn ngữ nguồn và ngôn ngữ đích đang giống nhau.',
                  ),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: () => onAccept(suggestion),
            style: TextButton.styleFrom(
              foregroundColor: primaryColor,
              // Vùng chạm 48 dp dù chữ nhỏ.
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            // Cờ đứng ngoài chuỗi dịch: khoá i18n là «Dịch sang {value0}».
            child: Text(
              '${suggestion.flag} '
              '${context.uiText('Dịch sang ${suggestion.nativeName}')}',
            ),
          ),
        ],
      ),
    );
  }
}
