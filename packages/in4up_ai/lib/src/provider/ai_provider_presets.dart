// packages/in4up_ai/lib/src/provider/ai_provider_presets.dart
//
// AI-BYOK-001 — "Dẫn đường tự lấy API key" (preset + chuẩn hoá/kiểm tra key).
//
// Vấn đề owner (2026-12-07): *"làm sao để người dùng không bị giới hạn chat
// quá nhanh bằng những cách hướng dẫn tự tạo, lấy API"*. Kịch bản xấu:
// user mở app → chưa có key → không biết lấy ở đâu → dán sai key → chat
// chết ở lượt thứ 2 với lỗi mơ hồ.
//
// Lớp này giải quyết PHẦN THUẦN (không I/O, test được):
//   1. Preset có metadata dẫn đường: trang tạo key, model mặc định, mẫu
//      định dạng key → UI mở thẳng trang lấy key + hướng dẫn 3 bước.
//   2. `normalizeApiKey` — dán từ điện thoại thường dính xuống dòng / dấu
//      cách thừa / dấu nháy kép ⇒ chuẩn hoá trước khi lưu.
//   3. `classifyApiKey` — nhận diện sai lầm thường gặp (dán nhầm URL, sai
//      prefix) để CẢNH BÁO NHẸ, không chặn (proxy/gateway có thể dùng key
//      khác format).
//
// ⚠️ An toàn: KHÔNG log key, KHÔNG ghi key vào thông báo lỗi. Preset chỉ
// chứa baseUrl + trang đăng ký công khai — không có key nào trong repo.

/// Metadata một nhà cung cấp để người dùng tự lấy key ngay trong app.
class AiProviderPreset {
  /// Id ổn định (dùng làm khoá preset, KHÔNG phải id provider trong store).
  final String id;

  /// Tên hiển thị (proper noun — không dịch).
  final String label;

  /// Base URL OpenAI-compatible.
  final String baseUrl;

  /// Trang tạo API key (mở trình duyệt).
  final String signupUrl;

  /// Mẫu định dạng key (regex) — dùng để cảnh báo nhẹ khi sai format.
  /// Null ⇒ không có mẫu (bỏ qua bước kiểm tra).
  final String? keyPattern;

  /// Model chat mặc định (model free/dễ dùng nhất của hãng).
  final String? defaultChatModel;

  /// Model STT mặc định (null ⇒ hãng này không có STT qua OpenAI-compat).
  final String? defaultSttModel;

  /// Hãng có gói miễn phí dễ lấy, không cần thẻ tín dụng.
  final bool freeTierFriendly;

  const AiProviderPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.signupUrl,
    this.keyPattern,
    this.defaultChatModel,
    this.defaultSttModel,
    this.freeTierFriendly = true,
  });
}

/// Danh sách preset "lấy key trong 1 phút" — CỐ TÌNH ngắn (3 hãng) để
/// người dùng không bị rối (chỉ những hãng tạo key nhanh + miễn phí).
const List<AiProviderPreset> aiProviderPresets = <AiProviderPreset>[
  AiProviderPreset(
    id: 'gemini',
    label: 'Google AI Studio (Gemini)',
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta/openai',
    signupUrl: 'https://aistudio.google.com/app/apikey',
    keyPattern: r'^AIza[0-9A-Za-z_\-]{20,}$',
    defaultChatModel: 'gemini-2.5-flash',
    defaultSttModel: 'gemini-2.5-flash',
  ),
  AiProviderPreset(
    id: 'groq',
    label: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    signupUrl: 'https://console.groq.com/keys',
    keyPattern: r'^gsk_[0-9A-Za-z]{16,}$',
    defaultChatModel: 'llama-3.3-70b-versatile',
  ),
  AiProviderPreset(
    id: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    signupUrl: 'https://openrouter.ai/keys',
    keyPattern: r'^sk-or-v1-[0-9A-Za-z]{16,}$',
    defaultChatModel: 'openrouter/free',
  ),
];

/// Preset theo id (null khi không có).
AiProviderPreset? aiProviderPresetById(String id) {
  for (final p in aiProviderPresets) {
    if (p.id == id) return p;
  }
  return null;
}

/// Chuẩn hoá baseUrl để so khớp preset (bỏ trailing '/', hạ chữ thường).
String _normalizedUrlKey(String raw) {
  var url = raw.trim().toLowerCase();
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}

/// Tìm preset theo baseUrl (không phân biệt hoa/thường, trailing '/').
AiProviderPreset? aiProviderPresetForUrl(String baseUrl) {
  final key = _normalizedUrlKey(baseUrl);
  if (key.isEmpty) return null;
  for (final p in aiProviderPresets) {
    if (_normalizedUrlKey(p.baseUrl) == key) return p;
  }
  return null;
}

/// Kết quả kiểm tra định dạng key — MÁY, không phải chuỗi (UI tự dịch).
enum AiKeyFormatIssue {
  /// Chưa nhập gì (hợp lệ với server nhà — không cần key).
  empty,

  /// Định dạng hợp lệ (hoặc không có mẫu để so).
  ok,

  /// Dán nhầm URL / link web thay vì key.
  looksLikeUrl,

  /// Không khớp mẫu của hãng (cảnh báo nhẹ — vẫn cho lưu).
  wrongPrefix,
}

/// Chuẩn hoá key user dán vào:
///
/// * bỏ khoảng trắng thừa đầu/cuối (dán từ điện thoại hay dính);
/// * bỏ dấu nháy kép bọc ngoài (copy từ console hay có);
/// * bỏ tiền tố `Bearer ` nếu user copy nhầm từ header;
/// * gộp mọi khoảng trắng/xuống dòng còn lại thành một chuỗi liền.
String normalizeApiKey(String raw) {
  var key = raw.trim();
  if (key.length >= 2) {
    final first = key[0];
    final last = key[key.length - 1];
    if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
      key = key.substring(1, key.length - 1).trim();
    }
  }
  if (key.toLowerCase().startsWith('bearer ')) {
    key = key.substring(7).trim();
  }
  // Bỏ khoảng trắng bên trong (key bị wrap dòng khi copy từ PDF/email).
  key = key.replaceAll(RegExp(r'\s+'), '');
  return key;
}

/// Kiểm tra định dạng key (KHÔNG gọi mạng) — dùng để cảnh báo sớm.
///
/// Không bao giờ chặn: proxy/gateway có thể dùng key khác format, nên kết quả
/// `wrongPrefix` chỉ là gợi ý ("kiểm tra lại key vừa dán").
AiKeyFormatIssue classifyApiKey(String rawKey, {AiProviderPreset? preset}) {
  final key = normalizeApiKey(rawKey);
  if (key.isEmpty) return AiKeyFormatIssue.empty;
  final lower = key.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    return AiKeyFormatIssue.looksLikeUrl;
  }
  final pattern = preset?.keyPattern;
  if (pattern == null || pattern.isEmpty) return AiKeyFormatIssue.ok;
  try {
    final re = RegExp(pattern);
    if (re.hasMatch(key)) return AiKeyFormatIssue.ok;
  } catch (_) {
    // Mẫu hỏng ⇒ không chặn (coi như không có mẫu).
    return AiKeyFormatIssue.ok;
  }
  return AiKeyFormatIssue.wrongPrefix;
}
