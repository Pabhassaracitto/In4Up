// Rule 5 của repo: nhãn UI đi qua shim `Text` của `localized_material.dart`
// (dịch lúc build theo locale), nên Material phải ẩn `Text` của nó —
// để cả hai thì `Text` mơ hồ (ambiguous_import) và analyzer chặn build.
import 'package:flutter/material.dart' hide Text;

import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/surface_tone.dart';
import '../../../services/storage_service.dart';

/// GLASS-TAB-003 — chọn MỨC ĐẬM của nền (ba mức, cùng hue, khác độ sáng).
///
/// Cố ý KHÔNG cho chọn màu tab. Màu tab là tín hiệu điều hướng ("thấy tím là
/// ở tab Nghe"); độ tối của nền là sở thích thị giác. Cho đổi cái sau là mở
/// rộng tự do; cho đổi cái trước là phá ngôn ngữ đã xây.
///
/// Cả ba mức đã được đo: 5 màu tab đạt ≥4.5:1 và màu phụ ≥4.5:1 trên mọi mức
/// (`test/theme/background_darkness_test.dart`). Mức "Nhẹ" là mức sáng nhất
/// **còn an toàn** — nâng thêm nữa thì tab Hiểu rơi dưới AA.
class BackgroundDarknessCard extends StatelessWidget {
  const BackgroundDarknessCard({super.key});

  static const List<BackgroundDarkness> _order = [
    BackgroundDarkness.deep,
    BackgroundDarkness.standard,
    BackgroundDarkness.soft,
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<BackgroundDarkness>(
      valueListenable: AppSurfaceTone.level,
      builder: (context, current, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.uiText('Mức đậm nền'),
              style: TextStyle(
                color: AppColors.ivory,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.uiText(
                  'Chỉ đổi độ tối của nền. Năm màu tab giữ nguyên — màu tab '
                  'là tín hiệu điều hướng, không phải sở thích.'),
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final tone in _order) ...[
                  Expanded(
                    child: _ToneSwatch(
                      tone: tone,
                      selected: tone == current,
                      onTap: () => _select(context, tone),
                    ),
                  ),
                  if (tone != _order.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _select(BuildContext context, BackgroundDarkness tone) async {
    if (AppSurfaceTone.current == tone) return;
    AppSurfaceTone.set(tone);
    // Ghi bền vững: lưu TÊN enum, không lưu index (index xô lệch khi thêm mức).
    // Dùng StorageService qua import trễ để file này không kéo phụ thuộc nặng
    // vào mọi chỗ import nó.
    await StorageService().saveBackgroundDarkness(tone.name);
  }
}

class _ToneSwatch extends StatelessWidget {
  const _ToneSwatch({
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final BackgroundDarkness tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Nhãn hiển thị: dùng đúng ba nhãn đặc thù đã dịch 8 ngôn ngữ.
    const labels = {
      BackgroundDarkness.deep: 'Tối nhất',
      BackgroundDarkness.standard: 'Trung bình',
      BackgroundDarkness.soft: 'Nhạt nhất',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: context.uiText(labels[tone]!),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: tone.base,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.jade : AppSurfaceTone.elevated,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Chấm mẫu: cho thấy tầng modal của chính mức này.
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: tone.modal,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.jade : AppColors.textMuted,
                    width: 1,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.uiText(labels[tone]!),
                style: TextStyle(
                  color: selected ? AppColors.jade : AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
