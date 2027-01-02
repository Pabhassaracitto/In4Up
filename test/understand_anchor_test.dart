// test/understand_anchor_test.dart
//
// PLAN-063 (P2.2) · UNDERSTAND-ANCHOR-P2 — «Neo 1 chạm» từ Tab Đọc sang Tab Hiểu.
//
// Hai thứ được khoá bằng test ở đây:
//   1. Phân giải bề mặt (LRC hay Văn bản) của chỉ số dòng được yêu cầu, và
//      quy tắc «ngoài dải thì TỪ CHỐI, không kẹp về 0».
//   2. Yêu cầu neo là dữ liệu MỘT LẦN: tiêu thụ xong phải xoá, để lần dựng sau
//      không tự mở lại ngăn «Giải phẫu câu».

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/navigation/shell_navigation_request.dart';
import 'package:in4up/screens/understand_mode/models/sentence_inspector_logic.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';

void main() {
  group('resolveInspectorAnchor', () {
    test('không có yêu cầu (null) ⇒ không neo', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: null,
        lrcLineCount: 48,
        textLineCount: 48,
      );
      expect(anchor.isResolved, isFalse);
      expect(anchor.surface, InspectorAnchorSurface.none);
      expect(anchor.lineIndex, -1);
    });

    test('chỉ số âm ⇒ không neo (không kẹp về 0)', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: -3,
        lrcLineCount: 48,
        textLineCount: 48,
      );
      expect(anchor.isResolved, isFalse);
      expect(anchor.surface, InspectorAnchorSurface.none);
    });

    test('có lời: neo vào LRC đúng chỉ số', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: 11,
        lrcLineCount: 48,
        textLineCount: 48,
      );
      expect(anchor.surface, InspectorAnchorSurface.lrc);
      expect(anchor.lineIndex, 11);
    });

    test('chưa có lời: neo vào Văn bản đúng chỉ số', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: 2,
        lrcLineCount: 0,
        textLineCount: 5,
      );
      expect(anchor.surface, InspectorAnchorSurface.text);
      expect(anchor.lineIndex, 2);
    });

    test('LRC ngắn hơn văn bản: vẫn đúng câu, rơi xuống bề mặt Văn bản', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: 42,
        lrcLineCount: 30,
        textLineCount: 48,
      );
      expect(anchor.surface, InspectorAnchorSurface.text);
      expect(anchor.lineIndex, 42);
    });

    test('ngoài dải cả hai bề mặt ⇒ không neo', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: 60,
        lrcLineCount: 30,
        textLineCount: 48,
      );
      expect(anchor.isResolved, isFalse);
      expect(anchor.surface, InspectorAnchorSurface.none);
    });

    test('chưa nạp tài liệu (0 dòng cả hai) ⇒ không neo', () {
      final anchor = resolveInspectorAnchor(
        requestedLineIndex: 0,
        lrcLineCount: 0,
        textLineCount: 0,
      );
      expect(anchor.isResolved, isFalse);
    });
  });

  group('UnderstandProvider — yêu cầu neo', () {
    test('chưa có yêu cầu thì take trả null', () {
      final provider = UnderstandProvider();
      expect(provider.pendingInspectorLine, isNull);
      expect(provider.takePendingInspectorLine(), isNull);
      provider.dispose();
    });

    test('đặt yêu cầu thì đọc được, và take chỉ trả MỘT lần', () {
      final provider = UnderstandProvider();
      provider.requestInspectorAt(11);
      expect(provider.pendingInspectorLine, 11);
      expect(provider.takePendingInspectorLine(), 11);
      expect(provider.pendingInspectorLine, isNull);
      expect(provider.takePendingInspectorLine(), isNull);
      provider.dispose();
    });

    test('đặt yêu cầu phát notifyListeners để màn hình đang sống tự áp neo', () {
      final provider = UnderstandProvider();
      var notified = 0;
      provider.addListener(() => notified++);
      provider.requestInspectorAt(7);
      expect(notified, 1);
      provider.dispose();
    });

    test('take không phát notifyListeners (tránh vòng lặp với màn hình)', () {
      final provider = UnderstandProvider();
      provider.requestInspectorAt(7);
      var notified = 0;
      provider.addListener(() => notified++);
      provider.takePendingInspectorLine();
      expect(notified, 0);
      provider.dispose();
    });
  });

  group('Đường đi Đọc → Hiểu (nút «Mở ở Hiểu — câu này»)', () {
    test('đặt neo rồi phát yêu cầu mở tab Hiểu qua kênh shell', () {
      final provider = UnderstandProvider();
      ShellNavigationRequest.pending.value = null;

      provider.requestInspectorAt(23);
      ShellNavigationRequest.openUnderstand();

      expect(ShellNavigationRequest.pending.value,
          ShellNavigationTarget.understand);
      expect(provider.takePendingInspectorLine(), 23);
      // Tiêu thụ xong thì hàng đợi phải sạch — mở lại tab Hiểu lần sau không
      // được tự mở ngăn «Giải phẫu câu» ở câu cũ.
      expect(provider.pendingInspectorLine, isNull);

      ShellNavigationRequest.pending.value = null;
      provider.dispose();
    });
  });
}
