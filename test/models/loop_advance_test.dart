// test/models/loop_advance_test.dart
// PSRC-275 — nút "Lặp câu tiếp" / "Lặp đoạn tiếp" trong popup A–B (tab Nghe).
//
// Hợp đồng owner chốt (2026-11-23, làm rõ lần 2):
//
//   Vế 1 — CHƯA có lời: dịch thuần theo KHOẢNG THỜI GIAN, giữ NGUYÊN độ dài
//   B − A. Mỗi lần bấm trượt đúng một độ dài:
//       5–8   ⇒ 8–11  ⇒ 11–14
//       15–40 ⇒ 40–65 (1:05)
//
//   Vế 2 — CÓ lời VÀ mốc thời gian mỗi dòng khớp với vùng A–B: nhảy xuống
//   ĐÚNG dòng câu kế tiếp (theo mốc của dòng, không theo độ dài A–B).
//
// Trước bản sửa này code cũ hard-code 10 giây cho vế 1, nên 5–8 thành 8–18.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/loop_advance.dart';

Duration _s(num seconds) =>
    Duration(milliseconds: (seconds * 1000).round());

void main() {
  // ───────────────────────────────────────────────────────────────────────
  // Vế 1 — chưa có lời: giữ nguyên độ dài, trượt từng bước đúng B − A
  // ───────────────────────────────────────────────────────────────────────
  group('Vế 1 — chưa có lời: trượt đúng độ dài B − A', () {
    test('5–8 ⇒ 8–11 (đúng ví dụ owner)', () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(8),
        lineStarts: const [],
      );
      expect(r.start, _s(8));
      expect(r.end, _s(11));
      expect(r.usedLyrics, isFalse);
    });

    test('bấm tiếp lần 2: 11–14 (đúng ví dụ owner)', () {
      // Mô phỏng đúng chuỗi bấm: 5–8 → 8–11 → 11–14.
      var r = computeNextLoopRegion(a: _s(5), b: _s(8), lineStarts: const []);
      expect((r.start, r.end), (_s(8), _s(11)));
      r = computeNextLoopRegion(a: r.start, b: r.end, lineStarts: const []);
      expect((r.start, r.end), (_s(11), _s(14)));
    });

    test('15–40 ⇒ 40–65 = 1:05 (đúng ví dụ owner)', () {
      final r = computeNextLoopRegion(
        a: _s(15),
        b: _s(40),
        lineStarts: const [],
      );
      expect(r.start, _s(40));
      expect(r.end, _s(65));
      // 65 giây = 1 phút 5 giây.
      expect(r.end.inMinutes, 1);
      expect(r.end.inSeconds % 60, 5);
    });

    test('10–20 ⇒ 20–30', () {
      final r = computeNextLoopRegion(
        a: _s(10),
        b: _s(20),
        lineStarts: const [],
      );
      expect((r.start, r.end), (_s(20), _s(30)));
    });

    test('độ dài lẻ giữ chính xác: 3.5–6 ⇒ 6–8.5', () {
      final r = computeNextLoopRegion(
        a: _s(3.5),
        b: _s(6),
        lineStarts: const [],
      );
      expect((r.start, r.end), (_s(6), _s(8.5)));
    });

    test('kẹp theo độ dài file: 50–58 trong file 60 s ⇒ 58–60', () {
      final r = computeNextLoopRegion(
        a: _s(50),
        b: _s(58),
        lineStarts: const [],
        duration: _s(60),
      );
      expect((r.start, r.end), (_s(58), _s(60)));
    });

    test('đã ở cuối file ⇒ reachedEnd, không tạo vùng vượt quá file', () {
      final r = computeNextLoopRegion(
        a: _s(58),
        b: _s(60),
        lineStarts: const [],
        duration: _s(60),
      );
      expect(r.reachedEnd, isTrue);
      expect(r.end, lessThanOrEqualTo(_s(60)));
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Vế 2 — có lời VÀ khớp mốc dòng: nhảy xuống đúng dòng câu kế tiếp
  // ───────────────────────────────────────────────────────────────────────
  group('Vế 2 — có lời + khớp mốc dòng: nhảy xuống dòng câu kế tiếp', () {
    // Lời cách đều 10 giây — đúng kịch bản owner mô tả.
    final lines = [_s(0), _s(10), _s(20), _s(30), _s(40)];

    test('A–B 10–20 ⇒ 20–30', () {
      final r = computeNextLoopRegion(
        a: _s(10),
        b: _s(20),
        lineStarts: lines,
      );
      expect((r.start, r.end), (_s(20), _s(30)));
      expect(r.usedLyrics, isTrue);
    });

    test('A–B 0–10 ⇒ 10–20', () {
      final r = computeNextLoopRegion(
        a: _s(0),
        b: _s(10),
        lineStarts: lines,
      );
      expect((r.start, r.end), (_s(10), _s(20)));
    });

    test('bấm tiếp lần 2: 20–30 ⇒ 30–40', () {
      var r = computeNextLoopRegion(
          a: _s(10), b: _s(20), lineStarts: lines);
      r = computeNextLoopRegion(a: r.start, b: r.end, lineStarts: lines);
      expect((r.start, r.end), (_s(30), _s(40)));
    });

    test('lời không đều: 12–18 khớp mốc 12 ⇒ dòng kế tiếp theo mốc dòng', () {
      // Dòng: 0, 12, 18, 26 (không đều). A–B = 12–18 khớp 2 mốc dòng.
      final uneven = [_s(0), _s(12), _s(18), _s(26)];
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: uneven,
      );
      expect(r.start, _s(18));
      expect(r.end, _s(26));
      expect(r.usedLyrics, isTrue);
    });

    test('vùng A–B dài hơn 1 câu nhưng khớp mốc ⇒ vẫn theo dòng', () {
      final r = computeNextLoopRegion(
        a: _s(10),
        b: _s(30),
        lineStarts: lines,
      );
      // Dòng sau A=10 là 20 ⇒ 20–30 (không phải 30–50 theo độ dài).
      expect((r.start, r.end), (_s(20), _s(30)));
    });

    test('sai số vài ms (LRC sinh từ STT) vẫn coi là khớp', () {
      final r = computeNextLoopRegion(
        a: _s(10) + const Duration(milliseconds: 20),
        b: _s(20) + const Duration(milliseconds: 20),
        lineStarts: lines,
      );
      expect(r.usedLyrics, isTrue);
      expect(r.start, _s(20));
    });

    test('câu cuối của bài ⇒ reachedEnd, giữ nguyên vùng cũ', () {
      final r = computeNextLoopRegion(
        a: _s(40),
        b: _s(50),
        lineStarts: lines,
      );
      expect(r.reachedEnd, isTrue);
      expect(r.start, _s(40));
      expect(r.end, _s(50));
    });

    test('câu kế tiếp ⇒ sang đúng câu kế (cuối vùng là mốc thật tiếp theo)',
        () {
      final r = computeNextLoopRegion(
        a: _s(20),
        b: _s(30),
        lineStarts: lines,
      );
      expect((r.start, r.end), (_s(30), _s(40)));
      expect(r.reachedEnd, isFalse);
    });

    test('mốc dòng sát nhau (karaoke): giữ NGUYÊN biên thật 50 ms, '
        'không nới âm thầm, không gán nhầm biên', () {
      // Nghiệm thu Hub: câu kế 1.00–1.05 chỉ dài 50 ms nhưng đó là biên
      // mốc thật — hợp đồng cũ nới lên 400 ms là sai độ dài. Vùng 0 ms
      // không thể xảy ra vì mốc đã loại trùng/sắp xếp chặt.
      final r = computeNextLoopRegion(
        a: _s(0.5),
        b: _s(0.9),
        lineStarts: [_s(0), _s(1), _s(1.05), _s(3)],
      );
      expect(r.basis, LoopAdvanceBasis.sentence);
      expect((r.start, r.end), (_s(1), _s(1.05)));
    });

    test('A ngay tại mốc đầu của cặp mốc sát nhau (< sai số 50 ms) ⇒ '
        'coi như đã trong câu sau của cặp', () {
      final r = computeNextLoopRegion(
        a: _s(1),
        b: _s(2),
        lineStarts: [_s(1), _s(1.03)],
      );
      expect(r.basis, LoopAdvanceBasis.lastSentence);
      expect((r.start, r.end), (_s(1), _s(2)));
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // THƯ-39 (LISTEN-AB-CONTEXT-001) — Owner duyệt quy ước MỚI, thay hợp đồng
  // PSRC-275 cũ ("A/B phải trùng mốc trong 50 ms mới theo câu"):
  // mặc định Tự động xác định CÂU chứa vùng A–B bằng mốc hợp lệ của bài đang
  // phát rồi đi câu kế tiếp, không đòi A/B trùng biên. Các ca dưới đây ĐỎ trên
  // mã cũ (rơi về khoảng) và XANH sau khi sửa — xem test widget production
  // trong listen_ab_advance_widget_test.dart (fail-trước qua UI thật).
  // ───────────────────────────────────────────────────────────────────────
  group('THƯ-39 — A–B nằm trong câu (không trùng biên) vẫn theo câu', () {
    final lines = [_s(0), _s(10), _s(20), _s(30), _s(40)];

    test('A–B 13–18 trong câu 10–20 ⇒ câu kế 20–30', () {
      final r = computeNextLoopRegion(
        a: _s(13),
        b: _s(18),
        lineStarts: lines,
      );
      expect(r.usedLyrics, isTrue);
      expect((r.start, r.end), (_s(20), _s(30)));
    });

    test('A–B 3–7 trong câu 0–10 ⇒ câu kế 10–20', () {
      final r = computeNextLoopRegion(
        a: _s(3),
        b: _s(7),
        lineStarts: lines,
      );
      expect(r.usedLyrics, isTrue);
      expect((r.start, r.end), (_s(10), _s(20)));
    });

    test('A–B 12–18 (owner báo: có lời vẫn theo khoảng) ⇒ 20–30', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: lines,
      );
      expect((r.start, r.end), (_s(20), _s(30)));
      expect(r.usedLyrics, isTrue);
    });

    test('A–B trong lòng CÂU CUỐI (42–48) ⇒ reachedEnd, giữ nguyên vùng', () {
      final r = computeNextLoopRegion(
        a: _s(42),
        b: _s(48),
        lineStarts: lines,
      );
      expect(r.reachedEnd, isTrue);
      expect((r.start, r.end), (_s(42), _s(48)));
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // THƯ-39 — làm sạch mốc + ba chế độ + biên cuối file
  // ───────────────────────────────────────────────────────────────────────
  group('THƯ-39 — sanitizeLoopLineStarts', () {
    test('lệch thứ tự + trùng + âm + ngoài thời lượng ⇒ sạch, không sửa gốc',
        () {
      final input = [_s(20), _s(10), _s(10), _s(-5), _s(70), _s(0)];
      final cleaned = sanitizeLoopLineStarts(input, duration: _s(60));
      expect(cleaned, [_s(0), _s(10), _s(20)]);
      // Đầu vào không bị sửa (thuần biến đổi, dữ liệu gốc giữ nguyên).
      expect(input, [_s(20), _s(10), _s(10), _s(-5), _s(70), _s(0)]);
    });

    test('không biết thời lượng ⇒ chỉ bỏ âm và trùng', () {
      expect(
        sanitizeLoopLineStarts([_s(30), _s(-1), _s(30), _s(5)]),
        [_s(5), _s(30)],
      );
    });
  });

  group('THƯ-39 — mốc bẩn vẫn xác định đúng câu kế tiếp', () {
    test('mốc chưa sort + trùng nguyên văn: 12–18 ⇒ 20–30', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(30), _s(0), _s(20), _s(10), _s(10)],
      );
      expect((r.start, r.end), (_s(20), _s(30)));
      expect(r.basis, LoopAdvanceBasis.sentence);
    });

    test('mốc âm bị bỏ: 3–7 với mốc [-5,0,10,20] ⇒ 10–20', () {
      final r = computeNextLoopRegion(
        a: _s(3),
        b: _s(7),
        lineStarts: [_s(-5), _s(0), _s(10), _s(20)],
      );
      expect((r.start, r.end), (_s(10), _s(20)));
    });

    test('mọi mốc đều ngoài thời lượng ⇒ coi như chưa có mốc hợp lệ', () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(8),
        lineStarts: [_s(70), _s(80)],
        duration: _s(60),
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isFalse);
      expect((r.start, r.end), (_s(8), _s(11)));
    });

    test('A đứng trước dòng đầu tiên ⇒ chưa đủ tin cậy: Tự động theo '
        'khoảng đúng B−A, khai rõ có mốc nhưng không dùng câu', () {
      // Nghiệm thu Hub: câu chứa A chưa xác định được (A trước mốc đầu)
      // ⇒ không được đoán "câu kế là dòng đầu" như hợp đồng cũ.
      final r = computeNextLoopRegion(
        a: _s(2),
        b: _s(8),
        lineStarts: [_s(10), _s(20), _s(30)],
      );
      expect((r.start, r.end), (_s(8), _s(14)));
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
    });
  });

  group('THƯ-39 — ba chế độ Tự động / Theo câu / Theo khoảng', () {
    final lines = [_s(0), _s(10), _s(20), _s(30), _s(40)];

    test('Theo khoảng: có lời vẫn giữ đúng B−A', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: lines,
        mode: LoopAdvanceMode.interval,
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.usedLyrics, isFalse);
      expect((r.start, r.end), (_s(18), _s(24)));
    });

    test('Theo câu: trong câu ⇒ câu kế tiếp', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: lines,
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentence);
      expect((r.start, r.end), (_s(20), _s(30)));
    });

    test('Theo câu + không lời ⇒ sentenceUnavailable, giữ nguyên vùng', () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(8),
        lineStarts: const [],
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(r.reachedEnd, isTrue);
      expect((r.start, r.end), (_s(5), _s(8)));
    });

    test('Theo câu + chỉ có mốc ngoài thời lượng ⇒ sentenceUnavailable', () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(8),
        lineStarts: [_s(70)],
        duration: _s(60),
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
    });

    test('Tự động + không lời ⇒ interval và khai rõ không có mốc', () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(8),
        lineStarts: const [],
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isFalse);
      expect(r.mode, LoopAdvanceMode.auto);
    });

    test('Theo câu ở lòng câu cuối ⇒ lastSentence, KHÔNG rơi về khoảng', () {
      final r = computeNextLoopRegion(
        a: _s(42),
        b: _s(48),
        lineStarts: lines,
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.lastSentence);
      expect((r.start, r.end), (_s(42), _s(48)));
    });
  });

  group('THƯ-39 — cận cuối file và độ dài lớn', () {
    test('câu kế là câu cuối sát cuối file ⇒ chưa đủ tin cậy: Tự động '
        'theo khoảng, không vượt file, không đoạn 0', () {
      // Nghiệm thu Hub: câu cuối thiếu mốc kết thúc thật nên không bịa
      // B bằng span như hợp đồng cũ (trước đây ra 59.9–60 với basis
      // sentence). Tự động khai rõ bằng basis interval + có mốc.
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(10),
        lineStarts: [_s(0), _s(59.9)],
        duration: _s(60),
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
      expect((r.start, r.end), (_s(10), _s(15)));
      expect(r.end, lessThanOrEqualTo(_s(60)));
      expect(r.end, greaterThan(r.start));
    });

    test('khoảng dài 15 phút giữ nguyên độ dài (bỏ trần 10 phút cũ)', () {
      final r = computeNextLoopRegion(
        a: _s(0),
        b: _s(900),
        lineStarts: const [],
        duration: _s(3600),
      );
      expect((r.start, r.end), (_s(900), _s(1800)));
      expect(r.basis, LoopAdvanceBasis.interval);
    });

    test('B chạm cuối file ⇒ endOfFile, giữ nguyên', () {
      final r = computeNextLoopRegion(
        a: _s(50),
        b: _s(60),
        lineStarts: [_s(0), _s(10), _s(20)],
        duration: _s(60),
      );
      expect(r.basis, LoopAdvanceBasis.endOfFile);
      expect(r.reachedEnd, isTrue);
    });

    test('preview khớp compute trên ma trận ca (nhãn không lệch hành vi)', () {
      final cases = <({Duration a, Duration b, List<Duration> lines, LoopAdvanceMode mode})>[
        (a: _s(12), b: _s(18), lines: [_s(0), _s(10), _s(20)], mode: LoopAdvanceMode.auto),
        (a: _s(5), b: _s(8), lines: const [], mode: LoopAdvanceMode.auto),
        (a: _s(5), b: _s(8), lines: const [], mode: LoopAdvanceMode.sentence),
        (a: _s(42), b: _s(48), lines: [_s(0), _s(40)], mode: LoopAdvanceMode.auto),
        (a: _s(12), b: _s(18), lines: [_s(0), _s(10), _s(20)], mode: LoopAdvanceMode.interval),
      ];
      for (final c in cases) {
        final acted = computeNextLoopRegion(
          a: c.a,
          b: c.b,
          lineStarts: c.lines,
          mode: c.mode,
        );
        final preview = previewNextLoopRegion(
          a: c.a,
          b: c.b,
          lineStarts: c.lines,
          mode: c.mode,
        );
        expect(preview.basis, acted.basis);
        expect((preview.start, preview.end), (acted.start, acted.end));
        expect(preview.reachedEnd, acted.reachedEnd);
      }
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Vùng A–B không hợp lệ ⇒ không đoán
  // ───────────────────────────────────────────────────────────────────────
  group('A–B không hợp lệ ⇒ không đoán', () {
    test('B == A ⇒ reachedEnd', () {
      final r = computeNextLoopRegion(
        a: _s(10),
        b: _s(10),
        lineStarts: [_s(0), _s(10)],
      );
      expect(r.reachedEnd, isTrue);
    });

    test('B < A ⇒ reachedEnd', () {
      final r = computeNextLoopRegion(
        a: _s(20),
        b: _s(10),
        lineStarts: const [],
      );
      expect(r.reachedEnd, isTrue);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Nghiệm thu Hub cho THƯ-39 (2026-12-24): dữ liệu ĐỦ / KHÔNG đủ tin cậy
  // và span giữ nguyên chính xác — fail trước trên hợp đồng cũ (mốc đơn
  // bị coi là câu đủ, vùng trải nhiều câu vẫn theo câu, câu cuối bị bịa B
  // bằng span, đoạn ngắn bị nới 400 ms).
  // ───────────────────────────────────────────────────────────────────────
  group('Hub nghiệm thu THƯ-39 — đủ tin cậy và span chính xác', () {
    final lines = [_s(0), _s(10), _s(20), _s(30), _s(40)];

    test('một mốc đơn: Tự động theo khoảng đúng B−A (không kết luận '
        'câu cuối, không bịa mốc kết thúc)', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(10)],
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
      expect((r.start, r.end), (_s(18), _s(24)));
    });

    test('một mốc đơn + Theo câu ⇒ sentenceUnavailable, giữ nguyên vùng',
        () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(10)],
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect(r.reachedEnd, isTrue);
      expect((r.start, r.end), (_s(12), _s(18)));
    });

    test('vùng trải nhiều câu: Tự động theo khoảng, không neo mù vào A',
        () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(25),
        lineStarts: lines,
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
      expect((r.start, r.end), (_s(25), _s(38)));
    });

    test('vùng trải nhiều câu + Theo câu ⇒ sentenceUnavailable', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(25),
        lineStarts: lines,
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect((r.start, r.end), (_s(12), _s(25)));
    });

    test('A trước dòng đầu + Theo câu ⇒ sentenceUnavailable', () {
      final r = computeNextLoopRegion(
        a: _s(2),
        b: _s(8),
        lineStarts: [_s(10), _s(20), _s(30)],
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect((r.start, r.end), (_s(2), _s(8)));
    });

    test('câu kế là câu cuối + Theo câu ⇒ sentenceUnavailable '
        '(không bịa B bằng span)', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10), _s(20)],
        mode: LoopAdvanceMode.sentence,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect((r.start, r.end), (_s(12), _s(18)));
    });

    test('câu kế là câu cuối + Tự động ⇒ khoảng đúng B−A', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10), _s(20)],
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
      expect((r.start, r.end), (_s(18), _s(24)));
    });

    test('đoạn ngắn theo khoảng giữ đúng B−A (200 ms, không nới 400 ms)',
        () {
      final r = computeNextLoopRegion(
        a: _s(1),
        b: _s(1.2),
        lineStarts: const [],
        duration: _s(120),
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect((r.start, r.end), (_s(1.2), _s(1.4)));
      expect(r.end - r.start, const Duration(milliseconds: 200));
    });

    test('theo khoảng sát cuối file: kẹp B đúng thời lượng, span còn > 0',
        () {
      final r = computeNextLoopRegion(
        a: _s(55),
        b: _s(58),
        lineStarts: const [],
        duration: _s(60),
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect((r.start, r.end), (_s(58), _s(60)));
      expect(r.end, greaterThan(r.start));
    });

    test('timestamp trùng/sát vẫn theo đúng biên thật (không gán nhầm)',
        () {
      final r = computeNextLoopRegion(
        a: _s(5),
        b: _s(9),
        lineStarts: [_s(0), _s(10), _s(10), _s(10.1), _s(20), _s(30)],
      );
      expect(r.basis, LoopAdvanceBasis.sentence);
      expect((r.start, r.end), (_s(10), _s(10.1)));
    });

    // ── Nghiệm thu Hub vòng 2: lời từng phần (partial STT) ────────────────
    test('partial [0,10] đang chạy: Tự động theo khoảng, KHÔNG tuyên bố '
        'câu cuối dù A sau mốc cuối', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10)],
        markersComplete: false,
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect(r.hasValidSentenceMarkers, isTrue);
      expect((r.start, r.end), (_s(18), _s(24)));
    });

    test('cùng đầu vào nhưng markersComplete=true ⇒ lastSentence '
        '(đối chứng: chỉ nguồn hoàn chỉnh mới được tuyên bố câu cuối)', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10)],
        markersComplete: true,
      );
      expect(r.basis, LoopAdvanceBasis.lastSentence);
      expect(r.reachedEnd, isTrue);
    });

    test('partial + Theo câu ⇒ sentenceUnavailable (không câu cuối, '
        'không giả vờ theo câu)', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10)],
        mode: LoopAdvanceMode.sentence,
        markersComplete: false,
      );
      expect(r.basis, LoopAdvanceBasis.sentenceUnavailable);
      expect((r.start, r.end), (_s(12), _s(18)));
    });

    test('partial giữa bài: không nhảy câu dù mốc kế đã có', () {
      final r = computeNextLoopRegion(
        a: _s(12),
        b: _s(18),
        lineStarts: [_s(0), _s(10), _s(20), _s(30)],
        markersComplete: false,
      );
      expect(r.basis, LoopAdvanceBasis.interval);
      expect((r.start, r.end), (_s(18), _s(24)));
    });
  });
}
