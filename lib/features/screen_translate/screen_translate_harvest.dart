// lib/features/screen_translate/screen_translate_harvest.dart
//
// D1 "Nhà sưu tầm từ vựng" (XLAT-SCR-006 · ADR-0049) — nửa Dart.
//
// Popup thu hoạch vẽ bằng native (kèm nút "Lưu vào Wordlist"); khi người dùng
// bấm Lưu, native gửi `saveHarvestWord` lên channel `in4up/screentranslate`
// (engine UI) và file này xử lý:
//
//  1. [harvestCandidateWord] — tách từ sẽ lưu khỏi chữ gốc của khối (thuần
//     Dart, có test). KHÔNG lưu cả đoạn văn vào Wordlist: candidate = token
//     dài nhất gồm chữ Unicode, 3–32 ký tự. Khối toàn số/ký hiệu ⇒ null.
//  2. [handleSaveHarvestWord] — gọi `VocabularyBridge` (singleton Wordlist
//     chỉ có trong isolate UI). Engine UI chưa init ⇒ trả `not_ready` để
//     native báo "mở In4Up rồi thử lại" — KHÔNG bao giờ ghi Hive từ isolate
//     nền (lý do trong ADR-0049).
//  3. [attachScreenTranslateHarvestSaveHandler] — gắn handler vào channel
//     control một lần (gọi sau `VocabularyBridge.init` ở main_shell).
//
// Quy tắc: mọi lỗi trả về map `{saved: false, reason}` — handler KHÔNG ném
// exception ra MethodChannel (native đang chờ kết quả trong popup).

import 'package:flutter/services.dart';

import '../../providers/vocabulary_bridge.dart';
import 'screen_translate_models.dart';

/// Token dài nhất gồm chữ Unicode (`\p{L}`) có độ dài 3–32 trong [original].
///
/// - "The quick brown fox" → "quick"? — KHÔNG: lấy token **dài nhất**
///   ("brown" = 5… thực tế "quick"/"brown" đều 5 → token đầu đạt max, giữ
///   ổn định bằng cách chỉ thay khi dài HƠN).
/// - "12:30 — 100%" → null (không có token ≥ 3 chữ cái).
/// - Chuỗi Hán thuần (không khoảng trắng) dài > 32 → null (chưa hỗ trợ —
///   chờ A1 OCR phi-Latin; lưu cả câu Hán sẽ đầu độc Wordlist).
///
/// Thuần Dart: test host VM được.
String? harvestCandidateWord(String original) {
  final tokens = RegExp(r'\p{L}+', unicode: true)
      .allMatches(original)
      .map((m) => m.group(0) ?? '')
      .where((t) => t.length >= 3 && t.length <= 32)
      .toList(growable: false);
  if (tokens.isEmpty) return null;
  var best = tokens.first;
  for (final t in tokens) {
    if (t.length > best.length) best = t;
  }
  return best;
}

/// Chuẩn hoá mã ngôn ngữ nguồn (`EN`/`AUTO`/rỗng…) về mã Wordlist (`en`).
///
/// Không nhận diện được ⇒ 'en' (mặc định của `addContextual` — web reader
/// cũng dùng mặc định này).
String _normalizeHarvestLanguage(String? raw) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (RegExp(r'^[a-z]{2,3}(-[a-z0-9]+)?$').hasMatch(value)) return value;
  return 'en';
}

/// Xử lý một call `saveHarvestWord` — trả map đọc được bằng
/// StandardMessageCodec (xem [ScreenTranslateProtocol.result*]).
///
/// Công khai để test gọi thẳng không cần MethodChannel giả.
Future<Map<String, Object?>> handleSaveHarvestWord(
  Map<Object?, Object?> args,
) async {
  final rawWord = args[ScreenTranslateProtocol.argWord];
  final rawMeaning = args[ScreenTranslateProtocol.argMeaning];
  final rawExample = args[ScreenTranslateProtocol.argExample];
  final rawLanguage = args[ScreenTranslateProtocol.argLanguage];
  // Phòng payload hỏng (native gửi sai kiểu) — handler không được ném.
  final meaning = rawMeaning is String ? rawMeaning : '';
  final example = rawExample is String ? rawExample : '';
  final language = _normalizeHarvestLanguage(
    rawLanguage is String ? rawLanguage : null,
  );

  if (rawWord is! String || rawWord.trim().isEmpty) {
    return <String, Object?>{
      ScreenTranslateProtocol.resultSaved: false,
      ScreenTranslateProtocol.resultExists: false,
      ScreenTranslateProtocol.resultReason: 'no_word',
    };
  }

  final candidate = harvestCandidateWord(rawWord);
  if (candidate == null) {
    return <String, Object?>{
      ScreenTranslateProtocol.resultSaved: false,
      ScreenTranslateProtocol.resultExists: false,
      ScreenTranslateProtocol.resultReason: 'no_word',
    };
  }

  if (!VocabularyBridge.isReady) {
    // Engine UI chưa khởi tạo Wordlist (app bị kill / test thuần).
    return <String, Object?>{
      ScreenTranslateProtocol.resultSaved: false,
      ScreenTranslateProtocol.resultExists: false,
      ScreenTranslateProtocol.resultWord: candidate,
      ScreenTranslateProtocol.resultReason: 'not_ready',
    };
  }

  final normalized = candidate.toLowerCase();
  final existed = VocabularyBridge.hasWord(normalized);
  // Await: kết quả trả native phải phản ánh ĐÃ lưu xong (toast "Đã lưu"
  // không được bắn trước khi Hive kịp ghi).
  await VocabularyBridge.addContextual(
    text: normalized,
    meaning: meaning.trim(),
    example: example.trim().isNotEmpty ? example.trim() : normalized,
    language: language,
  );
  return <String, Object?>{
    // Đã có ⇒ không lưu mới nhưng vẫn báo exists để native nói "đã có".
    ScreenTranslateProtocol.resultSaved: !existed,
    ScreenTranslateProtocol.resultExists: existed,
    ScreenTranslateProtocol.resultWord: normalized,
  };
}

/// Gắn handler `saveHarvestWord` vào channel control (native → Dart).
///
/// Gọi MỘT LẦN sau `VocabularyBridge.init` (main_shell). Idempotent — an toàn
/// khi widget test gọi lại. Lỗi handler được nuốt trong
/// [handleSaveHarvestWord] nên popup native không bao giờ treo.
void attachScreenTranslateHarvestSaveHandler({MethodChannel? channel}) {
  final ch = channel ??
      const MethodChannel(ScreenTranslateProtocol.controlChannel);
  ch.setMethodCallHandler((call) async {
    if (call.method != ScreenTranslateProtocol.methodSaveHarvestWord) {
      throw MissingPluginException(
        'screentranslate: method ${call.method} không hỗ trợ',
      );
    }
    final args = call.arguments;
    if (args is! Map) {
      return <String, Object?>{
        ScreenTranslateProtocol.resultSaved: false,
        ScreenTranslateProtocol.resultExists: false,
        ScreenTranslateProtocol.resultReason: 'no_word',
      };
    }
    try {
      return await handleSaveHarvestWord(Map<Object?, Object?>.from(args));
    } catch (e) {
      return <String, Object?>{
        ScreenTranslateProtocol.resultSaved: false,
        ScreenTranslateProtocol.resultExists: false,
        ScreenTranslateProtocol.resultReason: 'error',
      };
    }
  });
}
