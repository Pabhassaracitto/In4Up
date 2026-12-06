// packages/in4up_stt/lib/asr_model_routing.dart
//
// Chọn model ASR (Zipformer / Parakeet / …) + route engine live STT — LOGIC
// THUẦN (không I/O, không plugin) nên test được trên máy không có thiết bị.
//
// Ràng buộc (SHERPA-WP4-01 / CABIN-ASR-002 / SHERPA-STREAM-001 /
// PARAKEET-001 / ZIPFORMER-LANG-001):
// - 6 profile đã verify: **VI offline** (Zipformer, `OfflineRecognizer` +
//   Silero VAD = “simulated streaming”), **EN streaming** (Zipformer,
//   `OnlineRecognizer` token-by-token), **Parakeet TDT 0.6B v3 int8**
//   (offline, 25 ngôn ngữ châu Âu — `OfflineRecognizer` + VAD) và 3 profile
//   ZIPFORMER-LANG-001 (offline: ZH small int8, RU int8, JA+EN ReazonSpeech).
//   KHÔNG bịa thêm profile ngôn ngữ nào khi chưa verify tên archive thật
//   (xem ngày kiểm + lệnh kiểm lại ngay trên từng profile): ngôn ngữ không
//   có profile phải được báo RÕ, không map mò về profile đầu tiên.
// - ZIPFORMER-LANG-001: ZH/JA là ngôn ngữ MỚI ngoài Parakeet; RU (61MB) và
//   EN trong bản JA+EN là NGOẠI LỆ có chủ đích — RU chuyên ưu tiên trước
//   Parakeet; EN vẫn ưu tiên streaming chuyên dụng, KHÔNG phải phủ thêm
//   ngôn ngữ châu Âu mới nào.
// - KHÔNG tự đổi ngôn ngữ nhận diện sau lưng user: chọn EN mà máy chỉ cài VI
//   thì DỪNG + báo thiếu model (kèm gợi ý fallback để user tự xác nhận),
//   tuyệt đối không nhận tiếng Anh bằng model tiếng Việt.
// - Model streaming KHÔNG BAO GIỜ đi vào `OfflineRecognizer` (SIGABRT
//   “Got N Expected 39”); model offline không đi vào `OnlineRecognizer`.
// - Model đa ngữ (Parakeet) KHÔNG được “chiếm chỗ” của profile chuyên một
//   ngôn ngữ: `profileForLanguage('en')` vẫn trả Zipformer EN streaming;
//   Parakeet chỉ là profile cho ngôn ngữ chưa có model riêng (de/fr/…).

/// Ngôn ngữ mặc định của app (người Việt) — dùng khi máy chưa cài model nào.
const String kDefaultAsrLanguage = 'vi';

/// Thứ tự ưu tiên khi nhiều profile đã cài (VI trước — theo WP4).
const List<String> kAsrLanguagePriority = ['vi', 'en'];

/// Họ model (quyết định nhãn UI + engine chạy).
enum SherpaAsrFamily {
  /// Zipformer (k2-fsa) — VI offline 30M, EN streaming 20M.
  zipformer,

  /// NeMo Parakeet TDT (encoder–decoder–joiner) — đa ngữ, offline.
  parakeet,
}

/// Id profile Parakeet TDT 0.6B v3 int8 (25 ngôn ngữ châu Âu).
///
/// Nguồn: `sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2`
/// (k2-fsa export từ `nvidia/parakeet-tdt-0.6b-v3`, license CC-BY-4.0).
const String kParakeetProfileId = 'asr-parakeet-tdt-0.6b-v3-int8';

/// Định nghĩa profile của model ASR (Zipformer / Parakeet).
///
/// `isStreaming == true` ⇒ model chỉ chạy được với `OnlineRecognizer`
/// (live token-by-token). `false` ⇒ model offline, live phải đi đường
/// simulated streaming (OfflineRecognizer + Silero VAD).
class SherpaAsrProfile {
  final String id;
  final String name;

  /// Các ngôn ngữ model nhận diện được (phần tử ĐẦU là ngôn ngữ đại diện —
  /// dùng cho `resolveDefaultLanguage` / nhãn ngắn). Model một ngôn ngữ chỉ
  /// có 1 phần tử; Parakeet có 25.
  final List<String> languages;

  final bool isStreaming;
  final int approxSizeMB;
  final String downloadUrl;
  final String archiveName;
  final SherpaAsrFamily family;

  const SherpaAsrProfile({
    required this.id,
    required this.name,
    required this.languages,
    required this.isStreaming,
    required this.approxSizeMB,
    required this.downloadUrl,
    required this.archiveName,
    this.family = SherpaAsrFamily.zipformer,
  });
  // KHÔNG đặt `assert(languages.length > 0)` trong constructor `const`: đọc
  // `.length` của const list không phải biểu thức hằng hợp lệ (analyzer:
  // `const_eval_property_access`) ⇒ hỏng cả `kSherpaAsrProfiles`.
  // Bất biến "có ít nhất 1 ngôn ngữ" được `languages` bắt buộc + test gác.

  /// Ngôn ngữ đại diện (giữ API cũ `profile.language`).
  String get language => languages.first;

  /// Model nhiều ngôn ngữ (Parakeet) hay chuyên 1 ngôn ngữ.
  bool get isMultilingual => languages.length > 1;

  /// Model offline dùng được cho file/LRC (streaming thì KHÔNG — xem
  /// `SherpaModelManager.isStreamingEncoderOnnx`).
  bool get isOffline => !isStreaming;

  /// Nhãn ngắn cho chip/status: `VI`, `EN` hoặc `25 ngôn ngữ`.
  String get languageLabel {
    if (!isMultilingual) return language.toUpperCase();
    return '${languages.length} ngôn ngữ';
  }

  /// Model lớn (≥300MB) — UI phải hỏi xác nhận trước khi tải.
  bool get isLargeDownload => approxSizeMB >= 300;
}

/// Danh sách profile ASR được hỗ trợ sẵn (17 profile đã verify — 3 gốc +
/// 3 ZIPFORMER-LANG-001 + 11 Zipformer ASR-CATALOG).
///
/// URL/size lấy từ release asset thật của k2-fsa (`asr-models`) — không thêm
/// URL mới khi chưa verify tên archive bằng lệnh `gh api` ghi trên từng
/// profile ZIPFORMER-LANG-001 bên dưới.
const List<SherpaAsrProfile> kSherpaAsrProfiles = [
  SherpaAsrProfile(
    id: 'asr-vi-30M-int8',
    name: 'Tiếng Việt (Zipformer 30M int8)',
    languages: ['vi'],
    isStreaming: false,
    approxSizeMB: 32,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-vi-30M-int8-2026-02-09.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-vi-30M-int8-2026-02-09.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-en-20M-streaming-int8',
    name: 'English (Zipformer 20M int8 streaming)',
    languages: ['en'],
    isStreaming: true,
    approxSizeMB: 20,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2',
  ),
  // ZIPFORMER-LANG-001 — ZH offline (CTC small int8). NGÀY KIỂM 2026-12-09:
  // asset thật `sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2`
  // (50.536.402 B ≈ 51MB) trên release `asr-models` của k2-fsa.
  // Kiểm lại:
  //   gh api repos/k2-fsa/sherpa-onnx/releases/tags/asr-models \
  //     -q '.assets[]|"\(.name)|\(.size)"' | grep zipformer
  SherpaAsrProfile(
    id: 'asr-zh-small-int8',
    name: '中文 (Zipformer CTC small int8)',
    languages: ['zh'],
    isStreaming: false,
    approxSizeMB: 51,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2',
  ),
  // ZIPFORMER-LANG-001 — RU offline (int8). NGÀY KIỂM 2026-12-09: asset thật
  // `sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2` (60.239.942 B ≈ 61MB)
  // trên release `asr-models` của k2-fsa. RU vốn nằm trong Parakeet, nhưng
  // profile chuyên 61MB này thắng Parakeet 670MB cho tiếng Nga nhờ luật
  // dedicated-first (như EN streaming) — không cài bản này thì máy chỉ có
  // Parakeet vẫn dùng được RU qua đường đa ngữ cũ.
  // Kiểm lại:
  //   gh api repos/k2-fsa/sherpa-onnx/releases/tags/asr-models \
  //     -q '.assets[]|"\(.name)|\(.size)"' | grep zipformer
  SherpaAsrProfile(
    id: 'asr-ru-int8',
    name: 'Русский (Zipformer int8)',
    languages: ['ru'],
    isStreaming: false,
    approxSizeMB: 61,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2',
  ),
  // ZIPFORMER-LANG-001 — JA+EN offline (ReazonSpeech). NGÀY KIỂM 2026-12-09:
  // asset thật `sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2`
  // (437.969.761 B ≈ 438MB) trên release `asr-models` của k2-fsa.
  // 438MB ≥ 300MB ⇒ `isLargeDownload` tự bật ⇒ UI hỏi xác nhận trước khi tải
  // (test gác ngưỡng này ở `asr_model_routing_test.dart`).
  // Kiểm lại:
  //   gh api repos/k2-fsa/sherpa-onnx/releases/tags/asr-models \
  //     -q '.assets[]|"\(.name)|\(.size)"' | grep zipformer
  SherpaAsrProfile(
    id: 'asr-ja-en',
    name: '日本語 + English (Zipformer ReazonSpeech)',
    languages: ['ja', 'en'],
    isStreaming: false,
    approxSizeMB: 438,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2',
    archiveName:
        'sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2',
  ),
  // PARAKEET-001 — model đa ngữ (25 ngôn ngữ châu Âu) của NVIDIA, export
  // int8 bởi k2-fsa. Offline-only: sherpa-onnx KHÔNG có bản streaming cho
  // parakeet-tdt-0.6b-v3 (issue k2-fsa/sherpa-onnx#2918) ⇒ live STT đi đường
  // simulated streaming (OfflineRecognizer + Silero VAD) như profile VI.
  // Bộ file: encoder.int8.onnx (~624MB) + decoder.int8.onnx + joiner.int8.onnx
  // + tokens.txt ⇒ ~670MB, cần ~1GB RAM trống khi nạp.
  SherpaAsrProfile(
    id: kParakeetProfileId,
    name: 'Parakeet TDT 0.6B v3 (NVIDIA, int8)',
    languages: [
      'en',
      'bg',
      'hr',
      'cs',
      'da',
      'nl',
      'et',
      'fi',
      'fr',
      'de',
      'el',
      'hu',
      'it',
      'lv',
      'lt',
      'mt',
      'pl',
      'pt',
      'ro',
      'sk',
      'sl',
      'es',
      'sv',
      'ru',
      'uk',
    ],
    isStreaming: false,
    approxSizeMB: 670,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2',
    archiveName: 'sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2',
    family: SherpaAsrFamily.parakeet,
  ),

  // ── ASR-CATALOG — 11 Zipformer verify từ k2-fsa release `asr-models`
  // (463 asset tar.bz2, đo size thật 2026-12-05). URL/size lấy đúng tên
  // asset trên GitHub release; `matchAsrProfile` khớp theo TÊN ARCHIVE này
  // (xem `_profileByArchiveName`) nên import/detect không đoán bừa.
  // Ngoại lệ có chủ ý: `zipformer-ctc-en-2023-10-02` KHÔNG thêm — CTC không
  // có decoder/joiner nên layout không nạp được bằng recognizer hiện tại;
  // `streaming-zipformer-bilingual-zh-en` KHÔNG thêm — zh/en đã có profile.
  //
  // Streaming (OnlineRecognizer — live token-by-token):
  SherpaAsrProfile(
    id: 'asr-fr-streaming',
    name: 'French (Zipformer streaming fr)',
    languages: ['fr'],
    isStreaming: true,
    approxSizeMB: 380,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-fr-2023-04-14.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-fr-2023-04-14.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-de-streaming',
    name: 'German (Zipformer streaming de-kroko)',
    languages: ['de'],
    isStreaming: true,
    approxSizeMB: 55,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-de-kroko-2025-08-06.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-de-kroko-2025-08-06.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-es-streaming',
    name: 'Spanish (Zipformer streaming es-kroko)',
    languages: ['es'],
    isStreaming: true,
    approxSizeMB: 119,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-es-kroko-2025-08-06.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-es-kroko-2025-08-06.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-ru-streaming',
    name: 'Russian (Zipformer streaming small-ru)',
    languages: ['ru'],
    isStreaming: true,
    approxSizeMB: 85,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-small-ru-vosk-2025-08-16.tar.bz2',
    archiveName:
        'sherpa-onnx-streaming-zipformer-small-ru-vosk-2025-08-16.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-ko-streaming',
    name: 'Korean (Zipformer streaming)',
    languages: ['ko'],
    isStreaming: true,
    approxSizeMB: 399,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-korean-2024-06-16.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-korean-2024-06-16.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-zh-streaming',
    name: 'Chinese Mandarin (Zipformer streaming)',
    languages: ['zh'],
    isStreaming: true,
    approxSizeMB: 567,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-zh-2025-06-30.tar.bz2',
    archiveName: 'sherpa-onnx-streaming-zipformer-zh-2025-06-30.tar.bz2',
  ),
  // Đa ngữ 8 ngôn ngữ — phần tử ĐẦU 'en' để resolveDefaultLanguage /
  // quick-capture fallback không rơi sang 'ar' khi máy chỉ cài model này.
  SherpaAsrProfile(
    id: 'asr-multiling-streaming',
    name: 'Multilingual Zipformer streaming (8 lang)',
    languages: ['en', 'vi', 'zh', 'ja', 'ru', 'th', 'ar', 'id'],
    isStreaming: true,
    approxSizeMB: 247,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-streaming-zipformer-ar_en_id_ja_ru_th_vi_zh-2025-02-10'
        '.tar.bz2',
    archiveName:
        'sherpa-onnx-streaming-zipformer-ar_en_id_ja_ru_th_vi_zh-2025-02-10'
        '.tar.bz2',
  ),
  // Offline (OfflineRecognizer + VAD — dùng được cho file/LRC):
  SherpaAsrProfile(
    id: 'asr-ja-offline',
    name: 'Japanese (Zipformer ReazonSpeech offline)',
    languages: ['ja'],
    isStreaming: false,
    approxSizeMB: 680,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-ja-reazonspeech-2024-08-01.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-ja-reazonspeech-2024-08-01.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-th-offline',
    name: 'Thai (Zipformer offline)',
    languages: ['th'],
    isStreaming: false,
    approxSizeMB: 663,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-thai-2024-06-20.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-thai-2024-06-20.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-yue-offline',
    name: 'Cantonese (Zipformer offline)',
    languages: ['yue'],
    isStreaming: false,
    approxSizeMB: 315,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-zipformer-cantonese-2024-03-13.tar.bz2',
    archiveName: 'sherpa-onnx-zipformer-cantonese-2024-03-13.tar.bz2',
  ),
  SherpaAsrProfile(
    id: 'asr-ru-small-offline',
    name: 'Russian (Zipformer small offline)',
    languages: ['ru'],
    isStreaming: false,
    approxSizeMB: 105,
    downloadUrl:
        'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
        'sherpa-onnx-small-zipformer-ru-2024-09-18.tar.bz2',
    archiveName: 'sherpa-onnx-small-zipformer-ru-2024-09-18.tar.bz2',
  ),
];

/// Tên hiển thị của MỌI ngôn ngữ có model offline (VI/EN/ZH/JA + các ngôn
/// ngữ của Parakeet). Bảng này PHẢI phủ đủ `supportedLanguages` — test
/// `parakeet_usage_surfaces_test.dart` gác điều đó.
///
/// PARAKEET-002 — trước đây mỗi màn tự giữ danh sách riêng: dropdown của Cabin
/// chỉ có 12 ngôn ngữ (en/vi/zh/fr/de/ja/ko/th/hi/si/my/pi) nên 22 ngôn ngữ
/// Parakeet (es, it, pt, nl, pl, ru, uk, sv, …) KHÔNG chọn được — import
/// Parakeet xong vẫn không dùng được. Danh sách này là nguồn sự thật duy nhất.
const Map<String, String> kAsrLanguageDisplayNames = {
  'vi': 'Tiếng Việt',
  'en': 'English',
  // ZIPFORMER-LANG-001 — 2 ngôn ngữ mới có profile Zipformer riêng (zh/ja
  // vốn có sẵn trong dropdown nền của Cabin nhưng chưa có tên ở bảng này).
  'zh': '中文 (Chinese)',
  'ja': '日本語 (Japanese)',
  'bg': 'Български (Bulgarian)',
  'hr': 'Hrvatski (Croatian)',
  'cs': 'Čeština (Czech)',
  'da': 'Dansk (Danish)',
  'nl': 'Nederlands (Dutch)',
  'et': 'Eesti (Estonian)',
  'fi': 'Suomi (Finnish)',
  'fr': 'Français (French)',
  'de': 'Deutsch (German)',
  'el': 'Ελληνικά (Greek)',
  'hu': 'Magyar (Hungarian)',
  'it': 'Italiano (Italian)',
  'lv': 'Latviešu (Latvian)',
  'lt': 'Lietuvių (Lithuanian)',
  'mt': 'Malti (Maltese)',
  'pl': 'Polski (Polish)',
  'pt': 'Português (Portuguese)',
  'ro': 'Română (Romanian)',
  'ru': 'Русский (Russian)',
  'sk': 'Slovenčina (Slovak)',
  'sl': 'Slovenščina (Slovenian)',
  'es': 'Español (Spanish)',
  'sv': 'Svenska (Swedish)',
  'uk': 'Українська (Ukrainian)',
  // ASR-CATALOG: 7 ngôn ngữ mới có profile Zipformer riêng (ko/zh/ja/th base
  // đã có nhãn trong kCabinBaseLanguages — thêm ở đây để test "mọi ngôn ngữ
  // có profile đều có tên hiển thị" (PARAKEET-002) luôn xanh).
  'ko': '한국어 (Korean)',
  'zh': '中文 (Chinese)',
  'ja': '日本語 (Japanese)',
  'th': 'ไทย (Thai)',
  'yue': '粵語 (Cantonese)',
  'ar': 'العربية (Arabic)',
  'id': 'Bahasa Indonesia (Indonesian)',
};

/// Các profile ASR đa ngữ (ngôn ngữ chưa có model chuyên dụng dùng chung).
List<SherpaAsrProfile> get kMultilingualAsrProfiles => [
      for (final profile in kSherpaAsrProfiles)
        if (profile.isMultilingual) profile,
    ];

/// Lý do model chưa dùng được cho ngôn ngữ đang chọn.
enum AsrModelIssue {
  /// Model đã cài — dùng được.
  none,

  /// App KHÔNG có profile Zipformer cho ngôn ngữ này (vd zh/fr/ja) →
  /// phải nói rõ “chưa hỗ trợ offline”, gợi ý engine Hệ thống.
  noProfileForLanguage,

  /// Có profile nhưng model chưa nằm trên máy → Quản lý Model AI.
  profileNotInstalled,
}

/// Đường chạy live STT tương ứng với profile.
enum AsrLiveRoute {
  /// Model streaming → `OnlineRecognizer`, partial token-by-token.
  onlineStreaming,

  /// Model offline → `OfflineRecognizer` + Silero VAD (simulated streaming,
  /// partial theo chunk).
  simulatedOffline,
}

/// Phân giải 1 ngôn ngữ đang chọn thành profile + trạng thái cài đặt.
class AsrModelSelection {
  /// Ngôn ngữ user đang chọn (đã normalize, vd `en-US` → `en`).
  final String requestedLanguage;

  /// Profile tương ứng — `null` khi app KHÔNG có profile cho ngôn ngữ này.
  final SherpaAsrProfile? profile;

  /// Model của [profile] đã nằm trên máy.
  final bool isInstalled;

  /// Profile khác ĐÃ CÀI, ưu tiên VI — chỉ để GỢI Ý fallback cho user xác
  /// nhận. KHÔNG tự động dùng.
  final SherpaAsrProfile? installedAlternative;

  const AsrModelSelection({
    required this.requestedLanguage,
    this.profile,
    this.isInstalled = false,
    this.installedAlternative,
  });

  bool get isReady => profile != null && isInstalled;

  AsrModelIssue get issue {
    if (isReady) return AsrModelIssue.none;
    if (profile == null) return AsrModelIssue.noProfileForLanguage;
    return AsrModelIssue.profileNotInstalled;
  }

  /// Có phương án fallback đã cài để hỏi user (không tự ý đổi).
  ///
  /// Chỉ gợi ý khi app CÓ profile cho ngôn ngữ đang chọn (VI/EN) — ngôn ngữ
  /// chưa hỗ trợ offline (zh/fr/…) thì phải dùng engine Hệ thống, không đẩy
  /// user sang model khác.
  bool get hasInstalledFallback =>
      !isReady &&
      profile != null &&
      installedAlternative != null &&
      installedAlternative!.language != requestedLanguage;

  /// Ngôn ngữ của phương án fallback (nếu có).
  String? get fallbackLanguage => hasInstalledFallback ? installedAlternative!.language : null;

  /// Route live — chỉ có nghĩa khi [profile] != null.
  AsrLiveRoute get liveRoute => (profile?.isStreaming ?? false)
      ? AsrLiveRoute.onlineStreaming
      : AsrLiveRoute.simulatedOffline;

  @override
  String toString() => 'AsrModelSelection($requestedLanguage, '
      'profile=${profile?.id}, installed=$isInstalled, '
      'fallback=${installedAlternative?.id}, issue=$issue)';
}

/// Bộ định tuyến model ASR — toàn bộ logic mapping/quyết định ở một chỗ.
class AsrModelRouter {
  AsrModelRouter._();

  /// Chuẩn hoá mã ngôn ngữ: `en-US`/`en_US` → `en`, `VI ` → `vi`.
  static String normalizeLanguage(String raw) {
    final trimmed = raw.trim().toLowerCase().replaceAll('_', '-');
    if (trimmed.isEmpty) return '';
    final dash = trimmed.indexOf('-');
    return dash > 0 ? trimmed.substring(0, dash) : trimmed;
  }

  /// TẤT CẢ profile nhận diện được [language], theo thứ tự ưu tiên:
  /// 1. profile chuyên đúng 1 ngôn ngữ đó (Zipformer VI/EN) — nhỏ, nhanh;
  /// 2. profile đa ngữ có chứa ngôn ngữ đó (Parakeet).
  ///
  /// Model đa ngữ KHÔNG được chen ngang profile chuyên ngôn ngữ: chọn EN mà
  /// máy có Zipformer EN streaming thì vẫn dùng Zipformer (hành vi cũ).
  static List<SherpaAsrProfile> profilesForLanguage(String language) {
    final norm = normalizeLanguage(language);
    if (norm.isEmpty) return const [];
    final dedicated = <SherpaAsrProfile>[];
    final multilingual = <SherpaAsrProfile>[];
    for (final profile in kSherpaAsrProfiles) {
      if (!profile.languages.contains(norm)) continue;
      if (profile.isMultilingual) {
        multilingual.add(profile);
      } else {
        dedicated.add(profile);
      }
    }
    return [...dedicated, ...multilingual];
  }

  /// Profile tốt nhất cho một ngôn ngữ — CHỈ khớp ngôn ngữ model hỗ trợ
  /// (không fallback mò sang ngôn ngữ khác).
  static SherpaAsrProfile? profileForLanguage(String language) {
    final matches = profilesForLanguage(language);
    return matches.isEmpty ? null : matches.first;
  }

  /// Profile theo id chính xác (null nếu không có).
  static SherpaAsrProfile? profileById(String id) {
    for (final profile in kSherpaAsrProfiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  /// Profile Parakeet đa ngữ (null nếu bản build không kèm).
  static SherpaAsrProfile? get parakeetProfile => profileById(kParakeetProfileId);

  /// Profile Zipformer đang có (theo họ model).
  static List<SherpaAsrProfile> get zipformerProfiles => [
        for (final profile in kSherpaAsrProfiles)
          if (profile.family == SherpaAsrFamily.zipformer) profile,
      ];

  /// Ngôn ngữ CHỈ có model đa ngữ (chưa có model chuyên dụng) — UI dùng để
  /// ghi chú "dùng Parakeet" thay vì báo "chưa hỗ trợ offline".
  static bool isMultilingualOnly(String language) {
    final matches = profilesForLanguage(language);
    return matches.isNotEmpty && matches.every((p) => p.isMultilingual);
  }

  /// Profile theo id (khớp `language` cũng được — tương thích API cũ).
  ///
  /// FIX PARAKEET-001: bản cũ normalize TRƯỚC khi so id ⇒ `asr-vi-30M-int8`
  /// bị cắt thành `asr` (normalizeLanguage cắt ở dấu '-') nên KHÔNG BAO GIỜ
  /// khớp id nào; UI import theo thẻ model vì thế mất `targetProfileId`.
  /// Giờ so id nguyên chuỗi trước, rồi mới thử như mã ngôn ngữ.
  static SherpaAsrProfile? profileForIdOrLanguage(String idOrLanguage) {
    final raw = idOrLanguage.trim().toLowerCase();
    if (raw.isEmpty) return null;
    for (final profile in kSherpaAsrProfiles) {
      if (profile.id.toLowerCase() == raw) return profile;
    }
    return profileForLanguage(raw);
  }

  /// Các ngôn ngữ app CÓ model offline (Zipformer + Parakeet), không trùng.
  static List<String> get supportedLanguages {
    final seen = <String>{};
    final out = <String>[];
    for (final profile in kSherpaAsrProfiles) {
      for (final language in profile.languages) {
        if (seen.add(language)) out.add(language);
      }
    }
    return out;
  }

  /// App có profile Zipformer cho ngôn ngữ này không.
  static bool supportsLanguage(String language) =>
      profileForLanguage(language) != null;

  /// Phân giải ngôn ngữ đang chọn. [isInstalled] là callback tra trạng thái
  /// cài đặt của profile (để module này không phụ thuộc I/O).
  static AsrModelSelection resolve(
    String language, {
    required bool Function(String profileId) isInstalled,
  }) {
    final norm = normalizeLanguage(language);

    // Ưu tiên profile chuyên ngôn ngữ; nếu profile đó chưa cài mà model ĐA
    // NGỮ đã cài VÀ có ngôn ngữ này thì dùng luôn model đa ngữ (vẫn đúng
    // ngôn ngữ, không phải "đoán mò").
    SherpaAsrProfile? profile = profileForLanguage(norm);
    if (profile != null && !isInstalled(profile.id)) {
      // ASR-CATALOG: nhận BẤT KỲ profile nào của ngôn ngữ đã cài (không chỉ
      // đa ngữ) — ru có 2 profile (streaming + small offline) nên máy cài
      // bản offline vẫn resolve được thay vì báo profileNotInstalled oan.
      for (final candidate in profilesForLanguage(norm)) {
        if (isInstalled(candidate.id)) {
          profile = candidate;
          break;
        }
      }
    }
    final installed = profile != null && isInstalled(profile.id);

    SherpaAsrProfile? alternative;
    if (!installed) {
      for (final candidate in _priorityOrder()) {
        if (candidate.language != norm && isInstalled(candidate.id)) {
          alternative = candidate;
          break;
        }
      }
    }

    return AsrModelSelection(
      requestedLanguage: norm,
      profile: profile,
      isInstalled: installed,
      installedAlternative: alternative,
    );
  }

  /// Ngôn ngữ mặc định khi user CHƯA chọn gì: ưu tiên ngôn ngữ đã cài model
  /// theo [kAsrLanguagePriority] (vi trước), nếu máy chưa cài model nào thì
  /// trả [preferred] (`vi`) kèm giải thích ở UI.
  static String resolveDefaultLanguage({
    required bool Function(String profileId) isInstalled,
    String preferred = kDefaultAsrLanguage,
  }) {
    for (final profile in _priorityOrder(preferred)) {
      if (isInstalled(profile.id)) return profile.language;
    }
    return normalizeLanguage(preferred);
  }

  /// Máy đã cài model ASR nào chưa (bất kỳ profile).
  static bool hasAnyInstalled({
    required bool Function(String profileId) isInstalled,
  }) =>
      kSherpaAsrProfiles.any((profile) => isInstalled(profile.id));

  /// MỌI ngôn ngữ của các profile ĐÃ CÀI (không trùng, giữ thứ tự profile).
  ///
  /// Dùng cho quick capture + gợi ý ngôn ngữ: bản cũ chỉ lấy
  /// `profile.language` (phần tử ĐẦU) nên máy cài Parakeet chỉ được coi là
  /// "có tiếng Anh", 24 ngôn ngữ còn lại bị bỏ qua.
  static List<String> installedLanguages({
    required bool Function(String profileId) isInstalled,
  }) {
    final seen = <String>{};
    final out = <String>[];
    for (final profile in kSherpaAsrProfiles) {
      if (!isInstalled(profile.id)) continue;
      for (final language in profile.languages) {
        if (seen.add(language)) out.add(language);
      }
    }
    return out;
  }

  /// MọI ngôn ngữ của các profile OFFLINE ĐÃ CÀI (bỏ model streaming —
  /// không dùng được cho OfflineRecognizer / file / live offline).
  ///
  /// M4U-IMPORT-003: dùng cho tab Nghe (chọn ngôn ngữ cho mic offline) —
  /// Parakeet cài ⇒ 25 ngôn ngữ châu Âu; Zipformer VI cài ⇒ thêm `vi`.
  static List<String> installedOfflineLanguages({
    required bool Function(String profileId) isInstalled,
  }) {
    final seen = <String>{};
    final out = <String>[];
    for (final profile in kSherpaAsrProfiles) {
      if (profile.isStreaming) continue;
      if (!isInstalled(profile.id)) continue;
      for (final language in profile.languages) {
        if (seen.add(language)) out.add(language);
      }
    }
    return out;
  }

  /// Profile ĐÃ CÀI dùng được cho FILE/LRC của [language] — tức profile
  /// offline (`!isStreaming`).
  ///
  /// Model streaming (Zipformer EN 20M) KHÔNG dùng được với
  /// `OfflineRecognizer` (SIGABRT — SHERPA-STREAM-001), nên nó không bao giờ
  /// được chọn ở đây: máy chỉ có EN streaming thì trả `null` để caller rơi về
  /// Whisper/API thay vì crash.
  static SherpaAsrProfile? offlineFileProfile(
    String language, {
    required bool Function(String profileId) isInstalled,
  }) {
    for (final profile in profilesForLanguage(language)) {
      if (profile.isStreaming) continue;
      if (isInstalled(profile.id)) return profile;
    }
    return null;
  }

  /// Tên hiển thị của mã ngôn ngữ (fallback: mã viết hoa).
  static String languageDisplayName(String language) {
    final norm = normalizeLanguage(language);
    return kAsrLanguageDisplayNames[norm] ?? norm.toUpperCase();
  }

  static Iterable<SherpaAsrProfile> _priorityOrder([
    String preferred = kDefaultAsrLanguage,
  ]) {
    final norm = normalizeLanguage(preferred);
    final ordered = <SherpaAsrProfile>[];
    final seen = <String>{};
    for (final language in [norm, ...kAsrLanguagePriority]) {
      final profile = profileForLanguage(language);
      if (profile != null && seen.add(profile.id)) ordered.add(profile);
    }
    for (final profile in kSherpaAsrProfiles) {
      if (seen.add(profile.id)) ordered.add(profile);
    }
    return ordered;
  }
}
