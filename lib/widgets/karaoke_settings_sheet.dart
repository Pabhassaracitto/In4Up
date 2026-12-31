// lib/widgets/karaoke_settings_sheet.dart
//
// Bottom sheet tuỳ chỉnh hiển thị karaoke: cỡ chữ, màu sắc, căn lề,
// và 2 trục phụ đề Gốc × Dịch (Design 3 — rõ → mờ → ẩn từng lớp,
// kế thừa TranscriptVisibility của tab Viết).

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:provider/provider.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';

class KaraokeSettingsSheet extends StatefulWidget {
  const KaraokeSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showAppGlassModalSheet(
      context: context,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      isScrollControlled: true,
      builder: (_) => const SafeArea(
        top: false,
        child: KaraokeSettingsSheet(),
      ),
    );
  }

  @override
  State<KaraokeSettingsSheet> createState() => _KaraokeSettingsSheetState();
}

class _KaraokeSettingsSheetState extends State<KaraokeSettingsSheet> {
  late KaraokeStyle _draft;

  @override
  void initState() {
    super.initState();
    _draft = context.read<KaraokeSettingsProvider>().style;
  }

  void _save() {
    context.read<KaraokeSettingsProvider>().update(_draft);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Tuỳ chỉnh karaoke',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
            const SizedBox(height: 16),
            _label(context.uiText('Kiểu hiển thị lời')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(context.uiText('Chỉ dòng hiện hành')),
                  selected: _draft.displayMode == KaraokeDisplayMode.currentLineOnly,
                  onSelected: (_) => setState(() => _draft = _draft.copyWith(
                    displayMode: KaraokeDisplayMode.currentLineOnly,
                  )),
                ),
                ChoiceChip(
                  label: Text(context.uiText('Dòng khác mờ và nhỏ')),
                  selected: _draft.displayMode == KaraokeDisplayMode.context,
                  onSelected: (_) => setState(() => _draft = _draft.copyWith(
                    displayMode: KaraokeDisplayMode.context,
                  )),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Cỡ chữ dòng đang phát
            _label('Cỡ chữ (dòng đang phát)'),
            Slider(
              value: _draft.fontSize,
              min: 12,
              max: 32,
              divisions: 20,
              label: _draft.fontSize.toStringAsFixed(0),
              onChanged: (v) => setState(() => _draft =
                  _draft.copyWith(fontSize: v)),
            ),
            _label('Cỡ chữ (dòng không phát)'),
            Slider(
              value: _draft.inactiveFontSize,
              min: 10,
              max: 24,
              divisions: 14,
              label: _draft.inactiveFontSize.toStringAsFixed(0),
              onChanged: (v) => setState(() =>
                  _draft = _draft.copyWith(inactiveFontSize: v)),
            ),

            // Căn lề
            _label('Căn lề'),
            SegmentedButton<TextAlign>(
              segments: const [
                ButtonSegment(
                    value: TextAlign.left,
                    label: Text('Trái', style: TextStyle(fontSize: 12))),
                ButtonSegment(
                    value: TextAlign.center,
                    label: Text('Giữa', style: TextStyle(fontSize: 12))),
                ButtonSegment(
                    value: TextAlign.right,
                    label: Text('Phải', style: TextStyle(fontSize: 12))),
              ],
              selected: {_draft.textAlign},
              onSelectionChanged: (s) =>
                  setState(() => _draft = _draft.copyWith(textAlign: s.first)),
            ),

            // Design 3 — 2 trục độc lập Gốc × Dịch, mỗi trục rõ → mờ → ẩn
            // (kế thừa TranscriptVisibility / WRITE-TRANSLATE-001). Icon +
            // tooltip tái dùng chuỗi đã có đủ 8 locale trong priority pack —
            // không thêm chrome tiếng Việt trần (Golden Rule #5).
            _label(context.uiText('Bản gốc')),
            _LayerVisibilitySegmented(
              value: _draft.sourceVisibility,
              onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(sourceVisibility: v)),
            ),
            const SizedBox(height: 8),
            _label(context.uiText('Bản dịch')),
            _LayerVisibilitySegmented(
              value: _draft.translationVisibility,
              onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(translationVisibility: v)),
            ),
            const SizedBox(height: 8),

            // Preset nhanh — cùng từ vựng với chip "Luyện nghe" của tab Đọc
            // (read_bottom_dock): Song ngữ / Luyện nghe / Chép chính tả.
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(context.uiText('Song ngữ')),
                  selected: _draft.sourceVisibility ==
                          SubtitleVisibility.clear &&
                      _draft.translationVisibility ==
                          SubtitleVisibility.clear,
                  onSelected: (_) => setState(() => _draft = _draft.copyWith(
                    sourceVisibility: SubtitleVisibility.clear,
                    translationVisibility: SubtitleVisibility.clear,
                  )),
                ),
                ChoiceChip(
                  label: Text(context.uiText('Luyện nghe')),
                  selected: _draft.sourceVisibility ==
                          SubtitleVisibility.blurred &&
                      _draft.translationVisibility ==
                          SubtitleVisibility.hidden,
                  onSelected: (_) => setState(() => _draft = _draft.copyWith(
                    sourceVisibility: SubtitleVisibility.blurred,
                    translationVisibility: SubtitleVisibility.hidden,
                  )),
                ),
                ChoiceChip(
                  label: Text(context.uiText('Chép chính tả')),
                  selected: _draft.sourceVisibility ==
                          SubtitleVisibility.hidden &&
                      _draft.translationVisibility ==
                          SubtitleVisibility.hidden,
                  onSelected: (_) => setState(() => _draft = _draft.copyWith(
                    sourceVisibility: SubtitleVisibility.hidden,
                    translationVisibility: SubtitleVisibility.hidden,
                  )),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // THƯ-53 — hiệu ứng lời động. Mặc định «Thường» (chữ thường, an
            // toàn); người dùng TỰ chọn, app không tự bật. Nhãn đi qua
            // `uiText` và đã có đủ 8 locale trong priority pack.
            _label(context.uiText('Hiệu ứng lời')),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final effect in LyricsEffectMode.values)
                  ChoiceChip(
                    label: Text(context.uiText(effect.labelSource)),
                    selected: _draft.lyricsEffect == effect,
                    onSelected: (_) => setState(
                      () => _draft = _draft.copyWith(lyricsEffect: effect),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                context
                    .uiText('Hiệu ứng tự tắt khi máy bật giảm chuyển động.'),
                style: TextStyle(color: Colors.grey[600], fontSize: 11),
              ),
            ),

            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Áp dụng'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.jade,
                foregroundColor: Colors.white,
              ),
            ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(s,
            style: const TextStyle(color: Colors.grey, fontSize: 12)),
      );
}

/// Ba mức rõ → mờ → ẩn cho MỘT lớp phụ đề. SegmentedButton icon (cùng
/// glyph với TranscriptCard tab Viết) + Tooltip bằng đúng chuỗi trạng thái
/// đã có 8 locale — không nhãn chữ mới, không chrome trần.
class _LayerVisibilitySegmented extends StatelessWidget {
  const _LayerVisibilitySegmented({
    required this.value,
    required this.onChanged,
  });

  final SubtitleVisibility value;
  final ValueChanged<SubtitleVisibility> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<SubtitleVisibility>(
      segments: [
        for (final state in SubtitleVisibility.values)
          ButtonSegment(
            value: state,
            icon: Tooltip(
              message: context.uiText(state.chromeLabel),
              child: Icon(state.icon, size: 18),
            ),
          ),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}
