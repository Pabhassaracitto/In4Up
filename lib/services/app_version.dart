// PSRC-UPDATE-001 — so sánh phiên bản, không mạng, không I/O.
//
// Tách khỏi `update_check_service.dart` có chủ đích: đây là phần DUY NHẤT
// dễ sai (so sánh số học trên chuỗi) và cũng là phần duy nhất test được
// mà không cần GitHub, không cần `package_info_plus`, không cần đồng hồ.
//
// Quy tắc so sánh lấy theo SemVer nhưng CHÂM CHƯỚC hơn ở một điểm: bản
// không có tiền tố `v` vẫn hợp lệ, vì tag của repo là `1.36.1` còn tên
// release là «Release 1.36.1» — cả hai đều phải đọc được.

/// Phiên bản đã tách thành các phần so sánh được.
///
/// `1.36.1+41` → major 1, minor 36, patch 1, build 41.
/// `1.36.1-beta.2` → prerelease ['beta', '2'].
class AppVersion implements Comparable<AppVersion> {
  const AppVersion._(
    this.major,
    this.minor,
    this.patch, {
    this.build,
    this.preRelease = const [],
    required this.raw,
  });

  final int major;
  final int minor;
  final int patch;

  /// Số build (`+41` trong pubspec). Có thể null khi đọc từ tag GitHub.
  final int? build;

  /// Đuôi trước dấu `+`, ví dụ `-beta.2` → `['beta', '2']`.
  final List<String> preRelease;

  /// Chuỗi gốc đã parse — để hiển thị lại nguyên văn cho người dùng.
  final String raw;

  /// Parse chuỗi phiên bản. Trả `null` thay vì ném lỗi: dữ liệu này đến
  /// từ mạng (tag GitHub), nên "không đọc được" là trạng thái BÌNH THƯỜNG
  /// phải xử lý, không phải ngoại lệ cần bắt.
  ///
  /// Chấp nhận: `1.36.1`, `v1.36.1`, `Release 1.36.1`, `1.36`, `1.36.1+41`,
  /// `1.36.1-beta.2`, `1.36.1-beta.2+41`.
  static AppVersion? tryParse(String? input) {
    if (input == null) return null;
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    // Bỏ tiền tố chữ bất kỳ («Release », «v», «In4Up v») rồi lấy cụm số.
    //
    // PHẢI ưu tiên mẫu có ĐỦ BA PHẦN trước: chuỗi thật như «In4Up v1.36.1»
    // có số 4 nằm trong tên app, và mẫu lỏng lẻo sẽ bắt đúng số 4 đó →
    // đọc thành phiên bản 4.0.0. Đã đo được bằng tay, không phải giả định.
    final strict = RegExp(r'(\d+)\.(\d+)\.(\d+)').firstMatch(trimmed);
    final loose = RegExp(r'(\d+)(?:\.(\d+))?(?:\.(\d+))?').firstMatch(trimmed);
    final match = strict ?? loose;
    if (match == null) return null;

    final major = int.tryParse(match.group(1) ?? '');
    if (major == null) return null;
    final minor = int.tryParse(match.group(2) ?? '0') ?? 0;
    final patch = int.tryParse(match.group(3) ?? '0') ?? 0;

    var rest = trimmed.substring(match.end);

    // Tách build TRƯỚC, vì `-beta+41` hợp lệ còn `+41-beta` thì không —
    // đọc theo thứ tự SemVer để không nuốt nhầm dấu `+` nằm trong tiền tố.
    int? build;
    final plus = rest.indexOf('+');
    if (plus >= 0) {
      build = int.tryParse(RegExp(r'\d+').stringMatch(rest.substring(plus)) ?? '');
      rest = rest.substring(0, plus);
    }

    final pre = <String>[];
    final dash = rest.indexOf('-');
    if (dash >= 0) {
      for (final part in rest.substring(dash + 1).split('.')) {
        final cleaned = part.trim();
        if (cleaned.isNotEmpty) pre.add(cleaned.toLowerCase());
      }
    }

    return AppVersion._(
      major,
      minor,
      patch,
      build: build,
      preRelease: pre,
      raw: trimmed,
    );
  }

  /// Bản phát hành chính thức (không có đuôi `-beta`).
  bool get isStable => preRelease.isEmpty;

  /// `1.36.1` — không kèm số build, để hiển thị gọn.
  String get short => '$major.$minor.$patch';

  /// `1.36.1+41` — đầy đủ khi cần nói chính xác máy đang chạy bản nào.
  String get full => build == null ? short : '$short+$build';

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);

    // Cùng số phiên bản: bản CHÍNH THỨC mới hơn bản thử nghiệm.
    // `1.36.1` > `1.36.1-beta.2` — đúng SemVer.
    if (preRelease.isEmpty && other.preRelease.isNotEmpty) return 1;
    if (preRelease.isNotEmpty && other.preRelease.isEmpty) return -1;
    for (var i = 0; i < preRelease.length && i < other.preRelease.length; i++) {
      final a = preRelease[i], b = other.preRelease[i];
      final an = int.tryParse(a), bn = int.tryParse(b);
      // Số so với số theo giá trị; số luôn nhỏ hơn chữ («beta.2» < «beta.rc»).
      if (an != null && bn != null) {
        final c = an.compareTo(bn);
        if (c != 0) return c;
      } else if (an != null) {
        return -1;
      } else if (bn != null) {
        return 1;
      } else {
        final c = a.compareTo(b);
        if (c != 0) return c;
      }
    }
    final c = preRelease.length.compareTo(other.preRelease.length);
    if (c != 0) return c;

    // Số build chỉ là thứ tự ĐÓNG GÓI, không phải "mới hơn về tính năng" —
    // chỉ dùng khi mọi thứ khác bằng nhau.
    return (build ?? 0).compareTo(other.build ?? 0);
  }

  /// Bản [candidate] có mới hơn bản hiện tại không.
  ///
  /// Quyết định có chủ đích: khi hai bản CÙNG số phiên bản nhưng khác số
  /// build, ta KHÔNG báo có bản mới. Người dùng không phân biệt được
  /// `1.36.1+41` với `1.36.1+42`, và bắt họ cài lại một file 200 MB để nhận
  /// thay đổi không nhìn thấy được là việc xấu. Chỉ báo khi số phiên bản
  /// (major.minor.patch) thực sự lớn hơn.
  bool isOutdatedBy(AppVersion candidate) {
    if (candidate.major != major) return candidate.major > major;
    if (candidate.minor != minor) return candidate.minor > minor;
    if (candidate.patch != patch) return candidate.patch > patch;
    return false;
  }

  /// Người dùng đang chạy bản thử nghiệm (`-beta`) — khi đó KHÔNG nên nhắc
  /// họ nâng lên bản chính thức cùng số, vì thường là một bước lùi.
  bool canBeUpgradedTo(AppVersion candidate) =>
      isOutdatedBy(candidate) || (!isStable && candidate.isStable && candidate.short == short);

  @override
  bool operator ==(Object other) =>
      other is AppVersion && other.full == full && other.preRelease.join('.') == preRelease.join('.');

  @override
  int get hashCode => Object.hash(full, preRelease.join('.'));

  @override
  String toString() => full;
}
