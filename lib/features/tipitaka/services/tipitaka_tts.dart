import '../models/reader_appearance.dart';
import '../models/segment.dart';
import 'tipitaka_markup.dart';

/// A single language-homogeneous utterance sent to the shared TTS router.
class TipitakaSpeechChunk {
  /// Văn bản gửi vào TTS (Pāli đã qua `preparePaliForTts`).
  final String text;
  final String languageCode;

  /// Chữ HIỂN THỊ tương ứng (Pāli gốc, chưa chuẩn hoá cho giọng Hindi) —
  /// TPI-LEARN-002 F3: karaoke khớp cụm theo chữ người dùng đang nhìn.
  /// Mặc định bằng [text] (bản dịch giữ nguyên).
  final String displayText;

  /// Chunk này là Pāli ⇒ renderer highlight khối Pāli thay vì bản dịch.
  final bool isPali;

  const TipitakaSpeechChunk({
    required this.text,
    required this.languageCode,
    String? displayText,
    this.isPali = false,
  }) : displayText = displayText ?? text;
}

/// Prepares Pāli transliteration for Hindi voices, which generally handle the
/// syllabic rhythm better than an English voice. This is deliberately a
/// pronunciation-only transformation; stored canonical text is never changed.
String preparePaliForTts(String text) => text
    .replaceAll('Ā', 'Aa').replaceAll('ā', 'aa')
    .replaceAll('Ī', 'Ii').replaceAll('ī', 'ii')
    .replaceAll('Ū', 'Uu').replaceAll('ū', 'uu')
    .replaceAll('Ṭ', 'T').replaceAll('ṭ', 't')
    .replaceAll('Ḍ', 'D').replaceAll('ḍ', 'd')
    .replaceAll('Ṇ', 'N').replaceAll('ṇ', 'n')
    .replaceAll('Ñ', 'Ny').replaceAll('ñ', 'ny')
    .replaceAll('Ṅ', 'Ng').replaceAll('ṅ', 'ng')
    .replaceAll('Ḷ', 'L').replaceAll('ḷ', 'l')
    .replaceAll('Ṃ', 'M').replaceAll('ṃ', 'm')
    .replaceAll('Ṁ', 'M').replaceAll('ṁ', 'm')
    .replaceAll('Ḥ', 'H').replaceAll('ḥ', 'h');

/// Returns language-pinned chunks so bilingual playback never asks one voice
/// to read text in another language. Pāli is routed through Hindi (`hi`), and
/// each translation uses its own imported language code.
List<TipitakaSpeechChunk> tipitakaSpeechChunks({
  required TipitakaSegment segment,
  required TipitakaDisplayMode mode,
  required String translationLanguage,
  bool includeEnglish = false,
  // TPI-LEARN-002 F4 — phát âm độc lập hiển thị: map audioMode sang «mode»
  // tương ứng rồi chạy đúng đường cũ (hàm thuần Dart, unit test được).
  TipitakaAudioMode audioMode = TipitakaAudioMode.followDisplay,
}) {
  final effectiveMode = switch (audioMode) {
    TipitakaAudioMode.followDisplay => mode,
    TipitakaAudioMode.paliOnly => TipitakaDisplayMode.paliOnly,
    TipitakaAudioMode.translationOnly => TipitakaDisplayMode.translationOnly,
    TipitakaAudioMode.bilingual => TipitakaDisplayMode.bilingual,
  };
  final chunks = <TipitakaSpeechChunk>[];
  final pali = cleanTipitakaText(segment.canonicalPaliText).trim();
  if (effectiveMode != TipitakaDisplayMode.translationOnly && pali.isNotEmpty) {
    final prepared = preparePaliForTts(pali).trim();
    if (prepared.isNotEmpty) {
      chunks.add(TipitakaSpeechChunk(
        text: prepared,
        languageCode: 'hi',
        // Karaoke K1 khớp cụm theo chữ gốc người dùng đang nhìn;
        // [text] vẫn là dạng chuẩn hoá cho giọng Hindi.
        displayText: pali,
        isPali: true,
      ));
    }
  }

  if (effectiveMode != TipitakaDisplayMode.paliOnly) {
    var language = translationLanguage.trim().toLowerCase().replaceAll('_', '-');
    var translation = cleanTipitakaText(segment.translationFor(language)).trim();
    if (translation.isEmpty) {
      final fallback = segment.firstTranslation;
      if (fallback != null) {
        language = fallback.key.toLowerCase().replaceAll('_', '-');
        translation = cleanTipitakaText(fallback.value).trim();
      }
    }
    if (translation.isNotEmpty) {
      chunks.add(TipitakaSpeechChunk(text: translation, languageCode: language));
    }
    if (includeEnglish && language != 'en') {
      final english = cleanTipitakaText(segment.translationFor('en')).trim();
      if (english.isNotEmpty) {
        chunks.add(TipitakaSpeechChunk(text: english, languageCode: 'en'));
      }
    }
  }
  return List.unmodifiable(chunks);
}
