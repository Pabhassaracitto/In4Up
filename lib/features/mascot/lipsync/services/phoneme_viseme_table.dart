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
  // aa: /ɑ, ʌ, aɪ, aʊ/
  'ɑ': VisemeId.aa,
  'ʌ': VisemeId.aa,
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
  // oh: /ɔ, oʊ, ɔɪ/
  'ɔ': VisemeId.oh,
  'oʊ': VisemeId.oh,
  'ɔɪ': VisemeId.oh,
  // ou: /ʊ, u, w/
  'ʊ': VisemeId.ou,
  'u': VisemeId.ou,
  'w': VisemeId.ou,
};

/// Bỏ dấu trọng âm `ˈ`/`ˌ` khỏi IPA (CMU gắn trọng âm vào nguyên âm).
String stripStress(String ipa) => ipa.replaceAll(RegExp(r'[ˈˌ]'), '');

/// Metadata phát âm suy từ IPA (cho mặt cắt lưỡi–răng + PronunciationTips).
ArticulatoryMeta metaForIpa(String ipa) {
  final clean = stripStress(ipa);
  VowelLength? vowelLength;
  if (clean == 'i' || clean == 'u') {
    vowelLength = VowelLength.long;
  } else if (clean == 'ɪ' || clean == 'ʊ') {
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
  return ArticulatoryMeta(
    ipa: clean,
    vowelLength: vowelLength,
    tonguePlace: tonguePlace,
  );
}

/// Ánh xạ một IPA sang [PhonemeViseme]. Âm lạ → `sil` (không vẽ sai hình).
PhonemeViseme phonemeVisemeForIpa(String ipa) {
  final clean = stripStress(ipa);
  final viseme = kIpaToViseme[clean] ?? VisemeId.sil;
  return PhonemeViseme(
    viseme: viseme,
    meta: metaForIpa(clean),
    source: clean,
  );
}
