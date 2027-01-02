// lib/screens/settings/stt_model_settings_screen.dart
// 2026-09-03: trigger CI root cho fix STT SIGSEGV crash 2 —
// ensurePluginModelFile align ggml-<level>.bin với model manager đã verify
// (packages/in4up_stt — ngoài paths của app_analyze.yml).

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:file_picker/file_picker.dart' as fp; // cho FilePicker
import 'package:path_provider/path_provider.dart';
// FIX nghiệm thu 251e (2026-08-25): bỏ import googleapis/analytics (auto-import
// nhầm — file không dùng symbol nào của googleapis) + material trực tiếp.
// localized_material đã export material (hide Text) + Text localized.
import 'package:flutter/foundation.dart'
    show debugPrint, kReleaseMode, visibleForTesting;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/providers/locale_provider.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:in4up_stt/sherpa_model_manager.dart';
import 'package:in4up_stt/stt_model_manager.dart';
import 'package:in4up_stt/in4up_stt.dart';
import 'package:in4up_stt/tts/piper_voice_catalog.dart';
import 'package:in4up_stt/tts/sherpa_piper_tts_core.dart';

import '../../features/tts/piper_voice_prefs.dart';
import '../../features/screen_translate/screen_translate_card.dart';
import '../../features/translation/translation_toolbar.dart';
import '../../features/translation/translation_service.dart';

import '../../services/battery_optimization_service.dart';
import '../../services/image_cache_policy.dart';
import '../../services/model_idle_watchdog.dart';
import '../../services/saf_model_folder_service.dart';

import 'ai_providers_screen.dart';
import 'whisper_runtime_card.dart';
import 'asr_unsupported_layout_text.dart';

import '../../core/language/app_language.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/surface_tone.dart';
import '../../core/theme/app_glass.dart';
import '../../core/theme/app_radius.dart';

class SttModelSettingsScreen extends StatelessWidget {
  const SttModelSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // GLASS-SYNC-001: AppBar kính jade + nền thủy triều khi bật gương.
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor:
            glassOn ? Colors.transparent : AppSurfaceTone.elevated,
        flexibleSpace: glassOn
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('Quản lý Model AI'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              context.uiText(
                'STT · VAD · TTS offline — models 1 chỗ, tinh chỉnh ở tab chức năng',
              ),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        // SETTINGS-UI-COMPACT-001: 2 ghi chú chỉ-để-đọc (tải khi bấm / pin)
        // không chiếm 2 thẻ lớn giữa danh sách — gom vào 1 sheet sau nút "!".
        //
        // BATTERY-OPT-001 (owner 2026-11-09): BỎ icon pin trên AppBar.
        // Trước đây màn này có 2 tín hiệu về pin (icon cam trên AppBar + thẻ
        // pin trong sheet) ⇒ cùng với thông báo lúc mở app, người dùng gặp
        // nhiều chỗ nói về pin. Nay chỉ còn MỘT chỗ: thẻ pin trong sheet "!"
        // (xem `_BatteryOptimizationCard`), và nó mở thẳng màn tối ưu pin của
        // hệ thống.
        actions: const [
          _InfoSheetButton(),
        ],
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _LanguageSettingCard(),
            const SizedBox(height: 8),
            // WP0 (API-001): entry tới màn Server & API (cloud / LAN) — tầng
            // API tuỳ chọn BYOK, tắt mặc định, offline-first giữ nguyên.
            Card(
              color: AppSurfaceTone.elevated,
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.cardBorder,
                side: BorderSide(
                  color: AppColors.accentPrimary.withValues(alpha: 0.42),
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.dns_rounded,
                    color: AppColors.accentPrimary,
                  ),
                ),
                title: Text(
                  AppLocalizations.of(context).aiProvidersEntryTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    AppLocalizations.of(context).aiProvidersEntrySubtitle,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AiProvidersScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            // ── 1. Whisper ─────────────────────────────────────────────────
            _SettingsSection(
              icon: Icons.graphic_eq_rounded,
              color: Colors.deepPurpleAccent,
              title: context.uiText('Whisper — bóc băng audio thành chữ'),
              subtitle: context.uiText(
                '2 dòng model: đa ngôn ngữ (99 ngôn ngữ) và English-only (.en)',
              ),
              initiallyExpanded: true,
              // KHÔNG `const`: điều kiện `if (...)` trong list const đòi hỏi hằng
              // số biên dịch, còn `isSupported` đọc `Platform.isAndroid`.
              children: [
                // WHISPER-CLI-WIN-001 (audit 1.29.0-Beta) — bộ chạy CLI
                // (whisper-cli.exe + whisper.dll + ggml*.dll + SDL2.dll). Model
                // .bin KHÔNG đủ để chạy: thiếu whisper.dll thì Windows trả
                // exit -1073741515 mà không in gì ra stderr.
                if (WhisperRuntimeCard.isSupported) const WhisperRuntimeCard(),
                const _WhisperSectionBody(),
              ],
            ),
            // ── 2. Parakeet ───────────────────────────────────────────────
            _SettingsSection(
              icon: Icons.bolt_rounded,
              color: Colors.amberAccent,
              title: context.uiText('Parakeet — 25 ngôn ngữ châu Âu'),
              subtitle: context.uiText(
                'TDT 0.6B v3 int8 · ~670MB · offline (không có tiếng Việt)',
              ),
              children: const [
                _SherpaAsrCard(profileIds: [kParakeetProfileId]),
              ],
            ),
            // ── 3. Zipformer (live STT) ────────────────────────────────────
            _SettingsSection(
              icon: Icons.sensors_rounded,
              color: Colors.tealAccent,
              title: context.uiText('Zipformer — nhận diện trực tiếp'),
              subtitle: context.uiText(
                'Tiếng Việt (offline + VAD) · English (streaming)',
              ),
              children: const [
                _SherpaAsrCard(profileIds: [
                  'asr-vi-30M-int8',
                  'asr-en-20M-streaming-int8',
                  'asr-zh-small-int8',
                  'asr-ru-int8',
                  'asr-ja-en',
                ]),
              ],
            ),
            // ── 4. VAD ─────────────────────────────────────────────────────
            _SettingsSection(
              icon: Icons.hearing_rounded,
              color: Colors.lightGreenAccent,
              title: context.uiText('Silero VAD — lọc khoảng lặng'),
              subtitle: context.uiText('Tạo lời file dài nhanh, không đơ UI'),
              children: const [_SileroVadCard()],
            ),
            // ── 5. Piper TTS ───────────────────────────────────────────────
            _SettingsSection(
              icon: Icons.record_voice_over_rounded,
              color: Colors.cyanAccent,
              title: context.uiText('Piper TTS — đọc chữ offline'),
              subtitle: context.uiText('Giọng neural cho cabin & tab Đọc'),
              children: const [_PiperModelCard()],
            ),
            // ── 6. Gemma ───────────────────────────────────────────────────
            _SettingsSection(
              icon: Icons.smart_toy_outlined,
              color: Colors.lightBlueAccent,
              title: context.uiText('Gemma — AI Chat offline'),
              subtitle: context.uiText('File .gguf, chạy trên máy'),
              children: const [_GemmaChatModelCard()],
            ),
            // ── 7. Dịch offline/online ─────────────────────────────────────
            _SettingsSection(
              icon: Icons.translate_rounded,
              color: Colors.teal,
              title: context.uiText('Dịch offline & online — Hy-MT & ML Kit'),
              subtitle: context.uiText('Dùng chung cho tab Đọc, Dịch Cabin, PDF'),
              children: const [_TranslationModelSettingsCard()],
            ),
            // ── 8. Dịch màn hình (Android) ─────────────────────────────────
            _SettingsSection(
              icon: Icons.bubble_chart_outlined,
              color: Colors.lightBlue,
              title: context.uiText('Dịch màn hình — bong bóng nổi'),
              subtitle: context.uiText('Chỉ Android · cần quyền chụp màn hình'),
              children: const [ScreenTranslateCard()],
            ),
            // ── 9. Hiệu năng & bộ nhớ (PERF-001) ──────────────────────────
            _SettingsSection(
              icon: Icons.eco_rounded,
              color: Colors.greenAccent,
              title: context.uiText('Hiệu năng & bộ nhớ'),
              subtitle: context.uiText(
                'Nhả model khi rảnh (tiết kiệm RAM) · chẩn đoán bộ nhớ',
              ),
              children: const [_PerformanceMemoryCard()],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Nút "!" ở góc: mở sheet chứa các ghi chú chỉ-để-đọc (tải model khi bấm,
/// quyền pin, nơi lưu model) — không chiếm chỗ trong danh sách chính.
class _InfoSheetButton extends StatelessWidget {
  const _InfoSheetButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.info_outline),
      tooltip: context.uiText('Thông tin & lưu ý'),
      onPressed: () => showModelInfoSheet(context),
    );
  }
}

/// Mở sheet thông tin/lưu ý — cửa DUY NHẤT tới phần quyền pin.
Future<void> showModelInfoSheet(BuildContext context) {
  return showAppGlassModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppSurfaceTone.modal,
    builder: (_) => const SafeArea(
      top: false,
      child: _ModelInfoSheet(),
    ),
  );
}

class _ModelInfoSheet extends StatelessWidget {
  const _ModelInfoSheet();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (context, scroll) {
        return ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.uiText('Thông tin & lưu ý'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _InfoNote(
              icon: Icons.cloud_download_outlined,
              title: context.uiText('Chỉ tải khi bạn bấm'),
              body: context.uiText(
                'Bấm Tải về để lấy model từ mạng (HuggingFace). '
                'App KHÔNG tự tải khi khởi động — tránh lỗi "Connection closed" '
                'trên tablet. Đã có file thì dùng Import.',
              ),
            ),
            const SizedBox(height: 8),
            const _BatteryOptimizationCard(dense: true),
            const SizedBox(height: 8),
            _InfoNote(
              icon: Icons.folder_outlined,
              title: context.uiText('Model nằm trong bộ nhớ riêng của app'),
              body: context.uiText(
                'Xoá app là mất model đã tải/import. Model không gửi dữ liệu '
                'âm thanh ra ngoài — mọi thứ chạy trên máy.',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InfoNote extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _InfoNote({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.tealAccent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(body, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Một nhóm cài đặt gập/mở được — thay cho các dòng tiêu đề toàn chữ.
class _SettingsSection extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool initiallyExpanded;

  const _SettingsSection({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    required this.children,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey<String>('model-settings-$title'),
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: color.withValues(alpha: 0.18),
          child: Icon(icon, size: 18, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                    ),
              ),
        children: children,
      ),
    );
  }
}

/// BATTERY-OPT-001 — Thẻ cho phép người dùng bật/kiểm tra quyền
/// "Dừng tối ưu mức sử dụng pin" bất cứ lúc nào.
class _BatteryOptimizationCard extends StatefulWidget {
  /// true = bản gọn dùng trong sheet "Thông tin & lưu ý" (không chiếm chỗ
  /// trong danh sách chính khi quyền đã được cấp).
  final bool dense;

  const _BatteryOptimizationCard({this.dense = false});

  @override
  State<_BatteryOptimizationCard> createState() =>
      _BatteryOptimizationCardState();
}

class _BatteryOptimizationCardState extends State<_BatteryOptimizationCard>
    with WidgetsBindingObserver {
  bool? _granted;

  @override
  void initState() {
    super.initState();
    // BATTERY-OPT-001: khi user bấm "Cho phép" app mở THẲNG màn tối ưu pin của
    // hệ thống (không còn dialog riêng), rồi họ tự bật rồi quay lại. Phải
    // nghe vòng đời để cập nhật trạng thái khi quay lại — nếu không thẻ vẫn
    // hiện "Chưa cho phép" dù đã bật.
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final ok = await BatteryOptimizationService.isIgnoringBatteryOptimizations();
    if (mounted) setState(() => _granted = ok);
  }

  @override
  Widget build(BuildContext context) {
    if (!BatteryOptimizationService.isSupported) {
      return const SizedBox.shrink();
    }
    final granted = _granted ?? false;
    return Card(
      margin: widget.dense ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        dense: widget.dense,
        contentPadding:
            widget.dense ? const EdgeInsets.symmetric(horizontal: 4) : null,
        leading: Icon(
          granted
              ? Icons.battery_charging_full_rounded
              : Icons.battery_alert_rounded,
          color: granted ? Colors.green : Colors.orangeAccent,
        ),
        title: Text(
          context.uiText('Dừng tối ưu mức sử dụng pin'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        subtitle: Text(
          context.uiText(
            granted
                ? 'Đã cho phép — In4Up có thể chạy ngầm, pin không bị hạn chế.'
                : 'Chưa cho phép — hệ thống có thể tạm dừng model STT/AI khi '
                    'app chạy ngầm.',
          ),
          style: const TextStyle(fontSize: 11),
        ),
        trailing: granted
            ? const Icon(Icons.check_circle, color: Colors.green)
            : FilledButton(
                onPressed: () async {
                  await BatteryOptimizationService.requestPermission(context);
                  await _refresh();
                },
                child: Text(context.uiText('Cho phép')),
              ),
      ),
    );
  }
}

/// Bộ chọn dòng model Whisper: đa ngôn ngữ ↔ English-only.
///
/// WHISPER-VARIANT-001 — cùng một kích thước có 2 bản (`ggml-base.bin` đa ngữ
/// và `ggml-base.en.bin` chỉ tiếng Anh). Người dùng chọn dòng trước, rồi mới
/// chọn kích thước ⇒ danh sách gọn, không phải cuộn 9 thẻ cùng lúc.
class _WhisperSectionBody extends StatefulWidget {
  const _WhisperSectionBody();

  @override
  State<_WhisperSectionBody> createState() => _WhisperSectionBodyState();
}

class _WhisperSectionBodyState extends State<_WhisperSectionBody> {
  bool _englishOnly = false;

  @override
  Widget build(BuildContext context) {
    final levels = _englishOnly
        ? kWhisperEnglishOnlyLevels
        : kWhisperMultilingualLevels;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [
            ButtonSegment<bool>(
              value: false,
              icon: const Icon(Icons.public, size: 16),
              label: Text(context.uiText('Đa ngôn ngữ')),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: const Icon(Icons.text_fields_rounded, size: 16),
              label: Text(context.uiText('Chỉ tiếng Anh')),
            ),
          ],
          selected: {_englishOnly},
          onSelectionChanged: (selection) =>
              setState(() => _englishOnly = selection.first),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              _englishOnly
                  ? Icons.info_outline_rounded
                  : Icons.language_rounded,
              size: 14,
              color: Colors.grey,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                context.uiText(
                  _englishOnly
                      ? 'English-only (.en): chính xác hơn cho audio tiếng Anh, '
                          'cùng dung lượng với bản đa ngữ. KHÔNG nhận tiếng Việt '
                          'hay ngôn ngữ khác.'
                      : 'Đa ngôn ngữ: nhận diện 99 ngôn ngữ (kể cả tiếng Việt) '
                          'bằng cùng một file model.',
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                    ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...levels.map((level) => _ModelCard(level: level)),
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  final WhisperModelLevel level;
  const _ModelCard({required this.level});

  @override
  Widget build(BuildContext context) {
    final manager = SttModelManager();

    return StreamBuilder<SttModelInfo>(
      stream: manager.watchModel(level),
      initialData: manager.getModelInfo(level),
      builder: (context, snapshot) {
        final info = snapshot.data!;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──────────────────────────────────────────
                Row(
                  children: [
                    _StatusIcon(status: info.status),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                context.uiText('Whisper ${level.displayLabel}'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              if (level.isEnglishOnly) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.lightBlue.withValues(
                                      alpha: 0.18,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    context.uiText('English-only'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.lightBlueAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Text(
                            context.uiText(level.description),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _StatusBadge(status: info.status),
                  ],
                ),

                const SizedBox(height: 12),

                // ── Progress (chỉ hiện khi tải) ─────────────────────
                if (info.isDownloading) ...[
                  LinearProgressIndicator(
                    value: info.downloadProgress,
                    backgroundColor: AppColors.textMuted,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.uiText('${(info.downloadProgress * 100).toStringAsFixed(1)}% '
                    '· ${(info.downloadProgress * level.sizeInMB).toStringAsFixed(0)}'
                    '/${level.sizeInMB}MB'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],

                // ── Error message ────────────────────────────────────
                if (info.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      info.errorMessage!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // ── Action buttons ───────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (info.isDownloading) ...[
                      // Nút Huỷ download
                      TextButton.icon(
                        icon: const Icon(Icons.cancel, size: 16),
                        label: const Text('Huỷ'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        onPressed: () => manager.cancelDownload(level),
                      ),
                    ] else if (info.isReady) ...[
                      TextButton.icon(
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('Import'),
                        onPressed: () =>
                            _importModel(context, manager, level),
                      ),
                      // Nút Xoá
                      TextButton.icon(
                        icon: const Icon(Icons.delete, size: 16),
                        label: Text(context.uiText('Xoá (${level.sizeInMB}MB)')),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        onPressed: () =>
                            _confirmDelete(context, manager, level),
                      ),
                    ] else ...[
                      TextButton.icon(
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('Import'),
                        onPressed: () =>
                            _importModel(context, manager, level),
                      ),
                      // Size label + Nút Tải
                      Text(
                        context.uiText('${level.sizeInMB}MB'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Tải về'),
                        onPressed: () =>
                            _handleDownload(context, manager, level),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleDownload(
    BuildContext context,
    SttModelManager manager,
    WhisperModelLevel level,
  ) async {
    if (level.sizeInMB >= 100) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(
            context.uiText('Tải Whisper ${level.displayLabel}?'),
          ),
          // Ghép từ các câu ĐỘC LẬP (không nội suy nhiều tầng) để mỗi câu
          // khớp đúng 1 key dịch — trước đây cả khối là 1 chuỗi nội suy nên
          // locale ≠ vi không tra được bản dịch nào.
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.uiText('Dung lượng khoảng ${level.sizeInMB}MB.'),
              ),
              const SizedBox(height: 8),
              if (level.isEnglishOnly) ...[
                Text(
                  context.uiText(
                    'Bản English-only CHỈ nhận tiếng Anh — audio tiếng Việt/'
                    'ngôn ngữ khác sẽ ra sai.',
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                context.uiText(
                  'Nên dùng Wi-Fi và giữ app mở trong lúc tải. Nếu mạng đứt, '
                  'bấm Tải về lại — app thử lại từ HuggingFace.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Hoặc Import nếu bạn đã có file ${level.fileName}.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Huỷ'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tải về'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    manager.downloadModel(level);
  }

  Future<void> _importModel(
    BuildContext context,
    SttModelManager manager,
    WhisperModelLevel level,
  ) async {
    final result = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: ['bin'],
    );

    final filePath = result?.files.single.path;
    if (filePath == null || filePath.isEmpty) return;
    if (!context.mounted) return;

    final success = await manager.importModelFromPath(
      filePath,
      level: level,
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.uiText(success
              ? '✅ Import ${level.name.toUpperCase()} thành công!'
              : '❌ Import thất bại — sai file hoặc file bị lỗi'),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SttModelManager manager,
    WhisperModelLevel level,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.uiText('Xoá model ${level.displayLabel}?')),
        content: Text(
          context.uiText(
            'Sẽ giải phóng ${level.sizeInMB}MB. Bạn cần tải lại để dùng tính năng này.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (confirm == true) manager.deleteModel(level);
  }
}

// ── Helper Widgets ────────────────────────────────────────────────────────────

class _StatusIcon extends StatelessWidget {
  final ModelStatus status;
  const _StatusIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      ModelStatus.downloaded => const Icon(
          Icons.check_circle,
          color: Colors.green,
        ),
      ModelStatus.downloading => const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ModelStatus.corrupted => const Icon(
          Icons.warning,
          color: Colors.orange,
        ),
      ModelStatus.insufficientSpace => const Icon(
          Icons.storage,
          color: Colors.red,
        ),
      _ => const Icon(
          Icons.cloud_download_outlined,
          color: Colors.grey,
        ),
    };
  }
}

class _StatusBadge extends StatelessWidget {
  final ModelStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      ModelStatus.downloaded => ('Sẵn sàng', Colors.green),
      ModelStatus.downloading => ('Đang tải', Colors.blue),
      ModelStatus.corrupted => ('Lỗi file', Colors.orange),
      ModelStatus.insufficientSpace => ('Hết bộ nhớ', Colors.red),
      _ => ('Chưa tải', Colors.grey),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }
}

class _LanguageSettingCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final localeProvider = context.watch<LocaleProvider>();
    final currentLocale = localeProvider.locale;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.language, color: Colors.teal),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Ngôn ngữ ứng dụng',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            DropdownButton<String>(
              value: currentLocale == null
                  ? 'system'
                  : '${currentLocale.languageCode}${currentLocale.countryCode == null ? '' : '_${currentLocale.countryCode}'}',
              underline: const SizedBox(),
              items: [
                const DropdownMenuItem(
                  value: 'system',
                  child: Text('🌐 Hệ thống'),
                ),
                ...AppLanguageCatalog.languages.map(
                  (language) => DropdownMenuItem(
                    value: language.appLocaleCode,
                    child: Text(
                      context.uiText('${language.flag} ${language.nativeName} '
                      '(${language.englishName})'),
                    ),
                  ),
                ),
              ],
              selectedItemBuilder: (_) => [
                const Text('🌐 Auto'),
                ...AppLanguageCatalog.languages.map(
                  (language) => Text(
                    context.uiText('${language.flag} ${language.translationCode}'),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value == null || value == 'system') {
                  localeProvider.setLocale(null);
                } else {
                  final parts = value.split('_');
                  if (parts.length == 2) {
                    localeProvider.setLocale(Locale(parts[0], parts[1]));
                  } else {
                    localeProvider.setLocale(Locale(parts[0]));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SILERO VAD CARD — model detect khoảng lặng (tạo lời file dài nhanh)
// ═══════════════════════════════════════════════════════════════════════════

class _SileroVadCard extends StatefulWidget {
  const _SileroVadCard();

  @override
  State<_SileroVadCard> createState() => _SileroVadCardState();
}

class _SileroVadCardState extends State<_SileroVadCard> {
  final _manager = SherpaModelManager();

  @override
  void initState() {
    super.initState();
    _manager.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SherpaModelInfo>(
      stream: _manager.watchVad(),
      initialData: _manager.vadInfo,
      builder: (context, snapshot) {
        final info = snapshot.data!;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.hearing, color: Colors.teal),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Silero VAD (Silero Voice Activity)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Loại bỏ khoảng lặng — tạo lời file 30p chỉ vài phút, không đơ UI',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _VadBadge(ready: info.isReady),
                  ],
                ),
                const SizedBox(height: 8),

                if (info.isDownloading) ...[
                  LinearProgressIndicator(
                    value: info.downloadProgress,
                    backgroundColor: AppColors.textMuted,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.uiText('${(info.downloadProgress * 100).toStringAsFixed(1)}% · ~629KB'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],

                if (info.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      info.errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (info.isDownloading)
                      TextButton.icon(
                        icon: const Icon(Icons.cancel, size: 16),
                        label: const Text('Huỷ'),
                        style:
                            TextButton.styleFrom(foregroundColor: Colors.red),
                        onPressed: _manager.cancelVadDownload,
                      )
                    else ...[
                      TextButton.icon(
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('Import'),
                        onPressed: () => _importVad(context),
                      ),
                      if (info.isReady)
                        TextButton.icon(
                          icon: const Icon(Icons.delete, size: 16),
                          label: const Text('Xoá'),
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.red),
                          onPressed: () => _manager.deleteVad(),
                        ),
                      const Text('~0.6MB',
                          style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Tải về'),
                        onPressed: info.isReady
                            ? null
                            : () => _manager.downloadVad(),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _importVad(BuildContext context) async {
    final result = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: ['onnx'],
    );
    final path = result?.files.single.path;
    if (path == null || path.isEmpty) return;
    final ok = await _manager.importVadFromPath(path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(ok
            ? '✅ Import Silero VAD thành công!'
            : '❌ Import thất bại — cần silero_vad.onnx (k2-fsa ~629KB)')),
      ),
    );
  }
}

class _VadBadge extends StatelessWidget {
  final bool ready;
  const _VadBadge({required this.ready});

  @override
  Widget build(BuildContext context) {
    final (label, color) =
        ready ? ('Sẵn sàng', Colors.green) : ('Chưa cài', Colors.grey);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11)),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PIPER TTS CARD — giọng neural offline (cabin dịch, đọc chữ không cần mạng)
// ═══════════════════════════════════════════════════════════════════════════

class _PiperModelCard extends StatefulWidget {
  const _PiperModelCard();

  @override
  State<_PiperModelCard> createState() => _PiperModelCardState();
}

class _PiperModelCardState extends State<_PiperModelCard> {
  final _manager = SherpaModelManager();

  @override
  void initState() {
    super.initState();
    _manager.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SherpaPiperInfo>(
      stream: _manager.watchPiper(),
      initialData: _manager.piperInfo,
      builder: (context, snapshot) {
        final info = snapshot.data!;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.record_voice_over, color: Colors.teal),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Piper TTS (offline neural)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Đọc chữ offline không cần mạng — giọng neural tự nhiên',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _PiperBadge(info: info),
                  ],
                ),

                // Trạng thái espeak-ng-data (bắt buộc cho mọi giọng)
                const SizedBox(height: 8),
                _EspeakRow(
                  installed: info.espeakInstalled,
                  onDownload: info.espeakInstalled || info.isDownloading
                      ? null
                      : () => _downloadEspeak(context),
                ),

                // Danh sách giọng đã cài
                if (info.voices.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...info.voices.map((v) => _PiperVoiceRow(
                        voice: v,
                        onDelete: () => _manager.deletePiperVoice(v.name),
                        onSelect: () async {
                          // PSRC-230 — ngôn ngữ lấy từ config giọng nếu có
                          // (`<name>.onnx.json`), và KHÔNG ghi vào
                          // `TtsService._selectedVoiceId` dùng chung: giọng
                          // Piper thuộc kho riêng theo ngôn ngữ, ghi chung thì
                          // câu ngôn ngữ khác cũng bị đọc bằng giọng này.
                          final lang = v.languageCode.isNotEmpty
                              ? v.languageCode
                              : SherpaPiperTtsCore.langFromVoiceName(v.name);
                          await PiperVoicePrefs.instance
                              .setVoiceForLang(lang, v.name);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.uiText(
                                  'Đã chọn ${v.name} cho ${lang.isEmpty ? 'mặc định' : lang}',
                                ),
                              ),
                            ),
                          );
                        },
                      )),
                ],

                const SizedBox(height: 8),

                if (info.isDownloading) ...[
                  LinearProgressIndicator(
                    value: info.downloadProgress,
                    backgroundColor: AppColors.textMuted,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.uiText(
                      'Đang tải bundle Piper… ${(info.downloadProgress * 100).toStringAsFixed(1)}%',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],

                if (info.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      info.errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // Hướng dẫn khi chưa có gì
                if (info.voices.isEmpty && !info.isDownloading)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade900.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.amber.shade900.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Text(
                      'Chưa có giọng Piper. Bấm "Tải giọng" — app tự tải, '
                      'giải nén và cài. Không cần ZArchiver.',
                      style: TextStyle(fontSize: 12, color: Colors.amberAccent),
                    ),
                  ),

                const SizedBox(height: 8),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (info.isDownloading)
                      TextButton.icon(
                        icon: const Icon(Icons.cancel, size: 16),
                        label: const Text('Huỷ'),
                        style:
                            TextButton.styleFrom(foregroundColor: Colors.red),
                        onPressed: _manager.cancelPiperDownload,
                      )
                    else ...[
                      TextButton.icon(
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('Import thư mục'),
                        onPressed: () => _importFolder(context),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.insert_drive_file, size: 16),
                        label: const Text('Import file'),
                        onPressed: () => _importFiles(context),
                      ),
                      if (info.voices.isNotEmpty)
                        TextButton.icon(
                          icon: const Icon(Icons.delete_sweep, size: 16),
                          label: const Text('Xoá hết'),
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.red),
                          onPressed: () => _confirmDeleteAll(context),
                        ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Tải giọng'),
                        onPressed: () => _downloadPiperBundle(context),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _importFolder(BuildContext context) async {
    // M4U-IMPORT-002 — Android SAF: thư mục `content://` không đọc được bằng
    // dart:io ⇒ bản cũ báo "thư mục rỗng". Stage bằng native SAF (giữ cấu
    // trúc con, kể cả espeak-ng-data) rồi import như thư mục thật.
    final saf = await SafModelFolderService.pickAndStage(
      // '' = file KHÔNG có đuôi (phontab/phonindex… của espeak-ng-data).
      extensions: const [
        '',
        'onnx',
        'txt',
        'json',
        'vocab',
        'bz2',
        'gz',
        'tgz',
      ],
    );
    if (saf.outcome == SafModelFolderOutcome.cancelled) return;

    String? msg;
    if (saf.isStaged) {
      try {
        msg = await _manager.importPiperFolder(saf.stagingDir!.path);
      } finally {
        await SafModelFolderService.deleteStaging(saf.stagingDir);
      }
    } else if (saf.outcome == SafModelFolderOutcome.failed) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
              'Không đọc được thư mục đã chọn. Hãy thử lại, hoặc chọn trực tiếp các file .onnx trong thư mục.')),
        ),
      );
      return;
    } else {
      // Không có SAF native (iOS/Desktop) → picker thường.
      final path = await fp.FilePicker.getDirectoryPath();
      if (path == null || path.isEmpty) return;
      msg = await _manager.importPiperFolder(path);
    }
    if (msg == null) return;
    if (!mounted) return;
    if (msg.startsWith(SherpaModelManager.safEmptyPrefix)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('Thư mục không thể mở trực tiếp (SAF). Vui lòng chọn file trong thư mục.'),
          ),
        ),
      );
      await _importFiles(context);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(msg))));
  }

  Future<void> _importFiles(BuildContext context) async {
    // I4U18-MODEL-IMPORT-001 (C2.1) — FileType.any: file espeak-ng-data
    // (phontab/phonindex/phondata/intonations/*_dict) KHÔNG có extension nên
    // filter cũ không bao giờ chọn được → "kèm thư mục espeak nhưng app
    // không tự nhận". Manager tự lọc file hợp lệ (scanner thống nhất).
    final result = await fp.FilePicker.pickFiles(
      type: fp.FileType.any,
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final named = <String, Uint8List>{};
    final paths = <String>[];
    for (final f in result.files) {
      final bytes = f.bytes;
      if (bytes != null && bytes.isNotEmpty) {
        named[f.name] = bytes;
      } else if (f.path != null && f.path!.isNotEmpty) {
        paths.add(f.path!);
      }
    }
    final String msg;
    if (named.isNotEmpty) {
      msg = await _manager.importPiperNamedBytes(named);
    } else if (paths.isNotEmpty) {
      msg = await _manager.importPiperFiles(paths);
    } else {
      msg = 'Không đọc được file (SAF). Thử chọn lại hoặc Tải phonemizer.';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.uiText(msg))),
    );
  }

  Future<void> _downloadEspeak(BuildContext context) async {
    final msg = await _manager.downloadEspeakData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _downloadPiperBundle(BuildContext context) async {
    // PSRC-252 — một nơi chọn giọng duy nhất (bản cũ có SimpleDialog 3 giọng
    // CHÈA NGANG sheet đầy đủ → người dùng không thấy các ngôn ngữ mới).
    final voice = await showAppGlassModalSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppSurfaceTone.modal,
      builder: (_) => const SafeArea(
        top: false,
        child: _PiperVoiceDownloadSheet(),
      ),
    );
    if (voice == null || !mounted) return;

    final installedDir = await _manager.downloadPiperBundle(voice: voice);
    if (!mounted) return;

    if (installedDir != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.uiText('Đã cài giọng $voice — dùng được ngay.'),
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xoá toàn bộ model Piper?'),
        content: const Text(
            'Sẽ xoá mọi giọng + espeak-ng-data. Cần tải lại để dùng TTS offline.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Xoá hết'),
          ),
        ],
      ),
    );
    if (confirm == true) _manager.deletePiperAll();
  }
}

class _PiperVoiceDownloadSheet extends StatefulWidget {
  const _PiperVoiceDownloadSheet({super.key});

  @override
  State<_PiperVoiceDownloadSheet> createState() =>
      _PiperVoiceDownloadSheetState();
}

/// PSRC-252 — danh sách ưu tiên được render DẠNG GỘP: mỗi ngôn ngữ là một
/// dòng với số giọng; chỉ khi bấm mũi tên mới hiện từng model. Người dùng
/// không bị dội ~40 dòng model ngay lần đầu mở Cài đặt.
class _PiperVoiceDownloadSheetState extends State<_PiperVoiceDownloadSheet> {
  bool _showMore = false;
  final AudioPlayer _previewPlayer = AudioPlayer();
  int _previewRequest = 0;

  @override
  void dispose() {
    _previewRequest++;
    unawaited(_previewPlayer.dispose());
    super.dispose();
  }

  Future<void> _preview(PiperVoiceOffer voice) async {
    final request = ++_previewRequest;
    try {
      await _previewPlayer.stop();
      if (!mounted || request != _previewRequest) return;
      await _previewPlayer.setUrl(voice.hfSampleUrl);
      if (!mounted || request != _previewRequest) return;
      await _previewPlayer.play();
    } catch (_) {
      if (!mounted || request != _previewRequest) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.uiText('Không có mẫu nghe hoặc không kết nối được.')),
      ));
    }
  }

  final Map<String, ExpansionTileController> _languageTiles = {};
  String? _sriLankaChoice;

  static const _priorityNote =
      'Chọn ngôn ngữ trước, sau đó mở ra để chọn giọng. Dung lượng tính theo '
      'file model, không phải RAM cần để chạy.';
  // PSRC-260 — Tamil/Burmese vẫn KHÔNG có model Piper tải thật: không dựng
  // chúng thành lựa chọn nổi bật ở đầu sheet, chỉ ghi chú gọn ở cuối.
  // PIPER-SRC-001 — Sinhala ĐÃ có giọng thật (kiểm 2026-12-09) nên đã ra khỏi
  // danh sách này; ngày kiểm trong câu dưới phải khớp ngày ở
  // `PiperVoiceCatalog` (nguồn sự thật), đừng để cũ.
  static const _noNativeVoice =
      'Piper chưa có giọng bản xứ cho các ngôn ngữ dưới đây (khảo sát '
      'rhasspy/piper-voices 2026-12-09). Hãy dùng Edge TTS/giọng hệ thống, '
      'hoặc tự import model tương thích — đừng tải nhầm giọng của ngôn ngữ '
      'khác.';
  static const _sriLankaNote =
      'Sri Lanka là quốc gia, không phải tên ngôn ngữ. Hãy chọn cụ thể: '
      'Sinhala, Tamil hoặc English.';

  @override
  Widget build(BuildContext context) {
    final featured = PiperVoiceCatalog.featured();
    final extra = PiperVoiceCatalog.more();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: ListView(
            key: const Key('piper-voice-download-sheet'),
            controller: scroll,
            children: [
              Text(
                context.uiText('Tải giọng Piper (tự cài)'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                context.uiText(_priorityNote),
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
              TextButton.icon(
                onPressed: () { _previewRequest++; _previewPlayer.stop(); },
                icon: const Icon(Icons.stop),
                label: Text(context.uiText('Dừng mẫu nghe')),
              ),
              Text(context.uiText('Nghe thử cần mạng; một số giọng không có mẫu.'),
                  style: TextStyle(fontSize: 11, color: Colors.grey[500])),
              const SizedBox(height: 12),
              _buildSriLankaChooser(context),
              const SizedBox(height: 4),
              ..._groupTiles(context, featured),
              const SizedBox(height: 8),
              TextButton.icon(
                key: const Key('piper-voice-show-more'),
                onPressed: () => setState(() => _showMore = !_showMore),
                icon: Icon(
                  _showMore ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
                label: Text(
                  context.uiText(
                    _showMore ? 'Ẩn ngôn ngữ khác' : 'Xem thêm ngôn ngữ',
                  ),
                ),
              ),
              if (_showMore) ..._groupTiles(context, extra),
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Nguồn model: HuggingFace rhasspy/piper-voices, '
                  'laonama/viet-pipertts và các repo cộng đồng khác '
                  '(k2-fsa bundle trước, HuggingFace sau).',
                ),
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              ),
              // PSRC-260 — ngôn ngữ chưa có giọng tải thật (Sinhala/Tamil/…)
              // chỉ là MỘT ghi chú gập ở CUỐI, không còn là chip nổi bật trên
              // đầu như bản cũ.
              _buildUnavailableNote(context),
            ],
          ),
        );
      },
    );
  }

  /// PSRC-260: Sinhala/Tamil/Burmese… KHÔNG có giọng Piper tải thật. Thay vì
  /// cụm chip nổi bật ở ĐẦU sheet (bản cũ — khiến Sinhala trông như một lựa
  /// chọn tải được và lốm hơn cả ngôn ngữ dùng được), các ngôn ngữ này chỉ
  /// hiện trong MỘT ghi chú gập ở CUỐI: đủ để giải thích, không gợi tải nhầm.
  /// Danh sách lấy từ [PiperVoiceCatalog.unavailableLanguages] — nguồn sự
  /// kiện duy nhất, không hardcode tên ngôn ngữ trong UI.
  Widget _buildUnavailableNote(BuildContext context) {
    final unavailable = PiperVoiceCatalog.unavailableLanguages;
    if (unavailable.isEmpty) return const SizedBox.shrink();
    return Theme(
      // Bỏ vạch kẻ của ExpansionTile để ghi chú gọn, không như một mục chính.
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const Key('piper-unavailable-note'),
        tilePadding: EdgeInsets.zero,
        childrenPadding:
            const EdgeInsets.only(left: 8, right: 8, bottom: 8),
        leading: Icon(Icons.info_outline, size: 16, color: Colors.grey[500]),
        title: Text(
          context.uiText('Ngôn ngữ Piper chưa có giọng bản xứ'),
          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              context.uiText(_noNativeVoice),
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ),
          for (final lang in unavailable)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  Icon(Icons.block, size: 12, color: Colors.grey[600]),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${lang.languageLabelEn} (${lang.languageCode})',
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// PSRC-252: Sri Lanka cần xác định NGÔN NGỮ trước khi chọn model. Các nút
  /// này chỉ lọc/đi tới nhóm tương ứng — KHÔNG tự coi "Sri Lanka" là một mã
  /// ngôn ngữ và cũng không gán giọng tiếng khác cho Sinhala/Tamil.
  ///
  /// PIPER-SRC-001 — mã ngôn ngữ Piper đứng sau mỗi lựa chọn. `si_LK` ĐÃ có
  /// giọng thật (kiểm 2026-12-09) nên chọn "Sinhala" phải MỞ đúng nhóm đó,
  /// không được hiện ghi chú "chưa có giọng" như bản trước. `ta_LK` vẫn chưa
  /// có ⇒ chỉ hiện ghi chú. Nguồn sự thật là [PiperVoiceCatalog], không
  /// hardcode lại danh sách ngôn ngữ ở đây.
  static const Map<String, String> _sriLankaCodes = {
    'Sinhala': 'si_LK',
    'Tamil': 'ta_LK',
    'English': 'en_US',
  };

  Widget _buildSriLankaChooser(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('Sri Lanka — chọn ngôn ngữ cụ thể'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              context.uiText(_sriLankaNote),
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final choice in <String>['Sinhala', 'Tamil', 'English'])
                  ActionChip(
                    key: Key('piper-sri-lanka-$choice'),
                    label: Text(context.uiText(choice)),
                    onPressed: () {
                      final code = _sriLankaCodes[choice]!;
                      final hasVoice = PiperVoiceCatalog.hasNativeVoice(code);
                      final inMoreList =
                          !PiperVoiceCatalog.priorityLanguageCodes
                              .contains(code);
                      setState(() {
                        _sriLankaChoice = choice;
                        // Nhóm của ngôn ngữ này chỉ được dựng khi danh sách
                        // "xem thêm" mở (vd. `si_LK`); chọn được thì mở luôn.
                        if (hasVoice) _showMore = inMoreList;
                      });
                      // ExpansionTile mở bằng controller: đổi state rồi mới
                      // gán initiallyExpanded sẽ KHÔNG mở tile đã tồn tại, và
                      // tile trong danh sách "xem thêm" chỉ có sau khi rebuild
                      // ⇒ đợi frame kế tiếp rồi mới mở.
                      if (hasVoice) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          _languageTiles[code]?.expand();
                        });
                      }
                    },
                  ),
              ],
            ),
            if (_sriLankaChoice != null &&
                !PiperVoiceCatalog.hasNativeVoice(
                  _sriLankaCodes[_sriLankaChoice]!,
                ))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.uiText(_noNativeVoice),
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _groupTiles(BuildContext context, List<PiperVoiceOffer> voices) {
    final grouped = PiperVoiceCatalog.groupByLanguage(
      voices,
      languageCodes: PiperVoiceCatalog.priorityLanguageCodes,
    );
    final out = <Widget>[];
    for (final entry in grouped.entries) {
      final code = entry.key;
      out.add(
        ExpansionTile(
          key: Key('piper-lang-$code'),
          controller: _languageTiles.putIfAbsent(
            code,
            ExpansionTileController.new,
          ),
          leading: const Icon(Icons.record_voice_over, size: 18),
          title: Text(
            context.uiText(
              '${entry.value.first.languageLabelEn} (${entry.key})',
            ),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            context.uiText('${entry.value.length} giọng'),
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
          children: [
            for (final v in entry.value)
              ListTile(
                key: Key('piper-voice-${v.id}'),
                dense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                title: Text(v.id, style: const TextStyle(fontSize: 12)),
                subtitle: Text(
                  context.uiText(
                    '${v.speaker} · ${v.quality} · ~${v.approxSizeMB}MB',
                  ),
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
                trailing: IconButton(
                  key: Key('piper-preview-${v.id}'),
                  tooltip: context.uiText('Nghe thử giọng'),
                  icon: const Icon(Icons.play_circle_outline, size: 22),
                  onPressed: () => _preview(v),
                ),
                onTap: () => Navigator.pop(context, v.id),
              ),
          ],
        ),
      );
    }
    return out;
  }
}

class _PiperBadge extends StatelessWidget {
  final SherpaPiperInfo info;
  const _PiperBadge({required this.info});

  @override
  Widget build(BuildContext context) {
    final ready = info.isReady;
    final (label, color) = ready
        ? (context.uiText('${info.voices.length} giọng'), Colors.green)
        : ('Chưa cài', Colors.grey);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11)),
    );
  }
}

class _EspeakRow extends StatelessWidget {
  final bool installed;
  final VoidCallback? onDownload;
  const _EspeakRow({required this.installed, this.onDownload});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          installed ? Icons.check_circle : Icons.error_outline,
          size: 16,
          color: installed ? Colors.green : Colors.orange,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            installed
                ? 'espeak-ng-data (phonemizer) — đã có'
                : 'espeak-ng-data — CHƯA có (bắt buộc, đi kèm trong bundle tải về)',
            style: TextStyle(
              fontSize: 12,
              color: installed ? Colors.green : Colors.orange,
            ),
          ),
        ),
        if (!installed && onDownload != null)
          TextButton(
            onPressed: onDownload,
            child: const Text('Tải phonemizer'),
          ),
      ],
    );
  }
}

class _PiperVoiceRow extends StatelessWidget {
  final PiperTtsVoice voice;
  final VoidCallback onDelete;
  final VoidCallback onSelect;
  const _PiperVoiceRow({
    required this.voice,
    required this.onDelete,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final lang = SherpaPiperTtsCore.langFromVoiceName(voice.name);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.textMuted),
      ),
      child: Row(
        children: [
          const Icon(Icons.mic, size: 16, color: Colors.teal),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(voice.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  context.uiText('Ngôn ngữ: ${lang.isEmpty ? 'Tự do / Mặc định' : lang} · '
                  '${voice.sampleRate}Hz'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSelect,
            child: const Text('Dùng'),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

/// Model Gemma GGUF cho AI Chat (LLM offline).
/// Reuse AiServiceFacade + AiModelLoader (import .gguf / tải từ URL / xóa)
/// — cùng 1 nơi quản lý model với STT/VAD/TTS ở trên.
class _GemmaChatModelCard extends StatelessWidget {
  const _GemmaChatModelCard();

  @override
  Widget build(BuildContext context) {
    return Consumer<AiServiceFacade>(
      builder: (context, facade, _) {
        final hasModel = facade.hasModel;
        final name = facade.modelFileName ?? '';
        final sizeMb = facade.modelSizeBytes != null
            ? (facade.modelSizeBytes! / (1024 * 1024)).toStringAsFixed(0)
            : null;
        final busy = facade.isImportActive;
        // AI-CHAT-01 (audit B3): engine thật có thể chết vì OOM/thu hồi — hiện
        // lỗi engine (nếu có) thay vì nói "chưa có model" khi file vẫn còn.
        final engineError = facade.engineError;
        final errorText = engineError ??
            (facade.importStage == AiImportStage.failed
                ? facade.importError
                : null);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──────────────────────────────────────────
                Row(
                  children: [
                    Icon(
                      hasModel
                          ? Icons.check_circle
                          : engineError != null
                              ? Icons.error_outline
                              : busy
                                  ? Icons.sync
                                  : Icons.cloud_off,
                      color: hasModel
                          ? Colors.green
                          : engineError != null
                              ? Colors.red
                              : busy
                                  ? Colors.blue
                                  : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gemma — AI Chat (LLM offline)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            hasModel
                                ? context.uiText(
                                    'Model: $name${sizeMb != null ? ' · ${sizeMb}MB' : ''} · ${facade.modelSourceLabel}',
                                  )
                                : facade.hasModelFile
                                    // Có file model nhưng engine chưa sẵn sàng
                                    // (đang nạp / vừa hồi phục sau OOM).
                                    ? context.uiText(
                                        'Đang nạp model vào bộ nhớ — có thể mất 1–2 phút cho file lớn',
                                      )
                                    : context.uiText(
                                        'Chưa có model — import file .gguf hoặc tải về (~1.5GB, Gemma-2B Q4)',
                                      ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ── Progress (import/download) ──────────────────────
                if (busy) ...[
                  LinearProgressIndicator(
                    value: facade.importStage == AiImportStage.loading
                        ? null
                        : facade.importProgress,
                    backgroundColor: AppColors.textMuted,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.uiText(
                            facade.importStage == AiImportStage.copying
                                ? 'Đang copy model… '
                                    '${(facade.importProgress * 100).toStringAsFixed(0)}%'
                                : facade.importStage ==
                                        AiImportStage.downloading
                                    ? 'Đang tải model… '
                                        '${(facade.importProgress * 100).toStringAsFixed(0)}%'
                                    : 'Đang nạp model vào bộ nhớ — có thể mất 1–2 phút',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      // PSRC-23: nút Huỷ khi đang copy/tải (không huỷ khi
                      // loading/nạp vào RAM — giai đoạn đó không an toàn).
                      if (facade.canCancelImport)
                        TextButton.icon(
                          icon: const Icon(Icons.cancel, size: 16),
                          label: Text(context.uiText('Huỷ')),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                          onPressed: facade.cancelImport,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],

                // ── Error message ────────────────────────────────────
                if (errorText != null) ...[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      errorText,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // ── Action buttons ──────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.folder_open, size: 16),
                      label: const Text('Import'),
                      onPressed: busy
                          ? null
                          : () => _importModel(context, facade),
                    ),
                    const SizedBox(width: 4),
                    TextButton.icon(
                      icon: const Icon(Icons.cloud_download, size: 16),
                      label: const Text('Tải về'),
                      onPressed: busy
                          ? null
                          : () => _showDownloadUrlDialog(context, facade),
                    ),
                    if (hasModel)
                      TextButton.icon(
                        icon: const Icon(Icons.delete, size: 16),
                        label: const Text('Xóa'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        onPressed: busy
                            ? null
                            : () => _confirmRemove(context, facade),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _importModel(
      BuildContext context, AiServiceFacade facade) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await facade.importModelFromUser();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          context.uiText(
            ok
                ? 'AI local đã sẵn sàng'
                    '${facade.modelFileName != null ? " — ${facade.modelFileName}" : ''}'
                : (facade.importError ?? 'Chưa import được model .gguf.'),
          ),
        ),
      ),
    );
  }

  Future<void> _showDownloadUrlDialog(
      BuildContext context, AiServiceFacade facade) async {
    final controller =
        TextEditingController(text: AiModelConfig.defaultDownloadUrl);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tải model Gemma từ URL'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'https://.../*.gguf',
            helperText: context.uiText(
              'Mặc định: Gemma-2-2B-it Q4_K_M từ HuggingFace (~1.5GB). Chỉ tải trên WiFi.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tải về'),
          ),
        ],
      ),
    );
    // Lấy URL TRƯỚC khi dispose — controller đã dispose thì không đọc tiếp.
    final url = controller.text.trim();
    controller.dispose();
    if (confirmed != true || url.isEmpty || !context.mounted) return;

    // PSRC-253 bổ sung: hỏi máy chủ dung lượng FILE trước khi tải. Đây là số
    // do HEAD báo, không phải RAM cần để chạy; nếu máy chủ không trả thì vẫn
    // tải bình thường và để preflight sau tải kiểm tra file thật.
    final probe = await facade.probeModelDownloadFit(url);
    if (!context.mounted) return;
    var confirmedRisk = false;
    if (probe.hasSize) {
      final verdict = facade.lastModelFitVerdict;
      if (verdict?.isBlocked == true) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.uiText(
                'Dung lượng tải vượt ngưỡng RAM đo được — đã chặn trước khi tải.',
              ),
            ),
          ),
        );
        return;
      }
      if (verdict?.needsConfirmation == true) {
        final sizeLabel = formatAiDownloadSize(probe.contentLengthBytes!);
        final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(context.uiText('Model lớn hơn ngưỡng gợi ý')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.uiText('Máy chủ báo dung lượng tải: $sizeLabel'),
                ),
                const SizedBox(height: 8),
                Text(
                  context.uiText(
                    'Kích thước là số do máy chủ báo qua HEAD, chưa phải file '
                    'trên máy. RAM đỉnh khi chạy vẫn chỉ là ước tính. Tải file '
                    'lớn có thể tốn băng thông, pin và làm app chậm/nóng.',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.uiText('Không')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.uiText('Vẫn tải')),
              ),
            ],
          ),
        );
        if (ok != true || !context.mounted) return;
        confirmedRisk = true;
      }
    }

    final ok = await facade.downloadModel(
      url,
      userConfirmedRisk: confirmedRisk,
      skipSizeProbe: true, // đã dò ở trên, không gọi HEAD lần hai.
    );
    if (!context.mounted) return;
    final modelNote =
        facade.modelFileName != null ? ' — ${facade.modelFileName}' : '';
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? context.uiText('Model đã tải và nạp xong') + modelNote
              : (facade.importError ?? 'Download thất bại'),
        ),
      ),
    );
  }

  Future<void> _confirmRemove(
      BuildContext context, AiServiceFacade facade) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa model Gemma?'),
        content: const Text(
            'File .gguf sẽ bị xóa khỏi thiết bị. AI Chat quay về chế độ mock.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await facade.removeModel();
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// ZIPFORMER ASR CARD — nhận diện giọng nói trực tiếp offline (PLAN-023 / WP4)
// ═══════════════════════════════════════════════════════════════════════════

/// Allows widget tests to exercise the same download button and dialog.
@visibleForTesting
Widget sherpaAsrCardForTesting(List<String> profileIds) =>
    _SherpaAsrCard(profileIds: profileIds);

class _SherpaAsrCard extends StatefulWidget {
  /// Chỉ hiện các profile này (null = tất cả). Nhờ vậy 1 manager dùng chung
  /// vẫn tách được "Parakeet" và "Zipformer" thành 2 nhóm gập/mở riêng.
  final List<String>? profileIds;

  const _SherpaAsrCard({this.profileIds});

  @override
  State<_SherpaAsrCard> createState() => _SherpaAsrCardState();
}

class _SherpaAsrCardState extends State<_SherpaAsrCard> {
  final _manager = SherpaModelManager();
  bool _showAllLanguages = false;

  @override
  void initState() {
    super.initState();
    _manager.initialize();
  }

  @override
  Widget build(BuildContext context) {
    final profiles = SherpaModelManager.predefinedAsrProfiles
        .where((profile) =>
            widget.profileIds == null ||
            widget.profileIds!.contains(profile.id))
        .toList();

    return StreamBuilder<SherpaAsrInfo>(
      stream: _manager.watchAsr(),
      initialData: _manager.asrInfo,
      builder: (context, snapshot) {
        final asrInfo = snapshot.data!;

        return Column(
          children: profiles.map((profile) {
            final info = asrInfo.stateFor(profile.id);
            final isParakeet = profile.family == SherpaAsrFamily.parakeet;
            // The current scanner/recognizer only accepts transducer bundles;
            // the ZH archive is CTC and cannot be installed or used yet.
            final unsupportedCtc = profile.id == 'asr-zh-small-int8';

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Header ──────────────────────────────────────────
                    Row(
                      children: [
                        Icon(
                          info.isReady
                              ? Icons.check_circle
                              : info.isDownloading
                                  ? Icons.sync
                                  : isParakeet
                                      ? Icons.bolt_rounded
                                      : profile.isStreaming
                                          ? Icons.sensors_rounded
                                          : Icons.keyboard_voice_rounded,
                          color: info.isReady
                              ? Colors.green
                              : info.isDownloading
                                  ? Colors.blue
                                  : isParakeet
                                      ? Colors.amberAccent
                                      : Colors.teal,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.uiText('${profile.name}  ·  ${profile.languageLabel}'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                context.uiText(
                                  isParakeet
                                      ? 'Offline đa ngữ — Parakeet TDT 0.6B v3 int8 (NVIDIA)'
                                      : profile.isStreaming
                                          ? 'Nhận diện trực tiếp (streaming) — Zipformer 20M int8'
                                          : 'Nhận diện offline kèm VAD — Zipformer 30M int8',
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        _AsrBadge(info: info),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // ── Model này dùng ở đâu (mapping rõ cho Cabin) ─────
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isParakeet
                              ? Icons.public_rounded
                              : profile.isStreaming
                                  ? Icons.wifi_tethering_rounded
                                  : Icons.offline_bolt_outlined,
                          size: 14,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            context.uiText(
                              unsupportedCtc
                                  ? 'Định dạng này chưa được hỗ trợ'
                                  : isParakeet
                                  ? 'Cabin (offline + VAD) và bóc băng file/LRC. '
                                      'Bao 25 ngôn ngữ châu Âu (Anh, Pháp, Đức, Tây Ban Nha…), '
                                      'KHÔNG có tiếng Việt — tiếng Việt dùng Zipformer VI.'
                                  : profile.isStreaming
                                      ? 'Cabin (live, token-by-token). KHÔNG dùng cho file/LRC — model streaming chỉ chạy OnlineRecognizer.'
                                      : 'Cabin (offline + VAD) và bóc băng file/LRC.',
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontSize: 11),
                          ),
                        ),
                      ],
                    ),

                    // ── Cảnh báo model lớn (Parakeet ~670MB) ────────────
                    if (profile.isLargeDownload) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              size: 14, color: Colors.orangeAccent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '~${profile.approxSizeMB}MB · '
                              '${context.uiText('nên tải bằng Wi-Fi · cần ~1GB RAM trống khi nạp')}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.orangeAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    // ── Ngôn ngữ model hỗ trợ (sổ ra khi cần) ────────────
                    if (profile.isMultilingual) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final language in (_showAllLanguages
                              ? profile.languages
                              : profile.languages.take(5)))
                            Chip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              avatar: const Icon(Icons.language, size: 12),
                              label: Text(
                                language.toUpperCase(),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          if (profile.languages.length > 5)
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              avatar: Icon(
                                _showAllLanguages
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 14,
                              ),
                              label: Text(
                                _showAllLanguages
                                    ? context.uiText('Thu gọn')
                                    : '+${profile.languages.length - 5}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              onPressed: () => setState(
                                  () => _showAllLanguages = !_showAllLanguages),
                            ),
                        ],
                      ),
                    ],

                    if (!info.isReady) ...[
                      const SizedBox(height: 6),
                      Text(
                        context.uiText(
                          isParakeet
                              ? 'Chưa cài model — Cabin chọn ngôn ngữ Pháp/Đức/… sẽ báo thiếu model (không tự nhận bằng model khác).'
                              : 'Chưa cài model — Cabin chọn ngôn ngữ này sẽ báo thiếu model (không tự nhận bằng model ngôn ngữ khác).',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.orangeAccent.shade200,
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // ── Progress ────────────────────────────────────────
                    if (info.isDownloading) ...[
                      LinearProgressIndicator(
                        value: info.downloadProgress > 0
                            ? info.downloadProgress
                            : null,
                        backgroundColor: AppColors.textMuted,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.uiText('${(info.downloadProgress * 100).toStringAsFixed(1)}% · '
                        '${(info.downloadProgress * profile.approxSizeMB).toStringAsFixed(0)}/${profile.approxSizeMB}MB'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                    ],

                    // ── Error message ────────────────────────────────────
                    if (info.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade900.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          info.errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // ── Action buttons ───────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (info.isDownloading)
                          TextButton.icon(
                            icon: const Icon(Icons.cancel, size: 16),
                            label: const Text('Huỷ'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            onPressed: () =>
                                _manager.cancelAsrDownload(profile.id),
                          )
                        else if (info.isReady) ...[
                          TextButton.icon(
                            icon: const Icon(Icons.folder_open, size: 16),
                            label: const Text('Import thư mục'),
                            onPressed: unsupportedCtc
                                ? null
                                : () => _importFolder(context, profile),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.insert_drive_file, size: 16),
                            label: const Text('Import file'),
                            onPressed: unsupportedCtc
                                ? null
                                : () => _importFiles(context, profile),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.delete, size: 16),
                            label: Text(
                              context.uiText('Xoá (${profile.approxSizeMB}MB)'),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            onPressed: () =>
                                _confirmDelete(context, profile),
                          ),
                        ] else ...[
                          TextButton.icon(
                            icon: const Icon(Icons.folder_open, size: 16),
                            label: const Text('Import thư mục'),
                            onPressed: unsupportedCtc
                                ? null
                                : () => _importFolder(context, profile),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.insert_drive_file, size: 16),
                            label: const Text('Import file'),
                            onPressed: unsupportedCtc
                                ? null
                                : () => _importFiles(context, profile),
                          ),
                          Text(
                            context.uiText('${profile.approxSizeMB}MB'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.download, size: 16),
                            label: const Text('Tải về'),
                            onPressed: unsupportedCtc
                                ? null
                                : () => _handleDownload(context, profile),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _handleDownload(
    BuildContext context,
    SherpaAsrProfile profile,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          context.uiText('Tải model ${profile.name}?'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText(
                'Dung lượng khoảng ${profile.approxSizeMB}MB (archive tar.bz2).',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.uiText(
                'App tự động tải archive, giải nén và cấu hình model.',
              ),
            ),
            if (profile.isLargeDownload) ...[
              const SizedBox(height: 8),
              Text(
                context.uiText(
                  'Model lớn: nên dùng Wi-Fi, giữ app mở, và cần ~1GB RAM '
                  'trống khi nạp.',
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(context.uiText('Nên dùng Wi-Fi trong khi tải.')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tải về'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await _manager.downloadAsrModel(profile.id);
  }

  Future<void> _importFolder(
    BuildContext context,
    SherpaAsrProfile profile,
  ) async {
    // M4U-IMPORT-002 — Android: SAF tree URI (content://) KHÔNG đọc được bằng
    // dart:io ⇒ "Import thư mục" cũ báo "Thư mục rỗng" dù thư mục CÓ file.
    // Dùng native SAF (pickFolder + scanTree + copy) rồi import bằng path thật.
    final saf = await SafModelFolderService.pickAndStage(
      extensions: const ['onnx', 'txt', 'vocab', 'model', 'json', 'zip', 'bz2',
        'gz', 'tgz'],
    );
    if (saf.outcome == SafModelFolderOutcome.cancelled) return;

    if (saf.isStaged) {
      try {
        // Giữ lại TÊN thư mục gốc trong nhãn nguồn: tên đó là bằng chứng
        // nhận diện loại model (vd `…-nemo-parakeet-…`) mà đường stage về
        // cache đã làm mất.
        final label = saf.folderName != null
            ? '${saf.stagingDir!.path}/${saf.folderName}'
            : saf.stagingDir!.path;
        final result = await _manager.importAsrFolderListingResult(
          saf.paths,
          sourceLabel: label,
          targetProfileId: profile.id,
        );
        if (!mounted) return;
        _showAsrImportResult(context, profile, result);
      } finally {
        await SafModelFolderService.deleteStaging(saf.stagingDir);
      }
      return;
    }

    if (saf.outcome == SafModelFolderOutcome.failed) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
              'Không đọc được thư mục đã chọn. Hãy thử lại, hoặc chọn trực tiếp các file model trong thư mục.')),
        ),
      );
      return;
    }

    // Không có SAF native (iOS/Desktop) → picker thường (trả path thật).
    final path = await fp.FilePicker.getDirectoryPath();
    if (path == null || path.isEmpty) return;
    final result =
        await _manager.importAsrFolderResult(path, targetProfileId: profile.id);
    if (!mounted) return;
    // IN4-16 (MODELIMPORT-001) — 2 trường hợp app KHÔNG đọc được thư mục:
    // (a) SAF trả URI `content://`; (b) đường dẫn THẬT trên thẻ nhớ ngoài
    //     bị scoped storage chặn (log 18/10: /storage/3033-3963/…) →
    //     `sourceFileCount == 0` (không đọc được file nào). Cả hai đều dẫn
    //     user tới đường BYTES (chọn nhiều file) — đường duy nhất chắc chắn
    //     đọc được trên Android.
    final unreadableFolder =
        result.status == SherpaAsrImportStatus.sourceMissing ||
            result.status == SherpaAsrImportStatus.sourceUnreadable ||
            (result.sourceFileCount == 0 &&
                result.status != SherpaAsrImportStatus.sourceEmpty);
    if (unreadableFolder) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.uiText(
              'Không đọc trực tiếp thư mục trên thiết bị này (SAF/thẻ nhớ). Hãy chọn các file trong thư mục: encoder/decoder/joiner (.onnx) + tokens.txt.')),
        ),
      );
      await _importFiles(context, profile);
      return;
    }
    _showAsrImportResult(context, profile, result);
  }

  /// Hiện kết quả import bằng chuỗi đã bản địa hoá (không hiện chuỗi tiếng
  /// Việt thô từ package).
  void _showAsrImportResult(
    BuildContext context,
    SherpaAsrProfile profile,
    SherpaAsrImportResult result,
  ) {
    // PSRC-34: bộ export NVIDIA NeMo / onnx-asr bị từ chối vì DẠNG ĐÓNG GÓI
    // (không phải lỗi nhận diện, không phải thiếu file). Snackbar dài tự biến
    // mất sau vài giây là ngõ cụt ⇒ dùng hộp thoại: nói rõ đã nhận ra file
    // nào, vì sao không dùng được, và đưa luôn nút tải bộ app dùng được.
    if (result.status == SherpaAsrImportStatus.unsupportedLayout) {
      if (result.detail != null) {
        debugPrint('⚠️ ASR import detail: ${result.detail}');
      }
      _showUnsupportedLayoutDialog(context, result);
      return;
    }

    final message = switch (result.status) {
      SherpaAsrImportStatus.imported =>
        context.uiText('✅ Đã import model ASR: ${profile.name}'),
      SherpaAsrImportStatus.unknownProfile => context.uiText(
          'Không nhận diện được model này — hãy bấm Import ở đúng thẻ model '
          '(Parakeet, VI offline hoặc EN streaming).'),
      SherpaAsrImportStatus.profileMismatch => context.uiText(
          'Model không khớp profile đã chọn: Zipformer VI là offline, '
          'Zipformer EN là streaming, Parakeet là offline đa ngữ — '
          'không trộn được.'),
      SherpaAsrImportStatus.incompleteFiles => result.missingRoles.isNotEmpty
          // I4U18-MODEL-IMPORT-001 — nêu ĐÚNG file cần bổ sung.
          ? '${context.uiText('Thiếu file model:')} '
              '${result.missingRoles.join(', ')}. '
              '${context.uiText('Bổ sung file rồi bấm Import lại.')}'
          : context.uiText(
              'Thiếu file model: cần encoder, decoder, joiner (.onnx) và tokens.txt.'),
      // M4U-IMPORT-002 — bộ export NVIDIA NeMo (decoder GỘP joint) không nạp
      // được bằng sherpa-onnx: nói rõ cần bộ nào, KHÔNG báo "thiếu file" oan.
      SherpaAsrImportStatus.unsupportedLayout => context.uiText(
          'Bộ model này là bản export NVIDIA NeMo (decoder gộp joint) — app cần bộ sherpa-onnx gồm encoder*.onnx + decoder*.onnx + joiner*.onnx + tokens.txt. Bấm "Tải về" ở thẻ Parakeet để lấy đúng bộ.'),
      SherpaAsrImportStatus.sourceMissing =>
        context.uiText('Không đọc được thư mục đã chọn.'),
      SherpaAsrImportStatus.sourceUnreadable => context.uiText(
          'Không đọc được thư mục đã chọn (SAF/thẻ nhớ ngoài). Hãy chọn trực tiếp các file model trong thư mục.'),
      SherpaAsrImportStatus.sourceEmpty =>
        context.uiText('Chưa chọn file/thư mục nào.'),
      // PARAKEET-002: file model quá lớn cho đường đọc-bytes (encoder
      // Parakeet ~624MB) — nếu cố nạp thì Android kill app.
      SherpaAsrImportStatus.fileTooLarge => context.uiText(
          'File model quá lớn để đọc trực tiếp. Hãy dùng "Import thư mục" '
          'hoặc chọn file có đường dẫn thật (không qua SAF).'),
      SherpaAsrImportStatus.failed => context.uiText(
          'Import thất bại. Hãy kiểm tra file model rồi thử lại.'),
    };
    if (result.detail != null) {
      debugPrint('⚠️ ASR import detail: ${result.detail}');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// PSRC-34 — hộp thoại cho bộ export NVIDIA NeMo / onnx-asr.
  ///
  /// Chuỗi + quyết định nằm ở `asr_unsupported_layout_text.dart` (thuần, có
  /// test). Nút tải đi qua [_handleDownload] — vẫn có bước xác nhận dung
  /// lượng/Wi-Fi như khi bấm "Tải về" trên thẻ (chỉ tải khi người dùng bấm).
  Future<void> _showUnsupportedLayoutDialog(
    BuildContext context,
    SherpaAsrImportResult result,
  ) async {
    final parakeet = AsrModelRouter.parakeetProfile;
    final nextStep = asrLayoutNextStep(
      hasParakeetProfile: parakeet != null,
      installed:
          parakeet != null && _manager.isAsrProfileInstalled(parakeet.id),
      downloading:
          parakeet != null && _manager.asrInfo.stateFor(parakeet.id).isDownloading,
    );
    final small = Theme.of(context).textTheme.bodySmall;

    final wantsDownload = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.uiText(kAsrLayoutDialogTitle)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.uiText(kAsrLayoutWhatItIs)),
              const SizedBox(height: 8),
              Text(context.uiText(kAsrLayoutWhyNot)),
              if (result.layoutFiles.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(context.uiText(kAsrLayoutFilesHeader), style: small),
                // Tên file là dữ liệu của người dùng — hiện nguyên văn.
                for (final name in result.layoutFiles)
                  Text('• $name', style: small),
              ],
              if (nextStep != AsrLayoutNextStep.explainOnly) ...[
                const SizedBox(height: 12),
                Text(
                  context.uiText(
                    switch (nextStep) {
                      AsrLayoutNextStep.alreadyInstalled =>
                        kAsrLayoutAlreadyInstalled,
                      AsrLayoutNextStep.downloading => kAsrLayoutDownloading,
                      _ => asrLayoutDownloadOffer(parakeet?.approxSizeMB ?? 0),
                    },
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Đóng'),
          ),
          if (nextStep == AsrLayoutNextStep.offerDownload)
            ElevatedButton.icon(
              icon: const Icon(Icons.download, size: 16),
              label: Text(context.uiText(kAsrLayoutDownloadButton)),
              onPressed: () => Navigator.pop(dialogContext, true),
            ),
        ],
      ),
    );
    if (wantsDownload != true || parakeet == null || !mounted) return;
    await _handleDownload(context, parakeet);
  }

  /// Import nhiều FILE model — PARAKEET-002.
  ///
  /// Bản cũ dùng `withData: true` (IN4-16) vì trên Android SAF `f.path` có
  /// thể là URI `content://` mà `dart:io` không đọc được. Nhưng `withData`
  /// nạp bytes của TOÀN BỘ file đã chọn vào RAM trước khi trả về — với
  /// Parakeet (`encoder.int8.onnx` ~624MB) cộng thêm archive `.tar.bz2`
  /// 487MB đang được giải nén thì đỉnh bộ nhớ vượt 1GB ⇒ Android kill tiến
  /// trình: đúng hiện tượng "import Parakeet một chặng thì app văng".
  ///
  /// Nay dùng `withReadStream: true` (cùng cách từ điển MDX đã dùng):
  /// - có `path` thật → để manager copy theo luồng;
  /// - chỉ có stream → ghi từng khối ra file tạm rồi cũng đi đường path;
  /// - không có cả hai → báo lỗi, TUYỆT ĐỐI không nạp cả model vào RAM.
  Future<void> _importFiles(
    BuildContext context,
    SherpaAsrProfile profile,
  ) async {
    final picked = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: const ['onnx', 'txt', 'bz2', 'zip', 'vocab', 'json'],
      allowMultiple: true,
      withData: false,
      withReadStream: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final paths = <String>[];
    final skipped = <String>[];
    // File nào không có path thật (SAF content://) mới phải ghi tạm theo
    // stream — bản tạm bị xoá trong `finally`.
    final streamOnly = <fp.PlatformFile>[];
    for (final f in picked.files) {
      final path = f.path;
      if (path != null && path.isNotEmpty && !path.startsWith('content://')) {
        paths.add(path);
      } else if (f.readStream != null) {
        streamOnly.add(f);
      } else {
        skipped.add(f.name);
      }
    }
    Directory? staging;
    try {
      if (streamOnly.isNotEmpty) {
        final stagingDir = await Directory(
          '${(await getTemporaryDirectory()).path}/in4up_asr_import_'
          '${DateTime.now().microsecondsSinceEpoch}',
        ).create(recursive: true);
        staging = stagingDir;
        for (final f in streamOnly) {
          final target = File('${stagingDir.path}/${_pickedLeafName(f.name)}');
          final sink = target.openWrite();
          try {
            await for (final chunk in f.readStream!) {
              sink.add(chunk);
            }
            await sink.flush();
            await sink.close();
            paths.add(target.path);
          } catch (e) {
            await sink.close();
            skipped.add(f.name);
            debugPrint('⚠️ ASR stream stage ${f.name}: $e');
          }
        }
      }
      if (skipped.isNotEmpty) {
        debugPrint('⚠️ ASR import bỏ qua file không đọc được: ${skipped.join(', ')}');
      }

      if (!mounted) return;
      if (paths.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiText(
                'Không đọc được file (SAF). Vui lòng chọn lại các file model.')),
          ),
        );
        return;
      }
      final result = await _manager.importAsrFilesResult(
        paths,
        targetProfileId: profile.id,
      );
      if (!mounted) return;
      _showAsrImportResult(context, profile, result);
    } finally {
      // Giải phóng bản sao tạm (có thể là ~624MB encoder) ngay sau khi copy.
      if (staging != null) {
        try {
          if (await staging.exists()) await staging.delete(recursive: true);
        } catch (_) {
          // Dọn cache là best-effort.
        }
      }
    }
  }

  /// Tên file an toàn cho bản sao tạm (bỏ mọi thành phần đường dẫn).
  static String _pickedLeafName(String name) {
    final leaf = name.replaceAll('\\', '/').split('/').last.trim();
    if (leaf.isEmpty || leaf == '.' || leaf == '..') {
      return 'picked_${DateTime.now().microsecondsSinceEpoch}';
    }
    return leaf;
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SherpaAsrProfile profile,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.uiText('Xoá model ${profile.name}?')),
        content: Text(
          context.uiText(
            'Sẽ giải phóng ${profile.approxSizeMB}MB. Cần tải lại để dùng nhận diện offline.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (confirm == true) await _manager.deleteAsrModel(profile.id);
  }
}

class _AsrBadge extends StatelessWidget {
  final SherpaModelInfo info;
  const _AsrBadge({required this.info});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (info.status) {
      SherpaModelStatus.ready => ('Sẵn sàng', Colors.green),
      SherpaModelStatus.downloading => ('Đang tải', Colors.blue),
      SherpaModelStatus.error => ('Lỗi file', Colors.red),
      _ => ('Chưa tải', Colors.grey),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        context.uiText(label),
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }
}


class _TranslationModelSettingsCard extends StatelessWidget {
  const _TranslationModelSettingsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.translate_rounded, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.uiText('Model Dịch Thuật (Hy-MT & ML Kit)'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              context.uiText(
                'Quản lý gói dịch offline Google ML Kit và mô hình dịch câu Hy-MT (GGUF ~600MB). Cấu hình đồng bộ với tab Đọc sách và Dịch Cabin.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.settings_suggest_rounded),
                label: Text(context.uiText('Cấu hình Engine Dịch & Tải gói Offline')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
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
                        service: TranslationService(),
                        accentColor: Colors.teal,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// PERF-001 — Hiệu năng & bộ nhớ
//
// A) Công tắc "Nhả model khi rảnh" — **CHƯA NỐI trong bản này** (rà PR #422):
//    `ModelIdleWatchdog.engineWiringEnabled = false` ⇒ `register()` của 3
//    engine là no-op và `checkIdle()` không nhả gì. Vì vậy công tắc bị KHOÁ
//    (`onChanged: null`) để không hứa hẹn điều app chưa làm; chuỗi mô tả vẫn
//    giữ nguyên ngữ nghĩa cho lúc nối lại (xem điều kiện trong
//    `lib/services/model_idle_watchdog.dart`). Khoá lưu vẫn đọc/ghi để không
//    mất lựa chọn của người dùng khi bật lại.
// B) Chẩn đoán bộ nhớ — CHỈ build debug (`kReleaseMode` = false). Ở release
//    widget này không được TẠO (không phải chỉ ẩn) nên không lộ số liệu nội
//    bộ và không tốn code path trong bản phát hành.
// ══════════════════════════════════════════════════════════════════════════

class _PerformanceMemoryCard extends StatefulWidget {
  const _PerformanceMemoryCard();

  @override
  State<_PerformanceMemoryCard> createState() => _PerformanceMemoryCardState();
}

class _PerformanceMemoryCardState extends State<_PerformanceMemoryCard> {
  bool _enabled = ModelIdleWatchdog.defaultEnabled;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bool? stored;
    try {
      final prefs = await SharedPreferences.getInstance();
      stored = prefs.getBool(ModelIdleWatchdog.prefEnabledKey);
    } catch (e) {
      debugPrint('[in4up-perf] đọc công tắc nhả model lỗi: $e');
    }
    // Chưa nối engine ⇒ `effectiveEnabled` trả false kể cả prefs cũ lưu true
    // (HUB rà PR #422): không khởi động Timer, và công tắc hiển thị đúng giá
    // trị ĐANG áp dụng chứ không phải giá trị đã lưu.
    final apply = ModelIdleWatchdog.effectiveEnabled(stored);
    ModelIdleWatchdog.instance.setEnabled(apply);
    if (!mounted) return;
    setState(() {
      _enabled = apply;
      _loaded = true;
    });
  }

  Future<void> _toggle(bool value) async {
    final apply = ModelIdleWatchdog.effectiveEnabled(value);
    setState(() => _enabled = apply);
    ModelIdleWatchdog.instance.setEnabled(apply);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(ModelIdleWatchdog.prefEnabledKey, apply);
    } catch (e) {
      debugPrint('[in4up-perf] lưu công tắc nhả model lỗi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _enabled,
          // Chưa nối engine ⇒ khoá công tắc (đừng để người dùng tưởng có tác dụng).
          onChanged: (_loaded && ModelIdleWatchdog.engineWiringEnabled)
              ? _toggle
              : null,
          secondary: const Icon(Icons.eco_rounded, size: 20),
          title: Text(
            context.uiText('Nhả model khi rảnh (tiết kiệm RAM)'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            context.uiText(
              'Tự giải phóng model AI/dịch/TTS sau 5 phút không dùng. '
              'Lần dùng sau sẽ nạp lại (chậm hơn lần đầu).',
            ),
            style: const TextStyle(fontSize: 11),
          ),
        ),
        // ⚠ Chỉ build debug: `kReleaseMode` là hằng compile-time nên ở release
        // nhánh này bị tree-shake hoàn toàn.
        if (!kReleaseMode) ...[
          const Divider(height: 8),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.analytics_outlined, size: 20),
            title: Text(
              context.uiText('Chẩn đoán bộ nhớ'),
              style: const TextStyle(fontSize: 13),
            ),
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () {
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: const Color(0xFF1A1A2E),
                isScrollControlled: true,
                useSafeArea: true,
                shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (_) => const _MemoryDiagnosticsSheet(),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// PERF-001-C — màn chẩn đoán bộ nhớ (CHỈ debug).
///
/// Đọc số THẬT của tiến trình: `ImageCache` (ảnh) + `ProcessInfo.currentRss`
/// (RSS toàn tiến trình, gồm cả model native đang nạp). Dùng để quyết định
/// RAM đang nằm ở ảnh (A1) hay ở model (A2) thay vì đoán.
class _MemoryDiagnosticsSheet extends StatefulWidget {
  const _MemoryDiagnosticsSheet();

  @override
  State<_MemoryDiagnosticsSheet> createState() =>
      _MemoryDiagnosticsSheetState();
}

class _MemoryDiagnosticsSheetState extends State<_MemoryDiagnosticsSheet> {
  int? _imageBytes;
  int? _imageCount;
  int? _maxImageBytes;
  int? _rssBytes;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    // Cập nhật bộ đếm "cache bị trim" trước khi đọc số (ImageCache của Flutter
    // 3.44.1 không có listener evict — xem ImageCachePolicy.observe).
    ImageCachePolicy.observe();
    final cache = PaintingBinding.instance.imageCache;
    int? rss;
    try {
      rss = ProcessInfo.currentRss;
    } catch (_) {
      rss = null; // web/desktop hạn chế — hiện "—"
    }
    if (!mounted) return;
    setState(() {
      _imageBytes = cache.currentSizeBytes;
      _imageCount = cache.liveImageCount;
      _maxImageBytes = cache.maximumSizeBytes;
      _rssBytes = rss;
      _busy = false;
    });
  }

  String _mb(int? bytes) =>
      bytes == null ? '—' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final rows = <ListTile>[
      ListTile(
        dense: true,
        title: Text(context.uiText('Bộ nhớ ảnh (ImageCache)')),
        trailing: Text(
          '${_mb(_imageBytes)} / ${_mb(_maxImageBytes)}',
          style: const TextStyle(fontSize: 12),
        ),
      ),
      ListTile(
        dense: true,
        title: Text(context.uiText('Số ảnh đang giữ')),
        trailing: Text(
          '${_imageCount ?? 0}',
          style: const TextStyle(fontSize: 12),
        ),
      ),
      ListTile(
        dense: true,
        title: Text(context.uiText('RAM tiến trình')),
        trailing: Text(
          _mb(_rssBytes),
          style: const TextStyle(fontSize: 12),
        ),
      ),
      ListTile(
        dense: true,
        title: Text(context.uiText('Số lần cache bị trim')),
        trailing: Text(
          '${ImageCachePolicy.evictionCount}',
          style: const TextStyle(fontSize: 12),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.uiText('Chẩn đoán bộ nhớ'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.uiText('Làm mới'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _busy = true);
                        _refresh();
                      },
              ),
            ],
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(context.uiText('Đang tải...'))),
            )
          else
            ...rows,
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(context.uiText('Đóng')),
          ),
        ],
      ),
    );
  }
}
