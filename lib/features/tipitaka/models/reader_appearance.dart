import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How canonical Pāli and the primary translation are combined on screen.
enum TipitakaDisplayMode {
  /// Pāli paragraph followed by its translation (OpenTipitaka's one-page
  /// bilingual flow).
  bilingual,

  /// Canonical Pāli only, for readers studying the source.
  paliOnly,

  /// Translation only, for a clean reading surface.
  translationOnly,
}

/// What the voice speaks, independently of what is on screen
/// (TPI-LEARN-002 F4 — «Ngôn ngữ phát âm»): the reader may show one
/// surface while the audio follows another.
enum TipitakaAudioMode {
  /// Speak exactly what the current display mode shows (default, the
  /// behaviour before this option existed).
  followDisplay,

  /// Speak canonical Pāli only, whatever is visible.
  paliOnly,

  /// Speak the primary translation only.
  translationOnly,

  /// Pāli then translation, whatever is visible.
  bilingual,
}

/// Reader-local color surface. It overrides the app theme only inside the
/// reader subtree, like the sepia/night modes of professional e-readers.
enum TipitakaReadingTheme { system, light, sepia, dark }

/// Resolved text visibility for the selected reader mode. In bilingual mode,
/// both canonical Pāli and the selected translation are visible together.
class TipitakaDisplayVisibility {
  final bool showPali;
  final bool showTranslation;

  const TipitakaDisplayVisibility({
    required this.showPali,
    required this.showTranslation,
  });

  factory TipitakaDisplayVisibility.resolve({
    required TipitakaDisplayMode mode,
    required bool hasPali,
  }) =>
      TipitakaDisplayVisibility(
        showPali: hasPali && mode != TipitakaDisplayMode.translationOnly,
        showTranslation: mode != TipitakaDisplayMode.paliOnly || !hasPali,
      );
}

/// Persistent display settings for the Tipiṭaka reader.
///
/// The singleton survives screen rebuilds and restores itself from
/// `SharedPreferences`, so a reader who prefers sepia, Pāli-only, English at
/// 130% keeps that setup across restarts and across workspace tabs.
class TipitakaReaderAppearance extends ChangeNotifier {
  TipitakaReaderAppearance._();

  static final TipitakaReaderAppearance instance = TipitakaReaderAppearance._();

  static const _kDisplayMode = 'tipitaka.reader.display_mode';
  static const _kPrimaryLanguage = 'tipitaka.reader.primary_language';
  static const _kEnglishSecondary = 'tipitaka.reader.english_secondary';
  static const _kFontScale = 'tipitaka.reader.font_scale';
  static const _kReadingTheme = 'tipitaka.reader.reading_theme';
  static const _kApparatusInline = 'tipitaka.reader.apparatus_inline';
  static const _kWordDifficulty = 'tipitaka.reader.word_difficulty';
  static const _kFadeKnownWords = 'tipitaka.reader.fade_known_words';
  static const _kAudioMode = 'tipitaka.reader.audio_mode';
  // TPI-LEARN-002 F5 — read-along (kế thừa `readAloud*` của YouTube):
  // số lượt đọc lại cả bài, số lần lặp mỗi đoạn, khoảng nghỉ giữa đoạn.
  static const _kReadAloudPasses = 'tipitaka.reader.read_aloud_passes';
  static const _kReadAloudGapMs = 'tipitaka.reader.read_aloud_gap_ms';
  static const _kReadAloudRepeats = 'tipitaka.reader.read_aloud_repeats';
  // TPI-LEARN-002 F6 — mặc định TẮT: TTS đọc trọn chunk (trơn tru), chỉ tô
  // nền block đoạn đang phát; bật lên để highlight từng từ (karaoke cũ,
  // có thể làm TTS đứt quãng trên một số engine).
  static const _kKaraokeWordByWord = 'tipitaka.reader.karaoke_word_by_word';

  static const minFontScale = 0.8;
  static const maxFontScale = 1.6;

  static const minReadAloudPasses = 1;
  static const maxReadAloudPasses = 5;
  static const minReadAloudGapMs = 0;
  static const maxReadAloudGapMs = 3000;
  static const minReadAloudRepeats = 1;
  static const maxReadAloudRepeats = 5;

  bool _loaded = false;
  TipitakaDisplayMode _displayMode = TipitakaDisplayMode.bilingual;
  String _primaryLanguage = 'vi';
  bool _englishSecondary = false;
  double _fontScale = 1;
  TipitakaReadingTheme _readingTheme = TipitakaReadingTheme.system;
  bool _apparatusInline = false;
  bool _wordDifficultyEnabled = false;
  bool _fadeKnownWords = false;
  TipitakaAudioMode _audioMode = TipitakaAudioMode.followDisplay;
  int _readAloudPasses = 1;
  int _readAloudGapMs = 500;
  int _readAloudRepeats = 1;
  bool _karaokeWordByWord = false;

  TipitakaDisplayMode get displayMode => _displayMode;
  TipitakaAudioMode get audioMode => _audioMode;
  String get primaryLanguage => _primaryLanguage;
  bool get englishSecondary => _englishSecondary;
  double get fontScale => _fontScale;
  TipitakaReadingTheme get readingTheme => _readingTheme;
  bool get apparatusInline => _apparatusInline;
  bool get wordDifficultyEnabled => _wordDifficultyEnabled;
  bool get fadeKnownWords => _fadeKnownWords;

  /// Số lượt đọc lại cả bài khi bấm "Đọc bài" (1–5).
  int get readAloudPasses => _readAloudPasses;

  /// Khoảng nghỉ (ms) giữa các đoạn và giữa các lượt lặp (0–3000).
  int get readAloudGapMs => _readAloudGapMs;

  /// Số lần đọc lại mỗi đoạn (1–5) — phục vụ shadowing.
  int get readAloudRepeats => _readAloudRepeats;

  /// Karaoke từng từ (TPI-LEARN-002 F6):
  ///  • `false` (mặc định) — TTS đọc TRỌN chunk một lượt, trơn tru như bình
  ///    thường; chỉ tô nền block đoạn đang phát, không quét màu từng chữ.
  ///  • `true` — highlight từng cụm từ theo TTS (karaoke K1 cũ), có thể làm
  ///    giọng đọc đứt quãng trên một số engine.
  bool get karaokeWordByWord => _karaokeWordByWord;

  /// Loads persisted values once. Safe to call from every reader `initState`.
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final modeIndex = (prefs.getInt(_kDisplayMode) ?? 0)
          .clamp(0, TipitakaDisplayMode.values.length - 1)
          .toInt();
      _displayMode = TipitakaDisplayMode.values[modeIndex];
      final language = prefs.getString(_kPrimaryLanguage)?.trim();
      if (language != null && language.isNotEmpty) {
        _primaryLanguage = language;
      }
      _englishSecondary = prefs.getBool(_kEnglishSecondary) ?? false;
      _fontScale = (prefs.getDouble(_kFontScale) ?? 1)
          .clamp(minFontScale, maxFontScale)
          .toDouble();
      final themeIndex = (prefs.getInt(_kReadingTheme) ?? 0)
          .clamp(0, TipitakaReadingTheme.values.length - 1)
          .toInt();
      _readingTheme = TipitakaReadingTheme.values[themeIndex];
      _apparatusInline = prefs.getBool(_kApparatusInline) ?? false;
      _wordDifficultyEnabled =
          prefs.getBool(_kWordDifficulty) ?? false;
      _fadeKnownWords = prefs.getBool(_kFadeKnownWords) ?? false;
      // TPI-LEARN-002 F4 — key mới (mặc định followDisplay); index ngoài
      // biên (prefs cũ/lỗi) clamp về mặc định an toàn.
      final audioIndex = (prefs.getInt(_kAudioMode) ??
              TipitakaAudioMode.followDisplay.index)
          .clamp(0, TipitakaAudioMode.values.length - 1)
          .toInt();
      _audioMode = TipitakaAudioMode.values[audioIndex];
      // TPI-LEARN-002 F5 — read-along: migrate `?? default` + clamp như các
      // key khác (prefs cũ/lỗi không bao giờ làm vỡ reader).
      _readAloudPasses = (prefs.getInt(_kReadAloudPasses) ?? 1)
          .clamp(minReadAloudPasses, maxReadAloudPasses)
          .toInt();
      _readAloudGapMs = (prefs.getInt(_kReadAloudGapMs) ?? 500)
          .clamp(minReadAloudGapMs, maxReadAloudGapMs)
          .toInt();
      _readAloudRepeats = (prefs.getInt(_kReadAloudRepeats) ?? 1)
          .clamp(minReadAloudRepeats, maxReadAloudRepeats)
          .toInt();
      // TPI-LEARN-002 F6 — key mới, mặc định TẮT (đọc trọn câu mượt).
      _karaokeWordByWord = prefs.getBool(_kKaraokeWordByWord) ?? false;
    } catch (_) {
      // Preferences are best-effort: keep in-memory defaults on failure.
    }
    _loaded = true;
    notifyListeners();
  }

  set displayMode(TipitakaDisplayMode value) {
    if (value == _displayMode) return;
    _displayMode = value;
    _persist();
    notifyListeners();
  }

  set primaryLanguage(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty || normalized == _primaryLanguage) return;
    _primaryLanguage = normalized;
    _persist();
    notifyListeners();
  }

  set englishSecondary(bool value) {
    if (value == _englishSecondary) return;
    _englishSecondary = value;
    _persist();
    notifyListeners();
  }

  set fontScale(double value) {
    final clamped =
        value.clamp(minFontScale, maxFontScale).toDouble();
    if (clamped == _fontScale) return;
    _fontScale = clamped;
    _persist();
    notifyListeners();
  }

  set readingTheme(TipitakaReadingTheme value) {
    if (value == _readingTheme) return;
    _readingTheme = value;
    _persist();
    notifyListeners();
  }

  set apparatusInline(bool value) {
    if (value == _apparatusInline) return;
    _apparatusInline = value;
    _persist();
    notifyListeners();
  }

  /// Bật tô màu độ khó từ Pāli + cho phép chạm từ để đánh giá ngay trong reader.
  set wordDifficultyEnabled(bool value) {
    if (value == _wordDifficultyEnabled) return;
    _wordDifficultyEnabled = value;
    _persist();
    notifyListeners();
  }

  /// Khi bật, từ đã đánh giá "Dễ" bị làm mờ để người học tập trung từ khó.
  set fadeKnownWords(bool value) {
    if (value == _fadeKnownWords) return;
    _fadeKnownWords = value;
    _persist();
    notifyListeners();
  }

  /// Ngôn ngữ phát âm độc lập hiển thị (TPI-LEARN-002 F4).
  set audioMode(TipitakaAudioMode value) {
    if (value == _audioMode) return;
    _audioMode = value;
    _persist();
    notifyListeners();
  }

  /// Số lượt đọc lại cả bài (TPI-LEARN-002 F5).
  set readAloudPasses(int value) {
    final clamped = value.clamp(minReadAloudPasses, maxReadAloudPasses).toInt();
    if (clamped == _readAloudPasses) return;
    _readAloudPasses = clamped;
    _persist();
    notifyListeners();
  }

  /// Khoảng nghỉ giữa các đoạn/lượt lặp, ms (TPI-LEARN-002 F5).
  set readAloudGapMs(int value) {
    final clamped = value.clamp(minReadAloudGapMs, maxReadAloudGapMs).toInt();
    if (clamped == _readAloudGapMs) return;
    _readAloudGapMs = clamped;
    _persist();
    notifyListeners();
  }

  /// Số lần đọc lại mỗi đoạn (TPI-LEARN-002 F5).
  set readAloudRepeats(int value) {
    final clamped = value.clamp(minReadAloudRepeats, maxReadAloudRepeats).toInt();
    if (clamped == _readAloudRepeats) return;
    _readAloudRepeats = clamped;
    _persist();
    notifyListeners();
  }

  /// Bật/tắt karaoke từng từ (TPI-LEARN-002 F6).
  set karaokeWordByWord(bool value) {
    if (value == _karaokeWordByWord) return;
    _karaokeWordByWord = value;
    _persist();
    notifyListeners();
  }

  /// Restores factory defaults (bilingual, Vietnamese, 100%, system theme).
  void reset() {
    _displayMode = TipitakaDisplayMode.bilingual;
    _primaryLanguage = 'vi';
    _englishSecondary = false;
    _fontScale = 1;
    _readingTheme = TipitakaReadingTheme.system;
    _apparatusInline = false;
    _wordDifficultyEnabled = false;
    _fadeKnownWords = false;
    _audioMode = TipitakaAudioMode.followDisplay;
    _readAloudPasses = 1;
    _readAloudGapMs = 500;
    _readAloudRepeats = 1;
    _karaokeWordByWord = false;
    _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    if (!_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kDisplayMode, _displayMode.index);
      await prefs.setString(_kPrimaryLanguage, _primaryLanguage);
      await prefs.setBool(_kEnglishSecondary, _englishSecondary);
      await prefs.setDouble(_kFontScale, _fontScale);
      await prefs.setInt(_kReadingTheme, _readingTheme.index);
      await prefs.setBool(_kApparatusInline, _apparatusInline);
      await prefs.setBool(_kWordDifficulty, _wordDifficultyEnabled);
      await prefs.setBool(_kFadeKnownWords, _fadeKnownWords);
      await prefs.setInt(_kAudioMode, _audioMode.index);
      await prefs.setInt(_kReadAloudPasses, _readAloudPasses);
      await prefs.setInt(_kReadAloudGapMs, _readAloudGapMs);
      await prefs.setInt(_kReadAloudRepeats, _readAloudRepeats);
      await prefs.setBool(_kKaraokeWordByWord, _karaokeWordByWord);
    } catch (_) {
      // Persistence failures must never break reading.
    }
  }
}
