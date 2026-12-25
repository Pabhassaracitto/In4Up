// lib/features/tts/voice_metadata_display.dart
//
// VIENEU-VOICE-INFO-001 (THƯ-45) — MỘT chỗ duy nhất biến metadata giọng thành
// chữ hiển thị (giới tính · miền · phong cách · gợi ý dùng), dùng chung cho
// mọi lối chọn giọng đang hoạt động:
//   * `_VieneuVoicePicker` (Cài đặt › Giọng đọc VieNeu-TTS)
//   * `voice_picker_sheet.dart` (bottom sheet của Tab Đọc + thanh chọn nhanh)
//
// Vì sao phải dùng chung: bản cũ mỗi màn tự ghép chuỗi. Màn Cài đặt chỉ hiện
// tên; bottom sheet hiện `language · gender · neural` — với giọng VieNeu thì
// `gender` là 'unknown' nên người dùng đọc thấy chữ «unknown», còn Piper thì
// in «neural · neural» vì engine nhét cờ neural vào trường gender. Không chỗ
// nào nói được «giọng này nam/nữ, miền nào, hợp đọc gì».
//
// Luật hiển thị (đúng yêu cầu Owner):
//   * Chỉ hiện thuộc tính mà NGUỒN có. Thiếu ⇒ một câu «chưa có thông tin»,
//     không đoán từ tên/locale/ID, không tự gán đặc điểm nghe chủ quan.
//   * Gợi ý công dụng là GỢI Ý THEO NHÃN của nhà phát hành (`tu_nhien`,
//     `doc_truyen`, `tin_tuc`) — không phải khẳng định giọng chỉ dùng được
//     cho một loại nội dung.
//   * Không bao giờ hiện ID lưu trữ (`minh_quan_pro`, `preset_…`) như tên.

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up_stt/tts/vieneu_tts_paths.dart'
    show kVieneuDefaultVoiceId, kVieneuDefaultVoiceName;
import 'package:in4up_stt/tts/vieneu_voice_metadata.dart';

import 'engines/tts_engine.dart' show TtsVoice;

/// Một thuộc tính giọng đã xác định được nguồn. Enum (không phải chuỗi) để
/// test khoá được đúng tập nhãn, và để không có đường nào lọt chuỗi lạ ra UI.
enum VoiceAttribute {
  genderMale,
  genderFemale,
  regionNorth,
  regionCentral,
  regionSouth,
  styleNatural,
  styleStorytelling,
  styleNews,
}

/// Nhãn tiếng Việt (nguồn i18n) của từng thuộc tính.
///
/// Đây là các chuỗi được khai trong `tool/priority_native_pack.json` với đủ
/// 8 locale (en, hi, zh, zh_TW, si, my, th, ja) — locale khác rơi về English
/// theo quy tắc vàng #5, KHÔNG bao giờ rơi về tiếng Việt.
String voiceAttributeSource(VoiceAttribute attribute) => switch (attribute) {
      VoiceAttribute.genderMale => 'Giọng nam',
      VoiceAttribute.genderFemale => 'Giọng nữ',
      VoiceAttribute.regionNorth => 'Miền Bắc',
      VoiceAttribute.regionCentral => 'Miền Trung',
      VoiceAttribute.regionSouth => 'Miền Nam',
      VoiceAttribute.styleNatural => 'Phong cách tự nhiên',
      VoiceAttribute.styleStorytelling => 'Phong cách kể chuyện',
      VoiceAttribute.styleNews => 'Phong cách tin tức',
    };

/// Nhãn «chưa có thông tin» — dùng khi nguồn không khai giới tính/miền/phong
/// cách. Không bao giờ thay bằng suy đoán.
const String kVoiceMetadataUnknownSource =
    'Chưa có thông tin về giọng (giới tính, miền, phong cách)';

/// Nhãn cho giọng do người dùng tự tạo/clone.
const String kVoiceUserCreatedSource = 'Giọng do bạn tạo';

/// Gợi ý công dụng theo ĐÚNG nhãn phong cách của nhà phát hành.
String? voiceUsageHintSource(VieneuVoiceStyle style) => switch (style) {
      VieneuVoiceStyle.natural => 'Gợi ý: nghe và đọc thông thường',
      VieneuVoiceStyle.storytelling => 'Gợi ý: truyện và bài kể dài',
      VieneuVoiceStyle.news => 'Gợi ý: bản tin và thông báo',
      VieneuVoiceStyle.unknown => null,
    };

/// Kết quả suy nhãn THUẦN LOGIC của một giọng (không cần BuildContext) —
/// tách khỏi widget để test chạy trên VM.
class VoiceLabelSet {
  const VoiceLabelSet({
    required this.attributes,
    required this.usageStyle,
    required this.hasCatalogMetadata,
    required this.isUserCreated,
  });

  /// Thuộc tính nguồn khai (rỗng ⇒ phải hiện «chưa có thông tin»).
  final List<VoiceAttribute> attributes;

  /// Phong cách dùng để chọn câu gợi ý (null ⇒ không gợi ý gì).
  final VieneuVoiceStyle usageStyle;

  /// Có metadata từ catalog có thẩm quyền (gói giọng), không phải suy đoán.
  final bool hasCatalogMetadata;

  /// Giọng do người dùng tạo/clone (dữ liệu của người dùng, không phân loại).
  final bool isUserCreated;

  bool get isEmpty => attributes.isEmpty;
}

/// Suy nhãn từ [voice]. Chỉ đọc dữ liệu engine/catalog đã đặt vào
/// [TtsVoice]; không suy từ tên, ID hay locale.
VoiceLabelSet voiceLabelSetFor(TtsVoice voice) {
  final gender = VieneuVoiceGender.parse(voice.gender);
  final region = VieneuVoiceRegion.parse(voice.region);
  final style = VieneuVoiceStyle.parse(voice.style);
  final attributes = <VoiceAttribute>[
    if (gender == VieneuVoiceGender.male) VoiceAttribute.genderMale,
    if (gender == VieneuVoiceGender.female) VoiceAttribute.genderFemale,
    if (region == VieneuVoiceRegion.north) VoiceAttribute.regionNorth,
    if (region == VieneuVoiceRegion.central) VoiceAttribute.regionCentral,
    if (region == VieneuVoiceRegion.south) VoiceAttribute.regionSouth,
    if (style == VieneuVoiceStyle.natural) VoiceAttribute.styleNatural,
    if (style == VieneuVoiceStyle.storytelling)
      VoiceAttribute.styleStorytelling,
    if (style == VieneuVoiceStyle.news) VoiceAttribute.styleNews,
  ];
  return VoiceLabelSet(
    attributes: List<VoiceAttribute>.unmodifiable(attributes),
    usageStyle: style,
    hasCatalogMetadata: voice.voiceProfile != null,
    isUserCreated: voice.origin == 'cloned',
  );
}

/// Hàm dịch một chuỗi nguồn tiếng Việt. UI truyền `context.uiText`; test/logic
/// thuần truyền `AppUITranslations.translate` để chạy được trên VM.
typedef VoiceTextTranslator = String Function(String source);

String _identity(String source) => source;

/// Chuỗi thuộc tính đã dịch, nối bằng ` · `. Rỗng khi không có thông tin.
String voiceAttributesText(VoiceLabelSet labels,
        [VoiceTextTranslator translate = _identity]) =>
    labels.attributes
        .map((attribute) => translate(voiceAttributeSource(attribute)))
        .join(' · ');

/// Dòng metadata hoàn chỉnh cho một giọng — KHÔNG BAO GIỜ rỗng:
/// có dữ liệu ⇒ «Giọng nam · Miền Bắc · Phong cách tự nhiên»;
/// giọng người dùng tạo ⇒ «Giọng do bạn tạo»;
/// không có gì ⇒ «Chưa có thông tin về giọng (…)».
String voiceMetadataLineFor(TtsVoice voice,
    [VoiceTextTranslator translate = _identity]) {
  final labels = voiceLabelSetFor(voice);
  if (labels.attributes.isNotEmpty) {
    return voiceAttributesText(labels, translate);
  }
  if (labels.isUserCreated) return translate(kVoiceUserCreatedSource);
  return translate(kVoiceMetadataUnknownSource);
}

/// Dòng gợi ý công dụng (chỉ khi nguồn có nhãn phong cách). Trả `null` khi
/// không có — UI ẩn hẳn thay vì bịa.
String? voiceUsageHintFor(TtsVoice voice,
    [VoiceTextTranslator translate = _identity]) {
  final hint = voiceUsageHintSource(voiceLabelSetFor(voice).usageStyle);
  return hint == null ? null : translate(hint);
}

/// Nhãn kỹ thuật của engine/ngôn ngữ cho dòng phụ thứ hai (`vi-VN · neural`).
/// Giữ mã ngôn ngữ thô (dữ liệu engine, không phải chrome) như bản cũ.
String voiceTechnicalLine(TtsVoice voice) => [
      if (voice.language.trim().isNotEmpty) voice.language.trim(),
      if (voice.isNeural) 'neural',
    ].join(' · ');

/// Dòng phụ thứ hai của một mục chọn giọng: thông tin kỹ thuật + gợi ý công
/// dụng (khi nguồn có nhãn phong cách). Không bao giờ rỗng nếu engine có
/// ngôn ngữ hoặc cờ neural.
String voiceSecondaryLineFor(TtsVoice voice,
    [VoiceTextTranslator translate = _identity]) {
  final hint = voiceUsageHintFor(voice, translate);
  return [
    voiceTechnicalLine(voice),
    if (hint != null) hint,
  ].where((part) => part.isNotEmpty).join(' · ');
}

// ── Bản dùng BuildContext (mọi widget trong app gọi các hàm này) ────────────

String voiceMetadataLine(BuildContext context, TtsVoice voice) =>
    voiceMetadataLineFor(voice, context.uiText);

String? voiceUsageHintText(BuildContext context, TtsVoice voice) =>
    voiceUsageHintFor(voice, context.uiText);

String voiceSecondaryLine(BuildContext context, TtsVoice voice) =>
    voiceSecondaryLineFor(voice, context.uiText);

/// Tên hiển thị của một ID giọng ĐÃ LƯU, khi chưa tra được catalog.
///
/// Vì sao cần: người dùng đọc thấy `minh_quan_pro` / `preset_Trúc Ly` trong
/// thanh chọn giọng nhanh và dòng «Ghi đè theo nơi đọc» — ID lưu trữ lộ ra UI.
/// Với VieNeu ta biết chính xác luật ID (`minh_quan_pro` = «Hải Đăng»,
/// `preset_<tên>` = `<tên>`), nên quy đổi được mà KHÔNG cần đọc đĩa.
/// Engine khác: ID thường trùng tên (Piper) hoặc cần catalog (Edge) ⇒ trả
/// nguyên ID, không đoán.
String storedVoiceDisplayName(String engineId, String? voiceId) {
  final raw = voiceId?.trim() ?? '';
  if (raw.isEmpty) return '';
  if (engineId != 'vieneu_tts') return raw;
  if (raw == kVieneuDefaultVoiceId) return kVieneuDefaultVoiceName;
  const presetPrefix = 'preset_';
  if (raw.startsWith(presetPrefix) && raw.length > presetPrefix.length) {
    return raw.substring(presetPrefix.length);
  }
  return raw;
}

/// Dấu giới tính CHỈ khi nguồn khai. Bản cũ dùng `gender == 'male' ? ♂ : ♀`
/// nên mọi giọng thiếu dữ liệu bị gắn ♀ — đó là bịa thông tin.
String voiceGenderMark(TtsVoice voice) => switch (
        VieneuVoiceGender.parse(voice.gender)) {
      VieneuVoiceGender.male => '♂',
      VieneuVoiceGender.female => '♀',
      VieneuVoiceGender.unknown => '',
    };

/// Hàng chip thuộc tính — dùng ở nơi có chỗ (Cài đặt), tự xuống dòng khi chữ
/// lớn/màn hẹp. Không tương tác nên không cần vùng chạm.
class VoiceAttributeChips extends StatelessWidget {
  const VoiceAttributeChips({super.key, required this.voice});

  final TtsVoice voice;

  @override
  Widget build(BuildContext context) {
    final labels = voiceLabelSetFor(voice);
    final text = voiceMetadataLine(context, voice);
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final attribute in labels.attributes)
            _VoiceAttributeChip(label: voiceAttributeSource(attribute)),
          if (labels.attributes.isEmpty)
            _VoiceAttributeChip(
              label: labels.isUserCreated
                  ? kVoiceUserCreatedSource
                  : kVoiceMetadataUnknownSource,
              muted: true,
            ),
        ],
      ),
    );
  }
}

class _VoiceAttributeChip extends StatelessWidget {
  const _VoiceAttributeChip({required this.label, this.muted = false});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = muted ? AppColors.textMuted : AppColors.accentRead;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: muted ? 0.06 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          height: 1.25,
          color: muted ? AppColors.textMuted : null,
        ),
      ),
    );
  }
}
