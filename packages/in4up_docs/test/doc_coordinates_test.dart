// Test thuần lớp chuyển đổi toạ độ S6: rect hiển thị của engine (gốc
// trên-trái, y xuống, đã áp /Rotate) → rect lưu y-up của In4Up. Số đo tay
// suy ra từ hình học quay 90° từng hướng; corpus S4 trên CI khóa khớp
// với pdfrx thật.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_docs/in4up_docs.dart';

void main() {
  // Rect lưu mẫu trên trang chưa xoay 612x792: chữ chạy từ (70, 690) tới
  // (170, 712) trong không gian y-up (bottom..top).
  const storedLeft = 70.0;
  const storedTop = 712.0;
  const storedRight = 170.0;
  const storedBottom = 690.0;

  DocStoredRect convert(
    double x0,
    double y0,
    double x1,
    double y1, {
    required double w,
    required double h,
    required int rotation,
  }) =>
      engineDisplayRectToStored(
        x0: x0,
        y0: y0,
        x1: x1,
        y1: y1,
        displayWidth: w,
        displayHeight: h,
        rotation: rotation,
      );

  void expectStored(DocStoredRect r) {
    expect(r.left, storedLeft);
    expect(r.top, storedTop);
    expect(r.right, storedRight);
    expect(r.bottom, storedBottom);
    expect(r.width, storedRight - storedLeft);
    expect(r.height, storedTop - storedBottom);
  }

  group('engineDisplayRectToStored theo /Rotate', () {
    test('xoay 0: y hiển thị lật thành y-up', () {
      expectStored(convert(70, 80, 170, 102, w: 612, h: 792, rotation: 0));
    });

    test('xoay 90 (kim đồng hồ): trang ngang, chữ dọc', () {
      expectStored(convert(690, 70, 712, 170, w: 792, h: 612, rotation: 90));
    });

    test('xoay 180: engine chỉ lật trục x (đo bằng corpus S4)', () {
      // Rect thô của engine cho trang xoay 180 nằm ở dy 690..712 (KHÔNG lật
      // y như hình học quay thông thường) — xem doc_coordinates.dart.
      expectStored(
        convert(442, 690, 542, 712, w: 612, h: 792, rotation: 180),
      );
    });

    test('xoay 270: trang ngang, chữ dọc ngược', () {
      expectStored(convert(80, 442, 102, 542, w: 792, h: 612, rotation: 270));
    });

    test('góc đối diện đảo thứ tự vẫn cho cùng kết quả', () {
      expectStored(convert(170, 102, 70, 80, w: 612, h: 792, rotation: 0));
      expectStored(convert(712, 170, 690, 70, w: 792, h: 612, rotation: 90));
    });

    test('góc xoay ngoài chuẩn được snap về bội 90 gần nhất', () {
      expectStored(convert(690, 70, 712, 170, w: 792, h: 612, rotation: 450));
      expectStored(convert(80, 442, 102, 542, w: 792, h: 612, rotation: -90));
    });

    test('kích thước hiển thị suy biến trả rect rỗng', () {
      final r = convert(1, 2, 3, 4, w: 0, h: 792, rotation: 0);
      expect(r, DocStoredRect.zero);
    });
  });

  group('engineDisplayRectsToStored (danh sách phẳng của hit)', () {
    test('mỗi bộ bốn thành một rect; phần lẻ cuối bị bỏ qua', () {
      final rects = engineDisplayRectsToStored(
        [70, 80, 170, 102, 0, 0, 10, 20, 99],
        displayWidth: 612,
        displayHeight: 792,
        rotation: 0,
      );
      expect(rects, hasLength(2));
      expectStored(rects.first);
      expect(rects.last.left, 0);
      expect(rects.last.top, 792);
      expect(rects.last.right, 10);
      expect(rects.last.bottom, 772);
    });

    test('danh sách rỗng cho kết quả rỗng', () {
      expect(
        engineDisplayRectsToStored(
          const [],
          displayWidth: 612,
          displayHeight: 792,
          rotation: 0,
        ),
        isEmpty,
      );
    });
  });

  group('snapDocRotation', () {
    test('chuẩn hoá về [0, 360) rồi snap bội 90', () {
      expect(snapDocRotation(0), 0);
      expect(snapDocRotation(90), 90);
      expect(snapDocRotation(180), 180);
      expect(snapDocRotation(270), 270);
      expect(snapDocRotation(360), 0);
      expect(snapDocRotation(-90), 270);
      expect(snapDocRotation(89), 90);
      expect(snapDocRotation(44), 0);
    });
  });
}
