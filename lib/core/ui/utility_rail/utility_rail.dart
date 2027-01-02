// `localized_material` export `package:flutter/material.dart` (ẩn `Text`) và
// cung cấp bản `Text` đi qua bộ dịch ⇒ KHÔNG import trần material ở đây, nếu
// không `Text` bị nhập từ hai nguồn (lỗi biên dịch đã bị CI bắt).
import 'package:in4up/core/language/localized_material.dart';

import 'utility_rail_item.dart';
import 'utility_rail_store.dart';

/// Id quy ước cho nút «Tiện ích» (mở/đóng ngăn tổng).
const String kUtilityRailUtilitiesId = 'utilities';

/// Thanh tiện ích dùng chung cho mọi màn (Đọc · Nghe · Hiểu …).
///
/// Hàng ngoài = các ô đã ghim, tối đa [UtilityRailStore.maxOutside]; nút
/// «Tiện ích» luôn ở cuối để mở ngăn **tổng** (tổng − ngoài) — nhờ vậy không
/// màn nào phải tự dựng bản sao thứ hai của cùng một tiện ích.
class UtilityRail extends StatelessWidget {
  const UtilityRail({
    super.key,
    required this.store,
    this.itemWidth = 64,
    this.spacing = 6,
    this.showPanel = true,
  });

  final UtilityRailStore store;
  final double itemWidth;
  final double spacing;

  /// `false` khi màn tự bọc ngăn tổng bằng sheet riêng.
  final bool showPanel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final outside = store.outside;
        final plain = outside
            .where((item) => item.id != kUtilityRailUtilitiesId)
            .toList(growable: false);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  for (final item in plain) ...[
                    SizedBox(
                      width: itemWidth,
                      child: item.build?.call(context) ?? _DefaultItemChip(item),
                    ),
                    SizedBox(width: spacing),
                  ],
                  SizedBox(
                    width: itemWidth,
                    child: _UtilitiesButton(
                      expanded: store.expanded,
                      onTap: store.toggleExpanded,
                    ),
                  ),
                ],
              ),
            ),
            if (showPanel && store.expanded) ...[
              const SizedBox(height: 8),
              UtilityRailPanel(store: store),
            ],
          ],
        );
      },
    );
  }
}

/// Ô mặc định cho tiện ích **chỉ là mô tả** (`UtilityRailItem.build == null`).
/// Màn nào tự vẽ ô của mình thì không dùng lớp này.
class _DefaultItemChip extends StatelessWidget {
  const _DefaultItemChip(this.item);

  final UtilityRailItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.icon, size: 20),
          const SizedBox(height: 2),
          Text(
            context.uiText(item.label),
            style: const TextStyle(fontSize: 10),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _UtilitiesButton extends StatelessWidget {
  const _UtilitiesButton({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      toggled: expanded,
      label: context.uiText('Tiện ích'),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: expanded
                ? scheme.primary.withValues(alpha: 0.20)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.40),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: expanded ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                expanded ? Icons.expand_less_rounded : Icons.tune_rounded,
                size: 20,
              ),
              const SizedBox(height: 2),
              Text(
                context.uiText('Tiện ích'),
                style: const TextStyle(fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ngăn **tổng**: liệt kê mọi tiện ích, đánh dấu ô đang ở hàng ngoài, cho
/// ghim/gỡ và **Về mặc định**.
class UtilityRailPanel extends StatelessWidget {
  const UtilityRailPanel({
    super.key,
    required this.store,
    this.title = 'Tiện ích phòng',
  });

  final UtilityRailStore store;

  /// Tiêu đề ngăn — màn khác dùng rail này thì đổi nhãn cho đúng việc.
  final String title;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final outsideIds = store.outside.map((item) => item.id).toSet();
        final blocked = store.blockedReason;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.uiText(title),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  Text(
                    '${outsideIds.length}/${store.maxOutside}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: store.isAtDefaults
                        ? null
                        : store.resetToDefaults,
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: Text(context.uiText('Về mặc định')),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ],
              ),
              if (blocked != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    context.uiText(blocked),
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              for (final item in store.items)
                _UtilityRow(
                  item: item,
                  pinned: outsideIds.contains(item.id),
                  store: store,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _UtilityRow extends StatelessWidget {
  const _UtilityRow({
    required this.item,
    required this.pinned,
    required this.store,
  });

  final UtilityRailItem item;
  final bool pinned;
  final UtilityRailStore store;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(item.icon, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.uiText(item.label),
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (pinned && !item.alwaysPinned) ...[
            IconButton(
              tooltip: context.uiText('Dời sang trái'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
              onPressed: () => store.move(item.id, -1),
            ),
            IconButton(
              tooltip: context.uiText('Dời sang phải'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              onPressed: () => store.move(item.id, 1),
            ),
          ],
          IconButton(
            tooltip: pinned
                ? (item.alwaysPinned
                    ? context.uiText('Cửa bắt buộc')
                    : context.uiText('Gỡ khỏi hàng ngoài'))
                : context.uiText('Ghim ra hàng ngoài'),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              pinned
                  ? (item.alwaysPinned
                      ? Icons.lock_rounded
                      : Icons.remove_circle_outline_rounded)
                  : Icons.add_circle_outline_rounded,
              size: 18,
            ),
            onPressed: item.alwaysPinned && pinned
                ? null
                : () => store.togglePin(item.id),
          ),
        ],
      ),
    );
  }
}
