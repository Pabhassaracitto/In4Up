import 'package:in4up/core/background/background_task_center.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../models/dict_info.dart';
import '../services/dict_device_channel.dart';
import '../services/dict_import_service.dart';
import '../services/dict_list_order.dart';
import '../services/dict_storage_size.dart';
import '../services/dictionary_service.dart';
import 'dict_pack_screen.dart';
import 'dict_source_original.dart';
import '../../../core/theme/tab_palette.dart';
/// Màn hình quản lý từ điển đã import (I4U18-DICT-001):
/// - Import THƯ MỤC hoặc NHIỀU FILE (set .mdx + .mdd + .css/asset).
/// - Hai chế độ rõ: **Liên kết** (index, không copy dữ liệu lớn) và
///   **Sao chép vào app** (ổn định lâu dài).
/// - Card hiện chế độ + badge thiếu file phụ (vẫn tra được ở chế độ giảm cấp).
class DictManagerScreen extends StatefulWidget {
  const DictManagerScreen({super.key, this.initialTab = 0})
      : assert(initialTab == 0 || initialTab == 1);

  /// 0 = bộ đã cài, 1 = tải & cài. Màn tra từ mở tab 1 khi người dùng chưa
  /// có bộ nào; mọi lối vào khác mặc định tab 0.
  final int initialTab;

  @override
  State<DictManagerScreen> createState() => _DictManagerScreenState();
}

class _DictManagerScreenState extends State<DictManagerScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<DictInfo> _dicts = [];
  late final TabController _tabs;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _tabs = TabController(
      length: 2,
      initialIndex: widget.initialTab,
      vsync: this,
    )..addListener(() {
        if (mounted && _tabIndex != _tabs.index) {
          setState(() => _tabIndex = _tabs.index);
        }
      });
    _loadDicts();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_tabs.index == index) return;
    _tabs.animateTo(index);
  }

  Future<void> _loadDicts() async {
    try {
      // Bản gốc/DB của một bộ kẹt I/O không được giữ màn hình quay vô hạn.
      await DictionaryService.instance
          .ensureInitialized()
          .timeout(const Duration(seconds: 10));
      // Cập nhật trạng thái nguồn của từ điển LINK (user có thể đã xoá/di
      // chuyển thư mục gốc) — vẫn giữ entry vì index SQLite còn tra được.
      final refreshed = await DictionaryService.instance
          .refreshLinkedSources()
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      setState(() {
        _dicts = refreshed;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dicts = DictionaryService.instance.dictionaries;
        _isLoading = false;
      });
    }
  }

  /// Hỏi chế độ dùng từ điển — BẮT BUỘC user chọn rõ trước mỗi lần import.
  /// Trả null khi user bỏ qua.
  Future<DictStorageMode?> _askStorageMode() {
    return showDialog<DictStorageMode>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppSurfaceTone.modal,
          title: Text(
            ctx.uiText('Chọn cách dùng từ điển'),
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ModeOption(
                icon: Icons.link,
                title: ctx.uiText('Liên kết thư mục (khuyến nghị)'),
                subtitle: ctx.uiText(
                  'Không sao chép bộ nguồn. Ứng dụng vẫn tạo cơ sở dữ liệu chứa mục từ và nội dung, có thể tốn nhiều dung lượng.',
                ),
                onTap: () => Navigator.pop(ctx, DictStorageMode.linked),
              ),
              const SizedBox(height: 8),
              _ModeOption(
                icon: Icons.save_alt,
                title: ctx.uiText('Sao chép vào app'),
                subtitle: ctx.uiText(
                  'Sao chép mdx + mdd + css vào bộ nhớ app để dùng ổn định '
                  'khi di chuyển hoặc xoá nguồn. Bản gốc vẫn được giữ nguyên; '
                  'app có thêm một bản sao nên tốn thêm dung lượng tương ứng.',
                ),
                onTap: () => Navigator.pop(ctx, DictStorageMode.imported),
              ),
              const SizedBox(height: 8),
              Text(
                ctx.uiText('Nhập lại bằng chế độ sao chép giữ bản cũ và cần thêm dung lượng trống.'),
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.uiText('Huỷ')),
            ),
          ],
        );
      },
    );
  }

  String _modeLabel(BuildContext context, DictStorageMode mode) =>
      mode == DictStorageMode.linked
          ? context.uiText('Liên kết')
          : context.uiText('Trong app');

  Future<void> _import({required bool folder}) async {
    final mode = await _askStorageMode();
    if (mode == null || !mounted) return;

    // BG-TASK-001 — import chạy NỀN qua BackgroundTaskCenter thay vì dialog
    // chặn: chip nhỏ trong shell báo tiến độ, người dùng điều hướng tự do;
    // xong/thất bại có snackbar + danh sách từ điển tự nạp lại.
    DictImportOutcome? outcome;
    final task = await BackgroundTaskCenter.instance.run(
      title: 'Đang nhập từ điển…',
      job: (handle) async {
        handle.update(progress: 0.0, message: 'Đang chọn nguồn…');
        final result = folder
            ? await DictImportService.pickFolderAndImport(
                mode,
                onProgress: (p, m) => handle.update(progress: p, message: m),
              )
            : await DictImportService.pickFilesAndImport(
                mode,
                onProgress: (p, m) => handle.update(progress: p, message: m),
              );
        outcome = result;
        return null;
      },
    );
    await _loadDicts();
    if (!mounted) return;
    _showImportOutcome(context, outcome, mode, folder);
  }

  /// Báo kết quả import qua snackbar (BG-TASK-001: tách khỏi dialog chặn —
  /// giờ gọi được cả khi task chạy nền vừa kết thúc).
  void _showImportOutcome(
    BuildContext context,
    DictImportOutcome? outcome,
    DictStorageMode mode,
    bool folder,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    final modeText = _modeLabel(context, mode);
    if (outcome == null) return;
    if (outcome.isSuccess) {
      final names = outcome.imported.map((d) => d.name).join(', ');
      final missing = outcome.missingParts.isEmpty
          ? ''
          : '\n${context.uiText('Thiếu file phụ:')} '
              '${outcome.missingParts.toSet().join(' · ')}';
      final stray = outcome.strayCompanions.isEmpty
          ? ''
          : '\n${context.uiText('File lẻ không thuộc bộ nào:')} '
              '${outcome.strayCompanions.join(', ')}';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${context.uiText('Đã import:')} $names [$modeText]$missing$stray',
          ),
          backgroundColor: outcome.missingParts.isEmpty
              ? AppColors.success
              : const Color(0xFFF9A825),
          duration: const Duration(seconds: 5),
          action: outcome.needsReselect
              ? SnackBarAction(
                  label: context.uiText('Chọn lại nguồn'),
                  textColor: Colors.white,
                  onPressed: () => _import(folder: folder),
                )
              : null,
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${context.uiText('Import thất bại')}: '
            '${context.uiText(outcome.error ?? '')}',
          ),
          backgroundColor: AppColors.danger,
          duration: const Duration(seconds: 5),
          action: outcome.needsReselect
              ? SnackBarAction(
                  label: context.uiText('Chọn lại nguồn'),
                  textColor: Colors.white,
                  onPressed: () => _import(folder: folder),
                )
              : null,
        ),
      );
    }
  }

  Future<void> _reselectLinkedSource(DictInfo dict) async {
    final restored = await DictImportService.reselectLinkedSource(dict);
    await _loadDicts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.uiText(
          restored
              ? 'Đã kết nối lại nguồn từ điển.'
              : 'Không tìm thấy bộ từ điển này trong nguồn đã chọn.',
        )),
        backgroundColor: restored
            ? AppColors.success
            : const Color(0xFFF9A825),
      ),
    );
  }

  Future<void> _deleteDict(DictInfo dict) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppSurfaceTone.modal,
        title: Text(ctx.uiText('Xóa từ điển?'),
            style: const TextStyle(color: Colors.white)),
        content: Text(
          '${dict.name} (${dict.entryCount} entries)'
          '${dict.isLinked ? '\n${ctx.uiText('Thư mục nguồn của bạn sẽ KHÔNG bị xoá.')}' : ''}',
          style: const TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.uiText('Huỷ')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger),
            child: Text(ctx.uiText('Xoá')),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DictionaryService.instance.deleteDict(dict.id);
      await _loadDicts();
    }
  }

  @override
  Widget build(BuildContext context) {
    // DICT-HUB-001: một màn duy nhất cho cả hai việc từng nằm ở hai mục Tools
    // riêng. Tab "Đã cài" là mặc định; tab "Tải & cài" dùng lại đúng
    // DictPackScreen (nhúng, không Scaffold) để không nhân đôi logic tải.
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      appBar: AppBar(
        backgroundColor: AppSurfaceTone.elevated,
        title: Text(context.uiText('Bộ từ điển'),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: TabPalette.read.color),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey,
          indicatorColor: TabPalette.read.color,
          tabs: [
            Tab(text: context.uiText('Đã cài')),
            Tab(text: context.uiText('Tải & cài')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildInstalledTab(),
          // Chỉ dựng tab tải khi người dùng thực sự mở nó: không gọi mạng
          // danh mục mỗi lần vào xem bộ đã cài.
          if (_tabIndex == 1)
            DictPackScreen(embedded: true, onInstalled: _loadDicts)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _tabIndex == 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: TabPalette.read.color,
                        ),
                        onPressed: () => _import(folder: true),
                        icon: const Icon(Icons.folder_open, color: Colors.white),
                        label: Text(context.uiText('Import thư mục')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: TabPalette.read.color),
                        ),
                        onPressed: () => _import(folder: false),
                        icon: Icon(Icons.insert_drive_file,
                            color: TabPalette.read.color),
                        label: Text(
                          context.uiText('Import file'),
                          style: TextStyle(color: TabPalette.read.color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildInstalledTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    return _dicts.isEmpty ? _buildEmptyState() : _buildDictList();
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.menu_book, size: 64, color: AppColors.textMuted),
          const SizedBox(height: 16),
          Text(
            context.uiText('Chưa có từ điển nào'),
            style: TextStyle(
                color: Colors.grey[500],
                fontSize: 16,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              context.uiText(
                'Bấm Import thư mục để thêm bộ từ điển '
                '(.mdx + .mdd + .css), rồi chọn liên kết (không sao chép) '
                'hoặc sao chép vào app.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TabPalette.read.color,
            ),
            onPressed: () => _selectTab(1),
            icon: const Icon(Icons.cloud_download_outlined,
                size: 18, color: Colors.white),
            label: Text(context.uiText('Tải bộ từ điển'),
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  /// DICT-ORDER-001 (owner 2026-10-27): kéo thả để đổi THỨ TỰ ƯU TIÊN.
  ///
  /// Thứ tự này là thứ tự app tra/gộp nghĩa: bộ đứng trên được đưa nghĩa lên
  /// trước khi một từ có ở nhiều bộ. Trước đây chỉ có thể đổi bằng cách xoá và
  /// cài lại theo đúng thứ tự mong muốn.
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final next = applyReorder(_dicts, oldIndex, newIndex);
    final before = _dicts.map((d) => d.id).join('|');
    final after = next.map((d) => d.id).join('|');
    setState(() => _dicts = next);
    // Kéo rồi thả về chỗ cũ ⇒ không ghi manifest, không báo "đã lưu".
    if (before == after) return;
    await DictionaryService.instance
        .reorderDicts(next.map((dict) => dict.id).toList());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(context.uiText('Đã lưu thứ tự ưu tiên từ điển.')),
        ),
      );
  }

  Widget _buildDictList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              const Icon(Icons.swap_vert,
                  color: Color(0xFF64B5F6), size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.uiText(
                    'Kéo biểu tượng ≡ để đổi thứ tự ưu tiên — bộ ở trên được '
                    'ưu tiên khi một từ có ở nhiều bộ.',
                  ),
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _dicts.length,
            // Card có Switch + nút xoá; để Flutter tự đặt drag-handle phủ lên
            // toàn card sẽ nuốt cử chỉ. Dùng tay nắm riêng (≡).
            buildDefaultDragHandles: false,
            onReorder: _onReorder,
            itemBuilder: (context, index) {
              final dict = _dicts[index];
              return Padding(
                key: ValueKey<String>(dict.id),
                padding: const EdgeInsets.only(bottom: 12),
                child: _DictCard(
                  dict: dict,
                  index: index,
                  modeLabel: _modeLabel(context, dict.storageMode),
                  onToggle: (enabled) async {
                    await DictionaryService.instance.toggleDict(dict.id, enabled);
                    await _loadDicts();
                  },
                  onDelete: () => _deleteDict(dict),
                  onReselect: DictDeviceChannel.isSupported
                      ? () => _reselectLinkedSource(dict)
                      : null,
                  onViewModeChanged: (mode) async {
                    await DictionaryService.instance.setViewMode(dict.id, mode);
                    await _loadDicts();
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ModeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppSurfaceTone.elevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: TabPalette.read.color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DictCard extends StatelessWidget {
  final DictInfo dict;

  /// Vị trí trong danh sách — cần cho tay nắm kéo thả của
  /// `ReorderableListView` (DICT-ORDER-001).
  final int index;
  final String modeLabel;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;
  final VoidCallback? onReselect;
  final ValueChanged<DictViewMode> onViewModeChanged;

  const _DictCard({
    required this.dict,
    required this.index,
    required this.modeLabel,
    required this.onToggle,
    required this.onDelete,
    required this.onReselect,
    required this.onViewModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Tay nắm kéo thả — chỉ vùng icon này bắt đầu kéo, nên Switch và
              // nút xoá vẫn bấm bình thường.
              ReorderableDragStartListener(
                index: index,
                child: Tooltip(
                  message: context.uiText('Kéo để đổi thứ tự ưu tiên'),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.drag_handle,
                        color: Colors.grey[600], size: 22),
                  ),
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: TabPalette.read.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  dict.isLinked ? Icons.link : Icons.menu_book,
                  color: TabPalette.read.color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dict.name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.uiText('${dict.entryCount} entries · ${dict.langPairLabel} · $modeLabel'),
                      style: TextStyle(color: Colors.grey[500], fontSize: 12),
                    ),
                  ],
                ),
              ),
              Switch(
                value: dict.enabled,
                onChanged: onToggle,
                // I4U-SWITCH-TONE-001: bỏ màu núm riêng — chỉ đổi NÚM mà không
                // đổi thanh thì núm chìm vào nền jade (1.0–1.8:1).
                // Để SwitchThemeData lo: glassDeep trên jade = 10.53:1.
              ),
              IconButton(
                icon: Icon(Icons.delete_outline,
                    color: AppColors.danger, size: 20),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                context.uiText('Hiển thị'),
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final mode in DictViewMode.values)
                      ChoiceChip(
                        label: Text(
                          _viewModeLabel(context, mode),
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: dict.viewMode == mode,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        // Bản gốc cần WebView trên Android/iOS; máy khác vẫn
                        // thấy lựa chọn nhưng không bật được.
                        onSelected: mode == DictViewMode.original &&
                                !DictSourceOriginal.supported
                            ? null
                            : (_) => onViewModeChanged(mode),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FutureBuilder<int?>(
            future: dictionaryDatabaseFileBytes(dict.dbPath),
            builder: (context, snapshot) {
              final bytes = snapshot.data;
              final label = bytes == null
                  ? context.uiText('Không rõ dung lượng tệp SQLite')
                  : '${context.uiText('Tệp SQLite')}: ${(bytes / (1024 * 1024)).toStringAsFixed(2)} MiB';
              return Text('$label · ${context.uiText('Chưa tính WAL và tệp nguồn')}',
                style: TextStyle(color: Colors.grey[500], fontSize: 11));
            },
          ),
          if (dict.needsReselect) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.amber.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.amber, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.uiText(
                        'Thư mục từ điển không còn truy cập được — chọn lại. '
                        'Chỉ mục SQLite trong app vẫn được giữ.',
                      ),
                      style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                  if (onReselect != null)
                    TextButton(
                      onPressed: onReselect,
                      child: Text(context.uiText('Chọn lại nguồn')),
                    ),
                ],
              ),
            ),
          ],
          // Badge thiếu file phụ — từ điển vẫn dùng được giảm cấp.
          if (dict.hasMissingResources) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.amber, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${context.uiText('Thiếu file phụ:')} '
                      '${dict.missingResources.join(' · ')}\n'
                      '${context.uiText('Vẫn tra được từ ở chế độ giảm cấp.')}',
                      style: const TextStyle(
                          color: Colors.amber, fontSize: 11, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _viewModeLabel(BuildContext context, DictViewMode mode) =>
    switch (mode) {
      DictViewMode.auto => context.uiText('Tự động'),
      DictViewMode.fast => context.uiText('Văn bản'),
      DictViewMode.original => context.uiText('Bản gốc'),
    };
