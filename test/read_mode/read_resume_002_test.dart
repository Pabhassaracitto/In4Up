// test/read_mode/read_resume_002_test.dart
//
// READ-RESUME-002 — bỏ hộp thoại «Tiếp tục phát?» chặn mỗi lần bấm phát.
//
// Triệu chứng (đo trong thư giao việc): có `anchor` ⇒ LUÔN mở `AlertDialog`
// giữa màn hình, không có «đừng hỏi lại», `ageText` có sẵn mà không dùng để
// quyết định gì.
//
// Test giữ 3 tầng:
//   1. LUẬT (thuần Dart): có mốc + mặc định ⇒ phát tiếp (KHÔNG hỏi); bật «hỏi
//      lại» ⇒ ask; mốc cũ hơn 7 ngày ⇒ phát từ đầu + nói rõ lý do; mốc khác
//      tài liệu ⇒ phát từ đầu.
//   2. DÂY NỐI (source-scan): lối phát đi qua `planReadResume`, SnackBar có
//      hành động «Từ đầu», không còn `showDialog` vô điều kiện, hộp thoại (khi
//      bật) có nút ≥48 dp, có công tắc trong dock.
//   3. KHÔNG HỒI QUY: vẫn lưu mốc khi dừng (controller.stop → _saveAnchor) và
//      «Từ đầu» vẫn xoá mốc (`clearAnchor`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/read_mode/models/playback_anchor.dart';
import 'package:in4up/screens/read_mode/services/read_resume_policy.dart';

PlaybackAnchor anchorOf({
  String fileId = 'doc-1',
  int lineIndex = 11,
  DateTime? savedAt,
}) =>
    PlaybackAnchor(
      fileId: fileId,
      lineIndex: lineIndex,
      lineRepeatIndex: 0,
      savedAt: savedAt ?? DateTime.now().subtract(const Duration(minutes: 5)),
    );

void main() {
  final now = DateTime(2026, 12, 10, 9, 0);

  group('planReadResume — luật «mặc định không hỏi»', () {
    test('không có mốc ⇒ phát từ đầu, không hỏi, không có gì để nói', () {
      final plan = planReadResume(
        anchor: null,
        fileId: 'doc-1',
        askOnResume: false,
        now: now,
      );
      expect(plan.action, ReadResumeAction.playFromStart);
      expect(plan.notice, isNull);
      expect(plan.dropAnchor, isFalse);
    });

    test('có mốc mới + mặc định ⇒ PHÁT TIẾP, không hỏi (đây là điều sửa)',
        () {
      final anchor = anchorOf(savedAt: now.subtract(const Duration(hours: 3)));
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: false,
        now: now,
      );
      expect(plan.action, ReadResumeAction.resume);
      expect(plan.anchor, same(anchor));
      expect(plan.notice, isNull, reason: 'phát tiếp là mặc định, không cần báo');
    });

    test('bật «Hỏi lại khi phát tiếp» ⇒ mở hộp thoại như bản cũ', () {
      final anchor = anchorOf(savedAt: now.subtract(const Duration(hours: 3)));
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: true,
        now: now,
      );
      expect(plan.action, ReadResumeAction.ask);
      expect(plan.anchor, same(anchor));
    });

    test('mốc cũ hơn 7 ngày ⇒ phát từ đầu + nói rõ lý do, bỏ mốc', () {
      final anchor = anchorOf(
        savedAt: now.subtract(const Duration(days: 8)),
      );
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: false,
        now: now,
      );
      expect(plan.action, ReadResumeAction.playFromStart);
      expect(plan.notice, contains('7 ngày'));
      expect(plan.dropAnchor, isTrue);
    });

    test('mốc đúng 7 ngày vẫn phát tiếp (ngưỡng là "cũ HƠN", không phải ≥)',
        () {
      final anchor = anchorOf(savedAt: now.subtract(readResumeMaxAge));
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: false,
        now: now,
      );
      expect(plan.action, ReadResumeAction.resume);
    });

    test('mốc của tài liệu KHÁC ⇒ phát từ đầu, bỏ mốc', () {
      final anchor = anchorOf(fileId: 'doc-2');
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: true,
        now: now,
      );
      expect(plan.action, ReadResumeAction.playFromStart);
      expect(plan.notice, isNotNull);
      expect(plan.dropAnchor, isTrue);
    });

    test('mốc 7 ngày nhưng người dùng BẬT hỏi lại ⇒ vẫn phát từ đầu '
        '(mốc vô dụng thì không hỏi làm gì)', () {
      final anchor = anchorOf(savedAt: now.subtract(const Duration(days: 9)));
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: true,
        now: now,
      );
      expect(plan.action, ReadResumeAction.playFromStart);
    });

    test('chỉ số dòng âm (dữ liệu hỏng) ⇒ phát từ đầu, bỏ mốc', () {
      final anchor = anchorOf(lineIndex: -1);
      final plan = planReadResume(
        anchor: anchor,
        fileId: 'doc-1',
        askOnResume: false,
        now: now,
      );
      expect(plan.action, ReadResumeAction.playFromStart);
      expect(plan.dropAnchor, isTrue);
    });
  });

  group('thông báo + hằng số', () {
    test('câu phát tiếp nói rõ đang ở câu nào', () {
      expect(readResumeNotice(anchorOf(lineIndex: 0)), contains('câu 1'));
      expect(readResumeNotice(anchorOf(lineIndex: 41)), contains('câu 42'));
    });

    test('ngưỡng ngày dùng chung một số với Duration', () {
      expect(readResumeMaxAgeDays, readResumeMaxAge.inDays);
      expect(readResumeMaxAgeDays, 7);
    });

    test('khoá Hive của tuỳ chọn là `read_resume_ask`', () {
      expect(readResumeAskKey, 'read_resume_ask');
    });

    test('nút hộp thoại đủ 48 dp', () {
      expect(readResumeDialogButtonHeight, greaterThanOrEqualTo(48));
    });
  });

  group('dây nối — source-scan', () {
    String read(String path) => File(path).readAsStringSync();

    test('lối phát dùng planReadResume thay vì mở hộp thoại vô điều kiện', () {
      final bar =
          read('lib/screens/read_mode/widgets/smart_playback_bar.dart');
      expect(bar.contains('planReadResume('), isTrue);
      expect(bar.contains('ReadResumeAction.ask'), isTrue);
      expect(bar.contains('ReadResumeAction.resume'), isTrue);
      // Hộp thoại cũ nằm ngay sau `if (anchor != null)` — xoá hẳn.
      expect(bar.contains('if (anchor != null) {'), isFalse,
          reason: 'có mốc KHÔNG còn là điều kiện mở hộp thoại');
    });

    test('phát tiếp kèm SnackBar có nút «Từ đầu»', () {
      final bar =
          read('lib/screens/read_mode/widgets/smart_playback_bar.dart');
      expect(bar.contains('_showResumeSnack('), isTrue);
      expect(bar.contains('SnackBarAction('), isTrue);
      expect(bar.contains("context.uiText('Từ đầu')"), isTrue);
      expect(bar.contains('clearAnchor(fileId)'), isTrue,
          reason: '«Từ đầu» phải xoá mốc');
    });

    test('hộp thoại (khi bật hỏi lại) dùng chiều cao nút ≥48 dp', () {
      final bar =
          read('lib/screens/read_mode/widgets/smart_playback_bar.dart');
      expect(bar.contains('readResumeDialogButtonHeight'), isTrue);
    });

    test('cài đặt «Hỏi lại khi phát tiếp» mặc định TẮT + lưu bền', () {
      final ctrl =
          read('lib/screens/read_mode/controllers/read_mode_controller.dart');
      expect(ctrl.contains('readResumeAskKey'), isTrue);
      expect(ctrl.contains('defaultValue: false'), isTrue);
      expect(ctrl.contains('_resumeAskEnabled = false'), isTrue);

      final dock = read('lib/screens/read_mode/widgets/read_bottom_dock.dart');
      expect(dock.contains('read-resume-ask-toggle'), isTrue);
      expect(dock.contains('controller.resumeAskEnabled'), isTrue);
    });

    test('KHÔNG hồi quy: dừng vẫn lưu mốc, «Từ đầu» vẫn xoá mốc', () {
      final ctrl =
          read('lib/screens/read_mode/services/playback_controller.dart');
      expect(ctrl.contains('void stop({required String fileId})'), isTrue);
      expect(ctrl.contains('_saveAnchor(fileId);'), isTrue);
      expect(ctrl.contains("_prefs.remove('anchor_\$fileId')"), isTrue);
    });
  });
}
