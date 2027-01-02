// THƯ-52 (TIPI-TAP-WORDLIST-001) — "chạm MỘT từ" trong khối chữ Tipiṭaka:
// ra đúng từ, đúng khoảng offset (UTF-16, khớp `TextSelection` của Flutter),
// và biết phải tra ở nguồn nào.
//
// Vì sao tách thành tệp THUẦN LOGIC (không import Flutter):
//   * Ranh giới từ là chỗ dễ hỏng nhất mà mắt thường không thấy — dấu Pāḷi
//     (ā ī ū ṅ ñ ṭ ḍ ṇ ḷ ṃ ḥ), dấu tiếng Việt, chữ có dấu tổ hợp (NFD),
//     dấu nháy trong `don't`, gạch nối trong `well-known`, và **chữ không có
//     khoảng trắng** (Thái/Lào/Miến/Trung) — chạm vào giữa câu Thái mà cắt
//     sai thì "tra từ" ra chuỗi vô nghĩa.
//   * Nguồn tra phải nói THẬT: DPD cho Pāḷi, bộ từ điển đã cài cho ngôn ngữ
//     khác, và `none` khi máy chưa có nguồn nào — KHÔNG được đoán, KHÔNG được
//     tự tải, KHÔNG được giả vờ đã tra ra nghĩa.
//
// Hai hàm dưới đây là thứ có test hành vi thật (`test/vocabulary/`), đúng
// yêu cầu nghiệm thu của THƯ-52 ("source-scan không thay hành vi").

/// Nguồn tra từ cho một khối chữ của reader.
enum TipitakaLookupSource {
  /// Digital Pāḷi Dictionary (đã cài trên máy, tra offline).
  dpd,

  /// Bộ từ điển người dùng đã cài (MDX/SQLite) — dùng cho ngôn ngữ bản dịch.
  installedDictionary,

  /// Máy chưa có nguồn phù hợp ⇒ phải NÓI RÕ, vẫn cho phép lưu Wordlist.
  none,
}

/// Một từ (hoặc cụm không khoảng trắng) dưới điểm chạm.
class TipitakaTapTarget {
  const TipitakaTapTarget({
    required this.word,
    required this.start,
    required this.end,
    required this.isWholeCluster,
  });

  /// Chuỗi đúng như trong khối chữ — KHÔNG trim, KHÔNG đổi dấu.
  final String word;

  /// Biên half-open theo đơn vị UTF-16 trong khối chữ (cùng hệ với
  /// `TextSelection.start/end`), nên dùng thẳng được cho neo nguồn.
  final int start;
  final int end;

  /// `true` khi cả cụm chữ không dấu cách được chọn (Thái/Lào/Miến) — UI dùng
  /// để gọi đúng nhãn "cụm" thay vì "từ".
  final bool isWholeCluster;

  int get length => end - start;

  @override
  String toString() =>
      'TipitakaTapTarget($word, $start..$end, cluster: $isWholeCluster)';
}

/// Chữ cái/số/dấu tổ hợp — dùng chung hệ `\p{L}\p{M}\p{N}` với
/// `trimBoundaryPunct` của tab Đọc (một định nghĩa "ký tự thuộc từ" cho cả app).
final RegExp _wordRunePattern = RegExp(r'^[\p{L}\p{M}\p{N}]$', unicode: true);

bool _isWordRune(int rune) => _wordRunePattern.hasMatch(String.fromCharCode(rune));

/// Dấu nối được phép NẰM TRONG từ: `don't`, `well-known`, `cà-phê`.
const Set<int> _innerJoiners = {
  0x27, // '
  0x2019, // ’
  0x2D, // -
  0x2010, // ‐
  0x2011, // ‑
};

/// Chữ Hán/Kana/Hangul: một chạm = MỘT chữ, vì ngôn ngữ này không có khoảng
/// trắng giữa từ và cả câu là một "cụm" vô nghĩa để tra từ điển.
bool _isSingleUnitScript(int rune) =>
    (rune >= 0x3040 && rune <= 0x30FF) || // Hiragana + Katakana
    (rune >= 0x3400 && rune <= 0x4DBF) || // CJK ext A
    (rune >= 0x4E00 && rune <= 0x9FFF) || // CJK unified
    (rune >= 0xF900 && rune <= 0xFAFF) || // CJK compat
    (rune >= 0xAC00 && rune <= 0xD7AF); // Hangul syllables

/// Chữ không (hoặc rất ít) dùng khoảng trắng giữa từ. Cả cụm là đơn vị tra
/// hợp lý duy nhất khi máy chưa có bộ tách từ — nhưng phải CHẶN độ dài, nếu
/// không "cụm" thành cả đoạn văn và tra từ điển chắc chắn không ra.
bool _isSpacelessScript(int rune) =>
    (rune >= 0x0E00 && rune <= 0x0E7F) || // Thai
    (rune >= 0x0E80 && rune <= 0x0EFF) || // Lao
    (rune >= 0x1000 && rune <= 0x109F) || // Myanmar
    (rune >= 0xA9E0 && rune <= 0xA9FF) || // Myanmar ext B
    (rune >= 0xAA60 && rune <= 0xAA7F) || // Myanmar ext A
    (rune >= 0x1780 && rune <= 0x17FF); // Khmer

/// Trần số rune cho một "từ" ở chữ không khoảng trắng. Không có bộ tách từ
/// trên máy; 32 rune đủ cho đầu từ ghép Thái/Miến thường gặp và vẫn nhỏ hơn
/// một câu. Vượt trần ⇒ lấy cụm quanh điểm chạm, KHÔNG lấy cả đoạn.
const int maxSpacelessClusterRunes = 32;

int _utf16Length(int rune) => rune > 0xFFFF ? 2 : 1;

/// Từ (hoặc cụm) dưới [offset] của [text]; `null` khi điểm chạm không có chữ
/// (dấu câu, khoảng trắng, chuỗi rỗng).
TipitakaTapTarget? tipitakaTapTargetAt(String text, int offset) {
  if (text.isEmpty) return null;

  // Bảng rune → offset UTF-16: cắt giữa một cặp surrogate là hỏng ký tự, và
  // biên trả về phải cắm thẳng được vào `TextSelection`.
  final runes = <int>[];
  final starts = <int>[];
  var utf16 = 0;
  for (final rune in text.runes) {
    runes.add(rune);
    starts.add(utf16);
    utf16 += _utf16Length(rune);
  }

  final clamped = offset.clamp(0, text.length).toInt();
  var index = starts.length - 1;
  for (var i = 0; i < starts.length; i++) {
    if (starts[i] > clamped) break;
    index = i;
  }

  // Chạm vào khoảng trắng/dấu câu: ngón tay thường đặt ngay SAU từ vừa đọc,
  // nên ưu tiên lùi một rune; không có thì tiến một rune. Không có chữ nào
  // quanh đó ⇒ không đoán bừa.
  if (!_isWordRune(runes[index])) {
    if (index - 1 >= 0 && _isWordRune(runes[index - 1])) {
      index -= 1;
    } else if (index + 1 < runes.length && _isWordRune(runes[index + 1])) {
      index += 1;
    } else {
      return null;
    }
  }

  var first = index;
  var last = index;
  // Mở rộng theo VÒNG: (a) chữ/số/dấu tổ hợp liền kề, (b) dấu nối NẰM GIỮA
  // hai mảnh chữ (`well-known`). Phải lặp cả hai bước, không chỉ bước (b):
  // bắt đầu ở `known` trong `well-known`, bước (b) mở sang `l` rồi phải quay
  // lại bước (a) mới lấy hết `well` — nếu không sẽ ra `l-known` (lỗi đã thấy
  // trên CI, run 52674334494).
  var grew = true;
  while (grew) {
    grew = false;
    while (first > 0 && _isWordRune(runes[first - 1])) {
      first--;
      grew = true;
    }
    while (last + 1 < runes.length && _isWordRune(runes[last + 1])) {
      last++;
      grew = true;
    }
    if (first - 2 >= 0 &&
        _innerJoiners.contains(runes[first - 1]) &&
        _isWordRune(runes[first - 2])) {
      first -= 2;
      grew = true;
    }
    if (last + 2 < runes.length &&
        _innerJoiners.contains(runes[last + 1]) &&
        _isWordRune(runes[last + 2])) {
      last += 2;
      grew = true;
    }
  }

  // Chữ Hán/Kana: đúng một ký tự.
  if (_isSingleUnitScript(runes[index])) {
    first = index;
    last = index;
  } else if (_isSpacelessScript(runes[index]) &&
      last - first + 1 > maxSpacelessClusterRunes) {
    // Cụm quá dài (cả câu không dấu cách): lấy cửa sổ quanh điểm chạm thay vì
    // nuốt cả đoạn — tra từ điển một câu Thái/Miến là chắc chắn không ra.
    final half = maxSpacelessClusterRunes ~/ 2;
    final windowFirst = (index - half)
        .clamp(first, last - maxSpacelessClusterRunes + 1)
        .toInt();
    first = windowFirst;
    last = windowFirst + maxSpacelessClusterRunes - 1;
  }

  final start = starts[first];
  final end = last + 1 < starts.length ? starts[last + 1] : text.length;
  if (end <= start) return null;
  final word = text.substring(start, end);
  if (word.trim().isEmpty) return null;
  return TipitakaTapTarget(
    word: word,
    start: start,
    end: end,
    // Nhãn "cụm" chỉ dành cho chữ vốn không có khoảng trắng giữa từ; chữ Hán
    // một ký tự vẫn là "từ".
    isWholeCluster: _isSpacelessScript(runes[index]),
  );
}

/// Chuẩn hoá mã ngôn ngữ để SO SÁNH: `vi-VN` ≡ `vi_VN` ≡ `VI`, `pi` ≡ `pli`.
String normalizeTipitakaLanguage(String language) =>
    language.trim().toLowerCase().replaceAll('_', '-');

String _baseLanguage(String language) {
  final normalized = normalizeTipitakaLanguage(language);
  final dash = normalized.indexOf('-');
  return dash < 0 ? normalized : normalized.substring(0, dash);
}

/// Mã ngôn ngữ GỐC để LƯU vào kho từ vựng: bỏ vùng và quy Pāḷi về một mã
/// (`vi-VN` → `vi`, `pli` → `pi`).
///
/// Kho từ vựng so mã ngôn ngữ theo phần gốc nhưng **không** biết `pi` ≡ `pli`,
/// nên nếu lưu nguyên `pli` thì lần chạm sau (mã `pi`) sẽ bị coi là từ khác
/// ngôn ngữ và sinh mục trùng. Quy về một mã ngay ở cửa vào là chỗ duy nhất
/// phân biệt được — sau đó mọi so sánh đều nhất quán.
String tipitakaBaseLanguage(String language) {
  final base = _baseLanguage(language);
  if (base.isEmpty) return 'pi';
  return base == 'pli' ? 'pi' : base;
}

/// Pāḷi được ghi bằng nhiều mã (`pi` chuẩn ISO-639-1, `pli` ISO-639-3).
bool isTipitakaPaliLanguage(String language) {
  final base = _baseLanguage(language);
  return base == 'pi' || base == 'pli';
}

/// Mã ngôn ngữ không xác định ⇒ KHÔNG đoán nguồn từ điển.
bool _isUnknownLanguage(String language) {
  const unknown = {'', 'und', 'mul', 'zxx', 'unknown'};
  return unknown.contains(_baseLanguage(language));
}

/// Hai mã ngôn ngữ có trỏ về cùng một ngôn ngữ không (đối chiếu khai báo của
/// bộ từ điển đã cài với ngôn ngữ của khối chữ).
bool tipitakaLanguageMatches(String? declared, String language) {
  if (declared == null) return false;
  final left = _baseLanguage(declared);
  final right = _baseLanguage(language);
  if (left.isEmpty || right.isEmpty) return false;
  if (left == 'pi' || left == 'pli') {
    return right == 'pi' || right == 'pli';
  }
  return left == right;
}

/// Quyết định nguồn tra — hàm THUẦN, không chạm đĩa/mạng, nên test được và
/// không bao giờ tự tải từ điển sau lưng người dùng.
///
/// * Pāḷi  → DPD nếu đã cài; nếu chưa, dùng bộ từ điển đã cài có khai Pāḷi.
/// * Khác  → bộ từ điển đã cài phù hợp ngôn ngữ đó.
/// * Không có gì phù hợp → [TipitakaLookupSource.none] (UI phải nói rõ).
TipitakaLookupSource tipitakaLookupSourceFor(
  String language, {
  bool dpdInstalled = false,
  bool dictionaryInstalled = false,
}) {
  if (_isUnknownLanguage(language)) return TipitakaLookupSource.none;
  if (isTipitakaPaliLanguage(language)) {
    if (dpdInstalled) return TipitakaLookupSource.dpd;
    return dictionaryInstalled
        ? TipitakaLookupSource.installedDictionary
        : TipitakaLookupSource.none;
  }
  return dictionaryInstalled
      ? TipitakaLookupSource.installedDictionary
      : TipitakaLookupSource.none;
}
