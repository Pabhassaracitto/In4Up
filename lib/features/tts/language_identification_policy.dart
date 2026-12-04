import '../../core/language/app_language.dart';

/// A native language hypothesis, not a claim that I4U supports that language.
class LanguageCandidate {
  const LanguageCandidate(this.tag, this.confidence);

  final String tag;
  final double confidence;
}

/// Conservative acceptance rules shared by translation and speech.
///
/// This supplements, rather than replaces, LanguageDetector. In particular,
/// short vocabulary items and Pali Roman must not change voices/model packs
/// merely because a classifier offers a plausible guess. See ADR-0074.
class LanguageIdentificationPolicy {
  LanguageIdentificationPolicy._();

  static const minimumConfidence = 0.8;
  static const minimumMargin = 0.2;
  static const maxSampleRunes = 1000;

  static final _letters = RegExp(r'\p{L}', unicode: true);
  static final _words = RegExp(r'\p{L}+', unicode: true);
  static final _paliMarks = RegExp(
    '[āīūṅṭḍṇḷṃṁĀĪŪṄṬḌṆḶṂṀ\u0304\u0323\u0307]',
  );
  static final _unspacedScripts = RegExp(
    '[\u0E00-\u0E7F\u1000-\u109F\u3040-\u30FF\u3400-\u9FFF\uAC00-\uD7AF]',
  );

  static String sample(String text) =>
      String.fromCharCodes(text.trim().runes.take(maxSampleRunes));

  static bool shouldIdentify(String sample) {
    if (_paliMarks.hasMatch(sample)) return false;
    if (_letters.allMatches(sample).length < 12) return false;
    return _words.allMatches(sample).length >= 3 ||
        _unspacedScripts.hasMatch(sample);
  }

  /// Reject unknown/unsupported winners instead of silently mapping to EN or
  /// selecting a lower-ranked supported candidate. All runner-up languages
  /// count toward ambiguity, including ones outside the app catalog.
  static AppLanguage? accept(
    List<LanguageCandidate> candidates, {
    required AppLanguage heuristic,
  }) {
    if (candidates.isEmpty ||
        candidates.any((c) =>
            !c.confidence.isFinite || c.confidence < 0 || c.confidence > 1)) {
      return null;
    }
    final ranked = List<LanguageCandidate>.of(candidates)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final winner = ranked.first;
    if (winner.confidence < minimumConfidence) return null;
    if (ranked.length > 1 &&
        winner.confidence - ranked[1].confidence < minimumMargin - 1e-9) {
      return null;
    }
    final tag = winner.tag.trim().replaceAll('_', '-').toLowerCase();
    if (tag == 'und') return null;
    // Romanized Chinese/Japanese/etc. is not native-script TTS input. Do not
    // reinterpret a model's zh-Latn result as an ordinary Chinese sentence.
    if (tag.contains('-latn') &&
        const {'ar', 'bg', 'el', 'hi', 'ja', 'ru', 'zh'}
            .contains(tag.split('-').first)) {
      return null;
    }
    final language = AppLanguageCatalog.maybeFromCode(tag);
    if (language == null) return null;
    // A bare zh result does not distinguish Traditional from Simplified.
    if (tag == 'zh' && heuristic.translationCode == 'ZH-TW') {
      return heuristic;
    }
    return language;
  }
}
