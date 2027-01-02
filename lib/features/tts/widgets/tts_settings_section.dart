// ignore_for_file: deprecated_member_use, use_build_context_synchronously
// lib/features/tts/widgets/tts_settings_section.dart

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/screens/settings/ai_providers_screen.dart';
import 'package:in4up_ai/in4up_ai.dart';

import 'package:in4up_stt/sherpa_model_manager.dart';
import 'package:in4up_stt/tts/sherpa_piper_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_model_files.dart';
import 'package:in4up_stt/tts/vieneu_tts_core.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart';

import '../edge_voice_prefs.dart';
import '../engines/vieneu_tts_engine.dart';
import '../voice_metadata_display.dart';
import '../vieneu_g2p_dictionary.dart';
import '../engines/edge_tts_engine.dart';
import 'voice_clone_section.dart';
import 'reader_voice_tile.dart';
import '../engines/tts_engine.dart';
import '../piper_voice_prefs.dart';
import '../tts_service.dart';
import '../vieneu_render/vieneu_render_screen.dart';
import 'vieneu_pack_card.dart';
import 'vieneu_speed_panel.dart';
import 'package:provider/provider.dart' show Provider;
import '../../../providers/text_provider.dart';
import '../../../services/saf_model_folder_service.dart';
import '../tts_settings.dart';

/// PSRC-187 (audit 1.27.0) — câu báo khi KHÔNG nạp được thư viện native của
/// VieNeu-TTS: model đã import cũng chưa đọc được và `TtsService` sẽ chuyển
/// sang engine kế tiếp. Trước đây màn này chỉ hiện "Đã có model" nên người
/// dùng tưởng VieNeu đang được dùng.
///
/// PSRC-VIENEU-WIN · ADR-0091: tách hai trường hợp. Câu cũ "Bản cài này chưa
/// kèm engine…" hiện cả trên Windows — nơi lẽ ra phải có engine — nên người
/// dùng tưởng tải nhầm bản. Nay Android arm64 + Windows x64 ĐÓNG GÓI engine
/// (CI chặn phát hành thiếu lib) ⇒ thiếu = bản cài hỏng; nền tảng khác ⇒ chưa
/// hỗ trợ, chỉ đường sang Piper/Edge.
///
/// Là hằng số để test khoá đúng chuỗi này vào bảng dịch (rule #5).
const String kVieneuNativeMissingNotice =
    'Không nạp được engine VieNeu-TTS đi kèm bản cài — cài lại bản phát hành '
    'chính thức. Trong lúc đó, khi VieNeu được ưu tiên, app đọc bằng nguồn '
    'phát kế tiếp.';

/// Câu báo trên nền tảng không đóng gói engine VieNeu (Linux, macOS, iOS).
const String kVieneuUnsupportedPlatformNotice =
    'VieNeu-TTS chỉ có trên Android (arm64) và Windows (x64). Trên nền tảng '
    'này app đọc bằng Piper (ngoại tuyến) hoặc Edge (trực tuyến).';

/// Widget cài đặt TTS - nhúng vào Settings sheet hiện có
class TtsSettingsSection extends StatefulWidget {
  final Color primaryColor;

  const TtsSettingsSection({
    super.key,
    this.primaryColor = AppColors.jade,
  });

  @override
  State<TtsSettingsSection> createState() => _TtsSettingsSectionState();
}

class _TtsSettingsSectionState extends State<TtsSettingsSection> {
  final _ttsService = TtsService();
  bool _edgeOpen = true;
  bool _vieneuOpen = false;
  bool _vieneuModelSetupOpen = false;
  bool _vieneuCloneOpen = false;
  bool _piperOpen = false;
  bool _readerOverridesOpen = false;
  bool _diagnosticsOpen = false;
  bool _licensesOpen = false;
  int _cacheRefreshToken = 0;

  @override
  void initState() {
    super.initState();
    AiProviderStore.instance.ensureLoaded();
  }

  /// PSRC-VIENEU-RENDER · ADR-0091: Cài đặt chỉ còn LIÊN KẾT tới «Tạo bản
  /// đọc» (lối vào chính ở ngăn «Đọc» của tab Đọc và chip ở tab Nghe). Có văn
  /// bản đang mở ⇒ dùng nó; chưa có ⇒ màn cho dán văn bản.
  void _openVieneuRender() {
    TextProvider? provider;
    try {
      provider = Provider.of<TextProvider>(context, listen: false);
    } catch (_) {
      provider = null; // màn cài đặt mở ngoài cây Provider (test/desktop)
    }
    final lines = provider?.lines ?? const [];
    openVieneuRenderScreen(
      context,
      text: lines.map((line) => line.content).join('\n'),
      title: lines.isEmpty ? null : provider?.currentDocument?.title,
    );
  }

  bool _isLegacyHiddenEngine(TtsEngineInfo engine) {
    if (engine.id == 'zalo_tts') {
      return _ttsService.zaloApiKey == null ||
          _ttsService.zaloApiKey!.trim().isEmpty;
    }
    if (engine.id == 'fpt_tts') {
      return _ttsService.fptApiKey == null ||
          _ttsService.fptApiKey!.trim().isEmpty;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _ttsService,
      builder: (context, _) {
        final visibleEngines = _ttsService.engineOrder
            .where((e) => !_isLegacyHiddenEngine(e))
            .toList(growable: false);
        final hiddenEngines = _ttsService.engineOrder
            .where(_isLegacyHiddenEngine)
            .toList(growable: false);
        final enabledEngines =
            visibleEngines.where((e) => e.isEnabled).toList(growable: false);
        final primaryEngine =
            enabledEngines.isNotEmpty ? enabledEngines.first : null;
        final overrideCount = TtsReader.values
            .where((r) => _ttsService.preferenceFor(r) != null)
            .length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── TẦNG 1: TỔNG QUAN NGUỒN PHÁT & CHẾ ĐỘ MẠNG (ADR-0062) ──
            _AppleSectionCaption(
              icon: Icons.graphic_eq_rounded,
              title: l10n.ttsSharedSettings,
              color: widget.primaryColor,
            ),
            const SizedBox(height: 8),
            _ActiveRoutingSummaryCard(
              key: const Key('tts-active-routing-card'),
              primaryEngine: primaryEngine,
              enabledCount: enabledEngines.length,
              totalCount: visibleEngines.length,
              priority: _ttsService.priority,
              lastUsedEngine: _ttsService.lastUsedEngine,
              accentColor: widget.primaryColor,
            ),
            const SizedBox(height: 12),
            _AppleInsetCard(
              child: _PrioritySelector(
                current: _ttsService.priority,
                color: widget.primaryColor,
                onChanged: (p) {
                  _ttsService.setPriority(p);
                },
              ),
            ),
            const SizedBox(height: 12),
            // TTS-CLEAN-001 — mặc định đọc NỘI DUNG (bỏ **, #, gạch đầu
            // dòng, số trang, đường dẫn, chú thích [1], emoji). Áp dụng cho
            // mọi nơi đọc và «Tạo bản đọc».
            _AppleInsetCard(
              child: SwitchListTile(
                key: const Key('tts-verbatim-switch'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                // I4U-SWITCH-TONE-001: KHÔNG đặt activeColor ở đây.
                // `activeColor` đổi màu THUMB, còn track vẫn lấy jade từ
                // `SwitchThemeData`. Đặt activeColor = jade ⇒ thumb jade trên
                // track jade = tương phản 1.00:1, thumb biến mất. Bỏ đi để
                // theme áp dụng thumb `glassDeep` (#06121E trên jade = 10.53:1).
                value: !_ttsService.cleanSpeechText,
                onChanged: (verbatim) =>
                    _ttsService.setCleanSpeechText(!verbatim),
                title: Text(
                  context.uiText('Đọc nguyên văn'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  context.uiText('Tắt (khuyên dùng): chỉ đọc nội dung — bỏ qua ký hiệu trình bày như ** # gạch đầu dòng, số trang, đường dẫn, chú thích [1] và emoji. Bật: đọc đúng từng ký tự trong văn bản.'),
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── TẦNG 2: THỨ TỰ NGUỒN PHÁT & DỰ PHÒNG ──
            _AppleSectionCaption(
              icon: Icons.swap_vert_rounded,
              title: context.uiText('Thứ tự nguồn phát & dự phòng'),
              color: widget.primaryColor,
            ),
            const SizedBox(height: 8),
            _AppleInsetCard(
              child: _EngineOrderSection(
                engines: visibleEngines,
                color: widget.primaryColor,
                onReorder: (engines) {
                  _ttsService.reorderEngines([...engines, ...hiddenEngines]);
                },
                onToggle: (id, enabled) {
                  _ttsService.toggleEngine(id, enabled);
                },
              ),
            ),
            const SizedBox(height: 20),

            // ── TẦNG 3: GIỌNG ĐỌC & MÔ HÌNH THEO BỘ MÁY (PROGRESSIVE DISCLOSURE) ──
            _AppleSectionCaption(
              icon: Icons.record_voice_over_rounded,
              title: context.uiText('Giọng đọc & mô hình theo bộ máy'),
              color: widget.primaryColor,
            ),
            const SizedBox(height: 8),

            // 3A. Microsoft Edge Neural (mở sẵn mặc định — đa ngôn ngữ, không cần cài model)
            _AppleDisclosureCard(
              tapKey: const Key('tts-group-edge'),
              icon: Icons.cloud_done_rounded,
              accentColor: widget.primaryColor,
              title: 'Microsoft Edge Neural',
              summary: context.uiText(
                'Đa ngôn ngữ tự nhiên · Chọn giọng riêng hoặc ghim giọng',
              ),
              open: _edgeOpen,
              onToggle: () => setState(() => _edgeOpen = !_edgeOpen),
              child: EdgeVoicePicker(
                onVoiceChanged: () async {
                  if (_ttsService.isSpeaking) {
                    await _ttsService.stop();
                  }
                },
              ),
            ),
            const SizedBox(height: 10),

            // 3B. VieNeu-TTS (Tiếng Việt Neural On-Device + Model GGUF + Voice Clone)
            _AppleDisclosureCard(
              tapKey: const Key('tts-group-vieneu'),
              icon: Icons.memory_rounded,
              accentColor: widget.primaryColor,
              title: 'VieNeu-TTS (On-Device)',
              summary: context.uiText(
                'Giọng Việt neural ngoại tuyến · Nghe thử, model .gguf & tạo giọng',
              ),
              open: _vieneuOpen,
              onToggle: () => setState(() => _vieneuOpen = !_vieneuOpen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Keep the voice control above the long model setup section.
                  const _VieneuVoicePicker(),
                  const SizedBox(height: 10),
                  // PSRC-VIENEU-SPEED / ADR-0083: tốc độ tạo giọng THẬT của
                  // máy này + lối vào «Tạo bản đọc» (render trước rồi nghe).
                  VieneuSpeedPanel(onCreateRendering: _openVieneuRender),
                  const SizedBox(height: 14),
                  _AppleSubDisclosureBar(
                    tapKey: const Key('tts-sub-vieneu-model'),
                    icon: Icons.downloading_rounded,
                    title: context.uiText('Mô hình .gguf & Từ điển phát âm'),
                    subtitle: context.uiText(
                      'Import Q8_0 / bf16, tải sea_g2p.bin & nạp giọng mẫu',
                    ),
                    open: _vieneuModelSetupOpen,
                    onTap: () => setState(
                      () => _vieneuModelSetupOpen = !_vieneuModelSetupOpen,
                    ),
                  ),
                  if (_vieneuModelSetupOpen) ...[
                    const SizedBox(height: 10),
                    // PSRC-183: không dùng const — cần rebuild khi TtsService notify sau import
                    _VieneuModelImportSection(
                      // Khi import xong, picker bên trên phải reload danh sách giọng.
                      onVoicesChanged: () => _ttsService.notifyVoicesChanged(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _AppleSubDisclosureBar(
                    tapKey: const Key('tts-sub-vieneu-clone'),
                    icon: Icons.mic_external_on_rounded,
                    title: context.uiText('Tạo giọng cá nhân (Voice Clone)'),
                    subtitle: context.uiText(
                      'Thu âm hoặc nhập WAV để nhân bản giọng đọc tiếng Việt',
                    ),
                    open: _vieneuCloneOpen,
                    onTap: () => setState(
                      () => _vieneuCloneOpen = !_vieneuCloneOpen,
                    ),
                  ),
                  if (_vieneuCloneOpen) ...[
                    const SizedBox(height: 10),
                    VoiceCloneSection(
                      primaryColor: widget.primaryColor,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 3C. Piper / Sherpa Offline Neural
            _AppleDisclosureCard(
              tapKey: const Key('tts-group-piper'),
              icon: Icons.offline_bolt_rounded,
              accentColor: widget.primaryColor,
              title: 'Piper Neural (Sherpa Offline)',
              summary: context.uiText(
                'Giọng đọc ngoại tuyến đa ngôn ngữ đã import trong máy',
              ),
              open: _piperOpen,
              onToggle: () => setState(() => _piperOpen = !_piperOpen),
              child: const _PiperVoicePicker(),
            ),
            const SizedBox(height: 20),

            // ── TẦNG 4: GHI ĐÈ THEO NƠI ĐỌC (READ · TIPIṬAKA · WEB · PDF) ──
            _AppleSectionCaption(
              icon: Icons.tune_rounded,
              title: l10n.ttsReaderOverrides,
              color: widget.primaryColor,
            ),
            const SizedBox(height: 8),
            _AppleDisclosureCard(
              tapKey: const Key('tts-group-reader-overrides'),
              icon: Icons.auto_stories_rounded,
              accentColor: widget.primaryColor,
              title: l10n.ttsReaderOverrides,
              summary: overrideCount == 0
                  ? l10n.ttsInherit
                  : context.uiText(
                      'Đang ghi đè $overrideCount / ${TtsReader.values.length} trình đọc',
                    ),
              badgeText: overrideCount > 0 ? '$overrideCount' : null,
              open: _readerOverridesOpen,
              onToggle: () => setState(
                () => _readerOverridesOpen = !_readerOverridesOpen,
              ),
              child: Column(
                children: [
                  for (var i = 0; i < TtsReader.values.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        color: AppColors.borderSubtle,
                        height: 1,
                        indent: 54,
                      ),
                    ReaderVoiceTile(TtsReader.values[i]),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── TẦNG 5: MÁY CHỦ API, BỘ NHỚ ĐỆM & CHẨN ĐOÁN ──
            _AppleSectionCaption(
              icon: Icons.cloud_sync_rounded,
              title: context.uiText('Máy chủ API, Bộ nhớ đệm & Chẩn đoán'),
              color: widget.primaryColor,
            ),
            const SizedBox(height: 8),
            _AppleInsetCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── SERVER & API (PSRC-18: đồng bộ 1 nơi với Home Server & API) ──
                  ServerApiSyncSection(
                    color: widget.primaryColor,
                    onConfiguredChanged: () {
                      if (mounted) setState(() {});
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: AppColors.borderSubtle, height: 1),
                  ),
                  _CacheSection(
                    key: ValueKey('tts-cache-$_cacheRefreshToken'),
                    color: widget.primaryColor,
                    onCleared: () {
                      if (mounted) {
                        setState(() => _cacheRefreshToken++);
                      }
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: AppColors.borderSubtle, height: 1),
                  ),
                  _AppleSubDisclosureBar(
                    tapKey: const Key('tts-sub-engine-diagnostics'),
                    icon: Icons.monitor_heart_outlined,
                    title: context.uiText('Kiểm tra trạng thái nguồn phát'),
                    subtitle: context.uiText(
                      'Xác minh kết nối mạng, giọng máy và mô hình offline',
                    ),
                    open: _diagnosticsOpen,
                    onTap: () =>
                        setState(() => _diagnosticsOpen = !_diagnosticsOpen),
                  ),
                  if (_diagnosticsOpen) ...[
                    const SizedBox(height: 10),
                    _EngineStatusSection(color: widget.primaryColor),
                  ],
                  const SizedBox(height: 8),
                  _AppleSubDisclosureBar(
                    tapKey: const Key('tts-sub-licenses'),
                    icon: Icons.verified_user_outlined,
                    title: l10n.ttsLicenseSection,
                    subtitle: 'audio.cpp · VieNeu-TTS (Apache 2.0)',
                    open: _licensesOpen,
                    onTap: () => setState(() => _licensesOpen = !_licensesOpen),
                  ),
                  if (_licensesOpen) ...[
                    const SizedBox(height: 8),
                    _LicenseSection(color: widget.primaryColor),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════
// APPLE HIG SPOKEN CONTENT CHROME (ADR-0062)
// ═══════════════════════════════════════════

class _AppleSectionCaption extends StatelessWidget {
  const _AppleSectionCaption({
    required this.icon,
    required this.title,
    required this.color,
  });

  final IconData icon;
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color.withValues(alpha: 0.9)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppleInsetCard extends StatelessWidget {
  const _AppleInsetCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      // I4U-SWITCH-TONE-001 (vòng 3): thẻ này TÔ NỀN, mà `ListTile`/
      // `SwitchListTile`/`ExpansionTile` vẽ gợn sóng chạm lên `Material` gần
      // nhất — nằm NGOÀI nền này ⇒ gợn sóng bị nền che, người dùng chạm mà
      // không thấy phản hồi. Flutter khẳng định đúng chuyện đó
      // («ListTile background color or ink splashes may be invisible»).
      // Widget test mới bắt được; cách sửa theo đúng khuyến nghị của
      // Flutter: cho nội dung một `Material` trong suốt của riêng nó.
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}

class _ActiveRoutingSummaryCard extends StatelessWidget {
  const _ActiveRoutingSummaryCard({
    super.key,
    required this.primaryEngine,
    required this.enabledCount,
    required this.totalCount,
    required this.priority,
    required this.lastUsedEngine,
    required this.accentColor,
  });

  final TtsEngineInfo? primaryEngine;
  final int enabledCount;
  final int totalCount;
  final TtsPriority priority;
  final String lastUsedEngine;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final activeTitle = primaryEngine == null
        ? context.uiText('Chưa bật nguồn phát nào')
        : context.uiText(primaryEngine!.name);
    final isOffline = primaryEngine != null && !primaryEngine!.isOnline;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.16),
            AppSurfaceTone.elevated,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isOffline
                      ? Icons.memory_rounded
                      : Icons.spatial_audio_off_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.uiText('Nguồn phát ưu tiên #1'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  context.uiText('$enabledCount/$totalCount bật'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _SummaryPill(
                icon: priority.icon,
                label: context.uiText(priority.label),
                color: accentColor,
              ),
              if (primaryEngine != null)
                _SummaryPill(
                  icon: isOffline ? Icons.offline_pin_outlined : Icons.wifi,
                  label: context.uiText(
                    isOffline ? 'Ngoại tuyến (On-device)' : 'Trực tuyến',
                  ),
                  color: isOffline ? AppColors.success : accentColor,
                ),
              if (lastUsedEngine.trim().isNotEmpty)
                _SummaryPill(
                  icon: Icons.history_rounded,
                  label:
                      '${AppLocalizations.of(context).ttsLastPlayback}: $lastUsedEngine',
                  color: AppColors.textMuted,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Conditional-build Apple HIG disclosure card (no AnimatedSize / ExpansionTile
/// to guarantee zero Mali/Adreno black-surface artifacts).
class _AppleDisclosureCard extends StatelessWidget {
  const _AppleDisclosureCard({
    required this.tapKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.child,
    this.badgeText,
  });

  final Key tapKey;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String summary;
  final bool open;
  final VoidCallback onToggle;
  final Widget child;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: open
              ? accentColor.withValues(alpha: 0.45)
              : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: tapKey,
              borderRadius: BorderRadius.circular(16),
              onTap: onToggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 58),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 19, color: accentColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (badgeText != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          accentColor.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      badgeText!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        open
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: Colors.white54,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (open) ...[
            const Divider(color: AppColors.borderSubtle, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              // Cùng lý do như `_AppleInsetCard`: thẻ mở ra TÔ NỀN, nên nội
              // dung bên trong cần `Material` riêng thì gợn sóng chạm mới
              // hiện. Ca thật bắt được: danh sách giọng Edge dùng
              // `ExpansionTile`, chạm vào không có phản hồi nào.
              child: Material(
                type: MaterialType.transparency,
                child: child,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppleSubDisclosureBar extends StatelessWidget {
  const _AppleSubDisclosureBar({
    required this.tapKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.open,
    required this.onTap,
  });

  final Key tapKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: open ? 0.06 : 0.03),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  open
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: Colors.white54,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════
// PRIORITY SELECTOR
// ═══════════════════════════════════════════

class _PrioritySelector extends StatelessWidget {
  final TtsPriority current;
  final Color color;
  final ValueChanged<TtsPriority> onChanged;

  const _PrioritySelector({
    required this.current,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.uiText('Chế độ phát'),
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.uiText(current.description),
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: TtsPriority.values.map((p) {
            final isSelected = p == current;
            return Material(
              color: isSelected
                  ? color.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: Key('tts-priority-${p.name}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => onChanged(p),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? color.withValues(alpha: 0.8)
                            : AppColors.borderSubtle,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          p.icon,
                          size: 15,
                          color: isSelected ? color : AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        // I4U-SWITCH-TONE-001 (vòng 3): `Wrap` cấp cho con
                        // đúng bề ngang còn lại, nên nhãn KHÔNG bọc co giãn
                        // sẽ tràn. Đo được trên màn 320 px: tràn 21 px ở cỡ
                        // chữ thường, 165 px ở 1.3× và 309 px ở 2×.
                        // `Flexible` (không đặt maxLines) cho nhãn xuống
                        // dòng trong chip — giữ đủ chữ, hơn là cắt bằng
                        // dấu ba chấm ở chế độ chữ lớn.
                        Flexible(
                          child: Text(
                            context.uiText(p.label),
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════
// ENGINE ORDER (kéo thả)
// ═══════════════════════════════════════════

class _EngineOrderSection extends StatelessWidget {
  final List<TtsEngineInfo> engines;
  final Color color;
  final ValueChanged<List<TtsEngineInfo>> onReorder;
  final void Function(String id, bool enabled) onToggle;

  const _EngineOrderSection({
    required this.engines,
    required this.color,
    required this.onReorder,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // I4U-SWITCH-TONE-001 (vòng 3): hàng tiêu đề này tràn ngang trên màn
        // 320 px — 35 px ở cỡ chữ thường, 127 px ở 1.3× và 343 px ở 2×. Tiêu
        // đề có `Expanded` nên co được, nhưng câu gợi ý bên phải thì cứng,
        // và `Expanded` co tới 0 vẫn không đủ chỗ cho nó.
        //
        // Dùng `Wrap` chứ không cắt bằng dấu ba chấm: ở cỡ chữ lớn, câu này
        // là CHỖ DUY NHẤT nói cho người dùng biết có thể kéo đổi thứ tự —
        // cắt mất là mất luôn tính năng. Đủ chỗ thì vẫn nằm cùng hàng như
        // cũ, hẹp thì tự xuống dòng.
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              context.uiText('Thứ tự nguồn phát'),
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.drag_indicator_rounded,
                    size: 14, color: Colors.grey[500]),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    context.uiText('Nhấn giữ & kéo để đổi thứ tự'),
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        ReorderableListView.builder(
          key: const Key('tts_engine_priority_list'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: engines.length,
          onReorder: (oldIndex, newIndex) {
            final list = List<TtsEngineInfo>.from(engines);
            if (newIndex > oldIndex) newIndex--;
            final item = list.removeAt(oldIndex);
            list.insert(newIndex, item);
            onReorder(list);
          },
          itemBuilder: (context, index) {
            final engine = engines[index];
            final activeThumb = color.computeLuminance() > 0.32
                ? AppColors.glassDeep
                : AppColors.ivory;
            return Container(
              key: ValueKey(engine.id),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: engine.isEnabled
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: engine.isEnabled
                      ? color.withValues(alpha: 0.28)
                      : AppColors.borderSubtle,
                ),
              ),
              child: ListTile(
                dense: true,
                contentPadding:
                    const EdgeInsets.only(left: 4, right: 12, top: 2, bottom: 2),
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReorderableDragStartListener(
                      key: ValueKey('tts-engine-drag-${engine.id}'),
                      index: index,
                      child: Tooltip(
                        message:
                            context.uiText('Nhấn giữ & kéo để đổi thứ tự'),
                        child: Container(
                          width: 40,
                          height: 44,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.drag_indicator_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: engine.isEnabled
                            ? color.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        context.uiText('${index + 1}'),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: engine.isEnabled ? color : Colors.white38,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        context.uiText(engine.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: engine.isEnabled
                              ? AppColors.textPrimary
                              : Colors.white38,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // I4U-SWITCH-TONE-001 (vòng 3): huy hiệu Online/Offline
                    // trước đây cứng bề ngang. Tên engine co được, nhưng
                    // huy hiệu thì không ⇒ ở chữ lớn trên màn 320 px hàng
                    // tiêu đề tràn 10 px. Cho nó co theo, cắt ba chấm nếu
                    // hết chỗ — mất vài ký tự còn hơn vạch vàng-đen.
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          context
                              .uiText(engine.isOnline ? 'Online' : 'Offline'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: engine.isOnline
                                ? const Color(0xFF90CAF9)
                                : AppColors.success,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    context.uiText(engine.description),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                trailing: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Switch(
                    key: ValueKey('tts-engine-switch-${engine.id}'),
                    value: engine.isEnabled,
                    onChanged: (v) => onToggle(engine.id, v),
                    activeTrackColor: color,
                    activeThumbColor: activeThumb,
                    inactiveThumbColor: AppColors.ivory.withValues(alpha: 0.85),
                    inactiveTrackColor: AppSurfaceTone.base,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════
// SERVER & API (PSRC-18: đồng bộ 1 nơi với Home Server & API)
// ═══════════════════════════════════════════

@visibleForTesting
class ServerApiSyncSection extends StatelessWidget {
  final Color color;
  final VoidCallback onConfiguredChanged;

  const ServerApiSyncSection({
    super.key,
    required this.color,
    required this.onConfiguredChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: AiProviderStore.instance,
      builder: (context, _) {
        final store = AiProviderStore.instance;
        final ttsProviders = store.enabledProviders
            .where((p) => p.supports(AiRouteCapability.tts))
            .toList(growable: false);
        final active = store.resolveProvider(AiRouteCapability.tts) ??
            (ttsProviders.isNotEmpty ? ttsProviders.first : null);
        final hasTtsApi = active != null;
        final summary = hasTtsApi
            ? context.uiText(
                'Đang đồng bộ TTS: ${active.label}'
                '${(active.ttsModel != null && active.ttsModel!.trim().isNotEmpty) ? ' · ${active.ttsModel}' : ''}',
              )
            : context.uiText(
                'Đồng bộ chung với Server & API ở Home — quản lý tập trung tại một nơi',
              );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('tts-home-api-sync-card'),
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AiProvidersScreen(),
                ),
              );
              onConfiguredChanged();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: hasTtsApi
                      ? Colors.green.withValues(alpha: 0.4)
                      : color.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    hasTtsApi
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_sync_outlined,
                    size: 18,
                    color: hasTtsApi ? Colors.greenAccent : color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.aiProvidersEntryTitle,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          summary,
                          style: TextStyle(
                            fontSize: 11,
                            color: hasTtsApi
                                ? Colors.green[200]
                                : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Colors.grey[500],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════
// ENGINE STATUS
// ═══════════════════════════════════════════

class _EngineStatusSection extends StatelessWidget {
  final Color color;
  const _EngineStatusSection({required this.color});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, bool>>(
      future: TtsService().checkEngineStatus(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
            height: 30,
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        return Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ...snap.data!.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (e.value ? Colors.green : Colors.red)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      e.value ? Icons.check_circle : Icons.cancel,
                      size: 12,
                      color: e.value ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      e.key,
                      style: TextStyle(
                        fontSize: 11,
                        color: e.value ? Colors.green[200] : Colors.red[200],
                      ),
                    ),
                  ],
                ),
              );
            }),
            // Piper × = có thể đã có giọng neural nhưng THIẾU phonemizer
            // (espeak-ng-data) — giải thích ngay tại đây để không hiểu
            // nhầm là model hỏng (regression TTS-PIPER-001).
            if (snap.data!.entries
                .any((e) => e.key.contains('Piper') && !e.value))
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.info_outline,
                        size: 11, color: Colors.orange),
                    const SizedBox(width: 4),
                    Text(
                      'Piper × : chưa có giọng HOẶC thiếu phonemizer '
                      '(espeak-ng-data) — cài tại TTS → Quản lý model',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.orange[200],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════
// CACHE
// ═══════════════════════════════════════════

class _CacheSection extends StatelessWidget {
  final Color color;
  final VoidCallback? onCleared;

  const _CacheSection({
    super.key,
    required this.color,
    this.onCleared,
  });

  @override
  Widget build(BuildContext context) {
    final service = TtsService();

    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        service.getCacheSizeMB(),
        service.getCacheCount(),
      ]),
      builder: (context, snap) {
        final sizeMB = snap.data?[0] as double? ?? 0;
        final count = snap.data?[1] as int? ?? 0;

        return ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Row(
            children: [
              Icon(Icons.storage_rounded, size: 17, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.uiText('Bộ nhớ đệm âm thanh'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      context.uiText(
                        'Cache: $count files (${sizeMB.toStringAsFixed(1)} MB)',
                      ),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (count > 0)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: AppColors.danger,
                  ),
                  onPressed: () async {
                    await service.clearCache();
                    onCleared?.call();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.uiText('Đã xóa cache TTS!')),
                      ),
                    );
                  },
                  child: Text(
                    context.uiText('Xóa'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PiperVoicePicker extends StatefulWidget {
  const _PiperVoicePicker();

  @override
  State<_PiperVoicePicker> createState() => _PiperVoicePickerState();
}

class _PiperVoicePickerState extends State<_PiperVoicePicker> {
  Map<String, String> _selected = {};

  @override
  void initState() {
    super.initState();
    SherpaModelManager().initialize();
    PiperVoicePrefs.instance.all().then((v) {
      if (mounted) setState(() => _selected = v);
    });
  }

  String _langLabel(String code) {
    switch (code.toLowerCase()) {
      case 'vi-vn':
      case 'vi':
        return '🇻🇳 Tiếng Việt (vi-VN)';
      case 'en-us':
      case 'en':
        return '🇺🇸 Tiếng Anh (en-US)';
      case 'en-gb':
        return '🇬🇧 Tiếng Anh Anh (en-GB)';
      case 'zh-cn':
      case 'zh':
        return '🇨🇳 Tiếng Trung (zh-CN)';
      case 'fr-fr':
      case 'fr':
        return '🇫🇷 Tiếng Pháp (fr-FR)';
      case 'de-de':
      case 'de':
        return '🇩🇪 Tiếng Đức (de-DE)';
      case 'es-es':
      case 'es':
        return '🇪🇸 Tiếng Tây Ban Nha (es-ES)';
      case 'hi-in':
      case 'hi':
        return '🇮🇳 Tiếng Hindi (hi-IN)';
      case 'ja-jp':
      case 'ja':
        return '🇯🇵 Tiếng Nhật (ja-JP)';
      case 'ko-kr':
      case 'ko':
        return '🇰🇷 Tiếng Hàn (ko-KR)';
      case 'th-th':
      case 'th':
        return '🇹🇭 Tiếng Thái (th-TH)';
      case 'pi-in':
      case 'pi':
        return '🪷 Tiếng Pali (pi)';
      case 'sa-in':
      case 'sa':
        return '🕉️ Tiếng Sanskrit (sa)';
      case 'other':
        return '🌐 Khác / Tự do';
      default:
        return '🌐 $code';
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SherpaPiperInfo>(
      stream: SherpaModelManager().watchPiper(),
      initialData: SherpaModelManager().piperInfo,
      builder: (context, snap) {
        final voices = snap.data?.voices ?? const <PiperTtsVoice>[];
        if (voices.isEmpty) {
          return Text(
            context.uiText(
              'Chưa có giọng Piper. Import trong Quản lý Model AI (Home).',
            ),
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          );
        }
        final byLang = <String, List<PiperTtsVoice>>{};
        for (final v in voices) {
          // PSRC-230 — ưu tiên ngôn ngữ khai báo trong `<name>.onnx.json` để
          // nhóm ĐÚNG giọng mà engine sẽ dùng (tên giọng tự đặt có thể không
          // mang mã ngôn ngữ).
          var lang = v.languageCode.isNotEmpty
              ? v.languageCode
              : SherpaPiperTtsCore.langFromVoiceName(v.name);
          if (lang.isEmpty) {
            lang = 'other';
          } else {
            lang = PiperVoicePrefs.normalizeLang(lang);
          }
          byLang.putIfAbsent(lang, () => []).add(v);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('Giọng Piper theo ngôn ngữ'),
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[400],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.uiText(
                'Mỗi ngôn ngữ chọn 1 giọng đã import. Tự động ưu tiên phát khi dùng Sherpa TTS.',
              ),
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            for (final entry in byLang.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _langLabel(entry.key),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    for (final v in entry.value)
                      RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: v.name,
                        groupValue: _selected[entry.key] ??
                            (entry.value.length == 1 ? v.name : null),
                        activeColor: AppColors.success,
                        title: Text(
                          v.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                        onChanged: (name) async {
                          if (name == null) return;
                          // PSRC-230 — chỉ lưu vào kho giọng RIÊNG của Piper
                          // theo ngôn ngữ. Bản cũ còn gọi
                          // `TtsService().configure(voiceId: name)` (singleton)
                          // ⇒ ghi giọng Việt vào `_selectedVoiceId` DÙNG CHUNG
                          // ⇒ câu tiếng Anh cũng bị đọc bằng giọng đó.
                          await PiperVoicePrefs.instance
                              .setVoiceForLang(entry.key, name);
                          setState(() => _selected[entry.key] = name);
                        },
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// TTS-EDGE-VOICE-001 — bộ chọn giọng Microsoft Edge Neural theo ngôn ngữ.
///
/// Trước đây Edge luôn dùng giọng mặc định (vi-VN → HoaiMy, nữ) vì app chỉ có
/// picker cho Piper. Widget này dùng CATALOG OFFLINE đồng bộ
/// ([EdgeTtsEngine.catalogVoices]) — KHÔNG chờ mạng — nhóm theo ngôn ngữ,
/// radio từng giọng. Lưu vào [EdgeVoicePrefs] (TtsService đọc khi phát bằng
/// Edge). KHÔNG set `_selectedVoiceId` chung để không làm bẩn playback Piper/
/// Zalo/FPT (mỗi engine một kho giọng riêng).
@visibleForTesting
class EdgeVoicePicker extends StatefulWidget {
  final Future<void> Function()? onVoiceChanged;
  final bool loadLiveVoicesOnExpand;

  const EdgeVoicePicker({
    super.key,
    this.onVoiceChanged,
    this.loadLiveVoicesOnExpand = true,
  });

  @override
  State<EdgeVoicePicker> createState() => _EdgeVoicePickerState();
}

class _EdgeVoicePickerState extends State<EdgeVoicePicker> {
  Map<String, String> _selected = {};

  /// TTS-EDGE-VOICE-003 — trạng thái GHIM (xem [EdgeVoicePrefs]).
  bool _pinAll = false;
  String? _pinnedVoice;

  /// Giọng tường minh gần nhất người dùng vừa chạm — dùng làm giá trị mặc
  /// định khi bật ghim (bật ghim rồi mà ghim giọng nữ mặc định thì lại đúng
  /// triệu chứng đang sửa).
  String? _lastExplicitVoice;

  /// PSRC-18: chỉ hiển thị 8 ngôn ngữ tiêu biểu mặc định; phần còn lại nằm
  /// trong vùng mở rộng khi người dùng bấm xem thêm.
  bool _showMoreLanguages = false;
  bool _loadingLiveVoices = false;
  List<TtsVoice> _voices = EdgeTtsEngine.mergedCatalogVoices;

  @override
  void initState() {
    super.initState();
    EdgeVoicePrefs.instance.all().then((v) {
      if (mounted) setState(() => _selected = v);
    });
    EdgeVoicePrefs.instance.pinAllLanguages.then((v) {
      if (mounted) setState(() => _pinAll = v);
    });
    EdgeVoicePrefs.instance.pinnedVoice.then((v) {
      if (mounted) setState(() => _pinnedVoice = v);
    });
  }

  Future<void> _toggleMoreLanguages() async {
    final next = !_showMoreLanguages;
    setState(() => _showMoreLanguages = next);
    if (next && widget.loadLiveVoicesOnExpand && !_loadingLiveVoices) {
      _loadingLiveVoices = true;
      try {
        final merged = await EdgeTtsEngine().loadMergedCatalogVoices();
        if (mounted) {
          setState(() => _voices = merged);
        }
      } finally {
        _loadingLiveVoices = false;
      }
    }
  }

  /// Giọng sẽ ghim: giọng vừa chạm → giọng tiếng Việt đã chọn → giọng đầu
  /// danh mục (cùng giọng mặc định của app khi chưa chọn gì).
  String _voiceToPin() {
    final recent = _lastExplicitVoice;
    if (recent != null && recent.isNotEmpty) return recent;
    for (final key in const ['vi-VN', 'vi']) {
      final stored = _selected[key];
      if (stored != null && stored.isNotEmpty) return stored;
    }
    return EdgeTtsEngine.catalogVoices.first.id;
  }

  Future<void> _togglePin(bool value) async {
    final voice = _voiceToPin();
    await EdgeVoicePrefs.instance.setPinAllLanguages(value, voiceId: voice);
    if (!mounted) return;
    setState(() {
      _pinAll = value;
      _pinnedVoice = voice;
    });
  }

  Future<void> _setPinnedVoice(String voiceId) async {
    await EdgeVoicePrefs.instance.setPinnedVoice(voiceId);
    if (!mounted) return;
    setState(() => _pinnedVoice = voiceId);
  }

  String _langLabel(String code) {
    switch (code.toLowerCase()) {
      case 'vi-vn':
      case 'vi':
        return '🇻🇳 Tiếng Việt (vi-VN)';
      case 'en-us':
      case 'en':
        return '🇺🇸 Tiếng Anh (en-US)';
      case 'en-gb':
        return '🇬🇧 Tiếng Anh Anh (en-GB)';
      case 'zh-cn':
      case 'zh':
        return '🇨🇳 Tiếng Trung (zh-CN)';
      case 'zh-tw':
        return '🇨🇳 Tiếng Trung Đài Loan (zh-TW)';
      case 'ja-jp':
      case 'ja':
        return '🇯🇵 Tiếng Nhật (ja-JP)';
      case 'ko-kr':
      case 'ko':
        return '🇰🇷 Tiếng Hàn (ko-KR)';
      case 'th-th':
      case 'th':
        return '🇹🇭 Tiếng Thái (th-TH)';
      case 'fr-fr':
      case 'fr':
        return '🇫🇷 Tiếng Pháp (fr-FR)';
      case 'de-de':
      case 'de':
        return '🇩🇪 Tiếng Đức (de-DE)';
      case 'es-es':
      case 'es':
        return '🇪🇸 Tiếng Tây Ban Nha (es-ES)';
      case 'ru-ru':
      case 'ru':
        return '🇷🇺 Tiếng Nga (ru-RU)';
      case 'pt-br':
      case 'pt':
        return '🇧🇷 Tiếng Bồ Đào Nha (pt-BR)';
      case 'id-id':
      case 'id':
        return '🇮🇩 Tiếng Indonesia (id-ID)';
      case 'hi-in':
      case 'hi':
        return '🇮🇳 Tiếng Hindi (hi-IN)';
      case 'my-mm':
      case 'my':
        return '🇲🇲 Tiếng Myanmar (my-MM)';
      case 'si-lk':
      case 'si':
        return '🇱🇰 Tiếng Sri Lanka (si-LK)';
      default:
        return '🌐 $code';
    }
  }

  /// Giọng đang chọn của nhóm [lang]: ưu tiên giọng user đã chọn; chưa chọn
  /// thì highlight giọng MẶC ĐỊNH của ngôn ngữ (vd vi-VN → HoaiMy); nhóm chỉ
  /// 1 giọng → highlight giọng đó. Trả về null nếu không có mặc định hợp lệ.
  String? _groupValueFor(String lang, List<TtsVoice> voices) {
    final sel = _selected[lang];
    if (sel != null && voices.any((v) => v.id == sel)) return sel;
    if (voices.length == 1) return voices.first.id;
    final def = EdgeTtsEngine.defaultVoiceForLanguage(lang);
    return voices.any((v) => v.id == def) ? def : null;
  }

  Future<void> _handleSelectVoice(String lang, String id) async {
    await EdgeVoicePrefs.instance.setVoiceForLang(lang, id);
    final freshSelected = await EdgeVoicePrefs.instance.all();
    await widget.onVoiceChanged?.call();
    if (!mounted) return;
    setState(() {
      _selected = freshSelected;
      _lastExplicitVoice = id;
      if (lang == 'other') {
        _pinAll = true;
        _pinnedVoice = id;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final voices = _voices;
    if (voices.isEmpty) return const SizedBox.shrink();

    TtsVoice? pinnedInCatalog;
    for (final v in voices) {
      if (v.id == _pinnedVoice) {
        pinnedInCatalog = v;
        break;
      }
    }

    // Nhóm theo ngôn ngữ (khoá chuẩn hoá), giữ thứ tự ưu tiên của catalog.
    final byLang = <String, List<TtsVoice>>{};
    final order = <String>[];
    for (final v in voices) {
      final lang = EdgeVoicePrefs.normalizeLang(v.language).isEmpty
          ? 'other'
          : EdgeVoicePrefs.normalizeLang(v.language);
      if (!byLang.containsKey(lang)) order.add(lang);
      byLang.putIfAbsent(lang, () => []).add(v);
    }

    // PSRC-18: chỉ hiển thị 8 ngôn ngữ tiêu biểu mặc định theo đúng thứ tự,
    // các quốc gia/ngôn ngữ còn lại gập gọn vào nút mở rộng.
    final featuredOrder = <String>[
      for (final lang in EdgeTtsEngine.featuredLanguages)
        if (byLang.containsKey(lang)) lang,
    ];
    final featuredSet = featuredOrder.toSet();
    final remainingOrder = <String>[
      for (final lang in order)
        if (!featuredSet.contains(lang)) lang,
    ];
    final hasExplicitRemaining =
        remainingOrder.any((lang) => _selected.containsKey(lang));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.uiText('Giọng Microsoft Edge Neural theo ngôn ngữ'),
          style: TextStyle(fontSize: 13, color: Colors.grey[400], fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          context.uiText(
            'Mỗi ngôn ngữ chọn 1 giọng Edge. Tự động áp dụng khi phát bằng '
            'engine Microsoft Edge TTS (không ảnh hưởng Piper/giọng máy).',
          ),
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
        const SizedBox(height: 4),
        // TTS-EDGE-VOICE-003 (nghiệm thu 1.g trên máy thật): tài liệu tiếng
        // Việt có câu tiếng Anh → câu đó nhận diện `en-US`, chưa được cấu
        // hình giọng ⇒ Edge đọc bằng Aria (nữ) dù người dùng đã chọn Nam
        // Minh. Công tắc này cho phép ghim một giọng dùng cho mọi ngôn ngữ
        // CHƯA chọn giọng riêng; mặc định TẮT.
        SwitchListTile(
          key: const Key('edge-voice-pin-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          // I4U-SWITCH-TONE-001: bỏ `Color(0xFF64B5F6)` — xanh dương lạc khỏi
          // bảng màu, lại nằm trên track jade (1.24:1). Theme lo màu.
          value: _pinAll,
          onChanged: (v) => _togglePin(v),
          title: Text(
            context.uiText('Ghim một giọng cho mọi ngôn ngữ'),
            style: const TextStyle(
              fontSize: 12,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            context.uiText(
              'Câu ngoại ngữ trong tài liệu (ví dụ dòng tiếng Anh) sẽ đọc '
              'bằng giọng ghim. Giọng riêng của từng ngôn ngữ vẫn được ưu '
              'tiên.',
            ),
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
        ),
        if (_pinAll)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    key: const Key('edge-voice-pin-dropdown'),
                    isExpanded: true,
                    // DropdownButton ném assertion nếu `value` không có trong
                    // `items` — giọng ghim có thể đến từ danh mục LIVE (đã
                    // fetch mạng) mà catalog offline không có.
                    value: pinnedInCatalog == null ? null : _pinnedVoice,
                    dropdownColor: AppSurfaceTone.modal,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(fontSize: 11.5, color: Colors.white),
                    items: [
                      for (final v in voices)
                        DropdownMenuItem<String>(
                          value: v.id,
                          child: Text(
                            context.uiText('${v.name}${voiceGenderMark(v).isEmpty ? '' : ' ${voiceGenderMark(v)}'} · '
                            '${EdgeVoicePrefs.normalizeLang(v.language)}'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) _setPinnedVoice(id);
                    },
                  ),
                ),
                if (pinnedInCatalog == null && _pinnedVoice != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${context.uiText('Đang ghim')}: ${_pinnedVoice!}',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white54),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        // TTS-EDGE-VOICE-002 (audit 1.f): trước đây đổ THẲNG toàn bộ danh
        // mục (~16 ngôn ngữ × nhiều giọng) thành một rừng RadioListTile —
        // phải cuộn rất lâu mới tới ngôn ngữ của mình. Giờ mỗi ngôn ngữ là
        // MỘT dòng gập lại, hiện đúng giọng đang chọn; bung ra mới thấy
        // danh sách giọng của riêng ngôn ngữ đó.
        for (final lang in featuredOrder)
          _EdgeVoiceLanguageTile(
            tileKey: Key('edge-voice-lang-$lang'),
            languageLabel: _langLabel(lang),
            voices: byLang[lang]!,
            selectedVoiceId: _groupValueFor(lang, byLang[lang]!),
            isExplicit: _selected.containsKey(lang),
            onSelected: (id) => _handleSelectVoice(lang, id),
          ),
        if (remainingOrder.isNotEmpty) ...[
          const SizedBox(height: 4),
          InkWell(
            key: const Key('edge-voice-more-languages-toggle'),
            borderRadius: BorderRadius.circular(8),
            onTap: _toggleMoreLanguages,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: hasExplicitRemaining
                      ? const Color(0xFF64B5F6).withValues(alpha: 0.45)
                      : Colors.white12,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _showMoreLanguages ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: const Color(0xFF64B5F6),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _showMoreLanguages
                          ? context.uiText('Thu gọn ngôn ngữ khác')
                          : context.uiText(
                              'Xem thêm ngôn ngữ khác (${remainingOrder.length})',
                            ),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64B5F6),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (hasExplicitRemaining && !_showMoreLanguages)
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF64B5F6),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_showMoreLanguages) ...[
            const SizedBox(height: 4),
            for (final lang in remainingOrder)
              _EdgeVoiceLanguageTile(
                tileKey: Key('edge-voice-lang-$lang'),
                languageLabel: _langLabel(lang),
                voices: byLang[lang]!,
                selectedVoiceId: _groupValueFor(lang, byLang[lang]!),
                isExplicit: _selected.containsKey(lang),
                onSelected: (id) => _handleSelectVoice(lang, id),
              ),
          ],
        ],
      ],
    );
  }
}

/// Một ngôn ngữ = một dòng gập (TTS-EDGE-VOICE-002 / PSRC-18).
class _EdgeVoiceLanguageTile extends StatelessWidget {
  const _EdgeVoiceLanguageTile({
    this.tileKey,
    required this.languageLabel,
    required this.voices,
    required this.selectedVoiceId,
    required this.isExplicit,
    required this.onSelected,
  });

  final Key? tileKey;
  final String languageLabel;
  final List<TtsVoice> voices;
  final String? selectedVoiceId;

  /// true = người dùng đã tự chọn; false = đang là giọng mặc định.
  final bool isExplicit;

  final Future<void> Function(String voiceId) onSelected;

  /// Dấu giới tính chỉ khi nguồn khai (THƯ-45). Bản cũ mặc định ♀ cho giọng
  /// thiếu dữ liệu, tức là tự gán giới tính.
  static String _genderMark(TtsVoice voice) => voiceGenderMark(voice);

  @override
  Widget build(BuildContext context) {
    TtsVoice? current;
    for (final voice in voices) {
      if (voice.id == selectedVoiceId) {
        current = voice;
        break;
      }
    }

    final mark = current == null ? '' : _genderMark(current);
    final summary = current == null
        ? context.uiText('Giọng mặc định')
        : '${context.uiText(current.name)}${mark.isEmpty ? '' : ' $mark'}'
            '${isExplicit ? '' : ' · ${context.uiText('mặc định')}'}';

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: tileKey,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 8, bottom: 4),
        dense: true,
        visualDensity: VisualDensity.compact,
        iconColor: const Color(0xFF64B5F6),
        collapsedIconColor: Colors.white38,
        title: Row(
          children: [
            Expanded(
              child: Text(
                context.uiText(languageLabel),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64B5F6),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              context.uiText('${voices.length}'),
              style: const TextStyle(fontSize: 11, color: Colors.white30),
            ),
          ],
        ),
        subtitle: Text(
          summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Colors.white60),
        ),
        children: [
          for (final v in voices)
            InkWell(
              key: Key('edge-voice-option-${v.id}'),
              borderRadius: BorderRadius.circular(6),
              // PSRC-18: cho phép chạm vào CẢ giọng đang mặc định (vd Hoài My)
              // để ghi nhận lựa chọn tường minh vào EdgeVoicePrefs và kích hoạt
              // ưu tiên Microsoft Edge TTS ngay cả ở chế độ offlineFirst.
              onTap: () => onSelected(v.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Icon(
                      v.id == selectedVoiceId
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: v.id == selectedVoiceId
                          ? const Color(0xFF64B5F6)
                          : Colors.white38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.uiText(v.name),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _genderMark(v),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════
// VIENEU MODEL IMPORT (TTS-VIENEU-IMPORT-001)
// ════════════════════════════════════════════

class _VieneuModelImportSection extends StatefulWidget {
  /// Gọi khi danh sách giọng có thể đã đổi (import GGUF kèm voices, import
  /// thư mục voices) — parent sẽ notify để picker reload (PSRC-183/186).
  final VoidCallback? onVoicesChanged;

  const _VieneuModelImportSection({this.onVoicesChanged});

  @override
  State<_VieneuModelImportSection> createState() =>
      _VieneuModelImportSectionState();
}

/// Trạng thái import được lưu dưới dạng KEY nguồn + tham số, KHÔNG lưu chuỗi
/// đã dịch. `build()` dịch lại mỗi lần locale đổi (Rule #5) và điền giá trị
/// runtime — tránh dịch hai lần và tránh giữ tiếng Việt khi đổi sang `en`.
class _ImportStatus {
  final String key;
  final List<String> args;
  final String? suffixKey;
  final List<String> suffixArgs;

  /// Key dịch của mảnh engine còn thiếu (`sea_g2p.bin`, lib native…).
  ///
  /// PSRC-215/216: thông điệp phải nêu ĐÚNG thứ còn thiếu; giữ dạng KEY (không
  /// phải chuỗi đã dịch) để đổi locale vẫn dịch lại được.
  final String? blockerKey;

  const _ImportStatus(
    this.key, {
    this.args = const <String>[],
    this.suffixKey,
    this.suffixArgs = const <String>[],
    this.blockerKey,
  });

  String localize(BuildContext context) {
    String fill(String sourceKey, List<String> values) {
      var text = context.uiText(sourceKey);
      for (var i = 0; i < values.length; i++) {
        text = text.replaceAll('{value$i}', values[i]);
      }
      return text;
    }

    final values = <String>[...args];
    if (blockerKey != null) values.add(context.uiText(blockerKey!));
    final text = fill(key, values);
    // THƯ-32: suffix nối cách 1 khoảng (trước đây không có người dùng ⇒
    // đổi chỗ này an toàn) — «…cài lại bản chính thức Lỗi: thiếu file …».
    return suffixKey == null
        ? text
        : '$text ${fill(suffixKey!, suffixArgs)}';
  }
}

class _VieneuModelImportSectionState
    extends State<_VieneuModelImportSection> {
  VieneuModelVariant _selectedVariant = VieneuModelVariant.q8_0;
  bool _importing = false;
  VieneuModelVariant? _importingVariant;
  _ImportStatus? _status;
  bool _statusIsError = false;
  String? _importErrorDetails;
  final Map<VieneuModelVariant, String?> _variantModelPaths = {};
  bool _engineReady = false;

  /// PSRC-187: bản cài có thư viện native của VieNeu không (`null` = chưa dò).
  bool? _nativeBundled;

  /// Lane L6 / ADR-0028 — trạng thái từ điển phát âm SEA-G2P. Model chỉ nhận
  /// phoneme, nên thiếu `sea_g2p.bin` thì engine có mặt cũng chưa đọc được.
  bool? _g2pInstalled;
  int _g2pBytes = 0;
  bool _g2pBusy = false;
  double _g2pProgress = 0;

  @override
  void initState() {
    super.initState();
    _engineReady = VieneuTtsEngine.instance.isInitialized;
    _checkAllModels();
  }

  Future<void> _checkAllModels() async {
    final paths = <VieneuModelVariant, String?>{};
    for (final v in VieneuModelVariant.values) {
      paths[v] = await VieneuTtsCore.modelPathFor(v);
    }
    final nativeBundled = await VieneuTtsCore.isNativeLibraryAvailable();
    final g2p = await VieneuG2pDictionaryService.instance.status();
    // PSRC-183: radio phải phản ánh ĐÚNG biến thể đã lưu (đã đồng bộ với
    // file thật ở TtsService), không được tự ý về Q8_0 mỗi lần mở Settings.
    final persisted = await TtsService().getSelectedVieneuModelVariant();
    if (!mounted) return;
    setState(() {
      _nativeBundled = nativeBundled;
      _g2pInstalled = g2p.installed;
      _g2pBytes = g2p.bytes;
      _variantModelPaths
        ..clear()
        ..addAll(paths);
      final imported = paths.entries
          .where((e) => e.value != null)
          .map((e) => e.key)
          .toList();
      if (paths[persisted] != null) {
        _selectedVariant = persisted;
      } else if (imported.isNotEmpty) {
        _selectedVariant = imported.first;
      }
    });
  }

  /// Lane L6 / ADR-0028 — tải `sea_g2p.bin` (≈60 MB) từ GitHub release đang
  /// ghim (v0.10.0, khớp submodule native). Tải ra `.part`, kiểm sha256 rồi
  /// mới thay file đang dùng.
  Future<void> _downloadG2p() async {
    if (_g2pBusy) return;
    setState(() {
      _g2pBusy = true;
      _g2pProgress = 0;
      _status = null;
    });
    try {
      final status = await VieneuG2pDictionaryService.instance.download(
        onProgress: (fraction) {
          if (!mounted) return;
          setState(() => _g2pProgress = fraction);
        },
      );
      if (!mounted) return;
      setState(() {
        _g2pBusy = false;
        _g2pInstalled = status.installed;
        _g2pBytes = status.bytes;
        _status = _ImportStatus(
          'Đã cài từ điển phát âm ({value0})',
          args: <String>[status.sizeLabel],
        );
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _g2pBusy = false;
        _status = _ImportStatus(_g2pFailureKey(e));
        _statusIsError = true;
      });
    }
  }

  /// Chọn `sea_g2p.bin` từ máy (đã tải sẵn, thẻ nhớ, Drive…).
  Future<void> _pickG2pFile() async {
    if (_g2pBusy) return;
    final picked = await FilePicker.pickFiles(
      type: FileType.any,
      dialogTitle: context.uiText('Chọn tệp sea_g2p.bin'),
    );
    final path = picked?.files.single.path;
    if (path == null) return;

    setState(() {
      _g2pBusy = true;
      _status = null;
    });
    try {
      final status =
          await VieneuG2pDictionaryService.instance.importFromFile(path);
      if (!mounted) return;
      setState(() {
        _g2pBusy = false;
        _g2pInstalled = status.installed;
        _g2pBytes = status.bytes;
        _status = _ImportStatus(
          'Đã cài từ điển phát âm ({value0})',
          args: <String>[status.sizeLabel],
        );
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _g2pBusy = false;
        _status = _ImportStatus(_g2pFailureKey(e));
        _statusIsError = true;
      });
    }
  }

  /// Dịch lỗi của service thành câu hiển thị (giữ service không phụ thuộc UI).
  String _g2pFailureKey(Object error) {
    if (error is VieneuG2pException) {
      switch (error.reason) {
        case VieneuG2pFailure.checksum:
          return 'Tệp từ điển tải về không khớp kiểm tra — thử lại sau';
        case VieneuG2pFailure.notDictionary:
          return 'Tệp không phải sea_g2p.bin hợp lệ';
        case VieneuG2pFailure.storage:
          return 'Không ghi được từ điển vào bộ nhớ app';
        case VieneuG2pFailure.network:
          return 'Không tải được từ điển — kiểm tra mạng rồi thử lại';
      }
    }
    return 'Không cài được từ điển phát âm';
  }

  Widget _buildG2pCard(BuildContext context) {
    final installed = _g2pInstalled ?? false;
    final sizeLabel = _g2pBytes > 0
        ? formatVieneuDictionarySize(_g2pBytes)
        : formatVieneuDictionarySize(vieneuG2pDictBytes);
    final accent = installed ? Colors.green : Colors.orange;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                installed ? Icons.spellcheck : Icons.report_problem_outlined,
                size: 14,
                color: accent[300],
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText('Từ điển phát âm (SEA-G2P)'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_g2pInstalled != null)
                Text(
                  installed
                      ? context
                          .uiText('Đã có từ điển ({value0})')
                          .replaceAll('{value0}', sizeLabel)
                      : context.uiText('Chưa có từ điển phát âm'),
                  style: TextStyle(fontSize: 11, color: accent[200]),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.uiText(
              'Model chỉ nhận phiên âm, không nhận chữ thô — thiếu từ điển '
              'này VieNeu chưa đọc được.',
            ),
            style: TextStyle(fontSize: 11, color: Colors.grey[400]),
          ),
          const SizedBox(height: 8),
          if (_g2pBusy) ...[
            LinearProgressIndicator(
              value: _g2pProgress > 0 ? _g2pProgress : null,
              minHeight: 4,
            ),
            const SizedBox(height: 4),
            Text(
              context
                  .uiText('Đang tải từ điển… {value0}%')
                  .replaceAll(
                    '{value0}',
                    (_g2pProgress * 100).round().toString(),
                  ),
              style: TextStyle(fontSize: 11, color: Colors.grey[400]),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: installed ? null : _downloadG2p,
                    icon: const Icon(Icons.download, size: 14),
                    label: Text(
                      context.uiText('Tải từ điển (~60 MB)'),
                      style: const TextStyle(fontSize: 11),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.grey[600]!),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickG2pFile,
                    icon: const Icon(Icons.file_open, size: 14),
                    label: Text(
                      context.uiText('Chọn tệp sea_g2p.bin'),
                      style: const TextStyle(fontSize: 11),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: BorderSide(color: Colors.grey[600]!),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// LỐI IMPORT MODEL DUY NHẤT — dùng cho cả nút trên từng dòng biến thể
  /// (mục phía trên) và nút "Import Q8_0 (~170 MB)" (mục phía dưới).
  ///
  /// PSRC-214: trước 1.29 hai nút là hai hàm khác nhau và không nút nào kiểm
  /// tệp; nút phía trên còn ghi tệp theo BIẾN THỂ CỦA DÒNG thay vì theo tệp
  /// thật ⇒ người dùng chọn đúng model mà dòng tương ứng vẫn "Chưa import".
  /// Nay mọi lối đi qua [_importModelPath] → `TtsService.importVieneuModel`
  /// (kiểm GGUF + tự nhận biến thể) và luôn kết thúc bằng một trạng thái nói
  /// thật, kể cả khi người dùng huỷ hộp chọn tệp.
  Future<void> _pickModelAndImport(VieneuModelVariant variant) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['gguf'],
      dialogTitle: context.uiText('Chọn file model VieNeu-TTS {value0}')
          .replaceAll('{value0}', variant.label),
    );
    final path = result?.files.isNotEmpty == true
        ? result!.files.first.path
        : null;
    if (path == null) {
      // Một số nền tảng (SAF/cloud) trả `path = null` và trước đây im lặng
      // tuyệt đối — người dùng bấm Import mà không thấy gì xảy ra.
      if (result != null && mounted) {
        setState(() {
          _status = const _ImportStatus(
              'Không đọc được tệp đã chọn — thử chọn lại');
          _statusIsError = true;
        });
      }
      return;
    }
    await _importModelPath(path, requested: variant);
  }

  /// Nhập một đường dẫn model đã có (chọn tệp, hoặc fallback nhiều tệp).
  Future<void> _importModelPath(
    String path, {
    required VieneuModelVariant requested,
  }) async {
    setState(() {
      _importing = true;
      _importingVariant = requested;
      _status = null;
    });

    try {
      final imported = await TtsService()
          .importVieneuModel(File(path), variant: requested);
      await _checkAllModels();
      widget.onVoicesChanged?.call();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importingVariant = null;
        _selectedVariant = imported.variant;
        _engineReady = imported.engineReady;
        // PSRC-215: KHÔNG báo "thành công" trơn khi engine còn thiếu mảnh.
        _statusIsError = !imported.engineReady;
        final name = p.basename(imported.modelPath);
        final voices = imported.importedVoices;
        // Bốn tổ hợp: có/không có giọng mẫu × engine nạp được/nạp không được.
        // Mỗi tổ hợp một KEY riêng (không ghép câu) để 8 locale dịch được.
        if (imported.engineReady) {
          _status = voices > 0
              ? _ImportStatus(
                  'Đã import {value0} · {value1} giọng mẫu · engine sẵn sàng',
                  args: <String>[name, '$voices'],
                )
              : _ImportStatus(
                  'Đã import {value0} · engine sẵn sàng',
                  args: <String>[name],
                );
        } else {
          _status = voices > 0
              ? _ImportStatus(
                  'Đã import {value0} · {value1} giọng mẫu nhưng '
                  'engine chưa sẵn sàng: {value2}',
                  args: <String>[name, '$voices'],
                  blockerKey: imported.blockerMessage,
                )
              : _ImportStatus(
                  'Đã import {value0} nhưng engine chưa sẵn sàng: {value1}',
                  args: <String>[name],
                  blockerKey: imported.blockerMessage,
                );
        }
      });
    } on VieneuModelImportException catch (e) {
      // Tệp không dùng được (không phải GGUF / tải hụt / rỗng): nói đúng lý do.
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importingVariant = null;
        // `message` là KEY dịch (không nội suy) — UI dịch theo locale.
        _status = _ImportStatus(e.message);
        _statusIsError = true;
      });
    } catch (e) {
      debugPrint('⚠️ VieNeu import error: $e');
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importingVariant = null;
        _status = _ImportStatus(
          'Lỗi import {value0}',
          args: <String>[requested.label],
        );
        _statusIsError = true;
      });
    }
  }

  /// PSRC-186 — import TRỌN BỘ (GGUF + voices/) từ thư mục gốc. Cần khi
  /// file_picker trả bản copy trong cache (Android/SAF) và không thể tự dò
  /// thư mục voices cạnh file GGUF.
  Future<void> _pickBundleFolder() => _pickVieneuFolder(bundle: true);

  Future<void> _pickVieneuFolder({required bool bundle}) async {
    if (_importing) return;
    SafModelFolderPick? staged;
    setState(() {
      _importing = true;
      _status = null;
      _importErrorDetails = null;
    });
    try {
      String? path;
      if (Platform.isAndroid) {
        staged = await SafModelFolderService.pickAndStage(
          extensions: const ['gguf', 'json', 'txt', 'csv', 'emb', 'wav', 'bin', 'pt'],
        );
        if (!mounted || staged.outcome == SafModelFolderOutcome.cancelled) return;
        if (staged.outcome == SafModelFolderOutcome.failed) {
          throw VieneuVoiceImportException(VieneuVoiceImportProblem.unreadable,
              detail: staged.error);
        }
        if (staged.isStaged) path = staged.stagingDir!.path;
      }
      if (path == null) {
        path = await FilePicker.getDirectoryPath(
          dialogTitle: context.uiText(bundle
              ? 'Chọn thư mục chứa bộ model VieNeu-TTS'
              : 'Chọn thư mục chứa giọng VieNeu-TTS'),
        );
      }
      // Cancel means cancel, not a second file chooser over the first one.
      if (!mounted || path == null) return;
      if (bundle) {
        final result = await TtsService().importVieneuBundleFromDirectory(path,
            sourceName: staged?.folderName);
        await _afterBundleImport(result.modelPath, result.importedVoices,
            readiness: result.readiness);
      } else {
        final count = await TtsService().importVieneuVoicesFromDirectory(path,
            sourceName: staged?.folderName);
        await _afterVoicesImport(count);
      }
    } on VieneuModelImportException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = _ImportStatus(e.message);
        _statusIsError = true;
        _importErrorDetails = e.toString();
      });
    } on VieneuVoiceImportException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = _ImportStatus(vieneuVoiceImportProblemMessage(e.problem));
        _statusIsError = true;
        _importErrorDetails = e.toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = _ImportStatus(bundle ? 'Lỗi import bộ model' : 'Lỗi import giọng');
        _statusIsError = true;
        _importErrorDetails = e.toString();
      });
    } finally {
      await SafModelFolderService.deleteStaging(staged?.stagingDir);
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _afterBundleImport(
    String modelPath,
    int voices, {
    VieneuEngineProbe? readiness,
  }) async {
    if (!mounted) return;
    await _checkAllModels();
    widget.onVoicesChanged?.call();
    if (!mounted) return;
    final blocker = readiness?.blocker;
    setState(() {
      _importing = false;
      _engineReady = readiness?.ready ?? _engineReady;
      // PSRC-215: import xong vẫn phải nói engine có nạp được hay không.
      _statusIsError = blocker != null;
      if (blocker != null) {
        _status = _ImportStatus(
          modelPath.isEmpty
              ? 'Đã import {value0} giọng mẫu nhưng engine chưa sẵn sàng: {value1}'
              : 'Đã import {value0} nhưng engine chưa sẵn sàng: {value1}',
          args: <String>[
            modelPath.isEmpty ? '$voices' : p.basename(modelPath),
          ],
          blockerKey: vieneuEngineBlockerMessage(
            blocker,
            engineShipsOnPlatform: VieneuTtsCore.engineShipsOnThisPlatform,
          ),
        );
      } else {
        _status = modelPath.isEmpty
            ? _ImportStatus(
                'Đã import {value0} giọng mẫu',
                args: <String>['$voices'],
              )
            : _ImportStatus(
                'Đã import {value0} · {value1} giọng mẫu',
                args: <String>[p.basename(modelPath), '$voices'],
              );
      }
    });
  }

  /// PSRC-185/186 — import giọng từ thư mục có sẵn (chứa các subfolder voice).
  Future<void> _pickVoicesFolder() => _pickVieneuFolder(bundle: false);

  Future<void> _afterVoicesImport(int count) async {
    if (!mounted) return;
    await _checkAllModels();
    widget.onVoicesChanged?.call();
    if (!mounted) return;
    setState(() {
      _importing = false;
      // `0` = các giọng đó đã có sẵn trong app (không phải lỗi) — PSRC-217.
      _status = count == 0
          ? const _ImportStatus('Các giọng này đã có trong ứng dụng')
          : _ImportStatus(
              'Đã import {value0} giọng từ thư mục',
              args: <String>['$count'],
            );
      _statusIsError = false;
    });
  }

  /// "Khởi tạo engine" — PSRC-216.
  ///
  /// Trước 1.29 nút này gọi `init()` rồi, nếu thất bại, hiện MỘT câu chung
  /// ("kiểm tra file .gguf và thư viện native") cho mọi nguyên nhân khác nhau:
  /// chưa có model / file hỏng / bản cài thiếu lib native / thiếu
  /// `sea_g2p.bin`. Nay hỏi [VieneuTtsEngine.probe] TRƯỚC, nêu đúng mảnh còn
  /// thiếu + nút tải từ điển ngay bên dưới, và khi native báo lỗi thì hiện
  /// nguyên văn lỗi đó.
  Future<void> _initializeEngine(VieneuModelVariant variant) async {
    final engine = VieneuTtsEngine.instance;
    final probe = await engine.probe(modelVariant: variant);
    if (!mounted) return;
    if (probe.blocker != null) {
      setState(() {
        _engineReady = false;
        // `args` rỗng ⇒ mảnh còn thiếu (blockerKey) chính là {value0}.
        // THƯ-32: kèm chi tiết lỗi nạp thư viện đã phân loại (thiếu file /
        // phụ thuộc / kiến trúc / export) sau câu dịch — kênh "Lỗi:" đã
        // có sẵn trong catalog 8 locale, không cần khóa i18n mới.
        final detail = probe.nativeIssueDetail;
        _status = _ImportStatus(
          'Chưa khởi tạo được engine: {value0}',
          blockerKey: probe.message,
          suffixKey: detail == null ? null : 'Lỗi: {value0}',
          suffixArgs: detail == null ? const <String>[] : <String>[detail],
        );
        _statusIsError = true;
      });
      return;
    }

    await engine.init(modelVariant: variant);
    if (!mounted) return;
    final nativeError = engine.lastInitError;
    setState(() {
      _engineReady = engine.isInitialized;
      if (_engineReady) {
        _status = _ImportStatus(
          'Đã khởi tạo engine VieNeu-TTS ({value0})',
          args: <String>[variant.label],
        );
      } else {
        // Lỗi native nguyên văn (nếu có) — để log/issue biết chính xác thiếu gì.
        _status = _ImportStatus(
          'Khởi tạo engine thất bại: {value0}',
          args: <String>[nativeError ?? 'native'],
        );
      }
      _statusIsError = !_engineReady;
    });
  }

  @override
  Widget build(BuildContext context) {
    final anyModel = _variantModelPaths.values.any((p) => p != null);
    final selectedPath = _variantModelPaths[_selectedVariant];
    final selectedImported = selectedPath != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Model VieNeu-TTS (.gguf)',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[400],
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (anyModel ? Colors.green : Colors.orange)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (anyModel ? Colors.green : Colors.orange)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    anyModel ? Icons.check_circle : Icons.cloud_download,
                    size: 12,
                    color: anyModel ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    anyModel
                        ? 'Đã có model'
                        : 'Chưa có model — import để kích hoạt',
                    style: TextStyle(
                      fontSize: 11,
                      color: anyModel ? Colors.green[200] : Colors.orange[200],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // PSRC-183 — hai trạng thái TÁCH BIỆT: model đã import vs worker đã
        // nạp. Không còn badge "đã có model" đi kèm cảnh báo "chưa import".
        // PSRC-187: bản cài KHÔNG có engine native thì dòng "engine nạp khi bắt
        // đầu đọc" bên dưới là nói sai (engine không bao giờ nạp được) ⇒ thay
        // bằng câu báo thật. Nếu không, "Đã có model" khiến người dùng tưởng
        // VieNeu đang đọc.
        if (_nativeBundled == false)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.orange.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.orange[200]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText(VieneuTtsCore.engineShipsOnThisPlatform
                        ? kVieneuNativeMissingNotice
                        : kVieneuUnsupportedPlatformNotice),
                    style: TextStyle(fontSize: 11, color: Colors.orange[200]),
                  ),
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              Icon(
                _engineReady ? Icons.check_circle : Icons.hourglass_top,
                size: 12,
                color: _engineReady ? Colors.green[300] : Colors.orange[300],
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(_engineReady
                      ? 'Engine đã sẵn sàng'
                      : 'Model đã có · engine nạp khi bắt đầu đọc'),
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
              ),
            ],
          ),
        const SizedBox(height: 8),
        // PSRC-VIENEU-PACK · ADR-0091 — cài TRỌN gói tiếng Việt (model +
        // giọng mặc định + từ điển) một chạm, có xác nhận dung lượng. Thẻ tự
        // ẩn khi nền tảng không có engine (đã có thông báo ở trên) hoặc đủ gói.
        if (_nativeBundled == true)
          VieneuPackCard(
            key: const Key('settings-vieneu-pack'),
            onInstalled: _checkAllModels,
          ),
        // ── CHỌN BIẾN THỂ MÔ HÌNH (GIAI ĐOẠN 3) ──
        Text(
          context.uiText('Phiên bản mô hình'),
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        ...VieneuModelVariant.values.map((variant) {
          final imported = _variantModelPaths[variant] != null;
          final isSelected = _selectedVariant == variant;
          final isImporting = _importingVariant == variant;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: (isSelected && imported)
                  ? Colors.green.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (isSelected && imported)
                    ? Colors.green.withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10, vertical: 2,
              ),
              title: Text(
                variant.label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.white,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              subtitle: Text(
                imported
                    ? context.uiText(
                        'Đã import · ${_variantModelPaths[variant]!.split('/').last}')
                    : 'Chưa import',
                style: TextStyle(
                  fontSize: 11,
                  color: imported ? Colors.green[300] : Colors.grey[600],
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isImporting)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (imported)
                    Icon(
                      isSelected ? Icons.check : Icons.radio_button_unchecked,
                      size: 18,
                      color: isSelected
                          ? Colors.green
                          : Colors.grey[600],
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => _pickModelAndImport(variant),
                      icon: const Icon(Icons.file_upload, size: 14),
                      label: const Text('Import',
                          style: TextStyle(fontSize: 11)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.grey[600]!),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      ),
                    ),
                  const SizedBox(width: 6),
                  Radio<VieneuModelVariant>(
                    value: variant,
                    groupValue: _selectedVariant,
                    onChanged: imported
                        ? (v) {
                            if (v != null) {
                              setState(() => _selectedVariant = v);
                              TtsService()
                                  .setSelectedVieneuModelVariant(v);
                            }
                          }
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Text(
          context.uiText(
            'Q8_0 (~170 MB) là mặc định, cân bằng chất lượng và dung lượng; '
            'bf16 (~292 MB) chất lượng cao hơn, file lớn hơn.',
          ),
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed:
                    (_importing && _importingVariant == _selectedVariant)
                        ? null
                        : () => _pickModelAndImport(_selectedVariant),
                icon: _importing && _importingVariant == _selectedVariant
                    ? const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_upload, size: 16),
                label: Text(
                  context.uiText(
                    _importing && _importingVariant == _selectedVariant
                        ? 'Đang import ${_selectedVariant.label}...'
                        : 'Import ${_selectedVariant.label}',
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.grey[600]!),
                ),
              ),
            ),
            if (selectedImported) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _initializeEngine(_selectedVariant),
                icon: const Icon(Icons.play_circle, size: 16),
                label: const Text('Khởi tạo engine',
                    style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.green,
                  side: BorderSide(color: Colors.green[700]!),
                ),
              ),
            ],
          ],
        ),
        if (_importErrorDetails != null)
          ExpansionTile(
            title: Text(context.uiText('Chi tiết')),
            children: [SelectableText(_importErrorDetails!)],
          ),
        if (_status != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: (_statusIsError ? Colors.red : Colors.green)
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (_statusIsError ? Colors.red : Colors.green)
                    .withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _statusIsError ? Icons.error : Icons.info,
                  size: 14,
                  color: _statusIsError ? Colors.red[300] : Colors.green[300],
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _status!.localize(context),
                    style: TextStyle(
                      fontSize: 11,
                      color: _statusIsError ? Colors.red[200] : Colors.green[200],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (selectedImported && selectedPath != null) ...[
          const SizedBox(height: 8),
          Text(
            context.uiText('Đường dẫn: $selectedPath'),
            style: TextStyle(fontSize: 11, color: Colors.white38),
            overflow: TextOverflow.ellipsis,
          ),
        ],
        // Lane L6 / ADR-0028 — từ điển phát âm SEA-G2P (model chỉ nhận phoneme)
        _buildG2pCard(context),
        // PSRC-185/186 — import trọn bộ + import giọng từ thư mục
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _importing ? null : _pickBundleFolder,
                icon: const Icon(Icons.folder_special, size: 16),
                label: Text(
                  context.uiText('Import trọn bộ từ thư mục'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.green[200],
                  side: BorderSide(color: Colors.green[700]!),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _importing ? null : _pickVoicesFolder,
                icon: const Icon(Icons.folder_open, size: 16),
                label: Text(
                  context.uiText('Import giọng từ thư mục'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(color: Colors.grey[600]!),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.uiText(
            'Chọn thư mục chứa các giọng (mỗi giọng là một thư mục con có ref_codes.txt). '
            'voices/ cạnh file .gguf được tự động import; nếu thiết bị chỉ cho chọn file, '
            'dùng "Import trọn bộ từ thư mục" hoặc chọn nhiều file dữ liệu giọng.',
          ),
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════
// VIENEU VOICE PICKER (TTS-VIENEU-VOICE-001)
// ════════════════════════════════════════════

class _VieneuVoicePicker extends StatefulWidget {
  const _VieneuVoicePicker();

  @override
  State<_VieneuVoicePicker> createState() => _VieneuVoicePickerState();
}

class _VieneuVoicePickerState extends State<_VieneuVoicePicker> {
  List<TtsVoice> _voices = [];
  String? _selectedVoiceId;
  bool _loading = true;
  bool _modelMissing = false;
  String? _error;
  String? _actionError;
  String? _errorDetails;
  bool _previewing = false;
  bool _selecting = false;
  int _previewSeq = 0;
  VieneuModelVariant? _loadedVariant;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadVoices();
    // PSRC-183: chỉ reload khi revision giọng đổi. Lắng nghe toàn bộ
    // TtsService (notify mỗi nhịp phát nhạc) gây reload + nạp model liên tục.
    TtsService().voicesRevision.addListener(_onVoicesRevision);
  }

  @override
  void dispose() {
    TtsService().voicesRevision.removeListener(_onVoicesRevision);
    _previewSeq++;
    if (_previewing) TtsService().stop();
    super.dispose();
  }

  void _onVoicesRevision() => _loadVoices();

  Future<void> _loadVoices() async {
    final seq = ++_loadSeq;
    if (mounted && !_loading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final engine = VieneuTtsEngine.instance;
      final service = TtsService();
      final variant = await service.getSelectedVieneuModelVariant();
      final probe = await engine.probe(modelVariant: variant);
      // PSRC-183/186/187: liệt kê giọng CHỈ đọc đĩa. Không gọi
      // `engine.init()` ở đây — nạp 170 MB GGUF chỉ để mở dropdown là nguyên
      // nhân timeout/OOM và cảnh báo "chưa import" bị kẹt lại.
      final voices = await engine.getAvailableVoices('vi-VN');
      // PSRC-218: giọng đã chọn (kể cả giọng clone) được LƯU trong prefs ⇒
      // mở lại app vẫn dùng đúng giọng, không quay về giọng mặc định của model.
      final persistedVoice = await service.getSelectedVieneuVoiceId();
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _voices = voices;
        _loading = false;
        _error = null;
        _modelMissing = probe.modelPath == null;
        _loadedVariant = probe.variant ?? variant;
        _selectedVoiceId = voices.isEmpty ? null : resolveVieneuVoiceId(
          voices.map((voice) => voice.id),
          preferred: persistedVoice ?? _selectedVoiceId,
          defaultId: VieneuTtsCore.defaultVoiceId,
        );
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loading = false;
        _error = 'Lỗi tải giọng';
      });
    }
  }

  /// "Không thấy giọng vừa import?" — đọc ĐĨA rồi hiện nguyên văn.
  ///
  /// Không phải bảng debug cho lập trình viên: người dùng tự thấy được gốc
  /// thư mục, thiếu `sea_g2p.bin`, hay một thư mục giọng bị bỏ qua vì file
  /// không đúng định dạng. Trước đây ba nguyên nhân này đều biểu hiện giống
  /// nhau: "import thành công mà giọng không hiện / không đọc được".
  Future<void> _showVoiceDiagnostics() async {
    final engine = VieneuTtsEngine.instance;
    final VieneuVoicesDiagnostics diag;
    try {
      diag = await engine.diagnoseVoices();
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppSurfaceTone.modal,
          title: const Text('Không đọc được thư mục giọng',
              style: TextStyle(fontSize: 14)),
          content: Text('$e', style: const TextStyle(fontSize: 11)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final hasG2p = await diag.hasPhonemeDictionary;
    if (!mounted) return;

    String verdictLine(VieneuVoiceFolderDiagnosis d) {
      final files = d.fileNames.isEmpty ? '(không có file)' : d.fileNames.join(', ');
      switch (d.status) {
        case VieneuVoiceFolderStatus.usable:
          return '${d.name} — ${context.uiText('Có dữ liệu giọng — cần nghe thử để kiểm tra')}';
        case VieneuVoiceFolderStatus.sampleOnly:
          return '🎙️ ${d.name} — chỉ có mẫu WAV, mã hoá khi đọc lần đầu';
        case VieneuVoiceFolderStatus.emptyFolder:
          return '⚠️ ${d.name} — thư mục rỗng';
        case VieneuVoiceFolderStatus.noDataFile:
          return '⚠️ ${d.name} — không có file dữ liệu giọng [$files]';
        case VieneuVoiceFolderStatus.unknownFormat:
          return '❌ ${d.name} — file không đúng định dạng [$files]';
      }
    }

    final lines = <String>[
      'Gốc: ${diag.root}',
      'Model: ${diag.modelPath == null ? 'chưa import .gguf' : p.basename(diag.modelPath!)}',
      'sea_g2p.bin: ${hasG2p ? 'có' : 'THIẾU (engine không đọc được câu nào)'}',
      '',
      '_builtin_voices/ (${diag.builtin.length})',
      ...diag.builtin.map((d) => '  ${verdictLine(d)}'),
      '',
      'voices/ (${diag.preset.length} thư mục)',
      if (!diag.presetsDirExists) '  (chưa có thư mục voices/)',
      if (diag.presetsDirExists && diag.preset.isEmpty)
        '  (rỗng — thư mục giọng chưa được copy vào; dùng "Nhập giọng")',
      ...diag.preset.map((d) => '  ${verdictLine(d)}'),
      '',
      'cloned_voices/ (${diag.cloned.length} thư mục)',
      ...diag.cloned.map((d) => '  ${verdictLine(d)}'),
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.modal,
        title: const Text('Vì sao giọng không hiện?', style: TextStyle(fontSize: 14)),
        content: SingleChildScrollView(
          child: SelectableText(
            lines.join('\n'),
            style: const TextStyle(fontSize: 11, height: 1.35),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _loading = true;
                _error = null;
              });
              _loadVoices();
            },
            child: const Text('Tải lại'),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
        ],
      ),
    );
  }

  Future<void> _selectVoice(String voiceId) async {
    if (_selecting || _previewing) return;
    setState(() {
      _selecting = true;
      _actionError = null;
      _errorDetails = null;
    });
    try {
      // Save without loading/encoding a sample in the picker. Playback will
      // apply the voice lazily, even if the current worker is unavailable.
      await TtsService().setSelectedVieneuVoiceId(voiceId);
      if (mounted) setState(() => _selectedVoiceId = voiceId);
    } catch (e) {
      if (mounted) setState(() => _actionError = 'Lỗi chọn giọng');
    } finally {
      if (mounted) setState(() => _selecting = false);
    }
  }

  Future<void> _previewVoice() async {
    final voiceId = _selectedVoiceId;
    if (voiceId == null || _selecting) return;
    final seq = ++_previewSeq;
    if (_previewing) {
      setState(() => _previewing = false);
      await TtsService().stop();
      return;
    }
    setState(() {
      _previewing = true;
      _actionError = null;
      _errorDetails = null;
    });
    try {
      final probe = await VieneuTtsEngine.instance.probe(
          modelVariant: await TtsService().getSelectedVieneuModelVariant());
      if (!mounted || seq != _previewSeq) return;
      if (!probe.ready) {
        setState(() => _actionError = probe.message);
        return;
      }
      await TtsService().previewVieneuVoice(voiceId);
    } catch (e) {
      if (!mounted || seq != _previewSeq) return;
      setState(() {
        _actionError = 'Không phát được VieNeu-TTS. Kiểm tra model, từ điển và mẫu giọng.';
        _errorDetails = e.toString();
      });
    } finally {
      if (mounted && seq == _previewSeq) {
        setState(() => _previewing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Giọng đọc VieNeu-TTS',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[400],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          const SizedBox(
            height: 20,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ],
      );
    }

    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Giọng đọc VieNeu-TTS',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[400],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error, size: 14, color: Colors.redAccent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText(_error!),
                    style: TextStyle(fontSize: 11, color: Colors.red[200]),
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: _loadVoices,
            icon: const Icon(Icons.refresh),
            label: const Text('Tải lại'),
          ),
        ],
      );
    }

    if (_voices.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Giọng đọc VieNeu-TTS',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[400],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Chưa có giọng nào. Import model .gguf và khởi tạo engine ở mục trên.',
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
          // Danh sách rỗng chính là lúc cần chẩn đoán nhất: giọng đã import nằm
          // ở đâu, file nào bị bỏ qua, `sea_g2p.bin` có chưa.
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _showVoiceDiagnostics,
              icon: const Icon(Icons.fact_check_outlined,
                  size: 14, color: Colors.white38),
              label: Text(
                context.uiText('Không thấy giọng vừa import?'),
                style: TextStyle(fontSize: 11, color: Colors.grey[500]),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      );
    }

    // Hiển thị thông tin variant đang dùng + nút refresh (PSRC-183)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Giọng đọc VieNeu-TTS',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[400],
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (_loadedVariant != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _loadedVariant!.label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 16, color: Colors.white54),
              tooltip: context.uiText('Tải lại danh sách giọng'),
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _loadVoices();
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (_loadedVariant != null)
          Text(
            context.uiText('Đang dùng model ${_loadedVariant!.label}'),
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
        if (_modelMissing)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              context.uiText('Chưa import model .gguf — giọng mẫu vẫn hiển thị, cần model để đọc'),
              style: TextStyle(fontSize: 11, color: Colors.orange[200]),
            ),
          ),
        const SizedBox(height: 8),
        DropdownButton<String>(
          isExpanded: true,
          value: _selectedVoiceId,
          dropdownColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          underline: const SizedBox.shrink(),
          style: const TextStyle(fontSize: 11.5, color: Colors.white),
          hint: Text(
            'Chọn giọng đọc',
            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
          ),
          // THƯ-45: hai dòng/mục — tên + «giọng nam/nữ · miền · phong cách»
          // (hoặc «chưa có thông tin»). `itemHeight: null` để mục tự co theo
          // nội dung: cỡ chữ lớn không bị cắt mất dòng thông tin.
          itemHeight: null,
          items: [
            for (final v in _voices)
              DropdownMenuItem<String>(
                value: v.id,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            v.name,
                            maxLines: 1,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: (v.origin == 'cloned'
                                    ? Colors.purple
                                    : Colors.green)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            context.uiText(v.origin == 'cloned'
                                ? 'Đã clone'
                                : v.id == VieneuTtsCore.defaultVoiceId
                                    ? 'Mặc định'
                                    : 'Giọng mẫu'),
                            style: TextStyle(
                              fontSize: 11,
                              color: v.origin == 'cloned'
                                  ? Colors.purple[200]
                                  : Colors.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      voiceMetadataLine(context, v),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.25,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: _previewing || _selecting ? null : (id) {
            if (id != null) _selectVoice(id);
          },
        ),
        Text(
          context.uiText('Chọn giọng rồi nghe thử trực tiếp bằng VieNeu, không dùng giọng thay thế.'),
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _selecting ? null : _previewVoice,
          style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          icon: Icon(_previewing ? Icons.stop : Icons.play_arrow),
          label: Text(context.uiText(_previewing ? 'Dừng' : 'Nghe thử VieNeu-TTS')),
        ),
        if (_previewing)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_actionError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.uiText(_actionError!),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.error)),
          ),
        if (_errorDetails != null)
          ExpansionTile(
            title: Text(context.uiText('Chi tiết')),
            children: [SelectableText(_errorDetails!)],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _showVoiceDiagnostics,
            icon: const Icon(Icons.fact_check_outlined,
                size: 14, color: Colors.white38),
            label: Text(
              context.uiText('Không thấy giọng vừa import?'),
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ],
    );
  }
}

/// audio.cpp + VieNeu-TTS đều Apache-2.0 → tương thích với giấy phép
/// in4up Source-Available Non-Commercial License; credit trong Settings.
class _LicenseSection extends StatelessWidget {
  final Color color;

  const _LicenseSection({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: const Column(
        children: [
          _LicenseTile(
            title: 'audio.cpp',
            subtitle: 'Runtime TTS GGUF (CPU), github.com/0xShug0/audio.cpp',
            license: 'Apache License 2.0',
          ),
          Divider(color: AppColors.borderSubtle, height: 1, indent: 14),
          _LicenseTile(
            title: 'VieNeu-TTS v3 Turbo',
            subtitle:
                'Giọng đọc Tiếng Việt (GGUF), pnnbao-ump/VieNeu-TTS-v3-Turbo',
            license: 'Apache License 2.0',
          ),
        ],
      ),
    );
  }
}

class _LicenseTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String license;

  const _LicenseTile({
    required this.title,
    required this.subtitle,
    required this.license,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(title, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        '${context.uiText(subtitle)} · $license',
        style: const TextStyle(fontSize: 11, color: Colors.white60),
      ),
    );
  }
}
