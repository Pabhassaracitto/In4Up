// PLAN-065 §14 — nửa Outline của mindmap: chữ thụt lề ⇄ cây, và JSON
// additive (thiếu khóa mới không hỏng dữ liệu cũ).
// Phase 4b (S1) — round-trip @img/@aud + mô hình attach/detach, controller
// âm thanh (fake port) và seam picker (thuần Dart, không widget).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/features/mindmap/mind_media_picker.dart';
import 'package:in4up/features/mindmap/mind_node.dart';
import 'package:in4up/features/mindmap/mind_node_audio.dart';
import 'package:in4up/features/mindmap/mind_outline.dart';
import 'package:in4up/features/mindmap/mind_word_review.dart';
import 'package:in4up/models/word_entry.dart';

List<String> structureOf(MindNode node) {
  final out = <String>[];
  void walk(MindNode n, int depth) {
    out.add('${'  ' * depth}${n.text}');
    for (final c in n.children) {
      walk(c, depth + 1);
    }
  }

  walk(node, 0);
  return out;
}

WordEntry _s2Entry({
  String id = 'word-1',
  double understand = 0,
  double listen = 0,
  double read = 0,
  int reviews = 0,
}) {
  return WordEntry(
    id: id,
    word: 'serendipity',
    meaning: 'sự tình cờ may mắn',
    understandData: SkillReviewData(score: understand, totalReviews: reviews),
    listenData: SkillReviewData(score: listen, totalReviews: reviews),
    readData: SkillReviewData(score: read, totalReviews: reviews),
  );
}

void main() {
  group('parseMindOutline', () {
    test('tiêu đề mở nhánh, bullet thụt lề lồng dưới dòng trước', () {
      final root = parseMindOutline('Bài học', '''
# Phần một
- ý 1.1
  - ý 1.1.1
- ý 1.2
## Phần một A
ý thường 1.A.1
# Phần hai
''');
      expect(structureOf(root), [
        'Bài học',
        '  Phần một',
        '    ý 1.1',
        '      ý 1.1.1',
        '    ý 1.2',
        '    Phần một A',
        '      ý thường 1.A.1',
        '  Phần hai',
      ]);
    });

    test('nhảy cấp đột ngột gắn vào nút nông nhất còn mở', () {
      final root = parseMindOutline('Gốc', '''
- một
      - thụt sáu cấp
- hai
''');
      expect(structureOf(root), [
        'Gốc',
        '  một',
        '    thụt sáu cấp',
        '  hai',
      ]);
    });

    test('bullet số và dấu sao được bỏ nhãn', () {
      final root = parseMindOutline('Gốc', '''
1. thứ nhất
2) thứ hai
* thứ ba
''');
      expect(root.children.map((c) => c.text).toList(),
          ['thứ nhất', 'thứ hai', 'thứ ba']);
    });

    test('vòng tròn dàn ý → cây → dàn ý giữ nguyên cấu trúc', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
  - a1.1
# B
- b1
''');
      final reparsed = parseMindOutline('Gốc', mindOutlineText(root));
      expect(structureOf(reparsed), structureOf(root));
    });

    test('thân rỗng cho cây chỉ có gốc', () {
      final root = parseMindOutline('Chỉ gốc', '');
      expect(root.children, isEmpty);
      expect(mindOutlineText(root), '');
    });
  });

  group('visibleMindRows', () {
    test('nhánh gập bị ẩn khỏi hàng đang hiện', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
# B
''');
      root.children.first.collapsed = true;
      final texts = visibleMindRows(root).map((r) => r.node.text).toList();
      expect(texts, ['Gốc', 'A', 'B']);
    });
  });

  group('JSON additive (trường ảnh/âm thanh bước sau)', () {
    test('round-trip giữ cấu trúc và trường img/aud', () {
      final root = MindNode(
        id: 'n0',
        text: 'Gốc',
        children: [
          MindNode(
            id: 'n1',
            text: 'Nhánh có ảnh',
            imageRef: 'media/cat.png',
            audioRef: 'media/cat.mp3',
          ),
        ],
      );
      final back = mindTreeFromJson(mindTreeToJson(root));
      expect(back, isNotNull);
      expect(structureOf(back!), ['Gốc', '  Nhánh có ảnh']);
      expect(back.children.single.imageRef, 'media/cat.png');
      expect(back.children.single.audioRef, 'media/cat.mp3');
    });

    test('JSON cũ thiếu khóa mới vẫn đọc được', () {
      final back = mindTreeFromJson({
        'v': 1,
        'root': {
          't': 'Gốc cũ',
          'id': 'n0',
          'k': [
            {'t': 'Con', 'id': 'n1'},
          ],
        },
      });
      expect(back, isNotNull);
      expect(back!.children.single.imageRef, isNull);
      expect(back.children.single.audioRef, isNull);
    });
  });

  group('Phase 4b — round-trip ref qua dàn ý chữ (@img/@aud)', () {
    test('dàn ý ghi ref của nút, parse lại giữ nguyên ref', () {
      final root = parseMindOutline('Gốc', '''
# Nút có media
''');
      final node = root.children.first;
      node.attachImage('media/cat.png');
      node.attachAudio('media/cat.mp3');

      final text = mindOutlineText(root);
      // Ref được in thành dòng phụ thụt sâu hơn nút, tiền tố @img/@aud.
      expect(text, contains('@img media/cat.png'));
      expect(text, contains('@aud media/cat.mp3'));

      final back = parseMindOutline('Gốc', text);
      final backNode = back.children.first;
      expect(backNode.text, 'Nút có media');
      expect(backNode.imageRef, 'media/cat.png');
      expect(backNode.audioRef, 'media/cat.mp3');
      // Ref không bị dựng thành nút con (nút lá không có con).
      expect(backNode.children, isEmpty);
    });

    test('round-trip dàn ý giữ cả ref lẫn cấu trúc cây', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
  - a1.1
# B
''');
      root.children.first.attachImage('media/a.png');
      root.children.first.children.single.attachAudio('media/a1.mp3');

      final reparsed = parseMindOutline('Gốc', mindOutlineText(root));
      expect(structureOf(reparsed), structureOf(root));
      expect(reparsed.children.first.imageRef, 'media/a.png');
      expect(reparsed.children.first.children.single.audioRef,
          'media/a1.mp3');
    });

    test('ref của gốc đứng đầu body, parse lại gắn vào gốc', () {
      final root = parseMindOutline('Gốc', '');
      root.attachImage('media/root.png');
      root.attachAudio('media/root.mp3');

      final text = mindOutlineText(root);
      expect(text, contains('@img media/root.png'));
      expect(text, contains('@aud media/root.mp3'));

      final back = parseMindOutline('Gốc', text);
      expect(back.imageRef, 'media/root.png');
      expect(back.audioRef, 'media/root.mp3');
      expect(back.children, isEmpty);
    });

    test('dàn ý cũ không có dòng @img/@aud vẫn đọc bình thường', () {
      final root = parseMindOutline('Gốc', '''
# A
- a1
# B
''');
      final text = mindOutlineText(root);
      expect(text.contains('@img'), isFalse);
      expect(text.contains('@aud'), isFalse);
      final back = parseMindOutline('Gốc', text);
      expect(structureOf(back), structureOf(root));
      expect(back.children.first.imageRef, isNull);
    });
  });

  group('Phase 4b — mô hình attach/detach, audio controller, seam picker',
      () {
    test('attachImage/attachAudio lưu ref; rỗng bị từ chối', () {
      final node = MindNode(id: 'n0', text: 'Nút');
      node.attachImage('media/a.png');
      node.attachAudio('media/a.mp3');
      expect(node.imageRef, 'media/a.png');
      expect(node.audioRef, 'media/a.mp3');
      expect(node.hasMedia, isTrue);

      // Giá trị rỗng/cắt khoảng trắng không áp dụng.
      node.attachImage('   ');
      node.attachAudio('');
      expect(node.imageRef, 'media/a.png');
      expect(node.audioRef, 'media/a.mp3');
    });

    test('detachImage/detachAudio bỏ ref', () {
      final node = MindNode(
        id: 'n0',
        text: 'Nút',
        imageRef: 'media/a.png',
        audioRef: 'media/a.mp3',
      );
      node.detachImage();
      node.detachAudio();
      expect(node.imageRef, isNull);
      expect(node.audioRef, isNull);
      expect(node.hasMedia, isFalse);
    });
  });

  group('MindNodeAudioController (fake port)', () {
    test('play nạp được ⇒ activeRef + đang phát', () async {
      final port = _FakeNodeAudio();
      final controller = MindNodeAudioController(port: port);
      addTearDown(controller.dispose);

      final ok = await controller.play('media/a.mp3');
      expect(ok, isTrue);
      expect(controller.activeRef, 'media/a.mp3');
      expect(controller.isPlaying, isTrue);
      expect(port.calls, contains('setSource:media/a.mp3'));
      expect(port.calls, contains('play'));
    });

    test('tệp mất/hỏng (setSource false) ⇒ báo lỗi nhẹ, không phát',
        () async {
      final port = _FakeNodeAudio(sourceLoadable: false);
      final controller = MindNodeAudioController(port: port);
      addTearDown(controller.dispose);

      final ok = await controller.play('media/missing.mp3');
      expect(ok, isFalse, reason: 'không mở được tệp ⇒ false');
      expect(controller.activeRef, isNull);
      expect(controller.isPlaying, isFalse);
      // Không gọi play khi setSource thất bại.
      expect(port.calls, contains('setSource:media/missing.mp3'));
      expect(port.calls, isNot(contains('play')));
    });

    test('toggle đang phát đúng ref ⇒ dừng, trả false', () async {
      final port = _FakeNodeAudio();
      final controller = MindNodeAudioController(port: port);
      addTearDown(controller.dispose);

      await controller.play('media/a.mp3');
      expect(controller.isPlaying, isTrue);

      final stopped = await controller.toggle('media/a.mp3');
      expect(stopped, isFalse);
      expect(controller.isPlaying, isFalse);
      expect(port.calls, contains('stop'));
    });

    test('toggle ref khác ⇒ phát ref mới, dừng clip cũ trước', () async {
      final port = _FakeNodeAudio();
      final controller = MindNodeAudioController(port: port);
      addTearDown(controller.dispose);

      await controller.play('media/a.mp3');
      await controller.toggle('media/b.mp3');

      expect(controller.activeRef, 'media/b.mp3');
      expect(controller.isPlaying, isTrue);
      // stop (clip cũ) được gọi trước khi setSource ref mới.
      final stopIdx = port.calls.indexOf('stop');
      final setIdx = port.calls.indexOf('setSource:media/b.mp3');
      expect(stopIdx, lessThan(setIdx));
    });

    test('stop không clear activeRef (chạm lại phát tiếp)', () async {
      final port = _FakeNodeAudio();
      final controller = MindNodeAudioController(port: port);
      addTearDown(controller.dispose);

      await controller.play('media/a.mp3');
      await controller.stop();
      expect(controller.isPlaying, isFalse);
      expect(controller.activeRef, 'media/a.mp3');
    });
  });

  group('MindMediaPicker seam (overridable)', () {
    test('pickImage/pickAudio có thể test gán đè', () async {
      var pickedImage = <String?>['media/fake.png'];
      var pickedAudio = <String?>['media/fake.mp3'];

      final originalImage = MindMediaPicker.pickImage;
      final originalAudio = MindMediaPicker.pickAudio;
      MindMediaPicker.pickImage = () async => pickedImage.first;
      MindMediaPicker.pickAudio = () async => pickedAudio.first;
      addTearDown(() {
        MindMediaPicker.pickImage = originalImage;
        MindMediaPicker.pickAudio = originalAudio;
      });

      expect(await MindMediaPicker.pickImage(), 'media/fake.png');
      expect(await MindMediaPicker.pickAudio(), 'media/fake.mp3');

      // Hủy ⇒ null.
      pickedImage.first = null;
      pickedAudio.first = null;
      expect(await MindMediaPicker.pickImage(), isNull);
      expect(await MindMediaPicker.pickAudio(), isNull);
    });
  });

  group('Phase 4b S2 — trạng thái nhớ và liên kết WordEntry', () {
    test('mới / đang học / đã thuộc và màu lấy từ AppColors', () {
      final fresh = _s2Entry();
      final learning = _s2Entry(understand: 0.4, reviews: 1);
      final mastered = _s2Entry(understand: 1, listen: 1, read: 1, reviews: 3);

      expect(mindReviewStatusOf(fresh), MindReviewStatus.newEntry);
      expect(mindReviewStatusOf(learning), MindReviewStatus.learning);
      expect(mindReviewStatusOf(mastered), MindReviewStatus.mastered);
      expect(
        mindReviewTokensOf(MindReviewStatus.newEntry).border,
        AppColors.borderStrong,
      );
      expect(
        mindReviewTokensOf(MindReviewStatus.learning).border,
        AppColors.warning,
      );
      expect(
        mindReviewTokensOf(MindReviewStatus.mastered).border,
        AppColors.success,
      );
      expect(mindReviewTokensForEntry(null), isNull);
    });

    test('một lượt Again vẫn là đang học, không reset lịch sử về mới', () {
      final entry = _s2Entry();
      entry.reviewSkill(Skill.understand, MindReviewRating.again.quality);
      expect(entry.totalReviews, 1);
      expect(mindReviewStatusOf(entry), MindReviewStatus.learning);
    });

    test('thang bốn mức dùng đúng quality SM-2 sẵn có', () {
      expect(
        [for (final rating in MindReviewRating.values) rating.quality],
        <int>[1, 3, 4, 5],
      );
    });

    test('JSON wid round-trip; JSON cũ thiếu wid vẫn đọc được', () {
      final root = MindNode(
        id: 'n0',
        text: 'Gốc',
        children: [
          MindNode(id: 'n1', text: 'A', wordId: 'word-1'),
        ],
      );
      final back = mindTreeFromJson(mindTreeToJson(root));
      expect(back!.children.single.wordId, 'word-1');

      final old = mindTreeFromJson({
        'v': 1,
        'root': {
          't': 'Gốc cũ',
          'id': 'n0',
          'k': [
            {'t': 'A', 'id': 'n1'},
          ],
        },
      });
      expect(old!.children.single.wordId, isNull);
    });

    test('dòng phụ @word gắn đúng nút và không tạo nút con', () {
      final root = parseMindOutline('Gốc', '''
- A
  @word word-1
- B
''');
      expect(root.children.first.wordId, 'word-1');
      expect(root.children.first.children, isEmpty);
      expect(root.children.last.wordId, isNull);

      final text = mindOutlineText(root);
      expect(text, contains('@word word-1'));
      final reparsed = parseMindOutline('Gốc', text);
      expect(reparsed.children.first.wordId, 'word-1');
      expect(reparsed.children.first.children, isEmpty);
    });

    test('attachWord từ chối id rỗng; detachWord chỉ tháo liên kết', () {
      final node = MindNode(id: 'n0', text: 'A');
      node.attachWord('   ');
      expect(node.wordId, isNull);
      node.attachWord(' word-1 ');
      expect(node.wordId, 'word-1');
      node.detachWord();
      expect(node.wordId, isNull);
    });
  });
}

/// Fake port cho MindNodeAudioController: ghi lại calls, điều khiển
/// nguồn nạp được (sourceLoadable) và phát dòng trạng thái qua broadcast
/// stream (controller subscribe ở constructor).
class _FakeNodeAudio implements MindNodeAudioPort {
  _FakeNodeAudio({this.sourceLoadable = true});

  final bool sourceLoadable;
  final List<String> calls = <String>[];
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  bool _disposed = false;

  @override
  Future<bool> setSource(String path) async {
    calls.add('setSource:$path');
    return sourceLoadable;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _ctrl.add(true);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    _ctrl.add(false);
  }

  @override
  Future<void> dispose() async {
    // Idempotent: controller.dispose + addTearDown đều gọi.
    if (_disposed) return;
    _disposed = true;
    await _ctrl.close();
  }

  @override
  Stream<bool> get playingStream => _ctrl.stream;
}
