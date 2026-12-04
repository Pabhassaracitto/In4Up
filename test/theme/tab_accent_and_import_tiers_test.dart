// TAB-ACCENT-001 — bề mặt kính lấy màu của tab đang mở.
// READ-IMPORT-002 — sheet nhập tài liệu phân tầng theo tần suất.
//
// Cả hai là yêu cầu trực tiếp của chủ dự án (2026-11-24), phát biểu bằng lời:
//   • «jade có nên theo tab?» → quyết: ba vai (tab · Sara · toàn cục).
//   • «trước có nhiều lựa chọn, giờ tìm không thấy» → 8 đường nhập phải
//     NHÌN THẤY được, nhưng không phải 8 dòng ngang hàng.

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/tab_accent.dart';

String _read(String p) => File(p).readAsStringSync();

/// Bỏ dòng comment để pin trên CODE, không pin trên lời giải thích.
String _code(String p) => _read(p)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('TAB-ACCENT-001 — accent theo tab', () {
    test('ngoài tab → null; surfaceTint rơi về jade (không phải màu lạ)', () {
      const scope = TabAccentScope(accent: null, child: SizedBox.shrink());
      expect(scope.accent, isNull);
      expect(scope.updateShouldNotify(
        TabAccentScope(accent: const Color(0xFF2196F3), child: SizedBox.shrink()),
      ), isTrue);
      expect(
        scope.updateShouldNotify(
          const TabAccentScope(accent: null, child: SizedBox.shrink()),
        ),
        isFalse,
        reason: 'Không đổi accent thì không được rebuild cả cây con',
      );
    });

    test('jade vẫn là mặc định toàn cục — quy tắc nằm ở MỘT nơi', () {
      final src = _code('lib/core/theme/tab_accent.dart');
      expect(src.contains('maybeOf(context) ?? AppColors.jade'), isTrue,
          reason: 'surfaceTintOf phải là nơi duy nhất quyết định fallback');
      expect(AppColors.jade, const Color(0xFF53D6BD));
    });

    test('mọi sheet/dialog đi qua host kính đều nhận accent của tab', () {
      final host = _code('lib/core/theme/glass_modal.dart');
      expect(host.contains('TabAccentScope.surfaceTintOf(context)'), isTrue,
          reason: 'Chỉ cần một chỗ này ⇒ >100 call site không phải sửa');
    });

    test('shell phát accent của tab đang mở xuống cả cây', () {
      final shell = _code('lib/screens/main_shell.dart');
      expect(shell.contains('TabAccentScope('), isTrue);
      expect(shell.contains('accent: _currentAccent'), isTrue);
      // Scope phải BAO Scaffold, không nằm trong một nhánh — nếu không thì
      // sheet mở từ nhánh khác lại rơi về jade.
      final scopeAt = shell.indexOf('TabAccentScope(');
      final scaffoldAt = shell.indexOf('Scaffold(', scopeAt);
      expect(scaffoldAt, greaterThan(scopeAt));
    });

    test('bề mặt của Sara KHÔNG lấy màu tab — jade là độc quyền', () {
      final sheet = _code('lib/features/mascot/widgets/mascot_chat_sheet.dart');
      final flat = sheet.replaceAll(RegExp(r'\s+'), ' ');
      expect(flat.contains('TabAccentScope( accent: null'), isTrue,
          reason: 'Nếu không chặn, mở Sara ở tab Đọc thì Sara thành xanh dương');
    });
  });

  group('READ-IMPORT-002 — tám đường nhập, hai tầng', () {
    late String sheet;
    setUp(() => sheet = _code('lib/screens/read_mode/widgets/library_add_sheet.dart'));

    test('có đủ 8 callback — không đường nào bị bỏ lại trong drawer', () {
      for (final cb in [
        'onPickLocalText',
        'onScanOcr',
        'onAddManualText',
        'onOpenCloud',
        'onOpenYoutube',
        'onSaveToCloud',
        'onUpdateCloud',
        'onPickPdf',
      ]) {
        expect(sheet.contains(cb), isTrue, reason: 'Thiếu đường nhập: $cb');
      }
    });

    test('bốn nguồn chính là ô lớn; phần phụ gập mặc định', () {
      expect(sheet.contains('_PrimaryGrid'), isTrue);
      expect(sheet.contains('bool _showMore = false'), isTrue,
          reason: 'Mở sẵn phần phụ = lại thành danh sách 8 dòng');
      expect(sheet.contains('_MoreSources'), isTrue);
      expect(sheet.contains("'Nguồn khác'"), isTrue);
    });

    test('PDF là biến thể của «Chọn tệp», không phải ô thứ năm', () {
      // Trong lưới chính không được có nhãn PDF…
      final gridStart = sheet.indexOf('final primary = <_AddSource>[');
      final gridEnd = sheet.indexOf('];', gridStart);
      final grid = sheet.substring(gridStart, gridEnd);
      expect(grid.contains('onPickPdf'), isFalse,
          reason: 'PDF cạnh tranh ngang «Chọn tệp» là lý do sheet cũ rối');
      // …nhưng vẫn phải với tới được, dưới dạng hành động phụ.
      expect(sheet.contains('Chỉ mở PDF'), isTrue);
    });

    test('đóng sheet TRƯỚC rồi mới chạy hành động', () {
      // Pop sau khi mở màn khác ⇒ hai lớp chồng nhau, back hai lần.
      final runAt = sheet.indexOf('void _run(_AddSource source)');
      expect(runAt, greaterThan(0));
      final body = sheet.substring(runAt, runAt + 700);
      final popAt = body.indexOf('maybePop');
      final tapAt = body.indexOf('source.onTap()');
      expect(popAt, greaterThan(0));
      expect(tapAt, greaterThan(popAt), reason: 'Thứ tự pop-then-run là bắt buộc');
    });

    test('OCR không mời người dùng bấm vào nút chết', () {
      final screen = _code('lib/screens/read_mode/widgets/library_screen.dart');
      expect(
        screen.contains('OcrService.instance.isAvailable ? _handleScanOcr : null'),
        isTrue,
        reason: 'Máy không có ML Kit ⇒ không hiện ô «Quét ảnh»',
      );
      expect(screen.contains('_handleOpenYoutube'), isTrue);
      expect(screen.contains('_handleSaveToCloud'), isTrue);
      expect(screen.contains('_handleUpdateCloud'), isTrue);
    });

    test('«Cập nhật Cloud» không âm thầm ghi đè khi chưa gắn Cloud', () {
      final screen = _code('lib/screens/read_mode/widgets/library_screen.dart');
      final at = screen.indexOf('Future<void> _handleUpdateCloud()');
      final body = screen.substring(at, at + 900).replaceAll(RegExp(r'\s+'), ' ');
      expect(body.contains('tp.currentCloudId'), isTrue);
      expect(body.contains('cloudId == null'), isTrue);
      expect(body.contains('return;'), isTrue,
          reason: 'Chưa gắn Cloud ⇒ nói rõ rồi dừng, không tự tạo bản mới');
    });

    test('sheet nhập lấy màu của tab đang mở', () {
      expect(sheet.contains('TabAccentScope.surfaceTintOf(context)'), isTrue);
    });
  });
}
