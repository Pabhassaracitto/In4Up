// lib/features/curated/ui/curated_settings_sheet.dart
//
// CURATED-001 — bảng "Đề xuất từ quản trị" dùng chung cho Tab Web và YouTube:
//   • công tắc NHẬN đề xuất (người dùng có quyền từ chối — owner 2026-12-04);
//   • cập nhật ngay; khôi phục các mục đã ẩn;
//   • lối vào màn quản trị (chỉ hiện với tài khoản trong gl_config/admins).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';

import '../models/curated_item.dart';
import '../services/curated_feed.dart';
import 'curated_admin_screen.dart';

Future<void> showCuratedSettingsSheet(
  BuildContext context, {
  CuratedFeed? feed,
}) {
  return showAppGlassModalSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceModal,
    builder: (_) => _CuratedSettingsSheet(feed: feed ?? CuratedFeed.instance),
  );
}

/// Biểu tượng theo loại mục — dùng chung cho mọi màn.
IconData curatedKindIcon(CuratedKind kind) {
  switch (kind) {
    case CuratedKind.webCollection:
      return Icons.travel_explore_rounded;
    case CuratedKind.ytChannel:
      return Icons.subscriptions_outlined;
    case CuratedKind.ytPlaylist:
      return Icons.playlist_play_rounded;
  }
}

/// Nhãn loại mục (nguồn tiếng Việt — đi qua shim dịch).
String curatedKindLabel(CuratedKind kind) {
  switch (kind) {
    case CuratedKind.webCollection:
      return 'Thư mục web';
    case CuratedKind.ytChannel:
      return 'Kênh YouTube';
    case CuratedKind.ytPlaylist:
      return 'Playlist YouTube';
  }
}

class _CuratedSettingsSheet extends StatefulWidget {
  const _CuratedSettingsSheet({required this.feed});
  final CuratedFeed feed;

  @override
  State<_CuratedSettingsSheet> createState() => _CuratedSettingsSheetState();
}

class _CuratedSettingsSheetState extends State<_CuratedSettingsSheet> {
  late final Future<bool> _isAdmin = widget.feed.isAdmin();

  @override
  void initState() {
    super.initState();
    widget.feed.ensureFresh();
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.85;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: widget.feed,
          builder: (context, _) {
            final feed = widget.feed;
            final hidden = feed.hiddenItems;
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                const Row(
                  children: [
                    Icon(Icons.campaign_outlined,
                        color: AppColors.jade, size: 24),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Đề xuất từ quản trị',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Quản trị viên chọn thư mục web, kênh và playlist YouTube hữu ích cho số đông. App tự cập nhật khi có mạng; bạn có thể ẩn từng mục hoặc tắt hẳn.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: feed.enabled,
                  onChanged: (v) => feed.setEnabled(v),
                  title: const Text(
                    'Nhận đề xuất từ quản trị',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    feed.enabled
                        ? 'Đang bật — mục mới tự hiện trong Tab Web và YouTube'
                        : 'Đã tắt — app không tải và không hiện đề xuất',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                if (feed.enabled) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _statusLine(context, feed),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: feed.isRefreshing ? null : feed.refresh,
                        icon: feed.isRefreshing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Cập nhật ngay'),
                      ),
                    ],
                  ),
                ],
                if (hidden.isNotEmpty) ...[
                  const Divider(height: 28, color: AppColors.borderSubtle),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context
                              .uiText('Mục đã ẩn · {value0}')
                              .replaceAll('{value0}', '${hidden.length}'),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: feed.restoreAll,
                        child: const Text('Khôi phục tất cả'),
                      ),
                    ],
                  ),
                  for (final item in hidden)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(curatedKindIcon(item.kind),
                          color: AppColors.textMuted),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 14),
                      ),
                      subtitle: Text(
                        curatedKindLabel(item.kind),
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12),
                      ),
                      trailing: TextButton(
                        onPressed: () => feed.restore(item.id),
                        child: const Text('Khôi phục'),
                      ),
                    ),
                ],
                FutureBuilder<bool>(
                  future: _isAdmin,
                  builder: (context, snap) {
                    if (snap.data != true) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: AppColors.jade,
                          foregroundColor: AppColors.bgBase,
                        ),
                        onPressed: () {
                          // Lấy navigator gốc TRƯỚC khi đóng sheet — sau pop
                          // context của sheet không còn dùng được.
                          final rootNav =
                              Navigator.of(context, rootNavigator: true);
                          Navigator.of(context).pop();
                          rootNav.push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CuratedAdminScreen(feed: widget.feed),
                            ),
                          );
                        },
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('Quản lý đề xuất (quản trị)'),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusLine(BuildContext context, CuratedFeed feed) {
    if (feed.lastError != null && feed.fetchedAt == null) {
      return context.uiText('Chưa tải được — sẽ thử lại khi có mạng');
    }
    final at = feed.fetchedAt;
    if (at == null) return context.uiText('Đang tải...');
    final minutes = DateTime.now().difference(at).inMinutes;
    if (minutes < 1) return context.uiText('Vừa cập nhật');
    if (minutes < 60) {
      return context
          .uiText('Cập nhật {value0} phút trước')
          .replaceAll('{value0}', '$minutes');
    }
    return context
        .uiText('Cập nhật {value0} giờ trước')
        .replaceAll('{value0}', '${minutes ~/ 60}');
  }
}
