// lib/screens/tools/tools_overlay_v2.dart
//
// Quick Actions / Tools Overlay:
// - Mở mượt trong 220ms, đóng tức thì (≤ 100ms khi đóng thường, 0ms khi chọn tool)
//   thay vì chờ reverse tuần tự ~800ms.
// - Dùng PopScope chuẩn mới.
// - Tích hợp ô tìm kiếm tức thời để lọc nhanh danh sách công cụ.

import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/glass_scaffold_surface.dart';
import 'package:flutter/services.dart';

import '../../core/responsive/app_responsive.dart';
import '../../features/home_widgets/services/home_widget_bridge.dart';

class ToolItem {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isAvailable;

  const ToolItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.isAvailable = true,
  });
}

/// Mở overlay và nhận toolId (null nếu đóng)
Future<String?> showToolsOverlayV2(
  BuildContext context, {
  required List<ToolItem> tools,
  List<ToolItem> otherTools = const [],
}) {
  HapticFeedback.mediumImpact();

  return showGeneralDialog<String?>(
    context: context,
    useRootNavigator: true,
    barrierLabel: 'Tools',
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    pageBuilder: (ctx, a1, a2) {
      return _ToolsOverlayScreenV2(
        tools: tools,
        otherTools: otherTools,
      );
    },
  );
}

class _ToolsOverlayScreenV2 extends StatefulWidget {
  final List<ToolItem> tools;
  final List<ToolItem> otherTools;
  const _ToolsOverlayScreenV2({
    required this.tools,
    this.otherTools = const [],
  });

  @override
  State<_ToolsOverlayScreenV2> createState() => _ToolsOverlayScreenV2State();
}

class _ToolsOverlayScreenV2State extends State<_ToolsOverlayScreenV2>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 100),
    )..forward();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  bool _matchesQuery(ToolItem t, String q) {
    if (q.isEmpty) return true;
    return t.title.toLowerCase().contains(q) ||
        t.subtitle.toLowerCase().contains(q) ||
        t.id.toLowerCase().contains(q);
  }

  List<ToolItem> get _filteredTools {
    final q = _query.trim().toLowerCase();
    return widget.tools.where((t) => _matchesQuery(t, q)).toList();
  }

  List<ToolItem> get _filteredOtherTools {
    final primaryIds = {for (final t in widget.tools) t.id};
    final q = _query.trim().toLowerCase();
    return widget.otherTools
        .where((t) => !primaryIds.contains(t.id) && _matchesQuery(t, q))
        .toList();
  }

  Future<void> _dismiss([String? toolId]) async {
    if (_isDismissing) return;
    _isDismissing = true;

    HapticFeedback.lightImpact();

    // Khi người dùng đã chọn công cụ, thoát ngay để mở màn hình đích không trễ.
    if (toolId == null && mounted) {
      await _ctrl.reverse();
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(toolId);
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_dismiss(null));
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onTap: () => _dismiss(null),
          child: Stack(
            children: [
              // Backdrop
              AnimatedBuilder(
                animation: curved,
                builder: (_, __) => Container(
                color: AppSurfaceTone.base
                    .withValues(alpha: curved.value * 0.90),
                ),
              ),

              // Content
              SafeArea(
                child: GestureDetector(
                  onTap: () {}, // block tap xuyên qua
                  child: FadeTransition(
                    opacity: curved,
                    child: AppGlassOverlaySurface(
                      child: Column(
                        children: [
                          _buildHeader(),
                          _buildSearchBar(),
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                              child: _buildToolsGrid(),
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
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7C4DFF), Color(0xFFE040FB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Công Cụ',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                Builder(
                  builder: (context) {
                    final primaryAvailable =
                        widget.tools.where((t) => t.isAvailable).length;
                    final primaryIds = {for (final t in widget.tools) t.id};
                    final otherAvailable = widget.otherTools
                        .where((t) => !primaryIds.contains(t.id) && t.isAvailable)
                        .length;
                    final summary = otherAvailable > 0
                        ? '$primaryAvailable ${context.uiText('công cụ tab này')} · +$otherAvailable ${context.uiText('khám phá thêm')}'
                        : context.uiText('$primaryAvailable tính năng');
                    return Text(
                      summary,
                      style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    );
                  },
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.uiText('Đóng'),
            onPressed: () => _dismiss(null),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: Icon(Icons.close, color: Colors.grey[300], size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: SizedBox(
        height: 40,
        child: TextField(
          controller: _searchCtrl,
          onChanged: (val) => setState(() => _query = val),
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: context.uiText('Tìm kiếm...'),
            hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
            prefixIcon: Icon(Icons.search, size: 18, color: Colors.grey[400]),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.clear, size: 16, color: Colors.grey[400]),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.06),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF7C4DFF)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolsGrid() {
    final items = _filteredTools;
    final otherItems = _filteredOtherTools;
    if (items.isEmpty && otherItems.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            context.uiText('Không tìm thấy kết quả'),
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),
        ),
      );
    }

    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = AppResponsive.adaptiveGridColumns(
      width,
      compact: width < 380 ? 1 : 2,
      medium: 2,
      expanded: 3,
      large: 4,
    );
    final childAspectRatio = width < 380
        ? 3.4
        : width < 600
            ? 2.2
            : width < 1024
                ? 2.0
                : 2.15;
    final compactAspectRatio = width < 380
        ? 4.0
        : width < 600
            ? 2.65
            : width < 1024
                ? 2.45
                : 2.6;
    final isSearching = _query.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (items.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final tool = items[i];
              return _ToolCard(
                tool: tool,
                onTap: tool.isAvailable ? () => _dismiss(tool.id) : null,
                onLongPress: tool.isAvailable &&
                        HomeWidgetBridge.instance.isAndroidHost &&
                        HomeWidgetBridge.shortcutSpecForToolId(tool.id) != null
                    ? () => _showPinToolSheet(tool)
                    : null,
              );
            },
          ),
        if (otherItems.isNotEmpty) ...[
          if (items.isNotEmpty) const SizedBox(height: 20),
          Container(
            key: const Key('tools_overlay_other_section'),
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.explore_outlined,
                    size: 15,
                    color: AppColors.textSecondary.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      context.uiText('Khám phá thêm · Công cụ các tab khác'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+${otherItems.length}',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: compactAspectRatio,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: otherItems.length,
            itemBuilder: (_, i) {
              final tool = otherItems[i];
              return _ToolCard(
                tool: tool,
                compact: true,
                muted: !isSearching,
                onTap: tool.isAvailable ? () => _dismiss(tool.id) : null,
                onLongPress: tool.isAvailable &&
                        HomeWidgetBridge.instance.isAndroidHost &&
                        HomeWidgetBridge.shortcutSpecForToolId(tool.id) != null
                    ? () => _showPinToolSheet(tool)
                    : null,
              );
            },
          ),
        ],
      ],
    );
  }

  Future<void> _showPinToolSheet(ToolItem tool) async {
    HapticFeedback.mediumImpact();
    final shouldPin = await showAppGlassModalSheet<bool>(
      // GLASS-SYNC-001: nền đặc khi TẮT gương (giữ hành vi cũ).
      backgroundColor: AppSurfaceTone.modal,
      context: context,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ListTile(
            leading: Icon(Icons.add_to_home_screen_rounded, color: tool.color),
            title: const Text(
              'Đưa ra màn hình chính',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              tool.title,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            onTap: () => Navigator.of(sheetCtx).pop(true),
          ),
        ),
      ));
    if (shouldPin != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final localizedTitle = context.uiText(tool.title);
    final okMsg = context.uiText(
      'Hãy xác nhận hộp thoại để thêm lối tắt 1 chạm ra màn hình chính',
    );
    final failMsg = context.uiText(
      'Trình khởi chạy hiện tại không hỗ trợ ghim lối tắt trực tiếp',
    );
    final ok = await HomeWidgetBridge.instance.pinToolShortcut(
      toolId: tool.id,
      localizedLabel: localizedTitle,
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? okMsg : failMsg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _ToolCard extends StatefulWidget {
  final ToolItem tool;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool compact;
  final bool muted;

  const _ToolCard({
    required this.tool,
    this.onTap,
    this.onLongPress,
    this.compact = false,
    this.muted = false,
  });

  @override
  State<_ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<_ToolCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tool = widget.tool;
    final isAvailable = tool.isAvailable;
    final compact = widget.compact;
    final muted = widget.muted;

    return Opacity(
      opacity: muted ? 0.72 : 1.0,
      child: GestureDetector(
        onTapDown: isAvailable ? (_) => setState(() => _pressed = true) : null,
        onTapUp: isAvailable
            ? (_) {
                setState(() => _pressed = false);
                widget.onTap?.call();
              }
            : null,
        onTapCancel:
            isAvailable ? () => setState(() => _pressed = false) : null,
        onLongPress: isAvailable && widget.onLongPress != null
            ? () {
                setState(() => _pressed = false);
                widget.onLongPress?.call();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isAvailable
                    ? [
                        tool.color.withValues(alpha: muted ? 0.10 : 0.16),
                        tool.color.withValues(alpha: muted ? 0.03 : 0.06),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.04),
                        Colors.white.withValues(alpha: 0.02),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(compact ? 12 : 14),
              border: Border.all(
                color: isAvailable
                    ? tool.color.withValues(
                        alpha: _pressed ? 0.55 : (muted ? 0.16 : 0.24),
                      )
                    : Colors.white.withValues(alpha: 0.06),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 7 : 10,
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(compact ? 5.5 : 7),
                  decoration: BoxDecoration(
                    color: isAvailable
                        ? tool.color.withValues(alpha: muted ? 0.14 : 0.18)
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(compact ? 8 : 10),
                  ),
                  child: Icon(
                    tool.icon,
                    size: compact ? 14 : 16,
                    color: isAvailable ? tool.color : Colors.grey[600],
                  ),
                ),
                SizedBox(width: compact ? 8 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        tool.title,
                        style: TextStyle(
                          color: isAvailable ? Colors.white : Colors.grey[600],
                          fontSize: compact ? 11.5 : 12.5,
                          fontWeight:
                              compact ? FontWeight.w600 : FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAvailable ? tool.subtitle : 'Sắp có',
                        style: TextStyle(
                          color: isAvailable
                              ? tool.color.withValues(
                                  alpha: muted ? 0.70 : 0.78,
                                )
                              : AppColors.textMuted,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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
