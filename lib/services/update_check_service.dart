// PSRC-UPDATE-001 — báo «có bản mới» khi phân phối ngoài store.
//
// VÌ SAO CẦN: khi app lên Google Play, nền tảng tự cập nhật và tự nhắc. Ở
// đây app phát hành qua GitHub Releases, nên KHÔNG có cơ chế đó. Không nhắc
// thì người dùng kẹt ở bản cũ có bug — đúng lý do phần này tồn tại.
//
// PHẠM VI CỐ Ý HẸP (theo quyết định PSRC-UPDATE-001):
//   · CHỈ báo. KHÔNG tự tải. KHÔNG tự cài.
//   · Người dùng tự mở trang Release rồi tự cài — trình cài đặt của hệ điều
//     hành lo phần còn lại.
//
// Vì sao không tự cài: tự cài cần quyền `REQUEST_INSTALL_PACKAGES`, cần
// xử lý FileProvider, cần khớp đúng kiến trúc CPU (`arm64-v8a` trong tên
// file) và đúng flavor (stable/dev/beta). Làm sai một bước là người dùng
// nhận «Ứng dụng chưa được cài đặt» mà không hiểu vì sao — tệ hơn nhiều so
// với một nút mở link. Giai đoạn này chọn cách chắc chắn chạy được.
//
// Nguồn dữ liệu: GitHub Releases API của CHÍNH repo này. Không cần server
// riêng, không cần token (repo công khai), và changelog đã có sẵn trong
// phần body của release.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'app_version.dart';
import 'storage_service.dart';

/// Repo phát hành — hằng số, không đọc từ cấu hình: đổi repo thì phải sửa
/// code và test, không phải sửa một file cấu hình người dùng tải về được.
const String kUpdateRepoOwner = 'Pabhassaracitto';
const String kUpdateRepoName = 'In4Up';

/// Trang phát hành cho người dùng cuối.
String get kUpdateReleasesPageUrl =>
    'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/latest';

/// Kết quả một lần kiểm tra.
enum UpdateStatus {
  /// Đang chạy bản mới nhất.
  upToDate,

  /// Có bản mới hơn.
  available,

  /// Người dùng đã bấm «Bỏ qua bản này» cho đúng phiên bản đó.
  skipped,

  /// Không kiểm tra được (mạng lỗi, API đổi, đang chạy bản beta…).
  unknown,
}

/// Một bản phát hành đọc được từ GitHub.
@immutable
class AppRelease {
  const AppRelease({
    required this.version,
    required this.title,
    required this.notes,
    required this.pageUrl,
    this.apkUrl,
    this.publishedAt,
    this.isPrerelease = false,
  });

  final AppVersion version;
  final String title;

  /// Changelog ngắn — lấy từ body của release, đã cắt gọn.
  final String notes;

  /// Trang release để mở bằng trình duyệt.
  final String pageUrl;

  /// Link tải APK trực tiếp, nếu release có asset `.apk` khớp kiến trúc.
  final String? apkUrl;

  final DateTime? publishedAt;
  final bool isPrerelease;
}

/// Kết quả đầy đủ: trạng thái + dữ liệu để hiển thị.
@immutable
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.current,
    this.release,
    this.error,
  });

  final UpdateStatus status;
  final AppVersion? current;
  final AppRelease? release;

  /// Thông điệp lỗi kỹ thuật — chỉ dùng cho log, KHÔNG hiển thị thô cho
  /// người dùng (họ không đọc được `SocketException`).
  final String? error;

  bool get hasUpdate => status == UpdateStatus.available;
}

/// Nơi lưu hai thứ duy nhất cần nhớ giữa các lần mở app: phiên bản đã «Bỏ
/// qua» và mốc lần kiểm tra gần nhất.
///
/// Tách thành interface vì `StorageService` là singleton Hive — trong unit
/// test không có Hive box nào mở, và bơm một bản giả vào đây rẻ hơn nhiều so
/// với dựng cả Hive chỉ để kiểm tra hai khoá.
abstract class UpdateStore {
  String? get skippedVersion;
  Future<void> setSkippedVersion(String version);
  int? get lastCheckEpochMs;
  Future<void> setLastCheckEpochMs(int epochMs);
}

/// Bản thật, dùng `StorageService`.
class HiveUpdateStore implements UpdateStore {
  HiveUpdateStore([StorageService? storage])
      : _storage = storage ?? StorageService();

  final StorageService _storage;

  static const String _skipKey = 'update_skipped_version_v1';
  static const String _lastCheckKey = 'update_last_check_epoch_v1';

  @override
  String? get skippedVersion => _storage.getSetting<String>(_skipKey);

  @override
  Future<void> setSkippedVersion(String version) =>
      _storage.saveSetting(_skipKey, version);

  @override
  int? get lastCheckEpochMs => _storage.getSetting<int>(_lastCheckKey);

  @override
  Future<void> setLastCheckEpochMs(int epochMs) =>
      _storage.saveSetting(_lastCheckKey, epochMs);
}

/// Kiểm tra bản mới từ GitHub Releases.
///
/// Có cache trong bộ nhớ để mở app nhiều lần không gọi mạng nhiều lần, và
/// lưu «đã bỏ qua bản nào» vào Hive để tôn trọng lựa chọn của người dùng
/// qua các lần mở app.
class UpdateCheckService {
  UpdateCheckService({
    http.Client? client,
    UpdateStore? store,
    Future<AppVersion?> Function()? currentVersionOverride,
  })  : _client = client ?? http.Client(),
        _store = store ?? HiveUpdateStore(),
        _currentVersionOverride = currentVersionOverride;

  final http.Client _client;
  final UpdateStore _store;

  /// Cho test bơm phiên bản hiện tại thay vì gọi `PackageInfo` (plugin
  /// native không chạy được trong unit test).
  final Future<AppVersion?> Function()? _currentVersionOverride;

  /// Giãn cách tối thiểu giữa hai lần tự kiểm tra. Sáu giờ là đủ: bản phát
  /// hành không dày hơn thế, mà mỗi lần mở app đều gọi mạng thì vừa tốn pin
  /// vừa lộ thói quen sử dụng của người dùng cho một việc không gấp.
  static const Duration minInterval = Duration(hours: 6);

  static final UpdateCheckService instance = UpdateCheckService();

  UpdateCheckResult? _cached;
  DateTime? _cachedAt;

  /// Version hiện tại của app, đọc từ package info. Cache lại vì gọi native
  /// channel mỗi lần không cần thiết.
  AppVersion? _current;

  Future<AppVersion?> currentVersion() async {
    // Dùng `?.call()` chứ không `if (x != null) x()`: trường hợp này Dart
    // KHÔNG promote được trường (field promotion cần Dart ≥3.2, repo ghim
    // ngôn ngữ thấp hơn), nên lời gọi trực tiếp sẽ là lỗi biên dịch.
    final override = _currentVersionOverride;
    if (override != null) return override();
    final cached = _current;
    if (cached != null) return cached;
    try {
      final info = await PackageInfo.fromPlatform();
      _current = AppVersion.tryParse('${info.version}+${info.buildNumber}');
    } catch (e) {
      debugPrint('⚠️ UPDATE: không đọc được PackageInfo ($e)');
    }
    return _current;
  }

  /// Phiên bản người dùng đã chọn «Bỏ qua», nếu có.
  String? get skippedVersion => _store.skippedVersion;

  Future<void> skipVersion(String version) => _store.setSkippedVersion(version);

  /// Bỏ «Bỏ qua» — để nút «Nhắc lại» hoạt động.
  Future<void> clearSkip() => _store.setSkippedVersion('');

  DateTime? get _lastCheck {
    final epoch = _store.lastCheckEpochMs;
    return epoch == null ? null : DateTime.fromMillisecondsSinceEpoch(epoch);
  }

  bool get _checkedRecently {
    final at = _lastCheck;
    return at != null && DateTime.now().difference(at) < minInterval;
  }

  /// Kiểm tra bản mới.
  ///
  /// [force] = true khi người dùng bấm «Kiểm tra ngay»: bỏ qua giãn cách và
  /// cache, vì họ đang chờ kết quả và im lặng trả cache cũ là hành vi xấu.
  Future<UpdateCheckResult> check({bool force = false}) async {
    final current = await currentVersion();
    if (current == null) {
      return const UpdateCheckResult(
        status: UpdateStatus.unknown,
        current: null,
        error: 'Không đọc được phiên bản đang chạy',
      );
    }

    // Ứng dụng web không tự cài lại được — trình duyệt lo. Vẫn kiểm tra để
    // hiện «có bản mới, tải lại trang», nhưng không bao giờ hứa cài được.
    if (!force && _cached != null && _cachedAt != null) {
      final age = DateTime.now().difference(_cachedAt!);
      if (age < minInterval) return _cached!;
    }
    if (!force && _checkedRecently && _cached != null) return _cached!;

    try {
      final release = await _fetchLatestRelease();
      if (release == null) {
        return UpdateCheckResult(
          status: UpdateStatus.unknown,
          current: current,
          error: 'Không đọc được thông tin phát hành',
        );
      }

      final UpdateStatus status;
      if (current.canBeUpgradedTo(release.version)) {
        status = skippedVersion == release.version.short
            ? UpdateStatus.skipped
            : UpdateStatus.available;
      } else {
        status = UpdateStatus.upToDate;
      }

      final result = UpdateCheckResult(
        status: status,
        current: current,
        release: release,
      );
      _cached = result;
      _cachedAt = DateTime.now();
      await _store.setLastCheckEpochMs(DateTime.now().millisecondsSinceEpoch);
      return result;
    } catch (e) {
      // Mạng lỗi KHÔNG phải lỗi của người dùng và không được chặn app. Ghi
      // log rồi trả `unknown` — màn cài đặt sẽ hiện «chưa kiểm tra được»
      // kèm nút thử lại.
      debugPrint('⚠️ UPDATE: kiểm tra thất bại ($e)');
      return UpdateCheckResult(
        status: UpdateStatus.unknown,
        current: current,
        error: e.toString(),
      );
    }
  }

  /// Gọi GitHub Releases API. Trả `null` khi không có bản phát hành nào dùng
  /// được (repo chưa có release, hoặc chỉ có pre-release mà ta đang chạy
  /// bản chính thức).
  Future<AppRelease?> _fetchLatestRelease() async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$kUpdateRepoOwner/$kUpdateRepoName/releases?per_page=10',
    );
    final res = await _client.get(
      uri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        // GitHub API từ chối request không có User-Agent.
        'User-Agent': 'In4Up-update-check',
      },
    ).timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      // Không dùng `HttpException` của `dart:io`: nó không tồn tại trên
      // Web, và file này phải biên dịch được cho cả bản web.
      throw Exception('GitHub trả ${res.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! List) throw const FormatException('Dữ liệu không phải danh sách');

    final current = await currentVersion();
    // Đang chạy bản chính thức thì CHỈ xét bản chính thức: nhắc người dùng
    // thường nâng lên `-beta` là đẩy họ vào bản chưa chín.
    final allowPre = current != null && !current.isStable;

    AppRelease? best;
    for (final entry in decoded) {
      if (entry is! Map<String, dynamic>) continue;
      if (entry['draft'] == true) continue;
      final isPre = entry['prerelease'] == true;
      if (isPre && !allowPre) continue;

      final version = AppVersion.tryParse(entry['tag_name']?.toString()) ??
          AppVersion.tryParse(entry['name']?.toString());
      if (version == null) continue;

      final pageUrl = entry['html_url']?.toString() ?? kUpdateReleasesPageUrl;
      String? apkUrl;
      final assets = entry['assets'];
      if (assets is List) {
        for (final a in assets) {
          if (a is! Map) continue;
          final name = a['name']?.toString().toLowerCase() ?? '';
          final url = a['browser_download_url']?.toString();
          if (url == null) continue;
          if (name.endsWith('.apk')) {
            // Ưu tiên APK khớp kiến trúc đang chạy, nhưng vẫn nhận APK
            // chung nếu đó là thứ duy nhất có.
            if (name.contains('arm64')) {
              apkUrl = url;
              break;
            }
            apkUrl ??= url;
          }
        }
      }

      final body = entry['body']?.toString() ?? '';
      final candidate = AppRelease(
        version: version,
        title: entry['name']?.toString() ?? version.short,
        notes: _trimNotes(body),
        pageUrl: pageUrl,
        apkUrl: apkUrl,
        publishedAt: DateTime.tryParse(entry['published_at']?.toString() ?? ''),
        isPrerelease: isPre,
      );
      if (best == null || candidate.version.compareTo(best.version) > 0) {
        best = candidate;
      }
    }
    return best;
  }

  /// Cắt changelog xuống mức đọc được trong một sheet.
  ///
  /// Không cắt giữa từ: dừng ở dấu xuống dòng gần nhất trước giới hạn để
  /// người đọc không thấy câu cụt giữa chừng.
  static String _trimNotes(String body, {int maxChars = 600}) {
    final text = body.trim();
    if (text.isEmpty) return '';
    if (text.length <= maxChars) return text;
    final cut = text.lastIndexOf('\n', maxChars);
    final end = cut > maxChars ~/ 2 ? cut : maxChars;
    return '${text.substring(0, end).trimRight()}…';
  }
}
