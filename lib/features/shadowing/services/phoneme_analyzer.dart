// lib/services/phoneme_analyzer.dart
// NEW - Phân tích phiên âm nâng cao với G2P rules và CMU Dictionary
// Unified Phoneme Analyzer - kết hợp CMU Dict và G2P Rules

import '../../mascot/lipsync/services/vi_syllable_phoneme_mapper.dart';
import '../models/phoneme_models.dart';
import 'cmu_dictionary_service.dart';
import 'g2p_rules_service.dart';

class PhonemeAnalyzer {
  static bool _initialized = false;

  /// Khởi tạo - gọi 1 lần khi app start
  static Future<void> initialize() async {
    if (_initialized) return;
    await CMUDictionaryService.initialize();
    _initialized = true;
  }

  static bool get isInitialized => _initialized;

  static const Map<String, String> _latin1Fold = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n', 'ý': 'y', 'ÿ': 'y',
  };
  static final RegExp _nonAscii = RegExp(r'[^\x00-\x7F]');
  static final RegExp _unicodeEdgePunct = RegExp(
    r'''^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$''',
    unicode: true,
  );
  static final RegExp _edgeNonWord = RegExp(r"^[^a-z0-9']+|[^a-z0-9']+$");
  static final RegExp _badInner = RegExp(r"[^a-z0-9']");

  /// Chuẩn hóa MỘT từ cho G2P/CMU tiếng Anh (ADR-0100 D2):
  ///   * Giữ dấu nháy nội từ (`don't`, `isn't`, `’` → `'`).
  ///   * Gập dấu Latin-1 thường gặp (`café` → `cafe`, `naïve` → `naive`).
  ///   * TUYỆT ĐỐI không xóa ký tự phi ASCII theo kiểu `RegExp(r'[^\w]')`
  ///     (vốn biến `tạo→to`, `bài→bi`, `một→mt`): nếu sau khi gập vẫn còn ký tự
  ///     phi ASCII (tiếng Việt có dấu / script khác) thì trả `''` để tầng song
  ///     ngữ định tuyến đúng thay vì chấm/ghép âm tiếng Anh sai.
  static String normalizeEnglishToken(String word) {
    var lower = word.toLowerCase().replaceAll('’', "'").replaceAll('‘', "'");
    // Gỡ ngoặc/dấu câu BIÊN Unicode trước (`“Don’t!”` → `don't`) để ngoặc cong
    // không kích hoạt nhầm cổng từ chối phi ASCII dành cho chữ cái tiếng Việt.
    // KHÔNG chạy `_edgeNonWord` (ASCII) trước khi gập Latin-1: `café` kết thúc
    // bằng `é` sẽ bị cắt thành `caf` nếu gỡ biên ASCII trước khi fold `é → e`.
    lower = lower.replaceAll(_unicodeEdgePunct, '');
    if (lower.isEmpty) return '';
    // Chặn âm tiết VI có dấu thanh / nguyên âm đặc trưng TRƯỚC khi gập Latin-1:
    // `bài` gập `à→a` sẽ thành `bai` (ASCII) và lọt cổng nếu chỉ kiểm tra sau fold.
    // `café` (`cafe`) & `naïve` (`naive`) không phải âm tiết VI hợp lệ nên vẫn fold.
    if (_nonAscii.hasMatch(lower) &&
        ViSyllablePhonemeMapper.hasVietnameseSpecificLetters(lower) &&
        ViSyllablePhonemeMapper.isOrthographicallyValidViSyllable(lower)) {
      return '';
    }
    if (_nonAscii.hasMatch(lower)) {
      final buf = StringBuffer();
      for (final ch in lower.split('')) {
        buf.write(_latin1Fold[ch] ?? ch);
      }
      lower = buf.toString();
      if (_nonAscii.hasMatch(lower)) return '';
    }
    final trimmed = lower
        .replaceAll(_edgeNonWord, '')
        .replaceAll(RegExp(r'(?<=[a-z])-(?=[a-z])'), '');
    if (trimmed.isEmpty || _badInner.hasMatch(trimmed)) return '';
    return trimmed;
  }

  /// Lấy IPA cho BẤT KỲ từ tiếng Anh nào
  static PhonemeResult getPhonemes(String word) {
    final cleanWord = normalizeEnglishToken(word);

    if (cleanWord.isEmpty) {
      return PhonemeResult(
        word: word,
        phonemes: [],
        source: PhonemeSource.g2pRules,
        confidence: 0.0,
      );
    }

    // 1. Try CMU Dictionary first
    final cmuResult = CMUDictionaryService.getIPA(cleanWord);
    if (cmuResult != null) {
      return PhonemeResult(
        word: word,
        phonemes: cmuResult,
        source: PhonemeSource.cmuDictionary,
        confidence: 1.0,
      );
    }

    // 2. Fallback to G2P rules
    final g2pResult = G2PRulesService.predict(cleanWord);
    return PhonemeResult(
      word: word,
      phonemes: g2pResult,
      source: PhonemeSource.g2pRules,
      confidence: 0.75,
    );
  }

  /// Get detailed phoneme info
  static List<PhonemeInfo> getDetailedPhonemes(String word) {
    final result = getPhonemes(word);

    return result.phonemes.asMap().entries.map((entry) {
      final idx = entry.key;
      final phoneme = entry.value;

      return PhonemeInfo(
        symbol: phoneme,
        type: CMUDictionaryService.getPhonemeType(phoneme),
        position: idx,
        isStressed: phoneme.contains('ˈ') || phoneme.contains('ˌ'),
        description: CMUDictionaryService.getPhonemeDescription(phoneme),
        examples: CMUDictionaryService.getPhonemeExamples(phoneme),
      );
    }).toList();
  }

  /// Analyze sentence
  static List<PhonemeResult> analyzeSentence(String sentence) {
    final words = sentence.split(RegExp(r'\s+'));
    return words
        .where((w) => w.isNotEmpty)
        .map(getPhonemes)
        .where((r) => r.phonemes.isNotEmpty)
        .toList();
  }
}
