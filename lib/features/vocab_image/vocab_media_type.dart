// lib/features/vocab_image/vocab_media_type.dart
//
// LOTTIE-001 — Phân loại media minh họa từ vựng, THUẦN LOGIC (test được,
// không phụ thuộc widget/platform).
//
// Quy ước dự án: `WordEntry.imageUrl` (và `MemoryItem.imageUrl`) giữ MỘT
// trường duy nhất — hoặc relative path local (`vocabulary_images/xx.webp`),
// hoặc URL http(s). Loại media suy ra từ ĐUÔI FILE → không cần thêm cột
// schema, không migration (đúng convention additive: `*.json` / `*.lottie`
// là Lottie animation, còn lại là ảnh tĩnh).

library;

/// Loại media minh họa.
enum VocabMediaType { staticImage, lottie }

/// Đuôi file được coi là Lottie animation.
///  - `.json`   — file Lottie chuẩn (LottieFiles/CDN).
///  - `.lottie` — dotLottie archive (zip chứa manifest + animation).
const List<String> kLottieExtensions = ['.json', '.lottie'];

/// Bỏ query string/fragment (`anim.json?dl=1#x` → `anim.json`).
String _stripQuery(String value) {
  final cut = value.indexOf(RegExp(r'[?#]'));
  return cut >= 0 ? value.substring(0, cut) : value;
}

/// Phân loại media từ URL/đường dẫn. Chuỗi rỗng/null → [VocabMediaType.staticImage]
/// (call-site quyết định có hiển thị hay không).
VocabMediaType detectVocabMediaType(String? urlOrPath) {
  final raw = (urlOrPath ?? '').trim();
  if (raw.isEmpty) return VocabMediaType.staticImage;
  final clean = _stripQuery(raw).toLowerCase();
  for (final ext in kLottieExtensions) {
    if (clean.endsWith(ext)) return VocabMediaType.lottie;
  }
  return VocabMediaType.staticImage;
}

/// true khi [urlOrPath] trỏ tới Lottie animation (đuôi .json/.lottie).
bool isLottieMediaUrl(String? urlOrPath) =>
    detectVocabMediaType(urlOrPath) == VocabMediaType.lottie;

/// true khi giá trị là URL http(s) (còn lại: relative path local).
bool isNetworkMediaUrl(String? urlOrPath) {
  final s = (urlOrPath ?? '').trim().toLowerCase();
  return s.startsWith('http://') || s.startsWith('https://');
}

/// VOCAB-SAVE-AUDIT-001 (THƯ-29) — chuẩn hoá giá trị media TRƯỚC khi ghi vào
/// `imageUrl`/`imageUrl2` hoặc resolve để đọc:
///
///  * URL http(s) và relative path: giữ nguyên (đúng hợp đồng lưu trữ).
///  * Đường dẫn TUYỆT ĐỐI của app cũ nằm dưới thư mục app-private
///    (vd `/data/user/0/<pkg>/app_flutter/vocabulary_images/<hash>.jpg`):
///    chỉ giữ đoạn `vocabulary_images/<file>` — phần đầu là bộ nhớ riêng
///    của MÁY/BUỔI CÀI ĐẶT đó, chép vào JSON/backup sang máy khác là thành
///    đường dẫn chết ("có ảnh nhưng JSON chỉ trỏ bộ nhớ riêng, chưa xem
///    được"). File thật vẫn nằm cùng tên trong `vocabulary_images/` của
///    máy hiện tại nên đọc lại được ngay, không cần migration.
///  * Đường dẫn tuyệt đối NGOÀI `vocabulary_images/`: giữ nguyên — helper
///    này không đoán nơi ở của file ngoài thư mục ảnh của app.
String normalizeStoredMediaPath(String? value) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty || isNetworkMediaUrl(raw)) return raw;
  final unified = raw.replaceAll('\\', '/');
  const segment = 'vocabulary_images/';
  final at = unified.indexOf(segment);
  if (at < 0) return raw;
  return unified.substring(at);
}
