// lib/features/mascot/lipsync/services/phoneme_viseme_table.dart
//
// LS-P0-2 — Bảng ánh xạ IPA (tiếng Anh) → Viseme theo V6 §5.2 (PLAN-062 D1).
// Bao phủ toàn bộ tập IPA của CMU Dictionary (`CMUDictionaryService._arpaToIPA`)
// + G2P rules, cộng 3 mở rộng đã ghi rõ (V6 không liệt kê):
//   * `ɝ`/`ɚ` → `RR` (nguyên âm r-color, lưỡi cong như /r/ — PronunciationTips).
//   * `eɪ` → `E` (nguyên âm đôi bắt đầu ở /e/).
//   * `h` → `E` (hơi nhẹ, miệng mở nhẹ — PronunciationTips).
// Âm lạ không có trong bảng → `sil` (miệng khép, không vẽ sai hình).

import '../domain/viseme_event.dart';
import 'phoneme_viseme.dart';

/// Ánh xạ IPA (đã bỏ dấu trọng âm `ˈ`/`ˌ`) → viseme.
const Map<String, VisemeId> kIpaToViseme = {
  // PP: /p, b, m/
  'p': VisemeId.pp,
  'b': VisemeId.pp,
  'm': VisemeId.pp,
  // FF: /f, v/
  'f': VisemeId.ff,
  'v': VisemeId.ff,
  // TH: /θ, ð/
  'θ': VisemeId.th,
  'ð': VisemeId.th,
  // DD: /t, d/
  't': VisemeId.dd,
  'd': VisemeId.dd,
  // kk: /k, g, ŋ/
  'k': VisemeId.kk,
  'g': VisemeId.kk,
  'ŋ': VisemeId.kk,
  // CH: /ʃ, ʒ, tʃ, dʒ/
  'ʃ': VisemeId.ch,
  'ʒ': VisemeId.ch,
  'tʃ': VisemeId.ch,
  'dʒ': VisemeId.ch,
  // SS: /s, z/
  's': VisemeId.ss,
  'z': VisemeId.ss,
  // nn: /n, l/
  'n': VisemeId.nn,
  'l': VisemeId.nn,
  // RR: /r/ + mở rộng /ɝ, ɚ/
  'r': VisemeId.rr,
  'ɝ': VisemeId.rr,
  'ɚ': VisemeId.rr,
  // aa: /ɑ, ʌ, aɪ, aʊ/ + diphthong head /a/ & VI /a, ă(ɐ)/ (ADR-0100 D2/D3).
  'ɑ': VisemeId.aa,
  'ʌ': VisemeId.aa,
  'a': VisemeId.aa,
  'ɐ': VisemeId.aa,
  'aɪ': VisemeId.aa,
  'aʊ': VisemeId.aa,
  // E: /æ, ɛ, ə/ + mở rộng /e, eɪ, h/
  'æ': VisemeId.e,
  'ɛ': VisemeId.e,
  'ə': VisemeId.e,
  'e': VisemeId.e,
  'eɪ': VisemeId.e,
  'h': VisemeId.e,
  // ih: /ɪ, i, j/
  'ɪ': VisemeId.ih,
  'i': VisemeId.ih,
  'j': VisemeId.ih,
  // oh: /ɔ, oʊ, ɔɪ/ + diphthong head /o/ & VI /ô(o), ɒ/ (ADR-0100 D2/D3).
  'ɔ': VisemeId.oh,
  'o': VisemeId.oh,
  'ɒ': VisemeId.oh,
  'oʊ': VisemeId.oh,
  'ɔɪ': VisemeId.oh,
  // ou: /ʊ, u, w/
  'ʊ': VisemeId.ou,
  'u': VisemeId.ou,
  'w': VisemeId.ou,
};

/// Bỏ dấu trọng âm `ˈ`/`ˌ` khỏi IPA (CMU gắn trọng âm vào nguyên âm).
String stripStress(String ipa) => ipa.replaceAll(RegExp(r'[ˈˌ]'), '');

/// English tense/lax & short/long vowels used by [refineRigForPhoneme].
const Set<String> kShortLaxVowelsIpa = {'ɪ', 'ʊ', 'ɛ', 'æ', 'ə', 'ʌ', 'ɐ'};

const Set<String> kVoicedConsonantsIpa = {
  'b', 'd', 'g', 'v', 'ð', 'z', 'ʒ', 'dʒ', 'm', 'n', 'ŋ', 'l', 'r', 'w', 'j',
};

const Set<String> kVoicelessConsonantsIpa = {
  'p', 't', 'k', 'f', 'θ', 's', 'ʃ', 'tʃ', 'h',
};

const Set<String> kDiphthongsIpa = {'aɪ', 'aʊ', 'eɪ', 'oʊ', 'ɔɪ'};

/// True if [cleanIpa] (stress-stripped) is a vowel or rhotacized vowel.
bool isVowelIpa(String cleanIpa) =>
    kShortLaxVowelsIpa.contains(cleanIpa) ||
    kDiphthongsIpa.contains(cleanIpa) ||
    const {'i', 'u', 'e', 'o', 'ɑ', 'ɒ', 'ɔ', 'ɜ', 'ɝ', 'ɚ', 'a'}
        .contains(cleanIpa);

/// Metadata phát âm suy từ IPA (cho mặt cắt lưỡi–răng + PronunciationTips +
/// tinh chỉnh rig theo IPA & trọng âm — ADR-0100 D2/D4).
ArticulatoryMeta metaForIpa(String ipa) {
  final clean = stripStress(ipa);
  final stress = prosodicStressFromIpa(ipa);
  VowelLength? vowelLength;
  if (clean == 'i' ||
      clean == 'u' ||
      clean == 'ɑ' ||
      clean == 'ɔ' ||
      clean == 'a' ||
      clean == 'o') {
    vowelLength = VowelLength.long;
  } else if (clean == 'ɪ' || clean == 'ʊ' || clean == 'ɐ') {
    vowelLength = VowelLength.short;
  }
  TonguePlace? tonguePlace;
  switch (clean) {
    case 'θ':
    case 'ð':
      tonguePlace = TonguePlace.interdental;
      break;
    case 't':
    case 'd':
    case 'n':
    case 'l':
    case 's':
    case 'z':
      tonguePlace = TonguePlace.alveolar;
      break;
    case 'k':
    case 'g':
    case 'ŋ':
      tonguePlace = TonguePlace.velar;
      break;
    case 'ʃ':
    case 'ʒ':
    case 'tʃ':
    case 'dʒ':
      tonguePlace = TonguePlace.palatal;
      break;
    case 'r':
    case 'ɝ':
    case 'ɚ':
      tonguePlace = TonguePlace.retroflex;
      break;
    default:
      break;
  }
  final bool? voiced = isVowelIpa(clean)
      ? true
      : (kVoicedConsonantsIpa.contains(clean)
          ? true
          : (kVoicelessConsonantsIpa.contains(clean) ? false : null));
  return ArticulatoryMeta(
    ipa: clean,
    vowelLength: vowelLength,
    tonguePlace: tonguePlace,
    voiced: voiced,
    stress: stress,
  );
}

PhonemeViseme _pv(
  String ipa, {
  required ProsodicStress stress,
  bool glide = false,
  String? source,
}) {
  final clean = stripStress(ipa);
  final baseMeta = metaForIpa(ipa);
  return PhonemeViseme(
    viseme: kIpaToViseme[clean] ?? VisemeId.sil,
    meta: baseMeta.copyWith(stress: stress, glide: glide),
    source: source ?? clean,
  );
}

/// Ánh xạ một IPA sang [PhonemeViseme]. Âm lạ → `sil` (không vẽ sai hình).
/// Hợp đồng đơn âm V6 §5.2 giữ nguyên; dấu `ˈ`/`ˌ` được giữ trong `meta.stress`.
PhonemeViseme phonemeVisemeForIpa(String ipa) {
  final clean = stripStress(ipa);
  final viseme = kIpaToViseme[clean] ?? VisemeId.sil;
  return PhonemeViseme(
    viseme: viseme,
    meta: metaForIpa(ipa).copyWith(ipa: clean),
    source: clean,
  );
}

/// Tách nguyên âm đôi EN thành hạt nhân đầu + offglide (ADR-0100 D2).
///
/// `phonemeVisemeForIpa('eɪ')` vẫn trả 1 mục `E` (test V6 khóa); tầng mapper từ
/// dùng hàm này để `point /ɔɪ/`, `creator /eɪ/`, `view /u/` chuyển động liên tục
/// thay vì đóng băng một dáng tĩnh. Âm không phải nguyên âm đôi trả 1 phần tử.
List<PhonemeViseme> expandIpaDiphthong(String ipa) {
  final clean = stripStress(ipa);
  if (!kDiphthongsIpa.contains(clean)) {
    return [phonemeVisemeForIpa(ipa)];
  }
  final stress = prosodicStressFromIpa(ipa);
  final (String head, String off) = switch (clean) {
    'aɪ' => ('a', 'ɪ'),
    'aʊ' => ('a', 'ʊ'),
    'eɪ' => ('e', 'ɪ'),
    'oʊ' => ('o', 'ʊ'),
    'ɔɪ' => ('ɔ', 'ɪ'),
    _ => (clean, ''),
  };
  return [
    _pv(
      head,
      stress: stress == ProsodicStress.none ? ProsodicStress.primary : stress,
      source: clean,
    ),
    _pv(off, stress: ProsodicStress.none, glide: true, source: clean),
  ];
}
