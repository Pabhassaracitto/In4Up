// GLASS-TAB-003 — tìm kiếm nhanh ở Home.
//
// VÌ SAO MỘT NÚT GỌN, KHÔNG PHẢI Ô TÌM KIẾM THƯỜNG TRỰC:
// Home đã có hero "Tiếp tục học", thẻ mục tiêu, bento tiến độ, biểu đồ và dải
// Studio — thêm một ô tìm kiếm chiếm ~56pt mỗi lần mở Home là đánh đổi sai:
// người dùng tìm kiếm thưa hơn nhiều so với nhìn tiến độ. Một icon ở header
// (nơi đã có robot AI + Đăng nhập) giữ được độ cao cho nội dung mà vẫn một
// bước bấm. Cùng lựa chọn với Gmail/Drive/Photos trên mobile.
//
// VÌ SAO SHEET, KHÔNG PHẢI MÀN RIÊNG:
// Kết quả tìm kiếm thường dẫn tới nơi khác (Từ điển, tab Đọc). Sheet đóng
// ngay khi bấm nên người dùng thấy đúng chỗ mình cần, không phải "đóng màn
// tìm kiếm rồi mới tới đích" — tránh một bước thừa.
//
// VÌ SAO KHÔNG TỰ VIẾT ENGINE TÌM KIẾM:
// Repo đã có `DictionaryScreen.open(query:)` — ĐIỂM VÀO DUY NHẤT của màn Từ
// điển (ADR-0018, có ghi lịch sử tra). Tự tra từ ở đây là tạo đường thứ hai,
// trái ADR. Sheet này chỉ gom NGUỒN (từ đã lưu + hành động tra từ), rồi giao
// việc tra cho đường chuẩn.

import 'package:flutter/material.dart' hide Text;

import '../../core/language/localized_material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/glass_modal.dart';
import '../../core/theme/surface_tone.dart';
import '../../features/dictionary/widgets/dictionary_screen.dart';
import '../../providers/vocabulary_provider.dart';
import '../../models/word_entry.dart';
import 'package:provider/provider.dart';

/// Mở sheet tìm kiếm nhanh. Trả về khi sheet đóng.
Future<void> showQuickSearchSheet(BuildContext context) {
  // GLASS-SYNC-001: sheet đi qua khung kính dùng chung (tự xử lý bật/tắt
  // gương và trả nền đặc khi tắt) — KHÔNG gọi `showModalBottomSheet` thô.
  return showAppGlassModalSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppSurfaceTone.modal,
    builder: (_) => const _QuickSearchSheet(),
  );
}

class _QuickSearchSheet extends StatefulWidget {
  const _QuickSearchSheet();

  @override
  State<_QuickSearchSheet> createState() => _QuickSearchSheetState();
}

class _QuickSearchSheetState extends State<_QuickSearchSheet> {
  final _controller = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Lọc từ đã lưu NGAY TẠI CHỖ (đồng bộ, không cần engine).
  ///
  /// Ghép cả `surfaceForms` (ADR-0085): người dùng gõ đúng dạng đã xác nhận
  /// ("studied") phải tìm ra mục gốc ("study") — nếu chỉ khớp `word` thì họ
  /// gõ đúng từ mình đã lưu mà không thấy gì.
  List<WordEntry> _matchSaved(List<WordEntry> all) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final out = <WordEntry>[];
    for (final w in all) {
      if (w.word.toLowerCase().contains(q) ||
          w.meaning.toLowerCase().contains(q) ||
          w.surfaceForms.any((s) => s.toLowerCase().contains(q))) {
        out.add(w);
        if (out.length >= 8) break;
      }
    }
    return out;
  }

  void _openDictionary(String query) {
    final nav = Navigator.of(context);
    nav.pop();
    // Giao việc tra cho đường chuẩn — có ghi lịch sử, có đúng một UI.
    DictionaryScreen.open(nav.context, query: query, source: 'home');
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _q.trim().isNotEmpty;
    final saved = hasQuery
        ? _matchSaved(context.watch<VocabularyProvider>().allWords)
        : const <WordEntry>[];

    return Padding(
      // Bàn phím phải đẩy sheet lên, không che ô nhập.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('home-quick-search-field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _q = v),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) _openDictionary(v.trim());
                },
                style: const TextStyle(color: AppColors.ivory, fontSize: 15),
                decoration: InputDecoration(
                  hintText: context.uiText('Tìm từ, câu hoặc tài liệu'),
                  hintStyle: const TextStyle(
                      color: AppColors.textMuted, fontSize: 14),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.textMuted),
                  filled: true,
                  fillColor: AppSurfaceTone.elevated,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (saved.isNotEmpty) ...[
                Text(
                  context.uiText('Từ đã lưu'),
                  style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                for (final w in saved)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bookmark_outline,
                        size: 18, color: AppColors.jade),
                    title: Text(
                      w.word,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(color: AppColors.ivory, fontSize: 14),
                    ),
                    subtitle: Text(
                      w.meaning,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12),
                    ),
                    // Mở mục từ đã lưu = tra đúng từ đó trong Từ điển.
                    onTap: () => _openDictionary(w.word),
                  ),
                const SizedBox(height: 8),
              ],
              // Luôn có một hành động rõ ràng cho câu đã gõ — kể cả khi không
              // khớp từ nào đã lưu. Không để người dùng gõ xong mà không có
              // đường đi tiếp.
              if (hasQuery)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.manage_search,
                      size: 20, color: AppColors.jade),
                  title: Text(
                    context.uiText('Tra trong Từ điển'),
                    style:
                        const TextStyle(color: AppColors.jade, fontSize: 14),
                  ),
                  subtitle: Text(
                    _q.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12),
                  ),
                  onTap: () => _openDictionary(_q.trim()),
                )
              else if (saved.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    context.uiText('Chưa lưu từ nào'),
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
