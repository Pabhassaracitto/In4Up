// Thẻ bài màn Viết phải chọn theo KIỂU BÀI, không theo chuỗi `if/else`.
//
// Vì sao có test này: owner chốt nguyên tắc «mỗi tiện ích là một đối tượng,
// không phải một nhánh `if`». Màn Viết từng có đúng một chỗ trái nguyên tắc đó:
// 5 nhánh `if / else if / else` liên tiếp để chọn thẻ bài (Chép · Điền từ ·
// Chọn đáp án · Viết lại ý · Tóm tắt ngắn · Luyện dịch). Thêm kiểu bài thứ 7 mà
// quên nhánh thì nó **im lặng** rơi vào thẻ cloze.
//
// Nay chọn bằng `switch` trên chính đối tượng kiểu: thiếu nhánh là lỗi biên
// dịch, không phải lỗi lúc chạy. Test này giữ điều đó — và giữ luôn việc
// `switch` phủ đủ 6 giá trị enum (hai giá trị cloze dùng chung một thẻ).
//
// Source-pin ⇒ chạy trên CI, không cần widget tree.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _code(String path) => File(path)
    .readAsStringSync()
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  const screen = 'lib/screens/read_mode/write_studio_screen.dart';

  test('màn Viết: thẻ bài chọn bằng switch, không còn chuỗi else-if', () {
    final code = _code(screen);
    expect(
      code.contains('else if (_exerciseType =='),
      isFalse,
      reason: 'chuỗi `else if (_exerciseType == …)` đã bị thay bằng '
          '`_buildExerciseCard` (switch) — đừng đưa nhánh if trở lại',
    );
    expect(
      code.contains(' Widget _buildExerciseCard(TextProvider textProvider, '
          'TextItem currentLine) =>'),
      isTrue,
      reason: 'phải có hàm chọn thẻ bài duy nhất theo kiểu',
    );
    expect(
      code.contains('_buildExerciseCard(textProvider, currentLine!)'),
      isTrue,
      reason: 'chỗ vẽ bài phải gọi hàm chọn thẻ, không tự rẽ nhánh',
    );
  });

  test('màn Viết: switch phủ đủ 6 kiểu bài', () {
    final code = _code(screen);
    for (final kind in <String>[
      '_WriteExerciseType.dictation',
      '_WriteExerciseType.rewrite',
      '_WriteExerciseType.summary',
      '_WriteExerciseType.translate',
      '_WriteExerciseType.clozeInput',
      '_WriteExerciseType.clozeChoice',
    ]) {
      expect(
        code.contains(kind),
        isTrue,
        reason: '$kind phải xuất hiện trong mã (switch chọn thẻ bài)',
      );
    }
  });
}
