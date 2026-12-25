// lib/core/language/speech_brand_lexicon.dart
//
// ADR-0100 D2 — Canonical speech normalization for the **In4Up** brand and a
// tiny set of app-specific compounds (`worklist`).
//
// Pure Dart (no Flutter / no TTS / no mascot imports) so every layer shares one
// source of truth without import cycles:
//   * `TtsService.speechTextFor` expands ONLY the spoken copy (display text and
//     reader highlights keep `In4Up`), after `speechTextForTts` formatting
//     cleanup so direct read, prefetch, «Tạo bản đọc» and cache keys agree.
//   * Lip-sync mappers assign explicit EN (`In four Up`) or VI (`In bốn áp`)
//     phonetics to the brand token instead of dropping the digit `4`.
//   * `MascotVoiceWiring` folds ASR misrecognitions (`IN4UV`, `in 4 u`, …) back
//     to `In4Up` before intent / prompt handling.
//
// Invariant: brand `In4Up` is NEVER spoken as `"IN4UV"`.

/// Spoken-form brand & compound normalization (pure Dart).
class SpeechBrandLexicon {
  SpeechBrandLexicon._();

  static const String canonicalBrand = 'In4Up';

  /// Canonical spoken expansion in English (`/ˈɪn fɔːr ˈʌp/` / rhotic US).
  static const String brandSpokenEn = 'In four Up';

  /// Canonical spoken expansion in Vietnamese (`In bốn áp`).
  static const String brandSpokenVi = 'In bốn áp';

  /// Matches `In4Up`, `in4up`, `IN4UP`, ASR `IN4UV` / `in4u`, `in-4-up`,
  /// `in 4 up`, `in_4_up`, `in4ap` as a standalone token (not `pin4upx`).
  static final RegExp brandPattern = RegExp(
    r'(?<![\p{L}\p{N}])in[\s\-_]*4[\s\-_]*(?:up|uv|ap|u)(?![\p{L}\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _worklistPattern = RegExp(
    r'(?<![\p{L}\p{N}])work[\s\-_]*list(?![\p{L}\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _edgePunctuation = RegExp(
    r'''^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$''',
    unicode: true,
  );

  static final RegExp _lettersOrDigits = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// True if [text] contains the brand (including ASR `IN4UV` variants).
  static bool containsBrand(String text) =>
      text.isNotEmpty && brandPattern.hasMatch(text);

  /// True if [token] (possibly surrounded by quotes/punctuation) IS the brand.
  static bool isBrandToken(String token) {
    final core = token.trim().replaceAll(_edgePunctuation, '');
    if (core.isEmpty) return false;
    final m = brandPattern.firstMatch(core);
    return m != null && m.start == 0 && m.end == core.length;
  }

  /// Folds ASR misrecognitions (`IN4UV`, `in 4 u`, `in-4-up`) to [canonicalBrand]
  /// while leaving all other words untouched. Idempotent.
  static String normalizeRecognizedBrand(String text) {
    if (text.isEmpty || !_lettersOrDigits.hasMatch(text)) return text;
    return text.replaceAll(brandPattern, canonicalBrand);
  }

  /// Expands brand & transparent app compounds for TTS synthesis.
  ///
  /// [vietnamese] selects `In bốn áp` (`true`) vs `In four Up` (`false`).
  /// Display text MUST keep the original `In4Up`; only pass the TTS speech copy
  /// through here. Idempotent (`expandForSpeech(expandForSpeech(x)) == …`).
  static String expandForSpeech(String text, {required bool vietnamese}) {
    if (text.isEmpty) return text;
    var out = text.replaceAll(
      brandPattern,
      vietnamese ? brandSpokenVi : brandSpokenEn,
    );
    out = out.replaceAllMapped(_worklistPattern, (m) {
      final raw = m.group(0)!;
      final allCaps = raw == raw.toUpperCase() && raw != raw.toLowerCase();
      return allCaps ? 'WORK LIST' : 'work list';
    });
    return out;
  }

  /// True if `In four Up` / `In bốn áp` (or `work list`) would change [text].
  static bool needsExpansion(String text) =>
      text.isNotEmpty &&
      (containsBrand(text) || _worklistPattern.hasMatch(text));

  static final RegExp _viDiacritics = RegExp(
    r'[ăâđêôơưáàảãạắằẳẵặấầẩẫậéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ]',
    caseSensitive: false,
  );

  static final RegExp _viTonelessCue = RegExp(
    r'(?<![\p{L}])(?:va|nhung|khong|trong|tieng|nguoi|hoc|xin|chao|cam|ung dung)(?![\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// Heuristic VI detection used only when TTS locale is `auto`/empty.
  static bool looksVietnamese(String text) =>
      text.isNotEmpty &&
      (_viDiacritics.hasMatch(text) || _viTonelessCue.hasMatch(text));

  /// Locale-aware speech expansion for [TtsService.speechTextFor]:
  /// explicit `vi*` → `In bốn áp`; other explicit locales → `In four Up`;
  /// `auto`/empty → Vietnamese iff [looksVietnamese] says so.
  static String expandForLocale(String text, {String? locale}) {
    if (!needsExpansion(text)) return text;
    final norm = (locale ?? '').trim().toLowerCase();
    final vi = norm.startsWith('vi') ||
        ((norm.isEmpty || norm == 'auto') && looksVietnamese(text));
    return expandForSpeech(text, vietnamese: vi);
  }
}
