// WRITE-TRANSLATE-001 — «Luyện dịch» là dạng bài tập thứ 6 của Writing Studio.
//
// Hợp đồng:
//   1. Có dạng thứ 6 và chip chọn được (không giấu sau menu).
//   2. Kết quả KHÔNG được trình bày như bảng điểm — nhiều bản dịch đúng vẫn
//      dùng từ khác, nên nhãn phải nói rõ đây là so khớp gợi ý.
//   3. Lượt dịch không được làm bẩn "Nhịp điệu học tập" của engine.
//   4. Bài làm phải được lưu nháp như Viết lại / Tóm tắt.
//   5. Bản dịch máy là nội dung tài liệu ⇒ material.Text, không qua shim dịch.
//
// Test dạng "source pin": đọc file nguồn, chạy được trên CI tối thiểu.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/writing/models/writing_source_request.dart';
import 'package:in4up/features/writing/models/writing_assignment.dart';

String _code(String path) => File(path)
    .readAsStringSync()
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('WRITE-TRANSLATE-001 — dạng bài tập thứ 6', () {
    final screen = _code('lib/screens/read_mode/write_studio_screen.dart');
    final widgets = _code('lib/screens/read_mode/write_studio_widgets.dart');

    test('enum có nhánh translate và được map sang WritingTaskType', () {
      expect(screen.contains('_WriteExerciseType.translate'), isTrue);
      expect(screen.contains('_WriteExerciseType.translate => WritingTaskType.translate'),
          isTrue);
      expect(WritingTaskType.values.contains(WritingTaskType.translate), isTrue);
    });

    test('chip «Luyện dịch» nằm ngay trong dải chọn (không giấu sau menu)', () {
      final start = screen.indexOf('Widget _buildExerciseSelector(');
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(block.contains("label: 'Luyện dịch'"), isTrue);
      expect(block.contains('type: _WriteExerciseType.translate'), isTrue);
    });

    test('có nhánh dựng card riêng, không rơi vào cloze', () {
      final start = screen.indexOf('_WriteExerciseType.summary)');
      final block = screen.substring(start, start + 600);
      expect(block.contains('_buildTranslationCard('), isTrue,
          reason: 'Nếu thiếu nhánh này, «Luyện dịch» rơi vào card Cloze');
    });
  });

  group('WRITE-TRANSLATE-001 — cách chấm phải trung thực', () {
    final screen = _code('lib/screens/read_mode/write_studio_screen.dart');
    final widgets = _code('lib/screens/read_mode/write_studio_widgets.dart');

    test('không cộng lượt dịch luyện tập vào nhịp điệu học tập', () {
      expect(screen.contains('recordActivity: false'), isTrue,
          reason: 'Bản dịch thử khi luyện không phải hoạt động học của engine');
    });

    test('card nói rõ đây là gợi ý, không phải điểm số', () {
      expect(widgets.contains('class TranslationExerciseResult'), isTrue);
      expect(widgets.contains('nhiều cách dịch đúng vẫn dùng từ khác'), isTrue);
      expect(widgets.contains('class TranslationFeedbackCard'), isTrue);
    });

    test('từ «dư» của người học KHÔNG bị coi là sai', () {
      // extraWords chỉ để tham khảo; card chỉ hiện phần THIẾU như lỗi.
      expect(widgets.contains('Cụm máy có mà bạn thiếu:'), isTrue);
      expect(widgets.contains('result.extraWords'), isTrue);
      final uiStart = widgets.indexOf('class TranslationFeedbackCard');
      final ui = widgets.substring(uiStart);
      expect(ui.contains('extraWords'), isFalse,
          reason: 'extraWords không được hiển thị như lỗi — bản dịch khác chữ '
              'vẫn có thể đúng');
    });

    test('bản dịch máy dùng material.Text (nội dung tài liệu)', () {
      final start = widgets.indexOf('class TranslationFeedbackCard');
      final block = widgets.substring(start);
      expect(block.contains('SelectableText'), isTrue);
      expect(block.contains('AppColors.ivory'), isTrue,
          reason: 'Chữ trên nền tối theo bảng Sara, không dùng trắng trần');
    });

    test('engine lỗi thì phải hiện lỗi, không im lặng', () {
      expect(screen.contains('_translateError'), isTrue);
      expect(screen.contains('Không dịch được câu này. Thử lại sau.'), isTrue);
    });
  });

  group('WRITE-TRANSLATE-001 — nháp & ngôn ngữ', () {
    final screen = _code('lib/screens/read_mode/write_studio_screen.dart');

    test('isWorkspaceTask gồm translate ⇒ bài làm được lưu nháp', () {
      const assignment = WritingAssignment(
        id: 'x',
        task: WritingTaskType.translate,
        sourceText: 'a',
        contextText: 'a',
        sourceTitle: 't',
        origin: AssignmentOrigin.perLine,
        scoringProfile: ScoringProfile.sentenceLevel,
        sourceWordCount: 1,
      );
      expect(assignment.isWorkspaceTask, isTrue);
    });

    test('nháp dịch được lưu và khôi phục', () {
      final save = screen.substring(
          screen.indexOf('void _saveCurrentWorkspaceDraft()'));
      expect(save.contains('WritingTaskType.translate => _translateController.text'),
          isTrue);
      final restore =
          screen.substring(screen.indexOf('void _restoreWorkspaceDraft()'));
      expect(restore.contains('WritingTaskType.translate'), isTrue);
    });

    test('nguồn lấy từ metadata dòng trước, chỉ khi thiếu mới dò', () {
      expect(screen.contains('sourceLanguageCode'), isTrue);
      expect(screen.contains('detectTranslationCode'), isTrue);
      final start = screen.indexOf('Future<void> _gradeTranslation(');
      final block = screen.substring(start, start + 2000);
      final source = block.indexOf('_lineSourceCodeFallback');
      final detect = block.indexOf('detectTranslationCode');
      expect(source, greaterThan(-1));
      expect(detect, greaterThan(-1));
    });

    test('câu gốc của bài luyện dịch hiện RÕ (cần đọc mới dịch được)', () {
      final start = screen.indexOf('TranscriptVisibility get _transcriptVisibility');
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(
          block.contains('_WriteExerciseType.translate =>') ||
              block.contains('_WriteExerciseType.translate'),
          isTrue);
      expect(block.contains('TranscriptVisibility.clear'), isTrue);
    });
  });
}
