// lib/features/mascot/lipsync/services/vi_syllable_phoneme_mapper.dart
//
// LS-P0-2 — Mapper tiếng Việt: âm tiết → danh sách âm vị kèm viseme
// (PLAN-062 D1; tinh chỉnh ngữ âm & glide theo ADR-0100 D3).
//
// Tiếng Việt chính tả gần như âm vị nên ánh xạ theo cấu trúc âm tiết
// (onset + nucleus + coda), KHÔNG dùng SEA-G2P native trong audio.cpp.
//
// Quy tắc khóa V6 §5.2 + Q9 GIỮ NGUYÊN ở chế độ mặc định (`expandGlides: false`):
//   * `th` VI → `DD` `[tʰ]` bật hơi chân răng, KHÔNG phải `TH` `[θ]` tiếng Anh.
//   * `ư`, `ơ` → không tròn môi (`ih` / `E`); cả 12 nguyên âm đơn giữ viseme V6.
//   * `-p/-m` → `PP`; `-ng/-nh/-ch` → `kk`; `tiếng == tieng == [DD, ih, kk]`;
//     `nghiêng == [kk, ih, kk]`; `xin chào == [SS, ih, nn, CH, aa]`.
//   * Dấu thanh không đổi viseme.
//
// Tinh chỉnh ADR-0100 D3 (phương ngữ Bắc chuẩn từ điển):
//   * Sửa `ArticulatoryMeta` mà không đổi bảng viseme Q9:
//     - `d` → `SS [z]` (trước nhầm `[d]`); `đ` → `DD [ɗ]`; `gi` → `SS [z]`.
//     - `nh` → `nn [ɲ]` ngạc cứng (trước nhầm `[ŋ]` ngạc mềm).
//     - `ch/tr` → `CH [tɕ]` tắc-xát ngạc cứng; `s` → `SS [ʂ]` uốn lưỡi vs
//       `x` → `SS [s]` răng; `kh` → `kk [x]` xát ngạc mềm (không phải tắc `kʰ`).
//     - Coda `-ch → [c]` / `-nh → [ɲ]` mang `TonguePlace.palatal` (viseme vẫn `kk`).
//     - Coda `-ng/-c` sau `u/ô/o` (kể cả `uô`) → `labialized: true` (`[ŋ͡m]/[k͡p]`).
//     - Hạt nhân: `a [a]` dài vs `ă [a]` ngắn; `ơ [ɤ]` dài vs `â [ɤ̆]` ngắn;
//       `e [ɛ]` vs `ê [e]`; `o [ɔ]` vs `ô [o]`; `u [u]`; `ư [ɯ]` cao-sau không tròn
//       (`refineRigForPhoneme` hạ `lipSpread` & nâng lưng sau, không bè như `/i/`).
//   * `expandGlides: true` (dùng bởi `BilingualLipSyncMapper` / prosody thật):
//     tách `iê/yê`, `uô`, `ươ`, `ia/ua/ưa` không coda, offglide `-i/-y` & `-u/-o`,
//     và onglide `[w]` trong `oa/oă/oe…` thành quỹ đạo liên tục.

import '../domain/viseme_event.dart';
import 'phoneme_viseme.dart';

/// Mapper âm tiết tiếng Việt → âm vị + viseme (phương ngữ Bắc).
class ViSyllablePhonemeMapper {
  ViSyllablePhonemeMapper._();

  static final RegExp _edgePunct = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
    unicode: true,
  );
  static final RegExp _viLetters = RegExp(r'[a-zăâđêôơư]');

  /// Bỏ dấu thanh & dấu câu bao quanh; giữ âm vị gốc `ă â đ ê ô ơ ư`.
  static String normalizeSyllable(String syllable) =>
      _stripTone(syllable.trim().toLowerCase().replaceAll(_edgePunct, ''));

  /// True nếu chuỗi chứa chữ cái đặc trưng tiếng Việt (kể cả có dấu thanh).
  static bool hasVietnameseSpecificLetters(String word) {
    final lower = word.toLowerCase();
    if (lower.contains(RegExp(r'[ăâđêôơư]'))) return true;
    // Dấu thanh precomposed / combining (à á ả ã ạ …).
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      if (_toneBase.containsKey(ch) || _toneCombining.contains(ch)) return true;
    }
    return false;
  }

  /// Ánh xạ một âm tiết (vd `thanh`, `nghiêng`) sang danh sách âm vị.
  ///
  /// `expandGlides: false` (mặc định) giữ chuỗi viseme V6 Q9; `true` tách nguyên
  /// âm đôi / âm lướt cho chuyển động môi–lưỡi liên tục (ADR-0100 D3).
  static List<PhonemeViseme> mapSyllable(
    String syllable, {
    bool expandGlides = false,
  }) {
    final s = normalizeSyllable(syllable);
    if (s.isEmpty || !_viLetters.hasMatch(s)) return const [];

    // Chữ `gi` đứng độc lập đọc [zi] ở miền Bắc (không phải [ɡi]).
    if (s == 'gi') {
      return [
        _pv(VisemeId.ss, 'z', 'gi',
            tonguePlace: TonguePlace.alveolar, voiced: true),
        _singleVowel('i', source: 'i'),
      ];
    }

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
        // Khớp tiền tố DÀI NHẤT: `gh`/`g` cùng cho [ɡ], `ngh`/`ng` cùng cho [ŋ]
        // nên không chặn `gh`+a ở bộ kiểm tổng hợp mọi onset + 'a'; trước `h`
        // (`gha`) vẫn rơi về `g` nếu phần còn lại không mở đầu bằng nguyên âm.
        final after = rest.substring(o.length);
        if ((o == 'gh' || o == 'ngh') &&
            after.isNotEmpty &&
            !_vowelChars.contains(after[0]) &&
            after[0] != 'y') {
          continue;
        }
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
    if (expandGlides) {
      out.addAll(_mapNucleusExpanded(nucleus));
    } else {
      final nv = _mapNucleus(nucleus);
      if (nv != null) out.add(nv);
    }
    if (out.isEmpty) return const [];
    if (coda != null) {
      final codaViseme = _mapCoda(coda, nucleus: nucleus);
      if (codaViseme != null) out.add(codaViseme);
    }
    return out;
  }

  /// Ánh xạ cả câu tiếng Việt thuần (bỏ dấu câu quanh âm tiết, giữ thứ tự).
  ///
  /// Câu trộn EN/VI nên đi qua `BilingualLipSyncMapper` (ADR-0100 D2).
  static List<PhonemeViseme> mapText(
    String text, {
    bool expandGlides = false,
  }) {
    final syllables = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return syllables
        .expand((s) => mapSyllable(s, expandGlides: expandGlides))
        .toList();
  }

  static const String _vowelChars = 'aăâeêioôơuưy';
  static final RegExp _nonViAlphabet = RegExp(r'[^a-zăâđêôơư]');

  /// True nếu [syllable] hợp lệ theo chính tả âm tiết tiếng Việt ở mức cấu trúc
  /// onset + (nguyên âm) + coda (`-c/-ch/-m/-n/-ng/-nh/-p/-t`).
  ///
  /// Ngăn từ tiếng Anh như `have` (`av` trong hạt nhân), `god` (`od`), `will`,
  /// `point`, `creator`, `worklist` bị VI mapper cắt bừa thành âm lẻ (ADR-0100 D2).
  static bool isOrthographicallyValidViSyllable(String syllable) {
    final s = normalizeSyllable(syllable);
    if (s.isEmpty || s.length > 8) return false;
    if (_nonViAlphabet.hasMatch(s)) return false;
    if (s == 'gi' || s == 'y') return true;

    var rest = s;
    for (final c in _codas) {
      if (rest.length > c.length && rest.endsWith(c)) {
        rest = rest.substring(0, rest.length - c.length);
        break;
      }
    }
    for (final o in _onsets) {
      if (rest.length > o.length && rest.startsWith(o)) {
        rest = rest.substring(o.length);
        break;
      }
    }
    if (rest.isEmpty || rest.length > 3) return false;
    for (var i = 0; i < rest.length; i++) {
      if (!_vowelChars.contains(rest[i])) return false;
    }
    return true;
  }

  // ── Onset ──────────────────────────────────────────────────────────────

  static const List<String> _onsets = [
    'ngh', 'ng', 'nh', 'ch', 'tr', 'th', 'kh', 'ph', 'qu', 'gi', 'gh',
    'đ', 'b', 'c', 'd', 'g', 'h', 'k', 'l', 'm', 'n', 'p', 'r', 's', 't', 'v', 'x',
  ];

  static List<PhonemeViseme> _mapOnset(String onset) {
    switch (onset) {
      case 'b':
        return [_pv(VisemeId.pp, 'b', 'b', voiced: true)];
      case 'c':
      case 'k':
        return [
          _pv(VisemeId.kk, 'k', onset,
              tonguePlace: TonguePlace.velar, voiced: false),
        ];
      case 'ch':
      case 'tr':
        return [
          _pv(VisemeId.ch, 'tɕ', onset,
              tonguePlace: TonguePlace.palatal, voiced: false),
        ];
      case 'd':
        // Bắc: d → [z] (trước đây nhầm [d] → DD).
        return [
          _pv(VisemeId.ss, 'z', 'd',
              tonguePlace: TonguePlace.alveolar, voiced: true),
        ];
      case 'đ':
        return [
          _pv(VisemeId.dd, 'ɗ', 'đ',
              tonguePlace: TonguePlace.alveolar, voiced: true),
        ];
      case 'g':
      case 'gh':
        return [
          _pv(VisemeId.kk, 'ɡ', onset,
              tonguePlace: TonguePlace.velar, voiced: true),
        ];
      case 'gi':
        return [
          _pv(VisemeId.ss, 'z', 'gi',
              tonguePlace: TonguePlace.alveolar, voiced: true),
        ];
      case 'h':
        return [_pv(VisemeId.e, 'h', 'h', voiced: false)];
      case 'kh':
        // Bắc: kh → [x] xát ngạc mềm (trước mô hình nhầm thành tắc bật hơi kʰ).
        return [
          _pv(VisemeId.kk, 'x', 'kh',
              tonguePlace: TonguePlace.velar, voiced: false),
        ];
      case 'l':
        return [
          _pv(VisemeId.nn, 'l', 'l',
              tonguePlace: TonguePlace.alveolar, voiced: true),
        ];
      case 'm':
        return [_pv(VisemeId.pp, 'm', 'm', voiced: true)];
      case 'n':
        return [
          _pv(VisemeId.nn, 'n', 'n',
              tonguePlace: TonguePlace.alveolar, voiced: true),
        ];
      case 'nh':
        // Bắc: nh → [ɲ] mũi ngạc cứng (trước nhầm [ŋ] ngạc mềm → kk).
        return [
          _pv(VisemeId.nn, 'ɲ', 'nh',
              tonguePlace: TonguePlace.palatal, voiced: true),
        ];
      case 'ngh':
      case 'ng':
        return [
          _pv(VisemeId.kk, 'ŋ', onset,
              tonguePlace: TonguePlace.velar, voiced: true),
        ];
      case 'p':
        return [_pv(VisemeId.pp, 'p', 'p', voiced: false)];
      case 'ph':
        return [_pv(VisemeId.ff, 'f', 'ph', voiced: false)];
      case 'qu':
        return [
          _pv(VisemeId.kk, 'k', 'qu',
              tonguePlace: TonguePlace.velar, voiced: false),
          _pv(VisemeId.ou, 'w', 'qu', glide: true, voiced: true),
        ];
      case 'r':
        return [
          _pv(VisemeId.rr, 'r', 'r',
              tonguePlace: TonguePlace.retroflex, voiced: true),
        ];
      case 's':
        return [
          _pv(VisemeId.ss, 'ʂ', 's',
              tonguePlace: TonguePlace.retroflex, voiced: false),
        ];
      case 'x':
        return [
          _pv(VisemeId.ss, 's', 'x',
              tonguePlace: TonguePlace.alveolar, voiced: false),
        ];
      case 't':
        return [
          _pv(VisemeId.dd, 't', 't',
              tonguePlace: TonguePlace.alveolar, voiced: false),
        ];
      case 'th':
        // CRITICAL V6 Q9: th tiếng Việt [tʰ] → DD, KHÔNG phải TH [θ].
        return [
          _pv(VisemeId.dd, 'tʰ', 'th',
              tonguePlace: TonguePlace.alveolar,
              aspirated: true,
              voiced: false),
        ];
      case 'v':
        return [_pv(VisemeId.ff, 'v', 'v', voiced: true)];
      default:
        return const [];
    }
  }

  // ── Nucleus ────────────────────────────────────────────────────────────

  static PhonemeViseme? _mapNucleus(String nucleus) {
    if (nucleus.isEmpty) return null;
    // Chế độ V6 Q9 mặc định: lấy hạt nhân đầu nhưng gắn IPA & độ dài chính xác.
    return _singleVowel(nucleus[0], source: nucleus);
  }

  static PhonemeViseme _singleVowel(
    String v, {
    required String source,
    bool glide = false,
    VowelLength? overrideLength,
  }) {
    switch (v) {
      case 'a':
        return _pv(VisemeId.aa, 'a', source,
            vowelLength: overrideLength ?? VowelLength.long,
            glide: glide,
            voiced: true);
      case 'ă':
        return _pv(VisemeId.aa, 'a', source,
            vowelLength: VowelLength.short, glide: glide, voiced: true);
      case 'â':
        return _pv(VisemeId.aa, 'ɤ', source,
            vowelLength: VowelLength.short, glide: glide, voiced: true);
      case 'e':
        return _pv(VisemeId.e, 'ɛ', source, glide: glide, voiced: true);
      case 'ê':
        return _pv(VisemeId.e, 'e', source, glide: glide, voiced: true);
      case 'ơ':
        return _pv(VisemeId.e, 'ɤ', source,
            vowelLength: overrideLength ?? VowelLength.long,
            glide: glide,
            voiced: true);
      case 'i':
      case 'y':
        return _pv(VisemeId.ih, 'i', source,
            vowelLength: overrideLength ??
                (glide ? VowelLength.short : VowelLength.long),
            glide: glide,
            voiced: true);
      case 'o':
        return _pv(VisemeId.oh, 'ɔ', source, glide: glide, voiced: true);
      case 'ô':
        return _pv(VisemeId.oh, 'o', source, glide: glide, voiced: true);
      case 'u':
        return _pv(VisemeId.ou, 'u', source,
            vowelLength: overrideLength ??
                (glide ? VowelLength.short : VowelLength.long),
            glide: glide,
            voiced: true);
      case 'ư':
        return _pv(VisemeId.ih, 'ɯ', source,
            vowelLength: VowelLength.long, glide: glide, voiced: true);
      default:
        return _pv(VisemeId.e, 'ə', source, glide: glide, voiced: true);
    }
  }

  /// Tách nguyên âm đôi/ba & onglide/offglide khi `expandGlides == true`.
  static List<PhonemeViseme> _mapNucleusExpanded(String nucleus) {
    var rest = nucleus;
    final prefix = <PhonemeViseme>[];

    // Onglide [w]: oa / oă / oe (hoa, khoẻ, oai, oanh, loan, …).
    if (rest.length >= 2 && rest.startsWith('o') && 'aăe'.contains(rest[1])) {
      prefix.add(
        _pv(VisemeId.ou, 'w', 'o',
            vowelLength: VowelLength.short, glide: true, voiced: true),
      );
      rest = rest.substring(1);
    } else if (rest.length >= 3 &&
        rest.startsWith('uy') &&
        'êea'.contains(rest[2])) {
      // uyê / uyết / tuyết / khuya: [w] + (iê / ia), KHÔNG tách ngược thành
      // `u → i → ê` như khi bóc offglide từ phải sang trái (ADR-0100 D3).
      prefix.add(
        _pv(VisemeId.ou, 'w', 'u',
            vowelLength: VowelLength.short, glide: true, voiced: true),
      );
      rest = rest.substring(1);
    }

    // Tách offglide từ phải sang trái (tối đa 3 bước: vd ươ+i, iê+u, o+a+i).
    final suffix = <PhonemeViseme>[];
    for (var guard = 0; guard < 3 && rest.length >= 2; guard++) {
      final last = rest[rest.length - 1];
      final prev = rest[rest.length - 2];
      final two = '$prev$last';

      if (two == 'iê' || two == 'yê' || two == 'ie' || two == 'ye') {
        // `ie/ye` phủ cả cách gõ không dấu (`tieng`, `bien`, `quyen`) ở chế độ
        // mở rộng; chế độ mặc định V6 Q9 không đi qua hàm này nên giữ nguyên.
        final isClose = two == 'iê' || two == 'yê';
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(
          0,
          _singleVowel(isClose ? 'ê' : 'e', source: two, glide: true),
        );
        continue;
      }
      if (two == 'uô' || (two == 'uo' && rest.length == 2)) {
        // `uo` đứng cuối hạt nhân = cách gõ không dấu của `uô` (kể cả `uong`,
        // `buoc`, `tuoi` sau khi đã tách coda / offglide `-i`).
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(0, _singleVowel('ô', source: two, glide: true));
        continue;
      }
      if (two == 'ươ') {
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(0, _singleVowel('ơ', source: two, glide: true));
        continue;
      }
      if ((last == 'i' || last == 'y') && prev != 'i' && prev != 'y') {
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(
          0,
          _singleVowel('i', source: last, glide: true),
        );
        continue;
      }
      if (last == 'u' && 'aăâeêiư'.contains(prev)) {
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(0, _singleVowel('u', source: last, glide: true));
        continue;
      }
      if (last == 'o' && (prev == 'a' || prev == 'e')) {
        // -ao / -eo đọc [aw] / [ew]: offglide [u].
        rest = rest.substring(0, rest.length - 1);
        suffix.insert(0, _singleVowel('u', source: last, glide: true));
        continue;
      }
      // Nguyên âm đôi không coda ia / ya / ua / ưa → hạt nhân + [ă].
      if (rest.length == 2 &&
          last == 'a' &&
          (prev == 'i' || prev == 'y' || prev == 'u' || prev == 'ư')) {
        rest = rest.substring(0, 1);
        suffix.insert(
          0,
          _singleVowel('ă', source: two, glide: true),
        );
      }
      break;
    }

    if (rest.isEmpty) rest = nucleus[0];
    return [
      ...prefix,
      _singleVowel(rest[0], source: rest),
      ...suffix,
    ];
  }

  // ── Coda ───────────────────────────────────────────────────────────────

  static const List<String> _codas = ['ng', 'nh', 'ch', 'c', 'm', 'n', 'p', 't'];

  static PhonemeViseme? _mapCoda(String coda, {required String nucleus}) {
    final lastVowel = nucleus.isEmpty ? '' : nucleus[nucleus.length - 1];
    final roundedBefore =
        lastVowel == 'u' || lastVowel == 'ô' || lastVowel == 'o';
    switch (coda) {
      case 'c':
        return _pv(VisemeId.kk, 'k', 'c',
            tonguePlace: TonguePlace.velar,
            labialized: roundedBefore,
            voiced: false);
      case 'ng':
        return _pv(VisemeId.kk, 'ŋ', 'ng',
            tonguePlace: TonguePlace.velar,
            labialized: roundedBefore,
            voiced: true);
      case 'ch':
        // V6 Q9 giữ viseme kk; điểm cấu âm thật là ngạc cứng [c].
        return _pv(VisemeId.kk, 'c', 'ch',
            tonguePlace: TonguePlace.palatal, voiced: false);
      case 'nh':
        // V6 Q9 giữ viseme kk; điểm cấu âm thật là ngạc cứng [ɲ].
        return _pv(VisemeId.kk, 'ɲ', 'nh',
            tonguePlace: TonguePlace.palatal, voiced: true);
      case 'm':
        return _pv(VisemeId.pp, 'm', 'm', voiced: true);
      case 'p':
        return _pv(VisemeId.pp, 'p', 'p', voiced: false);
      case 'n':
        return _pv(VisemeId.nn, 'n', 'n',
            tonguePlace: TonguePlace.alveolar, voiced: true);
      case 't':
        return _pv(VisemeId.dd, 't', 't',
            tonguePlace: TonguePlace.alveolar, voiced: false);
      default:
        return null;
    }
  }

  static PhonemeViseme _pv(
    VisemeId viseme,
    String ipa,
    String source, {
    TonguePlace? tonguePlace,
    VowelLength? vowelLength,
    bool aspirated = false,
    bool? voiced,
    bool labialized = false,
    bool glide = false,
  }) {
    return PhonemeViseme(
      viseme: viseme,
      meta: ArticulatoryMeta(
        ipa: ipa,
        vowelLength: vowelLength,
        tonguePlace: tonguePlace,
        aspirated: aspirated,
        voiced: voiced,
        labialized: labialized,
        glide: glide,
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
