// lib/providers/text_provider.dart
// Chỉ thêm các phần thay đổi - giữ nguyên toàn bộ code cũ

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';
import 'package:in4up_stt/models/stt_result.dart';

import '../services/text_load_gate.dart';
import '../features/grammar/models/grammar_category.dart';
import '../features/grammar/models/grammar_highlight_preset.dart';
import '../features/grammar/models/grammar_highlight_settings.dart';
import '../features/grammar/models/grammar_highlight_style.dart';
import '../features/grammar/models/grammar_palette.dart';
import '../features/grammar/services/grammar_preset_library_service.dart';
import '../features/grammar/services/grammar_settings_service.dart';
import '../features/writing/models/writing_source_request.dart';
import '../features/shadowing/services/phoneme_analyzer.dart';
import '../features/translation/text_provider_translation.dart';
import '../features/translation/translation_display_mode.dart';
import '../features/tts/tts_service.dart';
import '../features/ocr/ocr_study_document.dart';
import '../features/ocr/ocr_study_store.dart';
import '../models/color_mode.dart';
import '../models/ipa_color_visibility.dart';
import '../models/read_chrome_layout.dart';
import '../models/read_background.dart';
import '../models/ipa_display_mode.dart';
import '../models/sentence_structure_display_mode.dart';
import '../models/text_item.dart';
import '../models/text_segment.dart';
import '../models/vocab_context.dart';
import '../models/vocabulary_type.dart';
import '../models/word_analysis.dart';
import '../models/word_color_style.dart';
import '../screens/memory_mode/memory_provider.dart';
import '../services/ipa_stress_annotator.dart';
import '../services/ipa_styling.dart';
import '../services/line_ipa_service.dart';
import '../services/reader_display_settings.dart';
import '../services/storage_service.dart'; // ★ THÊM
import '../services/lrc_time_parser.dart';
import '../services/syntax_highlighter_service.dart';
import '../services/text_source_loader.dart';
import '../services/text_splitter_service.dart';
import 'vocabulary_bridge.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import '../core/theme/app_colors.dart';
enum TtsPlaybackOwner {
  none,
  allLines, // Play toàn bộ / song ngữ tuần tự
  preview, // Icon loa / swipe phát âm 1 dòng
  segment, // Segment playback
  vocabReview, // Đọc từ khó
}

enum TextSourceType {
  manual,
  localFile,
  cloud,
  generated,

  /// Ảnh → văn bản bằng OCR on-device (ML Kit Text Recognition v2).
  /// ADR-0009 · KANBAN OCR-001. `_currentTextPath` giữ đường dẫn ẢNH GỐC
  /// để còn "mở lại đúng nguồn" (rule vàng #3) — không phải file text.
  ///
  /// Enum này KHÔNG được persist ở đâu cả (chỉ là state runtime của
  /// TextProvider, reset trong `clearText()`), và codebase không có
  /// `switch` exhaustive nào trên nó → thêm giá trị là thay đổi an toàn.
  ocr,
}

class TextProvider extends ChangeNotifier with TranslationMixin {
  final TtsService _ttsService;
  final StorageService _storage = StorageService();
  Future<int> _startExclusiveTtsSession(
    TtsPlaybackOwner owner, {
    bool clearSegmentState = true,
  }) async {
    _ttsSessionId++;
    final sessionId = _ttsSessionId;

    // Dừng mọi âm thanh TTS cũ trước khi bắt đầu cái mới
    await _ttsService.stop();

    _ttsOwner = owner;
    _isSpeaking = owner == TtsPlaybackOwner.allLines;
    _isPlayingSegment =
        owner == TtsPlaybackOwner.segment ||
        owner == TtsPlaybackOwner.vocabReview;

    if (clearSegmentState &&
        owner != TtsPlaybackOwner.segment &&
        owner != TtsPlaybackOwner.vocabReview) {
      _currentPlayingSegment = null;
      _currentRepeatIndex = 0;
    }

    notifyListeners();
    return sessionId;
  }

  bool _isActiveSession(int sessionId, TtsPlaybackOwner owner) {
    return _ttsSessionId == sessionId && _ttsOwner == owner;
  }

  // Finishing speech ends the TTS state, not the user's reading position.
  void _finishTtsSession(int sessionId, TtsPlaybackOwner owner) {
    if (!_isActiveSession(sessionId, owner)) return;

    _ttsOwner = TtsPlaybackOwner.none;

    if (owner == TtsPlaybackOwner.allLines) {
      _isSpeaking = false;
    }
    // Đọc 1 dòng / 1 từ xong ⇒ bỏ highlight dòng đang đọc.
    _ttsSpokenLineIndex = -1;

    if (owner == TtsPlaybackOwner.segment ||
        owner == TtsPlaybackOwner.vocabReview) {
      _isPlayingSegment = false;
      _currentPlayingSegment = null;
      _currentRepeatIndex = 0;
    }

    notifyListeners();
  }

  // Invalidate speech-specific state while retaining `_currentLineIndex` as
  // the reading anchor for the next action and focus-mode rendering.
  Future<void> _stopAllTts() async {
    _ttsSessionId++; // invalidate mọi session cũ

    _ttsOwner = TtsPlaybackOwner.none;
    _isSpeaking = false;
    _isPlayingSegment = false;
    _currentPlayingSegment = null;
    _currentRepeatIndex = 0;
    _ttsSpokenLineIndex = -1;

    await _ttsService.stop();
    notifyListeners();
  }

  // ====================  TEXT DATA ====================
  TextDocument? _currentDocument;
  List<TextItem> _lines = [];
  int _currentLineIndex = -1;
  int? _focusCueLineIndex;
  int _focusCueVersion = 0;
  String? _selectedText;
  String _fullText = '';

  /// PSRC-237: toàn văn GỐC, giữ lại trong lúc đang đổi vai.
  String? _fullTextBeforeRoleSwap;
  String? _currentTextPath;
  TextSourceType _currentSourceType = TextSourceType.manual;
  String? _currentCloudId;
  String? _currentTextCategory;

  // ==================== WRITING HANDOFF ====================
  WritingSourceRequest? _writingSourceRequest;
  int _writingSourceVersion = 0;

  // ==================== WORD ANALYSIS ====================
  List<List<AnalyzedWord>> _analyzedLines = [];
  ColorMode _colorMode = ColorMode.difficulty;
  IpaDisplayMode _ipaDisplayMode = IpaDisplayMode.hidden;
  // READ-GRAM-001 P2 — nhãn cấu trúc câu (mặc định TẮT, owner chốt).
  SentenceStructureDisplayMode _sentenceStructureMode =
      SentenceStructureDisplayMode.hidden;
  bool _ipaColorByType = false; // READ-IPA-004: tô màu phoneme (default OFF)
  bool _ipaFadeKnown = false; // READ-IPA-004: mờ IPA từ đã thuộc (OFF)
  bool _phonemeEngineLoading = false;

  // READ-IPA-006: panel màu IPA tương tác.
  bool _ipaLegendVisible = false; // panel đang mở (default ẩn)
  IpaColorVisibility _ipaColorVisibility = IpaColorVisibility.all;

  // Cache vết nối âm + âm tiết nhấn theo content dòng (P2/P3).
  final Map<String, List<IpaLinkMark>> _linkMarkCache = {};
  final Map<String, IpaLineStress> _stressCache = {};
  GrammarHighlightSettings _grammarSettings =
      GrammarHighlightSettings.defaults();
  List<GrammarHighlightPreset> _availableGrammarPresets =
      GrammarHighlightPresets.defaults();

  // ==================== TEXT SEGMENTS ====================
  final List<TextSegment> _segments = [];
  SelectedTextInfo? _selectedTextInfo;

  // ==================== TTS SETTINGS ====================
  double _ttsSpeed = 1.0;
  double _ttsPitch = 1.0;
  String _ttsLanguage = 'auto';
  bool _isSpeaking = false;
  //TTS session management
  TtsPlaybackOwner _ttsOwner = TtsPlaybackOwner.none;
  int _ttsSessionId = 0;

  TtsPlaybackOwner get ttsOwner => _ttsOwner;
  bool get isPreviewSpeaking => _ttsOwner == TtsPlaybackOwner.preview;
  bool get isAnyTtsActive => _ttsOwner != TtsPlaybackOwner.none;
  // ==================== SEGMENT PLAYBACK ====================
  bool _isPlayingSegment = false;
  TextSegment? _currentPlayingSegment;
  int _currentRepeatIndex = 0;

  // ==================== DISPLAY SETTINGS ====================
  double _fontSize = 18.0;

  // Null means the reader predates this setting and keeps its old appearance.
  ReadBackground? _readBackground;
  ReadBackground? get readBackground => _readBackground;

  /// READ-FONT-001 / #15 — font của vùng đọc. `serif` (có chân) là mặc định;
  /// người dùng vẫn đổi sang `sans` bất cứ lúc nào.
  ReadFontFamily _readFontFamily = ReadFontFamily.serif;
  ReadFontFamily get readFontFamily => _readFontFamily;

  /// Gia đình font để truyền vào `TextStyle.fontFamily`; `null` = mặc định
  /// hệ thống. Dùng thẳng cái này ở mọi `TextStyle` của vùng đọc để chỉ có
  /// MỘT nguồn sự thật.
  String? get readFontFamilyName => _readFontFamily.fontFamily;

  /// AUDIT v1.30.1 (mục 4): giãn dòng của vùng đọc, chỉnh real-time bằng
  /// thanh kéo trong bảng cài đặt đọc. 1.6 = mặc định cũ (hard-code).
  double _readerLineHeight = 1.6;
  // bool _showTranslation = true; // REMOVED
  bool _showWordTypes = false;
  bool _showLineNumbers = true;
  bool _useAutoSplit = true; // Mặc định bật tách dòng thông minh
  // READ-ALIGN-001 (owner 2026-10-25): mặc định CĂN GIỮA. Trước đây mặc định
  // trái và lựa chọn còn KHÔNG được lưu (xem `_restoreFromStorage`), nên mở
  // app lại là mất. Nay: mặc định giữa + lưu bền theo phiên bản đọc.
  TextAlign _textAlign = TextAlign.center;
  String? _lastLoadError;

  // ==================== GETTERS ====================
  String? get lastLoadError => _lastLoadError;
  TextDocument? get currentDocument => _currentDocument;
  @override
  List<TextItem> get lines => _lines;
  int get currentLineIndex => _currentLineIndex;
  int? get focusCueLineIndex => _focusCueLineIndex;
  int get focusCueVersion => _focusCueVersion;
  String? get selectedText => _selectedText;
  String get fullText => _fullText;
  bool get hasLyrics => _lines.isNotEmpty;
  String? get currentTextPath => _currentTextPath;
  TextSourceType get currentSourceType => _currentSourceType;
  String? get currentCloudId => _currentCloudId;
  String? get currentTextCategory => _currentTextCategory;
  WritingSourceRequest? get writingSourceRequest => _writingSourceRequest;
  int get writingSourceVersion => _writingSourceVersion;
  bool get isCurrentTextFromCloud =>
      _currentSourceType == TextSourceType.cloud && _currentCloudId != null;
  List<int> _ocrPageByLine = const [];
  List<String>? _ocrPageTexts;

  String? contextSourceRefForLine(int lineIndex) {
    final ref = currentContextSourceRef;
    if (ref != null &&
        OcrStudyDocument.isManifest(ref) &&
        lineIndex >= 0 &&
        lineIndex < _ocrPageByLine.length) {
      return OcrStudyDocument.pageRef(ref, _ocrPageByLine[lineIndex]);
    }
    return ref;
  }

  String? get currentContextSourceRef {
    if (isCurrentTextFromCloud && _currentCloudId != null)
      return _currentCloudId;
    if (_currentTextPath != null && _currentTextPath!.trim().isNotEmpty) {
      return _currentTextPath;
    }
    return null;
  }

  String? get currentContextSourceRefType {
    if (isCurrentTextFromCloud && _currentCloudId != null) return 'cloudText';
    if (_currentTextPath != null && _currentTextPath!.trim().isNotEmpty) {
      // OCR: `localPath` là đường dẫn ẢNH, không phải file text. Khai
      // 'localText' sẽ khiến chỗ reopen gọi `loadTextFile(ảnh)` →
      // `readAsString()` trên JPEG throw → bấm "Mở lại" không ăn gì.
      // ADR-0009 · OCR-001: dùng refType riêng để reopen QUÉT LẠI ảnh.
      if (_currentSourceType == TextSourceType.ocr) {
        return OcrStudyDocument.isManifest(_currentTextPath!)
            ? 'ocrDocument'
            : 'ocrImage';
      }
      return 'localText';
    }
    return null;
  }

  List<List<AnalyzedWord>> get analyzedLines => _analyzedLines;
  ColorMode get colorMode => _colorMode;
  GrammarHighlightSettings get grammarSettings => _grammarSettings;
  List<GrammarHighlightPreset> get availableGrammarPresets =>
      List.unmodifiable(_availableGrammarPresets);
  GrammarPalette get activeGrammarPalette =>
      GrammarPalettes.byId(_grammarSettings.paletteId);
  GrammarHighlightPreset get activeGrammarPreset =>
      _findGrammarPresetById(_grammarSettings.activePresetId);
  List<TextSegment> get segments => List.unmodifiable(_segments);
  SelectedTextInfo? get selectedTextInfo => _selectedTextInfo;
  double get ttsSpeed => _ttsSpeed;
  double get ttsPitch => _ttsPitch;
  String get ttsLanguage => _ttsLanguage;
  String? get ttsError => _ttsService.error;
  bool get isSpeaking => _isSpeaking;

  /// Đang có phiên TTS nào chạy — **mọi loại**: đọc cả bài (allLines),
  /// đọc 1 dòng / đọc 1 từ (preview), đọc đoạn (segment).
  ///
  /// AUDIT-2026-10-20 (mục 6): `isSpeaking` chỉ TRUE khi đọc **cả bài**
  /// ⇒ nút "đọc dòng hiện tại" (owner = preview) **không bao giờ** báo
  /// "đang phát" và chạm lần 2 lại **phát tiếp** thay vì dừng. Getter này
  /// dùng cho TRẠNG THÁI HIỂN THỊ của nút.
  bool get isTtsActive => _ttsOwner != TtsPlaybackOwner.none;

  /// Dòng đang được **ĐỌC THỬ** (đọc 1 dòng / đọc 1 từ) — KHÁC với
  /// [_currentLineIndex] (con trỏ đọc, cố ý KHÔNG đổi khi preview để tab
  /// đếm câu / highlight không nhảy lung tung).
  ///
  /// AUDIT-2026-10-20 (mục 6): tầng dòng cần biết **dòng nào đang được đọc**
  /// để highlight — trước đây đọc 1 dòng thì KHÔNG dòng nào đổi màu ⇒ user
  /// thấy "có phát" mà không biết đang đọc ở đâu ("chưa thấy chỗ để cho dùng").
  int _ttsSpokenLineIndex = -1;

  /// Dòng đang được đọc (đọc cả bài hoặc đọc 1 dòng) — -1 = không có.
  int get ttsSpokenLineIndex => _ttsSpokenLineIndex;

  /// Dòng [index] có đang được đọc không (để tầng dòng highlight + icon).
  bool isLineBeingSpoken(int index) =>
      (isSpeaking && index == currentLineIndex) ||
      (index >= 0 && index == _ttsSpokenLineIndex);
  bool get isPlayingSegment => _isPlayingSegment;
  TextSegment? get currentPlayingSegment => _currentPlayingSegment;
  int get currentRepeatIndex => _currentRepeatIndex;
  double get fontSize => _fontSize;

  /// Giãn dòng vùng đọc (1.2 – 2.6). Dùng cho `TextStyle.height`.
  double get readerLineHeight => _readerLineHeight;
  bool get showTranslation =>
      translationDisplayMode != TranslationDisplayMode.hidden; // CHANGED
  bool get showWordTypes => _showWordTypes;
  bool get showLineNumbers => _showLineNumbers;
  bool get wordTapBoxes => ReaderDisplaySettings().wordTapBoxes;

  /// Bật/tắt "box từng từ" (tap để lưu) — persist qua ReaderDisplaySettings.
  Future<void> setWordTapBoxes(bool value) async {
    await ReaderDisplaySettings().setWordTapBoxes(value);
    notifyListeners();
  }

  /// READ-WORDSTYLE-001 — kiểu hiển thị từ: nền màu / chỉ màu chữ / gạch chân.
  /// Người dùng đọc lâu chọn "chỉ màu chữ" để không bị phân tâm bởi nền màu.
  WordColorStyle get wordColorStyle => ReaderDisplaySettings().wordColorStyle;

  Future<void> setWordColorStyle(WordColorStyle style) async {
    await ReaderDisplaySettings().setWordColorStyle(style);
    notifyListeners();
  }

  /// Hiện nhãn mức độ (POS / CEFR / độ khó) ngay dưới mỗi từ có màu.
  bool get showColorModeDetails => ReaderDisplaySettings().showColorModeDetails;

  Future<void> setShowColorModeDetails(bool value) async {
    await ReaderDisplaySettings().setShowColorModeDetails(value);
    notifyListeners();
  }

  bool get useAutoSplit => _useAutoSplit;
  TextAlign get textAlign => _textAlign;

  // ==================== CONSTRUCTOR ====================

  Listenable? _vocabularyNotifier;

  /// The TTS seam keeps playback lifecycle tests deterministic; production uses
  /// the shared service so all reader surfaces still serialize speech globally.
  TextProvider({@visibleForTesting TtsService? ttsService})
      : _ttsService = ttsService ?? TtsService() {
    VocabularyBridge.addReadyListener(_attachVocabularySignals);
    _restoreFromStorage();
    unawaited(_restoreGrammarPresetLibrary());
    unawaited(_restoreGrammarSettings());
  }

  void _attachVocabularySignals() {
    _vocabularyNotifier?.removeListener(_refreshVocabularySignals);
    _vocabularyNotifier = VocabularyBridge.notifier;
    _vocabularyNotifier?.addListener(_refreshVocabularySignals);
    _refreshVocabularySignals();
  }

  void _refreshVocabularySignals() {
    var changed = false;
    final refreshed = _analyzedLines.map((line) => line.map((word) {
      final next = SyntaxHighlighterService.refreshSavedSignals(word);
      if (next != word) changed = true;
      return next;
    }).toList()).toList();
    if (!changed) return;
    _analyzedLines = refreshed;
    notifyListeners();
  }

  // ★ THÊM: Restore settings
  void _restoreFromStorage() {
    if (!_storage.isInitialized) return;

    try {
      _fontSize = _storage.getFontSize();
      _readBackground = ReadBackground.fromStorage(_storage.getReadBackground());
      _readerLineHeight = _storage.getReaderLineHeight();
      _readFontFamily = ReadFontFamily.fromStorage(
        _storage.getReadFontFamily(),
      );
      restoreBlurTranslations();
      restoreMixed8020Inverse();
      restoreMixed8020Replace();

      // Đảm bảo tốc độ mặc định là 1.0 nếu chưa có cấu hình hoặc cấu hình cũ là 1.75
      final savedSpeed = _storage.getTtsSpeed();
      _ttsSpeed = (savedSpeed == 1.75 || savedSpeed == 0.0) ? 1.0 : savedSpeed;
      _ttsService.configure(speed: _ttsSpeed);

      restoreTranslationTargetLanguage(_storage.getTranslationTargetLanguage());

      if (_storage.getShowTranslation()) {
        setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
      } else {
        setTranslationDisplayMode(TranslationDisplayMode.hidden);
      }

      // Restore color mode
      final savedColorMode = _storage.getColorMode();
      _colorMode = ColorMode.values.firstWhere(
        (m) => m.name == savedColorMode,
        orElse: () => ColorMode.difficulty,
      );

      // Restore IPA display mode (READ-IPA-001) + options (READ-IPA-004)
      final savedIpaMode = _storage.getIpaDisplayMode();
      _ipaDisplayMode = IpaDisplayMode.values.firstWhere(
        (m) => m.name == savedIpaMode,
        orElse: () => IpaDisplayMode.hidden,
      );
      // READ-GRAM-001 P2 — nhãn cấu trúc câu. Mặc định `hidden`: owner đã chốt
      // nhãn cấp dòng OFF, bật bằng nút nhanh trên thanh công cụ đáy.
      final savedStructureMode = _storage.getSentenceStructureMode();
      _sentenceStructureMode =
          SentenceStructureDisplayMode.values.firstWhere(
        (m) => m.name == savedStructureMode,
        orElse: () => SentenceStructureDisplayMode.hidden,
      );
      _ipaColorByType = _storage.getIpaColorByType();
      _ipaFadeKnown = _storage.getIpaFadeKnown();
      // READ-IPA-006: khôi phục bảng màu + độ mở panel.
      _ipaColorVisibility = IpaColorVisibility.fromJsonString(
        _storage.getIpaColorVisibilityJson(),
      );
      _ipaLegendVisible = _storage.getIpaLegendVisible();
      if (_ipaDisplayMode != IpaDisplayMode.hidden || _ipaColorByType) {
        _ensurePhonemeEngine();
      }

      // Restore alignment (READ-ALIGN-001): lựa chọn căn lề phải sống qua lần
      // mở app sau. Chưa có lựa chọn đã lưu ⇒ mặc định GIỮA.
      _textAlign = _textAlignFromStored(_storage.getReadTextAlign());

      // Restore text segments
      final savedSegments = _storage.getAllTextSegments();
      _segments.addAll(savedSegments);

      // Restore saved words
      // (savedWords sẽ được load lazy khi cần)

      debugPrint(
        '✅ TextProvider restored: '
        'fontSize=$_fontSize, '
        'colorMode=${_colorMode.name}, '
        'segments=${_segments.length}',
      );
    } catch (e) {
      debugPrint('⚠️ Error restoring TextProvider: $e');
    }
  }

  GrammarHighlightPreset _findGrammarPresetById(String? presetId) {
    for (final preset in _availableGrammarPresets) {
      if (preset.id == presetId) return preset;
    }
    return GrammarHighlightPresets.byId(presetId);
  }

  Future<void> _restoreGrammarPresetLibrary() async {
    try {
      _availableGrammarPresets =
          await GrammarPresetLibraryService.loadAllPresets();
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error restoring grammar preset library: $e');
    }
  }

  Future<void> _refreshGrammarPresetLibrary() async {
    _availableGrammarPresets =
        await GrammarPresetLibraryService.loadAllPresets();
    notifyListeners();
  }

  Future<void> refreshGrammarPresetLibrary() {
    return _refreshGrammarPresetLibrary();
  }

  Future<void> _restoreGrammarSettings() async {
    try {
      _grammarSettings = await GrammarSettingsService.load();
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error restoring grammar settings: $e');
    }
  }

  Future<void> _saveGrammarSettings() async {
    try {
      await GrammarSettingsService.save(_grammarSettings);
    } catch (e) {
      debugPrint('⚠️ Error saving grammar settings: $e');
    }
  }

  Future<void> setGrammarSettings(GrammarHighlightSettings settings) async {
    _grammarSettings = settings;
    notifyListeners();
    await _saveGrammarSettings();
  }

  Future<void> setGrammarHighlightEnabled(bool enabled) {
    return setGrammarSettings(_grammarSettings.copyWith(enabled: enabled));
  }

  Future<void> applyGrammarPreset(String presetId) {
    final preset = _findGrammarPresetById(presetId);
    return setGrammarSettings(_grammarSettings.applyPreset(preset));
  }

  Future<void> restorePreviousGrammarPreset() {
    final preset = _findGrammarPresetById(
      _grammarSettings.lastNonCustomPresetId,
    );
    return setGrammarSettings(_grammarSettings.applyPreset(preset));
  }

  Future<GrammarHighlightPreset> saveCurrentGrammarPreset({
    required String name,
    String description = '',
  }) async {
    final saved = await GrammarPresetLibraryService.savePreset(
      name: name,
      description: description,
      settings: _grammarSettings,
    );
    await _refreshGrammarPresetLibrary();
    await setGrammarSettings(_grammarSettings.applyPreset(saved));
    return saved;
  }

  Future<void> setGrammarAdvancedControls(bool value) {
    return setGrammarSettings(
      _grammarSettings.copyWith(showAdvancedControls: value),
    );
  }

  Future<void> setGrammarPalette(String paletteId) {
    return setGrammarSettings(_grammarSettings.copyWith(paletteId: paletteId));
  }

  Future<void> setGrammarHighlightStyle(GrammarHighlightStyle style) {
    return setGrammarSettings(_grammarSettings.copyWith(highlightStyle: style));
  }

  Future<void> toggleGrammarCategory(GrammarCategory category) {
    final next = Set<GrammarCategory>.from(_grammarSettings.visibleCategories);
    if (next.contains(category)) {
      next.remove(category);
    } else {
      next.add(category);
    }
    return setGrammarSettings(
      _grammarSettings.copyWith(
        activePresetId: 'custom',
        visibleCategories: next,
      ),
    );
  }

  Future<void> showAllGrammarCategories() {
    return setGrammarSettings(
      _grammarSettings.copyWith(
        activePresetId: 'custom',
        visibleCategories: Set<GrammarCategory>.from(GrammarCategory.values),
      ),
    );
  }

  Future<void> setGrammarLegendVisible(bool visible) {
    return setGrammarSettings(_grammarSettings.copyWith(showLegend: visible));
  }

  Future<void> setGrammarLegendCollapsed(bool collapsed) {
    return setGrammarSettings(
      _grammarSettings.copyWith(legendCollapsed: collapsed),
    );
  }

  /// Mở một THẾ HỆ NẠP MỚI khi tài liệu bị THAY từ bất kỳ cửa vào nào.
  ///
  /// Vì sao cần: `loadTextFile()` có thể đang chờ isolate/IO (parse LRC, chia
  /// dòng, đọc file lớn). Nếu người dùng thay tài liệu bằng đường KHÁC
  /// (`loadFromString` từ Web/PDF/Cabin, `clearText`, STT, `loadFromLines`…)
  /// mà thế hệ không đổi thì lượt nạp cũ vẫn thấy token "còn hiện hành" và sẽ
  /// ghi đè tài liệu vừa thay (HUB nêu ở rà PR #422). Mọi cửa vào dưới đây
  /// đều gọi hàm này TRƯỚC khi chạm state.
  void _invalidateInFlightLoads() {
    _loadGate.begin();
  }

  // ==================== TEXT MANAGEMENT ====================

  void loadText(String content, {String? title}) {
    _invalidateInFlightLoads(); // thay tài liệu ⇒ huỷ lượt nạp đang chờ
    _writingSourceRequest = null;
    _parsePlainText(content, title: title);
    _setSourceMeta(sourceType: TextSourceType.manual);
  }

  void loadFromString(
    String content, {
    String? title,
    TextSourceType sourceType = TextSourceType.manual,
    String? localPath,
    String? cloudId,
    String? category,
    List<String>? ocrPages,
  }) {
    // Đường nạp từ Web/PDF/Cabin/OCR/cloud… cũng là "thay tài liệu" ⇒ phải
    // mở thế hệ mới, nếu không `loadTextFile()` đang chờ isolate sẽ ghi đè.
    _invalidateInFlightLoads();
    _writingSourceRequest = null;
    _parsePlainText(content, title: title, ocrPages: ocrPages);
    _setSourceMeta(
      sourceType: sourceType,
      localPath: localPath,
      cloudId: cloudId,
      category: category,
    );
  }

  /// Chuyển nội dung từ Web/PDF Reader thẳng sang một nhiệm vụ trong tab Viết.
  ///
  /// Reader chỉ chuẩn bị nguồn và ý định. Writing Studio vẫn cho phép người học
  /// đổi sang bất kỳ dạng bài nào sau khi quay lại.
  void loadWritingSource(
    String content, {
    required String title,
    required WritingTaskType task,
    required WritingSourceKind kind,
    required String sourceLabel,
    bool isExcerpt = false,
  }) {
    loadFromString(content, title: title, sourceType: TextSourceType.generated);
    _writingSourceRequest = WritingSourceRequest(
      task: task,
      kind: kind,
      sourceLabel: sourceLabel,
      isExcerpt: isExcerpt,
    );
    _writingSourceVersion++;
    notifyListeners();
  }

  /// Nạp file text (.txt, .md, .json, .docx, .lrc, .srt) vào pipeline Đọc.
  /// Trả về true nếu nạp được; false nếu file không tồn tại / không đọc
  /// được / .doc binary cũ (caller tự hiện thông báo từ [lastLoadError]).
  Future<bool> loadTextFile(String path, {String? title}) async {
    final revision = translationDocumentRevision;
    // PERF-001-D + rà PR #422: mỗi lượt nạp là một THẾ HỆ. Lượt cũ hoàn tất
    // sau lượt mới (do parse isolate chậm) phải bỏ, không được ghi đè tài liệu.
    // Bất biến: sau MỌI `await` trong hàm này (exists / đọc manifest OCR /
    // readAsBytes / parseLrc off-thread / split off-thread) đều kiểm
    // `_loadGate.isCurrent(loadToken)` TRƯỚC khi chạm state; và có thêm một
    // điểm chặn cuối ngay trước `_setSourceMeta`. Test: test/perf/
    // text_load_gate_test.dart (unit + source-scan đếm số điểm kiểm).
    final loadToken = _loadGate.begin();
    _lastLoadError = null;
    try {
      _writingSourceRequest = null;
      final file = File(path);
      if (!await file.exists()) {
        _lastLoadError = TextSourceLoader.openFailedHint;
        debugPrint('TextProvider.loadTextFile: File not found: $path');
        return false;
      }
      if (!_loadGate.isCurrent(loadToken)) return false; // await #1

      if (OcrStudyDocument.isManifest(path)) {
        final study = await OcrStudyStore.instance.load(path);
        // Đọc manifest có await ⇒ phải kiểm CẢ hai: thế hệ nạp và revision
        // tài liệu (người dùng có thể vừa dịch/mở tài liệu khác).
        if (!_loadGate.isCurrent(loadToken)) return false;
        if (translationDocumentRevision != revision) return false;
        loadFromString(
          study.content,
          title: study.title,
          sourceType: TextSourceType.ocr,
          localPath: path,
          ocrPages: study.pages.map((page) => page.text).toList(),
        );
        return true;
      }
      final bytes = await file.readAsBytes();
      // await #2: file lớn đọc chậm; lượt nạp mới có thể đã bắt đầu ⇒ bỏ
      // TRƯỚC khi parse để không ghi đè tài liệu của lượt mới.
      if (!_loadGate.isCurrent(loadToken)) return false;
      if (bytes.isEmpty) {
        _lastLoadError = TextSourceLoader.openFailedHint;
        debugPrint('TextProvider.loadTextFile: File empty: $path');
        return false;
      }

      final lower = path.toLowerCase();
      final lowerTitle = (title ?? '').toLowerCase();
      final docTitle = (title != null && title.trim().isNotEmpty)
          ? title.trim()
          : _extractFileName(path);

      // PSRC-207: kiểm tra chữ ký nhị phân OLE (.doc cũ / .docx đặt mật khẩu)
      // và ZIP (.docx) TRƯỚC khi dựa vào đuôi file — trên Android, FilePicker /
      // SAF hay trả đường dẫn tạm mất đuôi (.bin / msf_10023).
      if (TextSourceLoader.looksLikeOleDoc(bytes) ||
          (lower.endsWith('.doc') && !lower.endsWith('.docx'))) {
        _lastLoadError = TextSourceLoader.diagnoseOpenFailureBytes(
          bytes,
          path: path,
        );
        debugPrint('TextProvider.loadTextFile: OLE/legacy doc: $path');
        return false;
      }

      final isDocx =
          lower.endsWith('.docx') ||
          lowerTitle.endsWith('.docx') ||
          TextSourceLoader.looksLikeZip(bytes);

      if (isDocx) {
        final extracted = TextSourceLoader.docxToPlainText(bytes);
        if (extracted == null || extracted.trim().isEmpty) {
          _lastLoadError = TextSourceLoader.diagnoseOpenFailureBytes(
            bytes,
            path: path,
          );
          debugPrint(
            'TextProvider.loadTextFile: không trích được văn bản từ .docx: $path',
          );
          return false;
        }
        _parsePlainText(extracted, title: docTitle);
      } else if (lower.endsWith('.lrc') || lowerTitle.endsWith('.lrc')) {
        final rawLrc = TextSourceLoader.decodePlainTextBytes(bytes);
        // PERF-001-D: LRC dài (video >= 60 phút) đọc mốc thời gian NGOÀI luồng
        // UI khi vượt ngưỡng 64 KB; dưới ngưỡng đi đường đồng bộ y như trước
        // (cùng hàm, cùng kết quả — xem test/perf/).
        final parsedOffThread = await parseLrcContentOffThread(rawLrc);
        if (!_loadGate.isCurrent(loadToken)) return false; // lượt đã bị vượt
        _preParsedLrc = parsedOffThread;
        _preParsedLrcGen = loadToken;
        try {
          _parseLrc(rawLrc, title: docTitle);
        } finally {
          _preParsedLrc = null;
          _preParsedLrcGen = -1;
        }
      } else if (lower.endsWith('.srt') || lowerTitle.endsWith('.srt')) {
        _parseSrt(
          TextSourceLoader.decodePlainTextBytes(bytes),
          title: docTitle,
        );
      } else if (lower.endsWith('.md') ||
          lower.endsWith('.markdown') ||
          lowerTitle.endsWith('.md') ||
          lowerTitle.endsWith('.markdown')) {
        final plain = TextSourceLoader.markdownToPlainText(
          TextSourceLoader.decodePlainTextBytes(bytes),
        );
        if (plain.trim().isEmpty) {
          _lastLoadError = TextSourceLoader.openFailedHint;
          return false;
        }
        _parsePlainText(plain, title: docTitle);
      } else if (lower.endsWith('.json') || lowerTitle.endsWith('.json')) {
        final rawText = TextSourceLoader.decodePlainTextBytes(bytes);
        final extracted = TextSourceLoader.jsonToPlainText(rawText);
        final chosen = extracted.trim().isNotEmpty ? extracted : rawText;
        if (chosen.trim().isEmpty) {
          _lastLoadError = TextSourceLoader.openFailedHint;
          return false;
        }
        _parsePlainText(chosen, title: docTitle);
      } else {
        final plain = TextSourceLoader.decodePlainTextBytes(bytes);
        if (plain.trim().isEmpty) {
          _lastLoadError = TextSourceLoader.openFailedHint;
          return false;
        }
        // PERF-001-D: file văn bản lớn (> 64 KB) chia dòng trong isolate — UI
        // không khựng lúc mở. File nhỏ trả `null` ⇒ chia tại chỗ như cũ.
        final autoSplitAtStart = _useAutoSplit;
        final splitOffThread = await splitTextOffThreadIfLarge(
          plain,
          autoSplit: autoSplitAtStart,
        );
        if (!_loadGate.isCurrent(loadToken)) return false; // lượt đã bị vượt
        // Người dùng đổi cấu hình "tự tách dòng" trong lúc isolate đang chạy ⇒
        // bỏ kết quả cũ, để `_parsePlainText` chia tại chỗ theo cấu hình mới.
        final preSplit =
            autoSplitAtStart == _useAutoSplit ? splitOffThread : null;
        _parsePlainText(plain, title: docTitle, preSplitLines: preSplit);
      }

      // ★ ĐIỂM CHẶN CUỐI (single choke point): mọi nhánh parse (docx/lrc/srt/
      // md/json/văn bản) đều đi qua đây trước khi ghi metadata. Nhánh nào có
      // await đều đã tự kiểm sớm (xem các `// await #n`), đây là chốt cuối
      // chống trường hợp phát sinh await mới mà quên kiểm.
      if (!_loadGate.isCurrent(loadToken)) return false;
      _setSourceMeta(sourceType: TextSourceType.localFile, localPath: path);

      // ★ THÊM: Save last text path
      _storage.saveLastTextPath(path);

      // ★ REOPEN FIX: mở lại document cũ → paint lại translations từ cache
      //   (MD5 ổn định) — không dịch lại từ mạng như bài mới.
      unawaited(rehydrateTranslationsFromCache());
      if (_lines.isEmpty) {
        _lastLoadError = TextSourceLoader.openFailedHint;
        debugPrint(
          'TextProvider.loadTextFile: không trích được dòng chữ: $path',
        );
        return false;
      }
      return true;
    } catch (e) {
      _lastLoadError = TextSourceLoader.openFailedHint;
      debugPrint('TextProvider.loadTextFile error: $e');
      return false;
    }
  }

  void updateFullText(String newText) {
    // PSRC-238: vẫn là tài liệu đó ⇒ giữ ngôn ngữ nguồn người dùng đã chọn.
    reparseKeepingTranslationSource(
      () => _parsePlainText(newText, title: _currentDocument?.title),
    );
  }

  void _setSourceMeta({
    required TextSourceType sourceType,
    String? localPath,
    String? cloudId,
    String? category,
  }) {
    _currentSourceType = sourceType;
    _currentTextPath = localPath;
    _currentCloudId = cloudId;
    _currentTextCategory = category;
    // PSRC-238: mọi đường nạp tài liệu MỚI đều qua đây và giờ mới biết danh
    // tính của nó ⇒ dùng nguồn đã lưu cho tài liệu này (chưa lưu thì về «Tự
    // nhận diện»), TRƯỚC khi tô bản dịch từ cache / khôi phục «Đổi vai».
    if (restoreSavedTranslationSource()) notifyListeners();
  }

  void clearText() {
    // Xoá tài liệu cũng phải huỷ lượt nạp đang chờ (nếu không, file cũ
    // "sống lại" vài trăm ms sau khi người dùng đã xoá).
    _invalidateInFlightLoads();
    _dropRoleSwapForNewLines();
    _lines = [];
    _analyzedLines = [];
    _currentDocument = null;
    _currentLineIndex = -1;
    _focusCueLineIndex = null;
    _selectedText = null;
    _selectedTextInfo = null;
    _fullText = '';
    _segments.clear();
    _currentTextPath = null;
    _ocrPageByLine = const [];
    _ocrPageTexts = null;
    _currentCloudId = null;
    _currentTextCategory = null;
    _currentSourceType = TextSourceType.manual;
    _writingSourceRequest = null;
    // PSRC-238: không còn tài liệu ⇒ bỏ nguồn đã chọn của tài liệu vừa đóng.
    restoreSavedTranslationSource();
    notifyListeners();
  }

  void clearSelection() {
    _selectedText = null;
    _selectedTextInfo = null;
    notifyListeners();
  }

  void selectText(String text) {
    _selectedText = text;
    notifyListeners();
  }

  void setCurrentLine(int index) {
    if (index >= 0 && index < _lines.length) {
      _currentLineIndex = index;
      notifyListeners();
    }
  }

  void focusLineCue(
    int index, {
    Duration duration = const Duration(seconds: 2),
  }) {
    if (index < 0 || index >= _lines.length) return;
    _currentLineIndex = index;
    _focusCueLineIndex = index;
    _focusCueVersion++;
    final version = _focusCueVersion;
    notifyListeners();

    Future.delayed(duration, () {
      if (_focusCueVersion != version) return;
      if (_focusCueLineIndex == index) {
        _focusCueLineIndex = null;
        notifyListeners();
      }
    });
  }

  String _extractFileName(String path) {
    return path.split(Platform.pathSeparator).last;
  }

  void _parsePlainText(
    String content, {
    String? title,
    List<String>? ocrPages,
    List<String>? preSplitLines,
  }) {
    try {
      // Issue1 fix: reset translation state để tránh black screen khi AI doc -> Cloud doc
      try {
        resetTranslationForNewDocument();
      } catch (_) {}
      _fullTextBeforeRoleSwap = null;

      _fullText = content;

      _ocrPageTexts = ocrPages == null ? null : List.unmodifiable(ocrPages);
      _ocrPageByLine = [];
      List<String> lineStrings;
      if (ocrPages != null) {
        lineStrings = [];
        for (var page = 0; page < ocrPages.length; page++) {
          final parts = _useAutoSplit
              ? TextSplitterService.split(ocrPages[page], mode: SplitMode.smart)
              : ocrPages[page]
                    .split('\n')
                    .where((line) => line.trim().isNotEmpty)
                    .toList();
          lineStrings.addAll(parts);
          _ocrPageByLine.addAll(List.filled(parts.length, page));
        }
      } else if (preSplitLines != null) {
        // PERF-001-D: caller đã chia sẵn trong isolate (file lớn).
        lineStrings = preSplitLines;
      } else if (_useAutoSplit) {
        lineStrings = TextSplitterService.split(content, mode: SplitMode.smart);
      } else {
        lineStrings = content
            .split('\n')
            .where((l) => l.trim().isNotEmpty)
            .toList();
      }

      // Guard: nếu content rỗng hoặc chỉ whitespace, tránh black screen
      if (lineStrings.isEmpty) {
        _lines = [];
        _analyzedLines = [];
        _currentDocument = TextDocument(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: title ?? 'Untitled',
          lines: _lines,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _currentLineIndex = -1;
        _focusCueLineIndex = null;
        _selectedTextInfo = null;
        _selectedText = null;
        notifyListeners();
        return;
      }

      _lines = lineStrings.asMap().entries.map((entry) {
        return TextItem(id: 'line_${entry.key}', content: entry.value.trim());
      }).toList();

      // Guard analyzedLines với try-catch để không crash
      try {
        _analyzedLines = SyntaxHighlighterService.analyzeLines(
          _lines.map((l) => l.content).toList(),
        );
      } catch (e) {
        debugPrint(
          '⚠️ _parsePlainText analyzeLines error: $e — fallback empty',
        );
        _analyzedLines = List.generate(_lines.length, (_) => []);
      }

      _currentDocument = TextDocument(
        id: DateTime.now().millisecondsSinceEpoch
            .toString(), // luôn tạo id mới để tránh conflict AI->Cloud
        title: title ?? _currentDocument?.title ?? 'Untitled',
        lines: _lines,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      _currentLineIndex = -1;
      _focusCueLineIndex = null;
      _selectedTextInfo = null;
      _selectedText = null;
      notifyListeners();
    } catch (e, st) {
      debugPrint('❌ _parsePlainText fatal error: $e\n$st');
      // Fallback an toàn tránh black screen
      _lines = [];
      _analyzedLines = [];
      _currentDocument = null;
      _currentLineIndex = -1;
      _focusCueLineIndex = null;
      _selectedTextInfo = null;
      _selectedText = null;
      _fullText = '';
      notifyListeners();
    }
  }

  // ==================== PSRC-237 / ADR-0031 — ĐỔI VAI ====================

  /// Danh tính bền của tài liệu để lưu dấu đổi vai và (PSRC-238) ngôn ngữ
  /// nguồn người dùng đã chọn. Văn bản dán tay / sinh bởi AI không có danh
  /// tính ⇒ cả hai chỉ sống trong phiên.
  @override
  String? get roleSwapDocumentKey {
    final cloudId = _currentCloudId;
    if (isCurrentTextFromCloud && cloudId != null) return 'cloud:$cloudId';
    final path = _currentTextPath;
    if (_currentSourceType == TextSourceType.localFile &&
        path != null &&
        path.isNotEmpty) {
      return 'file:$path';
    }
    return null;
  }

  /// Các dòng sắp bị thay bằng nội dung khác ⇒ bỏ trạng thái đổi vai trong
  /// bộ nhớ (dấu đã lưu của tài liệu cũ được giữ).
  void _dropRoleSwapForNewLines() {
    // XLAT-CACHE-AUDIT-001: các đường này không qua
    // `resetTranslationForNewDocument` ⇒ lượt dịch cũ còn chạy sẽ ghi câu của
    // tài liệu trước vào dòng mới.
    abandonTranslationRun();
    dropRoleSwapState();
    _fullTextBeforeRoleSwap = null;
  }

  /// `content` của các dòng vừa đổi (bản dịch ⇄ bản gốc) ⇒ mọi thứ suy ra
  /// từ `content` phải dựng lại: toàn văn, phân tích từ loại, cache IPA.
  @override
  void onLineRolesSwapped() {
    final joined = _lines.map((line) => line.content).join('\n');
    if (rolesSwapped) {
      // Giữ nguyên toàn văn gốc (LRC/SRT còn cả mốc thời gian) để đổi lại
      // là trả đúng từng ký tự.
      _fullTextBeforeRoleSwap = _fullText;
      _fullText = joined;
    } else {
      _fullText = _fullTextBeforeRoleSwap ?? joined;
      _fullTextBeforeRoleSwap = null;
    }
    try {
      _analyzedLines = SyntaxHighlighterService.analyzeLines(
        _lines.map((line) => line.content).toList(),
      );
    } catch (e) {
      debugPrint('⚠️ onLineRolesSwapped analyzeLines error: $e');
      _analyzedLines = List.generate(_lines.length, (_) => []);
    }
    _selectedTextInfo = null;
    _selectedText = null;
    clearIpaMarkCaches();
  }

  /// Issue2: áp dụng translations đã lưu từ Cloud entry vào lines hiện tại
  void applySavedTranslations(
    List<String>? savedTranslations,
    String langCode,
  ) {
    if (savedTranslations == null || savedTranslations.isEmpty) return;
    if (_lines.isEmpty) return;
    // PSRC-237: đang đổi vai ⇒ dòng dịch đang giữ văn bản GỐC, không ghi đè.
    if (rolesSwapped) return;

    try {
      for (var i = 0; i < _lines.length && i < savedTranslations.length; i++) {
        final t = savedTranslations[i];
        if (t.trim().isNotEmpty) {
          _lines[i] = _lines[i].copyWith(
            translation: t.trim(),
            translationLanguageCode: langCode,
          );
        }
      }
      debugPrint(
        '✅ Applied ${savedTranslations.where((t) => t.trim().isNotEmpty).length} saved translations for $langCode',
      );
      notifyListeners();

      // Tự động hiện translation toolbar nếu có bản dịch
      if (translatedLineCount > 0 &&
          translationDisplayMode == TranslationDisplayMode.hidden) {
        setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
      }

      // PSRC-237: tài liệu này lần trước đọc ở dạng đổi vai ⇒ đổi vai lại.
      restoreSavedRoleSwap();
    } catch (e) {
      debugPrint('⚠️ applySavedTranslations error: $e');
    }
  }

  /// Issue2: lưu translations hiện tại vào Cloud nếu đang đọc file Cloud
  Future<void> saveCurrentTranslationsToCloud() async {
    if (!isCurrentTextFromCloud || _currentCloudId == null) return;
    if (_lines.isEmpty) return;
    // PSRC-237: đang đổi vai ⇒ dòng «dịch» là văn bản GỐC; không lưu nó
    // thành bản dịch của tài liệu.
    if (rolesSwapped) return;

    try {
      final targetLang = translationTargetLanguage.translationCode;
      final translationsList = _lines.map((l) => l.translation ?? '').toList();
      final hasAny = translationsList.any((t) => t.trim().isNotEmpty);
      if (!hasAny) return;

      // Lưu vào Hive local trước để nhanh
      final docId = _currentCloudId!;
      final storageKey = 'translations_${docId}_$targetLang';
      await _storage.saveSetting(storageKey, translationsList);

      // TODO: Đồng bộ lên Firestore (cần mở rộng TextLibraryService.updateTranslations)
      debugPrint(
        '💾 Saved translations locally for $docId lang=$targetLang count=${translationsList.where((t) => t.trim().isNotEmpty).length}',
      );
    } catch (e) {
      debugPrint('⚠️ saveCurrentTranslationsToCloud error: $e');
    }
  }

  // ★ THÊM: Phương thức để load kết quả từ STT
  void loadFromSttResult(SttResult result) {
    _invalidateInFlightLoads();
    _dropRoleSwapForNewLines();
    _writingSourceRequest = null;
    _fullText = result.fullText;
    _lines = result.segments.map((seg) {
      return TextItem(
        id: seg.uid,
        content: seg.text,
        startTime: seg.startDuration,
        endTime: seg.endDuration,
      );
    }).toList();

    _analyzedLines = SyntaxHighlighterService.analyzeLines(
      _lines.map((l) => l.content).toList(),
    );

    _currentDocument = TextDocument(
      id: result.audioFingerprint.isNotEmpty
          ? result.audioFingerprint
          : DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'STT Result',
      lines: _lines,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _currentLineIndex = -1;
    _selectedTextInfo = null;
    _selectedText = null;
    _setSourceMeta(sourceType: TextSourceType.generated);
    notifyListeners();
  }

  /// PERF-001-D — kết quả parse LRC do isolate trả về cho lần nạp KẾ TIẾP.
  ///
  /// Vì sao dùng field thay vì tham số: `_parseLrc(content, {title})` là chữ
  /// ký được test `psrc_237_role_swap_test.dart` ghim (mọi nơi thay toàn bộ
  /// dòng phải bỏ trạng thái «đổi vai») — đổi chữ ký là làm đỏ guard đó.
  List<LrcLine>? _preParsedLrc;

  /// Thế hệ của lượt đã tạo ra `_preParsedLrc` (PERF-001-D + rà PR #422).
  ///
  /// Chỉ dùng `_preParsedLrc` khi thế hệ này còn là lượt hiện hành — tránh
  /// trường hợp kết quả parse của file CŨ bị file MỚI tiêu thụ (hoặc ngược lại).
  int _preParsedLrcGen = -1;

  /// Cổng thế hệ cho các lượt `loadTextFile()` chạy đua nhau: lượt cũ hoàn
  /// tất sau lượt mới thì KHÔNG được commit nội dung của nó.
  final TextLoadGate _loadGate = TextLoadGate();

  void _parseLrc(String content, {String? title}) {
    _dropRoleSwapForNewLines();
    _fullText = content;
    _lines = [];
    // YT-LRC-LONG-001 (2026-10-28): việc đọc mốc thời gian đã tách sang hàm
    // THUẦN `parseLrcLine()` (`lib/services/lrc_time_parser.dart`) để:
    //   1. có máy bắt (test host VM) — trước đây lỗi nằm im trong provider;
    //   2. mọi nơi đọc LRC dùng CÙNG một luật.
    // Luật nới: phút 1–3 chữ số (`[125:03.45]` — video ≥ 60 phút), phần lẻ
    // 1–3 số, dấu `.` hoặc `,`, và cả dạng `hh:mm:ss.xx`.
    // PERF-001-D: dùng kết quả isolate nếu có — cùng hàm `parseLrcContent`,
    // cùng kết quả; null ⇒ parse tại chỗ như trước.
    // Rà PR #422: chỉ dùng kết quả isolate nếu nó thuộc LƯỢT HIỆN HÀNH.
    final preParsedGen = _preParsedLrcGen;
    final preParsed = preParsedGen == _loadGate.current ? _preParsedLrc : null;
    _preParsedLrc = null;
    _preParsedLrcGen = -1;
    for (final line in preParsed ?? parseLrcContent(content)) {
      _lines.add(
        TextItem(
          id: 'line_${_lines.length}',
          content: line.text,
          startTime: line.start,
        ),
      );
    }

    // PSRC-233: LRC SONG NGỮ có 2 dòng CÙNG một mốc thời gian (câu gốc +
    // bản dịch). Bản cũ gán `endTime = startTime` của dòng KẾ cho mọi dòng ⇒
    // dòng đầu của cặp có cửa sổ 0 giây (`start == end`) nên «đồng bộ tự
    // động» gần như không bao giờ khớp nó, còn dòng thứ hai (bản dịch) chiếm
    // trọn khoảng ⇒ highlight rơi vào câu không phát.
    // Nay: chỉ đặt `endTime` khi mốc kế THẬT SỰ lớn hơn; bằng nhau ⇒ để null
    // (cửa sổ mở, mọi consumer coi dòng là đang phát tới mốc kế).
    for (int i = 0; i < _lines.length - 1; i++) {
      final start = _lines[i].startTime;
      final nextStart = _lines[i + 1].startTime;
      if (start != null && nextStart != null && nextStart > start) {
        _lines[i] = _lines[i].copyWith(endTime: nextStart);
      }
    }

    _analyzedLines = SyntaxHighlighterService.analyzeLines(
      _lines.map((l) => l.content).toList(),
    );

    _currentDocument = TextDocument(
      id:
          _currentDocument?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: title ?? _currentDocument?.title ?? 'Untitled',
      lines: _lines,
      createdAt: _currentDocument?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _currentLineIndex = -1;
    _focusCueLineIndex = null;
    _selectedTextInfo = null;
    _selectedText = null;
    notifyListeners();
  }

  void _parseSrt(String content, {String? title}) {
    _dropRoleSwapForNewLines();
    _fullText = content;
    _lines = [];
    final blocks = content.split(RegExp(r'\r?\n\r?\n+'));
    final timeRegex = RegExp(
      r'(\d{2}):(\d{2}):(\d{2}),(\d{3})\s*-->\s*'
      r'(\d{2}):(\d{2}):(\d{2}),(\d{3})',
    );

    Duration parseTime(int h, int m, int s, int ms) =>
        Duration(hours: h, minutes: m, seconds: s, milliseconds: ms);

    for (int i = 0; i < blocks.length; i++) {
      final block = blocks[i].trim();
      if (block.isEmpty) continue;
      final linesBlock = block.split('\n');
      if (linesBlock.length < 2) continue;

      final timeMatch = timeRegex.firstMatch(linesBlock[1]);
      if (timeMatch == null) continue;

      final start = parseTime(
        int.parse(timeMatch.group(1)!),
        int.parse(timeMatch.group(2)!),
        int.parse(timeMatch.group(3)!),
        int.parse(timeMatch.group(4)!),
      );

      final end = parseTime(
        int.parse(timeMatch.group(5)!),
        int.parse(timeMatch.group(6)!),
        int.parse(timeMatch.group(7)!),
        int.parse(timeMatch.group(8)!),
      );

      final text = linesBlock.skip(2).join('\n').trim();
      if (text.isEmpty) continue;

      _lines.add(
        TextItem(
          id: 'line_${_lines.length}',
          content: text,
          startTime: start,
          endTime: end,
        ),
      );
    }

    _analyzedLines = SyntaxHighlighterService.analyzeLines(
      _lines.map((l) => l.content).toList(),
    );

    _currentDocument = TextDocument(
      id:
          _currentDocument?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: title ?? _currentDocument?.title ?? 'Untitled',
      lines: _lines,
      createdAt: _currentDocument?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _currentLineIndex = -1;
    _focusCueLineIndex = null;
    _selectedTextInfo = null;
    _selectedText = null;
    notifyListeners();
  }

  // ==================== COLOR MODE ====================

  void setColorMode(ColorMode mode) {
    _colorMode = mode;

    if (_lines.isNotEmpty) {
      _analyzedLines = SyntaxHighlighterService.analyzeLines(
        _lines.map((l) => l.content).toList(),
      );
    }

    // ★ THÊM: Persist
    _storage.saveColorMode(mode.name);

    notifyListeners();
  }

  void cycleColorMode() {
    final modes = ColorMode.values;
    final currentIndex = modes.indexOf(_colorMode);
    _colorMode = modes[(currentIndex + 1) % modes.length];

    if (_lines.isNotEmpty) {
      _analyzedLines = SyntaxHighlighterService.analyzeLines(
        _lines.map((l) => l.content).toList(),
      );
    }

    // ★ THÊM: Persist
    _storage.saveColorMode(_colorMode.name);

    notifyListeners();
  }

  // ============ SENTENCE STRUCTURE (READ-GRAM-001 P2) ============

  /// Chế độ hiển thị nhãn cấu trúc câu (mặc định `hidden`).
  SentenceStructureDisplayMode get sentenceStructureMode =>
      _sentenceStructureMode;

  /// Đặt chế độ + persist. Không làm gì nếu trùng chế độ hiện tại
  /// (tránh rebuild vô ích — cùng quy ước với [setIpaDisplayMode]).
  void setSentenceStructureMode(SentenceStructureDisplayMode mode) {
    if (_sentenceStructureMode == mode) return;
    _sentenceStructureMode = mode;
    _storage.saveSentenceStructureMode(mode.name);
    notifyListeners();
  }

  /// Cycle: Tắt → Dòng hiện tại → Toàn văn bản → Tắt …
  void cycleSentenceStructureMode() {
    setSentenceStructureMode(_sentenceStructureMode.next);
  }

  /// Dòng [lineIndex] có được vẽ nhãn không, theo chế độ hiện tại và
  /// dòng đang đọc [activeLineIndex]. Hàm thuần ⇒ test được không cần widget.
  bool shouldShowStructureFor(
    int lineIndex, {
    required int activeLineIndex,
  }) =>
      _sentenceStructureMode.showsLine(lineIndex, activeLineIndex);

  // ==================== IPA DISPLAY (READ-IPA-001) ====================

  IpaDisplayMode get ipaDisplayMode => _ipaDisplayMode;
  bool get ipaColorByType => _ipaColorByType;
  bool get ipaFadeKnown => _ipaFadeKnown;

  /// READ-IPA-006: panel màu IPA đang mở hay không.
  bool get ipaLegendVisible => _ipaLegendVisible;

  /// READ-IPA-006: trạng thái bật/tắt từng loại màu (default bật hết).
  IpaColorVisibility get ipaColorVisibility => _ipaColorVisibility;

  void setIpaLegendVisible(bool value) {
    if (_ipaLegendVisible == value) return;
    _ipaLegendVisible = value;
    // Persist để user "ẩn bảng thông tin" giữ nguyên qua các phiên.
    _storage.saveIpaLegendVisible(value);
    notifyListeners();
  }

  void setIpaColorVisible({
    bool? vowels,
    bool? consonants,
    bool? diphthongs,
    bool? stress,
    bool? linking,
    bool? stressWords,
  }) {
    final next = _ipaColorVisibility.copyWith(
      vowels: vowels,
      consonants: consonants,
      diphthongs: diphthongs,
      stress: stress,
      linking: linking,
      stressWords: stressWords,
    );
    if (next == _ipaColorVisibility) return;
    _ipaColorVisibility = next;
    _storage.saveIpaColorVisibility(next.toJson());
    notifyListeners();
  }

  void resetIpaColorVisibility() {
    if (_ipaColorVisibility == IpaColorVisibility.all) return;
    setIpaColorVisible(
      vowels: true,
      consonants: true,
      diphthongs: true,
      stress: true,
      linking: true,
      stressWords: true,
    );
  }

  /// READ-IPA-004: tô màu phoneme theo loại (vowel/consonant/diphthong).
  /// Bật khi IPA mode đang mở → ensure engine CMU (phoneme types).
  void setIpaColorByType(bool value) {
    if (_ipaColorByType == value) return;
    _ipaColorByType = value;
    _storage.saveIpaColorByType(value);
    if (value && _ipaDisplayMode != IpaDisplayMode.hidden) {
      _ensurePhonemeEngine();
    }
    notifyListeners();
  }

  /// READ-IPA-004: mờ IPA của từ đã MasteryZone.mastered.
  /// Không cần engine — chỉ đổi alpha lúc render (qua VocabularyBridge).
  void setIpaFadeKnown(bool value) {
    if (_ipaFadeKnown == value) return;
    _ipaFadeKnown = value;
    _storage.saveIpaFadeKnown(value);
    notifyListeners();
  }

  /// Chuyển IPA mode + persist. Khi bật (không phải hidden) ensure
  /// CMU Dict đã load — lần compute đầu có thể ra G2P (thấp chất lượng
  /// hơn), khi load xong cache được clear và các dòng compute lại.
  void setIpaDisplayMode(IpaDisplayMode mode) {
    if (_ipaDisplayMode == mode) return;
    _ipaDisplayMode = mode;

    _storage.saveIpaDisplayMode(mode.name);

    if (mode != IpaDisplayMode.hidden) {
      _ensurePhonemeEngine();
    }

    notifyListeners();
  }

  /// Cycle: Tắt → Dòng hiện tại → Toàn văn bản → Tắt …
  void cycleIpaDisplayMode() {
    setIpaDisplayMode(_ipaDisplayMode.next);
  }

  /// Dòng IPA cho [index] — null nếu index ngoài phạm vi.
  /// Việc ẩn/hiện theo mode (hidden / activeLine) do widget quyết định
  /// trước khi gọi (selector trong TextLineWidget).
  String? lineIpaFor(int index) {
    if (index < 0 || index >= _lines.length) return null;
    return LineIpaService.buildLineIpa(_lines[index].content);
  }

  /// Segments (surface + ipa + phonemes) cho [index] — READ-IPA-003.
  /// Dòng active dựng interlinear từ đây; view phẳng join bằng
  /// [LineIpaService.flatIpa]. Ẩn/hiện theo mode do widget quyết định.
  List<IpaSegment>? lineIpaSegmentsFor(int index) {
    if (index < 0 || index >= _lines.length) return null;
    return LineIpaService.buildLineIpaSegments(_lines[index].content);
  }

  /// READ-IPA-006 P2: vết nối âm C→V của dòng (length = segments.length).
  List<IpaLinkMark>? linkMarksFor(List<IpaSegment>? segments) {
    if (segments == null) return null;
    final key = _ipaSegmentsKey(segments);
    final cached = _linkMarkCache[key];
    if (cached != null) return cached;
    if (_linkMarkCache.length >= _ipaMarkCacheCap) _linkMarkCache.clear();
    return _linkMarkCache[key] = IpaStyling.detectLinkMarks(segments);
  }

  /// READ-IPA-006 P3: âm tiết nhấn chính của dòng.
  IpaLineStress? lineStressFor(List<IpaSegment>? segments) {
    if (segments == null) return null;
    final key = _ipaSegmentsKey(segments);
    final cached = _stressCache[key];
    if (cached != null) return cached;
    if (_stressCache.length >= _ipaMarkCacheCap) _stressCache.clear();
    return _stressCache[key] = IpaStressAnnotator.annotate(segments);
  }

  static const int _ipaMarkCacheCap = 600;

  /// Key cache theo surface + ipa + phonemes — khi CMU load (G2P→CMU) phoneme
  /// đổi ⇒ key đổi ⇒ cache cũ tự bị bỏ, không trả vết nhấn/nối âm lỗi thời.
  static String _ipaSegmentsKey(List<IpaSegment> segments) {
    final b = StringBuffer();
    for (final s in segments) {
      b
        ..write(s.surface)
        ..write('|')
        ..write(s.wordCore)
        ..write('|')
        ..write(s.ipa ?? '')
        ..write('|')
        ..write(s.phonemes.join(','))
        ..write('\u0001');
    }
    return b.toString();
  }

  /// Xóa cache P2/P3 khi nội dung thay đổi (gọi cùng clearCache của IPA).
  void clearIpaMarkCaches() {
    _linkMarkCache.clear();
    _stressCache.clear();
  }

  void _ensurePhonemeEngine() {
    if (PhonemeAnalyzer.isInitialized || _phonemeEngineLoading) return;
    _phonemeEngineLoading = true;
    // Fire-and-forget: không block UI; khi xong → clear cache + rebuild
    // để các dòng đã cache kết quả G2P được thay bằng CMU (chính xác).
    unawaited(
      PhonemeAnalyzer.initialize()
          .then((_) {
            _phonemeEngineLoading = false;
            LineIpaService.clearCache();
            clearIpaMarkCaches();
            notifyListeners();
          })
          .catchError((Object e) {
            _phonemeEngineLoading = false;
            debugPrint('⚠️ Phoneme engine init failed: $e');
          }),
    );
  }

  // ==================== TEXT SELECTION ====================

  void selectTextWithOffsets({
    required String text,
    required int startOffset,
    required int endOffset,
    required int lineIndex,
  }) {
    _selectedTextInfo = SelectedTextInfo(
      text: text,
      startOffset: startOffset,
      endOffset: endOffset,
      lineIndex: lineIndex,
    );
    _selectedText = text;
    notifyListeners();
  }

  int calculateGlobalOffset(int lineIndex, int localOffset) {
    int globalOffset = 0;
    for (int i = 0; i < lineIndex && i < _lines.length; i++) {
      globalOffset += _lines[i].content.length + 1;
    }
    return globalOffset + localOffset;
  }

  // ==================== TEXT LINE EDITING ====================

  /// Sửa nội dung + bản dịch của 1 dòng
  void editLine({
    required int index,
    required String content,
    String? translation,
  }) {
    if (index < 0 || index >= _lines.length) return;

    _lines[index] = _lines[index].copyWith(
      content: content.trim(),
      translation: (translation == null || translation.trim().isEmpty)
          ? null
          : translation.trim(),
      translationLanguageCode: translation == null || translation.trim().isEmpty
          ? null
          : translationTargetLanguage.translationCode,
      clearTranslation: translation == null || translation.trim().isEmpty,
      clearSourceLanguage: true,
    );

    // Re-analyze từ loại
    final analyzed = SyntaxHighlighterService.analyzeLine(content);
    if (index < _analyzedLines.length) {
      _analyzedLines[index] = analyzed;
    } else {
      while (_analyzedLines.length <= index) {
        _analyzedLines.add([]);
      }
      _analyzedLines[index] = analyzed;
    }

    notifyListeners();
    debugPrint('✏️ editLine($index): "$content"');
  }

  /// Xoá 1 dòng
  void deleteLine(int index) {
    if (index < 0 || index >= _lines.length) return;

    _lines.removeAt(index);
    if (index < _analyzedLines.length) _analyzedLines.removeAt(index);

    if (_currentLineIndex >= _lines.length) {
      _currentLineIndex = _lines.length - 1;
    }
    if (_currentLineIndex == index) _currentLineIndex = -1;

    notifyListeners();
    debugPrint('🗑️ deleteLine($index)');
  }

  /// Tách 1 dòng thành nhiều dòng (khi user nhấn Enter trong LineEditSheet)
  void splitLine({
    required int index,
    required List<String> contentLines,
    List<String> translationLines = const [],
  }) {
    if (index < 0 || index >= _lines.length) return;
    if (contentLines.isEmpty) {
      deleteLine(index);
      return;
    }

    final original = _lines[index];

    final newItems = contentLines.asMap().entries.map((e) {
      final i = e.key;
      final text = e.value.trim();
      final trans = i < translationLines.length
          ? (translationLines[i].trim().isEmpty
                ? null
                : translationLines[i].trim())
          : null;
      return TextItem(
        id: '${original.id}_s$i',
        content: text,
        translation: trans,
        sourceLanguageCode: original.sourceLanguageCode,
        translationLanguageCode: trans == null
            ? null
            : original.translationLanguageCode ??
                  translationTargetLanguage.translationCode,
        startTime: i == 0 ? original.startTime : null,
        endTime: i == 0 ? original.endTime : null,
      );
    }).toList();

    final newAnalyzed = contentLines
        .map((c) => SyntaxHighlighterService.analyzeLine(c))
        .toList();

    _lines
      ..removeAt(index)
      ..insertAll(index, newItems);

    if (index < _analyzedLines.length) {
      _analyzedLines.removeAt(index);
    } else {
      while (_analyzedLines.length <= index) {
        _analyzedLines.add([]);
      }
    }
    _analyzedLines.insertAll(index, newAnalyzed);

    if (_currentLineIndex >= index) _currentLineIndex = index;

    notifyListeners();
    debugPrint('✂️ splitLine($index) → ${contentLines.length} lines');
  }

  // ==================== SEGMENT MANAGEMENT ====================

  TextSegment? createSegmentFromSelection({
    TextSegmentDifficulty difficulty = TextSegmentDifficulty.medium,
    TextSegmentType type = TextSegmentType.phrase,
    int? repeatCountOverride,
    double? ttsSpeedOverride,
    String? note,
    String? translation,
    List<String> tags = const [],
  }) {
    if (_selectedTextInfo == null) return null;

    final info = _selectedTextInfo!;

    final repeatCount =
        repeatCountOverride ??
        (difficulty == TextSegmentDifficulty.hard
            ? 5
            : difficulty == TextSegmentDifficulty.medium
            ? 3
            : 1);

    final speed =
        ttsSpeedOverride ??
        (difficulty == TextSegmentDifficulty.hard
            ? 0.7
            : difficulty == TextSegmentDifficulty.medium
            ? 0.85
            : 1.0);

    final segment = TextSegment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: info.text,
      startOffset: info.startOffset,
      endOffset: info.endOffset,
      difficulty: difficulty,
      type: type,
      repeatCount: repeatCount,
      ttsSpeed: speed,
      note: note,
      translation: translation,
      tags: tags,
    );

    _segments.add(segment);
    _selectedTextInfo = null;
    _selectedText = null;

    // ★ THÊM: Persist
    _storage.saveTextSegment(segment);

    notifyListeners();
    return segment;
  }

  void deleteSegment(String id) {
    _segments.removeWhere((s) => s.id == id);

    // ★ THÊM: Persist
    _storage.deleteTextSegment(id);

    notifyListeners();
  }

  void updateSegment(TextSegment updated) {
    final index = _segments.indexWhere((s) => s.id == updated.id);
    if (index >= 0) {
      _segments[index] = updated;

      // ★ THÊM: Persist
      _storage.saveTextSegment(updated);

      notifyListeners();
    }
  }

  List<TextSegment> getSegmentsByDifficulty(TextSegmentDifficulty difficulty) {
    return _segments.where((s) => s.difficulty == difficulty).toList();
  }

  List<TextSegment> getSegmentsForReview() {
    return _segments.where((s) => s.needsReview).toList();
  }

  List<TextSegment> getSegmentsByType(TextSegmentType type) {
    return _segments.where((s) => s.type == type).toList();
  }

  void addTextSegment(TextSegment segment) {
    _segments.add(segment);
    notifyListeners();
  }

  // ==================== TTS FUNCTIONS ====================

  Future<void> _speakReadText(String text, {String? language}) =>
      _ttsService.speak(
        text,
        reader: TtsReader.read,
        language: language ?? _ttsLanguage,
        matchVoiceLanguage: true,
      );

  Future<void> speakSelected() async {
    if (_selectedText == null || _selectedText!.trim().isEmpty) return;
    await speak(_selectedText!);
  }

  Future<void> speakAllLines({int startIndex = 0}) async {
    if (_lines.isEmpty) return;

    final sessionId = await _startExclusiveTtsSession(
      TtsPlaybackOwner.allLines,
    );

    for (int i = startIndex; i < _lines.length; i++) {
      if (!_isActiveSession(sessionId, TtsPlaybackOwner.allLines)) break;

      _currentLineIndex = i;
      notifyListeners();

      await _speakReadText(_lines[i].content);

      // Nếu user vừa bấm icon loa / swipe preview thì session này bị vô hiệu hóa
      if (!_isActiveSession(sessionId, TtsPlaybackOwner.allLines)) break;
    }

    _finishTtsSession(sessionId, TtsPlaybackOwner.allLines);
  }

  Future<void> speakCurrentLine() async {
    if (_lines.isEmpty) return;

    final index = (_currentLineIndex >= 0 && _currentLineIndex < _lines.length)
        ? _currentLineIndex
        : 0;

    // truyền index ⇒ dòng đang đọc được HIGHLIGHT (mục 6)
    await speak(_lines[index].content, lineIndex: index);
  }

  /// Đọc một đoạn text bằng TTS.
  ///
  /// [lineIndex] (tuỳ chọn) = dòng đang đọc, để tầng dòng highlight — dùng
  /// cho "đọc dòng hiện tại" và đọc 1 từ từ pop nhỏ.
  Future<void> speak(String text, {int? lineIndex, String? language}) async {
    if (text.trim().isEmpty) return;

    final sessionId = await _startExclusiveTtsSession(TtsPlaybackOwner.preview);

    // QUAN TRỌNG:
    // preview KHÔNG thay _currentLineIndex
    // để tab đếm câu / highlight không bị nhảy lung tung
    _ttsSpokenLineIndex = lineIndex ?? -1;
    notifyListeners();

    await _speakReadText(text, language: language);

    _finishTtsSession(sessionId, TtsPlaybackOwner.preview);
  }

  Future<void> stopSpeaking() async {
    // Stop the voice without clearing the reader's current line. The selected
    // line remains the reading anchor (and focus-mode line) after stop.
    await _stopAllTts();
  }

  Future<void> setTtsSpeed(double speed) async {
    _ttsSpeed = speed.clamp(0.25, 2.0);
    _ttsService.configure(speed: _ttsSpeed);
    _storage.saveTtsSpeed(_ttsSpeed);
    notifyListeners();
  }

  Future<void> setTtsPitch(double pitch) async {
    _ttsPitch = pitch.clamp(0.5, 2.0);
    _ttsService.configure(pitch: _ttsPitch);
    notifyListeners();
  }

  Future<void> setTtsLanguage(String language) async {
    _ttsLanguage = language;
    notifyListeners();
  }

  // ==================== SEGMENT TTS ====================

  Future<void> speakSegment(TextSegment segment) async {
    final sessionId = await _startExclusiveTtsSession(TtsPlaybackOwner.segment);

    _currentPlayingSegment = segment;
    _currentRepeatIndex = 0;
    notifyListeners();

    final originalSpeed = _ttsSpeed;
    _ttsService.configure(speed: segment.ttsSpeed);

    for (int i = 0; i < segment.repeatCount; i++) {
      if (!_isActiveSession(sessionId, TtsPlaybackOwner.segment)) break;

      _currentRepeatIndex = i + 1;
      notifyListeners();

      await _speakReadText(segment.content);

      if (!_isActiveSession(sessionId, TtsPlaybackOwner.segment)) break;

      await Future.delayed(
        Duration(
          milliseconds: segment.difficulty == TextSegmentDifficulty.hard
              ? 1500
              : 800,
        ),
      );
    }

    _ttsService.configure(speed: originalSpeed);

    if (_isActiveSession(sessionId, TtsPlaybackOwner.segment)) {
      final updated = segment.copyWith(
        lastPracticed: DateTime.now(),
        practiceCount: segment.practiceCount + 1,
        masteryLevel: _calculateNewMastery(segment),
      );
      updateSegment(updated);
    }

    _finishTtsSession(sessionId, TtsPlaybackOwner.segment);
  }

  Future<void> stopSegmentPlayback() async {
    await _stopAllTts();
  }

  double _calculateNewMastery(TextSegment segment) {
    final increment = 0.1 / (segment.difficulty.index + 1);
    return (segment.masteryLevel + increment).clamp(0.0, 1.0);
  }

  Future<void> startReviewSession() async {
    final toReview = getSegmentsForReview();
    _isPlayingSegment = true;
    notifyListeners();

    for (final segment in toReview) {
      if (!_isPlayingSegment) break;
      await speakSegment(segment);
      if (_isPlayingSegment) {
        await Future.delayed(const Duration(seconds: 1));
      }
    }

    _isPlayingSegment = false;
    notifyListeners();
  }

  // ==================== WORD DIFFICULTY ====================

  void markWordDifficulty(
    int lineIndex,
    int wordIndex,
    DifficultyLevel difficulty,
  ) {
    if (lineIndex < 0 || lineIndex >= _analyzedLines.length) return;
    if (wordIndex < 0 || wordIndex >= _analyzedLines[lineIndex].length) return;

    final target = _analyzedLines[lineIndex][wordIndex];
    // Khoá chuẩn hoá dùng chung (in4up_core) — khớp đường hydrate
    // `SyntaxHighlighterService.cleanToken`, khác bản cũ `[^\w']` (ASCII)
    // đã làm màu mất sau restart với từ có dấu.
    final normalized = normalizeVocabKey(target.word);
    if (normalized.isEmpty) return;

    for (int i = 0; i < _analyzedLines.length; i++) {
      for (int j = 0; j < _analyzedLines[i].length; j++) {
        final current = _analyzedLines[i][j];
        final currentNormalized = normalizeVocabKey(current.word);
        if (currentNormalized == normalized) {
          _analyzedLines[i][j] = current.copyWith(userDifficulty: difficulty);
        }
      }
    }

    final lineText = (lineIndex >= 0 && lineIndex < _lines.length)
        ? _lines[lineIndex].content
        : normalized;
    final selectedInfo = _selectedTextInfo;
    final selectedNormalized = selectedInfo == null
        ? ''
        : normalizeVocabKey(selectedInfo.text);
    final useSelectionAnchor =
        selectedInfo != null &&
        selectedInfo.lineIndex == lineIndex &&
        selectedNormalized == normalized;

    VocabularyBridge.upsertDifficulty(
      text: normalized,
      difficulty: difficulty,
      meaning: target.meaning ?? '',
      phonetic: target.phonetic,
      // Phân loại theo chữ GỐC (khoá chuẩn hoá đã bỏ khoảng trắng).
      forceType: target.word.trim().contains(' ')
          ? VocabularyType.phrase
          : VocabularyType.word,
      context: VocabContext.fromStory(
        storyTitle: _currentDocument?.title ?? 'Read Mode',
        lineIndex: lineIndex,
        surroundingText: lineText,
        sourceRef: contextSourceRefForLine(lineIndex),
        sourceRefType: currentContextSourceRefType,
        anchorText: target.word,
        textStartOffset: useSelectionAnchor ? selectedInfo.startOffset : null,
        textEndOffset: useSelectionAnchor ? selectedInfo.endOffset : null,
      ),
      topic: _currentTextCategory,
    );

    notifyListeners();
  }

  Future<void> speakDifficultWordsFirst() async {
    final difficultWords = <AnalyzedWord>[];
    for (final line in _analyzedLines) {
      for (final word in line) {
        if (word.userDifficulty != null) {
          difficultWords.add(word);
        }
      }
    }

    if (difficultWords.isEmpty) return;

    difficultWords.sort((a, b) {
      final aLevel = a.userDifficulty?.index ?? 0;
      final bLevel = b.userDifficulty?.index ?? 0;
      return bLevel.compareTo(aLevel);
    });

    final sessionId = await _startExclusiveTtsSession(
      TtsPlaybackOwner.vocabReview,
    );

    for (final word in difficultWords) {
      if (!_isActiveSession(sessionId, TtsPlaybackOwner.vocabReview)) break;

      final repeatCount = word.userDifficulty?.repeatCount ?? 1;
      final speed = word.userDifficulty?.ttsSpeed ?? 1.0;

      await setTtsSpeed(speed);

      for (int i = 0; i < repeatCount; i++) {
        if (!_isActiveSession(sessionId, TtsPlaybackOwner.vocabReview)) break;

        await _speakReadText(word.word);

        if (i < repeatCount - 1) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }

      await Future.delayed(const Duration(milliseconds: 800));
    }

    await setTtsSpeed(1.0);
    _finishTtsSession(sessionId, TtsPlaybackOwner.vocabReview);
  }

  // ==================== STATISTICS ====================

  Map<String, dynamic> getSegmentStats() {
    final easy = getSegmentsByDifficulty(TextSegmentDifficulty.easy).length;
    final medium = getSegmentsByDifficulty(TextSegmentDifficulty.medium).length;
    final hard = getSegmentsByDifficulty(TextSegmentDifficulty.hard).length;
    final needsReview = getSegmentsForReview().length;

    double avgMastery = 0.0;
    if (_segments.isNotEmpty) {
      avgMastery =
          _segments.map((s) => s.masteryLevel).reduce((a, b) => a + b) /
          _segments.length;
    }

    return {
      'total': _segments.length,
      'easy': easy,
      'medium': medium,
      'hard': hard,
      'needsReview': needsReview,
      'averageMastery': avgMastery,
    };
  }

  Map<CEFRLevel, int> getCEFRStats() {
    final stats = <CEFRLevel, int>{};
    for (final level in CEFRLevel.values) {
      stats[level] = 0;
    }
    for (final line in _analyzedLines) {
      for (final word in line) {
        stats[word.cefrLevel] = (stats[word.cefrLevel] ?? 0) + 1;
      }
    }
    return stats;
  }

  Map<WordType, int> getWordTypeStats() {
    final stats = <WordType, int>{};
    for (final type in WordType.values) {
      stats[type] = 0;
    }
    for (final line in _analyzedLines) {
      for (final word in line) {
        stats[word.wordType] = (stats[word.wordType] ?? 0) + 1;
      }
    }
    return stats;
  }

  // ==================== DISPLAY SETTINGS ====================

  void setFontSize(double size) {
    _fontSize = size.clamp(12.0, 32.0);

    // ★ THÊM: Persist
    _storage.saveFontSize(_fontSize);

    notifyListeners();
  }

  /// Stores the reader's choice separately from the Tipiṭaka reader.
  void setReadBackground(ReadBackground? background) {
    if (_readBackground == background) return;
    _readBackground = background;
    unawaited(_storage.saveReadBackground(background?.name));
    notifyListeners();
  }

  /// READ-FONT-001 — đổi font vùng đọc, thấy ngay (không await ghi đĩa).
  void setReadFontFamily(ReadFontFamily family) {
    if (_readFontFamily == family) return;
    _readFontFamily = family;
    unawaited(_storage.saveReadFontFamily(family.storageValue));
    notifyListeners();
  }

  /// AUDIT v1.30.1 (mục 4) — đổi giãn dòng phải thấy NGAY: chỉ gán + notify
  /// (không await ghi đĩa) để slider mượt; việc lưu chạy nền.
  void setReaderLineHeight(double height) {
    final next = height.clamp(1.2, 2.6);
    if (next == _readerLineHeight) return;
    _readerLineHeight = next;
    notifyListeners();
    unawaited(_storage.saveReaderLineHeight(next));
  }

  void toggleTranslation() {
    // Bridge to mixin: toggle between hidden and stacked
    if (translationDisplayMode == TranslationDisplayMode.hidden) {
      setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
    } else {
      setTranslationDisplayMode(TranslationDisplayMode.hidden);
    }
    _storage.saveShowTranslation(showTranslation);
    notifyListeners();
  }

  void toggleLineNumbers() {
    _showLineNumbers = !_showLineNumbers;
    notifyListeners();
  }

  void setTextAlign(TextAlign align) {
    _textAlign = align;
    // READ-ALIGN-001: lưu lựa chọn (trước đây bị "tạm thời bỏ qua" ⇒ mở lại
    // app là về mặc định).
    unawaited(
      _storage.saveReadTextAlign(
        align == TextAlign.center
            ? StorageService.readTextAlignCenter
            : StorageService.readTextAlignLeft,
      ),
    );
    notifyListeners();
  }

  /// Đổi chuỗi đã lưu → [TextAlign]; giá trị lạ/rỗng ⇒ mặc định GIỮA.
  static TextAlign _textAlignFromStored(String value) =>
      value == StorageService.readTextAlignLeft
      ? TextAlign.left
      : TextAlign.center;

  void toggleAutoSplit(bool value) {
    _useAutoSplit = value;
    // PSRC-238: tách dòng lại không đổi tài liệu ⇒ giữ nguồn đã chọn.
    reparseKeepingTranslationSource(
      () => _parsePlainText(
        _fullText,
        title: _currentDocument?.title,
        ocrPages: _ocrPageTexts,
      ),
    );
  }

  void toggleWordTypes() {
    _showWordTypes = !_showWordTypes;
    notifyListeners();
  }

  // ==================== LEGACY ====================

  void markLineDifficulty(int lineIndex, DifficultyMark difficulty) {
    if (lineIndex >= 0 && lineIndex < _lines.length) {
      final line = _lines[lineIndex];
      final words = line.content.split(' ').map((word) {
        return WordItem(word: word, difficulty: difficulty);
      }).toList();
      _lines[lineIndex] = line.copyWith(words: words);
      notifyListeners();
    }
  }

  void markSelectedDifficulty(DifficultyMark difficulty) {
    if (_selectedText == null) return;
    notifyListeners();
  }

  // ==================== SYNC WITH AUDIO ====================

  void syncWithAudioPosition(Duration position) {
    for (int i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      if (line.startTime != null && line.endTime != null) {
        if (position >= line.startTime! && position <= line.endTime!) {
          if (_currentLineIndex != i) {
            _currentLineIndex = i;
            notifyListeners();
          }
          break;
        }
      }
    }
  }

  // ==================== ANALYZED LINES ====================

  void setAnalyzedLines(List<List<AnalyzedWord>> lines) {
    _analyzedLines = lines;
    notifyListeners();
  }

  void updateAnalyzedLines(List<List<AnalyzedWord>> analyzed) {
    setAnalyzedLines(analyzed);
  }

  // ==================== SEGMENT EXTENSIONS ====================

  void addSegment({
    required String name,
    required String content,
    required int startLine,
    required int endLine,
    Color color = AppColors.jade,
    String? note,
    String? ipa,
    String? translation,
  }) {
    final segment = TextSegment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      content: content,
      startLine: startLine,
      endLine: endLine,
      color: color,
      note: note,
      ipa: ipa,
      translation: translation,
    );
    _segments.add(segment);

    // ★ THÊM: Persist
    _storage.saveTextSegment(segment);

    notifyListeners();
  }

  // ==================== VOCABULARY ====================

  final List<AnalyzedWord> _savedWords = [];
  List<AnalyzedWord> get savedWords => List.unmodifiable(_savedWords);

  /// Lưu từ vựng (Đồng bộ logic với PDF Reader)
  void saveWord(
    AnalyzedWord word, {
    String? customMeaning,
    String? customNote,
  }) {
    final existingIndex = _savedWords.indexWhere((w) => w.word == word.word);
    final updatedWord = word.copyWith(meaning: customMeaning ?? word.meaning);

    if (existingIndex >= 0) {
      _savedWords[existingIndex] = updatedWord;
    } else {
      _savedWords.add(updatedWord);
    }

    // Lưu local storage cho tab Đọc
    _storage.saveWord(word.word, {
      'word': updatedWord.word,
      'meaning': updatedWord.meaning,
      'phonetic': word.phonetic,
      'example': word.example,
      'savedAt': DateTime.now().toIso8601String(),
    });

    // ★ THÊM: Đồng bộ sang hệ thống chung
    Future.microtask(() {
      VocabularyBridge.addFromAnalyzed(
        word: updatedWord.word,
        meaning: updatedWord.meaning,
        phonetic: word.phonetic,
        example: word.example,
        wordTypeName: updatedWord.wordType.name,
        cefrLevelName: updatedWord.cefrLevel.name,
        sourceFile: _currentTextPath?.split('/').last ?? 'Text',
      );
    });

    // ★ SỬA LẠI ĐOẠN NÀY:
    // Bọc trong Future.microtask để tránh xung đột luồng (Race Condition) và Stack Overflow
    Future.microtask(() {
      try {
        debugPrint('🔄 Đang gửi từ "${word.word}" sang Vườn Nhớ...');
        MemoryProvider.addWord(
          word: updatedWord.word,
          meaning: updatedWord.meaning,
          phonetic: word.phonetic,
          example: word.example,
          wordType: updatedWord.wordType.name,
          cefrLevel: updatedWord.cefrLevel.name,
          sourceFile: _currentTextPath?.split('/').last ?? 'Read Mode',
        );
        debugPrint('✅ Đã gửi xong!');
      } catch (e) {
        debugPrint('⚠️ Lỗi gửi sang Memory (không ảnh hưởng app): $e');
      }
    });

    notifyListeners();
  }

  // ==================== DISPOSE ====================

  @override
  void dispose() {
    VocabularyBridge.removeReadyListener(_attachVocabularySignals);
    _vocabularyNotifier?.removeListener(_refreshVocabularySignals);
    _ttsService.stop();
    super.dispose();
  }

  /// Tách dòng tự động và load lại
  void autoSplitText({
    SplitMode mode = SplitMode.smart,
    int minWords = 4,
    int maxWords = 15,
  }) {
    if (_fullText.isEmpty) return;

    final lines = TextSplitterService.split(
      _fullText,
      mode: mode,
      minWordsBeforeSplit: minWords,
      maxWordsPerLine: maxWords,
    );

    _applyLines(lines);
  }

  /// Load từ danh sách dòng đã tách
  void loadFromLines(List<String> lines, {String? title}) {
    _invalidateInFlightLoads();
    _applyLines(lines, title: title);
  }

  void _applyLines(List<String> lineStrings, {String? title}) {
    // PSRC-237: dòng mới không còn mang văn bản gốc ⇒ thôi coi là đổi vai.
    reparseKeepingTranslationSource(() {
      _dropRoleSwapForNewLines();
    });
    // PSRC-238: vẫn là tài liệu đó ⇒ lớp bọc trên giữ ngôn ngữ nguồn người
    // dùng đã chọn (đổi vai chỉ mượn chỗ gắn nguồn).
    _lines = lineStrings.asMap().entries.map((entry) {
      return TextItem(id: 'line_${entry.key}', content: entry.value.trim());
    }).toList();

    _fullText = lineStrings.join('\n');

    _analyzedLines = SyntaxHighlighterService.analyzeLines(
      _lines.map((l) => l.content).toList(),
    );

    _currentDocument = TextDocument(
      id:
          _currentDocument?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: title ?? _currentDocument?.title ?? 'Untitled',
      lines: _lines,
      createdAt: _currentDocument?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    _currentLineIndex = -1;
    _focusCueLineIndex = null;
    _selectedTextInfo = null;
    _selectedText = null;
    notifyListeners();

    debugPrint('✂️ Auto-split: ${_lines.length} lines');
  }
}

// ══════════════════════════════════════════════════════════════════════════
// PERF-001-D — chia dòng văn bản NGOÀI luồng UI cho file lớn.
//
// Vì sao ngưỡng 64 KB: spawn isolate ~1–3 ms + copy chuỗi; dưới ngưỡng đó
// chia tại chỗ nhanh hơn hẳn. Trên ngưỡng, `Isolate.run` trả về CÙNG danh
// sách dòng như đường đồng bộ (cùng hàm, không đổi thuật toán).
//
// `splitTextLinesSync` phải là hàm TOP-LEVEL: closure bắt biến không gửi
// được qua isolate.
// ══════════════════════════════════════════════════════════════════════════

/// Ngưỡng (số KÝ TỰ) để đẩy việc chia dòng sang isolate.
const int plainTextIsolateThresholdChars = 64 * 1024;

/// Số lần chia dòng NGOÀI luồng UI (test/đo dùng).
int plainTextOffThreadSplitCount = 0;

/// Test dùng — đưa bộ đếm về 0.
void resetPlainTextOffThreadSplitCount() =>
    plainTextOffThreadSplitCount = 0;

/// Chia văn bản thành dòng. THUẦN: không plugin, không state, không I/O —
/// cùng một đầu vào luôn cho cùng đầu ra ở cả isolate chính và isolate phụ.
List<String> splitTextLinesSync(String content, {required bool autoSplit}) {
  if (autoSplit) {
    return TextSplitterService.split(content, mode: SplitMode.smart);
  }
  return content.split('\n').where((l) => l.trim().isNotEmpty).toList();
}

/// Trả danh sách dòng đã chia trong isolate khi văn bản >= [thresholdChars];
/// trả `null` khi dưới ngưỡng (caller chia tại chỗ như trước).
Future<List<String>?> splitTextOffThreadIfLarge(
  String content, {
  bool autoSplit = true,
  int thresholdChars = plainTextIsolateThresholdChars,
}) async {
  if (content.length < thresholdChars) return null;
  plainTextOffThreadSplitCount++;
  return Isolate.run(() => splitTextLinesSync(content, autoSplit: autoSplit));
}
