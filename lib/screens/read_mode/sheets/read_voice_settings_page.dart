// lib/screens/read_mode/sheets/read_voice_settings_page.dart
//
// PSRC-236 / ADR-0030 D2 / ADR-0062 — trang «Giọng đọc & engine».
//
// Trước đây `TtsSettingsSection` (thứ tự engine, giọng theo ngôn ngữ, import
// model VieNeu, tạo giọng, cache, giấy phép) bị nhúng nguyên khối vào CUỐI
// bảng «Cài đặt Text Studio» ⇒ một trang cuộn rất dài, và thứ chỉnh MỘT LẦN
// nằm chung cột với thứ chỉnh hằng ngày (cỡ chữ, màu, IPA).
//
// Nay là một trang riêng chuẩn Apple HIG Spoken Content Studio, mở bằng một
// dòng trong Cài đặt. Vẫn đúng widget `TtsSettingsSection` đọc/ghi
// `TtsService`. Trang có `Scaffold` riêng ⇒ SnackBar của các thao tác import
// hiện NGAY trên trang (trước đây nằm dưới bottom sheet).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_glass.dart';

import '../../../features/tts/widgets/tts_settings_section.dart';

class ReadVoiceSettingsPage extends StatelessWidget {
  const ReadVoiceSettingsPage({super.key});

  /// Mở trang đè lên bảng Cài đặt; nút quay lại trả về đúng bảng đó.
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ReadVoiceSettingsPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // GLASS-SYNC-001: trang cài đặt dùng chung nền ánh thủy triều + AppBar
    // kính Sara khi bật hiệu ứng gương (tắt ⇒ y hệt giao diện cũ).
    final glassOn = AppGlassSettings.activeIn(context);
    return Scaffold(
      backgroundColor: AppSurfaceTone.base,
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        backgroundColor:
            glassOn ? Colors.transparent : AppSurfaceTone.elevated,
        flexibleSpace: glassOn
            ? AppleGlassSurface(
                layer: AppGlassLayer.bar,
                solidColor: AppSurfaceTone.elevated,
                accentTint: AppColors.jade,
                child: SizedBox.expand(),
              )
            : null,
        foregroundColor: AppColors.ivory,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          context.uiText('Giọng đọc & engine'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: ColoredBox(
            color: AppColors.borderSubtle,
            child: SizedBox(height: 1, width: double.infinity),
          ),
        ),
      ),
      body: AppGlassPageBackdrop(
        accentColor: AppColors.jade,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: const SingleChildScrollView(
                key: Key('read-voice-settings-scroll'),
                padding: EdgeInsets.fromLTRB(16, 16, 16, 36),
                child: TtsSettingsSection(
                  primaryColor: AppColors.accentRead,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
