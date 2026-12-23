// lib/screens/read_mode/widgets/read_top_bar.dart

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../models/color_mode.dart';
import '../../../features/translation/translation_display_mode.dart';
import '../../../models/ipa_display_mode.dart';
import '../../../providers/text_provider.dart';
import '../../../services/ipa_styling.dart';
import '../../../widgets/collapsible_action_bar.dart';
import '../../../features/tts/vieneu_render/vieneu_render_screen.dart';
import '../controllers/read_mode_controller.dart';
import '../sheets/auto_split_sheet.dart';
import '../sheets/read_word_stats_sheet.dart';
import '../sheets/read_settings_sheet.dart';
import 'read_display_controls.dart';
import 'read_background_picker.dart';
import 'read_line_hint.dart';
import 'quick_library_sheet.dart'; // ← THÊM
import '../../../core/theme/tab_palette.dart';
import '../../../utils/system_insets.dart';
class ReadTopBar extends StatelessWidget {
  const ReadTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TextProvider>();
    final controller = context.watch<ReadModeController>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmallHeight = MediaQuery.of(context).size.height < 700;
        final compact = constraints.maxWidth < 620 || isSmallHeight;
        final screenWidth = MediaQuery.sizeOf(context).width;

        // AUDIT-2026-10-20 (mục 2): thanh chức năng TRÊN chuyển sang
        // dạng 2 TẦNG (gộp ⇄ bung bằng mũi tên) — giống thanh phát trong
        // vùng đọc. Trên điện thoại nhỏ, các nút gộp lại chỉ còn ICON ⇒
        // phần chữ của vùng đọc không bị giới hạn nữa; bấm mũi tên để bung
        // ra nhãn khi thật sự cần.
        final showGrammarBadge = screenWidth >= 520 &&
            tp.colorMode == ColorMode.wordType &&
            tp.grammarSettings.enabled;

        final actions = <CollapsibleAction>[
          // READ-WORD-STATS-01 (audit v1.37.0) — "thêm thống kê từ như tab
          // từ của youtube nơi người dùng thấy và quản lý từ đang học - khó,
          // từ đã học - dễ". Đặt ở ĐẦU thanh vì đây là cái người dùng cần
          // thấy trước khi bắt đầu đọc: mình đã xử lý bao nhiêu phần văn bản.
          CollapsibleAction(
            label: context.uiText('Từ vựng'),
            icon: Icons.insights_rounded,
            active: false,
            activeColor: AppColors.accentRemember,
            onPressed: () {
              SafeHaptics.selectionClick();
              showReadWordStatsSheet(context);
            },
          ),
          // 1) Chế độ tô màu (chạm để đổi chế độ)
          CollapsibleAction(
            label: context.uiText(tp.colorMode.label),
            icon: tp.colorMode.icon,
            active: tp.colorMode != ColorMode.none,
            activeColor: TabPalette.read.color,
            badge: showGrammarBadge
                ? Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: TabPalette.read.color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tp.activeGrammarPreset.name,
                      style: const TextStyle(
                        color: Color(0xFFB8B5FF),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : null,
            onPressed: () {
              SafeHaptics.selectionClick();
              tp.cycleColorMode();
            },
          ),
          // Hiện/ẩn nhãn A1, N/V hoặc độ khó dưới từng từ để cân bằng
          // độ chi tiết và không gian đọc.
          CollapsibleAction(
            label: context.uiText('Thông tin màu'),
            icon: tp.showColorModeDetails
                ? Icons.label_rounded
                : Icons.label_off_rounded,
            active: tp.showColorModeDetails,
            activeColor: const Color(0xFF64B5F6),
            onPressed: () =>
                tp.setShowColorModeDetails(!tp.showColorModeDetails),
          ),
          // 2) Box từng từ ⇄ bôi nhiều chữ
          CollapsibleAction(
            label: context.uiText('Box từng từ'),
            tooltip: context.uiText(
              tp.wordTapBoxes
                  ? 'Box từng từ — chạm để về bôi nhiều chữ'
                  : 'Bôi nhiều chữ — chạm để box từng từ',
            ),
            icon: tp.wordTapBoxes
                ? Icons.grid_view_rounded
                : Icons.grid_view_outlined,
            active: tp.wordTapBoxes,
            activeColor: AppColors.warning,
            onPressed: () {
              SafeHaptics.selectionClick();
              tp.setWordTapBoxes(!tp.wordTapBoxes);
            },
          ),
          // 3) Màu IPA (chỉ khi IPA không ẩn hoàn toàn)
          if (tp.ipaDisplayMode != IpaDisplayMode.hidden)
            CollapsibleAction(
              label: context.uiText('Màu IPA'),
              icon: Icons.palette_outlined,
              active: tp.ipaLegendVisible,
              activeColor: IpaStyling.baseIpaColor,
              onPressed: () => tp.setIpaLegendVisible(!tp.ipaLegendVisible),
            ),
          // 4) Đồng bộ tự động
          CollapsibleAction(
            label: context.uiText('Đồng bộ tự động'),
            icon: controller.autoSyncEnabled
                ? Icons.sync
                : Icons.sync_disabled,
            active: controller.autoSyncEnabled,
            activeColor: AppColors.success,
            onPressed: () => controller.toggleAutoSync(),
          ),
          // 5) Hướng dẫn đọc theo dòng
          CollapsibleAction(
            label: context.uiText('Hướng dẫn đọc theo dòng'),
            icon: Icons.help_outline,
            onPressed: () => ReadLineHint.showSheet(context),
          ),
          // PSRC-236 / ADR-0030 D3: bố cục «Công cụ ở trên» không có dock
          // ⇒ lối vào «Tách dòng tự động» (đã rời bảng Cài đặt) nằm ở đây.
          CollapsibleAction(
            label: context.uiText('Tách dòng tự động'),
            icon: Icons.auto_fix_high,
            onPressed: () => showAutoSplitSheet(context),
          ),
          CollapsibleAction(
            label: context.uiText('Bố cục đọc'),
            icon: Icons.view_quilt_outlined,
            onPressed: () => showReadDisplaySheet(context, controller: controller),
          ),
          // PSRC-VIENEU-RENDER · ADR-0083: tạo trước bản nghe VieNeu (file +
          // phụ đề theo câu) cho văn bản đang mở.
          if (tp.lines.isNotEmpty)
            CollapsibleAction(
              label: context.uiText('Tạo bản đọc'),
              icon: Icons.library_music_outlined,
              onPressed: () => openVieneuRenderScreen(
                context,
                text: tp.lines.map((line) => line.content).join('\n'),
                title: tp.currentDocument?.title,
              ),
            ),
          // 6) Cài đặt đọc
          CollapsibleAction(
            label: context.uiText('Cài đặt'),
            icon: Icons.tune,
            onPressed: () => ReadSettingsSheet.show(context),
          ),
          // 7) Chế độ Focus (ẩn thanh trên, giao diện tối giản)
          CollapsibleAction(
            label: context.uiText('Chế độ Focus'),
            icon: controller.isFocusMode
                ? Icons.fullscreen_exit
                : Icons.fullscreen,
            active: controller.isFocusMode,
            onPressed: () => controller.toggleFocusMode(),
          ),
        ];

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: isSmallHeight ? 4 : 8,
          ),
          decoration: BoxDecoration(
            color: AppSurfaceTone.elevated,
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TitleButton(tp: tp, controller: controller),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: CollapsibleActionBar(actions: actions),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _TitleButton(tp: tp, controller: controller),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: CollapsibleActionBar(actions: actions),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  /// READ-UI-120: `public` để nút overflow cạnh ⚡ và panel Hiển thị của
  /// dock cùng mở một sheet. [controller] optional — khi gọi từ app bar
  /// shell (không có ReadModeController) chỉ ẩn 2 switch phụ thuộc.
  static void showDisplaySheet(
    BuildContext context, {
    ReadModeController? controller,
  }) {
    final tp = context.read<TextProvider>();
    // Local `final` tránh phụ thuộc vào promotion của parameter bên trong
    // closure (an toàn trên mọi phiên bản analyzer).
    final readController = controller;
    final listenables = <Listenable>[tp];
    if (readController != null) listenables.add(readController);
    showAppGlassModalSheet<void>(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      isScrollControlled: true,
      builder: (sheetContext) => AnimatedBuilder(
        animation: Listenable.merge(listenables),
        builder: (context, _) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PSRC-235: sheet này từng tên «Hiển thị» (trùng tab dock +
                // popup). Nội dung là preset + vị trí bản dịch + IPA + một
                // dòng ⇒ «Bố cục đọc».
                Text(context.uiText('Bố cục đọc'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  ActionChip(
                    label: Text(context.uiText('Đọc song ngữ')),
                    onPressed: () {
                      tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
                      tp.setBlurTranslations(false);
                      readController?.setSingleLineMode(false);
                    },
                  ),
                  ActionChip(
                    label: Text(context.uiText('Luyện nghe')),
                    onPressed: () {
                      tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
                      tp.setBlurTranslations(true);
                      if (readController != null &&
                          !readController.autoSyncEnabled) {
                        readController.toggleAutoSync();
                      }
                    },
                  ),
                  ActionChip(
                    label: Text(context.uiText('Khôi phục mặc định')),
                    onPressed: () {
                      tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
                      tp.setBlurTranslations(false);
                      tp.setIpaDisplayMode(IpaDisplayMode.hidden);
                      readController?.setSingleLineMode(false);
                      if (readController != null &&
                          !readController.autoSyncEnabled) {
                        readController.toggleAutoSync();
                      }
                    },
                  ),
                ]),
                const SizedBox(height: 16),
                ReadBackgroundPicker(textProvider: tp),
                const SizedBox(height: 8),
                Text(context.uiText('Bản dịch')),
                Wrap(spacing: 8, children: [
                  for (final entry in {
                    TranslationDisplayMode.hidden: 'Ẩn',
                    TranslationDisplayMode.stackedBelow: 'Dưới',
                    TranslationDisplayMode.sideBySide: 'Cột',
                    TranslationDisplayMode.mixed8020: 'Trộn',
                  }.entries)
                    ChoiceChip(
                      label: Text(context.uiText(entry.value)),
                      selected: tp.translationDisplayMode == entry.key,
                      onSelected: (_) => tp.setTranslationDisplayMode(entry.key),
                    ),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.uiText('Làm mờ bản dịch')),
                  value: tp.blurTranslations,
                  onChanged: tp.translationDisplayMode == TranslationDisplayMode.hidden
                      ? null : tp.setBlurTranslations,
                ),
                if (tp.translationDisplayMode ==
                    TranslationDisplayMode.mixed8020)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      context.uiText('Nền là bản dịch'),
                    ),
                    value: tp.mixed8020Inverse,
                    onChanged: tp.setMixed8020Inverse,
                  ),
                const SizedBox(height: 8),
                Text(context.uiText('Phiên âm / IPA')),
                Wrap(spacing: 8, children: [
                  for (final mode in IpaDisplayMode.values)
                    ChoiceChip(
                      label: Text(context.uiText(mode.label)),
                      selected: tp.ipaDisplayMode == mode,
                      onSelected: (_) => tp.setIpaDisplayMode(mode),
                    ),
                ]),
                if (readController != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.uiText('Một dòng')),
                    value: readController.singleLineMode,
                    onChanged: (v) => readController.setSingleLineMode(v),
                  ),
                const SizedBox(height: 8),
                // READ-UI-121: «Không màu / Bôi nhiều chữ / Đồng bộ tự động /
                // ? / Focus» cũng có mặt trong sheet Hiển thị (app bar ⚡,
                // ReadTopBar legacy, caller standalone). Cùng 1 widget với
                // panel dock ⇒ không có 2 nguồn state, không có nút bị sót.
                ReadDisplayControls(controller: readController),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// READ-UI-120 — lối vào dùng chung cho app bar shell, ReadTopBar và dock.
void showReadDisplaySheet(
  BuildContext context, {
  ReadModeController? controller,
}) =>
    ReadTopBar.showDisplaySheet(context, controller: controller);

// ── Title Button ──────────────────────────────────────────────
// Bấm → mở QuickLibrarySheet để đổi tài liệu nhanh
class _TitleButton extends StatelessWidget {
  final TextProvider tp;
  final ReadModeController controller;

  const _TitleButton({
    required this.tp,
    required this.controller,
  });

  /// Tên tài liệu hiện tại — cắt ngắn nếu quá dài
  String get _displayTitle {
    // 1. Từ document title
    final docTitle = tp.currentDocument?.title;
    if (docTitle != null && docTitle.isNotEmpty && docTitle != 'Untitled') {
      return docTitle.length > 20 ? '${docTitle.substring(0, 20)}…' : docTitle;
    }

    // 2. Từ file path
    final path = tp.currentTextPath;
    if (path != null) {
      final name = path.split('/').last.split("\\").last;
      final nameNoExt =
          name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
      return nameNoExt.length > 20
          ? '${nameNoExt.substring(0, 20)}…'
          : nameNoExt;
    }

    // 3. Fallback
    return 'Text Studio';
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 320;
        return Row(
          children: [
            Flexible(
              fit: FlexFit.loose,
              child: GestureDetector(
                onTap: () {
                  SafeHaptics.selectionClick();
                  QuickLibrarySheet.show(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: TabPalette.read.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: TabPalette.read.color.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 13,
                        color: TabPalette.read.color,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: TabPalette.read.color,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  controller.readingProgressText,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ── Focus title bar (READ-FOCUS-002 / IN4-30) ────────────────────────────
// Chế độ Focus mặc định ẩn TRỌN thanh trên. Người dùng có thể chọn
// chỉ giữ lại PHẦN TIÊU ĐỀ (tên tài liệu) — đặt TRÊN hoặc DƯỚI vùng
// đọc — để vẫn biết đang đọc tài liệu nào mà không mất không gian đọc.
//
// Widget này CHỈ hiện tiêu đề (không kéo theo icon chức năng) — đúng nghĩa
// "chỉ giữ phần tiêu đề".
class ReadFocusTitleBar extends StatelessWidget {
  final TextProvider tp;
  final ReadModeController controller;

  /// READ-EDGE-AUDIT-001 (THƯ 25): `true` khi thanh được đặt CUỐI cột
  /// (`_focusTitlePosition == 'bottom'`) — khi đó không có chrome nào bên
  /// dưới nên thanh phải tự chừa cụm đáy + thanh điều hướng. `false` (mặc
  /// định) = vị trí TRÊN hoặc ẩn — chừa thêm là đẩy vùng đọc xuống vô ích.
  final bool applyBottomInset;

  const ReadFocusTitleBar({
    super.key,
    required this.tp,
    required this.controller,
    this.applyBottomInset = false,
  });

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        const Icon(Icons.article_outlined, size: 14, color: Colors.white38),
        const SizedBox(width: 6),
        Expanded(child: _TitleButton(tp: tp, controller: controller)),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      color: AppSurfaceTone.elevated,
      // Chừa nằm TRONG container màu ⇒ dải dưới đúng màu `elevated`.
      child: applyBottomInset ? BottomSafeArea(child: row) : row,
    );
  }
}
