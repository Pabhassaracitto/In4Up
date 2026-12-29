/// CABIN-SESSION-RESET-001 (THƯ-48) — phân định phiên (session/generation).
///
/// Vì sao cần: mọi bước của pipeline Cabin đều bất đồng bộ — callback STT,
/// bản dịch (có thể mất vài giây), ghi journal, TTS, timer im lặng. Khi người
/// dùng dừng rồi bắt đầu lại (hoặc bấm "Phiên mới"), các callback của phiên cũ
/// vẫn còn bay về ⇒ chúng CHÈN chữ phiên cũ vào màn hình/journal của phiên
/// mới. Đó chính là hiện tượng "sang phiên mới mà chữ phiên trước còn hiện".
///
/// Cách xử lý: mỗi phiên mang một số thứ tự. Callback chụp số lúc khởi động và
/// TỰ HỦY khi số đã đổi. Logic thuần, không đụng Flutter ⇒ test được trên máy
/// không có thiết bị Android.
class CabinSessionGate {
  int _generation = 0;

  /// Số của phiên hiện hành (0 = chưa từng mở phiên).
  int get generation => _generation;

  /// Mở một phiên.
  ///
  /// `resuming: true` = tiếp tục phiên đang **tạm dừng** (recorder còn mở) ⇒
  /// GIỮ nguyên số phiên và nguyên chữ đang hiển thị (nghiệm thu THƯ-48:
  /// "tạm dừng/tiếp tục cùng phiên vẫn giữ chữ").
  ///
  /// Trả về `true` khi đây là phiên THỰC SỰ mới ⇒ caller phải xóa vùng hiển thị
  /// của phiên cũ (`clearHistory`).
  bool beginSession({required bool resuming}) {
    if (resuming) return false;
    _generation++;
    return true;
  }

  /// Đóng hẳn một phiên (stop) ⇒ vô hiệu mọi callback còn đang bay về.
  ///
  /// Phải gọi SAU khi đã flush + drain hàng đợi chốt câu (CABIN-FLUSH-001),
  /// nếu không câu cuối sẽ bị bỏ mất.
  void endSession() => _generation++;

  /// Callback chụp `at` lúc khởi động vẫn thuộc phiên hiện hành?
  bool isCurrent(int at) => at == _generation;
}
