// lib/screens/read_mode/widgets/read_bottom_dock.dart
//
// READ-UI-120 (audit v1.20.0) & PLAN-057 / ADR-0055 (Apple HIG 5-Slot Studio Dock):
//
//   * 1 hàng cố định ≥ 44pt LUÔN HIỆN (KHÔNG cuộn ngang, vừa khít mọi màn hình
//     từ 320pt trở lên) theo chuẩn Apple Books — đúng 5 cụm chức năng:
//       1) [ ▶ Đọc · Dòng/Bài ▾ ] (Play/Stop + bung ngăn Âm thanh & Giọng đọc)
//       2) [ Dịch ]               (3 trạng thái: dịch → hiện → ẩn; nhấn giữ làm mờ)
//       3) [ IPA ]                (Bật/xoay vòng phiên âm IPA 1 chạm)
//       4) [ Aa ]                 (Ngăn Tùy biến: cỡ chữ A−/A+, bố cục, màu, Focus)
//       5) [ ••• ]                (Ngăn Công cụ đọc: Đánh dấu, Từ đã lưu, Tách dòng…)
//   * 1 panel inline khi bung, cao có giới hạn, đúng 1 panel/lần:
//       Đọc | Công cụ đọc | Tùy biến
//
// Hợp đồng kỹ thuật:
//   * KHÔNG AnimatedSize / AnimatedSlide / AnimatedOpacity / ClipRect trên
//     cụm đáy (READ-TOOLBAR-001 v2: khối đen trên GPU Mali/Adreno).
//     Bung/gộp = build điều kiện, đổi cây widget tức thời.
//   * READ-TRANSLATE-003 (owner 2026-11-24): nút Dịch ĐƯỢC phép tự gọi
//     `translateAll()` khi chưa có bản dịch, vì `translateAll` không `await`
//     ở đây ⇒ P0 (Play không bị chặn bởi dịch) vẫn đúng. Phát sóng song ngữ
//     vẫn đi qua `startReadPlayback` như cũ.
//   * Mọi nhãn đi qua `context.uiText` (quy tắc vàng #5).

import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/platform/safe_haptics.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/features/tts/reader_voice_preference.dart';
import 'package:in4up/features/tts/vieneu_render/vieneu_render_screen.dart';
import 'package:in4up/features/tts/widgets/read_quick_voice_bar.dart';
import 'package:in4up/features/tts/widgets/reader_voice_tile.dart';
import 'package:provider/provider.dart';

import '../../../features/translation/translation_display_mode.dart';
import '../../../features/translation/translation_toolbar.dart';
import '../../../models/ipa_display_mode.dart';
import '../../../models/read_chrome_layout.dart';
import '../../../providers/text_provider.dart';
import '../controllers/read_mode_controller.dart';
import '../models/read_dock_doors.dart';
import '../models/read_dock_rail.dart';
import '../services/playback_controller.dart';
import '../services/read_text_action_runner.dart';
import '../sheets/auto_split_sheet.dart';
import '../sheets/read_voice_settings_page.dart';
import '../sheets/read_word_stats_sheet.dart';
import '../sheets/segments_list_sheet.dart';
import 'read_display_controls.dart';
import 'read_background_picker.dart';
import 'read_line_hint.dart';
import 'read_text_action_hooks.dart';
import 'read_top_bar.dart';
import 'smart_playback_bar.dart';
import '../../../core/theme/tab_palette.dart';
class ReadBottomDock extends StatelessWidget {
  const ReadBottomDock({
    super.key,
    required this.layout,
    required this.onLayoutChanged,
    required this.textActionCallbacks,
    required this.showWordlistPanel,
    required this.onToggleWordlist,
    required this.onOpenSource,
    this.onOpenReadLibrary,
  });

  final ReadChromeLayout layout;
  final ValueChanged<ReadChromeLayout> onLayoutChanged;
  final ReadTextActionCallbacks textActionCallbacks;
  final bool showWordlistPanel;
  final VoidCallback onToggleWordlist;
  final VoidCallback? onOpenSource;

  /// PSRC-246 — lối VỀ thư viện đọc thật (3 tab Gần đây/Cloud/Thiết bị).
  /// Có mặt ⇒ chip trong panel «Công cụ đọc» nói «Về thư viện đọc» thay cho
  /// «Mở nguồn» (hai lối mở cùng một drawer là trùng nhau).
  final VoidCallback? onOpenReadLibrary;

  void _togglePanelSlot(
    BuildContext context, {
    required ReadDockPanel targetPanel,
    required ReadModeController controller,
  }) {
    SafeHaptics.selectionClick();
    if (targetPanel == ReadDockPanel.display && layout.displayHidden) {
      if (layout.lastPanel == ReadDockPanel.display) {
        onLayoutChanged(layout.copyWith(lastPanel: ReadDockPanel.audio));
      }
      showReadDisplaySheet(context, controller: controller);
      return;
    }
    final isSameOpen =
        layout.toolsExpanded && layout.lastPanel == targetPanel;
    onLayoutChanged(layout.copyWith(
      toolsState: isSameOpen
          ? ReadChromeGroupState.collapsed
          : ReadChromeGroupState.expanded,
      lastPanel: targetPanel,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (layout.toolsHidden) return const SizedBox.shrink();

    final tp = context.watch<TextProvider>();
    final playback = context.watch<PlaybackController>();
    final controller = context.watch<ReadModeController>();
    final playing = playback.isRunning || tp.isTtsActive;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactWidth = screenWidth < 360;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    // Bậc 2 (320dp + phóng chữ hệ thống > 1.2×): dời nút «Từ vựng» vào đầu
    // ngăn ••• để chừa thêm bề ngang cho Split-Pill [▶ Đọc | ▴].
    final collapseVocabIntoTools = screenWidth < 340 && textScale > 1.2;
    final toolsActive = (layout.toolsExpanded &&
            layout.lastPanel == ReadDockPanel.tools) ||
        showWordlistPanel;

    return Container(
      key: const Key('read-bottom-dock'),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thanh tiến độ đọc mảnh tinh tế kiểu Apple Books.
            LinearProgressIndicator(
              value: controller.readingProgress,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              valueColor: AlwaysStoppedAnimation<Color>(
                Color.lerp(
                  TabPalette.read.color,
                  AppColors.success,
                  controller.readingProgress,
                )!,
              ),
              minHeight: 3,
            ),
            if (playing) const ReaderPlaybackLabel(TtsReader.read),

            // ── Hàng chính 5 cụm cố định chuẩn Apple HIG (KHÔNG cuộn ngang) ──
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compactWidth ? 6 : 10,
                vertical: 3,
              ),
              child: Row(
                children: [
                  // 1) Cụm Phát + Mở ngăn Âm thanh & Giọng đọc (Split Pill)
                  Expanded(
                    child: _PlaySplitPill(
                      playing: playing,
                      layout: layout,
                      compact: compactWidth,
                      audioPanelOpen: layout.toolsExpanded &&
                          layout.lastPanel == ReadDockPanel.audio,
                      onExpandTap: () {
                        SafeHaptics.selectionClick();
                        if (layout.toolsExpanded &&
                            layout.lastPanel == ReadDockPanel.audio) {
                          onLayoutChanged(layout.collapsedTools(
                            panel: ReadDockPanel.audio,
                            open: false,
                          ));
                        } else {
                          onLayoutChanged(layout.copyWith(
                            toolsState: ReadChromeGroupState.expanded,
                            lastPanel: ReadDockPanel.audio,
                          ));
                        }
                      },
                    ),
                  ),
                  SizedBox(width: compactWidth ? 2 : 6),

                  // 2) Bản dịch song ngữ — MỘT nút, BA trạng thái (READ-TRANSLATE-003):
                  //    • chưa có bản dịch  → bấm: dịch ngay + hiện (1 chạm = 2 việc)
                  //    • đã dịch, đang ẩn  → bấm: hiện tức thì, KHÔNG gọi engine lại
                  //    • đang hiện         → bấm: ẩn, giữ bản dịch trong bộ nhớ
                  //    Nhấn giữ ở mọi trạng thái = bật/tắt «luyện nghe» (làm mờ).
                  // Trạng thái phải đọc được bằng MẮT không cần màu: huy hiệu chấm
                  // jade = đã có bản dịch; gạch chân đậm = đang hiện.
                  _DockIcon(
                    widgetKey: const Key('read-bottom-dock-translate'),
                    icon: Icons.translate_rounded,
                    tooltip: context.uiText(tp.showTranslation
                        ? 'Ẩn bản dịch'
                        : tp.translatedLineCount > 0
                            ? 'Hiện bản dịch'
                            : 'Dịch'),
                    active: tp.showTranslation,
                    // Huy hiệu chấm: có bản dịch trong bộ nhớ nhưng đang ẩn.
                    badge: (!tp.showTranslation && tp.translatedLineCount > 0)
                        ? '•'
                        : null,
                    badgeColor: AppColors.jade,
                    underline: tp.showTranslation,
                    onTap: () {
                      if (tp.showTranslation) {
                        tp.setTranslationDisplayMode(
                          TranslationDisplayMode.hidden,
                        );
                        return;
                      }
                      // Còn ẩn: nếu đã có bản dịch thì chỉ cần HIỆN — không
                      // đụng engine. Chưa có thì dịch (không await: P0 vẫn
                      // đúng, Play không bị chặn bởi bản dịch).
                      if (tp.translatedLineCount == 0) {
                        unawaited(tp.translateAll());
                      }
                      tp.setTranslationDisplayMode(
                        TranslationDisplayMode.stackedBelow,
                      );
                    },
                    onLongPress: () {
                      if (!tp.showTranslation) {
                        tp.setTranslationDisplayMode(
                          TranslationDisplayMode.stackedBelow,
                        );
                        tp.setBlurTranslations(true);
                      } else {
                        tp.setBlurTranslations(!tp.blurTranslations);
                      }
                    },
                  ),
                  SizedBox(width: compactWidth ? 2 : 6),

                  // 3) Ô nút nhanh thứ 3 (Hướng C): mặc định «Từ vựng» (Phương án 2),
                  //    hoặc «IPA» (Phương án 3), hoặc «Ẩn» (Phương án 1 — 4 ô gọn).
                  //    Ở Bậc 2 (< 340dp & chữ hệ thống > 1.2×), tự động thu gọn vào
                  //    ngăn [•••] / [Aa] để nhường bề ngang cho Split-Pill [▶ Đọc | ▴].
                  if (!collapseVocabIntoTools &&
                      layout.quickSlot == ReadQuickSlot.vocabulary) ...[
                    _DockIcon(
                      widgetKey: const Key('read-bottom-dock-vocab'),
                      icon: Icons.insights_rounded,
                      tooltip: context.uiText('Từ vựng'),
                      onTap: () => showReadWordStatsSheet(context),
                    ),
                    SizedBox(width: compactWidth ? 2 : 6),
                  ] else if (!collapseVocabIntoTools &&
                      layout.quickSlot == ReadQuickSlot.ipa) ...[
                    _DockIcon(
                      widgetKey: const Key('read-bottom-dock-quick-ipa'),
                      icon: Icons.abc,
                      textIcon: 'IPA',
                      tooltip: context.uiText('Phiên âm / IPA'),
                      active: tp.ipaDisplayMode != IpaDisplayMode.hidden,
                      underline: tp.ipaDisplayMode != IpaDisplayMode.hidden,
                      onTap: () => tp.cycleIpaDisplayMode(),
                    ),
                    SizedBox(width: compactWidth ? 2 : 6),
                  ],

                  // 4) Aa — Tùy biến chữ, Chế độ màu, IPA & Bố cục
                  _DockIcon(
                    widgetKey: const Key('read-bottom-dock-display'),
                    icon: Icons.text_fields_rounded,
                    textIcon: 'Aa',
                    tooltip: context.uiText('Tùy biến'),
                    active: layout.toolsExpanded &&
                        layout.lastPanel == ReadDockPanel.display,
                    onTap: () => _togglePanelSlot(
                      context,
                      targetPanel: ReadDockPanel.display,
                      controller: controller,
                    ),
                  ),
                  SizedBox(width: compactWidth ? 2 : 6),

                  // 5) ••• — Công cụ học sâu, Đánh dấu & Từ đã lưu
                  _DockIcon(
                    widgetKey: const Key('read-bottom-dock-tools'),
                    icon: Icons.more_horiz_rounded,
                    tooltip: context.uiText('Công cụ đọc'),
                    active: toolsActive,
                    badge: tp.segments.isEmpty ? null : '${tp.segments.length}',
                    onTap: () => _togglePanelSlot(
                      context,
                      targetPanel: ReadDockPanel.tools,
                      controller: controller,
                    ),
                  ),
                ],
              ),
            ),

            // ── Panel inline: build ĐIỀU KIỆN, không animation ──
            if (layout.toolsExpanded)
              _DockPanel(
                layout: layout,
                onLayoutChanged: onLayoutChanged,
                textActionCallbacks: textActionCallbacks,
                showWordlistPanel: showWordlistPanel,
                onToggleWordlist: onToggleWordlist,
                onOpenSource: onOpenSource,
                onOpenReadLibrary: onOpenReadLibrary,
              ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// PLAY SPLIT PILL — Phát/Dừng + chỉ báo phạm vi + mở ngăn Đọc
// ══════════════════════════════════════════════════════════════

class _PlaySplitPill extends StatelessWidget {
  const _PlaySplitPill({
    required this.playing,
    required this.layout,
    required this.compact,
    required this.audioPanelOpen,
    required this.onExpandTap,
  });

  final bool playing;
  final ReadChromeLayout layout;
  final bool compact;
  final bool audioPanelOpen;
  final VoidCallback onExpandTap;

  @override
  Widget build(BuildContext context) {
    final tp = context.read<TextProvider>();
    final scopeTag = context.uiText(
      layout.readsWholeDocument ? 'Cả bài' : '1 dòng',
    );
    final playLabel = context.uiText(playing ? 'Dừng' : 'Đọc');

    return Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      decoration: BoxDecoration(
        color: playing
            ? TabPalette.read.color.withValues(alpha: 0.24)
            : TabPalette.read.color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: (playing || audioPanelOpen)
              ? TabPalette.read.color.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Tooltip(
              message: context.uiText(
                playing
                    ? 'Đang đọc — chạm để dừng'
                    : (layout.readsWholeDocument
                        ? 'Cả bài'
                        : 'Đọc dòng hiện tại'),
              ),
              child: InkWell(
                key: const Key('read-bottom-dock-play'),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(22),
                ),
                onTap: () async {
                  SafeHaptics.mediumImpact();
                  if (playing) {
                    await toggleReadPlayback(context, layout: layout);
                    return;
                  }
                  if (layout.readsWholeDocument) {
                    await startReadPlayback(context, layout: layout);
                  } else {
                    await tp.speakCurrentLine();
                  }
                },
                onLongPress: () => showPlaybackPresetSheet(context),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 10 : 12,
                    8,
                    compact ? 6 : 8,
                    8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        playing
                            ? Icons.stop_circle_outlined
                            : Icons.play_arrow_rounded,
                        size: 18,
                        color: const Color(0xFFB8B5FF),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          playLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: 5),
                        Flexible(child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            scopeTag,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFB8B5FF),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ))),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 20,
            color: Colors.white.withValues(alpha: 0.12),
          ),
          Tooltip(
            message: context.uiText(
              layout.toolsExpanded ? 'Thu gọn' : 'Mở rộng',
            ),
            child: InkWell(
              key: const Key('read-bottom-dock-expand'),
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(22),
              ),
              onTap: onExpandTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 7 : 9,
                  vertical: 8,
                ),
                child: Icon(
                  audioPanelOpen
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  size: 18,
                  color: audioPanelOpen
                      ? const Color(0xFFB8B5FF)
                      : Colors.white70,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// PANEL — 1 panel/lần, cao có trần, cuộn dọc được
// ══════════════════════════════════════════════════════════════

class _DockPanel extends StatelessWidget {
  const _DockPanel({
    required this.layout,
    required this.onLayoutChanged,
    required this.textActionCallbacks,
    required this.showWordlistPanel,
    required this.onToggleWordlist,
    required this.onOpenSource,
    this.onOpenReadLibrary,
  });

  final ReadChromeLayout layout;
  final ValueChanged<ReadChromeLayout> onLayoutChanged;
  final ReadTextActionCallbacks textActionCallbacks;
  final bool showWordlistPanel;
  final VoidCallback onToggleWordlist;
  final VoidCallback? onOpenSource;
  final VoidCallback? onOpenReadLibrary;

  @override
  Widget build(BuildContext context) {
    final maxHeight =
        (MediaQuery.sizeOf(context).height * 0.44).clamp(168.0, 340.0);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight.toDouble()),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Color(0xFF121827),
          border: Border(top: BorderSide(color: Color(0x14FFFFFF))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PanelTabs(
              layout: layout,
              onLayoutChanged: onLayoutChanged,
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: _panelContent(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panelContent(BuildContext context) {
    switch (layout.lastPanel) {
      case ReadDockPanel.audio:
        return _AudioPanel(
          layout: layout,
          onLayoutChanged: onLayoutChanged,
        );
      case ReadDockPanel.tools:
        return _ToolsPanel(
          textActionCallbacks: textActionCallbacks,
          showWordlistPanel: showWordlistPanel,
          onToggleWordlist: onToggleWordlist,
          onOpenSource: onOpenSource,
          onOpenReadLibrary: onOpenReadLibrary,
        );
      case ReadDockPanel.display:
        if (layout.displayHidden) return const SizedBox.shrink();
        return _DisplayPanel(
          layout: layout,
          onLayoutChanged: onLayoutChanged,
        );
    }
    return const SizedBox.shrink();
  }
}

class _PanelTabs extends StatelessWidget {
  const _PanelTabs({required this.layout, required this.onLayoutChanged});

  final ReadChromeLayout layout;
  final ValueChanged<ReadChromeLayout> onLayoutChanged;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ReadDockRail.instance,
        builder: (context, _) => _buildTabs(context),
      );

  Widget _buildTabs(BuildContext context) {
    // Cửa là DỮ LIỆU (`read_dock_doors.dart`): nhãn, luật ẩn nằm ở một chỗ;
    // THỨ TỰ thì do rail của tab Đọc nhớ (`read_dock_rail.dart`). Ở đây chỉ vẽ.
    final doors = ReadDockRail.instance.orderedDoors(layout);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: Row(
        children: [
          for (var i = 0; i < doors.length; i++) ...[
            // Khe cách tính theo VỊ TRÍ, không theo tên cửa: thứ tự nay đổi
            // được nên cửa đầu hàng có thể không còn là «Đọc».
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: _PanelTab(
                label: context.uiText(doors[i].label),
                selected: layout.lastPanel == doors[i].panel,
                onTap: () => onLayoutChanged(
                  layout.copyWith(lastPanel: doors[i].panel),
                ),
              ),
            ),
          ],
          const SizedBox(width: 4),
          // «Sửa thanh đọc»: dời thứ tự 3 cửa + về mặc định.
          //
          // KHÔNG có cây bút riêng, KHÔNG cho ẩn cửa: mỗi cửa ở đây là một
          // panel nội dung, ẩn là mất nội dung (xem `read_dock_rail.dart`).
          PopupMenuButton<String>(
            tooltip: context.uiText('Sửa thanh đọc'),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.more_vert_rounded,
              size: 16,
              color: Colors.white54,
            ),
            onSelected: (value) {
              if (value == 'reset') {
                SafeHaptics.selectionClick();
                onLayoutChanged(resetReadDockLayout(layout));
                return;
              }
              final parts = value.split(':');
              if (parts.length == 3 && parts.first == 'move') {
                SafeHaptics.selectionClick();
                ReadDockRail.instance
                    .moveDoor(parts[1], int.tryParse(parts[2]) ?? 0);
              }
            },
            itemBuilder: (context) {
              final items = <PopupMenuEntry<String>>[];
              for (var i = 0; i < doors.length; i++) {
                final door = doors[i];
                if (i > 0) {
                  items.add(PopupMenuItem<String>(
                    value: 'move:${door.id}:-1',
                    child: Text(
                      context.uiText('Dời «${door.label}» sang trái'),
                    ),
                  ));
                }
                if (i < doors.length - 1) {
                  items.add(PopupMenuItem<String>(
                    value: 'move:${door.id}:1',
                    child: Text(
                      context.uiText('Dời «${door.label}» sang phải'),
                    ),
                  ));
                }
              }
              items.add(const PopupMenuDivider());
              items.add(PopupMenuItem<String>(
                value: 'reset',
                enabled: !isReadDockAtDefaults(layout),
                child: Text(context.uiText('Về mặc định thanh đọc')),
              ));
              return items;
            },
          ),
          Tooltip(
            message: context.uiText('Thu gọn'),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onLayoutChanged(
                layout.collapsedTools(panel: layout.lastPanel, open: false),
              ),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Colors.white54,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelTab extends StatelessWidget {
  const _PanelTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? TabPalette.read.color.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? TabPalette.read.color
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white54,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

// ── Panel Đọc: phạm vi + một bộ thông số TTS ────────────────────

class _AudioPanel extends StatelessWidget {
  const _AudioPanel({required this.layout, required this.onLayoutChanged});

  final ReadChromeLayout layout;
  final ValueChanged<ReadChromeLayout> onLayoutChanged;

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackController>();
    final controller = context.watch<ReadModeController>();
    final tp = context.watch<TextProvider>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReadQuickVoiceBar(
          onOpenFullSettings: () => ReadVoiceSettingsPage.open(context),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              label: Text(context.uiText('Đọc dòng hiện tại')),
              selected: !layout.readsWholeDocument,
              onSelected: (_) => onLayoutChanged(
                layout.copyWith(
                  playbackScope: ReadPlaybackScope.currentLine,
                ),
              ),
            ),
            ChoiceChip(
              label: Text(context.uiText('Cả bài')),
              selected: layout.readsWholeDocument,
              onSelected: (_) => onLayoutChanged(
                layout.copyWith(
                  playbackScope: ReadPlaybackScope.wholeDocument,
                ),
              ),
            ),
          ],
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            context.uiText('Tự động dịch khi phát song ngữ'),
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          value: layout.autoTranslateOnBilingual,
          onChanged: (v) => onLayoutChanged(
            layout.copyWith(autoTranslateOnBilingual: v),
          ),
        ),
        if (playback.isRunning || tp.lines.isNotEmpty)
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              context.uiText('Đồng bộ tự động'),
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
            subtitle: Text(
              context.uiText('Tự cuộn theo dòng đang đọc; tắt để cuộn tay.'),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            value: controller.autoSyncEnabled,
            onChanged: (_) => controller.toggleAutoSync(),
          ),
        // READ-RESUME-002 — mặc định TẮT: bấm phát là phát tiếp ngay (kèm
        // SnackBar «Từ đầu»). Bật ⇒ quay lại hộp thoại hỏi như bản cũ.
        SwitchListTile(
          key: const Key('read-resume-ask-toggle'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            context.uiText('Hỏi lại khi phát tiếp'),
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          subtitle: Text(
            context.uiText(
              'Tắt: bấm phát là phát tiếp ngay, có nút «Từ đầu» để quay lại.',
            ),
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          value: controller.resumeAskEnabled,
          onChanged: controller.setResumeAskEnabled,
        ),
        SmartPlaybackBar(
          showMainRow: false,
          forceExpanded: true,
          layout: layout,
        ),
        // PSRC-RENDER-ANY · ADR-0091: «Tạo bản đọc» là việc của «Đọc» (cả
        // bài → file nghe + phụ đề), không phải một mục Cài đặt. Bố cục dock
        // ẩn thanh trên ⇒ trước đây lối vào duy nhất là Cài đặt › VieNeu.
        const ReadRenderEntryTile(),
      ],
    );
  }
}

/// Lối vào «Tạo bản đọc» cho văn bản đang mở (dock ngăn «Đọc» & «Công cụ đọc»).
/// Quyết định D3: luôn hiển thị rõ lý do và nút dẫn sang «Tách dòng tự động»
/// khi chưa có dòng văn bản, thay vì ẩn mất hoặc khóa câm.
class ReadRenderEntryTile extends StatelessWidget {
  const ReadRenderEntryTile({super.key});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    final hasText = tp.lines.isNotEmpty;
    return ListTile(
      key: const Key('read-dock-create-rendering'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      minTileHeight: 44,
      leading: Icon(
        Icons.library_music_outlined,
        color: hasText ? TabPalette.read.color : AppColors.textMuted,
        size: 22,
      ),
      title: Text(
        context.uiText('Tạo bản đọc'),
        style: const TextStyle(
          color: AppColors.ivory,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        hasText
            ? context.uiText(
                'Cả bài thành file nghe + phụ đề (VieNeu hoặc Piper), tự thêm vào tab Nghe',
              )
            : context.uiText('Cần tách dòng văn bản trước khi tạo bản đọc.'),
        style: TextStyle(
          color: hasText ? AppColors.textMuted : AppColors.warning,
          fontSize: 11,
        ),
      ),
      trailing: hasText
          ? const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted)
          : TextButton(
              key: const Key('read-dock-render-split-cta'),
              style: TextButton.styleFrom(
                foregroundColor: TabPalette.read.glow,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => showAutoSplitSheet(context),
              child: Text(
                context.uiText('Tách dòng tự động'),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      onTap: hasText
          ? () => openVieneuRenderScreen(
                context,
                text: tp.lines.map((line) => line.content).join('\n'),
                title: tp.currentDocument?.title,
              )
          : () => showAutoSplitSheet(context),
    );
  }
}

// ── Panel Công cụ: Đánh dấu + Từ đã lưu + Nguồn + Tách dòng + Thao tác câu ──

class _ToolsPanel extends StatelessWidget {
  const _ToolsPanel({
    required this.textActionCallbacks,
    required this.showWordlistPanel,
    required this.onToggleWordlist,
    required this.onOpenSource,
    this.onOpenReadLibrary,
  });

  final ReadTextActionCallbacks textActionCallbacks;
  final bool showWordlistPanel;
  final VoidCallback onToggleWordlist;
  final VoidCallback? onOpenSource;
  final VoidCallback? onOpenReadLibrary;

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    final target = ReadTextActionRunner.targetFor(tp);
    final scope = target == null
        ? ''
        : context.uiText(
            target.fromSelection ? 'đoạn đang chọn' : 'dòng đang đọc',
          );
    final preview = target == null
        ? ''
        : (target.text.length > 42
            ? '${target.text.substring(0, 42)}…'
            : target.text);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (target != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  target.fromSelection
                      ? Icons.select_all_rounded
                      : Icons.short_text_rounded,
                  size: 14,
                  color: const Color(0xFF80DEEA),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${context.uiText('Áp dụng cho')} $scope: $preview',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ActionChip(
              key: const Key('read-dock-word-stats'),
              avatar: Icon(
                Icons.insights_rounded,
                size: 14,
                color: TabPalette.read.glow,
              ),
              label: Text(context.uiText('Từ vựng')),
              onPressed: () => showReadWordStatsSheet(context),
            ),
            ActionChip(
              key: const Key('read-dock-bookmarks'),
              avatar: Icon(
                tp.segments.isEmpty
                    ? Icons.bookmark_border_rounded
                    : Icons.bookmark_rounded,
                size: 14,
                color: tp.segments.isEmpty ? Colors.white70 : Colors.amber,
              ),
              label: Text(
                tp.segments.isEmpty
                    ? context.uiText('Đánh dấu')
                    : '${context.uiText('Đánh dấu')} (${tp.segments.length})',
              ),
              onPressed: () => SegmentsListSheet.show(context),
            ),
            ChoiceChip(
              key: const Key('read-dock-wordlist'),
              avatar: Icon(
                showWordlistPanel
                    ? Icons.view_sidebar_rounded
                    : Icons.view_sidebar_outlined,
                size: 14,
                color: showWordlistPanel
                    ? const Color(0xFFB8B5FF)
                    : Colors.white70,
              ),
              label: Text(context.uiText('Từ đã lưu')),
              selected: showWordlistPanel,
              onSelected: (_) => onToggleWordlist(),
            ),
            if (onOpenReadLibrary != null)
              ActionChip(
                key: const Key('read-dock-open-library'),
                avatar: const Icon(Icons.library_books_outlined,
                    size: 13, color: Colors.white70),
                label: Text(context.uiText('Về thư viện đọc')),
                onPressed: onOpenReadLibrary,
              )
            else if (onOpenSource != null)
              ActionChip(
                avatar: const Icon(Icons.open_in_new_rounded,
                    size: 13, color: Colors.white70),
                label: Text(context.uiText('Mở nguồn')),
                onPressed: onOpenSource,
              ),
            ActionChip(
              key: const Key('read-dock-auto-split'),
              avatar: const Icon(Icons.auto_fix_high,
                  size: 13, color: Colors.white70),
              label: Text(context.uiText('Tách dòng tự động')),
              onPressed: () => showAutoSplitSheet(context),
            ),
            ActionChip(
              key: const Key('read-dock-line-hint'),
              avatar: const Icon(Icons.help_outline_rounded,
                  size: 13, color: Colors.white70),
              label: Text(context.uiText('Hướng dẫn đọc theo dòng')),
              onPressed: () => ReadLineHint.showSheet(context),
            ),
          ],
        ),
        if (target != null)
          ReadTextActionBar(
            selectedText: target.text,
            callbacks: textActionCallbacks,
          ),
        const SizedBox(height: 6),
        const ReadRenderEntryTile(),
        const SizedBox(height: 6),
        const TranslationToolbar(),
      ],
    );
  }
}

// ── Thanh Cỡ chữ chuẩn Apple Books (A− [ 18pt ] A+) ──

class _AppleBooksFontStepper extends StatelessWidget {
  const _AppleBooksFontStepper({required this.tp});

  final TextProvider tp;

  @override
  Widget build(BuildContext context) {
    final size = tp.fontSize.round();
    return Container(
      key: const Key('read-dock-font-stepper'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.format_size_rounded,
            size: 15,
            color: Colors.white.withValues(alpha: 0.6),
          ),
          const SizedBox(width: 6),
          Text(
            context.uiText('Cỡ chữ'),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          _FontStepButton(
            widgetKey: const Key('read-dock-font-decrease'),
            label: 'A−',
            fontSize: 12,
            tooltip: context.uiText('Giảm cỡ chữ'),
            onTap: () => tp.setFontSize(tp.fontSize - 2),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '${size}pt',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _FontStepButton(
            widgetKey: const Key('read-dock-font-increase'),
            label: 'A+',
            fontSize: 15,
            tooltip: context.uiText('Tăng cỡ chữ'),
            onTap: () => tp.setFontSize(tp.fontSize + 2),
          ),
        ],
      ),
    );
  }
}

class _FontStepButton extends StatelessWidget {
  const _FontStepButton({
    required this.label,
    required this.fontSize,
    required this.tooltip,
    required this.onTap,
    this.widgetKey,
  });

  final String label;
  final double fontSize;
  final String tooltip;
  final VoidCallback onTap;
  final Key? widgetKey;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: widgetKey,
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          SafeHaptics.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Chip «Bố cục đọc» thường trực (AUDIT v1.30.1 mục 6) ──

/// READ-FONT-001 — hai kiểu chữ đã đóng gói sẵn, chọn được ngay trong lúc đọc.
///
/// Vì sao nằm ở panel «Tùy biến» chứ không phải Cài đặt: đổi font là quyết
/// định *thị giác*, phải thấy chữ đổi ngay bên trên. Vào Cài đặt rồi quay ra
/// là mất ngữ cảnh đọc.
class _ReadFontFamilyPicker extends StatelessWidget {
  const _ReadFontFamilyPicker();

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    return Row(
      children: [
        Text(
          context.uiText('Kiểu chữ'),
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 6,
            children: [
              for (final family in ReadFontFamily.values)
                ChoiceChip(
                  label: Text(
                    family == ReadFontFamily.serif
                        ? context.uiText('Có chân')
                        : context.uiText('Không chân'),
                    // Nhãn tự vẽ bằng chính font đó — thấy trước khi chọn.
                    style: TextStyle(
                      fontSize: 12,
                      fontFamily: family.fontFamily,
                    ),
                  ),
                  selected: tp.readFontFamily == family,
                  onSelected: (_) {
                    SafeHaptics.selectionClick();
                    tp.setReadFontFamily(family);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadLayoutQuickChips extends StatelessWidget {
  const _ReadLayoutQuickChips({required this.controller});

  final ReadModeController controller;

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          avatar: const Icon(Icons.menu_book_rounded,
              size: 13, color: Colors.white70),
          label: Text(context.uiText('Đọc song ngữ')),
          selected: tp.translationDisplayMode ==
                  TranslationDisplayMode.stackedBelow &&
              !tp.blurTranslations,
          onSelected: (_) {
            tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
            tp.setBlurTranslations(false);
            controller.setSingleLineMode(false);
          },
        ),
        ChoiceChip(
          avatar: const Icon(Icons.headphones_rounded,
              size: 13, color: Colors.white70),
          label: Text(context.uiText('Luyện nghe')),
          selected: tp.blurTranslations,
          onSelected: (_) {
            tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
            tp.setBlurTranslations(true);
            if (!controller.autoSyncEnabled) controller.toggleAutoSync();
          },
        ),
        ChoiceChip(
          avatar: const Icon(Icons.view_agenda_outlined,
              size: 13, color: Colors.white70),
          label: Text(context.uiText('Một dòng')),
          selected: controller.singleLineMode,
          onSelected: (value) => controller.setSingleLineMode(value),
        ),
        ActionChip(
          avatar: const Icon(Icons.tune, size: 13, color: Colors.white70),
          label: Text(context.uiText('Bố cục đọc')),
          onPressed: () =>
              showReadDisplaySheet(context, controller: controller),
        ),
      ],
    );
  }
}

// ── Panel Tùy biến (Aa): Cỡ chữ + Bố cục + Chữ & Màu + Khung đọc ──

class _DisplayPanel extends StatelessWidget {
  const _DisplayPanel({required this.layout, required this.onLayoutChanged});

  final ReadChromeLayout layout;
  final ValueChanged<ReadChromeLayout> onLayoutChanged;

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    final controller = context.watch<ReadModeController>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _AppleBooksFontStepper(tp: tp)),
            const SizedBox(width: 6),
            _DockIcon(
              widgetKey: const Key('read-bottom-dock-ipa'),
              icon: Icons.abc,
              textIcon: 'IPA',
              tooltip: context.uiText('Phiên âm / IPA'),
              active: tp.ipaDisplayMode != IpaDisplayMode.hidden,
              underline: tp.ipaDisplayMode != IpaDisplayMode.hidden,
              onTap: () => tp.cycleIpaDisplayMode(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // READ-FONT-001 — chọn font vùng đọc. Chỉ 2 lựa chọn vì app chỉ đóng
        // gói 2 font; một lựa chọn "chết" trong menu còn tệ hơn không có menu.
        const _ReadFontFamilyPicker(),
        const SizedBox(height: 8),
        const ReadBackgroundPicker(),
        const SizedBox(height: 8),
        _ReadLayoutQuickChips(controller: controller),
        const SizedBox(height: 8),
        ReadDisplayControls(controller: controller),
        if (tp.ipaDisplayMode == IpaDisplayMode.hidden) ...[
          const SizedBox(height: 6),
          Container(
            key: const Key('read-dock-ipa-color-hint'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppSurfaceTone.base,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.uiText(
                      'Cần bật Phiên âm (IPA) ở trên để mở tùy chọn Màu IPA.',
                    ),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          context.uiText('Vị trí công cụ'),
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              label: Text(context.uiText('Dưới')),
              selected: layout.useBottomDock,
              onSelected: (_) => onLayoutChanged(
                layout.copyWith(
                  toolsPlacement: ReadToolsPlacement.bottom,
                ),
              ),
            ),
            ChoiceChip(
              label: Text(context.uiText('Trên')),
              selected: !layout.useBottomDock,
              onSelected: (_) => onLayoutChanged(
                layout.copyWith(
                  toolsPlacement: ReadToolsPlacement.top,
                ),
              ),
            ),
          ],
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            context.uiText('Nhớ trạng thái bung'),
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          value: layout.rememberExpanded,
          onChanged: (v) =>
              onLayoutChanged(layout.copyWith(rememberExpanded: v)),
        ),
      ],
    );
  }
}

// ── Nút icon chuẩn 44×44pt Apple HIG ────────────────────────────

class _DockIcon extends StatelessWidget {
  const _DockIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.onLongPress,
    this.active = false,
    this.badge,
    this.badgeColor,
    this.underline = false,
    this.widgetKey,
    this.textIcon,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool active;
  final String? badge;

  /// Màu huy hiệu. `null` ⇒ vàng hổ phách như bộ đếm segment (giữ nguyên
  /// hành vi cũ); nút Dịch truyền jade để nói «đã có bản dịch».
  final Color? badgeColor;

  /// READ-TRANSLATE-003: gạch chân mảnh ngay dưới icon — dấu hiệu trạng thái
  /// thứ hai không phụ thuộc màu (người mù màu / nắng ngoài trời). Dùng cho
  /// nút Dịch: gạch = «bản dịch đang hiện».
  final bool underline;
  final Key? widgetKey;

  /// READ-UI-121 & PLAN-057: nhãn chữ thay cho icon (`IPA`, `Aa`).
  final String? textIcon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: widgetKey,
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          SafeHaptics.selectionClick();
          onTap();
        },
        onLongPress: onLongPress == null
            ? null
            : () {
                SafeHaptics.mediumImpact();
                onLongPress!();
              },
        child: Container(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? TabPalette.read.color.withValues(alpha: 0.20)
                : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? TabPalette.read.color.withValues(alpha: 0.45)
                  : Colors.white.withValues(alpha: 0.05),
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (textIcon != null)
                      SizedBox(
                        height: 20,
                        child: Center(
                          child: Text(
                            textIcon!,
                            style: TextStyle(
                              color: active
                                  ? const Color(0xFFB8B5FF)
                                  : Colors.white70,
                              fontSize: textIcon == 'Aa' ? 13 : 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      )
                    else
                      Icon(
                        icon,
                        size: 20,
                        color:
                            active ? const Color(0xFFB8B5FF) : Colors.white70,
                      ),
                    if (badge != null)
                      Positioned(
                        top: -4,
                        right: -6,
                        child: _DockBadge(
                          text: badge!,
                          color: badgeColor ?? Colors.amber,
                        ),
                      ),
                  ],
                ),
                // READ-TRANSLATE-003: gạch chân = dấu hiệu trạng thái KHÔNG dựa
                // vào màu. Luôn giữ chỗ (trong suốt khi tắt) để chiều cao dock
                // không nhảy 4px khi bật/tắt bản dịch. Không AnimatedSize/
                // ClipRect (READ-TOOLBAR-001).
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 14,
                  height: 2,
                  decoration: BoxDecoration(
                    color: underline ? AppColors.jade : Colors.transparent,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Huy hiệu nhỏ trên nút dock. Chuỗi 1 ký tự ⇒ chấm tròn gọn (nút Dịch dùng
/// `•` để nói «đã có bản dịch, đang ẩn»); nhiều ký tự ⇒ viên thuốc như cũ
/// (bộ đếm segment).
class _DockBadge extends StatelessWidget {
  const _DockBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (text.runes.length == 1) {
      return Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppSurfaceTone.elevated, width: 1.5),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
