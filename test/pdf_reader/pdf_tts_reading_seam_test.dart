// PDF-SPEECH-AUDIT-001 — seam test "engine giả" cho hợp đồng không quay vô hạn.
//
// `TtsService` là singleton không inject được engine trong unit test thuần, nên
// ta mô phỏng ĐÚNG hợp đồng của `_runReadingLoop` (pdf_reader_controller.dart)
// đối với `PdfTtsMachine`: mở phiên (loading) → gọi speak (có thể thành công /
// lỗi / treo / bị huỷ) → khối finally luôn `markFinished` nếu còn là phiên hiện
// tại → idle. Đây là "engine giả" kiểm tiêu chí "thành công/lỗi/timeout/huỷ,
// không quay vô hạn" mà không cần thiết bị hay Flutter thực.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/services/pdf_tts_machine.dart';

/// Chạy một phiên đọc giả lập với [speak] đứng vai `TtsService.speakLines`.
/// Trả về trạng thái cuối của máy. Đúng như controller: bất kể speak ra sao,
/// finally luôn hạ phiên hiện tại về idle (trừ khi đã bị Stop thay phiên).
Future<PdfTtsState> runSession(
  PdfTtsMachine m, {
  required Future<void> Function() speak,
  Duration? timeout,
}) async {
  final session = m.beginSession();
  try {
    if (timeout != null) {
      await speak().timeout(timeout,
          onTimeout: () => throw StateError('speak timeout'));
    } else {
      await speak();
    }
  } on StateError {
    // Giả lập huỷ do timeout: dừng hẳn phiên như `stopReading()`.
    m.markStopped();
    return m.state;
  } catch (_) {
    // Lỗi → vòng lặp thoát, finally sẽ chạy.
  } finally {
    if (m.isCurrent(session)) m.markFinished(session);
  }
  return m.state;
}

void main() {
  group('PDF-SPEECH-AUDIT-001 — MÁY không kẹt ở loading', () {
    test('thành công: loading → playing → idle (không quay vô hạn)', () async {
      final m = PdfTtsMachine();
      final end = await runSession(m, speak: () async {
        m.markPlaying(m.session); // controller gọi sau khi có câu đầu
      });
      expect(end, PdfTtsState.idle);
      expect(m.isActive, isFalse);
    });

    test('lỗi speak: luôn về idle (không treo loading)', () async {
      final m = PdfTtsMachine();
      final end = await runSession(m, speak: () async {
        throw Exception('engine failure');
      });
      expect(m.state, PdfTtsState.idle);
      expect(end, PdfTtsState.idle);
    });

    test('speak treo vô hạn + timeout → huỷ → idle (không quay vô hạn)',
        () async {
      final m = PdfTtsMachine();
      final end = await runSession(
        m,
        timeout: const Duration(milliseconds: 50),
        speak: () async {
          // Không bao giờ hoàn thành (giả lập PDF/engine treo). Dùng Completer
          // thay vì Future.delayed dài để không để lại timer treo sau test.
          await Completer<void>().future;
        },
      );
      expect(end, PdfTtsState.idle);
      expect(m.isActive, isFalse);
      expect(m.isCurrent(m.session), isFalse);
    });

    test('huỷ (Stop) trong lúc loading → idle ngay', () {
      final m = PdfTtsMachine();
      final s = m.beginSession();
      expect(m.state, PdfTtsState.loading);
      m.markStopped();
      expect(m.state, PdfTtsState.idle);
      expect(m.isCurrent(s), isFalse);
    });

    test('từ loading, Play lần nữa = stop (đổi ý, không mở phiên mới)', () {
      final m = PdfTtsMachine();
      m.beginSession();
      expect(m.onPlayPressed(), PdfTtsCommand.stop);
      expect(m.state, PdfTtsState.loading);
    });

    test('phiên bị thay thế: finally của phiên cũ không kẹt phiên mới',
        () async {
      final m = PdfTtsMachine();
      final old = m.beginSession();
      m.markPlaying(old);
      // Người dùng bấm Stop rồi Play mới trong lúc phiên cũ "đang speak".
      m.markStopped();
      final fresh = m.beginSession();
      m.markPlaying(fresh);

      // finally của phiên cũ chạy bây giờ:
      if (m.isCurrent(old)) m.markFinished(old);

      expect(m.state, PdfTtsState.playing);
      expect(m.isCurrent(fresh), isTrue);
    });
  });
}
