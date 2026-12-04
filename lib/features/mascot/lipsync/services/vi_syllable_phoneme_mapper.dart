// lib/features/mascot/lipsync/services/vi_syllable_phoneme_mapper.dart
//
// LS-P0-2 — Mapper tiếng Việt: âm tiết → danh sách âm vị kèm viseme
// (PLAN-062 D1). Tiếng Việt chính tả gần như âm vị nên ánh xạ theo quy tắc
// chính tả (onset + nucleus + coda), KHÔNG dùng SEA-G2P native (nằm trong
// audio.cpp, không expose qua Dart — xem S0 audit LS-S0-1c).
//
// Quy tắc khóa theo V6 §5.2 + Q9 (bắt buộc pass):
//   * `th` tiếng Việt → `DD` `[tʰ]` có bật hơi, KHÔNG phải `TH` `[θ]` tiếng Anh.
//   * `ư`, `ơ` → không tròn môi (`ih` / `E`).
//   * Cuối âm tiết `-p`, `-m` → khép môi `PP`; `-ng`, `-nh`, `-ch` → `kk`.
//   * Dấu thanh (tone) không ảnh hưởng viseme — bỏ qua khi ánh xạ.
//   * Nguyên âm đôi/triphthong → viseme của nguyên âm đầu (P0; timing engine
//     có thể tách glide sau).
//   * `gi` → `SS` `[z]` (giọng Bắc); giọng Nam `[j]` sẽ là `ih` — ghi nhận
//     khác biệt phương ngữ, P0 chọn Bắc (chuẩn từ điển).

import '../domain/viseme_event.dart';
import 'phoneme_viseme.dart';

/// Mapper âm tiết tiếng Việt → âm vị + viseme.
class ViSyllablePhonemeMapper {
  ViSyllablePhonemeMapper._();

  /// Ánh xạ một âm tiết (vd `thanh`, `nghiêng`) sang danh sách âm vị.
  /// Âm tiết rỗng / không phân tích được ⇒ danh sách rỗng.
  static List<PhonemeViseme> mapSyllable(String syllable) {
    final s = _stripTone(syllable.trim().toLowerCase());
    if (s.isEmpty) return const [];

    // 1) Coda (hậu tố, dài nhất trước).
    var rest = s;
    String? coda;
    for (final c in _codas) {
      if (rest.length > c.length && rest.endsWith(c)) {
        coda = c;
        rest = rest.substring(0, rest.length - c.length);
        break;
      }
    }

    // 2) Onset (tiền tố, dài nhất trước).
    String? onset;
    for (final o in _onsets) {
      if (rest.length > o.length && rest.startsWith(o)) {
        onset = o;
        rest = rest.substring(o.length);
        break;
      }
    }

    // 3) Nucleus là phần còn lại.
    final nucleus = rest;
    if (nucleus.isEmpty) return const [];

    final out = <PhonemeViseme>[];
    if (onset != null) out.addAll(_mapOnset(onset));
    final nucleusViseme = _mapNucleus(nucleus);
    if (nucleusViseme != null) out.add(nucleusViseme);
    if (coda != null) {
      final codaViseme = _mapCoda(coda);
      if (codaViseme != null) out.add(codaViseme);
    }
    return out;
  }

  /// Ánh xạ cả câu tiếng Việt (chia theo khoảng trắng — mỗi âm tiết là một từ
  /// chính tả, giữ thứ tự).
  static List<PhonemeViseme> mapText(String text) {
    final syllables = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return syllables.expand(mapSyllable).toList();
  }

  // ── Onset ──────────────────────────────────────────────────────────────

  static const List<String> _onsets = [
    'ngh', 'ng', 'nh', 'ch', 'tr', 'th', 'kh', 'ph', 'qu', 'gi', 'gh',
    'đ', 'b', 'c', 'd', 'g', 'h', 'k', 'l', 'm', 'n', 'p', 'r', 's', 't', 'v', 'x',
  ];

  static List<PhonemeViseme> _mapOnset(String onset) {
    switch (onset) {
      case 'b':
        return [_pv(VisemeId.pp, 'b', 'b')];
      case 'c':
      case 'k':
        return [_pv(VisemeId.kk, 'k', 'k', tonguePlace: TonguePlace.velar)];
      case 'ch':
        return [_pv(VisemeId.ch, 'ʃ', 'ch', tonguePlace: TonguePlace.palatal)];
      case 'd':
      case 'đ':
        return [_pv(VisemeId.dd, 'd', onset, tonguePlace: TonguePlace.alveolar)];
      case 'g':
      case 'gh':
        return [_pv(VisemeId.kk, 'g', onset, tonguePlace: TonguePlace.velar)];
      case 'gi':
        // Bắc [z] → SS; Nam [j] → ih (ghi nhận phương ngữ, P0 chọn Bắc).
        return [_pv(VisemeId.ss, 'z', 'gi')];
      case 'h':
        return [_pv(VisemeId.e, 'h', 'h')];
      case 'kh':
        return [
          _pv(VisemeId.kk, 'kʰ', 'kh',
              tonguePlace: TonguePlace.velar, aspirated: true),
        ];
      case 'l':
        return [_pv(VisemeId.nn, 'l', 'l', tonguePlace: TonguePlace.alveolar)];
      case 'm':
        return [_pv(VisemeId.pp, 'm', 'm')];
      case 'n':
        return [_pv(VisemeId.nn, 'n', 'n', tonguePlace: TonguePlace.alveolar)];
      case 'ngh':
      case 'ng':
      case 'nh':
        return [_pv(VisemeId.kk, 'ŋ', onset, tonguePlace: TonguePlace.velar)];
      case 'p':
        return [_pv(VisemeId.pp, 'p', 'p')];
      case 'ph':
        return [_pv(VisemeId.ff, 'f', 'ph')];
      case 'qu':
        // /kw/: k (kk) + w (ou).
        return [
          _pv(VisemeId.kk, 'k', 'qu', tonguePlace: TonguePlace.velar),
          _pv(VisemeId.ou, 'w', 'qu'),
        ];
      case 'r':
        return [_pv(VisemeId.rr, 'r', 'r', tonguePlace: TonguePlace.retroflex)];
      case 's':
      case 'x':
        return [_pv(VisemeId.ss, 's', onset)];
      case 't':
        return [_pv(VisemeId.dd, 't', 't', tonguePlace: TonguePlace.alveolar)];
      case 'th':
        // CRITICAL: th tiếng Việt [tʰ] → DD, KHÔNG phải TH [θ].
        return [
          _pv(VisemeId.dd, 'tʰ', 'th',
              tonguePlace: TonguePlace.alveolar, aspirated: true),
        ];
      case 'tr':
        return [_pv(VisemeId.ch, 'tɕ', 'tr', tonguePlace: TonguePlace.palatal)];
      case 'v':
        return [_pv(VisemeId.ff, 'v', 'v')];
      default:
        return const [];
    }
  }

  // ── Nucleus ────────────────────────────────────────────────────────────

  static PhonemeViseme? _mapNucleus(String nucleus) {
    if (nucleus.isEmpty) return null;
    // Nguyên âm đôi/triphthong → viseme của nguyên âm đầu (P0).
    final first = nucleus[0];
    switch (first) {
      case 'a':
      case 'ă':
      case 'â':
        return _pv(VisemeId.aa, first, nucleus);
      case 'e':
      case 'ê':
      case 'ơ':
        return _pv(VisemeId.e, first, nucleus);
      case 'i':
      case 'y':
        return _pv(VisemeId.ih, first, nucleus);
      case 'o':
      case 'ô':
        return _pv(VisemeId.oh, first, nucleus);
      case 'u':
        return _pv(VisemeId.ou, first, nucleus);
      case 'ư':
        return _pv(VisemeId.ih, first, nucleus);
      default:
        return null;
    }
  }

  // ── Coda ───────────────────────────────────────────────────────────────

  static const List<String> _codas = ['ng', 'nh', 'ch', 'c', 'm', 'n', 'p', 't'];

  static PhonemeViseme? _mapCoda(String coda) {
    switch (coda) {
      case 'c':
      case 'ch':
      case 'ng':
      case 'nh':
        return _pv(VisemeId.kk, coda == 'ng' || coda == 'nh' ? 'ŋ' : 'k', coda,
            tonguePlace: TonguePlace.velar);
      case 'm':
        return _pv(VisemeId.pp, 'm', 'm');
      case 'p':
        return _pv(VisemeId.pp, 'p', 'p');
      case 'n':
        return _pv(VisemeId.nn, 'n', 'n', tonguePlace: TonguePlace.alveolar);
      case 't':
        return _pv(VisemeId.dd, 't', 't', tonguePlace: TonguePlace.alveolar);
      default:
        return null;
    }
  }

  static PhonemeViseme _pv(
    VisemeId viseme,
    String ipa,
    String source, {
    TonguePlace? tonguePlace,
    bool aspirated = false,
  }) {
    return PhonemeViseme(
      viseme: viseme,
      meta: ArticulatoryMeta(
        ipa: ipa,
        tonguePlace: tonguePlace,
        aspirated: aspirated,
      ),
      source: source,
    );
  }

  // ── Bỏ dấu thanh (tone) ────────────────────────────────────────────────

  /// Bỏ dấu thanh: precomposed nguyên âm + dấu → nguyên âm gốc, và xóa
  /// combining tone marks (U+0300/0301/0303/0309/0323). Giữ nguyên âm gốc
  /// (ă/â/ê/ô/ơ/ư) vì chúng đổi viseme.
  static String _stripTone(String s) {
    final buf = StringBuffer();
    for (final rune in s.runes) {
      final ch = String.fromCharCode(rune);
      if (_toneCombining.contains(ch)) continue;
      buf.write(_toneBase[ch] ?? ch);
    }
    return buf.toString();
  }

  static const Set<String> _toneCombining = {
    '̀', // U+0300 grave
    '́', // U+0301 acute
    '̃', // U+0303 tilde
    '̉', // U+0309 hook
    '̣', // U+0323 dot below
  };

  static const Map<String, String> _toneBase = {
    // a
    'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
    // ă
    'ằ': 'ă', 'ắ': 'ă', 'ẳ': 'ă', 'ẵ': 'ă', 'ặ': 'ă',
    // â
    'ầ': 'â', 'ấ': 'â', 'ẩ': 'â', 'ẫ': 'â', 'ậ': 'â',
    // e
    'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
    // ê
    'ề': 'ê', 'ế': 'ê', 'ể': 'ê', 'ễ': 'ê', 'ệ': 'ê',
    // i
    'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
    // o
    'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
    // ô
    'ồ': 'ô', 'ố': 'ô', 'ổ': 'ô', 'ỗ': 'ô', 'ộ': 'ô',
    // ơ
    'ờ': 'ơ', 'ớ': 'ơ', 'ở': 'ơ', 'ỡ': 'ơ', 'ợ': 'ơ',
    // u
    'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
    // ư
    'ừ': 'ư', 'ứ': 'ư', 'ử': 'ư', 'ữ': 'ư', 'ự': 'ư',
    // y
    'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
  };
}
