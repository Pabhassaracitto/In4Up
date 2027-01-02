// PLAN-065 §14 — màn hình Mindmap hai chế độ (Map ⇄ Outline).
//
// Một cây (mind_node) hiện hai cách: Sơ đồ (mind_layout + CustomPainter
// dưới đây) và Dàn ý chữ thụt lề sửa/đọc nhanh. Chạm một nút có con để
// gập/mở nhánh ở cả hai chế độ; giữ lâu một nút ở Sơ đồ (hoặc nút ⋮ ở
// Dàn ý) để sửa nhãn, thêm nút con, xoá nút. Mở từ menu tuỳ chọn của một tài liệu
// văn bản trong thư viện Đọc (library_screen) — cây dựng từ dàn ý của
// tài liệu đó. Ảnh/âm thanh gắn vào nút và ôn tập ngay trên sơ đồ là
// bước sau (Phase 4b, trường imageRef/audioRef đã có trong model).
import 'dart:ui' show Offset, Size;

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import 'mind_edit.dart';
import 'mind_layout.dart';
import 'mind_node.dart';
import 'mind_outline.dart';

class MindMapScreen extends StatefulWidget {
  const MindMapScreen({super.key, required this.title, required this.body});

  /// Tên tài liệu — nút gốc của cây. Nội dung người dùng, giữ nguyên
  /// không dịch (quy tắc i18n của repo).
  final String title;

  /// Thân tài liệu dạng chữ để dựng dàn ý.
  final String body;

  @override
  State<MindMapScreen> createState() => _MindMapScreenState();
}

class _MindMapScreenState extends State<MindMapScreen> {
  late final MindNode _root;
  bool _outlineMode = false;
  MindLayoutKind _layoutKind = MindLayoutKind.balanced;

  @override
  void initState() {
    super.initState();
    _root = parseMindOutline(widget.title, widget.body);
  }

  void _toggleCollapsed(MindNode node) {
    if (!node.hasChildren) return;
    setState(() => node.collapsed = !node.collapsed);
  }

  // ——— Sửa cây (THƯ-59): đổi nhãn / thêm nút con / xoá nút ở cả hai
  // chế độ. Thay đổi chỉ nằm trong phiên như trạng thái gập/mở: màn
  // này dựng cây từ dàn ý của tài liệu và chưa ghi ngược lại tài liệu
  // (lớp lưu riêng, PLAN-043 Pha E).
  Future<void> _runNodeAction(MindNode node, String action) async {
    switch (action) {
      case 'edit':
        await _editNodeLabel(node);
      case 'add':
        await _addChildNode(node);
      case 'delete':
        await _confirmDeleteNode(node);
    }
  }

  Future<void> _editNodeLabel(MindNode node) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _NodeLabelDialog(initialText: node.text),
    );
    if (saved == null || !mounted) return;
    if (mindRenameNode(_root, node.id, saved)) setState(() {});
  }

  Future<void> _addChildNode(MindNode parent) async {
    final created = mindAddChildNode(_root, parent.id);
    if (created == null) return;
    setState(() {});
    await _editNodeLabel(created);
  }

  Future<void> _confirmDeleteNode(MindNode node) async {
    if (node.id == _root.id) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Xoá nút')),
        content: Text(
          dialogContext.uiText('Xoá nút này và toàn bộ nhánh con?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            child: Text(dialogContext.uiText('Xoá')),
          ),
        ],
      ),
    );
    if (confirmed == true && mindRemoveNode(_root, node.id)) {
      setState(() {});
    }
  }

  /// Sheet hành động cho một nút ở chế độ Sơ đồ (giữ lâu nút).
  Future<void> _showNodeActions(MindNode node) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(sheetContext.uiText('Sửa nhãn')),
              onTap: () => Navigator.of(sheetContext).pop('edit'),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: Text(sheetContext.uiText('Thêm nút con')),
              onTap: () => Navigator.of(sheetContext).pop('add'),
            ),
            if (node.id != _root.id)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(sheetContext.uiText('Xoá nút')),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    await _runNodeAction(node, action);
  }

  MindNode? _nodeAt(MindLayoutResult layout, Offset local) {
    for (final entry in layout.rects.entries) {
      if (entry.value.contains(local)) return _root.find(entry.key);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      appBar: AppBar(
        backgroundColor: AppColors.bgBase,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          widget.title.isEmpty
              ? context.uiText('Sơ đồ')
              : widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          PopupMenuButton<MindLayoutKind>(
            icon: const Icon(Icons.account_tree_outlined),
            tooltip: context.uiText('Kiểu bố cục'),
            onSelected: (kind) => setState(() {
              _layoutKind = kind;
              _outlineMode = false;
            }),
            itemBuilder: (menuContext) => [
              PopupMenuItem(
                value: MindLayoutKind.balanced,
                child: Text(menuContext.uiText('Hai phía')),
              ),
              PopupMenuItem(
                value: MindLayoutKind.logic,
                child: Text(menuContext.uiText('Một phía')),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _MindModeToggle(
            outlineMode: _outlineMode,
            onChanged: (outline) => setState(() => _outlineMode = outline),
          ),
          Expanded(
              child: _root.hasChildren
                  ? (_outlineMode ? _buildOutline() : _buildMap())
                  : _buildEmpty()),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.uiText('Tài liệu này chưa có dàn ý để vẽ sơ đồ'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => _addChildNode(_root),
              icon: const Icon(Icons.add),
              label: Text(context.uiText('Thêm nút con')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap() {
    final layout = layoutMindTree(_root, kind: _layoutKind);
    const padding = 48.0;
    final canvasSize = Size(
      layout.size.width + padding * 2,
      layout.size.height + padding * 2,
    );
    return InteractiveViewer(
      minScale: 0.25,
      maxScale: 3.5,
      child: SizedBox(
        width: canvasSize.width,
        height: canvasSize.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final local =
                details.localPosition - const Offset(padding, padding);
            final node = _nodeAt(layout, local);
            if (node != null) _toggleCollapsed(node);
          },
          onLongPressStart: (details) {
            final local =
                details.localPosition - const Offset(padding, padding);
            final node = _nodeAt(layout, local);
            if (node != null) _showNodeActions(node);
          },
          child: CustomPaint(
            painter: _MindMapPainter(
              root: _root,
              layout: layout,
              padding: padding,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutline() {
    final rows = visibleMindRows(_root);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        final node = row.node;
        final isRoot = row.depth == 0;
        return InkWell(
          onTap: node.hasChildren ? () => _toggleCollapsed(node) : null,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12 + row.depth * 18, 10, 12, 10),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: node.hasChildren
                      ? Icon(
                          node.collapsed
                              ? Icons.keyboard_arrow_right
                              : Icons.keyboard_arrow_down,
                          size: 20,
                          color: AppColors.accentRead,
                        )
                      : const SizedBox.shrink(),
                ),
                Expanded(
                  child: Text(
                    node.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isRoot
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontSize: isRoot ? 15 : 14,
                      fontWeight:
                          isRoot ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (node.collapsed && node.hasChildren)
                  Text(
                    '+${node.hiddenDescendantCount}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                // Nút ⋮ mở cùng sheet hành động như giữ-lâu ở Sơ đồ.
                // (PopupMenuButton trong Row này đo chiều rộng bất
                // thường ở một số bản Flutter gây tràn layout.)
                IconButton(
                  tooltip: context.uiText('Thao tác với nút'),
                  icon: const Icon(Icons.more_vert, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showNodeActions(node),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Hộp sửa nhãn tự giữ vòng đời controller: huỷ trong dispose() của
/// chính dialog để TextField còn nằm trong cây lúc route đóng (hoạt
/// hình thoát) không dùng phải controller đã huỷ.
class _NodeLabelDialog extends StatefulWidget {
  const _NodeLabelDialog({required this.initialText});

  final String initialText;

  @override
  State<_NodeLabelDialog> createState() => _NodeLabelDialogState();
}

class _NodeLabelDialogState extends State<_NodeLabelDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.uiText('Sửa nhãn')),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: context.uiText('Nhãn của nút'),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.uiText('Huỷ')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(context.uiText('Lưu')),
        ),
      ],
    );
  }
}

/// Thanh chuyển hai chế độ Sơ đồ ⇄ Dàn ý (vùng chạm ≥ 40dp).
class _MindModeToggle extends StatelessWidget {
  const _MindModeToggle({required this.outlineMode, required this.onChanged});

  final bool outlineMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          children: [
            _chip(context, label: 'Sơ đồ', selected: !outlineMode, onTap: () => onChanged(false)),
            _chip(context, label: 'Dàn ý', selected: outlineMode, onTap: () => onChanged(true)),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: selected
              ? BoxDecoration(
                  color: AppColors.accentRead.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(12),
                )
              : null,
          child: Text(
            context.uiText(label),
            style: TextStyle(
              color: selected ? AppColors.textPrimary : AppColors.textMuted,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// Màu theo cấp lồng (iOS/HIG trong app_colors) — gốc là accent của tab Đọc.
const List<Color> _kMindDepthColors = [
  AppColors.accentRead,
  AppColors.jade,
  AppColors.gold,
  AppColors.categoryGrammar,
  AppColors.accentRemember,
];

Color _depthColor(int depth) =>
    _kMindDepthColors[depth % _kMindDepthColors.length];

class _MindMapPainter extends CustomPainter {
  _MindMapPainter({
    required this.root,
    required this.layout,
    required this.padding,
  });

  final MindNode root;
  final MindLayoutResult layout;
  final double padding;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(padding, padding);
    _drawEdges(canvas, root, 0);
    _drawNodes(canvas, root, 0);
    canvas.restore();
  }

  void _drawEdges(Canvas canvas, MindNode node, int depth) {
    final parentRect = layout.rects[node.id];
    if (parentRect == null) return;
    for (final child in visibleMindChildren(node)) {
      final childRect = layout.rects[child.id];
      if (childRect != null) {
        final paint = Paint()
          ..color = _depthColor(depth + 1).withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = depth == 0 ? 3 : 2;
        final from = childRect.center.dx >= parentRect.center.dx
            ? parentRect.centerRight
            : parentRect.centerLeft;
        final to = childRect.center.dx >= parentRect.center.dx
            ? childRect.centerLeft
            : childRect.centerRight;
        final bend = (to.dx - from.dx).abs() * 0.45;
        final path = Path()
          ..moveTo(from.dx, from.dy)
          ..cubicTo(
            from.dx + (to.dx >= from.dx ? bend : -bend),
            from.dy,
            to.dx + (to.dx >= from.dx ? -bend : bend),
            to.dy,
            to.dx,
            to.dy,
          );
        canvas.drawPath(path, paint);
      }
      _drawEdges(canvas, child, depth + 1);
    }
  }

  void _drawNodes(Canvas canvas, MindNode node, int depth) {
    final rect = layout.rects[node.id];
    if (rect == null) return;
    final isRoot = depth == 0;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    final fill = Paint()
      ..color = isRoot ? _depthColor(0) : AppColors.surfaceElevated
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fill);
    final border = Paint()
      ..color = _depthColor(depth).withValues(alpha: isRoot ? 0 : 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    if (!isRoot) canvas.drawRRect(rrect, border);

    final label = node.collapsed && node.hasChildren
        ? '${node.text} (+${node.hiddenDescendantCount})'
        : node.text;
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: isRoot ? AppColors.ivory : AppColors.textPrimary,
          fontSize: isRoot ? 15 : 13,
          fontWeight: isRoot ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: rect.width - 20);
    tp.paint(canvas, Offset(rect.left + 10, rect.center.dy - tp.height / 2));
    tp.dispose();

    for (final child in visibleMindChildren(node)) {
      _drawNodes(canvas, child, depth + 1);
    }
  }

  @override
  bool shouldRepaint(_MindMapPainter oldDelegate) =>
      oldDelegate.root != root ||
      oldDelegate.layout != layout ||
      oldDelegate.padding != padding;
}
