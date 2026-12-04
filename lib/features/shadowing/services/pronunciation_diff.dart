/// PRON-DIFF-001 — chẩn đoán phát âm ở mức KÝ TỰ và ÂM VỊ (thuần, xác định).
///
/// Trước đây Shadowing chỉ chấm ở mức TỪ: một từ sai thì mọi âm vị của nó
/// nhận cùng một điểm (`_estimatePhonemeScores` copy `wordCredit`), nên người
/// học không biết mình sai ÂM nào. File này căn chỉnh (Levenshtein có trọng
/// số) giữa thứ cần nói và thứ máy nghe được:
///
///  * [PronunciationDiff.chars] — so từng ký tự (NFC). Dùng cho MỌI ngôn ngữ;
///    với tiếng Việt, khác dấu thanh được đánh dấu [DiffOp.near] (ví dụ
///    "mèo" → "meo").
///  * [PronunciationDiff.phonemes] — so từng âm vị IPA (CMU/G2P) — chỉ có ý
///    nghĩa với tiếng Anh. Ví dụ "think" → máy nghe "sink" ⇒ /θ/ → /s/, phần
///    /ɪŋk/ đúng.
///
/// GIỚI HẠN THÀNH THẬT: đây là suy luận từ bản chép lời STT, không phải đo
/// âm học từng âm vị. Nếu STT "tự sửa" về đúng từ thì không bắt được lỗi; nếu
/// STT nghe ra một từ khác thì so âm vị của hai từ cho biết âm nào lệch.
library;

import 'shadowing_text_scorer.dart';

enum DiffOp {
  /// Khớp hoàn toàn.
  match,

  /// Gần đúng: khác dấu thanh/dấu phụ (ký tự) hoặc cặp âm vị gần nhau
  /// (/iː/–/ɪ/, /æ/–/ɛ/…).
  near,

  /// Bị thay bằng ký tự/âm vị khác.
  substitute,

  /// Bị bỏ sót (có trong mẫu, không nghe thấy).
  missing,

  /// Thừa (nghe thấy nhưng mẫu không có).
  extra,
}

class DiffSegment {
  const DiffSegment({
    required this.expected,
    required this.heard,
    required this.op,
  });

  /// Ký tự/âm vị của mẫu. Rỗng khi [op] là [DiffOp.extra].
  final String expected;

  /// Ký tự/âm vị nghe được. `null` khi [op] là [DiffOp.missing].
  final String? heard;
  final DiffOp op;

  bool get isMatch => op == DiffOp.match;

  /// Lỗi cần sửa (không tính "gần đúng").
  bool get isError =>
      op == DiffOp.substitute || op == DiffOp.missing || op == DiffOp.extra;

  /// Chuỗi trung lập ngôn ngữ để lưu lịch sử: `/θ/→/s/`, `/t/→∅`, `/i/≈/ɪ/`.
  String get issueLabel {
    switch (op) {
      case DiffOp.match:
        return '/$expected/';
      case DiffOp.near:
        return '/$expected/≈/${heard ?? ''}/';
      case DiffOp.substitute:
        return '/$expected/→/${heard ?? ''}/';
      case DiffOp.missing:
        return '/$expected/→∅';
      case DiffOp.extra:
        return '+/${heard ?? ''}/';
    }
  }

  @override
  String toString() => 'DiffSegment($expected, $heard, ${op.name})';
}

class PronunciationDiff {
  PronunciationDiff._();

  static const double _nearCost = 0.4;

  /// Căn chỉnh tổng quát hai dãy token. [costOf] trả 0 (khớp), giá trị nhỏ
  /// (gần đúng) hoặc 1 (thay thế). Chèn/xoá luôn tốn 1.
  static List<DiffSegment> align(
    List<String> expected,
    List<String> heard, {
    required double Function(String expected, String heard) costOf,
  }) {
    final n = expected.length;
    final m = heard.length;
    final cost = List.generate(n + 1, (_) => List<double>.filled(m + 1, 0));
    for (var i = 1; i <= n; i++) {
      cost[i][0] = i.toDouble();
    }
    for (var j = 1; j <= m; j++) {
      cost[0][j] = j.toDouble();
    }
    for (var i = 1; i <= n; i++) {
      for (var j = 1; j <= m; j++) {
        final sub = cost[i - 1][j - 1] + costOf(expected[i - 1], heard[j - 1]);
        final del = cost[i - 1][j] + 1;
        final ins = cost[i][j - 1] + 1;
        var best = sub;
        if (del < best) best = del;
        if (ins < best) best = ins;
        cost[i][j] = best;
      }
    }

    bool near(double a, double b) => (a - b).abs() < 1e-9;
    final out = <DiffSegment>[];
    var i = n;
    var j = m;
    while (i > 0 || j > 0) {
      if (i > 0 && j > 0) {
        final c = costOf(expected[i - 1], heard[j - 1]);
        if (near(cost[i][j], cost[i - 1][j - 1] + c)) {
          final op = c <= 1e-9
              ? DiffOp.match
              : c < 1
                  ? DiffOp.near
                  : DiffOp.substitute;
          out.add(DiffSegment(
            expected: expected[i - 1],
            heard: heard[j - 1],
            op: op,
          ));
          i--;
          j--;
          continue;
        }
      }
      if (i > 0 && near(cost[i][j], cost[i - 1][j] + 1)) {
        out.add(DiffSegment(
          expected: expected[i - 1],
          heard: null,
          op: DiffOp.missing,
        ));
        i--;
      } else {
        out.add(DiffSegment(expected: '', heard: heard[j - 1], op: DiffOp.extra));
        j--;
      }
    }
    return out.reversed.toList(growable: false);
  }

  // ───────────────────────── Ký tự ─────────────────────────

  /// Tách thành từng ký tự (rune) sau khi hợp NFC + chữ thường.
  static List<String> _chars(String word) {
    final composed = ShadowingTextScorer.composeNfc(word.trim()).toLowerCase();
    return composed.runes.map(String.fromCharCode).toList(growable: false);
  }

  /// So sánh từng ký tự của [expected] với [heard]. Khi [heard] là `null`
  /// (từ bị bỏ sót) mọi ký tự là [DiffOp.missing].
  static List<DiffSegment> chars(String expected, String? heard) {
    final exp = _chars(expected);
    if (heard == null || heard.trim().isEmpty) {
      return [
        for (final c in exp) DiffSegment(expected: c, heard: null, op: DiffOp.missing),
      ];
    }
    return align(exp, _chars(heard), costOf: _charCost);
  }

  static double _charCost(String a, String b) {
    if (a == b) return 0;
    if (ShadowingTextScorer.accentFold(a) == ShadowingTextScorer.accentFold(b)) {
      return _nearCost;
    }
    return 1;
  }

  // ───────────────────────── Âm vị ─────────────────────────

  /// Bỏ dấu nhấn/độ dài để so khớp (ˈæ → æ, iː → i).
  static String normalizePhoneme(String phoneme) =>
      phoneme.replaceAll(RegExp('[ˈˌː]'), '').trim();

  /// Các cặp coi như TƯƠNG ĐƯƠNG (khác nhau chỉ do trọng âm trong CMU):
  /// AH0 → ə / AH1 → ʌ, ER0 → ɚ / ER1 → ɝ.
  static const List<Set<String>> _equivalent = [
    {'ʌ', 'ə'},
    {'ɝ', 'ɚ'},
  ];

  /// Các cặp GẦN NHAU — lỗi thường gặp nhưng nghe vẫn gần (amber, không đỏ).
  static const List<Set<String>> _nearGroups = [
    {'i', 'ɪ'},
    {'u', 'ʊ'},
    {'æ', 'ɛ'},
    {'ɑ', 'ɔ'},
    {'ɑ', 'ʌ'},
    {'eɪ', 'ɛ'},
    {'oʊ', 'ɔ'},
  ];

  static bool _inSameGroup(List<Set<String>> groups, String a, String b) =>
      groups.any((g) => g.contains(a) && g.contains(b));

  static double phonemeCost(String a, String b) {
    final x = normalizePhoneme(a);
    final y = normalizePhoneme(b);
    if (x == y || _inSameGroup(_equivalent, x, y)) return 0;
    if (_inSameGroup(_nearGroups, x, y)) return _nearCost;
    return 1;
  }

  /// So âm vị mẫu với âm vị nghe được (cả hai đã tra CMU/G2P). Khi [heard]
  /// là `null` (từ bị bỏ sót) mọi âm vị là [DiffOp.missing].
  static List<DiffSegment> phonemes(
    List<String> expected,
    List<String>? heard,
  ) {
    final exp = expected.map(normalizePhoneme).where((p) => p.isNotEmpty).toList();
    if (heard == null) {
      return [
        for (final p in exp) DiffSegment(expected: p, heard: null, op: DiffOp.missing),
      ];
    }
    final got = heard.map(normalizePhoneme).where((p) => p.isNotEmpty).toList();
    return align(exp, got, costOf: phonemeCost);
  }

  /// Tỉ lệ khớp 0..1 trên số phần tử của MẪU (thừa cũng bị trừ):
  /// khớp = 1, gần đúng = 0.6, còn lại 0.
  static double accuracy(List<DiffSegment> diff) {
    final expectedCount = diff.where((d) => d.op != DiffOp.extra).length;
    final extra = diff.where((d) => d.op == DiffOp.extra).length;
    final denominator = expectedCount + extra;
    if (denominator == 0) return 0;
    var credit = 0.0;
    for (final d in diff) {
      if (d.op == DiffOp.match) credit += 1;
      if (d.op == DiffOp.near) credit += 0.6;
    }
    return (credit / denominator).clamp(0.0, 1.0).toDouble();
  }

  /// Phụ âm (dùng để nhận ra "nuốt âm cuối" — lỗi số 1 của người Việt).
  static const Set<String> consonants = {
    'b', 'tʃ', 'd', 'ð', 'f', 'g', 'h', 'dʒ', 'k', 'l', 'm', 'n', 'ŋ', 'p',
    'r', 's', 'ʃ', 't', 'θ', 'v', 'w', 'j', 'z', 'ʒ',
  };

  static bool isConsonant(String phoneme) =>
      consonants.contains(normalizePhoneme(phoneme));
}
