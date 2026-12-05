import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'surface_tone.dart';
import 'app_glass.dart';
import 'app_radius.dart';
import 'app_typography.dart';
import 'design_tokens.dart';

export 'app_colors.dart';
export 'app_glass.dart';
export 'glass_modal.dart';
export 'glass_scaffold_surface.dart';
export 'app_radius.dart';
export 'app_spacing.dart';
export 'app_typography.dart';
export 'design_tokens.dart';

/// Unified In4Up ThemeData wired to the 3-tier Apple Dark Mode token system.
///
/// GLASS-SYNC-001 (owner 2026-11-24) — theme nay nhận cờ [glass]: khi bật
/// «Hiệu ứng gương», mọi bề mặt theme-level (Scaffold, AppBar, Drawer, Bottom
/// sheet, Dialog, SnackBar, Card) chuyển sang bộ token Sara Jade
/// (`#06121E` nền · `#0B1B2B` kính chìm · `#12283C` kính nổi · `#53D6BD`
/// viền ngọc) với alpha ĐẶC (không trong suốt) làm sàn tối — còn hiệu ứng
/// blur/ánh gương do `AppleGlassSurface` vẽ thêm ở từng bề mặt.
///
/// Nhờ vậy bất kỳ widget nào còn dùng `Theme.of(context).colorScheme.surface`
/// hoặc `showDialog` mặc định cũng tự về đúng bảng màu, không còn mảng sáng
/// sau lưng chữ trắng.
abstract final class AppTheme {
  /// [glass] = true khi người dùng bật hiệu ứng gương (`AppGlassSettings`).
  ///
  /// GLASS-TAB-001 — vì sao seed KHÔNG còn `accentPrimary`:
  ///
  /// Code cũ gắn MÀU với GƯƠNG (`glass ? jade : #6C63FF`), nhưng design rule
  /// #2 gắn màu với **chủ sở hữu bề mặt**. Hai chuyện khác nhau. Hệ quả đo
  /// được: khi tắt gương (mặc định) mọi `ElevatedButton`/`FilledButton`
  /// không style riêng — ví dụ nút «Tạo tự động» — nhận `#6C63FF`, một màu
  /// KHÔNG thuộc bảng tab nào, chroma 0.224 gấp 1.7 lần màu tab. Nó đứng
  /// cạnh tab Nghe (`#A886E1`, hue chỉ cách 20°) và hét to hơn.
  ///
  /// Nay seed là jade: bề mặt không thuộc tab nào thì thuộc Sara, đúng quy
  /// tắc. Bề mặt của tab đã được `TabAccentScope` bơm màu qua `accentTint`,
  /// nên không cần ColorScheme làm việc đó.
  static ThemeData dark({bool glass = false}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.jade,
      brightness: Brightness.dark,
      surface: AppSurfaceTone.base,
      surfaceContainerLow: AppSurfaceTone.base,
      surfaceContainer: AppSurfaceTone.elevated,
      surfaceContainerHigh: AppSurfaceTone.modal,
      surfaceContainerHighest: AppSurfaceTone.glassCard,
      onSurface: AppColors.ivory,
      onSurfaceVariant: AppColors.textMuted,
      outlineVariant: glass ? AppColors.borderJade : AppColors.borderSubtle,
      // Một màu hành động duy nhất, cho cả hai chế độ: jade.
      primary: AppColors.jade,
      // onPrimary TÍNH từ nền chứ không đoán: nền jade (#53D6BD) cần chữ tối
      // (11.7:1), chữ trắng chỉ 1.79:1 — trước đây để `Colors.white` nên nút
      // tô đặc gần như không đọc được.
      onPrimary: AppColors.glassDeep,
      secondary: glass ? AppColors.jadeSoft : null,
      tertiary: glass ? AppColors.gold : null,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppSurfaceTone.base,
      canvasColor: AppSurfaceTone.base,
      colorScheme: scheme,
      textTheme: DesignTokens.textTheme(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        backgroundColor: AppSurfaceTone.elevated,
        foregroundColor: AppColors.ivory,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(
          color: glass ? AppColors.jade : AppColors.ivory,
          size: 22,
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: AppSurfaceTone.modal,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: glass
            ? const RoundedRectangleBorder(
                side: BorderSide(color: AppColors.borderJade, width: 1),
              )
            : null,
      ),
      cardTheme: CardThemeData(
        color: AppSurfaceTone.elevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBorder,
          side: BorderSide(
            color: glass ? AppColors.borderJade : AppColors.borderSubtle,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: glass ? Colors.transparent : AppSurfaceTone.modal,
        modalBackgroundColor:
            glass ? Colors.transparent : AppSurfaceTone.modal,
        surfaceTintColor: Colors.transparent,
        // Tay nắm ngọc bích khi bật gương, ẩn khi tắt (giữ hành vi cũ).
        showDragHandle: glass,
        dragHandleColor: AppColors.jade.withValues(alpha: 0.55),
        dragHandleSize: const Size(40, 4),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.sheetTopBorder,
          side: glass
              ? const BorderSide(color: AppColors.borderJade, width: 1)
              : BorderSide.none,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppSurfaceTone.modal,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBorder,
          side: BorderSide(
            color: glass ? AppColors.borderJade : AppColors.borderStrong,
          ),
        ),
        titleTextStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          height: 1.45,
        ),
      ),
      // GLASS-SYNC-001: tooltip trước đây dùng mặc định của Material — nền
      // xám SÁNG với chữ trắng, đúng kiểu «gương sáng trùng chữ trắng» mà
      // owner muốn dẹp. 324 chỗ dùng `tooltip:` trong app nên sửa ở theme là
      // cách duy nhất phủ hết.
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppSurfaceTone.glassCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: glass ? AppColors.borderJade : AppColors.borderStrong,
          ),
        ),
        textStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: 12,
          height: 1.3,
        ),
        waitDuration: const Duration(milliseconds: 500),
      ),
      // GLASS-SYNC-001: menu ngữ cảnh (PopupMenuButton) trước đây không có
      // theme ⇒ dùng nền mặc định của Material, lệch hẳn bảng Sara. Nay theo
      // cùng bề mặt nổi; bật gương ⇒ viền ngọc bích.
      popupMenuTheme: PopupMenuThemeData(
        color: AppSurfaceTone.glassCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBorder,
          side: BorderSide(
            color: glass ? AppColors.borderJade : AppColors.borderStrong,
          ),
        ),
        textStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: 13,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppSurfaceTone.modal,
        contentTextStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: AppTypography.subheadSize,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: glass ? AppColors.borderJade : AppColors.borderStrong,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppSurfaceTone.elevated,
        selectedColor: AppColors.jade.withValues(alpha: 0.22),
        side: BorderSide(
          color: glass ? AppColors.borderJade : AppColors.borderSubtle,
        ),
        labelStyle: const TextStyle(
          fontSize: AppTypography.footnoteSize,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlBorder,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: glass ? AppColors.borderJade : AppColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(
        color: glass ? AppColors.jadeSoft : AppColors.ivory,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.jade,
        selectionColor: AppColors.jade.withValues(alpha: 0.30),
        selectionHandleColor: AppColors.jade,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.jade,
        linearTrackColor: AppColors.borderSubtle,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppSurfaceTone.elevated,
          foregroundColor: AppColors.ivory,
          disabledBackgroundColor: AppSurfaceTone.base,
          disabledForegroundColor: AppColors.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.controlBorder,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.jade.withValues(alpha: 0.24);
            }
            if (states.contains(WidgetState.disabled)) {
              return AppSurfaceTone.base;
            }
            return AppSurfaceTone.elevated;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.ivory;
            }
            if (states.contains(WidgetState.disabled)) {
              return AppColors.textMuted;
            }
            return AppColors.textSecondary;
          }),
          iconColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.jade;
            }
            if (states.contains(WidgetState.disabled)) {
              return AppColors.textMuted;
            }
            return AppColors.textSecondary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const BorderSide(color: AppColors.jade, width: 1.1);
            }
            return BorderSide(
              color: glass ? AppColors.borderJade : AppColors.borderStrong,
            );
          }),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.glassDeep
              : AppColors.ivory.withValues(alpha: 0.85),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.jade
              : AppSurfaceTone.base,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.jade
              : AppColors.borderStrong,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.jade,
        foregroundColor: AppColors.glassDeep,
      ),
    );
  }
}
