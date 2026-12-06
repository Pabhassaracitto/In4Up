// Curated Piper voices for in-app download.
//
// PSRC-252 — danh sách này được đối chiếu với `voices.json` của
// https://huggingface.co/rhasspy/piper-voices (nhánh `main`, khảo sát
// 2026-11-19; MỞ RỘNG 2026-12-05: +7 giọng en_GB/en_US verify qua HF
// tree API — mỗi entry có đúng file .onnx + size byte trong ngày; kiểm lại
// 2026-12-09 cho PIPER-SRC-001 si_LK).
// Mọi `id` ở đây PHẢI là một key có thật trong voices.json:
//   ├── file ONNX:  <hfOnnxRel>
//   └── file config: <hfOnnxRel>.json
// Không thêm model "nghe tên giống có".
//
// ── NGÀY KIỂM NGUỒN NGOÀI: 2026-12-09 ────────────────────────────────────────
// PIPER-SRC-001 — lần kiểm này sửa một kết luận SAI của đợt 2026-11: Piper ĐÃ
// có giọng Sinhala `si_LK-google-medium` (HF commit `7d19129` "Add si_LK google
// voice and retrained hi_IN rohan (medium)", 2026-11-28) ⇒ `si_LK` đã RA khỏi
// [PiperVoiceCatalog.unavailableLanguages] và VÀO [PiperVoiceCatalog.all].
//
// Còn LẠI chưa có giọng bản xứ (kiểm 2026-12-09): my_MM (Burmese) · ta_LK
// (Tamil Sri Lanka). `si_LK` KHÔNG nằm trong `priorityLanguageCodes` — owner
// chưa chốt ưu tiên, nên giọng này ở nhóm "ngôn ngữ khác"
// ([PiperVoiceCatalog.more]) và vẫn tải được như mọi giọng khác.
//
// CÁCH KIỂM LẠI (không đoán, không tải model — chỉ đọc metadata HF):
//   # 1. Thư mục ngôn ngữ có tồn tại? 404 = Piper chưa có ngôn ngữ đó.
//   curl -s -o /dev/null -w '%{http_code}\n' \
//     https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/my
//   # 2. Ngôn ngữ có những biến thể quốc gia nào?
//   curl -s https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/ta
//   #    2026-12-09: chỉ `ta_IN` — KHÔNG có `ta_LK`.
//   # 3. Một giọng cụ thể: có `.onnx` + `.onnx.json` và `size` thật bao nhiêu?
//   curl -s https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/si/si_LK/google/medium
//   #    2026-12-09: .onnx 76.772.275 B (⇒ approxSizeMB 77) · .onnx.json 6.396 B.
//   # 4. Hoặc tra thẳng `voices.json` (263 kB) — key chính là `id`:
//   curl -s https://huggingface.co/rhasspy/piper-voices/raw/main/voices.json \
//     | grep -o '"si_LK[^"]*"'
// Sau MỖI lần kiểm: cập nhật ngày ở đây + sửa offer/list tương ứng, đừng để
// comment cũ nói sai sự thật (đúng lỗi mà PIPER-SRC-001 vừa sửa).
//
// Giọng không thuộc rhasspy (vd. Tiếng Việt từ `laonama/viet-pipertts`) ghi
// đè [PiperVoiceOffer.hfRepo] và trỏ [PiperVoiceOffer.hfOnnxRel] thẳng vào
// file trong repo đó — luồng tải [SherpaModelManager.downloadPiperBundle] vẫn
// dùng chung, chỉ khác URL gốc.
//
// Trình cài ưu tiên bundle k2-fsa (onnx+tokens+espeak), rồi mới tải thẳng
// HuggingFace onnx+json (xem `SherpaModelManager.downloadPiperBundle`). Vì vậy
// các bản `medium/x_low/low` của rhasspy đều dùng được ở đây.

/// Một giọng Piper có thật trên HuggingFace.
class PiperVoiceOffer {
  final String id;
  final String languageCode;
  final String languageLabelEn;
  final String quality;
  final String speaker;
  final String hfOnnxRel;

  /// HuggingFace repo chứa model (`owner/name`), mặc định là
  /// `rhasspy/piper-voices`. Dùng để tải các giọng Piper của repo khác
  /// (vd. `laonama/viet-pipertts`) mà vẫn qua chung luồng
  /// `SherpaModelManager.downloadPiperBundle`.
  final String hfRepo;

  /// Kích thước ~MB của file ONNX (làm tròn từ `size_bytes` của voices.json).
  /// Chỉ để hiển thị — KHÔNG phải mức RAM cần để chạy model.
  final int approxSizeMB;

  const PiperVoiceOffer({
    required this.id,
    required this.languageCode,
    required this.languageLabelEn,
    required this.quality,
    required this.speaker,
    required this.hfOnnxRel,
    this.hfRepo = 'rhasspy/piper-voices',
    this.approxSizeMB = 60,
  });

  /// Có nằm trong nhóm ngôn ngữ ưu tiên hay không (UI gom nhóm, không cần
  /// cờ `featured` rời rạc như bản cũ).
  bool get isPriority =>
      PiperVoiceCatalog.priorityLanguageCodes.contains(languageCode);

  String get hfOnnxUrl =>
      'https://huggingface.co/$hfRepo/resolve/main/$hfOnnxRel';

  String get hfJsonUrl => '$hfOnnxUrl.json';

  /// Piper's published speaker-zero sample, when present. Some upstream
  /// voices have no sample; callers must handle network/404 errors.
  String get hfSampleUrl {
    final dir = hfOnnxRel.substring(0, hfOnnxRel.lastIndexOf('/'));
    return 'https://huggingface.co/$hfRepo/resolve/main/$dir/samples/speaker_0.mp3';
  }

  /// Trang tree của repo chứa model (dùng cho link "xem trên HuggingFace").
  String get hfTreeUrl =>
      'https://huggingface.co/$hfRepo/tree/main/${hfOnnxRel.substring(0, hfOnnxRel.lastIndexOf('/'))}';
}

/// Ngôn ngữ người dùng thường hỏi nhưng Piper KHÔNG có giọng bản xứ.
/// [languageCode] là mã NGÔN NGỮ — không phải tên quốc gia (Sri Lanka có
/// Sinhala, Tamil và English; Myanmar có Burmese).
///
/// Kiểm lại **2026-12-09** (cách kiểm: 4 lệnh `curl` ở đầu file): `si_LK` ĐÃ
/// có giọng thật nên đã rời danh sách này; chỉ còn `my_MM` và `ta_LK`.
class PiperUnavailableLanguage {
  final String languageCode;
  final String languageLabelEn;

  const PiperUnavailableLanguage({
    required this.languageCode,
    required this.languageLabelEn,
  });
}

class PiperVoiceCatalog {
  PiperVoiceCatalog._();

  /// Ngôn ngữ hiển thị ở chế độ gọn. Có vài giọng bản xứ cho mỗi ngôn ngữ;
  /// `zh_CN` và `zh_TW` là hai mặt chữ — chỉ liệt kê `zh_CN` vì đây là mã có
  /// model thật trong piper-voices.
  ///
  /// PIPER-SRC-001 — `si_LK` CÓ giọng thật nhưng CỐ Ý không nằm ở đây: owner
  /// chưa chốt ưu tiên cho Sinhala, nên nó thuộc nhóm "ngôn ngữ khác". Muốn
  /// đưa lên nhóm gọn thì chỉ cần thêm `'si_LK'` vào danh sách này.
  static const List<String> priorityLanguageCodes = [
    'vi_VN',
    'en_US',
    'en_GB',
    'zh_CN',
    'hi_IN',
    'ja_JP',
    'th_TH',
  ];

  /// Không có giọng nào cho các mã này trong piper-voices — kiểm lại
  /// **2026-12-09** (lệnh `curl` ở đầu file). UI phải nói rõ để người dùng
  /// không tải nhầm model tiếng khác rồi tưởng là lỗi.
  static const List<PiperUnavailableLanguage> unavailableLanguages = [
    // 2026-12-09: HF không có thư mục `my/` nào (tree API trả 404).
    PiperUnavailableLanguage(
      languageCode: 'my_MM',
      languageLabelEn: 'Burmese (Myanmar)',
    ),
    // 2026-12-09: `ta/` chỉ có `ta_IN`; KHÔNG có `ta_LK`.
    PiperUnavailableLanguage(
      languageCode: 'ta_LK',
      languageLabelEn: 'Tamil (Sri Lanka)',
    ),
  ];

  static const List<PiperVoiceOffer> all = [
    // ── Tiếng Việt ────────────────────────────────────────────────────────
    PiperVoiceOffer(
      id: 'vi_VN-vais1000-medium',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'vais1000',
      hfOnnxRel: 'vi/vi_VN/vais1000/medium/vi_VN-vais1000-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-25hours_single-low',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'low',
      speaker: '25hours_single',
      hfOnnxRel: 'vi/vi_VN/25hours_single/low/vi_VN-25hours_single-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-vivos-x_low',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'x_low',
      speaker: 'vivos',
      hfOnnxRel: 'vi/vi_VN/vivos/x_low/vi_VN-vivos-x_low.onnx',
      approxSizeMB: 27,
    ),
    // ── Tiếng Việt (laonama/viet-pipertts) ────────────────────────────────
    // Giọng cộng đồng (single-speaker) từ https://huggingface.co/laonama/
    // viet-pipertts/tree/main/vn — mỗi file là một giọng, không theo quy
    // ước thư mục lồng của rhasspy, nên `hfOnnxRel` trỏ thẳng `vn/<tên>.onnx`
    // và `hfRepo` ghi đè repo gốc. `id` vẫn mang mã `vi_VN-` để giữ đúng quy
    // ước đặt tên giọng (discoverVoices dùng tên file làm id giọng ⇒ định
    // tuyến vi-VN hoạt động). Mọi model ~63.5MB (≈ medium).
    PiperVoiceOffer(
      id: 'vi_VN-adam1',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'adam1',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/adam1.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-calmwoman3688',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'calmwoman3688',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/calmwoman3688.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-kinhphat',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'kinhphat',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/kinhphat.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-maiphuong',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'maiphuong',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/maiphuong.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-manhdung',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'manhdung',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/manhdung.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-minhthu',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'minhthu',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/minhthu.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-mytam2',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'mytam2',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/mytam2.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-ngochuyen',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'ngochuyen',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/ngochuyen.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-ngochuyennew',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'ngochuyennew',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/ngochuyennew.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-ngocngan3701',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'ngocngan3701',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/ngocngan3701.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-vunga',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'vunga',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/vunga.onnx',
      approxSizeMB: 64,
    ),
    PiperVoiceOffer(
      id: 'vi_VN-yannew',
      languageCode: 'vi_VN',
      languageLabelEn: 'Vietnamese',
      quality: 'medium',
      speaker: 'yannew',
      hfRepo: 'laonama/viet-pipertts',
      hfOnnxRel: 'vn/yannew.onnx',
      approxSizeMB: 64,
    ),
    // ── Tiếng Anh ─────────────────────────────────────────────────────────
    PiperVoiceOffer(
      id: 'en_US-lessac-medium',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'medium',
      speaker: 'lessac',
      hfOnnxRel: 'en/en_US/lessac/medium/en_US-lessac-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_US-libritts_r-medium',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'medium',
      speaker: 'libritts_r',
      hfOnnxRel: 'en/en_US/libritts_r/medium/en_US-libritts_r-medium.onnx',
      approxSizeMB: 74,
    ),
    PiperVoiceOffer(
      id: 'en_US-amy-medium',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'medium',
      speaker: 'amy',
      hfOnnxRel: 'en/en_US/amy/medium/en_US-amy-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_US-ryan-medium',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'medium',
      speaker: 'ryan',
      hfOnnxRel: 'en/en_US/ryan/medium/en_US-ryan-medium.onnx',
      approxSizeMB: 60,
    ),
    // Mở rộng 2026-12-05 — bản `low` cùng speaker (size đo từ HF tree API:
    // 63.104.526 / 63.201.294 / 63.104.526 byte).
    PiperVoiceOffer(
      id: 'en_US-amy-low',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'low',
      speaker: 'amy',
      hfOnnxRel: 'en/en_US/amy/low/en_US-amy-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_US-lessac-low',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'low',
      speaker: 'lessac',
      hfOnnxRel: 'en/en_US/lessac/low/en_US-lessac-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_US-ryan-low',
      languageCode: 'en_US',
      languageLabelEn: 'English (US)',
      quality: 'low',
      speaker: 'ryan',
      hfOnnxRel: 'en/en_US/ryan/low/en_US-ryan-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-alan-medium',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'medium',
      speaker: 'alan',
      hfOnnxRel: 'en/en_GB/alan/medium/en_GB-alan-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-alba-medium',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'medium',
      speaker: 'alba',
      hfOnnxRel: 'en/en_GB/alba/medium/en_GB-alba-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-cori-medium',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'medium',
      speaker: 'cori',
      hfOnnxRel: 'en/en_GB/cori/medium/en_GB-cori-medium.onnx',
      approxSizeMB: 60,
    ),
    // Mở rộng 2026-12-05 — verify qua HF tree API (size byte trong ngày:
    // 63.104.526 / 63.104.526 / 63.221.984 / 76.774.323).
    PiperVoiceOffer(
      id: 'en_GB-alan-low',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'low',
      speaker: 'alan',
      hfOnnxRel: 'en/en_GB/alan/low/en_GB-alan-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-southern_english_female-low',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'low',
      speaker: 'southern_english_female',
      hfOnnxRel:
          'en/en_GB/southern_english_female/low/en_GB-southern_english_female-low.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-northern_english_male-medium',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'medium',
      speaker: 'northern_english_male',
      hfOnnxRel:
          'en/en_GB/northern_english_male/medium/en_GB-northern_english_male-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'en_GB-aru-medium',
      languageCode: 'en_GB',
      languageLabelEn: 'English (UK)',
      quality: 'medium',
      speaker: 'aru',
      hfOnnxRel: 'en/en_GB/aru/medium/en_GB-aru-medium.onnx',
      approxSizeMB: 73,
    ),
    // ── Tiếng Trung (giản thể) ────────────────────────────────────────────
    PiperVoiceOffer(
      id: 'zh_CN-huayan-medium',
      languageCode: 'zh_CN',
      languageLabelEn: 'Chinese (Mandarin, simplified)',
      quality: 'medium',
      speaker: 'huayan',
      hfOnnxRel: 'zh/zh_CN/huayan/medium/zh_CN-huayan-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'zh_CN-chaowen-medium',
      languageCode: 'zh_CN',
      languageLabelEn: 'Chinese (Mandarin, simplified)',
      quality: 'medium',
      speaker: 'chaowen',
      hfOnnxRel: 'zh/zh_CN/chaowen/medium/zh_CN-chaowen-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'zh_CN-xiao_ya-medium',
      languageCode: 'zh_CN',
      languageLabelEn: 'Chinese (Mandarin, simplified)',
      quality: 'medium',
      speaker: 'xiao_ya',
      hfOnnxRel: 'zh/zh_CN/xiao_ya/medium/zh_CN-xiao_ya-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'zh_CN-huayan-x_low',
      languageCode: 'zh_CN',
      languageLabelEn: 'Chinese (Mandarin, simplified)',
      quality: 'x_low',
      speaker: 'huayan',
      hfOnnxRel: 'zh/zh_CN/huayan/x_low/zh_CN-huayan-x_low.onnx',
      approxSizeMB: 20,
    ),
    // ── Tiếng Hindi ────────────────────────────────────────────────────────
    PiperVoiceOffer(
      id: 'hi_IN-pratham-medium',
      languageCode: 'hi_IN',
      languageLabelEn: 'Hindi',
      quality: 'medium',
      speaker: 'pratham',
      hfOnnxRel: 'hi/hi_IN/pratham/medium/hi_IN-pratham-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'hi_IN-priyamvada-medium',
      languageCode: 'hi_IN',
      languageLabelEn: 'Hindi',
      quality: 'medium',
      speaker: 'priyamvada',
      hfOnnxRel: 'hi/hi_IN/priyamvada/medium/hi_IN-priyamvada-medium.onnx',
      approxSizeMB: 60,
    ),
    PiperVoiceOffer(
      id: 'hi_IN-rohan-medium',
      languageCode: 'hi_IN',
      languageLabelEn: 'Hindi',
      quality: 'medium',
      speaker: 'rohan',
      hfOnnxRel: 'hi/hi_IN/rohan/medium/hi_IN-rohan-medium.onnx',
      approxSizeMB: 60,
    ),
    // ── Tiếng Nhật / Thái ──────────────────────────────────────────────────
    PiperVoiceOffer(
      id: 'ja_JP-hi_fi_captain-medium',
      languageCode: 'ja_JP',
      languageLabelEn: 'Japanese',
      quality: 'medium',
      speaker: 'hi_fi_captain',
      hfOnnxRel: 'ja/ja_JP/hi_fi_captain/medium/ja_JP-hi_fi_captain-medium.onnx',
      approxSizeMB: 73,
    ),
    PiperVoiceOffer(
      id: 'th_TH-tsync2-medium',
      languageCode: 'th_TH',
      languageLabelEn: 'Thai',
      quality: 'medium',
      speaker: 'tsync2',
      hfOnnxRel: 'th/th_TH/tsync2/medium/th_TH-tsync2-medium.onnx',
      approxSizeMB: 60,
    ),
    // ── Tiếng Sinhala (Sri Lanka) ──────────────────────────────────────────
    // PIPER-SRC-001 — giọng CÓ THẬT (kiểm 2026-12-09):
    //   si/si_LK/google/medium/si_LK-google-medium.onnx       76.772.275 B
    //   si/si_LK/google/medium/si_LK-google-medium.onnx.json       6.396 B
    //   HF commit `7d19129` (2026-11-28) + thư mục `samples/` có mẫu nghe.
    // KHÔNG nằm trong `priorityLanguageCodes`: owner chưa chốt ưu tiên cho
    // Sinhala ⇒ hiện ở nhóm "ngôn ngữ khác" ([PiperVoiceCatalog.more]), tải
    // bằng đúng luồng chung (k2-fsa bundle trước, HF onnx+json sau).
    PiperVoiceOffer(
      id: 'si_LK-google-medium',
      languageCode: 'si_LK',
      languageLabelEn: 'Sinhala (Sri Lanka)',
      quality: 'medium',
      speaker: 'google',
      hfOnnxRel: 'si/si_LK/google/medium/si_LK-google-medium.onnx',
      approxSizeMB: 77,
    ),
    // ── Các ngôn ngữ khác (mở rộng) ───────────────────────────────────────
    PiperVoiceOffer(
      id: 'fr_FR-siwis-medium',
      languageCode: 'fr_FR',
      languageLabelEn: 'French',
      quality: 'medium',
      speaker: 'siwis',
      hfOnnxRel: 'fr/fr_FR/siwis/medium/fr_FR-siwis-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'de_DE-thorsten-medium',
      languageCode: 'de_DE',
      languageLabelEn: 'German',
      quality: 'medium',
      speaker: 'thorsten',
      hfOnnxRel: 'de/de_DE/thorsten/medium/de_DE-thorsten-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'es_ES-sharvard-medium',
      languageCode: 'es_ES',
      languageLabelEn: 'Spanish',
      quality: 'medium',
      speaker: 'sharvard',
      hfOnnxRel: 'es/es_ES/sharvard/medium/es_ES-sharvard-medium.onnx',
      approxSizeMB: 73,
    ),
    PiperVoiceOffer(
      id: 'ar_JO-kareem-medium',
      languageCode: 'ar_JO',
      languageLabelEn: 'Arabic',
      quality: 'medium',
      speaker: 'kareem',
      hfOnnxRel: 'ar/ar_JO/kareem/medium/ar_JO-kareem-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'bn_BD-google-medium',
      languageCode: 'bn_BD',
      languageLabelEn: 'Bengali',
      quality: 'medium',
      speaker: 'google',
      hfOnnxRel: 'bn/bn_BD/google/medium/bn_BD-google-medium.onnx',
      approxSizeMB: 73,
    ),
    PiperVoiceOffer(
      id: 'nl_NL-mls-medium',
      languageCode: 'nl_NL',
      languageLabelEn: 'Dutch',
      quality: 'medium',
      speaker: 'mls',
      hfOnnxRel: 'nl/nl_NL/mls/medium/nl_NL-mls-medium.onnx',
      approxSizeMB: 73,
    ),
    PiperVoiceOffer(
      id: 'pl_PL-darkman-medium',
      languageCode: 'pl_PL',
      languageLabelEn: 'Polish',
      quality: 'medium',
      speaker: 'darkman',
      hfOnnxRel: 'pl/pl_PL/darkman/medium/pl_PL-darkman-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'pt_BR-faber-medium',
      languageCode: 'pt_BR',
      languageLabelEn: 'Portuguese (BR)',
      quality: 'medium',
      speaker: 'faber',
      hfOnnxRel: 'pt/pt_BR/faber/medium/pt_BR-faber-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'ru_RU-irina-medium',
      languageCode: 'ru_RU',
      languageLabelEn: 'Russian',
      quality: 'medium',
      speaker: 'irina',
      hfOnnxRel: 'ru/ru_RU/irina/medium/ru_RU-irina-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'uk_UA-ukrainian_tts-medium',
      languageCode: 'uk_UA',
      languageLabelEn: 'Ukrainian',
      quality: 'medium',
      speaker: 'ukrainian_tts',
      hfOnnxRel:
          'uk/uk_UA/ukrainian_tts/medium/uk_UA-ukrainian_tts-medium.onnx',
      approxSizeMB: 73,
    ),
    PiperVoiceOffer(
      id: 'it_IT-paola-medium',
      languageCode: 'it_IT',
      languageLabelEn: 'Italian',
      quality: 'medium',
      speaker: 'paola',
      hfOnnxRel: 'it/it_IT/paola/medium/it_IT-paola-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'ko_KR-kss-medium',
      languageCode: 'ko_KR',
      languageLabelEn: 'Korean',
      quality: 'medium',
      speaker: 'kss',
      hfOnnxRel: 'ko/ko_KR/kss/medium/ko_KR-kss-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'tr_TR-dfki-medium',
      languageCode: 'tr_TR',
      languageLabelEn: 'Turkish',
      quality: 'medium',
      speaker: 'dfki',
      hfOnnxRel: 'tr/tr_TR/dfki/medium/tr_TR-dfki-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'sv_SE-nst-medium',
      languageCode: 'sv_SE',
      languageLabelEn: 'Swedish',
      quality: 'medium',
      speaker: 'nst',
      hfOnnxRel: 'sv/sv_SE/nst/medium/sv_SE-nst-medium.onnx',
    ),
    PiperVoiceOffer(
      id: 'fa_IR-gyro-medium',
      languageCode: 'fa_IR',
      languageLabelEn: 'Persian',
      quality: 'medium',
      speaker: 'gyro',
      hfOnnxRel: 'fa/fa_IR/gyro/medium/fa_IR-gyro-medium.onnx',
    ),
  ];

  /// Giọng ưu tiên — TẤT CẢ model của các ngôn ngữ ưu tiên, nhiều lựa chọn
  /// bản xứ cho mỗi ngôn ngữ. UI gom theo [languageCode] và mặc định GỘP.
  static List<PiperVoiceOffer> featured() => all.where((v) => v.isPriority).toList(growable: false);

  static List<PiperVoiceOffer> more() =>
      all.where((v) => !v.isPriority).toList(growable: false);

  /// Gom giọng theo mã ngôn ngữ, giữ thứ tự [languageCodes] nếu đưa vào
  /// (dùng để hiển thị ưu tiên trước, các ngôn ngữ còn lại theo thứ tự catalog).
  static Map<String, List<PiperVoiceOffer>> groupByLanguage(
    List<PiperVoiceOffer> offers, {
    List<String>? languageCodes,
  }) {
    final byLang = <String, List<PiperVoiceOffer>>{};
    for (final v in offers) {
      byLang.putIfAbsent(v.languageCode, () => []).add(v);
    }
    if (languageCodes == null) return byLang;
    final ordered = <String, List<PiperVoiceOffer>>{};
    for (final code in languageCodes) {
      final group = byLang.remove(code);
      if (group != null) ordered[code] = group;
    }
    ordered.addAll(byLang);
    return ordered;
  }

  static PiperVoiceOffer? byId(String id) {
    for (final v in all) {
      if (v.id == id) return v;
    }
    return null;
  }

  static String _norm(String code) =>
      code.trim().toLowerCase().replaceAll('-', '_');

  /// Khớp linh hoạt: `si_LK` == `si_LK`, và mã ngắn `si` khớp `si_LK`.
  static bool _codeMatches(String catalogCode, String query) {
    final o = _norm(catalogCode);
    final w = _norm(query);
    if (w.isEmpty) return false;
    if (o == w) return true;
    return o.split('_').first == w.split('_').first;
  }

  /// [languageCode] có giọng bản xứ TẢI ĐƯỢC trong catalog không.
  ///
  /// PSRC-260 — một cửa kiểm tra duy nhất để UI KHÔNG dựng một "lựa chọn"
  /// cho ngôn ngữ không có model tải thật. Chấp nhận cả `si_LK`, `si-LK`
  /// lẫn mã ngắn `si`.
  static bool hasNativeVoice(String languageCode) {
    if (languageCode.trim().isEmpty) return false;
    return all.any((v) => _codeMatches(v.languageCode, languageCode));
  }

  /// [languageCode] đã được xác nhận là Piper CHƯA có giọng bản xứ (kiểm lại
  /// 2026-12-09). Đây là sự kiện TĨNH của catalog — KHÁC với "một giọng hợp lệ
  /// tải lỗi tạm thời do mạng": một giọng có thật trong [all] không bao giờ bị
  /// coi là unavailable chỉ vì một lần tải lỗi. Đây cũng là lý do `si_LK` đã
  /// rời danh sách: HF có model thật ⇒ nó là giọng tải được, không phải
  /// "không có giọng".
  static bool isUnavailable(String languageCode) {
    if (languageCode.trim().isEmpty) return false;
    return unavailableLanguages
        .any((u) => _codeMatches(u.languageCode, languageCode));
  }
}
