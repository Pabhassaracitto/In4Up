// test/perf/text_load_gate_test.dart
//
// PERF-001-D — rà PR #422: "giữ đúng tài liệu khi parse async".
//
// Vấn đề HUB nêu: `loadTextFile()` có `await` phần nặng (parse LRC / chia dòng
// trong isolate) TRƯỚC khi commit. Lượt cũ hoàn tất sau lượt mới sẽ ghi đè tài
// liệu mới — sai nội dung, sai `_setSourceMeta`, sai "mở lại".
//
// Test này có 2 lớp:
//   1. UNIT test cho `TextLoadGate` (thuần Dart, tất định, không plugin):
//      token cũ KHÔNG còn hiện hành sau khi có lượt mới — đúng ngữ nghĩa
//      "request cũ hoàn tất sau ⇒ bỏ".
//   2. SOURCE-SCAN: `TextProvider.loadTextFile` thật sự mở thế hệ, kiểm lại
//      SAU MỌI await (exists / manifest OCR / readAsBytes / parse LRC /
//      split), có điểm chặn cuối ngay trước `_setSourceMeta`, `_preParsedLrc`
//      bị ràng buộc theo thế hệ, và `_useAutoSplit` được kiểm lại sau await.
//      (Source-scan không thay test tích hợp; nó chỉ chặn việc xoá mất chốt.)
//
// Chạy:  flutter test test/perf/text_load_gate_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/text_load_gate.dart';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'Thiếu file: $path');
  return file.readAsStringSync();
}

void main() {
  group('TextLoadGate — ngữ nghĩa thế hệ', () {
    test('lượt đầu hiện hành; mở lượt mới ⇒ token cũ hết hiệu lực', () {
      final gate = TextLoadGate();
      expect(gate.current, 0);

      final a = gate.begin();
      expect(a, 1);
      expect(gate.isCurrent(a), isTrue);

      final b = gate.begin(); // người dùng mở file khác
      expect(b, 2);
      expect(gate.isCurrent(a), isFalse,
          reason: 'lượt cũ hoàn tất sau KHÔNG được commit');
      expect(gate.isCurrent(b), isTrue);
    });

    test('mô phỏng đảo thứ tự hoàn tất: A chậm, B nhanh ⇒ chỉ B được commit', () async {
      final gate = TextLoadGate();
      final committed = <String>[];

      Future<void> load(String name, Duration slow) async {
        final token = gate.begin();
        await Future<void>.delayed(slow); // parse isolate
        if (!gate.isCurrent(token)) return; // chốt đã thêm
        committed.add(name);
      }

      final slowLoad = load('A.txt', const Duration(milliseconds: 30));
      final fastLoad = load('B.txt', Duration.zero);
      await Future.wait([slowLoad, fastLoad]);

      expect(committed, ['B.txt'],
          reason: 'A mở trước nhưng xong sau ⇒ phải bị bỏ, không ghi đè B');
    });

    test('cùng một lượt gọi begin() 2 lần là 2 thế hệ khác nhau (không tự huỷ)', () {
      final gate = TextLoadGate();
      final a = gate.begin();
      final b = gate.begin();
      expect(a, isNot(b));
      expect(gate.isCurrent(a), isFalse);
      expect(gate.isCurrent(b), isTrue);
    });

    test('token không bao giờ tái sử dụng (đếm tăng đơn điệu)', () {
      final gate = TextLoadGate();
      final seen = <int>{};
      for (var i = 0; i < 50; i++) {
        final t = gate.begin();
        expect(seen.add(t), isTrue, reason: 'token $t bị lặp lại');
      }
      expect(gate.current, 50);
    });
  });

  group('TextProvider — chốt thế hệ đã nối (source-scan)', () {
    const provider = 'lib/providers/text_provider.dart';

    test('loadTextFile mở thế hệ ở đầu lượt', () {
      final source = _read(provider);
      final start = source.indexOf('Future<bool> loadTextFile(');
      expect(start, greaterThan(0));
      final body = source.substring(start, start + 400);
      expect(body.contains('_loadGate.begin()'), isTrue,
          reason: 'mỗi lượt nạp phải mở một thế hệ');
    });

    test('mỗi await trong loadTextFile đều có chốt thế hệ (≥5 điểm kiểm)', () {
      final source = _read(provider);
      final checks = 'if (!_loadGate.isCurrent(loadToken)) return false;'
          .allMatches(source)
          .length;
      // 5 await/điểm chạm state: exists() · manifest OCR · readAsBytes() ·
      // parse LRC off-thread · split off-thread. Ít hơn 5 nghĩa là ai đó đã
      // xoá mất một chốt ⇒ race quay lại (HUB nêu ở rà PR #422).
      expect(checks, greaterThanOrEqualTo(5),
          reason: 'thiếu chốt thế hệ sau một await (thực tế: $checks)');
      // Chốt CUỐI ngay trước khi ghi metadata — không nhánh nào lọt.
      final commit = source.indexOf(
          '_setSourceMeta(sourceType: TextSourceType.localFile, localPath: path)');
      expect(commit, greaterThan(0));
      final before = source.substring(commit - 400, commit);
      expect(before.contains('_loadGate.isCurrent(loadToken)'), isTrue,
          reason: 'phải có điểm chặn cuối ngay trước _setSourceMeta');
    });

    test('`_preParsedLrc` bị ràng buộc theo thế hệ (không dùng chung giữa lượt)',
        () {
      final source = _read(provider);
      expect(source.contains('_preParsedLrcGen'), isTrue,
          reason: 'phải ghi kèm thế hệ khi đặt _preParsedLrc');
      expect(
        source.contains(
            'preParsedGen == _loadGate.current ? _preParsedLrc : null'),
        isTrue,
        reason: 'chỉ tiêu thụ _preParsedLrc khi đúng thế hệ hiện hành',
      );
    });

    test('MỌI cửa vào thay tài liệu đều mở thế hệ mới (HUB rà #422)', () {
      // HUB nêu: nếu người dùng thay tài liệu qua `loadFromString` (Web/PDF/
      // Cabin) hay `clearText()` trong lúc `loadTextFile` đang chờ isolate thì
      // token KHÔNG đổi ⇒ lượt cũ vẫn ghi đè. Vì vậy các cửa vào này phải mở
      // thế hệ mới TRƯỚC khi chạm state.
      final source = _read(provider);
      const entries = <String>[
        'void loadText(',
        'void loadFromString(',
        'void clearText(',
        'void loadFromSttResult(',
        'void loadFromLines(',
      ];
      for (final sig in entries) {
        final at = source.indexOf(sig);
        expect(at, greaterThan(0), reason: 'không thấy $sig');
        final head = source.substring(at, (at + 600).clamp(0, source.length));
        expect(head.contains('_invalidateInFlightLoads()'), isTrue,
            reason: '$sig phải mở thế hệ nạp mới (huỷ lượt đang chờ)');
      }
    });

    test('cấu hình `_useAutoSplit` được kiểm lại sau await', () {
      final source = _read(provider);
      expect(source.contains('autoSplitAtStart'), isTrue,
          reason: 'phải chụp cấu hình trước await');
      expect(
        source.contains('autoSplitAtStart == _useAutoSplit ? splitOffThread : null'),
        isTrue,
        reason: 'đổi cấu hình giữa lúc parse ⇒ bỏ kết quả isolate cũ',
      );
    });
  });
}
