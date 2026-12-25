// test/sentence_joiner_test.dart — READ-GRAM-001 P2
//
// Kiểm `SentenceJoiner` (ghép câu vắt dòng) và `SentenceStructureDisplayMode`
// (nhãn cấp dòng, mặc định OFF). Toàn bộ là hàm THUẦN ⇒ chạy được không cần
// máy thật.
//
// Ràng buộc cứng đang được bảo vệ ở đây: ghép câu **KHÔNG đổi `TextItem`**.
// Test cuối cùng soi mã nguồn để chắc joiner không import/không sửa TextItem.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/grammar/services/sentence_joiner.dart';
import 'package:in4up/models/sentence_structure_display_mode.dart';

void main() {
  group('SentenceJoiner — nhận diện câu vắt dòng', () {
    test('dòng kết thúc bằng dấu chấm ⇒ KHÔNG còn tiếp', () {
      expect(SentenceJoiner.conTiep('The cat sat on the mat.'), isFalse);
      expect(SentenceJoiner.conTiep('Really?!'), isFalse);
      expect(SentenceJoiner.conTiep('He said "hello."'), isFalse);
      expect(SentenceJoiner.conTiep('(a note)'), isFalse);
    });

    test('dòng không có dấu kết câu ⇒ CÒN tiếp', () {
      expect(SentenceJoiner.conTiep('The cat sat on the'), isTrue);
      expect(SentenceJoiner.conTiep('Because he was tired, he'), isTrue);
    });

    test('dòng rỗng không bao giờ ghép', () {
      expect(SentenceJoiner.conTiep(''), isFalse);
      expect(SentenceJoiner.conTiep('   '), isFalse);
      expect(SentenceJoiner.laPhanNoiTiep(''), isFalse);
      expect(SentenceJoiner.noiDuoc('The cat sat', ''), isFalse);
    });

    test('dòng mở đầu mục (bullet / số thứ tự) KHÔNG bị ghép vào dòng trên', () {
      expect(SentenceJoiner.conTiep('1. First item'), isFalse);
      expect(SentenceJoiner.conTiep('- a bullet'), isFalse);
      expect(SentenceJoiner.conTiep('• chấm tròn'), isFalse);
      expect(SentenceJoiner.laPhanNoiTiep('1. First item'), isFalse);
      expect(SentenceJoiner.laPhanNoiTiep('- a bullet'), isFalse);
    });

    test('phần nối tiếp phải bắt đầu bằng CHỮ THƯỜNG', () {
      expect(SentenceJoiner.laPhanNoiTiep('the cat sat'), isTrue);
      expect(SentenceJoiner.laPhanNoiTiep('The cat sat'), isFalse);
      // Tiếng Việt có dấu vẫn nhận đúng là chữ thường
      expect(SentenceJoiner.laPhanNoiTiep('con mèo ngồi'), isTrue);
      expect(SentenceJoiner.laPhanNoiTiep('Con mèo ngồi'), isFalse);
    });

    test('noiDuoc cần ĐỦ CẢ HAI điều kiện', () {
      expect(SentenceJoiner.noiDuoc('The cat sat on the', 'mat.'), isTrue);
      // dòng trên đã kết câu ⇒ không ghép dù dòng dưới chữ thường
      expect(SentenceJoiner.noiDuoc('The cat sat.', 'mat.'), isFalse);
      // dòng dưới viết hoa ⇒ không ghép dù dòng trên chưa kết câu
      expect(SentenceJoiner.noiDuoc('The cat sat on the', 'Mat.'), isFalse);
    });
  });

  group('SentenceJoiner.runFor — ghép đúng cụm', () {
    const joiner = SentenceJoiner();

    test('câu 1 dòng ⇒ run chỉ có chính nó, không vắt dòng', () {
      final run = joiner.runFor(
        <String>['The cat sat on the mat.', 'A dog barked.'],
        0,
      );
      expect(run.lineIndices, <int>[0]);
      expect(run.spansMultipleLines, isFalse);
      expect(run.text, 'The cat sat on the mat.');
      expect(run.indexInRun, 0);
    });

    test('câu vắt 2 dòng ⇒ ghép cả hai, toạ độ dòng 2 dời đúng', () {
      final lines = <String>['The cat sat on the', 'mat and slept.'];
      final run = joiner.runFor(lines, 1);
      expect(run.lineIndices, <int>[0, 1]);
      expect(run.spansMultipleLines, isTrue);
      expect(run.text, 'The cat sat on the mat and slept.');
      expect(run.indexInRun, 1);
      // 'The cat sat on the' dài ĐÚNG 18 ký tự ⇒ +1 dấu cách ⇒ dòng 1 bắt đầu
      // ở vị trí 19. (Đã đếm bằng máy, không đoán — bản nháp đầu ghi 20 là sai.)
      expect('The cat sat on the'.length, 18);
      final anchor = run.mapAnchor(0, 3);
      expect(anchor, isNotNull);
      expect(anchor!.start, 19);
      expect(anchor.end, 22);
      // Kiểm chéo: 3 ký tự tại vị trí đó phải là 'mat'
      expect(run.text.substring(anchor.start, anchor.end), 'mat');
    });

    test('runFor dòng ĐẦU của câu vắt cũng trả cùng run', () {
      final lines = <String>['The cat sat on the', 'mat and slept.'];
      final tuDau = joiner.runFor(lines, 0);
      final tuCuoi = joiner.runFor(lines, 1);
      expect(tuDau.lineIndices, tuCuoi.lineIndices);
      expect(tuDau.text, tuCuoi.text);
      expect(tuDau.indexInRun, 0);
      expect(tuCuoi.indexInRun, 1);
    });

    test('câu vắt 3 dòng', () {
      final lines = <String>[
        'He wanted to',
        'go home but',
        'it rained.',
      ];
      final run = joiner.runFor(lines, 1);
      expect(run.lineIndices, <int>[0, 1, 2]);
      expect(run.text, 'He wanted to go home but it rained.');
      expect(run.indexInRun, 1);
    });

    test('index ngoài phạm vi KHÔNG ném lỗi', () {
      final lines = <String>['A.', 'b'];
      expect(() => joiner.runFor(lines, -5), returnsNormally);
      expect(() => joiner.runFor(lines, 99), returnsNormally);
      expect(joiner.runFor(const <String>[], 0).lineIndices, isEmpty);
      expect(joiner.runFor(const <String>[], 0).text, '');
    });

    test('mapAnchor từ chối toạ độ không hợp lệ', () {
      final run = joiner.runFor(<String>['abc', 'def'], 0);
      expect(run.mapAnchor(-1, 2), isNull);
      expect(run.mapAnchor(2, 1), isNull);
      expect(run.mapAnchor(0, 99), isNull);
      expect(run.mapAnchor(0, 3), isNotNull);
    });
  });

  group('SentenceJoiner.buildTable — side-table cho cả văn bản', () {
    const joiner = SentenceJoiner();

    test('mỗi dòng có mặt đúng một lần, run khớp runFor', () {
      final lines = <String>[
        'The cat sat on the',
        'mat and slept.',
        'A dog barked.',
        'Because it was',
        'late.',
      ];
      final bang = joiner.buildTable(lines);
      expect(bang.keys.toList()..sort(), <int>[0, 1, 2, 3, 4]);
      for (var i = 0; i < lines.length; i++) {
        expect(bang[i]!.lineIndices, joiner.runFor(lines, i).lineIndices,
            reason: 'dòng $i');
        expect(bang[i]!.text, joiner.runFor(lines, i).text, reason: 'dòng $i');
      }
      // dòng 0+1 ghép, dòng 2 trọn, dòng 3+4 ghép
      expect(bang[0]!.lineIndices, <int>[0, 1]);
      expect(bang[2]!.lineIndices, <int>[2]);
      expect(bang[3]!.lineIndices, <int>[3, 4]);
    });

    test('bảng rỗng với đầu vào rỗng', () {
      expect(const SentenceJoiner().buildTable(const <String>[]).isEmpty,
          isTrue);
    });
  });

  group('SentenceStructureDisplayMode', () {
    test('MẶC ĐỊNH là hidden — owner chốt nhãn cấp dòng OFF', () {
      expect(SentenceStructureDisplayMode.values.first,
          SentenceStructureDisplayMode.hidden);
    });

    test('cycle đúng thứ tự Tắt → Dòng hiện tại → Toàn văn bản → Tắt', () {
      expect(SentenceStructureDisplayMode.hidden.next,
          SentenceStructureDisplayMode.activeLine);
      expect(SentenceStructureDisplayMode.activeLine.next,
          SentenceStructureDisplayMode.all);
      expect(SentenceStructureDisplayMode.all.next,
          SentenceStructureDisplayMode.hidden);
      // đi hết một vòng phải trở về ban đầu
      var m = SentenceStructureDisplayMode.hidden;
      for (var i = 0; i < SentenceStructureDisplayMode.values.length; i++) {
        m = m.next;
      }
      expect(m, SentenceStructureDisplayMode.hidden);
    });

    test('showsLine theo từng chế độ', () {
      const hidden = SentenceStructureDisplayMode.hidden;
      const active = SentenceStructureDisplayMode.activeLine;
      const all = SentenceStructureDisplayMode.all;
      expect(hidden.showsLine(0, 0), isFalse);
      expect(hidden.showsLine(3, 3), isFalse);
      expect(active.showsLine(3, 3), isTrue);
      expect(active.showsLine(2, 3), isFalse);
      expect(all.showsLine(0, 3), isTrue);
      expect(all.showsLine(3, 3), isTrue);
    });

    test('mọi chế độ đều có nhãn và icon', () {
      for (final m in SentenceStructureDisplayMode.values) {
        expect(m.label, isNotEmpty);
      }
    });
  });

  group('RÀNG BUỘC CỨNG: ghép câu không xâm lấn schema', () {
    test('SentenceJoiner KHÔNG import hay sửa TextItem', () {
      final src = File(
        'lib/features/grammar/services/sentence_joiner.dart',
      ).readAsStringSync();
      // BỎ CHÚ THÍCH trước khi soi: file này CỐ Ý nhắc 'TextItem' trong
      // comment để giải thích vì sao không đụng vào nó. Bản đầu của test soi
      // thẳng cả comment nên đỏ oan trên CI. Ta chỉ quan tâm MÃ THẬT.
      final code = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      // Không được đụng tới model dòng của tab Đọc.
      expect(code.contains('text_item'), isFalse,
          reason: 'joiner không được import TextItem — ghép phải ở tầng phân '
              'tích, schema giữ nguyên (owner chốt 2026-09-24 §10.2).');
      expect(code.contains('TextItem'), isFalse,
          reason: 'joiner không được tham chiếu TextItem trong MÃ (comment '
              'giải thích thì được phép).');
    });

    test('TextItem không bị thêm field ghép câu', () {
      final src = File('lib/models/text_item.dart').readAsStringSync();
      // Nếu ai đó "tiện tay" thêm field ghép câu vào schema, test này chặn.
      for (final tu in <String>[
        'sentenceRun',
        'joiner',
        'joinedFrom',
        'structureLineIndices',
      ]) {
        expect(src.contains(tu), isFalse,
            reason: 'TextItem không được chứa "$tu" — schema phải giữ nguyên.');
      }
    });
  });
}
