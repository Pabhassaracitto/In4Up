// lib/features/epub_reader/epub_models.dart
//
// READER-EPUB-001 — Mô hình dữ liệu thuần của trình đọc EPUB.
//
// Không import Flutter: toàn bộ lớp ở đây được tạo trong isolate nền rồi gửi về
// UI, nên chỉ chứa kiểu dữ liệu thường.

/// Vì sao một tệp EPUB (hoặc một chương/ảnh trong đó) không mở được.
///
/// Tầng service chỉ trả enum; câu chữ cho người dùng nằm ở
/// `widgets/epub_open_messages.dart` để i18n quét được.
enum EpubIssue {
  /// Tệp không còn trên máy.
  missing,

  /// Tệp 0 byte (tải dở).
  empty,

  /// Có tệp nhưng hệ điều hành không cho đọc.
  unreadable,

  /// Vượt giới hạn an toàn (tệp, số mục, hoặc dữ liệu sau giải nén).
  tooLarge,

  /// Không phải EPUB.
  notEpub,

  /// EPUB hỏng cấu trúc.
  corrupt,

  /// Có mục trỏ ra ngoài gói (`../`, đường dẫn tuyệt đối, symlink).
  unsafePath,

  /// Có DRM / mã hoá. App không tìm cách vượt.
  drmProtected,

  /// Mở được gói nhưng không có chương nào đọc được.
  noReadableContent,

  /// Không ghi được bản sao vào bộ nhớ ứng dụng.
  storageFailed,
}

/// Lỗi có kiểm soát của trình đọc EPUB.
///
/// Cố ý KHÔNG giữ tên tệp, đường dẫn hay nội dung sách: `toString()` có thể rơi
/// vào log.
class EpubException implements Exception {
  const EpubException(this.issue);

  final EpubIssue issue;

  @override
  String toString() => 'EpubException(${issue.name})';
}

/// Một mục trong ZIP, đã qua kiểm tra tên an toàn.
class EpubZipEntry {
  const EpubZipEntry({
    required this.name,
    required this.method,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });

  final String name;
  final int method;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
}

/// Một tài liệu trong spine (thứ tự đọc).
class EpubChapterRef {
  const EpubChapterRef({required this.path, this.title});

  /// Đường dẫn trong gói, tính từ gốc ZIP.
  final String path;

  /// Tên lấy từ mục lục; null khi mục lục không nhắc tới tệp này.
  final String? title;
}

/// Một dòng mục lục.
class EpubTocEntry {
  const EpubTocEntry({
    required this.title,
    required this.chapterIndex,
    required this.depth,
    this.fragment,
  });

  final String title;
  final int chapterIndex;
  final int depth;
  final String? fragment;
}

/// Sách đã mở: chỉ gồm mục lục và chỉ mục, KHÔNG gồm nội dung chương/ảnh.
class EpubBook {
  const EpubBook({
    required this.filePath,
    required this.fileLength,
    required this.fingerprint,
    required this.entries,
    required this.title,
    required this.author,
    required this.chapters,
    required this.toc,
  });

  final String filePath;
  final int fileLength;

  /// Dấu vân tay từ thư mục trung tâm của ZIP (tên + kích thước + CRC mọi mục).
  /// Không đổi khi người dùng đổi tên hay chép tệp sang chỗ khác, nên vị trí
  /// đọc bám theo nội dung sách thay vì theo đường dẫn.
  final String fingerprint;

  final Map<String, EpubZipEntry> entries;
  final String? title;
  final String? author;
  final List<EpubChapterRef> chapters;

  /// Rỗng khi sách không có mục lục.
  final List<EpubTocEntry> toc;
}

/// Đích của một liên kết nội bộ trong sách.
class EpubLinkTarget {
  const EpubLinkTarget({required this.path, this.fragment});

  final String path;
  final String? fragment;
}

/// Một đoạn chữ cùng kiểu trong một khối.
class EpubTextRun {
  const EpubTextRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.monospace = false,
    this.small = false,
    this.link,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool monospace;

  /// Chữ chỉ số trên/dưới.
  final bool small;

  /// Chỉ có với liên kết NỘI BỘ. Liên kết mạng được giữ như chữ thường.
  final EpubLinkTarget? link;
}

enum EpubTextKind { paragraph, heading, quote, preformatted }

sealed class EpubBlock {
  const EpubBlock();
}

class EpubTextBlock extends EpubBlock {
  const EpubTextBlock({
    required this.kind,
    required this.runs,
    this.level = 0,
    this.indent = 0,
    this.marker,
    this.continuation = false,
  });

  final EpubTextKind kind;
  final List<EpubTextRun> runs;

  /// 1–6 với [EpubTextKind.heading].
  final int level;

  /// Bậc thụt lề của danh sách/trích dẫn lồng nhau.
  final int indent;

  /// Dấu đầu dòng (`•`, `1.`) của mục danh sách.
  final String? marker;

  /// Phần nối của một đoạn quá dài đã được cắt để cuộn mượt.
  final bool continuation;

  String get plainText => runs.map((run) => run.text).join();
}

class EpubImageBlock extends EpubBlock {
  const EpubImageBlock({required this.path, required this.alt});

  /// null khi ảnh nằm ngoài gói (mạng, `data:`) hoặc đích không tồn tại.
  final String? path;
  final String alt;
}

class EpubRuleBlock extends EpubBlock {
  const EpubRuleBlock();
}

/// Nội dung một chương đã chuyển thành khối hiển thị.
class EpubChapterContent {
  const EpubChapterContent({required this.blocks, required this.anchors});

  final List<EpubBlock> blocks;

  /// `id` trong chương → chỉ số khối.
  final Map<String, int> anchors;
}
