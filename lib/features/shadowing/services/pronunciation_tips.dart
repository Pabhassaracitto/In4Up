/// PRON-DIFF-001 — mẹo sửa phát âm theo ÂM VỊ lệch (góc nhìn giáo viên).
///
/// Bảng này nhắm vào lỗi điển hình của người Việt học tiếng Anh (th → s/t,
/// nuốt phụ âm cuối, /r/ rung, /iː/–/ɪ/ không phân biệt…). Chuỗi trả về là
/// chuỗi NGUỒN tiếng Việt — call site PHẢI hiển thị qua `context.uiText(...)`
/// (đủ 8 locale trong `tool/priority_native_pack.json`, rule #5 AGENTS.md).
/// File thuần Dart, không phụ thuộc Flutter ⇒ test được bằng bảng ca.
library;

import 'pronunciation_diff.dart';

class PronunciationTips {
  PronunciationTips._();

  /// Mẹo cho lỗi phụ âm cuối bị nuốt. `{value0}` = âm vị dạng `/t/`.
  static const String finalConsonantTemplate =
      'Mất âm cuối {value0}: người Việt hay nuốt phụ âm cuối — hãy bật rõ âm này ở cuối từ.';

  static const String aspirationTip =
      'Âm /p/ /t/ /k/ đầu từ cần bật hơi mạnh — để tờ giấy trước miệng, giấy phải rung.';

  static const String vietnameseToneTip =
      'Sai dấu thanh: chú ý độ cao và hướng lên xuống của giọng ở từ này.';

  static const String genericTip =
      'Nghe lại mẫu, tập chậm từng âm rồi ghép thành từ, sau đó nói cả câu.';

  static const Map<String, String> _byExpected = {
    'θ': 'Âm /θ/: đặt đầu lưỡi giữa hai hàm răng rồi thổi hơi nhẹ — không đọc thành /s/ hay /t/.',
    'ð': 'Âm /ð/: đầu lưỡi chạm nhẹ giữa hai răng và rung dây thanh — không đọc thành /d/ hay /z/.',
    'ʃ': 'Âm /ʃ/: chu môi về trước, mặt lưỡi nâng gần vòm miệng — hơi dài và mạnh hơn /s/.',
    'ʒ': 'Âm /ʒ/: khẩu hình như /ʃ/ nhưng rung dây thanh (như trong "vision").',
    'tʃ': 'Âm /tʃ/ và /dʒ/: chặn lưỡi ở chân răng trên rồi bật ngay sang /ʃ/ hoặc /ʒ/.',
    'dʒ': 'Âm /tʃ/ và /dʒ/: chặn lưỡi ở chân răng trên rồi bật ngay sang /ʃ/ hoặc /ʒ/.',
    'r': 'Âm /r/: cong lưỡi lùi vào trong, không chạm vòm miệng, môi hơi tròn — không rung như "r" tiếng Việt.',
    'l': 'Âm /l/: đầu lưỡi chạm chân răng trên; ở cuối từ vẫn giữ lưỡi ở đó, đừng nuốt mất.',
    'z': 'Âm /z/: khẩu hình như /s/ nhưng rung dây thanh — đặt tay lên cổ để cảm nhận độ rung.',
    'v': 'Âm /v/: răng trên chạm nhẹ môi dưới và rung — không mím hai môi như /b/.',
    'ŋ': 'Âm /ŋ/: cuống lưỡi chạm vòm mềm, hơi thoát ra mũi — không thêm /g/, không đổi thành /n/.',
    'h': 'Âm /h/: chỉ là luồng hơi nhẹ từ họng — không đọc thành "kh" tiếng Việt.',
    'i': 'Phân biệt /iː/ (dài, căng môi như cười) với /ɪ/ (ngắn, thả lỏng) — ví dụ sheep / ship.',
    'ɪ': 'Phân biệt /iː/ (dài, căng môi như cười) với /ɪ/ (ngắn, thả lỏng) — ví dụ sheep / ship.',
    'æ': 'Âm /æ/: mở miệng rộng, hạ hàm dưới thấp hơn /e/ — ví dụ bad / bed.',
    'u': 'Phân biệt /uː/ (dài, tròn môi) với /ʊ/ (ngắn, môi lỏng) — ví dụ pool / pull.',
    'ʊ': 'Phân biệt /uː/ (dài, tròn môi) với /ʊ/ (ngắn, môi lỏng) — ví dụ pool / pull.',
    'ɝ': 'Âm /ɜːr/ (như "bird"): giữ lưỡi cong ở giữa miệng, đừng đọc thành "ơ" rồi bỏ /r/.',
    'ɚ': 'Âm /ɜːr/ (như "bird"): giữ lưỡi cong ở giữa miệng, đừng đọc thành "ơ" rồi bỏ /r/.',
    'eɪ': 'Nguyên âm đôi: trượt rõ từ âm đầu sang âm sau (ví dụ /eɪ/ trong "day") — đừng đọc thành một âm.',
    'oʊ': 'Nguyên âm đôi: trượt rõ từ âm đầu sang âm sau (ví dụ /eɪ/ trong "day") — đừng đọc thành một âm.',
    'aɪ': 'Nguyên âm đôi: trượt rõ từ âm đầu sang âm sau (ví dụ /eɪ/ trong "day") — đừng đọc thành một âm.',
    'aʊ': 'Nguyên âm đôi: trượt rõ từ âm đầu sang âm sau (ví dụ /eɪ/ trong "day") — đừng đọc thành một âm.',
    'ɔɪ': 'Nguyên âm đôi: trượt rõ từ âm đầu sang âm sau (ví dụ /eɪ/ trong "day") — đừng đọc thành một âm.',
  };

  static const Map<String, String> _voicedPartner = {'p': 'b', 't': 'd', 'k': 'g'};

  /// Danh sách mọi chuỗi nguồn có thể trả về — dùng cho test i18n.
  static Set<String> get allSourceStrings => {
        ..._byExpected.values,
        finalConsonantTemplate,
        aspirationTip,
        vietnameseToneTip,
        genericTip,
      };

  /// Mẹo cho MỘT lỗi âm vị. [isWordFinal] = âm vị là phần tử cuối của từ.
  /// Trả `null` khi đoạn khớp đúng (không cần mẹo).
  static String? forPhoneme(DiffSegment segment, {bool isWordFinal = false}) {
    if (segment.op == DiffOp.match) return null;
    final expected = PronunciationDiff.normalizePhoneme(segment.expected);
    final heard =
        segment.heard == null ? null : PronunciationDiff.normalizePhoneme(segment.heard!);

    if (segment.op == DiffOp.missing &&
        isWordFinal &&
        PronunciationDiff.isConsonant(expected)) {
      return finalConsonantTemplate.replaceFirst('{value0}', '/$expected/');
    }
    if (segment.op == DiffOp.substitute &&
        heard != null &&
        _voicedPartner[expected] == heard) {
      return aspirationTip;
    }
    if (segment.op == DiffOp.extra) return null;
    return _byExpected[expected] ?? genericTip;
  }

  /// Gom tối đa [limit] mẹo KHÁC NHAU cho một từ (ưu tiên lỗi nặng trước gần
  /// đúng) — để thẻ chi tiết không dài dòng.
  static List<String> forWord(List<DiffSegment> phonemeDiff, {int limit = 2}) {
    // List.sort của Dart không ổn định ⇒ tách hai lượt để giữ thứ tự trong từ.
    final errors = <({DiffSegment seg, bool isFinal})>[];
    final nears = <({DiffSegment seg, bool isFinal})>[];
    final lastExpected = phonemeDiff.lastIndexWhere((d) => d.op != DiffOp.extra);
    for (var i = 0; i < phonemeDiff.length; i++) {
      final item = (seg: phonemeDiff[i], isFinal: i == lastExpected);
      (item.seg.isError ? errors : nears).add(item);
    }
    final ordered = [...errors, ...nears];
    final tips = <String>[];
    for (final item in ordered) {
      final tip = forPhoneme(item.seg, isWordFinal: item.isFinal);
      if (tip == null || tips.contains(tip)) continue;
      tips.add(tip);
      if (tips.length >= limit) break;
    }
    return tips;
  }
}
