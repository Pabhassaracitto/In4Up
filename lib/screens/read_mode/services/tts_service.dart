import 'package:flutter/foundation.dart'; // VoidCallback, immutable

abstract class TtsService {
  Future<void> speak(String text);
  void stop();
  Future<void> setSpeechRate(double rate);
  Future<void> setLanguage(String locale);
  set onStart(VoidCallback? cb);
  set onComplete(VoidCallback? cb);
  set onError(void Function(String error)? cb);
  Future<void> dispose();
}

/// TTS-PREFETCH-001 — một câu SẮP đọc trong phiên tab Đọc.
@immutable
class UpcomingUtterance {
  const UpcomingUtterance(this.text, this.locale);

  final String text;

  /// Locale cụ thể sẽ dùng khi đọc câu này (vd. `vi-VN`).
  final String locale;
}

/// Khả năng TUỲ CHỌN của [TtsService]: tạo trước vào cache các câu sắp đọc
/// (engine trên máy như VieNeu/Piper chậm hơn thời gian phát trên máy yếu).
///
/// [PlaybackEngine] hỏi `tts is TtsUpcomingPrefetcher`; bản giả trong test
/// không cần cài đặt.
abstract class TtsUpcomingPrefetcher {
  /// Danh sách câu sẽ đọc SAU câu kế tiếp được `speak` — theo thứ tự đọc.
  /// Được áp dụng khi câu đó bắt đầu, thay danh sách cũ.
  void setUpcoming(List<UpcomingUtterance> items);
}
