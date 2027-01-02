// PLAN-065 §14 Phase 4b (S1) — seam chọn ảnh/âm thanh cho nút mindmap.
//
// Kỷ luật INV 1: KHÔNG tự dựng media store mới — dùng `file_picker` ĐÃ
// CÓ trong pubspec (cùng `FilePicker.pickFiles` mà `OcrImagePicker` và
// `cabin_audio_import_screen` đang dùng). Đây là seam mỏng bọc file_picker
// theo pattern `OcrImagePicker` (hàm tĩnh có thể test gán đè) để widget
// test có thể đổi fake picker mà không cần plugin native.
//
// Không đụng engine/Rust (S5) — picker chỉ trả đường dẫn, không chạm
// facade whitelist engine. Audio phát qua player riêng (mind_node_audio).
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Các đuôi âm thanh được nhận (phù hợp IncomingFileClassifier: mp3,
/// m4a, wav, opus, flac…). Ghi âm/chọn file theo hạ tầng sẵn có.
const List<String> kMindAudioExtensions = <String>[
  'mp3',
  'm4a',
  'wav',
  'opus',
  'flac',
  'aac',
];

typedef MindPickImageFn = Future<String?> Function();
typedef MindPickAudioFn = Future<String?> Function();

/// Seam chọn media cho nút mindmap. Hàm tĩnh `pickImage`/`pickAudio` là
/// implementation thật (file_picker); test gán đè để trả đường dẫn fake.
class MindMediaPicker {
  MindMediaPicker._();

  /// Chọn 1 ảnh từ máy → đường dẫn (null nếu người dùng hủy hoặc
  /// plugin trả rỗng). Test gán `MindMediaPicker.pickImage = ...`.
  static MindPickImageFn pickImage = _pickImageWithFilePicker;

  /// Chọn 1 file âm thanh → đường dẫn (null nếu hủy). Test gán
  /// `MindMediaPicker.pickAudio = ...`.
  static MindPickAudioFn pickAudio = _pickAudioWithFilePicker;

  static Future<String?> _pickImageWithFilePicker() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image);
      final file = result?.files.firstOrNull;
      final path = file?.path;
      return (path != null && path.isNotEmpty) ? path : null;
    } catch (e) {
      debugPrint('❌ MindMediaPicker.pickImage: $e');
      return null;
    }
  }

  static Future<String?> _pickAudioWithFilePicker() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: kMindAudioExtensions,
      );
      final file = result?.files.firstOrNull;
      final path = file?.path;
      return (path != null && path.isNotEmpty) ? path : null;
    } catch (e) {
      debugPrint('❌ MindMediaPicker.pickAudio: $e');
      return null;
    }
  }
}
