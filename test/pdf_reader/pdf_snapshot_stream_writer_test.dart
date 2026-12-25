// S1 (PDF-STUDY-EXPORT-001): bộ ghi theo trang. Kiểm 3 điều:
//  1. Ghi từng trang qua `PdfSnapshotStreamWriter` cho ĐÚNG cùng byte với
//     `buildPdfFromSnapshotFrames` (đường cũ không đổi hành vi).
//  2. Bỏ qua một trang render lỗi ⇒ /Count và /Kids chỉ có trang thành công,
//     không sinh trang trắng giả.
//  3. Xref vẫn trỏ đúng vào "<n> 0 obj" và /Size khớp.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/services/pdf_snapshot_pdf_writer.dart';

PdfSnapshotFrame _frame(int seed) {
  final px = Uint8List(2 * 1 * 4);
  for (var i = 0; i < px.length; i++) {
    px[i] = (seed * 37 + i * 11) & 0xFF;
  }
  return PdfSnapshotFrame(
    pixelWidth: 2,
    pixelHeight: 1,
    pageWidthPts: 595,
    pageHeightPts: 842,
    bgra: px,
  );
}

final DateTime _fixed = DateTime.utc(2026, 12, 24, 10, 0, 0);

void main() {
  test('ghi theo trang cho cùng byte với buildPdfFromSnapshotFrames', () {
    final frames = [_frame(1), _frame(2), _frame(3)];
    final expected = buildPdfFromSnapshotFrames(
      frames: frames,
      title: 'Sách mẫu',
      createdAt: _fixed,
    );

    final out = BytesBuilder(copy: false);
    final writer = PdfSnapshotStreamWriter(
      write: out.add,
      title: 'Sách mẫu',
      createdAt: _fixed,
    );
    writer.writeHeader();
    for (final f in frames) {
      writer.addPage(f);
    }
    writer.finish();

    expect(out.toBytes(), expected);
  });

  test('bỏ qua một trang: /Count và /Kids chỉ gồm trang thành công', () {
    final out = BytesBuilder(copy: false);
    final writer = PdfSnapshotStreamWriter(write: out.add, createdAt: _fixed);
    writer.writeHeader();
    writer.addPage(_frame(1)); // object 3,4,5
    // trang 2 render lỗi ⇒ không gọi addPage
    writer.addPage(_frame(3)); // object 6,7,8 (trang thứ 2 trong tệp)
    writer.finish();

    final text = latin1.decode(out.toBytes());
    expect(text, contains('/Type /Pages /Count 2 /Kids [3 0 R 6 0 R ]'));
    expect(writer.pageCount, 2);
    // Info nằm ở object 3+3*2 = 9 (không phải trang thứ 3).
    expect(text, contains('9 0 obj'));
    expect(text, isNot(contains('/Count 3')));
  });

  test('xref: mọi offset trỏ đúng vào "<n> 0 obj", /Size = số object + 1', () {
    final out = BytesBuilder(copy: false);
    final writer = PdfSnapshotStreamWriter(write: out.add, createdAt: _fixed);
    writer.writeHeader();
    writer.addPage(_frame(1));
    writer.addPage(_frame(2));
    writer.finish();
    final pdf = out.toBytes();
    final text = latin1.decode(pdf);

    final xrefAt = text.lastIndexOf('\nxref\n') + 1;
    final startXref =
        int.parse(RegExp(r'startxref\n(\d+)\n').firstMatch(text)!.group(1)!);
    expect(startXref, xrefAt);

    // 2 trang ⇒ object 1..(3+3*2)=9 là Info; /Size = 10.
    expect(text, contains('/Size 10'));
    final lines = text.substring(xrefAt).split('\n');
    final entries = lines.where((l) => l.endsWith(' n ') || l.endsWith(' f ')).toList();
    expect(entries.length, 10);
    for (var num = 1; num < 10; num++) {
      final offset = int.parse(entries[num].substring(0, 10));
      final head = latin1.decode(pdf.sublist(offset, offset + '$num 0 obj'.length));
      expect(head, '$num 0 obj', reason: 'offset của object $num sai');
    }
  });

  test('finish khi chưa có trang nào ném StateError, không xuất file rỗng', () {
    final writer =
        PdfSnapshotStreamWriter(write: (_) {}, createdAt: _fixed)..writeHeader();
    expect(writer.finish, throwsStateError);
  });

  test('addPage sau finish bị từ chối', () {
    final writer = PdfSnapshotStreamWriter(write: (_) {}, createdAt: _fixed)
      ..writeHeader()
      ..addPage(_frame(1));
    writer.finish();
    expect(() => writer.addPage(_frame(2)), throwsStateError);
  });
}
