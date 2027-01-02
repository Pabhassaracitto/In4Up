// test/quick_preview/quick_preview_gate_test.dart
//
// PLAN-065 S3 — ba trạng thái nghiệm thu của lát ở tầng QUYẾT ĐỊNH thuần:
//   1. Có quyền + warm + PDF/Office → thẻ (showCard).
//   2. Thiếu quyền overlay → mở thẳng (openDirectly), không tự xin quyền.
//   3. Thu hồi quyền giữa phiên → quyết định lại thành mở thẳng; phía native
//      thẻ đang nổi tự gỡ (khoá ở invariant test quick_preview_manifest).
// Cộng thêm: lạnh/iOS → mở thẳng, tệp ngoài PDF/Office → mở thẳng.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/quick_preview/quick_preview_gate.dart';

void main() {
  group('PLAN-065 S3 — QuickPreviewGate.resolve (ba trạng thái)', () {
    QuickPreviewDecision resolve({
      bool platformSupported = true,
      bool overlayGranted = true,
      bool warmIncoming = true,
      String displayName = 'giao_trinh.pdf',
    }) =>
        QuickPreviewGate.resolve(
          platformSupported: platformSupported,
          overlayGranted: overlayGranted,
          warmIncoming: warmIncoming,
          displayName: displayName,
        );

    test('có quyền + intent warm + PDF → showCard (thẻ nổi, mở reader khi vuốt lên)', () {
      expect(resolve(), QuickPreviewDecision.showCard);
      expect(resolve(displayName: 'bai_giang.docx'), QuickPreviewDecision.showCard);
      expect(resolve(displayName: 'deck.PPTX'), QuickPreviewDecision.showCard);
    });

    test('thiếu quyền overlay → openDirectly (mở thẳng như hiện nay, không xin quyền)', () {
      expect(resolve(overlayGranted: false), QuickPreviewDecision.openDirectly);
    });

    test('thu hồi quyền giữa phiên → quyết định lại thành openDirectly', () {
      // Ngay trước khi thu hồi: còn thẻ. Ngay sau khi thu hồi (cờ quyền
      // native cập nhật): mở thẳng — thẻ đang nổi do service tự gỡ ở native,
      // phía Dart không còn quyết định showCard nào nữa.
      expect(resolve(), QuickPreviewDecision.showCard);
      expect(resolve(overlayGranted: false), QuickPreviewDecision.openDirectly);
    });

    test('intent lạnh (cold start) → openDirectly dù đủ quyền', () {
      expect(resolve(warmIncoming: false), QuickPreviewDecision.openDirectly);
    });

    test('nền tảng không hỗ trợ overlay (iOS/web/desktop) → openDirectly', () {
      expect(resolve(platformSupported: false), QuickPreviewDecision.openDirectly);
    });

    test('tệp ngoài PDF/Office → openDirectly dù đủ quyền và warm', () {
      for (final name in <String>[
        'bai_nghe.mp3',
        'bai_xem.mp4',
        'ghi_chu.txt',
        'anh_photo.png',
        'khong_co_duoi',
        'trailingdot.',
      ]) {
        expect(resolve(displayName: name), QuickPreviewDecision.openDirectly,
            reason: name);
      }
    });
  });

  group('PLAN-065 S3 — isDocumentDisplayName', () {
    test('nhận đúng nhóm PDF/Office không phân biệt hoa thường', () {
      for (final name in <String>[
        'a.pdf',
        'a.PDF',
        'a.docx',
        'a.pptx',
        'a.pptm',
        'a.ppsx',
        'a.potx',
        'a.potm',
        'ten nhieu khoang.PDF',
      ]) {
        expect(QuickPreviewGate.isDocumentDisplayName(name), isTrue, reason: name);
      }
    });

    test('từ chối nhóm còn lại và tên không có đuôi', () {
      for (final name in <String>['a.txt', 'a.md', 'a.mp3', 'file', 'file.']) {
        expect(QuickPreviewGate.isDocumentDisplayName(name), isFalse, reason: name);
      }
    });
  });
}
