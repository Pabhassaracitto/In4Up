import 'dart:io' show Platform;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:in4up/core/theme/tab_palette.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/home_widgets/screens/home_widgets_settings_screen.dart';
import '../../features/mascot/lipsync/services/mascot_lip_sync_settings.dart';
import '../../features/mascot/mascot_bubble_visibility.dart';
import '../../features/mascot/mascot_proactive_service.dart';
import '../../features/mascot/mascot_skin_preference.dart';
import '../../features/mascot/mascot_stage_preference.dart';
import '../../features/mascot/widgets/mascot_avatar.dart';
import '../../features/mascot/widgets/sara_live_stage_sheet.dart';
import '../../features/youtube/services/yt_dlp_sidecar.dart';
import '../../models/read_chrome_layout.dart';
import '../../models/read_content_source.dart';
import '../../models/shell_content_order.dart';
import '../../services/read_chrome_layout_store.dart';
import '../../services/storage_service.dart';
import '../../features/updates/update_check_card.dart';
import 'widgets/background_darkness_card.dart';

class ShellUiSettingsScreen extends StatefulWidget {
  const ShellUiSettingsScreen({super.key});

  @override
  State<ShellUiSettingsScreen> createState() => _ShellUiSettingsScreenState();
}

class _ShellUiSettingsScreenState extends State<ShellUiSettingsScreen> {
  final StorageService _storage = StorageService();

  late bool _compactMode;
  late bool _autoHideModeSwitch;
  late bool _longPressModeSwitch;
  late bool _rememberLastSubMode;
  // MASCOT-006: gợi ý chủ động của Sara (bật mặc định).
  late bool _mascotProactive;
  // MASCOT-004 nâng cấp: khôi phục linh vật sau khi «Ẩn linh vật».
  late bool _mascotBubbleVisible;
  // LS-P0-5 (PLAN-062 D8): 3 công tắc khẩu hình Sara độc lập.
  late bool _lipSyncReading;
  late bool _lipSyncChat;
  late bool _lipSyncPractice;
  late ShellContentOrder _contentOrder;
  late ReadContentSource _defaultReadSource;
  late ListenContentSource _defaultListenSource;
  late UnderstandWorkspaceMode _defaultUnderstandMode;
  late ReadChromeLayout _readChromeLayout;
  late bool _liquidGlassEnabled;

  @override
  void initState() {
    super.initState();
    _compactMode = _storage.getShellCompactMode();
    _autoHideModeSwitch = _storage.getShellAutoHideModeSwitch();
    _longPressModeSwitch = _storage.getShellLongPressModeSwitch();
    _mascotProactive =
        _storage.getSetting<bool>('mascot_proactive_enabled_v1',
                defaultValue: true) ??
            true;
    // MASCOT-004 nâng cấp (bug máy thật 2026-11-29: ẩn linh vật rồi không
    // biết mở lại) — đọc singleton, KHÔI PHỤC được ngay tại đây.
    _mascotBubbleVisible = MascotBubbleVisibility.instance.visible;
    MascotSkinPreference.instance.load();
    MascotStagePreference.instance.load();
    MascotLipSyncSettings.instance.load();
    _lipSyncReading = MascotLipSyncSettings.instance.readingEnabled;
    _lipSyncChat = MascotLipSyncSettings.instance.chatEnabled;
    _lipSyncPractice = MascotLipSyncSettings.instance.practiceEnabled;
    _rememberLastSubMode = _storage.getShellRememberLastSubMode();
    _contentOrder = _storage.getShellContentOrder();
    _defaultReadSource = _storage.getDefaultReadContentSource();
    _defaultListenSource = _storage.getDefaultListenContentSource();
    _defaultUnderstandMode = _storage.getDefaultUnderstandWorkspaceMode();
    ReadChromeLayoutStore.instance.load();
    _readChromeLayout = ReadChromeLayoutStore.instance.layout.value;
    AppGlassSettings.load();
    _liquidGlassEnabled = AppGlassSettings.enabled.value;
  }

  Future<void> _updateLiquidGlass(bool value) async {
    setState(() => _liquidGlassEnabled = value);
    await AppGlassSettings.setEnabled(value);
  }

  Future<void> _updateReadChrome(ReadChromeLayout value) async {
    setState(() => _readChromeLayout = value);
    await ReadChromeLayoutStore.instance.update(value);
  }

  Future<void> _updateCompactMode(bool value) async {
    setState(() => _compactMode = value);
    await _storage.saveShellCompactMode(value);
  }

  Future<void> _updateAutoHideModeSwitch(bool value) async {
    setState(() => _autoHideModeSwitch = value);
    await _storage.saveShellAutoHideModeSwitch(value);
  }

  Future<void> _updateLongPressModeSwitch(bool value) async {
    setState(() => _longPressModeSwitch = value);
    await _storage.saveShellLongPressModeSwitch(value);
  }

  // MASCOT-006: đồng bộ cả service singleton (chip lắng nghe instance này).
  Future<void> _updateMascotProactive(bool value) async {
    setState(() => _mascotProactive = value);
    await MascotProactiveService.instance.setEnabled(value);
  }

  // MASCOT-004 nâng cấp: bung lại lá bồ đề NGAY khi bật (singleton notify
  // → main_shell setState listener), prefs key `mascot_bubble_visible_v1`.
  Future<void> _updateMascotBubbleVisible(bool value) async {
    setState(() => _mascotBubbleVisible = value);
    await MascotBubbleVisibility.instance.setVisible(value);
  }

  Future<void> _updateLipSyncReading(bool value) async {
    setState(() => _lipSyncReading = value);
    await MascotLipSyncSettings.instance.setReadingEnabled(value);
  }

  Future<void> _updateLipSyncChat(bool value) async {
    setState(() => _lipSyncChat = value);
    await MascotLipSyncSettings.instance.setChatEnabled(value);
  }

  Future<void> _updateLipSyncPractice(bool value) async {
    setState(() => _lipSyncPractice = value);
    await MascotLipSyncSettings.instance.setPracticeEnabled(value);
  }

  Future<void> _updateRememberLastSubMode(bool value) async {
    setState(() => _rememberLastSubMode = value);
    await _storage.saveShellRememberLastSubMode(value);
    if (!value) {
      await _storage.saveShellListenSubMode(0);
      await _storage.saveShellReadSubMode(0);
      await _storage.saveReadContentSource(_defaultReadSource);
      await _storage.saveListenContentSource(_defaultListenSource);
      await _storage.saveUnderstandWorkspaceMode(_defaultUnderstandMode);
    }
  }

  Future<void> _updateDefaultReadSource(ReadContentSource value) async {
    setState(() => _defaultReadSource = value);
    await _storage.saveDefaultReadContentSource(value);
    if (!_rememberLastSubMode) await _storage.saveReadContentSource(value);
  }

  Future<void> _updateDefaultListenSource(ListenContentSource value) async {
    setState(() => _defaultListenSource = value);
    await _storage.saveDefaultListenContentSource(value);
    if (!_rememberLastSubMode) await _storage.saveListenContentSource(value);
  }

  Future<void> _updateDefaultUnderstandMode(UnderstandWorkspaceMode value) async {
    setState(() => _defaultUnderstandMode = value);
    await _storage.saveDefaultUnderstandWorkspaceMode(value);
    if (!_rememberLastSubMode) await _storage.saveUnderstandWorkspaceMode(value);
  }

  Future<void> _updateContentOrder(ShellContentOrder value) async {
    setState(() => _contentOrder = value);
    await _storage.saveShellContentOrder(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: _liquidGlassEnabled
            ? Colors.transparent
            : AppSurfaceTone.elevated,
        flexibleSpace: _liquidGlassEnabled
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                glassAlpha: 0.88,
                child: SizedBox.expand(),
              )
            : null,
        title: const Text(
          'Tùy chỉnh giao diện shell',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(
            child: AppleGlassAmbientBackdrop(accentColor: AppColors.jade),
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // GLASS-TAB-003 — mức đậm nền đặt ĐẦU TIÊN: đây là lựa chọn
              // thị giác ảnh hưởng toàn app, nên phải thấy trước những công
              // tắc chi tiết của shell.
              AppleBentoCard(
                padding: const EdgeInsets.all(16),
                accentTint: AppColors.jade,
                borderRadius: BorderRadius.circular(18),
                child: const BackgroundDarknessCard(),
              ),
              const SizedBox(height: 12),
              AppleBentoCard(
                padding: EdgeInsets.zero,
                accentTint: AppColors.accentPrimary,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.widgets_rounded,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                  title: const Text(
                    'Widget & Lối tắt màn hình chính',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Tùy chỉnh Thanh Lệnh Nhanh và ghim 1 chạm ra màn hình chính',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white54,
                  ),
                  onTap: () {
                    Navigator.of(context).push(HomeWidgetsSettingsScreen.route());
                  },
                ),
              ),
              const SizedBox(height: 12),
              _LiquidGlassShowcaseCard(
                enabled: _liquidGlassEnabled,
                onChanged: _updateLiquidGlass,
              ),
              const SizedBox(height: 12),
              _ContentOrderCard(
                value: _contentOrder,
                onChanged: _updateContentOrder,
              ),
          const SizedBox(height: 12),
          _DefaultReadSourceCard(
            value: _defaultReadSource,
            onChanged: _updateDefaultReadSource,
          ),
          const SizedBox(height: 12),
          _DefaultListenSourceCard(
            value: _defaultListenSource,
            onChanged: _updateDefaultListenSource,
          ),
          const SizedBox(height: 12),
          _DefaultUnderstandModeCard(
            value: _defaultUnderstandMode,
            onChanged: _updateDefaultUnderstandMode,
          ),
          const SizedBox(height: 12),
          _ReadChromeCard(
            value: _readChromeLayout,
            onChanged: _updateReadChrome,
          ),
          const SizedBox(height: 12),
          _ToggleCard(
            title: 'Compact mode cho switch mode',
            subtitle:
                'Ẩn thanh Nghe | Nói hoặc Đọc | Viết thành dạng gọn. Chạm vào chip mode ở app bar để hiện lại khi cần.',
            value: _compactMode,
            onChanged: _updateCompactMode,
            icon: Icons.compress,
            color: AppColors.jade,
          ),
          const SizedBox(height: 12),
          _ToggleCard(
            title: 'Auto-hide switch mode',
            subtitle:
                'Khi đang ở tab có mode phụ, thanh switch sẽ tự thu gọn sau vài giây và có thể gọi lại bằng chip mode trên app bar.',
            value: _autoHideModeSwitch,
            onChanged: _updateAutoHideModeSwitch,
            icon: Icons.visibility_off_outlined,
            color: AppColors.warning,
          ),
          const SizedBox(height: 12),
          _ToggleCard(
            title: 'Long-press tab chính để vào mode phụ',
            subtitle:
                'Giữ tab Nghe để vào Nói, giữ tab Đọc để vào Viết. Chip mode trên app bar vẫn hỗ trợ đổi nhanh khi cần.',
            value: _longPressModeSwitch,
            onChanged: _updateLongPressModeSwitch,
            icon: Icons.touch_app_outlined,
            color: AppColors.jade,
          ),
          const SizedBox(height: 12),
          _ToggleCard(
            title: 'Nhớ lựa chọn workspace gần nhất',
            subtitle:
                'Khi quay lại Nghe/Đọc/Hiểu, app giữ mode và nguồn bạn dùng lần cuối. Tắt để luôn dùng mặc định bên trên.',
            value: _rememberLastSubMode,
            onChanged: _updateRememberLastSubMode,
            icon: Icons.history_toggle_off,
            color: const Color(0xFF66BB6A),
          ),
          const SizedBox(height: 12),
          // MASCOT-004 nâng cấp (bug máy thật 2026-11-29): khôi phục linh
          // vật sau khi đã bấm «Ẩn linh vật» trong sheet chat.
          _ToggleCard(
            title: context.uiText('Hiện linh vật Sara'),
            subtitle: context.uiText(
                'Lá bồ đề bị ẩn trước đó? Bật lại để Sara hiện ở mọi tab.'),
            value: _mascotBubbleVisible,
            onChanged: _updateMascotBubbleVisible,
            icon: Icons.eco_outlined,
            color: const Color(0xFFF4C95D),
          ),
          const SizedBox(height: 12),
          const MascotSkinSelectorCard(),
          const SizedBox(height: 12),
          const MascotStreamerCamConfigCard(),
          const SizedBox(height: 12),
          // MASCOT-006 (PLAN-053): bật/tắt gợi ý chủ động của linh vật Sara.
          _ToggleCard(
            title: context.uiText('Gợi ý chủ động từ Sara'),
            subtitle: context.uiText(
                'Chip gợi ý «tiếp tục học/ôn từ» dựa trên dữ liệu thật của bạn. '
                'Không gợi ý khi đang phát audio hay học tập trung.'),
            value: _mascotProactive,
            onChanged: _updateMascotProactive,
            icon: Icons.eco_outlined,
            color: AppColors.jade,
          ),
          if (_mascotBubbleVisible) ...[
            const SizedBox(height: 12),
            _ToggleCard(
              title: context.uiText('Khẩu hình Sara trong trò chuyện'),
              subtitle: context.uiText(
                  'Hiển thị miệng Sara khớp giọng nói trong bảng chat. Tắt hình vẫn phát tiếng bình thường.'),
              value: _lipSyncChat,
              onChanged: _updateLipSyncChat,
              icon: Icons.face_rounded,
              color: AppColors.jade,
            ),
            const SizedBox(height: 12),
            _ToggleCard(
              title: context.uiText('Khẩu hình Sara khi luyện phát âm'),
              subtitle: context.uiText(
                  'Xem khẩu hình và mặt cắt lưỡi – răng từng âm khi luyện từ và Shadowing.'),
              value: _lipSyncPractice,
              onChanged: _updateLipSyncPractice,
              icon: Icons.record_voice_over_outlined,
              color: const Color(0xFFF4C95D),
            ),
            const SizedBox(height: 12),
            _ToggleCard(
              title: context.uiText('Hiện khẩu hình Sara khi đọc'),
              subtitle: context.uiText(
                  'Gắn ô khẩu hình gọn trên thanh đọc PDF, Web và Tipiṭaka (mặc định tắt để không phân tâm).'),
              value: _lipSyncReading,
              onChanged: _updateLipSyncReading,
              icon: Icons.menu_book_outlined,
              color: TabPalette.read.color,
            ),
          ],
          const SizedBox(height: 16),
          const _YtDlpInfoCard(),
          const SizedBox(height: 12),
          // PSRC-UPDATE-001 — kiểm tra bản mới. Đặt CUỐI danh sách có chủ ý:
          // đây là việc thỉnh thoảng mới làm, không phải cài đặt hằng ngày;
          // để trên đầu sẽ chiếm chỗ của những thứ người dùng đổi thường
          // xuyên hơn (mức nền, widget, giọng đọc).
          const UpdateCheckCard(),
            ],
          ),
        ],
      ),
    );
  }
}

// ── READ-UI-120: tinh chỉnh chrome tab Đọc theo NHÓM ────────────────
class _ReadChromeCard extends StatelessWidget {
  const _ReadChromeCard({
    required this.value,
    required this.onChanged,
  });

  final ReadChromeLayout value;
  final ValueChanged<ReadChromeLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: context.uiText('Công cụ đọc'),
      subtitle: context.uiText(
        'Mở tab Đọc chỉ còn nguồn ở trên và một hàng công cụ ở dưới; bung từng nhóm khi cần.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 3 nhóm × 3 trạng thái. Nguồn là nhóm thứ nhất: giữ ở trên cùng,
          // bung được (hiện đủ 3 nguồn) nhưng KHÔNG cho ẩn (allowHide=false)
          // để người dùng không mất đường vào nội dung.
          _GroupStateRow(
            group: ReadChromeGroupId.source,
            label: context.uiText('Nguồn'),
            value: value.sourceState,
            onChanged: (state) => onChanged(
              ReadChromeGroupId.source.withState(value, state),
            ),
          ),
          const SizedBox(height: 8),
          _GroupStateRow(
            group: ReadChromeGroupId.tools,
            label: context.uiText('Công cụ đọc'),
            value: value.toolsState,
            onChanged: (state) => onChanged(
              ReadChromeGroupId.tools.withState(value, state),
            ),
          ),
          const SizedBox(height: 8),
          _GroupStateRow(
            group: ReadChromeGroupId.display,
            // PSRC-236 / ADR-0030 D4: khớp tab dock «Tùy biến» (PSRC-235).
            label: context.uiText('Thông tin & Tùy biến'),
            value: value.displayState,
            onChanged: (state) => onChanged(
              ReadChromeGroupId.display.withState(value, state),
            ),
          ),
          const SizedBox(height: 12),
          Text(context.uiText('Vị trí công cụ'),
              style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: Text(context.uiText('Dưới')),
                selected: value.useBottomDock,
                onSelected: (_) => onChanged(
                  value.copyWith(
                    toolsPlacement: ReadToolsPlacement.bottom,
                  ),
                ),
              ),
              ChoiceChip(
                label: Text(context.uiText('Trên')),
                selected: !value.useBottomDock,
                onSelected: (_) => onChanged(
                  value.copyWith(
                    toolsPlacement: ReadToolsPlacement.top,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            context.uiText('Nút nhanh trên thanh Đọc'),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Wrap(
            key: const Key('shell-read-quick-slot-picker'),
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final slot in ReadQuickSlot.values)
                ChoiceChip(
                  key: ValueKey('shell-read-quick-slot-${slot.name}'),
                  label: Text(context.uiText(slot.label)),
                  selected: value.quickSlot == slot,
                  onSelected: (_) => onChanged(
                    value.copyWith(quickSlot: slot),
                  ),
                ),
            ],
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              context.uiText('Tự động dịch khi phát song ngữ'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            value: value.autoTranslateOnBilingual,
            onChanged: (v) =>
                onChanged(value.copyWith(autoTranslateOnBilingual: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              context.uiText('Nhớ trạng thái bung'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            value: value.rememberExpanded,
            onChanged: (v) =>
                onChanged(value.copyWith(rememberExpanded: v)),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => onChanged(ReadChromeLayout.defaults),
              icon: const Icon(Icons.restore, size: 15),
              label: Text(context.uiText('Khôi phục mặc định')),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupStateRow extends StatelessWidget {
  const _GroupStateRow({
    required this.group,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final ReadChromeGroupId group;
  final String label;
  final ReadChromeGroupState value;
  final ValueChanged<ReadChromeGroupState> onChanged;

  @override
  Widget build(BuildContext context) {
    const states = <(ReadChromeGroupState, String)>[
      (ReadChromeGroupState.collapsed, 'Thu gọn'),
      (ReadChromeGroupState.expanded, 'Mở rộng'),
      (ReadChromeGroupState.hidden, 'Ẩn'),
    ];
    // allowHide: nhóm Nguồn không có chip «Ẩn».
    final allowed = states
        .where((entry) => group.allowHide ||
            entry.$1 != ReadChromeGroupState.hidden)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in allowed)
              ChoiceChip(
                label: Text(context.uiText(entry.$2)),
                selected: value == entry.$1,
                onSelected: (_) => onChanged(entry.$1),
              ),
          ],
        ),
      ],
    );
  }
}

class _ContentOrderCard extends StatelessWidget {
  final ShellContentOrder value;
  final ValueChanged<ShellContentOrder> onChanged;

  const _ContentOrderCard({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.jade.withValues(alpha: 0.28),
        ),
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
                  color: AppColors.jade.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.swap_horiz_rounded,
                    color: AppColors.jade),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Thứ tự tab Nghe và Đọc',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value.isListenFirst
                ? 'Nghe bên trái thì thư viện nghe ở bên trái; Đọc bên phải thì thư viện đọc ở bên phải.'
                : 'Đọc bên trái thì thư viện đọc ở bên trái; Nghe bên phải thì thư viện nghe ở bên phải.',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ShellContentOrder>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<ShellContentOrder>(
                  value: ShellContentOrder.listenRead,
                  icon: Icon(Icons.headphones_rounded),
                  label: Text('Nghe → Đọc'),
                ),
                ButtonSegment<ShellContentOrder>(
                  value: ShellContentOrder.readListen,
                  icon: Icon(Icons.menu_book_rounded),
                  label: Text('Đọc → Nghe'),
                ),
              ],
              selected: {value},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) onChanged(selection.first);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DefaultReadSourceCard extends StatelessWidget {
  const _DefaultReadSourceCard({
    required this.value,
    required this.onChanged,
  });

  final ReadContentSource value;
  final ValueChanged<ReadContentSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return _EnumPreferenceCard<ReadContentSource>(
      title: 'Nguồn Đọc mặc định',
      subtitle: 'Shell mở tab Đọc với Tài liệu, Web hoặc Tam tạng theo lựa chọn này khi không nhớ phiên gần nhất.',
      icon: Icons.menu_book_outlined,
      color: AppColors.jade,
      value: value,
      values: ReadContentSource.values,
      labelFor: (source) => source.label,
      iconFor: (source) => source.icon,
      onChanged: onChanged,
    );
  }
}

class _DefaultListenSourceCard extends StatelessWidget {
  const _DefaultListenSourceCard({
    required this.value,
    required this.onChanged,
  });

  final ListenContentSource value;
  final ValueChanged<ListenContentSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return _EnumPreferenceCard<ListenContentSource>(
      title: 'Nguồn Nghe mặc định',
      subtitle: 'Ưu tiên mở thư viện âm thanh, YouTube hoặc thư viện video từ header workspace Nghe.',
      icon: Icons.headphones_outlined,
      color: AppColors.jade,
      value: value,
      values: ListenContentSource.values,
      labelFor: _listenSourceLabel,
      iconFor: _listenSourceIcon,
      onChanged: onChanged,
    );
  }
}

class _DefaultUnderstandModeCard extends StatelessWidget {
  const _DefaultUnderstandModeCard({
    required this.value,
    required this.onChanged,
  });

  final UnderstandWorkspaceMode value;
  final ValueChanged<UnderstandWorkspaceMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return _EnumPreferenceCard<UnderstandWorkspaceMode>(
      title: 'Mode Hiểu mặc định',
      subtitle: 'Chọn Đồng bộ khi cần ghép Audio + Text; chọn Shadowing khi muốn luyện nói theo đoạn.',
      icon: Icons.lightbulb_outline,
      color: AppColors.warning,
      value: value,
      values: UnderstandWorkspaceMode.values,
      labelFor: _understandModeLabel,
      iconFor: _understandModeIcon,
      onChanged: onChanged,
    );
  }
}

class _EnumPreferenceCard<T> extends StatelessWidget {
  const _EnumPreferenceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.value,
    required this.values,
    required this.labelFor,
    required this.iconFor,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final T value;
  final List<T> values;
  final String Function(T value) labelFor;
  final IconData Function(T value) iconFor;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF121827),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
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
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              showSelectedIcon: false,
              segments: [
                for (final item in values)
                  ButtonSegment<T>(
                    value: item,
                    icon: Icon(iconFor(item)),
                    label: Text(context.uiText(labelFor(item))),
                  ),
              ],
              selected: {value},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) onChanged(selection.first);
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _listenSourceLabel(ListenContentSource source) {
  return switch (source) {
    ListenContentSource.audioLibrary => 'Âm thanh',
    ListenContentSource.youtube => 'YouTube',
    ListenContentSource.videoLibrary => 'Video',
  };
}

IconData _listenSourceIcon(ListenContentSource source) {
  return switch (source) {
    ListenContentSource.audioLibrary => Icons.library_music_rounded,
    ListenContentSource.youtube => Icons.play_circle_filled,
    ListenContentSource.videoLibrary => Icons.video_library_outlined,
  };
}

String _understandModeLabel(UnderstandWorkspaceMode mode) {
  return switch (mode) {
    UnderstandWorkspaceMode.sync => 'Đồng bộ',
    UnderstandWorkspaceMode.shadowing => 'Shadowing',
  };
}

IconData _understandModeIcon(UnderstandWorkspaceMode mode) {
  return switch (mode) {
    UnderstandWorkspaceMode.sync => Icons.sync_alt_rounded,
    UnderstandWorkspaceMode.shadowing => Icons.record_voice_over,
  };
}

class _ToggleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData icon;
  final Color color;

  const _ToggleCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isBrightAccent = color.computeLuminance() >= 0.45;
    final activeTrack = isBrightAccent
        ? color
        : Color.alphaBlend(
            color.withValues(alpha: 0.34),
            AppColors.surfaceElevated,
          );
    final activeThumb = isBrightAccent ? AppColors.glassDeep : AppColors.ivory;
    return AppleBentoCard(
      padding: EdgeInsets.zero,
      accentTint: color,
      borderRadius: BorderRadius.circular(18),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeTrackColor: activeTrack,
        activeThumbColor: activeThumb,
        inactiveThumbColor: AppColors.ivory.withValues(alpha: 0.85),
        inactiveTrackColor: AppSurfaceTone.base,
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? color
              : AppColors.borderStrong,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: value ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: value ? 0.45 : 0.22),
            ),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.ivory,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.38,
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassShowcaseCard extends StatelessWidget {
  const _LiquidGlassShowcaseCard({
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // GLASS-SYNC-001: màu nhận diện của công tắc là ngọc bích Sara.
    const sky = AppColors.jade;
    return AppleBentoCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      accentTint: sky,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            value: enabled,
            onChanged: onChanged,
            activeTrackColor: sky,
            activeThumbColor: AppColors.glassDeep,
            inactiveThumbColor: AppColors.ivory.withValues(alpha: 0.85),
            inactiveTrackColor: AppSurfaceTone.base,
            trackOutlineColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? sky
                  : AppColors.borderStrong,
            ),
            contentPadding: EdgeInsets.zero,
            secondary: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: sky.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.blur_on_rounded, color: sky),
            ),
            title: const Text(
              'Hiệu ứng gương Sara (Liquid Glass)',
              style: TextStyle(
                color: AppColors.ivory,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                context.uiText(
                  'Áp dụng ĐỒNG BỘ chất gương xanh ngọc của khung chat Sara: '
                  'thanh điều hướng, thư viện, bảng trượt, hộp thoại, card và '
                  'bong bóng nổi. Nền luôn tối đủ để chữ trắng không bị chói. '
                  'Không tăng dung lượng app; tắt được trên máy yếu.',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: !enabled
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 68,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // GLASS-SYNC-001: nền xem trước là đại dương Sara
                            // + quầng ngọc bích (thay 3 quầng indigo/sky/
                            // emerald rời rạc trước đây).
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    AppSurfaceTone.glassDeep,
                                    AppColors.glassOceanMid,
                                    AppSurfaceTone.glassDeep,
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: -6,
                              top: -10,
                              child: Container(
                                width: 90,
                                height: 90,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.jade.withValues(alpha: 0.55),
                                      AppColors.jade.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 10,
                              bottom: -18,
                              child: Container(
                                width: 110,
                                height: 84,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.gold.withValues(alpha: 0.38),
                                      AppColors.gold.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: AppleGlassSurface(
                                  forceGlass: true,
                                  layer: AppGlassLayer.bar,
                                  solidColor: AppSurfaceTone.elevated,
                                  accentTint: AppColors.jade,
                                  glassAlpha: 0.88,
                                  borderRadius: BorderRadius.circular(12),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  border:
                                      Border.all(color: AppColors.borderJade),
                                  child: const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      Icon(
                                        Icons.home_rounded,
                                        size: 18,
                                        color: AppColors.jade,
                                      ),
                                      Icon(
                                        Icons.menu_book_rounded,
                                        size: 18,
                                        color: AppColors.ivory,
                                      ),
                                      Icon(
                                        Icons.headphones_rounded,
                                        size: 18,
                                        color: AppColors.ivory,
                                      ),
                                      Icon(
                                        Icons.lightbulb_rounded,
                                        size: 18,
                                        color: AppColors.gold,
                                      ),
                                      Icon(
                                        Icons.psychology_rounded,
                                        size: 18,
                                        color: AppColors.jadeSoft,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AppleBentoCard(
      padding: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.ivory,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textSecondary, fontSize: 12, height: 1.4),
          ),
          if (child is! SizedBox) ...[
            const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }
}

/// Thẻ thông tin yt-dlp (WP-Z của PLAN-020): báo user biết app có phát hiện
/// sidecar không. Chỉ desktop mới dùng được; đây là thông tin, không phải
/// toggle — cài đặt/cập nhật yt-dlp là việc của user.
class _YtDlpInfoCard extends StatefulWidget {
  const _YtDlpInfoCard();

  @override
  State<_YtDlpInfoCard> createState() => _YtDlpInfoCardState();
}

class _YtDlpInfoCardState extends State<_YtDlpInfoCard> {
  bool? _available;

  @override
  void initState() {
    super.initState();
    YtDlpSidecar.isAvailable().then((v) {
      if (mounted) setState(() => _available = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color, text) = switch (_available) {
      null => (
          Icons.hourglass_empty,
          Colors.white54,
          context.uiText('Đang kiểm tra yt-dlp…'),
        ),
      true => (
          Icons.check_circle_outline,
          const Color(0xFF66BB6A),
          context.uiText(
              'yt-dlp đã cài — app dùng làm lớp dự phòng tải audio/phụ đề khi cần (desktop).'),
        ),
      false => (
          Icons.cancel_outlined,
          AppColors.warning,
          context.uiText(
              'Chưa tìm thấy yt-dlp — cài thủ công để có thêm lớp dự phòng tải YouTube (chỉ desktop).'),
        ),
    };
    return _SectionCard(
      title: context.uiText('yt-dlp (dự phòng YouTube)'),
      subtitle: context.uiText(
          'Tùy chọn: app tự phát hiện và dùng khi tải audio/phụ đề YouTube gặp lỗi. Không bắt buộc, không thu thập dữ liệu.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
          // Chưa có yt-dlp ⇒ hiện URL tải TRỰC TIẾP + hướng dẫn Windows
          // (nút mở bằng url_launcher) — không để người dùng tự mò.
          if (_available == false) ...[
            const SizedBox(height: 8),
            if (Platform.isWindows) ...[
              Text(
                YtDlpFailed.windowsExeUrl,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11, height: 1.4),
              ),
              const SizedBox(height: 2),
              Text(
                context.uiText(
                    'Windows: đặt yt-dlp.exe vào thư mục có trong PATH (vd C:\\Windows) rồi mở lại app — hướng dẫn đầy đủ link bên dưới.'),
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11, height: 1.4),
              ),
              const SizedBox(height: 2),
              Text(
                YtDlpFailed.installGuideUrl,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11, height: 1.4),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.download_for_offline_outlined,
                      size: 16),
                  label: const Text('Tải yt-dlp.exe'),
                  onPressed: () => launchUrl(
                    Uri.parse(YtDlpFailed.windowsExeUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
            ] else ...[
              Text(
                context.uiText(
                    'Cài yt-dlp theo hướng dẫn chính thức (Linux/macOS):'),
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11, height: 1.4),
              ),
              const SizedBox(height: 2),
              Text(
                YtDlpFailed.installGuideUrl,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 11, height: 1.4),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
