// lib/features/curated/ui/curated_admin_screen.dart
//
// CURATED-001 — màn QUẢN TRỊ "Đề xuất từ quản trị" (ADR-0082).
//
// Owner chọn (2026-12-04): admin đăng ngay trong app — không qua Console,
// không qua code/agent. Chỉ mở được từ bảng cài đặt khi `isAdmin()` đúng;
// Firestore rules vẫn là chốt chặn thật (tài khoản thường ghi ⇒ 403).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../../youtube/services/yt_channel_resolver.dart';
import '../../youtube/services/yt_search_service.dart';
import '../models/curated_item.dart';
import '../services/curated_feed.dart';
import '../services/curated_transport.dart';
import 'curated_settings_sheet.dart';

/// Thông báo lỗi thân thiện cho admin (nguồn tiếng Việt — đi qua uiText).
String curatedErrorMessage(Object error) {
  if (error is CuratedTransportException) {
    switch (error.code) {
      case 'not-signed-in':
        return 'Cần đăng nhập Google trong app trước';
      case 'permission-denied':
        return 'Tài khoản này chưa có quyền quản trị (kiểm tra gl_config/admins và Firestore rules)';
      case 'timeout':
      case 'network':
        return 'Lỗi mạng — kiểm tra kết nối rồi thử lại';
    }
  }
  return 'Không thực hiện được — thử lại sau';
}

class CuratedAdminScreen extends StatefulWidget {
  const CuratedAdminScreen({super.key, required this.feed});
  final CuratedFeed feed;

  @override
  State<CuratedAdminScreen> createState() => _CuratedAdminScreenState();
}

class _CuratedAdminScreenState extends State<CuratedAdminScreen> {
  List<CuratedItem>? _items;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _items = null;
    });
    try {
      final items = await widget.feed.transport.fetchPublished();
      items.sort((a, b) => (b.createdAt ?? DateTime(2000))
          .compareTo(a.createdAt ?? DateTime(2000)));
      if (!mounted) return;
      setState(() => _items = items);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _items = const <CuratedItem>[];
      });
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(message)),
      backgroundColor: error ? AppColors.danger : const Color(0xFF1A237E),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _afterChange(String message) async {
    _snack(message);
    await _load();
    // Máy của admin thấy ngay; máy khác nhận ở lần cập nhật kế tiếp.
    await widget.feed.refresh();
  }

  Future<void> _pickKindAndCreate() async {
    final kind = await showAppGlassModalSheet<CuratedKind>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surfaceModal,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final k in CuratedKind.values)
                ListTile(
                  leading: Icon(curatedKindIcon(k), color: AppColors.jade),
                  title: Text(curatedKindLabel(k)),
                  onTap: () => Navigator.of(sheetContext).pop(k),
                ),
            ],
          ),
        ),
      ),
    );
    if (kind == null || !mounted) return;
    await _openEditor(kind: kind);
  }

  Future<void> _openEditor({required CuratedKind kind, CuratedItem? existing}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => _CuratedEditorScreen(
          kind: kind,
          existing: existing,
          transport: widget.feed.transport,
        ),
      ),
    );
    if (saved == true) {
      await _afterChange(existing == null ? 'Đã đăng đề xuất' : 'Đã lưu thay đổi');
    }
  }

  Future<void> _delete(CuratedItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá đề xuất này?'),
        content: Text(
          context
              .uiText('"{value0}" sẽ biến mất ở mọi máy trong lần cập nhật tới. Ai đã tự lưu vào nhóm riêng vẫn giữ bản của họ.')
              .replaceAll('{value0}', item.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.feed.transport.delete(item.id);
      if (!mounted) return;
      setState(() => _busy = false);
      await _afterChange('Đã xoá đề xuất');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(curatedErrorMessage(e), error: true);
    }
  }

  String _detail(CuratedItem item) {
    switch (item.kind) {
      case CuratedKind.webCollection:
        return '${item.links.length} link · ${item.links.map((l) => hostOf(l.url)).take(3).join(', ')}';
      case CuratedKind.ytChannel:
        return item.ytHandle.isNotEmpty ? item.ytHandle : item.ytId;
      case CuratedKind.ytPlaylist:
        return item.ytId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        title: const Text('Quản lý đề xuất'),
        actions: [
          IconButton(
            tooltip: context.uiText('Tải lại'),
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.jade,
        foregroundColor: AppColors.bgBase,
        onPressed: _busy ? null : _pickKindAndCreate,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm đề xuất'),
      ),
      body: SafeArea(
        child: items == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  children: [
                    if (_error != null)
                      _Banner(
                        icon: Icons.error_outline,
                        color: AppColors.danger,
                        text: curatedErrorMessage(_error!),
                      ),
                    if (items.isEmpty && _error == null)
                      const _Banner(
                        icon: Icons.inbox_outlined,
                        color: AppColors.textMuted,
                        text:
                            'Chưa có đề xuất nào. Bấm "Thêm đề xuất" để đăng thư mục web, kênh hoặc playlist YouTube cho mọi người.',
                      ),
                    for (final item in items)
                      Card(
                        color: AppColors.surfaceElevated,
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: item.kind == CuratedKind.webCollection &&
                                  item.emoji.isNotEmpty
                              ? Text(item.emoji,
                                  style: const TextStyle(fontSize: 24))
                              : Icon(curatedKindIcon(item.kind),
                                  color: AppColors.jade),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${context.uiText(curatedKindLabel(item.kind))} · ${_detail(item)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12.5),
                          ),
                          onTap: _busy
                              ? null
                              : () => _openEditor(
                                  kind: item.kind, existing: item),
                          trailing: IconButton(
                            tooltip: context.uiText('Xoá'),
                            onPressed: _busy ? null : () => _delete(item),
                            icon: const Icon(Icons.delete_outline,
                                color: AppColors.danger),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.uiText(text),
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 14, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Trình soạn một mục ─────────────────────────────────────────────

class _CuratedEditorScreen extends StatefulWidget {
  const _CuratedEditorScreen({
    required this.kind,
    required this.transport,
    this.existing,
  });

  final CuratedKind kind;
  final CuratedTransport transport;
  final CuratedItem? existing;

  @override
  State<_CuratedEditorScreen> createState() => _CuratedEditorScreenState();
}

class _CuratedEditorScreenState extends State<_CuratedEditorScreen> {
  late final TextEditingController _title =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _desc =
      TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _emoji =
      TextEditingController(text: widget.existing?.emoji ?? '📚');
  late final TextEditingController _links = TextEditingController(
      text: formatCuratedLinksText(widget.existing?.links ?? const []));
  late final TextEditingController _source = TextEditingController(
    text: widget.existing == null
        ? ''
        : (widget.existing!.ytHandle.isNotEmpty
            ? widget.existing!.ytHandle
            : widget.existing!.ytId),
  );

  /// Kết quả kiểm tra kênh/playlist (ID đã xác thực).
  late String _ytId = widget.existing?.ytId ?? '';
  late String _ytHandle = widget.existing?.ytHandle ?? '';
  bool _checking = false;
  bool _saving = false;
  String? _sourceError;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _emoji.dispose();
    _links.dispose();
    _source.dispose();
    super.dispose();
  }

  bool get _isWeb => widget.kind == CuratedKind.webCollection;

  Future<void> _checkSource() async {
    final input = _source.text.trim();
    if (input.isEmpty || _checking) return;
    setState(() {
      _checking = true;
      _sourceError = null;
    });
    try {
      if (widget.kind == CuratedKind.ytChannel) {
        final ch = await YtChannelResolver.instance.resolve(input);
        if (!mounted) return;
        if (ch == null) {
          setState(() => _sourceError =
              'Không tìm được kênh này — kiểm tra lại @handle hoặc link');
        } else {
          setState(() {
            _ytId = ch.id;
            _ytHandle = ch.handle ?? '';
            if (_title.text.trim().isEmpty) _title.text = ch.displayTitle;
          });
        }
      } else {
        final id = parseYtPlaylistInput(input);
        if (id == null) {
          setState(() => _sourceError =
              'Không nhận ra playlist — dán link có "list=PL…" hoặc ID playlist');
        } else {
          setState(() => _ytId = id);
          final title = await YtSearchService.instance.fetchPlaylistTitle(id);
          if (!mounted) return;
          if (title != null && _title.text.trim().isEmpty) {
            setState(() => _title.text = title);
          }
        }
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      _snack('Nhập tên hiển thị');
      return;
    }
    CuratedItem item;
    if (_isWeb) {
      final parsed = parseCuratedLinksText(_links.text);
      if (parsed.links.isEmpty) {
        _snack('Cần ít nhất một link hợp lệ (https://…)');
        return;
      }
      if (parsed.rejected.isNotEmpty) {
        final go = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Có dòng không phải link'),
            content: Text(
              '${context.uiText('Các dòng này sẽ bị bỏ qua:')}\n\n${parsed.rejected.take(5).join('\n')}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Sửa lại'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Vẫn lưu'),
              ),
            ],
          ),
        );
        if (go != true) return;
      }
      item = CuratedItem(
        id: widget.existing?.id ?? '',
        kind: widget.kind,
        title: title,
        description: _desc.text.trim(),
        emoji: _emoji.text.trim(),
        links: parsed.links,
        createdAt: widget.existing?.createdAt,
      );
    } else {
      final validId = widget.kind == CuratedKind.ytChannel
          ? isYtChannelId(_ytId)
          : isYtPlaylistId(_ytId);
      if (!validId) {
        _snack('Bấm "Kiểm tra" để xác nhận kênh/playlist trước khi lưu');
        return;
      }
      item = CuratedItem(
        id: widget.existing?.id ?? '',
        kind: widget.kind,
        title: title,
        description: _desc.text.trim(),
        ytId: _ytId,
        ytHandle: widget.kind == CuratedKind.ytChannel ? _ytHandle : '',
        createdAt: widget.existing?.createdAt,
      );
    }
    setState(() => _saving = true);
    try {
      await widget.transport.upsert(item);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(curatedErrorMessage(e));
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.uiText(message)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  InputDecoration _decoration(String label, {String? hint, String? error}) =>
      InputDecoration(
        labelText: context.uiText(label),
        hintText: hint == null ? null : context.uiText(hint),
        errorText: error == null ? null : context.uiText(error),
        errorMaxLines: 3,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      backgroundColor: AppColors.bgBase,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        title: Text(
          context
              .uiText(editing ? 'Sửa · {value0}' : 'Thêm · {value0}')
              .replaceAll('{value0}', context.uiText(curatedKindLabel(widget.kind))),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.jade,
                foregroundColor: AppColors.bgBase,
              ),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(editing ? 'Lưu' : 'Đăng'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!_isWeb) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _source,
                      onSubmitted: (_) => _checkSource(),
                      onChanged: (_) {
                        if (_sourceError != null) {
                          setState(() => _sourceError = null);
                        }
                      },
                      decoration: _decoration(
                        widget.kind == CuratedKind.ytChannel
                            ? 'Kênh: @handle hoặc link kênh'
                            : 'Playlist: link có list=… hoặc ID',
                        error: _sourceError,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 48),
                      ),
                      onPressed: _checking ? null : _checkSource,
                      child: _checking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Kiểm tra'),
                    ),
                  ),
                ],
              ),
              if (_ytId.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle,
                          color: AppColors.success, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _ytHandle.isNotEmpty ? '$_ytHandle · $_ytId' : _ytId,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
            ],
            if (_isWeb) ...[
              Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: TextField(
                      controller: _emoji,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22),
                      decoration: _decoration('Emoji'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _title,
                      decoration: _decoration('Tên hiển thị',
                          hint: 'Ví dụ: Pháp thoại tiếng Anh'),
                    ),
                  ),
                ],
              ),
            ] else
              TextField(
                controller: _title,
                decoration: _decoration('Tên hiển thị'),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _desc,
              maxLines: 3,
              decoration: _decoration('Mô tả ngắn (không bắt buộc)',
                  hint: 'Vì sao mục này hữu ích cho mọi người'),
            ),
            if (_isWeb) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _links,
                minLines: 6,
                maxLines: 14,
                keyboardType: TextInputType.multiline,
                decoration: _decoration(
                  'Danh sách link — mỗi dòng một link',
                  hint: 'Tên | https://… | ghi chú',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mỗi dòng: chỉ URL, hoặc "Tên | URL", hoặc "Tên | URL | ghi chú".',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
