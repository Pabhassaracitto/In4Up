// lib/features/mascot/lipsync/services/bilingual_lip_sync_mapper.dart
//
// ADR-0100 D2/D5 — Per-token EN/VI routing for mixed utterances.
//
// Before ADR-0100, `TtsLipSyncCoordinator` chose ONE mapper for the whole text:
//   * In `vi-VN`, `worklist` / `In4Up` were shredded by the VI syllable splitter
//     (and `4` disappeared) → `[CH]` / `[SIL]` flaps.
//   * In `en-US`, `PhonemeAnalyzer` ran ASCII-only `RegExp(r'[^\w]')`, turning
//     `bài→bi`, `tạo→to`, `một→mt`, `dụng→dng` before English G2P.
//
// Two-pass classification:
//   Pass 1: certain VI (VI-specific letters/tones) vs certain EN (ASCII token
//   that is NOT orthographically a VI syllable) vs ambiguous vs brand / number.
//   Pass 2: ambiguous & brand tokens follow their clause context (nearest
//   certain neighbors without crossing clause punctuation), then `hintLocale`.
//
// Display labels always keep the original surface token (`In4Up`, `worklist`);
// only phonetics use the expanded pronunciation (`In four Up` / `In bốn áp`,
// `work list`).

import '../../../../core/language/speech_brand_lexicon.dart';
import '../domain/viseme_event.dart';
import 'english_core_lexicon.dart';
import 'phoneme_viseme.dart';
import 'text_phoneme_mapper.dart';
import 'vi_syllable_phoneme_mapper.dart';

enum LipSyncTokenLang { english, vietnamese }

/// Một từ / âm tiết hiển thị kèm âm vị & ngữ cảnh mệnh đề của nó.
class MappedWordToken {
  /// Bề mặt từ gốc (bỏ dấu câu bao quanh) để hiển thị trên UI (`In4Up`, `worklist`).
  final String displayWord;

  /// Offset ký tự của từ trong văn bản gốc (cho `setProgressHandler`).
  final int charStart;
  final int charEnd;

  /// Chỉ số âm vị đầu tiên của từ trong `BilingualMappingResult.phonemes`.
  final int phonemeStart;

  /// Lõi chữ đã bỏ dấu câu bao quanh (`in4up`, `worklist`, `tạo`).
  final String cleanWord;

  final LipSyncTokenLang lang;
  final List<PhonemeViseme> phonemes;

  /// Dấu câu đi ngay sau từ (vd `,`, `.`, `?`, `—`), rỗng nếu không có.
  final String trailingPunct;

  /// Có xuống dòng ngay sau từ này không.
  final bool newlineAfter;

  /// Từ này đổi ngôn ngữ so với từ có âm vị liền trước không (EN↔VI).
  final bool languageSwitchBefore;

  /// Trọng âm mức từ (từ CMU / hư từ / từ phủ định nhấn / thương hiệu).
  final ProsodicStress stress;

  /// Gợi ý nghỉ sau từ theo dấu câu & xuống dòng (ms; chưa tính đổi ngôn ngữ).
  final int punctuationPauseMs;

  const MappedWordToken({
    required this.displayWord,
    required this.cleanWord,
    required this.lang,
    required this.phonemes,
    this.charStart = -1,
    this.charEnd = -1,
    this.phonemeStart = -1,
    this.trailingPunct = '',
    this.newlineAfter = false,
    this.languageSwitchBefore = false,
    this.stress = ProsodicStress.none,
    this.punctuationPauseMs = 0,
  });

  String get locale => lang == LipSyncTokenLang.vietnamese ? 'vi-VN' : 'en-US';
  bool get isBrand => SpeechBrandLexicon.isBrandToken(cleanWord);
}

class BilingualMappingResult {
  /// Locale trội của cả lượt nói (`vi-VN` hoặc `en-US`) — khớp giọng TTS.
  final String locale;
  final List<MappedWordToken> words;
  final List<PhonemeViseme> phonemes;

  const BilingualMappingResult({
    required this.locale,
    required this.words,
    required this.phonemes,
  });
}

class BilingualLipSyncMapper {
  BilingualLipSyncMapper._();

  static final RegExp _leadingPunct = RegExp(r'^[^\p{L}\p{N}]+', unicode: true);
  static final RegExp _trailingPunct = RegExp(r'[^\p{L}\p{N}]+$', unicode: true);
  static final RegExp _asciiLetters = RegExp(r'^[a-zA-Z]+$');
  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  static const Map<int, String> _enNumbers = {
    0: 'zero', 1: 'one', 2: 'two', 3: 'three', 4: 'four', 5: 'five',
    6: 'six', 7: 'seven', 8: 'eight', 9: 'nine', 10: 'ten',
    11: 'eleven', 12: 'twelve',
  };
  /// Vietnamese function words (toneless comparison).
  static const Set<String> viFunctionWordsToneless = {
    'va', 'hoac', 'nhung', 'ma', 'thi', 'cua', 'la', 'o', 'trong', 'ngoai',
    'voi', 'mot', 'cac', 'duoc', 'da', 'dang', 'se', 'bi', 'cho',
    've', 'tu', 'theo', 'nhu', 'cung', 'de', 'khi', 'neu', 'vi', 'nen', 'hay',
    'con', 'den', 'len', 'xuong', 'ra', 'vao', 'lai', 'di', 'the', 'nay', 'do',
    'ay', 'kia', 'nao', 'gi', 'ai', 'bao', 'rat', 'hon', 'nhat', 'qua',
  };

  /// Heuristic whole-text language (`vi-VN` vs `en-US`) used by TTS voice pick
  /// & Live Stage default locale when caller passes `auto`.
  static String detectDominantLocale(String text, {String hintLocale = 'auto'}) {
    final hint = hintLocale.trim().toLowerCase();
    if (hint.startsWith('vi')) return 'vi-VN';
    if (hint.startsWith('en')) return 'en-US';
    var viCertain = 0;
    var enCertain = 0;
    for (final raw in text.split(RegExp(r'\s+'))) {
      final core = _coreOf(raw);
      if (core.isEmpty) continue;
      if (ViSyllablePhonemeMapper.hasVietnameseSpecificLetters(core)) {
        viCertain += 2;
      } else if (_asciiLetters.hasMatch(core) &&
          !SpeechBrandLexicon.isBrandToken(core)) {
        if (!ViSyllablePhonemeMapper.isOrthographicallyValidViSyllable(core) ||
            EnglishCoreLexicon.isKnownEnglishWord(core.toLowerCase())) {
          enCertain++;
        }
      }
    }
    return viCertain > enCertain ? 'vi-VN' : 'en-US';
  }

  static String _coreOf(String raw) => raw
      .trim()
      .replaceAll(_leadingPunct, '')
      .replaceAll(_trailingPunct, '');

  static String _trailingOf(String raw) {
    final m = _trailingPunct.firstMatch(raw.trim());
    return m?.group(0) ?? '';
  }

  /// Maps mixed EN/VI [text] word-by-word (with diphthong & VI glide expansion).
  static BilingualMappingResult mapText(
    String text, {
    String hintLocale = 'auto',
    String? speechText,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      final loc = detectDominantLocale('', hintLocale: hintLocale);
      return BilingualMappingResult(
        locale: loc,
        words: const [],
        phonemes: const [],
      );
    }

    // If caller supplies the already-expanded TTS speech copy (e.g. containing
    // `In four Up` or `In bốn áp`), use its brand language per brand occurrence.
    final spokenBrandLangs = <LipSyncTokenLang>[];
    if (speechText != null && speechText.isNotEmpty) {
      for (final m in RegExp(
        r'In\s+four\s+Up|In\s+bốn\s+áp',
        caseSensitive: false,
      ).allMatches(speechText)) {
        final g = (m.group(0) ?? '').toLowerCase();
        spokenBrandLangs.add(g.contains('four')
            ? LipSyncTokenLang.english
            : LipSyncTokenLang.vietnamese);
      }
    }
    var brandOrdinal = 0;

    final dominant = detectDominantLocale(trimmed, hintLocale: hintLocale);
    final hintIsVi = dominant == 'vi-VN';

    // NOTE: Dart `String.split` discards captured delimiters, so iterate
    // `allMatches` over the ORIGINAL `text` to retain whitespace/newlines and
    // exact character offsets for `FlutterTts.setProgressHandler`.
    final scanned = <_RawToken>[];
    var pendingNewline = false;
    var lastSigIdx = -1;
    for (final match in RegExp(r'\s+|\S+').allMatches(text)) {
      final chunk = match.group(0) ?? '';
      if (chunk.isEmpty) continue;
      if (chunk.trim().isEmpty) {
        if (chunk.contains('\n')) {
          pendingNewline = true;
          if (lastSigIdx >= 0) scanned[lastSigIdx].newlineAfter = true;
        }
        continue;
      }
      final core = _coreOf(chunk);
      final trail = _trailingOf(chunk);
      if (core.isEmpty) {
        // Standalone punctuation (`—`, `,`, `…`) attaches to previous word.
        if (lastSigIdx >= 0) {
          scanned[lastSigIdx].trailingPunct += chunk.trim();
        }
        if (pendingNewline && lastSigIdx >= 0) {
          scanned[lastSigIdx].newlineAfter = true;
        }
        pendingNewline = false;
        continue;
      }
      final coreIdx = chunk.indexOf(core);
      scanned.add(_RawToken(
        surface: chunk,
        core: core,
        charStart: match.start + (coreIdx >= 0 ? coreIdx : 0),
        charEnd: match.start +
            (coreIdx >= 0 ? coreIdx + core.length : chunk.length),
        trailingPunct: trail,
        newlineAfter: false,
      ));
      if (pendingNewline && lastSigIdx >= 0) {
        scanned[lastSigIdx].newlineAfter = true;
      }
      pendingNewline = false;
      lastSigIdx = scanned.length - 1;
    }
    // KHÔNG `raws..clear()..addAll(_collapse(raws))`: khi <3 token, hàm collapse
    // trả về chính list đầu vào ⇒ clear tại chỗ xoá sạch câu 1–2 từ (`các`, …).
    final raws = _collapseSpokenBrandPhrases(scanned);

    // ── Pass 1: certainty per token ──────────────────────────────────────
    var viCertainCount = 0;
    var enCertainCount = 0;
    for (var i = 0; i < raws.length; i++) {
      final t = raws[i];
      final lower = t.core.toLowerCase();
      t.validVi = ViSyllablePhonemeMapper.isOrthographicallyValidViSyllable(t.core);
      t.isBrand = SpeechBrandLexicon.isBrandToken(t.core);
      t.number = _digitsOnly.hasMatch(lower) ? int.tryParse(lower) : null;
      if (t.isBrand || t.number != null) {
        t.certainty = _Certainty.neutral;
      } else if (ViSyllablePhonemeMapper.hasVietnameseSpecificLetters(t.core)) {
        t.certainty = _Certainty.vi;
        viCertainCount++;
      } else if (_asciiLetters.hasMatch(t.core)) {
        if (!t.validVi) {
          t.certainty = _Certainty.en;
          enCertainCount++;
        } else if (!EnglishCoreLexicon.isKnownEnglishWord(lower)) {
          // Valid VI syllable & not a known English word (`xin`, `chao`, `ban`).
          t.certainty = hintIsVi || viCertainCount > 0
              ? _Certainty.vi
              : _Certainty.ambiguous;
          if (t.certainty == _Certainty.vi) viCertainCount++;
        } else {
          t.certainty = _Certainty.ambiguous;
        }
      } else {
        t.certainty = _Certainty.ambiguous;
      }
      t.punctuationPauseMs = _pauseForPunct(t.trailingPunct, t.newlineAfter);
      t.clauseBreakAfter = t.punctuationPauseMs > 0;
    }

    // ── Pass 2: resolve brand / number / ambiguous per clause ────────────
    final words = <MappedWordToken>[];
    final flat = <PhonemeViseme>[];
    LipSyncTokenLang? prevEmittedLang;

    for (var i = 0; i < raws.length; i++) {
      final t = raws[i];
      final lower = t.core.toLowerCase();
      final LipSyncTokenLang lang;
      if (t.isBrand) {
        final ord = brandOrdinal++;
        if (t.forcedBrandLang != null) {
          lang = t.forcedBrandLang!;
        } else if (ord < spokenBrandLangs.length) {
          lang = spokenBrandLangs[ord];
        } else {
          lang = _resolveByClause(raws, i, hintIsVi: hintIsVi);
        }
      } else if (t.number != null) {
        lang = _resolveByClause(raws, i, hintIsVi: hintIsVi);
      } else {
        lang = switch (t.certainty) {
          _Certainty.vi => LipSyncTokenLang.vietnamese,
          _Certainty.en => LipSyncTokenLang.english,
          _ => _resolveAmbiguous(t, raws, i, hintIsVi: hintIsVi),
        };
      }

      List<PhonemeViseme> pvs;
      if (t.isBrand) {
        pvs = lang == LipSyncTokenLang.vietnamese
            ? _mapBrandVi()
            : TextPhonemeMapper.mapWord('in4up', expandDiphthongs: true);
      } else if (t.number != null) {
        pvs = _mapNumber(t.number!, lang);
      } else if (lang == LipSyncTokenLang.vietnamese) {
        pvs = ViSyllablePhonemeMapper.mapSyllable(t.core, expandGlides: true);
        if (pvs.isEmpty && _asciiLetters.hasMatch(t.core)) {
          pvs = TextPhonemeMapper.mapWord(t.core, expandDiphthongs: true);
        }
      } else {
        pvs = TextPhonemeMapper.mapWord(t.core, expandDiphthongs: true);
        if (pvs.isEmpty && t.validVi) {
          pvs = ViSyllablePhonemeMapper.mapSyllable(t.core, expandGlides: true);
        }
      }
      if (pvs.isEmpty) continue;

      final stress = _wordStress(lower, lang, pvs, isBrand: t.isBrand);
      final stressedPvs = _applyWordStress(pvs, stress, lang);
      final switched = prevEmittedLang != null && prevEmittedLang != lang;
      words.add(MappedWordToken(
        displayWord: t.core,
        cleanWord: t.core,
        charStart: t.charStart,
        charEnd: t.charEnd,
        phonemeStart: flat.length,
        lang: lang,
        phonemes: stressedPvs,
        trailingPunct: t.trailingPunct,
        newlineAfter: t.newlineAfter,
        languageSwitchBefore: switched,
        stress: stress,
        punctuationPauseMs: t.punctuationPauseMs,
      ));
      flat.addAll(stressedPvs);
      prevEmittedLang = lang;
    }

    return BilingualMappingResult(
      locale: dominant,
      words: words,
      phonemes: flat,
    );
  }

  /// Gộp cụm TTS đã mở rộng `In four Up` / `In bốn áp` thành MỘT token hiển thị
  /// `In4Up` nhưng giữ `charStart..charEnd` phủ đúng cụm trong chuỗi mà OS TTS
  /// thực sự đọc (để `setProgressHandler` khóa pha không lệch).
  static List<_RawToken> _collapseSpokenBrandPhrases(List<_RawToken> input) {
    if (input.length < 3) return List<_RawToken>.of(input);
    final out = <_RawToken>[];
    var i = 0;
    while (i < input.length) {
      if (i + 2 < input.length &&
          input[i].core.toLowerCase() == 'in' &&
          !input[i].clauseBreakAfter &&
          !input[i + 1].clauseBreakAfter) {
        final mid = input[i + 1].core.toLowerCase();
        final tail = input[i + 2].core.toLowerCase();
        final isEn = mid == 'four' && tail == 'up';
        final isVi = mid == 'bốn' && tail == 'áp';
        if (isEn || isVi) {
          out.add(_RawToken(
            surface: 'In4Up',
            core: 'In4Up',
            charStart: input[i].charStart,
            charEnd: input[i + 2].charEnd,
            trailingPunct: input[i + 2].trailingPunct,
            newlineAfter: input[i + 2].newlineAfter,
            forcedBrandLang: isVi
                ? LipSyncTokenLang.vietnamese
                : LipSyncTokenLang.english,
          ));
          i += 3;
          continue;
        }
      }
      out.add(input[i]);
      i++;
    }
    return out;
  }

  static LipSyncTokenLang _resolveByClause(
    List<_RawToken> raws,
    int idx, {
    required bool hintIsVi,
  }) {
    _Certainty? before;
    for (var j = idx - 1; j >= 0; j--) {
      if (raws[j].certainty == _Certainty.vi ||
          raws[j].certainty == _Certainty.en) {
        before = raws[j].certainty;
        break;
      }
      if (raws[j].clauseBreakAfter) break;
    }
    _Certainty? after;
    for (var j = idx + 1; j < raws.length; j++) {
      if (raws[j - 1].clauseBreakAfter) break;
      if (raws[j].certainty == _Certainty.vi ||
          raws[j].certainty == _Certainty.en) {
        after = raws[j].certainty;
        break;
      }
    }
    if (before == after && before != null) {
      return before == _Certainty.vi
          ? LipSyncTokenLang.vietnamese
          : LipSyncTokenLang.english;
    }
    // In a VI-hinted utterance, a certain VI neighbor anchors the brand/number
    // unless BOTH sides are certain EN (`the In4Up app` inside EN clause).
    if (hintIsVi && (before == _Certainty.vi || after == _Certainty.vi)) {
      return LipSyncTokenLang.vietnamese;
    }
    if (!hintIsVi && (before == _Certainty.en || after == _Certainty.en)) {
      return LipSyncTokenLang.english;
    }
    return hintIsVi ? LipSyncTokenLang.vietnamese : LipSyncTokenLang.english;
  }

  static LipSyncTokenLang _resolveAmbiguous(
    _RawToken t,
    List<_RawToken> raws,
    int idx, {
    required bool hintIsVi,
  }) {
    final lower = t.core.toLowerCase();
    if (EnglishCoreLexicon.isFocusWord(lower)) {
      return LipSyncTokenLang.english;
    }
    if (t.validVi && hintIsVi) {
      final resolved = _resolveByClause(raws, idx, hintIsVi: true);
      if (resolved == LipSyncTokenLang.vietnamese) return resolved;
      // Known strong EN function/content word in an EN sub-clause stays EN.
      if (EnglishCoreLexicon.entries.containsKey(lower)) {
        return LipSyncTokenLang.english;
      }
      return resolved;
    }
    if (EnglishCoreLexicon.isKnownEnglishWord(lower)) {
      if (!t.validVi || !hintIsVi) return LipSyncTokenLang.english;
      return _resolveByClause(raws, idx, hintIsVi: hintIsVi);
    }
    if (t.validVi) {
      return hintIsVi ? LipSyncTokenLang.vietnamese : LipSyncTokenLang.english;
    }
    return hintIsVi ? LipSyncTokenLang.vietnamese : LipSyncTokenLang.english;
  }

  static List<PhonemeViseme> _mapBrandVi() {
    // `In bốn áp` → [ih, nn] | [PP, oh(o), nn] | [aa, PP].
    final out = <PhonemeViseme>[];
    for (final syl in const ['in', 'bốn', 'áp']) {
      final pvs = ViSyllablePhonemeMapper.mapSyllable(syl, expandGlides: true);
      for (final pv in pvs) {
        final isNucleus = syl != 'in' && pv.meta?.voiced == true &&
            (pv.viseme == VisemeId.oh || pv.viseme == VisemeId.aa);
        out.add(PhonemeViseme(
          viseme: pv.viseme,
          meta: (pv.meta ?? const ArticulatoryMeta()).copyWith(
            stress: isNucleus ? ProsodicStress.primary : ProsodicStress.none,
          ),
          source: pv.source,
        ));
      }
    }
    return out;
  }

  static List<PhonemeViseme> _mapNumber(int n, LipSyncTokenLang lang) {
    if (lang == LipSyncTokenLang.english) {
      final w = _enNumbers[n];
      if (w != null) {
        return TextPhonemeMapper.mapWord(w, expandDiphthongs: true);
      }
      return const [];
    }
    const viWords = <int, String>{
      0: 'không', 1: 'một', 2: 'hai', 3: 'ba', 4: 'bốn', 5: 'năm',
      6: 'sáu', 7: 'bảy', 8: 'tám', 9: 'chín', 10: 'mười',
    };
    final w = viWords[n];
    if (w == null) return const [];
    return ViSyllablePhonemeMapper.mapSyllable(w, expandGlides: true);
  }

  static ProsodicStress _wordStress(
    String lower,
    LipSyncTokenLang lang,
    List<PhonemeViseme> pvs, {
    required bool isBrand,
  }) {
    if (isBrand) return ProsodicStress.primary;
    if (lang == LipSyncTokenLang.english) {
      if (EnglishCoreLexicon.isFocusWord(lower)) return ProsodicStress.primary;
      for (final pv in pvs) {
        if (pv.meta?.stress == ProsodicStress.primary) {
          return ProsodicStress.primary;
        }
      }
      for (final pv in pvs) {
        if (pv.meta?.stress == ProsodicStress.secondary) {
          return ProsodicStress.secondary;
        }
      }
      if (EnglishCoreLexicon.isFunctionWord(lower)) {
        return ProsodicStress.unstressed;
      }
      return ProsodicStress.primary;
    }
    final toneless = ViSyllablePhonemeMapper.normalizeSyllable(lower);
    if (viFunctionWordsToneless.contains(toneless)) {
      return ProsodicStress.unstressed;
    }
    return ProsodicStress.none;
  }

  static List<PhonemeViseme> _applyWordStress(
    List<PhonemeViseme> pvs,
    ProsodicStress stress,
    LipSyncTokenLang lang,
  ) {
    if (stress == ProsodicStress.none) return pvs;
    final out = <PhonemeViseme>[];
    if (stress == ProsodicStress.unstressed) {
      for (final pv in pvs) {
        if (pv.meta?.stress == ProsodicStress.none) {
          out.add(PhonemeViseme(
            viseme: pv.viseme,
            meta: (pv.meta ?? const ArticulatoryMeta())
                .copyWith(stress: ProsodicStress.unstressed),
            source: pv.source,
          ));
        } else {
          out.add(pv);
        }
      }
      return out;
    }

    if (lang == LipSyncTokenLang.english) {
      final hasStress = pvs.any((pv) =>
          pv.meta?.stress == ProsodicStress.primary ||
          pv.meta?.stress == ProsodicStress.secondary);
      if (hasStress) return pvs;
    }

    var marked = false;
    for (final pv in pvs) {
      final isNucleus = lang == LipSyncTokenLang.vietnamese
          ? _isViNucleus(pv)
          : _isEnNucleus(pv);
      if (!marked && !(pv.meta?.glide ?? false) && isNucleus) {
        marked = true;
        out.add(PhonemeViseme(
          viseme: pv.viseme,
          meta: (pv.meta ?? const ArticulatoryMeta()).copyWith(stress: stress),
          source: pv.source,
        ));
      } else {
        out.add(pv);
      }
    }
    return out;
  }

  static bool _isViNucleus(PhonemeViseme pv) =>
      pv.viseme == VisemeId.aa ||
      pv.viseme == VisemeId.e ||
      pv.viseme == VisemeId.ih ||
      pv.viseme == VisemeId.oh ||
      pv.viseme == VisemeId.ou;

  static bool _isEnNucleus(PhonemeViseme pv) =>
      _isViNucleus(pv) ||
      ((pv.viseme == VisemeId.rr) &&
          (pv.ipa == 'ɝ' || pv.ipa == 'ɚ'));

  static int _pauseForPunct(String punct, bool newlineAfter) {
    var ms = 0;
    if (punct.contains(RegExp(r'[.!?…]'))) {
      ms = 250;
    } else if (punct.contains(RegExp(r'[;:—–]'))) {
      ms = 190;
    } else if (punct.contains(',')) {
      ms = 150;
    }
    if (newlineAfter && ms < 220) ms = 220;
    return ms;
  }
}

enum _Certainty { vi, en, ambiguous, neutral }

class _RawToken {
  final String surface;
  final String core;
  final int charStart;
  final int charEnd;
  String trailingPunct;
  bool newlineAfter;
  bool validVi = false;
  bool isBrand = false;
  int? number;
  _Certainty certainty = _Certainty.ambiguous;
  int punctuationPauseMs = 0;
  bool clauseBreakAfter = false;
  final LipSyncTokenLang? forcedBrandLang;

  _RawToken({
    required this.surface,
    required this.core,
    required this.charStart,
    required this.charEnd,
    required this.trailingPunct,
    required this.newlineAfter,
    this.forcedBrandLang,
  });
}
