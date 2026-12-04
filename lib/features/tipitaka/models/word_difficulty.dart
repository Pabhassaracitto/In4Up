import 'package:in4up_core/vocab_level_difficulty.dart';

// Khuôn dùng chung toàn app — tab Đọc / PDF / Web / YouTube / wordlist đều
// đọc ghi qua `DifficultyLevel` + `WordEntry.userDifficulty`.
// Tipiṭaka KHÔNG còn enum độ khó riêng (TPI-LEARN-002): đánh giá trong reader
// đi qua `VocabularyBridge.upsertDifficulty` nên từ "Dễ" chấm ở kinh Pāli hiện
// màu ở tab Đọc và wordlist, và ngược lại.
export 'package:in4up_core/vocab_level_difficulty.dart'
    show DifficultyLevel, DifficultyLevelExtra, normalizeVocabKey;

/// Chuẩn hoá token Pāli/thuần văn thành khoá tra cứu độ khó.
///
/// Chỉ là alias của khoá dùng chung — giữ tên cũ để call-site Tipiṭaka và
/// `test/tipitaka_word_difficulty_test.dart` không đổi ngữ nghĩa: giữ dấu
/// Pāli (`dhammā` ≠ `dhamma`), bỏ dấu câu bám mép, hạ chữ thường.
String normalizeTipitakaWord(String token) => normalizeVocabKey(token);
