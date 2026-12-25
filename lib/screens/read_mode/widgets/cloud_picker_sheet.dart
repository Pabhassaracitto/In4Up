//
// Sheet hiện danh sách văn bản Cloud để chọn nhanh
// Dùng cho:
//   1. LibraryAddSheet → "Thư viện Cloud"
//   2. QuickLibrarySheet → cloud item

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';
import 'package:provider/provider.dart';
import 'package:in4up/core/platform/safe_haptics.dart';

import '../../../providers/text_provider.dart';
import '../../../services/storage_service.dart';
import '../../../services/text_library_service.dart';
import '../models/recent_file.dart';
import '../services/recent_files_service.dart';
import '../../../core/theme/tab_palette.dart';
import '../../../widgets/cloud_load_error.dart';
class CloudPickerSheet extends StatefulWidget {
  const CloudPickerSheet({super.key});

  /// Hiện sheet — trả về true nếu đã load thành công
  static Future<bool> show(BuildContext context) async {
    final result = await showAppGlassModalSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const CloudPickerSheet(),
    );
    return result == true;
  }

  @override
  State<CloudPickerSheet> createState() => _CloudPickerSheetState();
}

class _CloudPickerSheetState extends State<CloudPickerSheet> {
  final _svc = TextLibraryService();
  final _recentSvc = RecentFilesService();
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Load entry vào TextProvider + lưu recent ─────────────
  // Issue1 & 2 fix: try-catch tránh black screen, apply saved translations
  Future<void> _selectEntry(TextLibraryEntry entry) async {
    try {
      final tp = context.read<TextProvider>();

      // Load content với id mới để tránh conflict AI->Cloud (đã fix trong _parsePlainText)
      tp.loadFromString(
        entry.content,
        title: entry.title,
        sourceType: TextSourceType.cloud,
        cloudId: entry.id,
        category: entry.category,
      );

      // Issue2: áp dụng translations đã lưu từ Cloud (nếu có).
      // Firestore cũ có thể chưa có trường translations, nên thử thêm cache
      // Hive local — tuyệt đối không để lỗi khôi phục bản dịch chặn việc mở file.
      try {
        final targetLang = tp.translationTargetLanguage.translationCode;
        final saved = entry.getTranslationsForLang(targetLang);
        if (saved != null && saved.any((t) => t.trim().isNotEmpty)) {
          tp.applySavedTranslations(saved, targetLang);
        } else {
          final storage = StorageService();
          if (storage.isInitialized) {
            final raw = storage.getSetting<dynamic>(
              'translations_${entry.id}_$targetLang',
            );
            if (raw is List) {
              final localTranslations = raw
                  .map((value) => value?.toString() ?? '')
                  .toList();
              if (localTranslations
                  .any((translation) => translation.trim().isNotEmpty)) {
                tp.applySavedTranslations(localTranslations, targetLang);
              }
            }
          }
        }
      } catch (e) {
        debugPrint('⚠️ apply translations error: $e');
      }

      // Lưu vào recent
      final file = RecentFile.fromCloud(
        id: entry.id,
        title: entry.title,
        category: entry.category,
        totalLines: entry.lineCount,
      );
      await _recentSvc.addOrUpdate(file);

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e, st) {
      debugPrint('❌ _selectEntry error: $e\n$st');
      if (!mounted) return;
      // Tránh black screen: vẫn pop nhưng báo lỗi
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.uiText('Lỗi mở tài liệu: $e'))),
      );
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;

    // GLASS-SYNC-001: khung kính Sara (nền đại dương + vân jade)
    // khi bật gương; tắt gương ⇒ nền đặc y như trước.
    return SizedBox(
      height: screenH * 0.75,
      child: AppleGlassSurface(
        layer: AppGlassLayer.sheet,
        solidColor: AppSurfaceTone.modal,
        borderRadius: const BorderRadius.vertical(
            top: Radius.circular(22)),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              _buildHandle(),
              _buildHeader(),
              _buildSearchBar(),
              const Divider(color: Colors.white12, height: 1),
              Expanded(child: _buildList()),
            ],
          ),
        ),
      ),
    );
  }

  // ── Handle ───────────────────────────────────────────────
  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  // ── Header ───────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: TabPalette.read.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.cloud_rounded,
              color: TabPalette.read.color,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thư viện Cloud',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Chọn văn bản để đọc',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context, false),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.close,
                color: Colors.white54,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Search bar ───────────────────────────────────────────
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: TextField(
          controller: _searchCtrl,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: context.uiText('Tìm theo tiêu đề, chủ đề...'),
            hintStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.3),
              fontSize: 12,
            ),
            prefixIcon: Icon(
              Icons.search,
              color: Colors.white.withValues(alpha: 0.4),
              size: 16,
            ),
            suffixIcon: _search.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.clear,
                      color: Colors.white.withValues(alpha: 0.4),
                      size: 14,
                    ),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _search = '');
                    },
                    padding: EdgeInsets.zero,
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
      ),
    );
  }

  // ── List ─────────────────────────────────────────────────
  Widget _buildList() {
    if (!_svc.isAvailable) {
      return _buildEmpty(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa đăng nhập',
        subtitle: 'Đăng nhập Google để dùng thư viện Cloud',
      );
    }

    return StreamBuilder<List<TextLibraryEntry>>(
      stream: _svc.watchAll(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: TabPalette.read.color,
              strokeWidth: 2,
            ),
          );
        }

        if (snap.hasError) {
          return CloudLoadError(
            error: snap.error,
            onRetry: () => setState(() {}),
          );
        }

        final all = snap.data ?? [];
        final items = _search.isEmpty
            ? all
            : all.where((e) {
                final q = _search.toLowerCase();
                return e.title.toLowerCase().contains(q) ||
                    (e.category?.toLowerCase().contains(q) ?? false);
              }).toList();

        if (all.isEmpty) {
          return _buildEmpty(
            icon: Icons.library_books_outlined,
            title: 'Thư viện Cloud trống',
            subtitle: 'Thêm văn bản từ tab Đọc → Thư viện',
          );
        }

        if (items.isEmpty) {
          return _buildEmpty(
            icon: Icons.search_off,
            title: 'Không tìm thấy',
            subtitle: '"$_search"',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) => _CloudEntryTile(
            entry: items[i],
            onTap: () => _selectEntry(items[i]),
          ),
        );
      },
    );
  }

  // ── Empty state ──────────────────────────────────────────
  Widget _buildEmpty({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: Colors.white.withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Cloud Entry Tile ─────────────────────────────────────
class _CloudEntryTile extends StatelessWidget {
  final TextLibraryEntry entry;
  final VoidCallback onTap;

  const _CloudEntryTile({
    required this.entry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        SafeHaptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: TabPalette.read.color.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            // Cloud icon box
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0D3060), Color(0xFF1565C0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Text('☁️', style: TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // Category badge
                      if (entry.category != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color:
                                TabPalette.read.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            entry.category!,
                            style: const TextStyle(
                              color: Color(0xFF9C8FFF),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      // Stats
                      Text(
                        context.uiText('${entry.wordCount} từ · ${entry.lineCount} dòng'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Arrow
            Icon(
              Icons.chevron_right,
              size: 18,
              color: Colors.white.withValues(alpha: 0.25),
            ),
          ],
        ),
      ),
    );
  }
}
