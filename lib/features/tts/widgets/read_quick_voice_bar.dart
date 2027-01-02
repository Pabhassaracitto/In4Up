// lib/features/tts/widgets/read_quick_voice_bar.dart
//
// Chọn nhanh Giọng đọc & Thứ tự phương thức đọc ưu tiên ngay trong ngăn
// Âm thanh (`[▶ Đọc | ▴]`) của Tab Đọc — tương đương cơ chế
// `TranslationEnginePicker` + `TranslationEngineOrderList` của phần Dịch.
//
// Ràng buộc kiến trúc:
//   * 0 widget animation cấm trên dock (`AnimatedSize` / `AnimatedSlide` /
//     `AnimatedOpacity` / `ClipRect` / `BackdropFilter` — READ-TOOLBAR-001 v2).
//   * Mọi điểm chạm >= 44×44dp, cỡ chữ >= 11sp, phân biệt Online/Offline bằng
//     cả icon lẫn chữ (CI #3).
//   * Danh sách thứ tự ưu tiên tách biệt hoàn toàn tay nắm kéo `≡` bên trái
//     (`ReorderableDragStartListener`, `buildDefaultDragHandles: false`) và
//     công tắc Bật/Tắt bên phải (#31).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:in4up/l10n/app_localizations.dart';

import '../engines/tts_engine.dart';
import '../reader_voice_preference.dart';
import '../tts_service.dart';
import '../tts_settings.dart';
import '../voice_metadata_display.dart';
import 'voice_picker_sheet.dart';

const Set<String> _kVoiceSelectableEngines = <String>{
  'piper_tts',
  'vieneu_tts',
  'offline_tts',
  'edge_tts',
};

/// Cụm chọn nhanh nguồn đọc, giọng đọc & thứ tự ưu tiên engine cho Tab Đọc.
class ReadQuickVoiceBar extends StatefulWidget {
  const ReadQuickVoiceBar({
    super.key,
    this.reader = TtsReader.read,
    this.onOpenFullSettings,
  });

  final TtsReader reader;
  final VoidCallback? onOpenFullSettings;

  @override
  State<ReadQuickVoiceBar> createState() => _ReadQuickVoiceBarState();
}

class _ReadQuickVoiceBarState extends State<ReadQuickVoiceBar> {
  final TtsService _service = TtsService();
  bool _priorityOpen = false;

  bool _isHiddenLegacy(TtsEngineInfo engine) {
    if (engine.id == 'zalo_tts') {
      final k = _service.zaloApiKey;
      return k == null || k.trim().isEmpty;
    }
    if (engine.id == 'fpt_tts') {
      final k = _service.fptApiKey;
      return k == null || k.trim().isEmpty;
    }
    return false;
  }

  List<TtsEngineInfo> _visibleEngines() => _service.engineOrder
      .where((e) => !_isHiddenLegacy(e))
      .toList(growable: false);

  Future<void> _openEngineSheet(
    BuildContext context, {
    required List<TtsEngineInfo> engines,
    required String? currentOverrideId,
  }) async {
    final l = AppLocalizations.of(context);
    final selectedId = currentOverrideId ?? '';
    final chosen = await showAppGlassModalSheet<String>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.76,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Text(
                    sheetCtx.uiText('Phương thức đọc ưu tiên'),
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    sheetCtx.uiText(
                      'Chọn nguồn phát riêng cho bài đọc hoặc tự động đi theo thứ tự ưu tiên.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    children: [
                      _QuickEngineOptionTile(
                        icon: Icons.swap_vert_circle_outlined,
                        title: l.ttsInherit,
                        subtitle: sheetCtx.uiText(
                          'Tự động chọn nguồn bật đầu tiên, tự chuyển dự phòng khi mất mạng',
                        ),
                        selected: selectedId.isEmpty,
                        enabled: true,
                        onTap: () => Navigator.pop(sheetCtx, ''),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Divider(color: AppColors.borderSubtle, height: 1),
                      ),
                      for (final engine in engines)
                        _QuickEngineOptionTile(
                          icon: engine.isOnline
                              ? Icons.cloud_outlined
                              : Icons.offline_bolt_rounded,
                          title: sheetCtx.uiText(engine.name),
                          subtitle: sheetCtx.uiText(engine.description),
                          selected: selectedId == engine.id,
                          enabled: engine.isEnabled,
                          badge: engine.isEnabled
                              ? null
                              : sheetCtx.uiText('Đang tắt'),
                          onTap: engine.isEnabled
                              ? () => Navigator.pop(sheetCtx, engine.id)
                              : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen == null || chosen == selectedId) return;
    if (chosen.isEmpty) {
      await _service.setReaderPreference(widget.reader, null);
    } else {
      final prev = _service.preferenceFor(widget.reader);
      final keepVoice = prev?.engine == chosen ? prev?.voice : null;
      final keepLocale = prev?.engine == chosen ? prev?.locale : null;
      await _service.setReaderPreference(
        widget.reader,
        ReaderVoicePreference(chosen, voice: keepVoice, locale: keepLocale),
      );
    }
  }

  Future<void> _openVoiceSheet(
    BuildContext context, {
    required TtsEngineInfo effectiveEngine,
    required ReaderVoicePreference? currentPref,
  }) async {
    final l = AppLocalizations.of(context);
    final voices = await _service.readerVoiceCatalog(effectiveEngine.id);
    if (!context.mounted) return;
    final selectedVoiceId =
        currentPref?.engine == effectiveEngine.id ? currentPref?.voice : null;
    final choice = await showVoicePickerSheet(
      context,
      title: '${context.uiText(effectiveEngine.name)} · ${l.ttsVoice}',
      engineId: effectiveEngine.id,
      voices: voices,
      inheritLabel: l.ttsInherit,
      selectedVoiceId: selectedVoiceId,
    );
    if (choice == null) return;
    await _service.setReaderPreference(widget.reader, choice);
  }

  void _reorderVisible(
    List<TtsEngineInfo> visible,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex < 0 ||
        oldIndex >= visible.length ||
        newIndex < 0 ||
        newIndex >= visible.length ||
        oldIndex == newIndex) {
      return;
    }
    final reorderedVisible = List<TtsEngineInfo>.from(visible);
    final moved = reorderedVisible.removeAt(oldIndex);
    reorderedVisible.insert(newIndex, moved);

    final full = _service.engineOrder;
    final hidden = full.where(_isHiddenLegacy).toList(growable: false);
    _service.reorderEngines(<TtsEngineInfo>[...reorderedVisible, ...hidden]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final engines = _visibleEngines();
        if (engines.isEmpty) return const SizedBox.shrink();

        final pref = _service.preferenceFor(widget.reader);
        final overrideInfo =
            engines.where((e) => e.id == pref?.engine).firstOrNull;
        final firstEnabled =
            engines.where((e) => e.isEnabled).firstOrNull ?? engines.first;
        final effectiveEngine = overrideInfo ?? firstEnabled;
        final canPickVoice =
            _kVoiceSelectableEngines.contains(effectiveEngine.id);
        // THƯ-45: không hiện ID lưu trữ (`minh_quan_pro`) trên thanh chọn
        // nhanh — quy đổi về tên hiển thị bằng luật ID của engine.
        final storedVoice =
            storedVoiceDisplayName(effectiveEngine.id, pref?.voice);
        final activeVoiceLabel = (overrideInfo != null && storedVoice.isNotEmpty)
            ? storedVoice
            : context.uiText('Mặc định');

        return ReadQuickVoiceBarView(
          engines: engines,
          overrideEngine: overrideInfo,
          effectiveEngine: effectiveEngine,
          activeVoiceLabel: activeVoiceLabel,
          canPickVoice: canPickVoice,
          priorityExpanded: _priorityOpen,
          onTapEnginePicker: () => _openEngineSheet(
            context,
            engines: engines,
            currentOverrideId: overrideInfo?.id,
          ),
          onTapVoicePicker: canPickVoice
              ? () => _openVoiceSheet(
                    context,
                    effectiveEngine: effectiveEngine,
                    currentPref: pref,
                  )
              : null,
          onTogglePriorityExpanded: () =>
              setState(() => _priorityOpen = !_priorityOpen),
          onMoveEngine: (from, to) => _reorderVisible(engines, from, to),
          onToggleEngineEnabled: (engineId, enabled) {
            final enabledCount = engines.where((e) => e.isEnabled).length;
            if (!enabled && enabledCount <= 1) return;
            _service.toggleEngine(engineId, enabled);
          },
          onOpenFullSettings: widget.onOpenFullSettings,
        );
      },
    );
  }
}

/// Phần vẽ thuần (không phụ thuộc singleton `TtsService`), phục vụ cả
/// production lẫn widget test độc lập ở mọi kích thước màn hình / ngôn ngữ.
class ReadQuickVoiceBarView extends StatelessWidget {
  const ReadQuickVoiceBarView({
    super.key,
    required this.engines,
    required this.overrideEngine,
    required this.effectiveEngine,
    required this.activeVoiceLabel,
    required this.canPickVoice,
    required this.priorityExpanded,
    required this.onTapEnginePicker,
    required this.onTapVoicePicker,
    required this.onTogglePriorityExpanded,
    required this.onMoveEngine,
    required this.onToggleEngineEnabled,
    this.onOpenFullSettings,
  });

  final List<TtsEngineInfo> engines;
  final TtsEngineInfo? overrideEngine;
  final TtsEngineInfo effectiveEngine;
  final String activeVoiceLabel;
  final bool canPickVoice;
  final bool priorityExpanded;
  final VoidCallback onTapEnginePicker;
  final VoidCallback? onTapVoicePicker;
  final VoidCallback onTogglePriorityExpanded;
  final void Function(int oldIndex, int newIndex) onMoveEngine;
  final void Function(String engineId, bool enabled) onToggleEngineEnabled;
  final VoidCallback? onOpenFullSettings;

  @override
  Widget build(BuildContext context) {
    final hasOverride = overrideEngine != null;
    final engineBadgeText = hasOverride
        ? context.uiText(overrideEngine!.name)
        : '${context.uiText('Tự động')} · ${context.uiText(effectiveEngine.name)}';
    final trackActiveColor = Color.alphaBlend(
      TabPalette.read.color.withValues(alpha: 0.34),
      AppColors.surfaceElevated,
    );

    return Container(
      key: const Key('read-quick-voice-bar'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppSurfaceTone.base,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.uiText('Giọng đọc & phương thức ưu tiên'),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackVertically = constraints.maxWidth < 290;
              final engineButton = _QuickActionButton(
                buttonKey: const Key('read-quick-tts-engine-picker'),
                icon: effectiveEngine.isOnline
                    ? Icons.cloud_outlined
                    : Icons.offline_bolt_rounded,
                label: engineBadgeText,
                highlighted: hasOverride,
                onTap: onTapEnginePicker,
              );
              final voiceButton = canPickVoice && onTapVoicePicker != null
                  ? _QuickActionButton(
                      buttonKey: const Key('read-quick-tts-voice-picker'),
                      icon: Icons.record_voice_over_rounded,
                      label: activeVoiceLabel,
                      highlighted: false,
                      accentJade: true,
                      onTap: onTapVoicePicker!,
                    )
                  : null;

              if (voiceButton == null) return engineButton;
              if (stackVertically) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    engineButton,
                    const SizedBox(height: 6),
                    voiceButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 6, child: engineButton),
                  const SizedBox(width: 6),
                  Expanded(flex: 5, child: voiceButton),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('read-quick-tts-priority-toggle'),
              borderRadius: BorderRadius.circular(9),
              onTap: onTogglePriorityExpanded,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Icon(
                        Icons.format_list_numbered_rounded,
                        size: 16,
                        color: TabPalette.read.glow,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.uiText('Thứ tự phương thức đọc ưu tiên'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        priorityExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (priorityExpanded) ...[
            const SizedBox(height: 4),
            Text(
              context.uiText(
                'Kéo ≡ hoặc bấm ↑ ↓ để đổi thứ tự; tự chuyển sang nguồn kế tiếp khi mất mạng.',
              ),
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
            ReorderableListView.builder(
              key: const Key('read-quick-tts-priority-list'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: engines.length,
              onReorder: (oldIndex, newIndex) {
                final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
                onMoveEngine(oldIndex, target);
              },
              itemBuilder: (context, index) {
                final engine = engines[index];
                return Container(
                  key: ValueKey('read-quick-tts-row-${engine.id}'),
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: AppSurfaceTone.elevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        key: ValueKey('read-quick-tts-drag-${engine.id}'),
                        index: index,
                        child: const SizedBox(
                          width: 38,
                          height: 44,
                          child: Icon(
                            Icons.drag_handle_rounded,
                            size: 19,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: TabPalette.read.glow,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        engine.isOnline
                            ? Icons.cloud_outlined
                            : Icons.offline_bolt_rounded,
                        size: 15,
                        color: engine.isEnabled
                            ? AppColors.textSecondary
                            : AppColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.uiText(engine.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: engine.isEnabled
                                ? AppColors.ivory
                                : AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        key: ValueKey('read-quick-tts-up-${engine.id}'),
                        tooltip: context.uiText('Tăng ưu tiên'),
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 44,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                        color: AppColors.textSecondary,
                        onPressed: index == 0
                            ? null
                            : () => onMoveEngine(index, index - 1),
                      ),
                      IconButton(
                        key: ValueKey('read-quick-tts-down-${engine.id}'),
                        tooltip: context.uiText('Giảm ưu tiên'),
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 44,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon:
                            const Icon(Icons.arrow_downward_rounded, size: 16),
                        color: AppColors.textSecondary,
                        onPressed: index == engines.length - 1
                            ? null
                            : () => onMoveEngine(index, index + 1),
                      ),
                      SizedBox(
                        height: 44,
                        child: Switch(
                          key: ValueKey('read-quick-tts-switch-${engine.id}'),
                          value: engine.isEnabled,
                          activeTrackColor: trackActiveColor,
                          activeThumbColor: AppColors.ivory,
                          inactiveThumbColor:
                              AppColors.ivory.withValues(alpha: 0.85),
                          inactiveTrackColor: AppSurfaceTone.base,
                          onChanged: (v) =>
                              onToggleEngineEnabled(engine.id, v),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                );
              },
            ),
            if (onOpenFullSettings != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('read-quick-tts-open-full-settings'),
                  style: TextButton.styleFrom(
                    foregroundColor: TabPalette.read.glow,
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: onOpenFullSettings,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(
                    context.uiText('Quản lý gói giọng & nhân bản giọng'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.highlighted,
    required this.onTap,
    this.accentJade = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;
  final bool accentJade;

  @override
  Widget build(BuildContext context) {
    final accent = accentJade ? AppColors.jade : TabPalette.read.color;
    return Material(
      color: Color.alphaBlend(
        accent.withValues(alpha: (highlighted || accentJade) ? 0.16 : 0.08),
        AppSurfaceTone.elevated,
      ),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: (highlighted || accentJade)
                  ? accent.withValues(alpha: 0.5)
                  : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: accentJade ? AppColors.jade : TabPalette.read.glow,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.arrow_drop_down_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickEngineOptionTile extends StatelessWidget {
  const _QuickEngineOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? Color.alphaBlend(
                TabPalette.read.color.withValues(alpha: 0.16),
                AppSurfaceTone.elevated,
              )
            : AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: selected
                        ? TabPalette.read.glow
                        : (enabled
                            ? AppColors.textSecondary
                            : AppColors.textMuted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: enabled
                                      ? AppColors.ivory
                                      : AppColors.textMuted,
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (badge != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppSurfaceTone.base,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  badge!,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_circle_rounded,
                      size: 19,
                      color: TabPalette.read.glow,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
