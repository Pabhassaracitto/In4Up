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

/// Bằng chứng thư mục documents THỰC TẾ của app này.
///
/// `VocabImageService` cập nhật [documentsDir] mỗi khi lấy được thư mục
/// documents thật qua `getApplicationDocumentsDirectory()`. Chỉ khi đối
/// chiếu được đường dẫn nằm đúng dưới `<documentsDir>/vocabulary_images/`
/// mới coi là app-private đã chứng minh (phản hồi HUB trên PR #380: việc
/// chỉ dựa trên substring `/app_flutter/vocabulary_images/` chưa chứng
/// minh được đường dẫn thuộc app này — vd
/// `/storage/emulated/0/Download/app_flutter/vocabulary_images/a.jpg`
/// hay dữ liệu của app khác cũng chứa đoạn đó).
abstract class AppDocumentsProof {
  /// Đường dẫn thư mục documents thực tế của app (null = chưa biết ⇒
  /// không đường dẫn tuyệt đối nào được coi là đã chứng minh).
  static String? documentsDir;
}

/// VOCAB-SAVE-AUDIT-001 (THƯ-29) — chuẩn hoá giá trị media TRƯỚC khi ghi vào
/// `imageUrl`/`imageUrl2` (qua `WordEntry.setMediaSlot`) hoặc resolve để đọc
/// (`VocabImageService.resolvePath`). KHÔNG dùng ở `toJson`: serialize phải
/// ghi nguyên giá trị đang lưu, không biến đổi dữ liệu cũ.
///
/// Chỉ rút gọn khi CHỨNG MINH được đường dẫn thuộc kho ảnh của chính app
/// này: nằm đúng dưới `<provenAppDirPath>/vocabulary_images/`
/// ([provenAppDirPath] mặc định lấy từ [AppDocumentsProof.documentsDir];
/// `resolvePath` truyền thư mục documents nó vừa lấy được). MỌI đường dẫn
/// còn lại — tuyệt đối ngoài app dù chứa `app_flutter/vocabulary_images/`,
/// của app khác, Windows, URL, relative — giữ nguyên byte-for-byte: cắt
/// bừa có thể trỏ nhầm sang file trùng tên trong kho của app và làm mất
/// tham chiếu gốc. File ngoài app vẫn đọc được qua fallback đường tuyệt
/// đối nguyên văn trong `resolvePath`.
String normalizeStoredMediaPath(String? value, {String? provenAppDirPath}) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty || isNetworkMediaUrl(raw)) return raw;
  final proof = (provenAppDirPath ?? AppDocumentsProof.documentsDir)
      ?.trim()
      .replaceAll('\\', '/')
      .replaceAll(RegExp(r'/+$'), '');
  if (proof == null || proof.isEmpty) return raw;
  final unified = raw.replaceAll('\\', '/');
  final prefix = '$proof/vocabulary_images/';
  if (!unified.startsWith(prefix)) return raw;
  return 'vocabulary_images/${unified.substring(prefix.length)}';
}
