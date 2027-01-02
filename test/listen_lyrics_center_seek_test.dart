// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — luật "đường seek giữa" (thuần, không UI).
//
// HUB rà 2027-01-02 yêu cầu kiểm: dòng gần y = 0.5 tính từ mép THẬT do
// `ScrollablePositionedList` báo, dòng cao bị cắt, hoà điểm, mốc trùng, mốc
// rỗng. Tất cả ở đây; không cần dựng danh sách cuộn nên chạy vài ms.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/services/lyrics_center_seek.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';

List<LrcLine> linesAt(List<num> seconds) => [
      for (final sec in seconds)
        LrcLine(
          timestamp: Duration(milliseconds: (sec * 1000).round()),
          text: 'Dòng $sec',
        ),
    ];

VisibleLyricEdge edge(int index, double leading, double trailing) =>
    VisibleLyricEdge(index: index, leading: leading, trailing: trailing);

void main() {
  group('nearestIndex — dòng nằm ngang đường giữa', () {
    test('chọn dòng CHỨA đường giữa, không phải dòng gần mép', () {
      expect(
        LyricsCenterSeek.nearestIndex([
          edge(0, -1, .2),
          edge(1, .2, .6),
          edge(2, .6, 1.2),
        ]),
        1,
      );
    });

    test('dòng cao hơn khung nhìn (bị cắt) vẫn hợp lệ', () {
      expect(LyricsCenterSeek.nearestIndex([edge(3, -2, 2)]), 3);
    });

    test('dòng thường THẮNG dòng cao bị cắt khi cả hai cùng chứa', () {
      // Dòng 4 phủ cả khung nhìn (span 3), dòng 5 nhỏ nằm trong (span .4).
      expect(
        LyricsCenterSeek.nearestIndex([edge(4, -1, 2), edge(5, .3, .7)]),
        5,
      );
    });

    test('không dòng nào chứa ⇒ dòng gần đường giữa nhất', () {
      expect(
        LyricsCenterSeek.nearestIndex([edge(0, -.8, -.4), edge(1, 1.2, 1.6)]),
        0,
      );
    });

    test('HOÀ khoảng cách ⇒ chọn dòng phía sau (tất định, không phụ thuộc '
        'thứ tự duyệt)', () {
      final edges = [edge(1, .7, .9), edge(0, .1, .3)];
      expect(LyricsCenterSeek.nearestIndex(edges), 1);
      expect(
        LyricsCenterSeek.nearestIndex(edges.reversed),
        1,
        reason: 'đảo thứ tự đầu vào không được đổi kết quả',
      );
    });

    test('bỏ dòng không hợp lệ (index âm, toạ độ NaN)', () {
      expect(
        LyricsCenterSeek.nearestIndex([
          edge(-1, 0, 1),
          edge(2, double.nan, double.nan),
        ]),
        isNull,
      );
    });

    test('danh sách rỗng ⇒ null (không đoán)', () {
      expect(LyricsCenterSeek.nearestIndex(const []), isNull);
    });
  });

  group('seekTargetFor — mốc phát của dòng', () {
    test('mốc thật ⇒ đúng mốc', () {
      expect(
        LyricsCenterSeek.seekTargetFor(linesAt([0, 10, 20]), 1),
        const Duration(seconds: 10),
      );
    });

    test('mốc 0 ms (`[00:00.00]`) là mốc HỢP LỆ ⇒ seek về đầu bài', () {
      // HUB rà 2027-01-02 (lần 3): cấm mọi mốc 0 là sai — nó chặn seek về
      // đầu bài, trong khi `[00:00.00]` là timestamp LRC hợp lệ.
      final lines = [
        LrcLine(timestamp: Duration.zero, text: 'a'),
        ...linesAt([5]),
      ];
      expect(LyricsCenterSeek.seekTargetFor(lines, 0), Duration.zero);
    });

    test('mốc ÂM (dữ liệu hỏng) ⇒ KHÔNG seek', () {
      final lines = [
        LrcLine(timestamp: const Duration(milliseconds: -250), text: 'a'),
        ...linesAt([5]),
      ];
      expect(LyricsCenterSeek.seekTargetFor(lines, 0), isNull);
    });

    test('mốc TRÙNG ⇒ trả mốc đầu cụm (seek tất định)', () {
      final lines = [
        LrcLine(timestamp: const Duration(seconds: 3), text: 'a'),
        LrcLine(timestamp: const Duration(seconds: 3), text: 'b'),
        ...linesAt([9]),
      ];
      expect(LyricsCenterSeek.seekTargetFor(lines, 1), const Duration(seconds: 3));
      expect(LyricsCenterSeek.seekTargetFor(lines, 0), const Duration(seconds: 3));
    });

    test('index null / ngoài phạm vi / lời rỗng ⇒ null', () {
      expect(LyricsCenterSeek.seekTargetFor(linesAt([1]), null), isNull);
      expect(LyricsCenterSeek.seekTargetFor(linesAt([1]), 5), isNull);
      expect(LyricsCenterSeek.seekTargetFor(linesAt([1]), -1), isNull);
      expect(LyricsCenterSeek.seekTargetFor(const [], 0), isNull);
    });
  });
}
