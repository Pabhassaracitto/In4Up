// lib/services/text_load_gate.dart
//
// PERF-001-D — "cổng thế hệ" cho việc NẠP VĂN BẢN BẤT ĐỒNG BỘ.
//
// Vì sao cần: từ lát PERF-001-D, `TextProvider.loadTextFile()` có `await` phần
// nặng (parse LRC hoặc chia dòng trong isolate) TRƯỚC khi commit kết quả. Nếu
// người dùng mở file A (chậm, phải parse isolate) rồi mở tiếp file B (nhanh),
// lượt A có thể hoàn tất SAU lượt B và ghi đè tài liệu đang xem bằng dữ liệu cũ
// — sai nội dung, sai `_setSourceMeta`, sai đường dẫn "mở lại".
//
// Cách sửa (đơn giản, test được 100% trên host, không cần plugin):
//   final token = gate.begin();      // mỗi lượt nạp một số thế hệ
//   await ...                        // phần chậm
//   if (!gate.isCurrent(token)) return;   // lượt này đã bị lượt mới vượt ⇒ bỏ
//
// Chỉ là bộ đếm nguyên thuỷ tăng dần — không Timer, không I/O, không async
// state riêng ⇒ hành vi tất định, dễ chứng minh.

/// Cổng thế hệ cho các lượt nạp tài liệu chạy đua nhau.
class TextLoadGate {
  int _seq = 0;

  /// Thế hệ hiện tại (0 = chưa có lượt nào).
  int get current => _seq;

  /// Mở một lượt nạp mới; trả về token của lượt này.
  ///
  /// Mọi token cũ trở thành "không còn hiện hành" ngay sau lời gọi này.
  int begin() => ++_seq;

  /// Token [token] còn là lượt hiện hành không?
  ///
  /// Sai ⇒ lượt đó đã bị một lượt nạp mới hơn vượt mặt: phải BỎ, không được
  /// commit nội dung của nó vào provider.
  bool isCurrent(int token) => token == _seq;
}
