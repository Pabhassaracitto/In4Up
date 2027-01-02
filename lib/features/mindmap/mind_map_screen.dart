// PLAN-065 §14 — màn hình Mindmap hai chế độ (Map ⇄ Outline).
//
// Một cây (mind_node) hiện hai cách: Sơ đồ (mind_layout + CustomPainter
// dưới đây) và Dàn ý chữ thụt lề sửa/đọc nhanh. Chạm một nút có con để
// gập/mở nhánh ở cả hai chế độ; giữ lâu một nút ở Sơ đồ (hoặc nút ⋮ ở
// Dàn ý) để sửa nhãn, thêm nút con, xoá nút. Mở từ menu tuỳ chọn của một tài liệu
// văn bản trong thư viện Đọc (library_screen) — cây dựng từ dàn ý của
// tài liệu đó.
//
// Phase 4b (S1) — gắn ảnh + âm thanh vào nút:
//  * Ảnh: chọn qua seam file_picker chung (mind_media_picker) → imageRef;
//    nút hiện thumbnail nhỏ ở cả Map (painter vẽ từ cache ui.Image) lẫn
//    Outline (Image.file); chạm thumbnail mở xem toàn màn hình (dialog +
//    InteractiveViewer, cùng khuôn openOcrPageSource).
//  * Âm thanh: chọn file qua seam chung → audioRef; nút có biểu tượng loa,
//    chạm = nghe ngay trên nút (mind_node_audio), đang phát đổi icon
//    (pause), chạm lại dừng. Tệp mất/hỏng ⇒ báo lỗi nhẹ, không crash.
//  * Không đụng engine/Rust (S5); round-trip ref qua JSON + dàn ý (@img/
//    @aud — xem mind_outline.dart).
//
// Phase 4b (S2) — ôn tập (SM-2/Anki) ngay trên nút:
//  * Nút gắn `WordEntry.id` qua `@word`/JSON `wid` (khoá sẵn có, không
//    identity mới); nền/viền đổi theo trạng thái nhớ bằng token AppColors.
//  * Chế độ «Ôn tập» (tự ẩn khi không có nút gắn mục học): chạm nút đã
//    gắn ⇒ lật mặt chữ/mặt nghĩa rồi chấm Lại/Khó/Tốt/Dễ qua
//    `VocabularyProvider.reviewWordSkill` (không scheduler mới); màu cập
//    nhật ngay trong phiên.
//  * Nút chưa gắn mục học giữ nguyên gập/mở nhánh và sheet giữ lâu.
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size, decodeImageFromList;

import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../../models/word_entry.dart';
import 'mind_edit.dart';
import 'mind_layout.dart';
import 'mind_media_picker.dart';
import 'mind_node.dart';
import 'mind_node_audio.dart';
import 'mind_outline.dart';
import 'mind_word_review.dart';

class MindMapScreen extends StatefulWidget {
  const MindMapScreen({
    super.key,
    required this.title,
    required this.body,
    this.audioPort,
    this.wordReviewPort,
  });

  /// Tên tài liệu — nút gốc của cây. Nội dung người dùng, giữ nguyên
  /// không dịch (quy tắc i18n của repo).
  final String title;

  /// Thân tài liệu dạng chữ để dựng dàn ý.
  final String body;

  /// Player âm thanh cho clip gắn nút (Phase 4b). Chỉ dùng để test
  /// bắn fake player; null (mặc định) = just_audio thật.
  final MindNodeAudioPort? audioPort;

  /// Lớp nối WordEntry (Phase 4b S2). Chỉ dùng để test bắn fake
  /// WordEntry; null (mặc định) = VocabularyBridge/VocabularyProvider thật.
  final MindWordReviewPort? wordReviewPort;

  @override
  State<MindMapScreen> createState() => _MindMapScreenState();
}

class _MindMapScreenState extends State<MindMapScreen> {
  late final MindNode _root;
  bool _outlineMode = false;
  bool _reviewMode = false;
  MindLayoutKind _layoutKind = MindLayoutKind.balanced;

  /// Lớp nối WordEntry sẵn có (mặc định) hoặc fake cho widget test.
  late final MindWordReviewPort _wordPort;

  /// Player cho clip âm thanh gắn vào nút (Phase 4b). dispose trong
  /// dispose() của state để ngắt subscription + giải phóng player.
  /// [MindMapScreen.audioPort] cho test bắn fake player; null = thật.
  late final MindNodeAudioController _audio;

  /// Cache ảnh đã nạp (ui.Image) theo imageRef — painter Map vẽ thumbnail
  /// từ cache này. Ảnh mất/hỏng không vào cache (painter vẽ badge
  /// placeholder).
  final Map<String, ui.Image> _nodeImages = <String, ui.Image>{};

  @override
  void initState() {
    super.initState();
    _root = parseMindOutline(widget.title, widget.body);
    _audio = MindNodeAudioController(port: widget.audioPort);
    _wordPort = widget.wordReviewPort ?? VocabularyMindWordReviewPort();
    // UI đổi icon loa khi trạng thái phát thay đổi (kể cả tự dừng).
    _audio.addListener(_onAudioChanged);
    // Đổi điểm từ nơi khác ⇒ màu nút cập nhật ngay trong phiên.
    _wordPort.changes?.addListener(_onWordReviewChanged);
    // Nạp ảnh đã gắn (nếu dàn ý chứa @img) để thumbnail hiện ngay.
    _preloadNodeImages();
  }

  void _onAudioChanged() {
    if (mounted) setState(() {});
  }

  void _onWordReviewChanged() {
    if (!mounted) return;
    if (!_canReview) _reviewMode = false;
    setState(() {});
  }

  @override
  void dispose() {
    _wordPort.changes?.removeListener(_onWordReviewChanged);
    _audio.removeListener(_onAudioChanged);
    _audio.dispose();
    super.dispose();
  }

  /// Nạp ui.Image cho các nút có imageRef (trần 32 ảnh để khỏi quá tải
  /// memory trên cây lớn). Ảnh mất/hỏng bị bỏ qua — painter vẽ badge.
  Future<void> _preloadNodeImages() async {
    final refs = <String>[];
    void walk(MindNode n) {
      if (n.imageRef != null && !_nodeImages.containsKey(n.imageRef)) {
        refs.add(n.imageRef!);
      }
      n.children.forEach(walk);
    }

    walk(_root);
    for (final ref in refs.take(32)) {
      try {
        final bytes = await File(ref).readAsBytes();
        final img = await decodeImageFromList(bytes);
        if (mounted) setState(() => _nodeImages[ref] = img);
      } catch (_) {
        // Ảnh mất/hỏng ⇒ không lưu, painter vẽ badge placeholder.
      }
    }
    if (refs.length > 32 && mounted) {
      setState(() {});
    }
  }

  void _toggleCollapsed(MindNode node) {
    if (!node.hasChildren) return;
    setState(() => node.collapsed = !node.collapsed);
  }

  // ——— Phase 4b S2: nối WordEntry theo đúng khoá `WordEntry.id`.
  /// Mục học của nút; null nếu chưa gắn hoặc mục đã không còn ⇒ nút
  /// hiển thị/hành xử như cũ.
  WordEntry? _linkedEntry(MindNode node) =>
      node.hasWordLink ? _wordPort.entryFor(node.wordId!.trim()) : null;

  /// Bảng màu nền/viền theo trạng thái nhớ cho MỌI nút đã gắn mục học.
  Map<String, MindReviewTokens> _reviewTokens() {
    final out = <String, MindReviewTokens>{};
    void walk(MindNode n) {
      final tokens = mindReviewTokensForEntry(_linkedEntry(n));
      if (tokens != null) out[n.id] = tokens;
      for (final c in n.children) {
        walk(c);
      }
    }

    walk(_root);
    return out;
  }

  /// Chỉ hiện chế độ «Ôn tập» khi có ít nhất một nút gắn được mục học
  /// thật (INV số 2: không nút bấm chết).
  bool _hasReviewableNodes() {
    var found = false;
    void walk(MindNode n) {
      if (found) return;
      if (_linkedEntry(n) != null) {
        found = true;
        return;
      }
      for (final c in n.children) {
        walk(c);
      }
    }

    walk(_root);
    return found;
  }

  bool get _canReview => _wordPort.isAvailable && _hasReviewableNodes();

  /// Gắn mục học sẵn có vào nút theo `WordEntry.id` (chọn từ gợi ý
  /// khớp nhãn nút — không tự tạo từ mới).
  Future<void> _linkWord(MindNode node) async {
    final candidates = _wordPort.candidatesFor(node.text);
    if (!mounted) return;
    if (candidates.isEmpty) {
      _showLightError(context.uiText('Không tìm thấy mục học phù hợp'));
      return;
    }
    final selectedId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Gắn từ vựng')),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: candidates.length,
            itemBuilder: (ctx, index) {
              final entry = candidates[index];
              return ListTile(
                title: material.Text(entry.word),
                subtitle: entry.meaning.trim().isEmpty
                    ? null
                    : material.Text(entry.meaning),
                onTap: () => Navigator.of(ctx).pop(entry.id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.uiText('Huỷ')),
          ),
        ],
      ),
    );
    if (selectedId == null || !mounted) return;
    setState(() => node.attachWord(selectedId));
  }

  void _unlinkWord(MindNode node) {
    setState(() {
      node.detachWord();
      if (!_canReview) _reviewMode = false;
    });
  }

  /// Chạm nút đã gắn ở chế độ ôn tập: lật mặt chữ → mặt nghĩa rồi chấm
  /// điểm qua scheduler sẵn có; màu nút cập nhật ngay sau khi chấm.
  Future<void> _openNodeReview(MindNode node) async {
    final entry = _linkedEntry(node);
    if (entry == null || !mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceModal,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: MindNodeReviewCard(
            entry: entry,
            onRate: (rating) {
              final id = node.wordId?.trim();
              if (id == null || id.isEmpty) return;
              _wordPort.review(id, rating);
              if (mounted) setState(() {});
              Navigator.of(sheetContext).pop();
            },
          ),
        ),
      ),
    );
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
      case 'image-attach':
        await _attachImage(node);
      case 'image-remove':
        _removeImage(node);
      case 'audio-attach':
        await _attachAudio(node);
      case 'audio-remove':
        await _removeAudio(node);
      case 'word-attach':
        await _linkWord(node);
      case 'word-remove':
        _unlinkWord(node);
    }
  }

  /// Gắn ảnh: chọn qua seam chung → imageRef vào nút + nạp thumbnail.
  Future<void> _attachImage(MindNode node) async {
    final ref = await MindMediaPicker.pickImage();
    if (!mounted || ref == null || ref.isEmpty) return;
    setState(() => node.attachImage(ref));
    _preloadNodeImages();
  }

  /// Gắn âm thanh: chọn file qua seam chung → audioRef vào nút.
  Future<void> _attachAudio(MindNode node) async {
    final ref = await MindMediaPicker.pickAudio();
    if (!mounted || ref == null || ref.isEmpty) return;
    setState(() => node.attachAudio(ref));
  }

  /// Bỏ ảnh đã gắn + dưới cache (nếu đang xem thì đóng tự động).
  void _removeImage(MindNode node) {
    setState(() {
      final old = node.imageRef;
      node.detachImage();
      if (old != null) _nodeImages.remove(old);
    });
  }

  /// Bỏ âm thanh đã gắn; dừng nếu đang phát clip của nút này.
  Future<void> _removeAudio(MindNode node) async {
    final old = node.audioRef;
    setState(() => node.detachAudio());
    if (old != null && _audio.activeRef == old) {
      await _audio.stop();
    }
  }

  /// Chạm thumbnail (Map/Outline) → mở xem ảnh toàn màn hình. Tệp mất
  /// ⇒ báo lỗi nhẹ, không crash, không mở dialog.
  Future<void> _openImage(MindNode node) async {
    final ref = node.imageRef;
    if (ref == null || ref.isEmpty) return;
    if (!File(ref).existsSync()) {
      _showLightError(context.uiText('Không mở được tệp ảnh'));
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(child: Image.file(File(ref))),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(ctx.uiText('Đóng')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Chạm biểu tượng loa (Map/Outline): đang phát nút này thì dừng,
  /// ngược lại phát. Tệp mất/hỏng ⇒ báo lỗi nhẹ, không crash.
  Future<void> _toggleNodeAudio(MindNode node) async {
    final ref = node.audioRef;
    if (ref == null || ref.isEmpty) return;
    if (_audio.activeRef == ref && _audio.isPlaying) {
      await _audio.stop();
      return;
    }
    final ok = await _audio.play(ref);
    if (!ok) {
      _showLightError(context.uiText('Không mở được tệp âm thanh'));
    }
  }

  /// Báo lỗi nhẹ (SnackBar) — không crash, không trạng thái chết.
  void _showLightError(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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

  /// Sheet hành động cho một nút ở chế độ Sơ đồ (giữ lâu nút) — cũng
  /// là nguồn gắn/bỏ ảnh + âm thanh (Phase 4b).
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
            // Phase 4b — ảnh: gắn hoặc bỏ (nút có ảnh hiện «Bỏ ảnh»).
            if (node.imageRef == null)
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(sheetContext.uiText('Gắn ảnh')),
                onTap: () => Navigator.of(sheetContext).pop('image-attach'),
              )
            else
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(sheetContext.uiText('Bỏ ảnh')),
                onTap: () => Navigator.of(sheetContext).pop('image-remove'),
              ),
            // Phase 4b — âm thanh: gắn hoặc bỏ.
            if (node.audioRef == null)
              ListTile(
                leading: const Icon(Icons.volume_up_outlined),
                title: Text(sheetContext.uiText('Gắn âm thanh')),
                onTap: () => Navigator.of(sheetContext).pop('audio-attach'),
              )
            else
              ListTile(
                leading: const Icon(Icons.volume_up_outlined),
                title: Text(sheetContext.uiText('Bỏ âm thanh')),
                onTap: () => Navigator.of(sheetContext).pop('audio-remove'),
              ),
            // Phase 4b S2 — gắn/bỏ mục học sẵn có (kho tự ẩn khi kho
            // từ vựng chưa sẵn sàng: không hiện tile chết, INV số 2).
            if (_wordPort.isAvailable)
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(sheetContext.uiText(
                  node.hasWordLink ? 'Bỏ gắn từ vựng' : 'Gắn từ vựng',
                )),
                onTap: () => Navigator.of(sheetContext).pop(
                  node.hasWordLink ? 'word-remove' : 'word-attach',
                ),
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

  /// Trục hit-test của thumbnail ảnh trên nút (Map) — cùng tọa độ với
  /// vùng _MindMapPainter vẽ thumbnail (top-right). expandBy trong
  /// onTapUp để vùng chạm rộng hơn visual.
  Rect? _thumbnailHitRect(MindNode node, MindLayoutResult layout) {
    final rect = layout.rects[node.id];
    if (rect == null || node.imageRef == null) return null;
    return Rect.fromLTWH(rect.right - 24, rect.top + 4, 20, 20);
  }

  /// Trục hit-test của biểu tượng loa trên nút (Map) — top-left.
  Rect? _speakerHitRect(MindNode node, MindLayoutResult layout) {
    final rect = layout.rects[node.id];
    if (rect == null || node.audioRef == null) return null;
    return Rect.fromLTWH(rect.left + 4, rect.top + 4, 20, 20);
  }

  /// Trục hit-test giãn ra theo 4 phía (vùng chạm rộng hơn visual 20x20).
  Rect _hitMargin(Rect rect, double margin) => Rect.fromLTWH(
        rect.left - margin,
        rect.top - margin,
        rect.width + margin * 2,
        rect.height + margin * 2,
      );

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
            reviewMode: _reviewMode,
            canReview: _canReview,
            onChanged: (outline) => setState(() {
              // Map/Dàn ý là layout; giữ chế độ ôn tập để review hoạt động
              // trên cả hai cách hiển thị cùng một cây.
              _outlineMode = outline;
            }),
            onReviewChanged: () => setState(() {
              _reviewMode = !_reviewMode;
            }),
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
    final reviewTokens = _reviewTokens();
    const padding = 48.0;
    final canvasSize = Size(
      layout.size.width + padding * 2,
      layout.size.height + padding * 2,
    );
    return InteractiveViewer(
      minScale: 0.25,
      maxScale: 3.5,
      // Canvas có thể lớn hơn viewport; không ép nó về kích thước viewport.
      constrained: false,
      child: SizedBox(
        width: canvasSize.width,
        height: canvasSize.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final local =
                details.localPosition - const Offset(padding, padding);
            final node = _nodeAt(layout, local);
            if (node == null) return;
            // Phase 4b: chạm thumbnail ⇒ mở ảnh; chạm loa ⇒ phát/
            // dừng; chế độ ôn tập + nút đã gắn ⇒ lật/chấm điểm;
            // mọi trường hợp khác ⇒ gập/mở nhánh (khuôn cũ).
            final thumb = _thumbnailHitRect(node, layout);
            if (thumb != null && _hitMargin(thumb, 6).contains(local)) {
              _openImage(node);
              return;
            }
            final speaker = _speakerHitRect(node, layout);
            if (speaker != null && _hitMargin(speaker, 6).contains(local)) {
              _toggleNodeAudio(node);
              return;
            }
            if (_reviewMode && _linkedEntry(node) != null) {
              _openNodeReview(node);
              return;
            }
            _toggleCollapsed(node);
          },
          onLongPressStart: (details) {
            final local =
                details.localPosition - const Offset(padding, padding);
            final node = _nodeAt(layout, local);
            if (node != null) _showNodeActions(node);
          },
          child: CustomPaint(
            key: const Key('mind-map-canvas'),
            // Không có child thì CustomPaint mặc định Size.zero; đặt đúng
            // canvas để GestureDetector có vùng hit-test bao lấy toàn bộ nút.
            size: canvasSize,
            painter: _MindMapPainter(
              root: _root,
              layout: layout,
              padding: padding,
              images: _nodeImages,
              activeAudioRef: _audio.activeRef,
              isPlaying: _audio.isPlaying,
              reviewTokens: reviewTokens,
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
        // Phase 4b S2: nút gắn mục học tô nền/viền theo trạng thái nhớ
        // bằng cùng token với Map painter; nút chưa gắn giữ nguyên.
        final linkedEntry = _linkedEntry(node);
        final tokens = mindReviewTokensForEntry(linkedEntry);
        final reviewTap = _reviewMode && linkedEntry != null;
        return InkWell(
          onTap: reviewTap || node.hasChildren
              ? () {
                  if (reviewTap) {
                    _openNodeReview(node);
                  } else {
                    _toggleCollapsed(node);
                  }
                }
              : null,
          child: Container(
            decoration: tokens == null
                ? null
                : BoxDecoration(
                    color: tokens.fill,
                    border: Border(
                      left: BorderSide(color: tokens.border, width: 3),
                    ),
                  ),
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
                if (tokens != null) ...[
                  const SizedBox(width: 6),
                  MindNodeReviewBadge(tokens: tokens),
                ],
                if (node.collapsed && node.hasChildren)
                  Text(
                    '+${node.hiddenDescendantCount}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                // Phase 4b — thumbnail ảnh (chạm mở xem toàn màn hình).
                if (node.imageRef != null) _buildOutlineThumb(node),
                // Phase 4b — biểu tượng loa (chạm phát/dừng). Đang phát
                // đổi icon + màu accentListen.
                if (node.audioRef != null)
                  IconButton(
                    tooltip: context.uiText('Phát hoặc dừng'),
                    icon: Icon(
                      _audio.activeRef == node.audioRef && _audio.isPlaying
                          ? Icons.pause
                          : Icons.volume_up,
                      size: 24,
                      color: _audio.activeRef == node.audioRef &&
                              _audio.isPlaying
                          ? AppColors.accentListen
                          : AppColors.textSecondary,
                    ),
                    onPressed: () => _toggleNodeAudio(node),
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
          ),
        );
      },
    );
  }

  /// Thumbnail ảnh trong hàng Outline (Phase 4b): vùng chạm 44x44
  /// (HitTestBehavior.opaque), visual 28x28. Tệp mất/hỏng ⇒ icon
  /// broken_image (kiểm tra existsSync trước — Image.file không trigger
  /// errorBuilder đáng tin trong test), không crash. Chạm ⇒ mở xem
  /// toàn màn hình.
  Widget _buildOutlineThumb(MindNode node) {
    final ref = node.imageRef!;
    final file = File(ref);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openImage(node),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 28,
              height: 28,
              child: file.existsSync()
                  ? Image.file(
                      file,
                      fit: BoxFit.cover,
                    )
                  : Icon(
                      Icons.broken_image,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
            ),
          ),
        ),
      ),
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

/// Thanh chọn layout Sơ đồ ⇄ Dàn ý và bật/tắt Ôn tập độc lập (+ Ôn tập khi
/// có nút gắn mục học, vùng chạm ≥ 44dp). Nhờ tách hai trạng thái, review
/// vẫn hoạt động sau khi người dùng đổi sang Dàn ý. «Ôn tập» tự ẩn khi không
/// có mục học để ôn (INV số 2).
class _MindModeToggle extends StatelessWidget {
  const _MindModeToggle({
    required this.outlineMode,
    required this.reviewMode,
    required this.canReview,
    required this.onChanged,
    required this.onReviewChanged,
  });

  final bool outlineMode;
  final bool reviewMode;
  final bool canReview;
  final ValueChanged<bool> onChanged;
  final VoidCallback onReviewChanged;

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
            if (canReview)
              _chip(context, label: 'Ôn tập', selected: reviewMode, onTap: onReviewChanged),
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
    required this.images,
    required this.activeAudioRef,
    required this.isPlaying,
    required this.reviewTokens,
  });

  final MindNode root;
  final MindLayoutResult layout;
  final double padding;

  /// Cache ảnh đã nạp (imageRef → ui.Image) để vẽ thumbnail nhỏ trên nút
  /// (Phase 4b). Ảnh chưa nạp/mất ⇒ vẽ badge placeholder.
  final Map<String, ui.Image> images;

  /// Ref âm thanh đang phát + trạng thái — để đổi icon loa (pause ⇄
  /// volume_up) trên nút có audioRef (Phase 4b).
  final String? activeAudioRef;
  final bool isPlaying;

  /// Trạng thái nhớ theo node id (Phase 4b S2). Null với node chưa gắn
  /// ⇒ giữ nguyên màu nền/viền cũ của cây.
  final Map<String, MindReviewTokens> reviewTokens;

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
    final review = reviewTokens[node.id];
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    final fill = Paint()
      ..color = review?.fill ??
          (isRoot ? _depthColor(0) : AppColors.surfaceElevated)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fill);
    final border = Paint()
      ..color = review?.border ??
          _depthColor(depth).withValues(alpha: isRoot ? 0 : 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = review == null ? 1.4 : 2;
    if (!isRoot || review != null) canvas.drawRRect(rrect, border);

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

    // Phase 4b — badge ảnh (top-right) + loa (top-left) trên nút.
    if (node.imageRef != null) {
      _drawThumbnail(canvas, rect, images[node.imageRef]);
    }
    if (node.audioRef != null) {
      _drawSpeaker(
        canvas,
        rect,
        playing: node.audioRef == activeAudioRef && isPlaying,
      );
    }

    for (final child in visibleMindChildren(node)) {
      _drawNodes(canvas, child, depth + 1);
    }
  }

  /// Vẽ thumbnail nhỏ (20x20, top-right) — cùng tọa độ với
  /// _thumbnailHitRect. Ảnh có sẵn ⇒ drawImage (clip bo góc); mất/hỏng ⇒
  /// badge placeholder + icon ảnh (vẽ hình học, không phụ IconPainter).
  void _drawThumbnail(Canvas canvas, Rect rect, ui.Image? image) {
    final thumb = Rect.fromLTWH(rect.right - 24, rect.top + 4, 20, 20);
    final rrect = RRect.fromRectAndRadius(thumb, const Radius.circular(5));
    canvas.save();
    canvas.clipRRect(rrect);
    if (image != null) {
      canvas.drawImage(image, thumb.topLeft, Paint());
    } else {
      canvas.drawRRect(
        rrect,
        Paint()..color = AppColors.surfaceModal,
      );
      _drawImageIcon(canvas, thumb, AppColors.textMuted);
    }
    canvas.restore();
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.borderSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  /// Vẽ icon ảnh (hình chữ nhật + chấm tròn) vào vùng [box] — vẽ hình
  /// học thuần, không dùng IconPainter (không có trong dart:ui bản này).
  void _drawImageIcon(Canvas canvas, Rect box, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    // Khung ảnh.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(box.left + 4, box.top + 4, 12, 9),
        const Radius.circular(1.5),
      ),
      paint,
    );
    // Chấm tròn (mặt trời).
    canvas.drawCircle(
      Offset(box.left + 6.5, box.top + 6.5),
      1.4,
      Paint()..color = color,
    );
  }

  /// Vẽ biểu tượng loa (20x20, top-left) — cùng tọa độ với
  /// _speakerHitRect. Đang phát ⇒ hình pause (hai thanh); ngừng ⇒
  /// loa + sóng (vẽ hình học, không dùng IconPainter).
  void _drawSpeaker(Canvas canvas, Rect rect, {required bool playing}) {
    final box = Rect.fromLTWH(rect.left + 4, rect.top + 4, 20, 20);
    final color = playing ? AppColors.accentListen : AppColors.ivory;
    final paint = Paint()..color = color;
    if (playing) {
      // Pause: hai thanh đứng.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(box.left + 4, box.top + 4, 3.5, 12),
          const Radius.circular(1),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(box.left + 9.5, box.top + 4, 3.5, 12),
          const Radius.circular(1),
        ),
        paint,
      );
    } else {
      // Volume: thân loa (hình thang) + 2 sóng.
      var path = Path()
        ..moveTo(box.left + 4, box.top + 7)
        ..lineTo(box.left + 7, box.top + 7)
        ..lineTo(box.left + 9, box.top + 4)
        ..lineTo(box.left + 9, box.top + 16)
        ..lineTo(box.left + 7, box.top + 13)
        ..lineTo(box.left + 4, box.top + 13)
        ..close();
      canvas.drawPath(path, paint);
      var wave = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawArc(
        Rect.fromLTWH(box.left + 9, box.top + 5, 4, 6),
        -0.9,
        1.4,
        false,
        wave,
      );
      canvas.drawArc(
        Rect.fromLTWH(box.left + 11, box.top + 3, 6, 10),
        -0.8,
        1.2,
        false,
        wave,
      );
    }
  }

  @override
  bool shouldRepaint(_MindMapPainter oldDelegate) =>
      oldDelegate.root != root ||
      oldDelegate.layout != layout ||
      oldDelegate.padding != padding ||
      oldDelegate.images != images ||
      oldDelegate.activeAudioRef != activeAudioRef ||
      oldDelegate.isPlaying != isPlaying ||
      oldDelegate.reviewTokens != reviewTokens;
}
