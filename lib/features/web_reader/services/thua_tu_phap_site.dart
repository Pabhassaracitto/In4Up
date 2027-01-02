// WEB-THUA-TU-PHAP-001 (THƯ-58) — Thừa Tự Pháp trên thuatuphap-edu.org.
//
// Lối vào của trang trong Web Reader: MỘT preset collection trong dashboard
// sẵn có (không trình duyệt song song, không thay trang chủ, không đụng bộ
// sưu tập/dấu trang/lịch sử của người dùng — preset là dữ liệu cố định trong
// code như các preset Pháp thoại/English sẵn có, tách bạch với user
// collections lưu trong Hive).
//
// URL + tên lĩnh vực lấy từ chính trang chủ của site (mục "Lĩnh vực học
// tập", kiểm 2026-12-31): trang chính + 11 phân miền + Kinh nhật tụng trên
// cùng tên miền. Chỉ MỞ trang bằng luồng Web Reader hiện có (mạng chỉ phát
// sinh khi người dùng bấm) — không crawl, không tải offline, không sao chép
// nội dung; điều hướng liên phân miền và link ra ngoài giữ chính sách sẵn có
// của reader (xem `_decideNavigation` trong web_reader_screen.dart).
//
// File THUẦN (không plugin, không IO) ⇒ test CI không cần mạng.

import '../models/web_collection.dart';

/// Phân loại một URL thuộc trang Thừa Tự Pháp hay không — dùng để các test
/// điều hướng neo hành vi "cùng site / phân miền đi tiếp trong reader".
class ThuaTuPhapSite {
  ThuaTuPhapSite._();

  /// Tên hiển thị của trang (tên riêng — giữ nguyên mọi locale).
  static const String displayName = 'Thừa Tự Pháp';

  static const String apexHost = 'thuatuphap-edu.org';

  /// Trang chính — lối vào duy nhất được mở mặc định.
  static const String homeUrl = 'https://thuatuphap-edu.org/';

  static const WebCollectionLink homeLink = WebCollectionLink(
    id: 'ttphap-home',
    title: displayName,
    url: homeUrl,
    note: 'Trang chính — các lĩnh vực học tập Phật pháp.',
  );

  /// Lĩnh vực học tập: tên + ghi chú là tagline site tự công bố ở trang chủ.
  static const List<WebCollectionLink> links = [
    homeLink,
    WebCollectionLink(
      id: 'ttphap-chua',
      title: 'Chùa Online',
      url: 'https://chua.thuatuphap-edu.org/',
      note: 'Đảnh lễ · Tụng kinh · Hành thiền · Khất thực · Pháp Cú mỗi ngày',
    ),
    WebCollectionLink(
      id: 'ttphap-pali',
      title: 'Pāḷi',
      url: 'https://pali.thuatuphap-edu.org/',
      note: 'Từ vựng · Ngữ pháp · Kinh văn',
    ),
    WebCollectionLink(
      id: 'ttphap-hanvan',
      title: 'Hán văn',
      url: 'https://hanvan.thuatuphap-edu.org/',
      note: 'Bộ thủ · Hán tự · Hán văn Phật học',
    ),
    WebCollectionLink(
      id: 'ttphap-english',
      title: 'Anh văn Phật pháp',
      url: 'https://english.thuatuphap-edu.org/',
      note: 'Từ vựng · Viết · Học kinh tiếng Anh',
    ),
    WebCollectionLink(
      id: 'ttphap-thai',
      title: 'Tiếng Thái Phật học',
      url: 'https://thai.thuatuphap-edu.org/',
      note: 'Chữ cái · Tụng Pāli chữ Thái · Pháp thoại',
    ),
    WebCollectionLink(
      id: 'ttphap-myanmar',
      title: 'Tiếng Myanmar Phật học',
      url: 'https://myanmar.thuatuphap-edu.org/',
      note: 'Chữ cái · Tụng Pāli chữ Myanmar · Pháp thoại',
    ),
    WebCollectionLink(
      id: 'ttphap-giaoly',
      title: 'Giáo lý nền tảng',
      url: 'https://giaoly.thuatuphap-edu.org/',
      note: 'Tam Bảo · Quy y · Giới · Nghiệp',
    ),
    WebCollectionLink(
      id: 'ttphap-sutta',
      title: 'Học Kinh',
      url: 'https://sutta.thuatuphap-edu.org/',
      note: 'Năm bộ Nikāya',
    ),
    WebCollectionLink(
      id: 'ttphap-vinaya',
      title: 'Luật tạng Pāḷi',
      url: 'https://vinaya.thuatuphap-edu.org/',
      note: 'Giới luật Tỳ-khưu · Vinaya Nam tông',
    ),
    WebCollectionLink(
      id: 'ttphap-vdp',
      title: 'Vi Diệu Pháp',
      url: 'https://vdp.thuatuphap-edu.org/',
      note: 'Bảng Abhidhamma · Bài học · Thuật ngữ',
    ),
    WebCollectionLink(
      id: 'ttphap-vamsa',
      title: 'Lịch sử Phật giáo Nam tông',
      url: 'https://vamsa.thuatuphap-edu.org/',
      note: 'Tích Lan · Đông Nam Á · Việt Nam',
    ),
    WebCollectionLink(
      id: 'ttphap-kinh-nhat-tung',
      title: 'Kinh nhật tụng',
      url: 'https://thuatuphap-edu.org/kinh-nhat-tung',
      note: 'Pāli – Việt song ngữ, tụng kinh mỗi ngày',
    ),
  ];

  /// Preset trong Web Reader — hằng số, không ghi đè dữ liệu người dùng.
  static const WebCollection collection = WebCollection(
    id: 'preset-thua-tu-phap',
    title: displayName,
    description:
        'Học các lĩnh vực Phật pháp trên thuatuphap-edu.org: Pāḷi, Hán văn, '
        'Anh văn, Thái, Myanmar, giáo lý, kinh, luật, Vi Diệu Pháp.',
    emoji: '☸️',
    isPreset: true,
    links: links,
  );

  static String _hostOf(Uri uri) => uri.host.trim().toLowerCase();

  /// Đúng tên miền gốc `thuatuphap-edu.org` (bỏ `www.`).
  static bool isApex(Uri uri) {
    final host = _hostOf(uri);
    return host == apexHost || host == 'www.$apexHost';
  }

  /// Phân miền của trang (vd. `pali.thuatuphap-edu.org`).
  static bool isSubdomain(Uri uri) =>
      _hostOf(uri).endsWith('.$apexHost');

  /// Cùng một site: tên miền gốc hoặc bất kỳ phân miền nào của nó.
  ///
  /// Chống giả mạo: `thuatuphap-edu.org.evil.com` và
  /// `notthuatuphap-edu.org` đều KHÔNG khớp (chỉ khớp đúng host hoặc hậu tố
  /// `.thuatuphap-edu.org`).
  static bool isSameSite(Uri uri) {
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    return isApex(uri) || isSubdomain(uri);
  }

  /// Link preset tương ứng với [uri] (để nhận diện trang đang đọc), hoặc
  /// `null` khi không thuộc danh sách lối vào.
  ///
  /// Ưu tiên đường dẫn cụ thể (trang Kinh nhật tụng trên tên miền gốc) hơn
  /// trang chủ; tên miền gốc với đường dẫn khác vẫn về trang chủ.
  static WebCollectionLink? linkFor(Uri uri) {
    if (!isSameSite(uri)) return null;
    for (final link in links) {
      final linkUri = Uri.parse(link.url);
      if (!_hostOf(linkUri).endsWith(apexHost)) continue;
      if (linkUri.path == '/' || linkUri.path.isEmpty) continue;
      if (_hostOf(linkUri) == _hostOf(uri) &&
          (uri.path == linkUri.path ||
              uri.path.startsWith('${linkUri.path}/'))) {
        return link;
      }
    }
    for (final link in links) {
      final linkUri = Uri.parse(link.url);
      if (linkUri.path != '/' && linkUri.path.isNotEmpty) continue;
      if (_hostOf(linkUri) == _hostOf(uri)) return link;
    }
    // Phân miền chưa có trong danh sách lối vào: vẫn là cùng site.
    return isSubdomain(uri) ? homeLink : null;
  }
}
