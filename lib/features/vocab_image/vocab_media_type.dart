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
/// `imageUrl`/`imageUrl2` (qua `WordEntry.setMediaSlot`) hoặc resolve để đọc
/// (`VocabImageService.resolvePath`). KHÔNG dùng ở `toJson`: serialize phải
/// ghi nguyên giá trị đang lưu, không biến đổi dữ liệu cũ (phản hồi HUB
/// 251e trên PR #380).
///
/// Thu hẹp theo bằng chứng thuộc app-private:
///  * URL http(s) và relative path: giữ nguyên (đúng hợp đồng lưu trữ).
///  * Chỉ đường dẫn chứa đoạn `/app_flutter/vocabulary_images/` mới được
///    rút còn `vocabulary_images/<file>`: `app_flutter` là thư mục
///    `getApplicationDocumentsDirectory()` của Flutter trên Android
///    (`/data/user/0/<pkg>/app_flutter/...`) — đó là dấu hiệu chứng minh
///    file thuộc kho ảnh RIÊNG của app này, phần đầu đường dẫn là của
///    máy/buổi cài cũ nên không mang qua backup được.
///  * MỌI đường dẫn còn lại giữ nguyên byte-for-byte — kể cả tuyệt đối
///    chứa `vocabulary_images/` ở nơi khác (ảnh thật của người dùng nằm
///    ngoài app, vd thư mục ảnh chia sẻ): cắt bừa ở đây có thể trỏ nhầm
///    sang file trùng tên trong thư mục ảnh của app và làm mất tham
///    chiếu gốc. File ngoài app vẫn đọc được qua fallback đường tuyệt
///    đối nguyên văn trong `resolvePath`.
String normalizeStoredMediaPath(String? value) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty || isNetworkMediaUrl(raw)) return raw;
  final unified = raw.replaceAll('\\', '/');
  const segment = '/app_flutter/vocabulary_images/';
  final at = unified.indexOf(segment);
  if (at < 0) return raw;
  return 'vocabulary_images/${unified.substring(at + segment.length)}';
}
