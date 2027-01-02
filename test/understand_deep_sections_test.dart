import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/understand_mode/models/understand_deep_sections.dart';

void main() {
  group('5 cổng — cổng nào THẬT SỰ có máy đo', () {
    test('đủ 5 cổng, đúng thứ tự và nhãn', () {
      expect(kUnderstandGates.length, 5);
      expect(
        kUnderstandGates.map((g) => g.label).toList(),
        <String>['Nhận diện', 'Ngữ pháp', 'Nói lại', 'Dịch lại', 'Nhớ'],
      );
    });

    test('đúng 5/5 cổng có máy đo', () {
      expect(measuredGateCount, 5);
      expect(kUnderstandGates.where((g) => g.hasMeter).length, 5);
    });

    test('Nhận diện và Nhớ: mỗi cổng một máy đo KHÁC nhau, có phạm vi', () {
      final recognise = kUnderstandGates
          .firstWhere((g) => g.gate == UnderstandGate.recognise);
      expect(recognise.meter, contains('scoreRecognition'));
      expect(recognise.unmeteredReason, isNull);

      final remember = kUnderstandGates
          .firstWhere((g) => g.gate == UnderstandGate.remember);
      expect(remember.meter, contains('scoreRecall'));
      expect(remember.unmeteredReason, isNull);
      // Nhớ là gợi nhớ tự do, không phải trắc nghiệm: hai cổng không dùng chung
      // một phép đo (nếu dùng chung thì "nhớ" chỉ là "nhận diện" đổi tên).
      expect(remember.meter, isNot(contains('scoreRecognition')));
      // Phạm vi phải nói ngay trong nhãn máy đo: nhớ TỨC THỜI, không phải dài hạn.
      expect(remember.meter, contains('TỨC THỜI'));
    });

    test('máy đo trỏ đúng tệp:dòng có thật trong repo', () {
      final byGate = <UnderstandGate, String?>{
        for (final g in kUnderstandGates) g.gate: g.meter,
      };
      expect(byGate[UnderstandGate.paraphrase],
          contains('shadowing_result.dart:47'));
      // ĐÍNH CHÍNH: `WriteScoreResult` chấm MỘT TỪ, không chấm câu dịch.
      expect(byGate[UnderstandGate.retranslate],
          contains('write_studio_widgets.dart:1218'));
      expect(byGate[UnderstandGate.grammar], contains('SentenceStructureService'));
      expect(
        byGate[UnderstandGate.recognise],
        contains('understand_recognition_probe.dart:54'),
      );
      expect(
        byGate[UnderstandGate.remember],
        contains('understand_recognition_probe.dart:156'),
      );
    });

    test('cổng có máy đo thì KHÔNG kèm lý do "chưa đo"', () {
      for (final gate in kUnderstandGates.where((g) => g.hasMeter)) {
        expect(gate.unmeteredReason, isNull);
      }
    });
  });

  group('Chứng cứ — mỗi khẳng định phải có nguồn', () {
    test('luôn đủ 6 dòng, id duy nhất, không dòng nào thiếu nguồn', () {
      final rows = buildUnderstandEvidence(sentenceText: 'hello');
      expect(rows.length, 6);
      expect(rows.map((r) => r.id).toSet().length, 6);
      for (final row in rows) {
        expect(row.source.trim(), isNotEmpty, reason: row.id);
      }
    });

    test('câu rỗng ⇒ chưa có; câu có chữ ⇒ đã kiểm + cắt ngắn ≤ 120 ký tự', () {
      final empty = buildUnderstandEvidence(sentenceText: '   ');
      expect(
        empty.firstWhere((r) => r.id == 'sentence').state,
        EvidenceState.missing,
      );

      final longText = 'a' * 300;
      final filled = buildUnderstandEvidence(sentenceText: longText);
      final row = filled.firstWhere((r) => r.id == 'sentence');
      expect(row.state, EvidenceState.verified);
      expect(row.detail!.length, lessThanOrEqualTo(120));
      expect(row.detail!.endsWith('…'), isTrue);
    });

    test('bản dịch: trống ⇒ chưa có; có ⇒ đã kiểm', () {
      final none = buildUnderstandEvidence(sentenceText: 'x', translation: '  ');
      expect(
        none.firstWhere((r) => r.id == 'translation').state,
        EvidenceState.missing,
      );
      final some = buildUnderstandEvidence(sentenceText: 'x', translation: 'y');
      expect(
        some.firstWhere((r) => r.id == 'translation').state,
        EvidenceState.verified,
      );
    });

    test('cấu trúc: chưa phân tích ⇒ chưa có; có giải thích ⇒ đã kiểm', () {
      final none = buildUnderstandEvidence(sentenceText: 'x');
      expect(
        none.firstWhere((r) => r.id == 'grammar').state,
        EvidenceState.missing,
      );
      final some = buildUnderstandEvidence(
        sentenceText: 'x',
        grammarExplanation: 'S + V + O',
      );
      final row = some.firstWhere((r) => r.id == 'grammar');
      expect(row.state, EvidenceState.verified);
      expect(row.detail, 'S + V + O');
    });

    test('âm thanh: không có ⇒ chưa có; có ⇒ đã kiểm và giữ nguyên đường dẫn',
        () {
      final none = buildUnderstandEvidence(sentenceText: 'x');
      expect(none.firstWhere((r) => r.id == 'audio').state,
          EvidenceState.missing);
      final some = buildUnderstandEvidence(
        sentenceText: 'x',
        audioPath: '/a/b.mp3',
      );
      final row = some.firstWhere((r) => r.id == 'audio');
      expect(row.state, EvidenceState.verified);
      expect(row.detail, '/a/b.mp3');
    });

    test('từ đã tra: chỉ đã kiểm khi thật sự đã tra trong phiên', () {
      expect(
        buildUnderstandEvidence(sentenceText: 'x')
            .firstWhere((r) => r.id == 'word')
            .state,
        EvidenceState.missing,
      );
      expect(
        buildUnderstandEvidence(sentenceText: 'x', wordLookedUp: true)
            .firstWhere((r) => r.id == 'word')
            .state,
        EvidenceState.verified,
      );
    });

    test('nguồn câu: gộp tiêu đề + tham chiếu + số dòng (1-based)', () {
      final rows = buildUnderstandEvidence(
        sentenceText: 'x',
        sourceTitle: 'Bài 3',
        sourceRef: 'p.12',
        sourceLineIndex: 3,
      );
      final row = rows.firstWhere((r) => r.id == 'provenance');
      expect(row.state, EvidenceState.verified);
      expect(row.detail, contains('Bài 3'));
      expect(row.detail, contains('p.12'));
      expect(row.detail, contains('dòng 4'));
    });

    test('không tự sinh trạng thái "assumed" — lời AI không được trộn', () {
      final rows = buildUnderstandEvidence(
        sentenceText: 'x',
        translation: 'y',
        grammarExplanation: 'z',
        audioPath: '/p.mp3',
        wordLookedUp: true,
        sourceTitle: 'bài',
      );
      expect(rows.any((r) => r.state == EvidenceState.assumed), isFalse);
      expect(rows.every((r) => r.state == EvidenceState.verified), isTrue);
    });
  });

  group('Kết tinh — câu tóm tắt', () {
    test('đầy đủ chứng cứ ⇒ 6/6 và 5/5 cổng', () {
      final rows = buildUnderstandEvidence(
        sentenceText: 'x',
        translation: 'y',
        grammarExplanation: 'z',
        audioPath: '/p.mp3',
        wordLookedUp: true,
        sourceTitle: 'bài',
      );
      final line = understandReadinessLine(rows);
      expect(line, contains('6/6 chứng cứ đã kiểm được'));
      expect(line, contains('5/5 cổng có máy đo'));
      expect(line, isNot(contains('chưa có')));
    });

    test('thiếu dữ liệu ⇒ nói thẳng còn bao nhiêu chưa có', () {
      final line = understandReadinessLine(
        buildUnderstandEvidence(sentenceText: 'x'),
      );
      expect(line, contains('1/6 chứng cứ đã kiểm được'));
      expect(line, contains('5 chưa có'));
    });
  });

  group('Số đo của phiên (khác tên máy đo)', () {
    UnderstandGateReading read(List<UnderstandGateReading> all, UnderstandGate gate) =>
        all.firstWhere((r) => r.gate == gate);

    test('đủ 5 dòng, đúng thứ tự cổng, dòng nào cũng có chữ giải thích', () {
      final readings = buildGateReadings(sentenceText: 'The old man gave his son');
      expect(readings.length, 5);
      expect(
        readings.map((r) => r.gate).toList(),
        kUnderstandGates.map((g) => g.gate).toList(),
      );
      for (final r in readings) {
        expect(r.note.trim(), isNotEmpty, reason: '${r.gate} phải nói vì sao');
      }
    });

    test('chưa đo thì KHÔNG được hiện 0.0 (0.0 = đã đo và trượt)', () {
      final readings = buildGateReadings(sentenceText: 'The old man gave his son');
      for (final gate in <UnderstandGate>[
        UnderstandGate.recognise,
        UnderstandGate.paraphrase,
        UnderstandGate.retranslate,
        UnderstandGate.remember,
      ]) {
        final r = read(readings, gate);
        expect(r.value, isNull, reason: '$gate chưa có số trong phiên Hiểu');
        expect(r.value, isNot(0.0));
        expect(r.hasValue, isFalse);
      }
    });

    test('nói lại / dịch lại: chỉ rõ đo ở màn nào', () {
      final readings = buildGateReadings(sentenceText: 'x y z');
      expect(read(readings, UnderstandGate.paraphrase).note, contains('Nói lại'));
      expect(read(readings, UnderstandGate.retranslate).note, contains('Viết'));
    });

    test('ngữ pháp: câu rỗng ⇒ chưa có số, nói rõ vì sao', () {
      final grammar = read(
        buildGateReadings(sentenceText: '   '),
        UnderstandGate.grammar,
      );
      expect(grammar.value, isNull);
      expect(grammar.note, contains('rỗng'));
    });

    test('ngữ pháp: ngôn ngữ chưa hỗ trợ ⇒ nói thẳng, không bịa số', () {
      final grammar = read(
        buildGateReadings(sentenceText: 'Chúng tôi học tiếng Anh mỗi ngày.'),
        UnderstandGate.grammar,
      );
      expect(grammar.value, isNull);
      expect(grammar.note, contains('precision-first'));
    });

    test('ngữ pháp: số đo luôn trong 0..1 và kèm nguồn khi có số', () {
      final grammar = read(
        buildGateReadings(sentenceText: 'The old man gave his son'),
        UnderstandGate.grammar,
      );
      if (grammar.value == null) {
        expect(grammar.note, contains('chưa nhận ra'));
      } else {
        expect(grammar.value, inInclusiveRange(0.0, 1.0));
        expect(grammar.note, contains('độ tin'));
      }
    });
  });
}
