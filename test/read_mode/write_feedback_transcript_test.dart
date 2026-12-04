// WRITE-FEEDBACK-001/002 & WRITE-TRANSCRIPT-001 — hợp đồng của đợt sửa
// «Học bằng cách viết» do owner báo ngày 2026-11-24.
//
// Ba bất biến owner nêu, mỗi cái đều từng SAI trong bản trước:
//   1. «Hiện đáp án» bấm mà không có kết quả — nút chỉ bật một boolean rồi in
//      lại câu gốc, còn điểm số nằm ở nút khác, chỗ khác.
//   2. Cloze mặc định HIỆN RÕ cả câu ⇒ suy ra đáp án từ ngữ cảnh, mất thử thách.
//   3. Câu gốc không có nút nghe / làm mờ ngay cạnh chữ.
//
// Test dạng "source pin" như phần lớn audit trong repo: đọc file nguồn, không
// cần Flutter widget tree ⇒ chạy được trên CI tối thiểu.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/read_mode/write_studio_widgets.dart'
    show kSlowSpeakRate;

String _read(String path) => File(path).readAsStringSync();

String _code(String path) => _read(path)
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('WRITE-FEEDBACK-001 — «Hiện đáp án» phải chấm và chỉ ra chỗ sai', () {
    final screen = _code('lib/screens/read_mode/write_studio_screen.dart');
    final widgets = _code('lib/screens/read_mode/write_studio_widgets.dart');

    test('nút «Hiện đáp án» gọi chấm bài, không chỉ đảo boolean', () {
      final start = screen.indexOf("label: Text(_showAnswer ? 'Ẩn đáp án' : 'Hiện đáp án'),");
      expect(start, greaterThan(-1), reason: 'Không tìm thấy nút Hiện đáp án');
      // Nhìn ngược lên khối onPressed của đúng nút này.
      final block = screen.substring(start - 900, start);
      expect(block.contains('_scoreDictation()'), isTrue,
          reason: 'onPressed của «Hiện đáp án» phải chấm bài — đây là lỗi '
              'owner báo: «bấm hiện đáp án nhưng không thấy kết quả».');
    });

    test('diff nằm NGAY DƯỚI ô nhập, không phải cuối card', () {
      final input = screen.indexOf('controller: _dictationController,');
      final diff = screen.indexOf('AnswerDiffView(');
      final submit = screen.indexOf("label: const Text('Chấm nhanh'),");
      expect(input, greaterThan(-1));
      expect(diff, greaterThan(input),
          reason: 'AnswerDiffView phải đứng sau TextField (ngay dưới ô vừa gõ)');
      expect(diff, lessThan(submit),
          reason: 'Diff phải ở TRÊN hàng nút Chấm nhanh/Làm lại');
    });

    test('danh sách từ còn thiếu nằm trong chính ô đáp án (badge tự chấm)', () {
      expect(widgets.contains('final String? userAnswer;'), isTrue);
      // Chuỗi Dart trong mã nguồn: '${context.uiText('bạn:')} ${userAnswer!}'
      expect(
          widgets.contains(r"${context.uiText('bạn:')} ${userAnswer!}"),
          isTrue,
          reason:
              'Badge phải hiện bài làm của người học ngay dưới đáp án đúng');
      expect(widgets.contains('bool get _graded'), isTrue);
    });

    test('AnswerDiffView tô từ thiếu, không chỉ in lại cả câu', () {
      expect(widgets.contains('class AnswerDiffView'), isTrue);
      expect(widgets.contains('decorationStyle: TextDecorationStyle.dotted'),
          isTrue,
          reason: 'Từ còn thiếu phải được ĐÁNH DẤU, không phải in suông');
    });
  });

  group('WRITE-TRANSCRIPT-001 — câu gốc phải mờ sẵn, nghe được tại chỗ', () {
    final screen = _code('lib/screens/read_mode/write_studio_screen.dart');
    final widgets = _code('lib/screens/read_mode/write_studio_widgets.dart');

    test('mặc định theo BẢN CHẤT bài tập: Chép=ẩn, Cloze=mờ, Viết lại/Tóm tắt=rõ', () {
      final start = screen.indexOf('TranscriptVisibility get _transcriptVisibility');
      expect(start, greaterThan(-1));
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(
          block.contains(
              '_WriteExerciseType.dictation => TranscriptVisibility.hidden'),
          isTrue,
          reason: 'Chép chính tả mà hiện câu gốc thì thành bài nhìn-chép');
      expect(
          block.contains(
              '_WriteExerciseType.clozeInput ||'),
          isTrue);
      expect(block.contains('TranscriptVisibility.blurred'), isTrue,
          reason: 'Cloze phải mờ: đọc được cả câu là suy ra đáp án');
      expect(
          block.contains(
              '_WriteExerciseType.rewrite ||'),
          isTrue);
      expect(
          block.contains('TranscriptVisibility.clear'), isTrue,
          reason: 'Viết lại / Tóm tắt cần thấy câu gốc để viết');
      expect(screen.contains('if (override != null) return override;'), isTrue,
          reason: 'Lựa chọn của người dùng phải được tôn trọng trước');
    });

    test('ba mức rõ → mờ → ẩn, không phải hai', () {
      expect(widgets.contains('enum TranscriptVisibility'), isTrue);
      for (final level in ['clear', 'blurred', 'hidden']) {
        expect(widgets.contains('$level;') || widgets.contains('$level,'),
            isTrue,
            reason: 'Thiếu mức $level');
      }
      expect(widgets.contains('TranscriptVisibility get next'), isTrue);
    });

    test('thẻ câu gốc có ĐÚNG hai icon neo phải: nghe + đổi mức hiện', () {
      expect(widgets.contains('class TranscriptCard'), isTrue);
      expect(widgets.contains('_TranscriptIconButton'), isTrue);
      expect(widgets.contains('Icons.volume_up_rounded'), isTrue);
      // Nhấn giữ loa = đọc chậm.
      expect(widgets.contains('onLongPress: onListenSlow'), isTrue);
      expect(screen.contains('_speakCurrentLineSlowly'), isTrue);
      // Đặc tả §3 ghi 0.75×; bản đầu code ghi 0.7 vì tôi gõ lệch. Nay cả hai
      // cùng đọc từ `kSlowSpeakRate` — con số chỉ tồn tại ở MỘT chỗ.
      expect(kSlowSpeakRate, 0.75,
          reason: 'Đọc chậm phải đúng đặc tả docs/plans/'
              'DISCUSSION-read-tab-ux.md §3 (0.75×)');
      expect(screen.contains('const slow = kSlowSpeakRate;'), isTrue);
      expect(screen.contains('0.7'), isFalse,
          reason: 'Không còn số trần 0.7 trong logic đọc chậm');
    });

    test('đọc chậm TRẢ LẠI tốc độ cũ (không âm thầm đổi giọng tab Đọc)', () {
      final start = screen.indexOf('Future<void> _speakCurrentLineSlowly');
      expect(start, greaterThan(-1));
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(block.contains('setTtsSpeed(previousSpeed)'), isTrue);
      expect(block.contains('finally'), isTrue,
          reason: 'Phải trả tốc độ trong `finally` — lỗi TTS vẫn không được '
              'để tốc độ kẹt ở mức chậm');
    });

    test('mức mờ được RESET khi sang câu mới', () {
      final start = screen.indexOf('void _resetExerciseForLine(');
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(block.contains('_transcriptOverride = null'), isTrue,
          reason: 'Câu mới không được mang mức mờ của câu trước');
    });

    test('chấm/kiểm tra xong ⇒ câu gốc hiện rõ ngay (không bắt bấm thêm)', () {
      final graded =
          screen.split('_transcriptOverride = TranscriptVisibility.clear;').length - 1;
      expect(graded, greaterThanOrEqualTo(2),
          reason: 'Cả _scoreDictation và _checkCloze phải mở câu gốc khi chấm');
    });

    test('chữ trong câu KHÔNG đặt màu cứng — nếu không lớp mờ không ăn', () {
      final start = screen.indexOf('Widget _buildSentencePreview(');
      final block = screen.substring(start, screen.indexOf('\n  }\n', start));
      expect(block.contains('color: Colors.white'), isFalse,
          reason: 'Chữ trắng cứng trong Wrap sẽ đè lên lớp mờ của TranscriptCard');
    });

    test('mờ/ẩn không dùng ImageFilter (READ-TOOLBAR-001)', () {
      expect(widgets.contains('ImageFilter'), isFalse);
      expect(widgets.contains('BackdropFilter'), isFalse);
    });
  });

  group('READ-TRANSLATE-003 — nút Dịch ba trạng thái', () {
    final dock = _code('lib/screens/read_mode/widgets/read_bottom_dock.dart');

    test('chưa có bản dịch ⇒ bấm là DỊCH + HIỆN', () {
      expect(dock.contains('tp.translatedLineCount == 0'), isTrue);
      expect(dock.contains('unawaited(tp.translateAll());'), isTrue,
          reason: 'Owner đã cho phép dock tự gọi translateAll (không await ⇒ '
              'P0 không bị phá)');
    });

    test('đã có bản dịch ⇒ bấm là HIỆN, không gọi engine lại', () {
      final start = dock.indexOf("Key('read-bottom-dock-translate')");
      final block = dock.substring(start, start + 2000);
      // Nhánh HIỆN chỉ đổi chế độ hiển thị.
      expect(block.contains('TranslationDisplayMode.stackedBelow'), isTrue);
      // Lệnh gọi engine nằm trong nhánh `translatedLineCount == 0`.
      final guard = block.indexOf('tp.translatedLineCount == 0');
      final call = block.indexOf('unawaited(tp.translateAll());');
      expect(call, greaterThan(guard),
          reason: 'translateAll phải nằm SAU guard ⇒ chỉ chạy khi chưa dịch');
    });

    test('đang hiện ⇒ bấm là ẨN, giữ cache', () {
      final start = dock.indexOf("Key('read-bottom-dock-translate')");
      final block = dock.substring(start, start + 2000);
      final hide = block.indexOf('TranslationDisplayMode.hidden');
      final show = block.indexOf('tp.translatedLineCount == 0');
      expect(hide, greaterThan(-1));
      expect(hide, lessThan(show),
          reason: 'Nhánh ẩn phải đứng trước — đang hiện thì bấm là ẩn');
    });

    test('trạng thái đọc được KHÔNG chỉ bằng màu', () {
      expect(dock.contains('underline: tp.showTranslation'), isTrue,
          reason: 'Gạch chân = «đang hiện», dấu hiệu không phụ thuộc màu');
      expect(dock.contains("badge: (!tp.showTranslation && tp.translatedLineCount > 0)"),
          isTrue,
          reason: 'Chấm jade = «đã có bản dịch, đang ẩn»');
      expect(dock.contains('badgeColor: AppColors.jade'), isTrue);
    });

    test('vẫn giữ 5 cụm Apple HIG + cấm animation GPU', () {
      for (final key in [
        "Key('read-bottom-dock-play')",
        "Key('read-bottom-dock-expand')",
        "Key('read-bottom-dock-translate')",
        "Key('read-bottom-dock-ipa')",
        "Key('read-bottom-dock-display')",
        "Key('read-bottom-dock-tools')",
      ]) {
        expect(dock.contains(key), isTrue, reason: 'Thiếu $key');
      }
      for (final banned in [
        'AnimatedSize(',
        'AnimatedSlide(',
        'AnimatedOpacity(',
        'ClipRect(',
      ]) {
        expect(dock.contains(banned), isFalse, reason: 'Cấm $banned');
      }
    });
  });

  group('SHELL-MINI-002 — mini player không nằm dưới thanh nav', () {
    final shell = _code('lib/screens/main_shell.dart');

    test('mini player là một HÀNG trong bottomNavigationBar', () {
      final nav = shell.indexOf('bottomNavigationBar: Column(');
      expect(nav, greaterThan(-1),
          reason: 'Mini player phải xếp trên nav bằng Column ⇒ Flutter tự '
              'cộng chiều cao thật');
      final block = shell.substring(nav, nav + 400);
      expect(block.contains('_buildShellMiniPlayer(context)'), isTrue);
      expect(block.contains('_buildBottomNav(context)'), isTrue);
      // Mini player đứng TRƯỚC nav trong Column.
      expect(block.indexOf('_buildShellMiniPlayer'),
          lessThan(block.indexOf('_buildBottomNav')));
    });

    test('không còn hằng số ma thuật đoán chiều cao nav (74/78/66)', () {
      for (final magic in ['glassOn ? 74 : 8', '? 78.0 : 12.0', '? 66.0 : 0.0']) {
        expect(shell.contains(magic), isFalse,
            reason: 'Còn neo đáy đoán chiều cao: $magic');
      }
    });

    test('nav vẫn bọc SafeArea (SAFE-INSET-001 không bị phá)', () {
      final start = shell.indexOf('Widget _buildBottomNav(BuildContext context)');
      final block = shell.substring(start, start + 3000);
      expect(block.contains('SafeArea'), isTrue);
    });
  });
}
