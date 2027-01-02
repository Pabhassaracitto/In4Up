import '../models/dict_info.dart';

/// Lọc BỘ TỪ ĐIỂN theo ngôn ngữ của chữ cần tra (THƯ-52, TIPI-TAP-WORDLIST-001).
///
/// Vì sao phải có: màn Từ điển tra trong **mọi** bộ đang bật. Từ tiếng Việt
/// chạm trong bản dịch Tipiṭaka mà tra cả bộ Anh–Việt/Pháp–Việt thì có thể ra
/// một mục trùng chữ nhưng **khác ngôn ngữ** — người học đọc nghĩa của một từ
/// không phải từ mình vừa chạm. Ở đây chỉ so **khai báo** `sourceLang` của bộ
/// (thứ người dùng thấy trong Quản lý từ điển), không đoán theo tên bộ, không
/// đoán theo chữ trong mục từ, và **không tự tải** bộ nào.

/// Mã ngôn ngữ gốc để SO SÁNH: `VI`, `vi-VN`, `vi_VN` → `vi`.
///
/// Trả `null` khi không xác định (`''`, `und`, `mul`, `zxx`, `?`) — không xác
/// định thì KHÔNG được coi là khớp bất cứ ngôn ngữ nào.
String? dictLanguageBase(String? code) {
  final normalized = (code ?? '').trim().toLowerCase().replaceAll('_', '-');
  if (normalized.isEmpty) return null;
  final dash = normalized.indexOf('-');
  final base = dash < 0 ? normalized : normalized.substring(0, dash);
  if (base.isEmpty) return null;
  const unknown = <String>{'und', 'mul', 'zxx', 'unknown', '?'};
  if (unknown.contains(base)) return null;
  return base;
}

/// Pāḷi mang hai mã tuỳ nguồn khai (`pi` ISO-639-1 / `pli` ISO-639-3).
bool _isPaliBase(String base) => base == 'pi' || base == 'pli';

/// Bộ này có phục vụ [language] không (dựa trên khai báo `sourceLang`).
///
/// Bộ không khai ngôn ngữ ⇒ `false`: thà báo "chưa có bộ phù hợp" còn hơn tra
/// nhầm bộ rồi hiện nghĩa của ngôn ngữ khác.
bool dictServesLanguage(DictInfo dict, String language) {
  final declared = dictLanguageBase(dict.sourceLang);
  final wanted = dictLanguageBase(language);
  if (declared == null || wanted == null) return false;
  if (_isPaliBase(declared) || _isPaliBase(wanted)) {
    return _isPaliBase(declared) && _isPaliBase(wanted);
  }
  return declared == wanted;
}

/// Danh sách bộ ĐANG BẬT phù hợp [language], giữ nguyên thứ tự người dùng đã
/// xếp (thứ tự này là thứ tự hiển thị trong màn Từ điển).
///
/// [language] `null`/không xác định ⇒ trả lại **tất cả** bộ đang bật, tức hành
/// vi cũ nguyên vẹn cho mọi lối vào không khai ngôn ngữ.
List<DictInfo> dictionarySourcesForLanguage(
  Iterable<DictInfo> dictionaries,
  String? language,
) {
  final enabled =
      dictionaries.where((dict) => dict.enabled).toList(growable: false);
  if (language == null || dictLanguageBase(language) == null) return enabled;
  return enabled
      .where((dict) => dictServesLanguage(dict, language))
      .toList(growable: false);
}
