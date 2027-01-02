// Máy đo cổng «Nhận diện» — chấm KHÁCH QUAN, không có đường tự chấm.
//
// Trước tệp này, cổng «Nhận diện» bị ghi là *chưa có máy đo* (xem
// `understand_deep_sections.dart` — 3/5 cổng). Lý do cũ: repo chỉ có tra từ
// (`WordInsight`), mà tra được một từ không có nghĩa là đã nhận ra nó.
//
// Nay có đề khoét từ + hàm chấm. Hai tính chất phải giữ, và là hai thứ test này
// khoá lại:
//   1. Điểm chỉ phụ thuộc **phương án đã bấm** — không tham số nào cho người
//      học tự cho điểm (khác SM-2 của cổng «Nhớ», nơi `quality` là tự chấm).
//   2. **Chưa trả lời thì chưa có số đo** (`null`), không được coi là 0.0 — nếu
//      không, người chưa làm bài bị chấm là "không nhận diện được".
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/understand_mode/models/understand_recognition_probe.dart';

const _sentence = 'Mắt không đọc từng cụm. Nó nhảy qua chỗ neo.';

void main() {
  group('dựng đề từ một câu', () {
    test('đề dùng được: có chỗ khoét, có đáp án trong phương án', () {
      final probe = buildRecognitionProbe(_sentence);
      expect(probe, isNotNull);
      expect(probe!.isUsable, isTrue);
      expect(probe.prompt, contains('____'));
      expect(probe.prompt, isNot(equals(_sentence)));
      expect(probe.options.length, 4);
      expect(probe.options.map((o) => o.toLowerCase()),
          contains(probe.answer.toLowerCase()));
      expect(probe.correctIndex, greaterThanOrEqualTo(0));
      // Đáp án bị khoét khỏi đề: không được để lộ nguyên từ trong câu hỏi.
      expect(
        probe.prompt.toLowerCase().contains(' ${probe.answer.toLowerCase()} '),
        isFalse,
        reason: 'câu hỏi còn chứa nguyên đáp án ⇒ đề vô nghĩa',
      );
    });

    test('phương án không trùng nhau', () {
      final probe = buildRecognitionProbe(_sentence)!;
      final lower = probe.options.map((o) => o.toLowerCase()).toList();
      expect(lower.toSet().length, lower.length);
    });

    test('cùng một câu ⇒ cùng một đề (không ngẫu nhiên ⇒ test tái lập được)', () {
      final a = buildRecognitionProbe(_sentence)!;
      final b = buildRecognitionProbe(_sentence)!;
      expect(a.options, b.options);
      expect(a.answer, b.answer);
      expect(a.prompt, b.prompt);
    });

    test('câu rỗng hoặc quá ngắn ⇒ không dựng đề (thà nói chưa có)', () {
      expect(buildRecognitionProbe(''), isNull);
      expect(buildRecognitionProbe('   '), isNull);
      // 'Tôi' dài 3 nhưng 'đi' chỉ 2 ký tự ⇒ còn đúng 1 từ có nghĩa.
      expect(buildRecognitionProbe('Tôi đi'), isNull);
    });
  });

  group('chấm điểm — chỉ phụ thuộc phương án đã bấm', () {
    test('chọn đúng ⇒ 1.0, chọn sai ⇒ 0.0', () {
      final probe = buildRecognitionProbe(_sentence)!;
      expect(scoreRecognition(probe, probe.correctIndex), 1.0);
      final wrong = (probe.correctIndex + 1) % probe.options.length;
      expect(scoreRecognition(probe, wrong), 0.0);
    });

    test('chưa trả lời ⇒ null, KHÔNG phải 0.0', () {
      final probe = buildRecognitionProbe(_sentence)!;
      expect(scoreRecognition(probe, null), isNull);
    });

    test('chỉ số ngoài phạm vi ⇒ 0.0, không ném lỗi', () {
      final probe = buildRecognitionProbe(_sentence)!;
      expect(scoreRecognition(probe, -1), 0.0);
      expect(scoreRecognition(probe, probe.options.length + 5), 0.0);
    });

    test('đề hỏng (không có đáp án trong phương án) ⇒ không chấm được', () {
      const broken = RecognitionProbe(
        prompt: 'Mắt không đọc từng ____.',
        answer: 'cụm',
        options: <String>['a', 'b', 'c'],
      );
      expect(broken.isUsable, isFalse);
      expect(broken.correctIndex, -1);
      expect(scoreRecognition(broken, 0), isNull);
    });

    test('không có tham số tự chấm: điểm chỉ là hàm của (đề, chỉ số đã bấm)', () {
      final probe = buildRecognitionProbe(_sentence)!;
      // Cùng đề + cùng chỉ số ⇒ cùng điểm, bất kể "cảm giác" của người học.
      expect(
        scoreRecognition(probe, probe.correctIndex),
        scoreRecognition(probe, probe.correctIndex),
      );
      // Đổi chỉ số ⇒ đổi điểm, không có cách nào "xin" 1.0 mà không chọn đúng.
      expect(scoreRecognition(probe, probe.correctIndex), isNot(0.0));
    });
  });
}
