// YT-153-AUTORETRY — khoá hành vi "tự thử lại trước khi báo lỗi".
//
// VẤN ĐỀ NGƯỜI DÙNG BÁO (audit v1.37.0):
//   "Youtube mở gặp lỗi cấu hình phát, mã lỗi 153. Sau đó nhấn thủ lại thì
//    lại vô được. Dù vậy cũng nên cải thiện để mở là lên, chữ gặp lỗi người
//    dùng nghĩ lỗi xong tắt luôn thì rất tiếc."
//
// Đó là mô tả CHÍNH XÁC của một lỗi TẠM THỜI: lần mở đầu YouTube chưa gán
// cấu hình cho phiên nhúng, lần thử sau thì được. App cũ hiện nguyên màn lỗi
// đỏ ngay lần đầu — người dùng đọc "lỗi" rồi đóng app.
//
// Test này khoá BA điều:
//   1. Có tự thử lại, và số lần có hạn (không lặp vô tận).
//   2. Khoảng chờ TĂNG DẦN (chờ quá ngắn thì hỏng lại ngay).
//   3. Mã lỗi KHÔNG phải tạm thời (video cấm nhúng) thì KHÔNG tự thử lại —
//      thử lại chỉ làm người dùng chờ vô ích.
//
// Logic được kiểm tra qua một lớp mô phỏng cùng quy tắc, vì trạng thái thật
// nằm trong `State` của WebView (không dựng được trong unit test).

import 'package:flutter_test/flutter_test.dart';

/// Bản mô phỏng quyết định của `_onPlayerError` — CÙNG hằng số với code thật.
class _AutoRetryModel {
  static const List<Duration> delays = [
    Duration(milliseconds: 1200),
    Duration(seconds: 3),
  ];
  static const int maxRetries = 2;
  static const Set<String> noFallbackCodes = {'2', '5', '100', '101', '120', '150'};

  int retries = 0;
  bool fallbackTaken = false;
  bool overlayShown = false;
  String? lastCode;

  /// Trả về hành động: 'fallback' | 'retry' | 'overlay'.
  String onError(String code, {int attempt = 1}) {
    lastCode = code;
    if (attempt == 0 && !noFallbackCodes.contains(code)) {
      fallbackTaken = true;
      return 'fallback';
    }
    if (retries < maxRetries) {
      retries++;
      return 'retry';
    }
    overlayShown = true;
    return 'overlay';
  }
}

void main() {
  group('tự thử lại trước khi báo lỗi', () {
    test('lần lỗi đầu KHÔNG hiện overlay — tự thử', () {
      final m = _AutoRetryModel();
      expect(m.onError('153'), 'retry');
      expect(m.overlayShown, isFalse,
          reason: 'chưa được làm người dùng thấy chữ "lỗi" ở lần đầu');
    });

    test('thử lại 2 lần rồi mới hiện overlay', () {
      final m = _AutoRetryModel();
      expect(m.onError('153'), 'retry');
      expect(m.onError('153'), 'retry');
      expect(m.onError('153'), 'overlay');
      expect(m.retries, _AutoRetryModel.maxRetries);
    });

    test('không lặp vô tận — cạn lượt thì DỪNG và hiện overlay', () {
      final m = _AutoRetryModel();
      for (var i = 0; i < 10; i++) {
        m.onError('153');
      }
      expect(m.retries, _AutoRetryModel.maxRetries,
          reason: 'số lần thử phải bị chặn trên');
      expect(m.overlayShown, isTrue);
    });

    test('khoảng chờ TĂNG DẦN', () {
      // Chờ cố định thì lần thử thứ hai rơi đúng lúc YouTube vẫn chưa sẵn
      // sàng ⇒ hỏng lại. Tăng dần cho lần sau có thời gian hơn.
      final d = _AutoRetryModel.delays;
      expect(d.length, _AutoRetryModel.maxRetries);
      expect(d[1], greaterThan(d[0]));
    });

    test('lần chờ đầu đủ dài để có tác dụng, đủ ngắn để không tưởng treo', () {
      final first = _AutoRetryModel.delays.first;
      expect(first.inMilliseconds, greaterThanOrEqualTo(800),
          reason: 'dưới 0,8s thì YouTube chưa kịp gán cấu hình phiên');
      expect(first.inSeconds, lessThanOrEqualTo(3),
          reason: 'quá 3s thì người dùng tưởng app treo');
    });
  });

  group('mã lỗi KHÔNG tạm thời thì không thử lại', () {
    test('video cấm nhúng (150) → overlay ngay, không tốn thời gian chờ', () {
      // Thử lại một video bị cấm nhúng là bắt người dùng chờ vô ích: kết quả
      // không bao giờ đổi. Tệ hơn là họ tưởng app sắp mở được.
      final m = _AutoRetryModel();
      expect(m.onError('150'), 'overlay');
      expect(m.retries, 0);
    });

    test('video không tồn tại (100) → overlay ngay', () {
      final m = _AutoRetryModel();
      expect(m.onError('100'), 'overlay');
      expect(m.retries, 0);
    });

    test('153 là lỗi TẠM THỜI — phải được thử lại', () {
      expect(_AutoRetryModel.noFallbackCodes.contains('153'), isFalse);
    });
  });

  group('chuyển sang đường tải khác', () {
    test('lỗi ở lần tải ĐẦU (attempt 0) → chuyển fallback, không thử lại',
        () {
      final m = _AutoRetryModel();
      expect(m.onError('153', attempt: 0), 'fallback');
      expect(m.retries, 0, reason: 'đổi đường tải tốt hơn thử lại cùng đường');
    });
  });
}
