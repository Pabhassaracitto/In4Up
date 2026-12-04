// lib/features/mascot/lipsync/services/text_phoneme_mapper.dart
//
// LS-P0-2 — Mapper tiếng Anh: văn bản → danh sách âm vị kèm viseme
// (PLAN-062 D1). Tái dùng `PhonemeAnalyzer` (CMU Dict → G2P rules) sẵn có
// trong `lib/features/shadowing/` — không dựng G2P mới.
//
// Lưu ý: `PhonemeAnalyzer.getPhonemes` cần `PhonemeAnalyzer.initialize()` đã
// được gọi (app gọi lúc khởi động). Chưa khởi tạo ⇒ CMU trả null và tự rơi
// về G2P rules — mapper vẫn chạy được (độ chính xác thấp hơn).

import '../../../shadowing/services/phoneme_analyzer.dart';
import 'phoneme_viseme.dart';
import 'phoneme_viseme_table.dart';

/// Mapper văn bản tiếng Anh → âm vị + viseme.
class TextPhonemeMapper {
  TextPhonemeMapper._();

  /// Ánh xạ một từ tiếng Anh sang danh sách âm vị kèm viseme.
  /// Từ rỗng / không có âm vị ⇒ danh sách rỗng.
  static List<PhonemeViseme> mapWord(String word) {
    final clean = word.trim();
    if (clean.isEmpty) return const [];
    final result = PhonemeAnalyzer.getPhonemes(clean);
    if (result.phonemes.isEmpty) return const [];
    return result.phonemes.map(phonemeVisemeForIpa).toList();
  }

  /// Ánh xạ cả câu (chia theo khoảng trắng, giữ thứ tự từ).
  static List<PhonemeViseme> mapText(String text) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words.expand(mapWord).toList();
  }
}
