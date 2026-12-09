// lib/features/mascot/lipsync/services/text_phoneme_mapper.dart
//
// LS-P0-2 — Mapper tiếng Anh: văn bản → danh sách âm vị kèm viseme
// (PLAN-062 D1), tinh chỉnh theo ADR-0100 D2:
//   1. CMU Dictionary (khi đã nạp và có mục từ) luôn là nguồn chuẩn nhất;
//      dấu `ˈ`/`ˌ` được giữ lại trong `ArticulatoryMeta.stress` thay vì vứt đi.
//   2. `EnglishCoreLexicon` bù các từ phổ biến / từ trong audit khi CMU chưa nạp
//      hoặc mini-dict thiếu (`of`, `point`, `view`, `cause`, `suffering`,
//      `creator`, `have`, `will`, `be`, `you`, `not`, `four`, `up`, `worklist`).
//   3. `G2PRulesService` qua `PhonemeAnalyzer` cho phần còn lại (giữ nguyên hành
//      vi G2P của `think / thank / see / say` mà V6 unit test khóa).
//   4. Không bao giờ phát `sil` GIỮA MỘT TỪ tiếng Anh chỉ vì một ký hiệu lạ
//      (trước đây gây nháy `[SIL]` nội từ như `bị [SIL]` / `In4Up [SIL]`).

import '../../../shadowing/services/cmu_dictionary_service.dart';
import '../../../shadowing/services/phoneme_analyzer.dart';
import '../../../../core/language/speech_brand_lexicon.dart';
import '../domain/viseme_event.dart';
import 'english_core_lexicon.dart';
import 'phoneme_viseme.dart';
import 'phoneme_viseme_table.dart';

/// Mapper văn bản tiếng Anh → âm vị + viseme.
class TextPhonemeMapper {
  TextPhonemeMapper._();

  /// Rhotic US brand pronunciation: `In four Up` → `/ˈɪn ˈfɔr ˈʌp/`.
  static const List<String> kBrandIpaEn = ['ɪ', 'n', 'f', 'ˈɔ', 'r', 'ˈʌ', 'p'];

  static final RegExp _leadingTrailingPunct = RegExp(
    r'''^[^\p{L}\p{N}']+|[^\p{L}\p{N}']+$''',
    unicode: true,
  );
  static final RegExp _asciiLetters = RegExp(r'[a-z]');

  /// Lấy lõi từ chữ thường (bỏ dấu câu bao quanh, giữ apostrophe nội từ).
  static String normalizeToken(String word) =>
      word.trim().replaceAll(_leadingTrailingPunct, '').toLowerCase();

  /// True nếu từ có mục tiếng Anh đã biết (CMU khi nạp, hoặc core lexicon).
  static bool isKnownEnglishWord(String word) {
    final lower = normalizeToken(word);
    if (lower.isEmpty) return false;
    if (SpeechBrandLexicon.isBrandToken(lower)) return true;
    if (EnglishCoreLexicon.entries.containsKey(lower)) return true;
    if (CMUDictionaryService.isInitialized &&
        CMUDictionaryService.hasWord(lower)) {
      return true;
    }
    return EnglishCoreLexicon.lookupWithMorphology(lower) != null;
  }

  /// Ánh xạ một từ tiếng Anh sang danh sách âm vị kèm viseme.
  ///
  /// [expandDiphthongs] = `true` tách `aɪ / aʊ / eɪ / oʊ / ɔɪ` thành hạt nhân +
  /// offglide (`glide: true`) cho chuyển động môi liên tục; mặc định `false`
  /// giữ hợp đồng 1 IPA → 1 [PhonemeViseme] của V6 unit test.
  /// Từ rỗng / chỉ gồm số & ký hiệu ⇒ danh sách rỗng.
  static List<PhonemeViseme> mapWord(
    String word, {
    bool expandDiphthongs = false,
  }) {
    final lower = normalizeToken(word);
    if (lower.isEmpty) return const [];

    if (SpeechBrandLexicon.isBrandToken(lower)) {
      return _fromIpaList(
        kBrandIpaEn,
        expandDiphthongs: expandDiphthongs,
        hasAsciiWord: true,
      );
    }

    // Xử lý contraction phổ biến trước khi tra từ điển (`don't`, `isn't`, …).
    final contraction = _expandContraction(lower);
    if (contraction != null) {
      return [
        for (final part in contraction)
          ...mapWord(part, expandDiphthongs: expandDiphthongs),
      ];
    }

    List<String> ipaList;
    if (CMUDictionaryService.isInitialized &&
        CMUDictionaryService.hasWord(lower)) {
      ipaList = CMUDictionaryService.getIPA(lower) ??
          PhonemeAnalyzer.getPhonemes(lower).phonemes;
    } else {
      final core = EnglishCoreLexicon.lookupWithMorphology(lower);
      ipaList = core ?? PhonemeAnalyzer.getPhonemes(lower).phonemes;
    }
    return _fromIpaList(
      ipaList,
      expandDiphthongs: expandDiphthongs,
      hasAsciiWord: _asciiLetters.hasMatch(lower),
    );
  }

  static List<PhonemeViseme> _fromIpaList(
    List<String> ipaList, {
    required bool expandDiphthongs,
    required bool hasAsciiWord,
  }) {
    if (ipaList.isEmpty) {
      return hasAsciiWord
          ? const [
              PhonemeViseme(
                viseme: VisemeId.e,
                meta: ArticulatoryMeta(ipa: 'ə', voiced: true),
                source: '?',
              ),
            ]
          : const [];
    }
    final mapped = <PhonemeViseme>[
      for (final ipa in ipaList)
        if (expandDiphthongs)
          ...expandIpaDiphthong(ipa)
        else
          phonemeVisemeForIpa(ipa),
    ];
    return dropIntraWordSilence(mapped, hasAsciiWord: hasAsciiWord);
  }

  /// Loại bỏ `sil` nội từ do IPA lạ (ADR-0100 D2).
  ///
  /// Nếu từ có ít nhất một âm phát được thì bỏ mục `sil` lẻ; nếu toàn bộ từ có
  /// chữ cái ASCII đều rơi `sil` thì trả MỘT schwa trung tính thay vì chuỗi
  /// `sil` gây đóng–mở loạn. Ký hiệu/số thuần túy vẫn trả rỗng.
  static List<PhonemeViseme> dropIntraWordSilence(
    List<PhonemeViseme> input, {
    required bool hasAsciiWord,
  }) {
    if (input.isEmpty) return const [];
    final voiced = input.where((pv) => pv.viseme != VisemeId.sil).toList();
    if (voiced.isNotEmpty) return voiced;
    if (!hasAsciiWord) return const [];
    return const [
      PhonemeViseme(
        viseme: VisemeId.e,
        meta: ArticulatoryMeta(ipa: 'ə', voiced: true),
        source: '?',
      ),
    ];
  }

  static List<String>? _expandContraction(String lower) {
    if (!lower.contains("'")) return null;
    if (lower.endsWith("n't") && lower.length > 3) {
      final stem = lower.substring(0, lower.length - 3);
      return [stem == 'ca' ? 'can' : (stem == 'wo' ? 'will' : stem), 'not'];
    }
    for (final suffix in const ["'re", "'ve", "'ll", "'d"]) {
      if (lower.endsWith(suffix) && lower.length > suffix.length) {
        final stem = lower.substring(0, lower.length - suffix.length);
        final tail = switch (suffix) {
          "'re" => 'are',
          "'ve" => 'have',
          "'ll" => 'will',
          _ => 'would',
        };
        return [stem, tail];
      }
    }
    if (lower.endsWith("'s") && lower.length > 2) {
      return [lower.substring(0, lower.length - 2), 'is'];
    }
    if (lower == "it's") return const ['it', 'is'];
    return null;
  }

  /// Ánh xạ cả câu tiếng Anh thuần (bỏ dấu câu quanh từ, giữ thứ tự từ).
  ///
  /// Câu hỗn hợp EN/VI nên đi qua `BilingualLipSyncMapper` (ADR-0100 D2/D5).
  static List<PhonemeViseme> mapText(
    String text, {
    bool expandDiphthongs = false,
  }) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words
        .expand((w) => mapWord(w, expandDiphthongs: expandDiphthongs))
        .toList();
  }
}
