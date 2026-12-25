// lib/screens/ai_chat/ai_model_options_sheet.dart
//
// PSRC-253 + AI-MODEL-002 — bảng lựa chọn model local theo khả năng thiết bị.
//
// Luật hiển thị (tránh hiểu nhầm số đo với số ước tính):
//  * TỔNG RAM: ghi rõ "đo được" hoặc "không có số liệu" — không đoán.
//  * Kích thước file .gguf: đo được từ file trên máy; với model chưa tải là
//    `approxFileMB` từ catalog (làm tròn MiB từ kích thước tại nguồn).
//  * RAM đỉnh: lấy từ `AiModelFitVerdict.estimatedPeakBytes` (PSRC-253) — ƯỚC
//    TÍNH, không phải cam kết an toàn (`guaranteedSafe` luôn false).
//  * AI-MODEL-002: mọi model trong `AiLocalModelCatalog` đều HIỆN. Khi RAM đo
//    được thấp hơn ngưỡng ⇒ verdict `tooLarge`: dòng vẫn hiển thị, nói rõ lý
//    do và KHOÁ nút mở nguồn tải (xác nhận rủi ro cũng không mở khoá).
//  * App KHÔNG tự tải model: nút nguồn chỉ mở trang model ĐÃ kiểm tra trong
//    trình duyệt ngoài để user tự tải đúng file Q4_K_M rồi tự import .gguf.

import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/core/theme/app_radius.dart';
import 'package:in4up/features/ocr/ocr_service.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:url_launcher/url_launcher.dart';

/// Mở bảng tuỳ chọn AI local. Gọi từ nút trên AppBar của AI chat.
Future<void> showAiModelOptionsSheet(
  BuildContext context,
  AiServiceFacade facade,
) async {
  await showAppGlassModalSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppSurfaceTone.modal,
    shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTopBorder),
    builder: (_) => SafeArea(
      top: false,
      child: _AiModelOptionsSheet(facade: facade),
    ),
  );
}

class _AiModelOptionsSheet extends StatefulWidget {
  final AiServiceFacade facade;

  const _AiModelOptionsSheet({required this.facade});

  @override
  State<_AiModelOptionsSheet> createState() => _AiModelOptionsSheetState();
}

class _AiModelOptionsSheetState extends State<_AiModelOptionsSheet> {
  AiServiceFacade get facade => widget.facade;

  @override
  void initState() {
    super.initState();
    // P1-1 (OPT-001): AI init + OCR RAM probe chuyển từ main.dart (khởi động
    // eager) sang trigger khi mở bảng model — facade.initializeAsync()
    // idempotent (no-op nếu đã init); OCR probe chỉ cần số RAM để hiển thị.
    unawaited(facade.initializeAsync());
    unawaited(
      OcrService.instance.probeCapabilities().then((caps) {
        final bytes = caps.totalRamBytes;
        // Chỉ ghi khi native trả số ĐO ĐƯỢC; probe lỗi / nền tảng không hỗ
        // trợ KHÔNG được xoá số RAM đã đo trước đó trong phiên.
        if (bytes != null && bytes > 0) {
          facade.setMeasuredTotalRamBytes(bytes);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.4,
      maxChildSize: 0.94,
      // RAM probe + restore profile chạy bất đồng bộ: lắng nghe facade để
      // verdict từng dòng đổi ngay khi số RAM đo được về tới (trước đây sheet
      // chỉ build 1 lần nên dễ giữ verdict lúc chưa có RAM).
      builder: (context, controller) => ListenableBuilder(
        listenable: facade,
        builder: (context, _) => ListView(
          key: const Key('ai-model-options-sheet'),
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              context.uiText('Chọn model AI phù hợp thiết bị'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              context.uiText(
                'Gợi ý theo RAM, không phải cam kết model chạy an toàn. '
                'App không tự tải model — bạn tự import file .gguf.',
              ),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            _MeasuredFacts(facade: facade),
            const SizedBox(height: 12),
            ...AiLocalProfile.values.map(
              (profile) => _ProfileTile(
                profile: profile,
                facade: facade,
                selected: facade.selectedLocalProfile == profile,
                recommended: facade.effectiveLocalProfile == profile &&
                    facade.selectedLocalProfile == null,
                onSelected: () => facade.selectLocalProfile(
                  facade.selectedLocalProfile == profile ? null : profile,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.uiText('Model cụ thể theo nhóm'),
              key: const Key('ai-local-model-catalog-title'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              context.uiText(
                'App không tự tải: mở trang nguồn, tải đúng file Q4_K_M về '
                'máy rồi import .gguf.',
              ),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            for (final profile in AiLocalProfile.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 2),
                child: Text(
                  context.uiText(_profileGroupTitle(profile)),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              // KHÔNG lọc ẩn model tooLarge: user cần thấy model nào máy mình
              // không chạy được và vì sao.
              for (final spec in AiLocalModelCatalog.forProfile(profile))
                _CatalogModelTile(
                  spec: spec,
                  verdict: spec.assessFit(
                    totalRamBytes: facade.measuredTotalRamBytes,
                    requestedProfile: facade.selectedLocalProfile,
                  ),
                  profileSelected: facade.selectedLocalProfile == spec.profile,
                  onSelectProfile: () => facade.selectLocalProfile(
                    facade.selectedLocalProfile == spec.profile
                        ? null
                        : spec.profile,
                  ),
                ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                context.uiText(
                  'Nơi import: nút model trên màn AI Chat hoặc mục '
                  'Quản lý Model AI trên Trang chủ.',
                ),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const _ExpansionNote(
              title: 'Giới hạn đo lường & nóng máy',
              lines: [
                'TỔNG RAM thiết bị: đo qua native Android. RAM ĐANG TRỐNG '
                    'không có số liệu trên hầu hết nền tảng.',
                'RAM đỉnh bên trên là ước tính từ kích thước file, không đo thực tế.',
                'iOS/desktop/web/kênh native cũ không trả số RAM ⇒ app chỉ '
                    'gợi ý profile nhẹ, model lớn cần xác nhận.',
                'Xác nhận rủi ro chỉ nới mức cần xác nhận; model vượt trần '
                    'RAM đo được (tooLarge) vẫn bị chặn.',
                'App chưa đo nhiệt độ máy. Khi có ≥2 tác vụ nặng chạy cùng lúc '
                    '(chat local + dịch/STT offline) sẽ hiện cảnh báo; hãy đợi bớt '
                    'một tác vụ để máy nguội.',
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _profileGroupTitle(AiLocalProfile profile) => switch (profile) {
      AiLocalProfile.lite => 'Nhóm Nhẹ',
      AiLocalProfile.balanced => 'Nhóm Cân bằng',
      AiLocalProfile.full => 'Nhóm Đầy đủ',
    };

String _profileShortName(BuildContext context, AiLocalProfile profile) =>
    context.uiText(switch (profile) {
      AiLocalProfile.lite => 'Nhẹ',
      AiLocalProfile.balanced => 'Cân bằng',
      AiLocalProfile.full => 'Đầy đủ',
    });

/// Mở TRANG NGUỒN đã xác minh trong trình duyệt ngoài (không tải trong app).
Future<void> _openModelSourcePage(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (opened || !context.mounted) return;
  final message = context
      .uiText('Không mở được trình duyệt — hãy tự mở đường dẫn này: {value0}')
      .replaceAll('{value0}', url);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

class _MeasuredFacts extends StatelessWidget {
  final AiServiceFacade facade;
  const _MeasuredFacts({required this.facade});

  @override
  Widget build(BuildContext context) {
    final ram = facade.measuredTotalRamBytes;
    final fileBytes = facade.modelSizeBytes;
    final verdict = facade.lastModelFitVerdict;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FactRow(
              label: 'Tổng RAM (ĐO ĐƯỢC)',
              value: ram == null
                  ? context.uiText('Không có số liệu từ nền tảng')
                  : formatAiMemoryMb(ram),
            ),
            _FactRow(
              label: 'Ưu tiên hiện tại',
              value: facade.selectedLocalProfile == null
                  ? context.uiText('Tự theo RAM')
                  : facade.selectedLocalProfile!.id,
            ),
            _FactRow(
              label: 'File model hiện tại (ĐO ĐƯỢC)',
              value: fileBytes == null
                  ? context.uiText('Chưa có model local')
                  : formatAiMemoryMb(fileBytes),
            ),
            if (verdict?.estimatedPeakBytes != null)
              _FactRow(
                label: 'RAM đỉnh (ƯỚC TÍNH)',
                value: formatAiMemoryMb(verdict!.estimatedPeakBytes!),
              ),
            if (verdict != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  context.uiText(
                    switch (verdict.status) {
                      AiModelFitStatus.fit => 'Nằm trong ngưỡng gợi ý',
                      AiModelFitStatus.needsConfirmation =>
                        'Cần xác nhận trước khi nạp',
                      AiModelFitStatus.tooLarge =>
                        'Vượt ngưỡng RAM đo được — đã chặn',
                    },
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    // `danger` (4.32:1) không đủ cho chữ trên modal: chữ lý
                    // do chặn dùng textPrimary; success / warning ≥ 4.5:1.
                    color: switch (verdict.status) {
                      AiModelFitStatus.fit => AppColors.success,
                      AiModelFitStatus.needsConfirmation => AppColors.warning,
                      AiModelFitStatus.tooLarge => AppColors.textPrimary,
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  final String label;
  final String value;
  const _FactRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.uiText(label),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Text(value, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final AiLocalProfile profile;
  final AiServiceFacade facade;
  final bool selected;
  final bool recommended;
  final VoidCallback onSelected;

  const _ProfileTile({
    required this.profile,
    required this.facade,
    required this.selected,
    required this.recommended,
    required this.onSelected,
  });

  // MB cùng quy ước MiB với cột `{value1} MB tải` của catalog bên dưới;
  // GB ở RAM đỉnh là GiB từ `formatAiEstimatedPeakGb`. Bỏ ví dụ cũ xếp
  // Qwen 3B vào nhóm Nhẹ.
  static const _ranges = {
    AiLocalProfile.lite: 'File ~770–1629 MB · RAM đỉnh ước tính ~1.3–2.4 GB',
    AiLocalProfile.balanced:
        'File ~1926–2282 MB · RAM đỉnh ước tính ~2.7–3.2 GB',
    AiLocalProfile.full:
        'File ~4170–4466 MB · RAM đỉnh ước tính ~5.5–5.8 GB',
  };

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      key: Key('ai-profile-${profile.id}'),
      selected: selected,
      onTap: onSelected,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: 18,
        color: selected ? AppColors.success : null,
      ),
      title: Text(
        context.uiText(
          switch (profile) {
            AiLocalProfile.lite => 'Nhẹ — máy ít RAM / dùng hàng ngày',
            AiLocalProfile.balanced => 'Cân bằng — máy tầm trung',
            AiLocalProfile.full => 'Đầy đủ — máy nhiều RAM, cần tốc độ',
          },
        ),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.uiText(_ranges[profile]!),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          if (recommended)
            Text(
              context.uiText('Khuyến nghị theo RAM'),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
      trailing: selected
          ? Icon(Icons.check, size: 16, color: Theme.of(context).primaryColor)
          : null,
    );
  }
}

/// Một dòng = một model cụ thể trong [AiLocalModelCatalog].
///
/// Không tự tải model: nút trailing chỉ mở trang nguồn đã kiểm để user tự
/// tải `.gguf`. Khi [AiModelFitVerdict.isBlocked] (`tooLarge`), nút nguồn bị
/// vô hiệu (`onPressed == null`) và chạm dòng chỉ giải thích lý do chặn.
class _CatalogModelTile extends StatelessWidget {
  final AiLocalModelSpec spec;
  final AiModelFitVerdict verdict;
  final bool profileSelected;
  final VoidCallback onSelectProfile;

  const _CatalogModelTile({
    required this.spec,
    required this.verdict,
    required this.profileSelected,
    required this.onSelectProfile,
  });

  @override
  Widget build(BuildContext context) {
    final blocked = verdict.isBlocked;
    final sourceUrl = spec.verifiedSourceUrl;
    final peakBytes =
        verdict.estimatedPeakBytes ?? estimateAiPeakRamBytes(spec.approxFileBytes);
    final peakGb = formatAiEstimatedPeakGb(peakBytes);

    final sizeLine = context
        .uiText('≈ {value0} GB RAM đỉnh (ước tính) · {value1} MB tải')
        .replaceAll('{value0}', peakGb)
        .replaceAll('{value1}', '${spec.approxFileMB}');

    final (verdictLabel, verdictColor, verdictIcon, iconColor) =
        switch (verdict.status) {
      AiModelFitStatus.tooLarge => (
          context.uiText('Vượt ngưỡng RAM đo được — đã chặn tải'),
          // `AppColors.danger` 4.32:1 trên modal: chỉ dùng cho ICON; chữ dùng
          // textPrimary để giữ tương phản AA theo design-tokens quy tắc #5.
          AppColors.textPrimary,
          Icons.block,
          AppColors.danger,
        ),
      AiModelFitStatus.needsConfirmation => (
          context.uiText(
            verdict.reasonCode == 'memory_unknown'
                ? 'Chưa đo được RAM — cần xác nhận trước khi nạp'
                : 'Lớn hơn ngưỡng gợi ý — cần xác nhận trước khi nạp',
          ),
          AppColors.warning,
          Icons.warning_amber_rounded,
          AppColors.warning,
        ),
      AiModelFitStatus.fit =>
        verdict.evidence == AiMemoryEvidence.measuredTotalRam
            ? (
                context.uiText('Nằm trong ngưỡng gợi ý'),
                AppColors.success,
                Icons.check_circle_outline,
                AppColors.success,
              )
            : (
                context.uiText('Chưa có số liệu RAM — xếp tạm theo mức nhẹ'),
                AppColors.textSecondary,
                Icons.info_outline,
                AppColors.textMuted,
              ),
    };

    final ramBytes = verdict.totalRamBytes;
    final blockReason = !blocked
        ? null
        : context
            .uiText(
              'RAM đo được {value0}; file ~{value1} MB vượt trần máy này '
              '(đỉnh ước tính ~{value2} GB). Khuyến nghị nhóm {value3}.',
            )
            .replaceAll(
              '{value0}',
              ramBytes == null ? '?' : formatAiMemoryMb(ramBytes),
            )
            .replaceAll('{value1}', '${spec.approxFileMB}')
            .replaceAll('{value2}', peakGb)
            .replaceAll(
              '{value3}',
              _profileShortName(context, verdict.recommendedProfile),
            );

    final tooltip = blocked
        ? context.uiText('Đã chặn tải: vượt ngưỡng RAM đo được')
        : sourceUrl == null
            ? context.uiText('Nguồn model chưa xác minh')
            : context.uiText('Mở trang nguồn để tự tải .gguf');

    return ListTile(
      key: Key('ai-local-model-${spec.id}'),
      dense: true,
      selected: profileSelected && !blocked,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () {
        if (blocked) {
          final reason = blockReason;
          if (reason != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(reason)),
            );
          }
          return;
        }
        onSelectProfile();
      },
      leading: Icon(
        verdictIcon,
        size: 20,
        color: iconColor,
      ),
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(
            spec.displayName,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (spec.isCurrentDefault)
            Text(
              '(${context.uiText('Mặc định')})',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.jade,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${spec.parameterLabel} · ${spec.quant} · ${spec.license}',
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          Text(
            sizeLine,
            key: Key('ai-model-size-${spec.id}'),
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            verdictLabel,
            key: Key('ai-model-verdict-${spec.id}'),
            style: TextStyle(
              fontSize: 11,
              color: verdictColor,
              fontWeight: blocked ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          if (blockReason != null)
            Text(
              blockReason,
              key: Key('ai-model-block-reason-${spec.id}'),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          if (sourceUrl != null)
            Text(
              context
                  .uiText('File cần tải: {value0}')
                  .replaceAll('{value0}', spec.fileName),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            )
          else
            Text(
              context.uiText('URL nguồn: chưa xác minh'),
              key: Key('ai-model-unverified-${spec.id}'),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.warning,
              ),
            ),
        ],
      ),
      trailing: IconButton(
        key: Key('ai-model-source-${spec.id}'),
        tooltip: tooltip,
        color: AppColors.jade,
        disabledColor: blocked ? AppColors.danger : AppColors.textMuted,
        icon: Icon(blocked ? Icons.block : Icons.open_in_new, size: 20),
        onPressed: blocked || sourceUrl == null
            ? null
            : () => _openModelSourcePage(context, sourceUrl),
      ),
    );
  }
}

class _ExpansionNote extends StatelessWidget {
  final String title;
  final List<String> lines;
  const _ExpansionNote({required this.title, required this.lines});

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(context.uiText(title), style: const TextStyle(fontSize: 13)),
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              context.uiText(line),
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}
