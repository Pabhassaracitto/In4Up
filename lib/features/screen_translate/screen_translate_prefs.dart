// lib/features/screen_translate/screen_translate_prefs.dart
//
// Lưu cấu hình của "dịch màn hình toàn hệ thống" (XLAT-SCR-002 · XLAT-SCR-005).
//
// Vì sao lưu riêng chứ không dùng `TranslationService.targetLang`: service
// chạy trong ENGINE NỀN (isolate khác) nên biến RAM của app không với tới
// được. SharedPreferences là file chung của tiến trình Android ⇒ cả hai bên
// đọc được cùng một giá trị. Đây cũng là lý do native luôn gửi kèm
// `targetLanguage`/`sourceLanguage` trong mỗi frame: engine nền không phải
// đoán.
//
// XLAT-SCR-005 (owner 24/10): thêm NGÔN NGỮ NGUỒN và chế độ "kéo chọn vùng".
// Trước đây chỉ lưu ngôn ngữ đích vì pipeline luôn tự nhận diện nguồn — nay
// người dùng chọn được cả hai đầu (kể cả đảo chiều, kể cả hai ngôn ngữ khác
// tiếng Anh).

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/language/app_language.dart';

const String kScreenTranslateTargetPrefKey = 'screen_translate_target_lang';
const String kScreenTranslateSourcePrefKey = 'screen_translate_source_lang';

/// Khoá bật "mỗi lần bấm bong bóng thì kéo chọn vùng" — native đọc trực tiếp
/// file SharedPreferences của Flutter (`flutter.<khoá>`) nên giá trị có hiệu
/// lực ngay, không cần khởi động lại service.
const String kScreenTranslateSelectRegionPrefKey =
    'screen_translate_select_region';

/// Khoá "Thu hoạch từ vựng" (D1 · XLAT-SCR-006 · ADR-0049) — chạm một bong
/// bóng bản dịch ⇒ popup chữ gốc + dịch + nút "Lưu vào Wordlist".
///
/// **Mặc định TẮT**: chỉ khi người dùng bật thì overlay mới nhận chạm trên
/// khung các khối (tắt = giữ nguyên hành vi `FLAG_NOT_TOUCHABLE` như cũ).
const String kScreenTranslateHarvestModePrefKey =
    'screen_translate_harvest_mode';

/// Mã ngôn ngữ đích mặc định khi user chưa chọn gì.
const String kScreenTranslateDefaultTarget = 'VI';

/// Khoá SharedPreferences lưu danh sách gói người dùng CHỦ ĐỘNG loại trừ
/// (bàn phím riêng, app ngân hàng cụ thể, …). Tập mặc định hệ thống nằm trong
/// [kDefaultScreenTranslateExcludedPackages] (không cần lưu).
const String kScreenTranslateExcludedPackagesPrefKey =
    'screen_translate_excluded_packages';

/// Gói mặc định LUÔN bị loại trừ khỏi dịch màn hình — không cần user cấu hình.
///
/// Gồm: bàn phím (dịch bàn phím vô nghĩa + gây chớp), app mật khẩu/ví (bảo
/// mật), và chính app In4Up (không tự dịch chính mình). Ngân hàng/trình duyệt
/// ví được xử lý riêng bởi phát hiện nội dung bảo mật (B4 — FLAG_SECURE),
/// KHÔNG nằm ở đây vì mỗi máy cài app khác nhau.
const Set<String> kDefaultScreenTranslateExcludedPackages = <String>{
  'com.in4up',
  'com.android.inputmethod.latin',
  'com.google.android.inputmethod.latin',
  'com.touchtype.swiftkey',
  'com.blackberry.keyboard',
  'com.lastpass.lpandroid',
  'com.dashlane.android',
  'com.bitwarden.android',
  'keepassdroid.com',
  'com.kunzisoft.keepass.libre',
  'com.avast.android.passwords',
};

/// Trả true nếu [packageName] nằm trong danh sách loại trừ (mặc định ∪ user).
///
/// Thuần Dart (test host VM): so sánh không phân biệt hoa/thường, bỏ qua null /
/// rỗng. [userExcluded] là tập user thêm qua cài đặt (mặc định rỗng).
bool isScreenTranslatePackageBlocked(
  String? packageName,
  Set<String> userExcluded,
) {
  final pkg = packageName?.trim().toLowerCase();
  if (pkg == null || pkg.isEmpty) return false;
  final merged = <String>{
    ...kDefaultScreenTranslateExcludedPackages,
    ...userExcluded,
  }.map((e) => e.toLowerCase());
  return merged.contains(pkg);
}

/// Đọc danh sách gói user CHỦ ĐỘNG loại trừ (mặc định hệ thống không lưu ở đây).
Future<Set<String>> loadScreenTranslateExcludedPackages() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final list =
        prefs.getStringList(kScreenTranslateExcludedPackagesPrefKey);
    return list?.toSet() ?? const <String>{};
  } catch (e) {
    debugPrint('⚠️ screen translate: đọc danh sách loại trừ lỗi: $e');
    return const <String>{};
  }
}

/// Thêm một gói vào danh sách loại trừ (idempotent).
Future<void> saveScreenTranslateExcludedPackage(String packageName) async {
  final pkg = packageName.trim();
  if (pkg.isEmpty) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final current =
        prefs.getStringList(kScreenTranslateExcludedPackagesPrefKey) ??
            const <String>[];
    if (current.contains(pkg)) return;
    await prefs.setStringList(
      kScreenTranslateExcludedPackagesPrefKey,
      <String>[...current, pkg],
    );
  } catch (e) {
    debugPrint('⚠️ screen translate: lưu loại trừ lỗi: $e');
  }
}

/// Xoá một gói khỏi danh sách loại trừ.
Future<void> removeScreenTranslateExcludedPackage(String packageName) async {
  final pkg = packageName.trim();
  if (pkg.isEmpty) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final current =
        prefs.getStringList(kScreenTranslateExcludedPackagesPrefKey) ??
            const <String>[];
    await prefs.setStringList(
      kScreenTranslateExcludedPackagesPrefKey,
      current.where((e) => e != pkg).toList(),
    );
  } catch (e) {
    debugPrint('⚠️ screen translate: xoá loại trừ lỗi: $e');
  }
}

/// Ngôn ngữ nguồn mặc định: để engine tự nhận diện.
const String kScreenTranslateDefaultSource = 'AUTO';

/// Chuẩn hoá mã ngôn ngữ đích về đúng `translationCode` trong catalog.
///
/// Thuần Dart (test host VM): rỗng/null/không có trong catalog → mặc định.
String normalizeScreenTranslateTarget(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return kScreenTranslateDefaultTarget;
  final upper = value.toUpperCase();
  final match = AppLanguageCatalog.languages
      .where((lang) => lang.translationCode.toUpperCase() == upper);
  if (match.isEmpty) return kScreenTranslateDefaultTarget;
  return match.first.translationCode;
}

/// Chuẩn hoá mã ngôn ngữ NGUỒN: 'AUTO' hợp lệ, mã lạ → AUTO.
///
/// Vì sao không rơi về 'EN': dịch sai chiều (lấy tiếng Việt làm nguồn trong
/// khi màn hình là tiếng Anh) tệ hơn nhiều so với việc để engine tự nhận
/// diện — chế độ AUTO vốn đã là mặc định an toàn.
String normalizeScreenTranslateSource(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return kScreenTranslateDefaultSource;
  final upper = value.replaceAll('_', '-').toUpperCase();
  if (upper == 'AUTO' || upper == 'SYSTEM') return kScreenTranslateDefaultSource;
  final resolved = AppLanguageCatalog.maybeFromCode(upper);
  return resolved?.translationCode ?? kScreenTranslateDefaultSource;
}

/// Ngôn ngữ đích gợi ý theo locale ứng dụng/hệ thống.
///
/// Yêu cầu của owner (24/10): mặc định nên là "tiếng Anh ↔ ngôn ngữ hệ thống"
/// chứ không phải luôn luôn `VI`. Người dùng đổi được cả hai đầu trong thẻ
/// cài đặt; đây chỉ là giá trị GỢI Ý cho lần đầu.
String defaultScreenTranslateTargetForLocale(String? localeCode) {
  final resolved = AppLanguageCatalog.maybeFromCode(localeCode);
  return resolved?.translationCode ?? kScreenTranslateDefaultTarget;
}

/// Đọc ngôn ngữ đích đã lưu (không bao giờ throw).
///
/// [fallback] = giá trị dùng khi CHƯA có gì được lưu (UI truyền ngôn ngữ ứng
/// dụng vào đây để lần đầu tiên đã đúng "ngôn ngữ hệ thống").
Future<String> loadScreenTranslateTarget({
  String fallback = kScreenTranslateDefaultTarget,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(kScreenTranslateTargetPrefKey);
    if (saved == null || saved.trim().isEmpty) {
      return normalizeScreenTranslateTarget(fallback);
    }
    return normalizeScreenTranslateTarget(saved);
  } catch (e) {
    debugPrint('⚠️ screen translate: đọc ngôn ngữ đích lỗi: $e');
    return normalizeScreenTranslateTarget(fallback);
  }
}

/// Lưu ngôn ngữ đích; trả về mã đã chuẩn hoá thực sự được lưu.
Future<String> saveScreenTranslateTarget(String raw) async {
  final code = normalizeScreenTranslateTarget(raw);
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kScreenTranslateTargetPrefKey, code);
  } catch (e) {
    debugPrint('⚠️ screen translate: lưu ngôn ngữ đích lỗi: $e');
  }
  return code;
}

/// Đọc ngôn ngữ nguồn đã lưu ('AUTO' khi chưa chọn).
Future<String> loadScreenTranslateSource() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return normalizeScreenTranslateSource(
      prefs.getString(kScreenTranslateSourcePrefKey),
    );
  } catch (e) {
    debugPrint('⚠️ screen translate: đọc ngôn ngữ nguồn lỗi: $e');
    return kScreenTranslateDefaultSource;
  }
}

/// Lưu ngôn ngữ nguồn; trả về mã đã chuẩn hoá.
Future<String> saveScreenTranslateSource(String raw) async {
  final code = normalizeScreenTranslateSource(raw);
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kScreenTranslateSourcePrefKey, code);
  } catch (e) {
    debugPrint('⚠️ screen translate: lưu ngôn ngữ nguồn lỗi: $e');
  }
  return code;
}

/// Đọc chế độ "bấm bong bóng = kéo chọn vùng" (mặc định tắt = dịch cả màn hình).
Future<bool> loadScreenTranslateSelectRegion() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(kScreenTranslateSelectRegionPrefKey) ?? false;
  } catch (e) {
    debugPrint('⚠️ screen translate: đọc chế độ chọn vùng lỗi: $e');
    return false;
  }
}

/// Lưu chế độ "bấm bong bóng = kéo chọn vùng".
Future<void> saveScreenTranslateSelectRegion(bool value) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kScreenTranslateSelectRegionPrefKey, value);
  } catch (e) {
    debugPrint('⚠️ screen translate: lưu chế độ chọn vùng lỗi: $e');
  }
}

/// Đọc chế độ "Thu hoạch từ vựng" (mặc định tắt — ADR-0049).
Future<bool> loadScreenTranslateHarvestMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(kScreenTranslateHarvestModePrefKey) ?? false;
  } catch (e) {
    debugPrint('⚠️ screen translate: đọc chế độ thu hoạch lỗi: $e');
    return false;
  }
}

/// Lưu chế độ "Thu hoạch từ vựng".
Future<void> saveScreenTranslateHarvestMode(bool value) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kScreenTranslateHarvestModePrefKey, value);
  } catch (e) {
    debugPrint('⚠️ screen translate: lưu chế độ thu hoạch lỗi: $e');
  }
}
