// test/cabin/cabin_bubble_tx_push_test.dart
//
// CABIN-BUBBLE-TX-001 — bong bóng hệ thống phải NHẬN được cặp câu hoàn chỉnh
// (source + dịch) kể cả khi câu partial MỚI hơn đã bắt đầu. Bug máy thật
// 2026-12: nói liên mạch ⇒ `isCurrent` luôn false ⇒ bản dịch không bao giờ
// được đẩy lên bong bóng ⇒ hàng dịch kẹt "…".
//
// Kiểm tra ở tầng ĐIỂM GỐC (call-site): `_pushSystemCaption(finalizedCaption)`
// phải nằm NGOÀI khối `if (CabinCaptionPair.isCurrent(...))` — contract này
// đúng đắn hơn snapshot widget vì pipeline STT sống trong isolate thật.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finalized caption được đẩy overlay NGOÀI guard isCurrent', () {
    final src = File('lib/features/cabin/services/stts_cabin_service.dart')
        .readAsStringSync();

    final guardIndex = src.indexOf('if (CabinCaptionPair.isCurrent(');
    final pushIndex = src.indexOf(
        'CABIN-BUBBLE-TX-001');
    final finalizedPush =
        src.indexOf('_pushSystemCaption(finalizedCaption);');

    expect(guardIndex, greaterThan(0));
    expect(pushIndex, greaterThan(guardIndex));
    expect(finalizedPush, greaterThan(pushIndex),
        reason: 'push phải nằm sau guard (ngoài khối if)');

    // Phần gán `_activeCaption = finalizedCaption` vẫn nằm BÊN TRONG guard
    // (CABIN-KEEP-PARTIAL-001 giữ nguyên — không đè câu đang nhận).
    final assignIndex = src.indexOf('_activeCaption = finalizedCaption;');
    final closeGuard =
        src.indexOf('}', assignIndex);
    expect(assignIndex, greaterThan(guardIndex));
    expect(finalizedPush, greaterThan(closeGuard),
        reason: 'push dịch nằm ngoài khối guard — luôn chạy');
  });

  test('CabinCaptionPair giữ hợp đồng 2 dòng "source\\ntarget"', () {
    final pair = File(
            'lib/features/cabin/services/cabin_caption_pair.dart')
        .readAsStringSync();
    expect(pair, contains("'…'"), reason: 'dòng trống vẽ …');
    expect(pair, contains('\\n'), reason: 'overlayText gồm 2 dòng');
    expect(pair, contains('isCurrent'),
        reason: 'guard ID chống ghép nhầm bản dịch khác câu');
  });
}
