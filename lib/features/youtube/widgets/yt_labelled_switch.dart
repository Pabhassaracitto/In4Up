// YT-SWITCH-01 — công tắc có trạng thái ĐỌC ĐƯỢC, không chỉ "khác màu".
//
// VẤN ĐỀ ĐO ĐƯỢC (audit v1.37.0): công tắc trong tab YouTube dùng
// `activeColor: jade` — nhưng `activeColor` của Flutter M3 chỉ đổi **núm**,
// còn **rãnh (track)** vẫn là `primary` pha 32% alpha. Đo trên nền thật:
//
//   rãnh BẬT (#276065)  vs  rãnh TẮT (#3A4A5C)  =  1.27×
//   jade thuần (#53D6BD) vs  rãnh TẮT            =  5.07×
//
// 1.27× dưới ngưỡng 3:1 nên MẮT KHÔNG PHÂN BIỆT được — đúng như người dùng
// báo: "không biết đã bật hay chưa".
//
// SỬA: rãnh BẬT tô jade ĐẶC (không pha alpha), núm trắng để tương phản với
// rãnh. Và — quan trọng hơn cả màu — thêm NHÃN CHỮ. Màu một mình không bao
// giờ là tín hiệu đủ tốt: người mù màu đỏ-lục (8% nam giới) vẫn phải đọc
// được trạng thái. Chữ "Bật"/"Tắt" giải quyết điều màu không giải quyết nổi.


import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/language/localized_material.dart' hide Text;

/// Công tắc có rãnh đặc khi bật + nhãn chữ trạng thái.
///
/// [label] hiện BÊN CẠNH công tắc (nếu null thì chỉ có công tắc + chữ trạng
/// thái). Dùng chung cho mọi công tắc trong hệ YouTube để không nơi nào
/// quay lại kiểu "chỉ đổi màu núm".
class YtLabelledSwitch extends StatelessWidget {
  const YtLabelledSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.accent = AppColors.jade,
    this.showStateText = true,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Nhãn mô tả công tắc làm gì. Null = không hiện (dùng khi đã có
  /// `SwitchListTile` bên ngoài).
  final String? label;

  /// Màu rãnh khi BẬT. Mặc định jade — nhưng rãnh LUÔN được tô ĐẶC.
  final Color accent;

  /// Hiện «Bật»/«Tắt» cạnh công tắc.
  final bool showStateText;

  @override
  Widget build(BuildContext context) {
    final sw = SizedBox(
      height: 26,
      child: Switch(
        value: value,
        onChanged: onChanged,
        // RÃNH đặc — đây là chỗ sửa gốc: `activeColor` chỉ đổi núm.
        activeTrackColor: accent,
        activeColor: Colors.white,
        inactiveTrackColor: trackWhenOff,
        inactiveThumbColor: AppColors.textMuted,
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );

    if (label == null && !showStateText) return sw;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Flexible(
            child: Text(
              label!,
              style: TextStyle(
                color: value ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        if (showStateText)
          Text(
            value ? context.uiText('Bật') : context.uiText('Tắt'),
            style: TextStyle(
              // Chữ trạng thái đổi MÀU và ĐỘ ĐẬM, không chỉ đổi chữ.
              color: value ? accent : AppColors.textMuted,
              fontSize: 11,
              fontWeight: value ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        const SizedBox(width: 4),
        sw,
      ],
    );
  }

  /// Màu rãnh khi BẬT — tách ra để test đo được mà không dựng widget.
  static Color trackWhenOn(Color accent) => accent;

  /// Màu rãnh khi TẮT — cố định, không phụ thuộc accent.
  static const Color trackWhenOff = Color(0xFF3A4A5C);
}
