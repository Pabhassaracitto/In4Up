// PLAN-065 Phase A — nhập XFDF là chiều ngược của pdf_xfdf_export_test.dart.
// Ba hợp đồng phải giữ ở cả hai chiều: page 0-based, rect left-bottom-right-top
// (gốc dưới-trái, KHÔNG lật), quadpoints mỗi bộ 8 số là một dòng.
import 'dart:ui' show Color, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/models/pdf_annotation.dart';
import 'package:in4up/features/pdf_reader/services/pdf_annotation_sidecar.dart';
import 'package:in4up/features/pdf_reader/services/pdf_xfdf_export.dart';
import 'package:in4up/features/pdf_reader/services/pdf_xfdf_import.dart';

PdfAnnotation src({
  String id = 'x1',
  int page = 2,
  AnnotationType type = AnnotationType.highlight,
  Rect bounds = const Rect.fromLTRB(10, 700, 90, 680),
  String text = 'chữ đã chọn',
  String? note,
  List<Rect> lines = const [],
  int color = 0xFFFFD54F,
}) =>
    PdfAnnotation(
      id: id,
      pageIndex: page,
      bounds: bounds,
      selectedText: text,
      note: note,
      color: Color(color),
      type: type,
      createdAt: DateTime.parse('2026-09-02T07:08:09Z'),
      lineRects: lines,
    );

final DateTime at = DateTime.parse('2026-09-06T00:00:00Z');

String xfdfOf(List<PdfAnnotation> list) =>
    buildPdfXfdfExport(pdfFileName: 'Sách.pdf', annotations: list, exportedAt: at);

void main() {
  group('vòng tròn xuất → nhập của chính In4Up', () {
    test('highlight một dòng về đúng trang/toạ độ/màu/chữ', () {
      final result = parsePdfXfdf(xfdfOf([src()]));
      expect(result.isSuccess, isTrue, reason: result.problemKey);
      expect(result.annotations, hasLength(1));
      final back = result.annotations.single;
      expect(back.pageIndex, 2);
      expect(back.type, AnnotationType.highlight);
      expect(back.bounds.left, closeTo(10, 0.01));
      expect(back.bounds.right, closeTo(90, 0.01));
      // PDF y-up: top > bottom, giữ nguyên quy ước đã lưu (ADR-0003).
      expect(back.bounds.top, closeTo(700, 0.01));
      expect(back.bounds.bottom, closeTo(680, 0.01));
      expect(back.selectedText, contains('chữ đã chọn'));
      expect(back.color.toARGB32() & 0xFFFFFF, 0xFFD54F);
      expect(result.targetFileName, 'Sách.pdf');
    });

    test('highlight nhiều dòng: các phần tử cùng name gộp thành một', () {
      final result = parsePdfXfdf(xfdfOf([
        src(lines: const [
          Rect.fromLTRB(0, 700, 100, 690),
          Rect.fromLTRB(0, 690, 100, 680),
          Rect.fromLTRB(0, 680, 60, 670),
        ]),
      ]));
      expect(result.isSuccess, isTrue);
      expect(result.annotations, hasLength(1));
      final back = result.annotations.single;
      expect(back.lineRects, hasLength(3));
      expect(back.bounds.left, closeTo(0, 0.01));
      expect(back.bounds.top, closeTo(700, 0.01));
      expect(back.bounds.bottom, closeTo(670, 0.01));
    });

    test('note <text> về thành AnnotationType.note kèm ghi chú', () {
      final result = parsePdfXfdf(xfdfOf([
        src(type: AnnotationType.note, note: 'ghi chú ở đây', text: ''),
      ]));
      expect(result.isSuccess, isTrue);
      final back = result.annotations.single;
      expect(back.type, AnnotationType.note);
      expect(back.note, 'ghi chú ở đây');
    });
  });

  group('XFDF từ app khác', () {
    test('underline nhập thành highlight; square bị bỏ qua và đếm', () {
      const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<xfdf xmlns="http://ns.adobe.com/XFDF/1.0">
  <annot>
    <underline page="0" rect="5 100 55 90" color="#FF0000" name="u1"><contents>gạch chân</contents></underline>
    <square page="0" rect="0 0 10 10" name="s1"/>
    <highlight page="1" rect="20 200 80 210" color="#00AA00" name="h1"><contents>tô xanh</contents></highlight>
  </annot>
</xfdf>''';
      final result = parsePdfXfdf(xml);
      expect(result.isSuccess, isTrue);
      expect(result.annotations, hasLength(2));
      expect(result.annotations[0].type, AnnotationType.highlight);
      expect(result.annotations[0].selectedText, 'gạch chân');
      expect(result.annotations[0].color.toARGB32() & 0xFFFFFF, 0xFF0000);
      expect(result.annotations[1].pageIndex, 1);
      expect(result.skippedCount, 1);
    });

    test('entity XML được giải mã, tag lồng trong contents bị bỏ', () {
      const xml = '''<xfdf><annot>
<text page="3" rect="1 2 3 4" name="t1"><contents>a &amp; b &lt;c&gt; <b>đậm</b> &#65;&#x42;</contents></text>
</annot></xfdf>''';
      final result = parsePdfXfdf(xml);
      expect(result.isSuccess, isTrue);
      expect(result.annotations.single.note, 'a & b <c> đậm AB');
    });

    test('rect suy từ quadpoints khi thiếu rect; quads lệch thứ tự vẫn đúng', () {
      // Thứ tự điểm cố tình không theo khuôn — min/max phải cứu được bounds.
      const xml = '''<xfdf><annot>
<highlight page="0" quadpoints="50 90 10 110 50 110 10 90" name="q1"><contents>x</contents></highlight>
</annot></xfdf>''';
      final result = parsePdfXfdf(xml);
      expect(result.isSuccess, isTrue);
      final back = result.annotations.single;
      expect(back.bounds.left, closeTo(10, 0.01));
      expect(back.bounds.right, closeTo(50, 0.01));
      expect(back.bounds.top, closeTo(110, 0.01));
      expect(back.bounds.bottom, closeTo(90, 0.01));
      expect(back.lineRects, hasLength(1));
    });

    test('merge theo vị trí: nhập lại cùng tệp không nhân đôi', () {
      final annotations = parsePdfXfdf(xfdfOf([src(), src(id: 'x2', page: 5)]))
          .annotations;
      final once = mergeSidecarAnnotations(local: const [], imported: annotations);
      final twice = mergeSidecarAnnotations(local: once, imported: annotations);
      expect(once, hasLength(2));
      expect(twice, hasLength(2));
    });
  });

  group('tệp hỏng không ném, không nhập bừa', () {
    test('không phải XFDF → notXfdf', () {
      final result = parsePdfXfdf('chỉ là chữ thường');
      expect(result.isSuccess, isFalse);
      expect(result.problem, PdfXfdfProblem.notXfdf);
    });

    test('XFDF rỗng → noUsableAnnotations', () {
      final result = parsePdfXfdf(xfdfOf(const []));
      expect(result.problem, PdfXfdfProblem.noUsableAnnotations);
    });

    test('chỉ có markup không chuyển được → noUsable + skippedCount', () {
      const xml = '<xfdf><annot><stamp page="0" rect="0 0 5 5"/></annot></xfdf>';
      final result = parsePdfXfdf(xml);
      expect(result.problem, PdfXfdfProblem.noUsableAnnotations);
      expect(result.skippedCount, 1);
    });

    test('page âm / rect hỏng bị bỏ qua, phần tử tốt còn lại vẫn nhập', () {
      const xml = '''<xfdf><annot>
<highlight page="-1" rect="0 0 10 10" name="bad"><contents>hỏng</contents></highlight>
<highlight page="2" rect="0 30 10 20" name="good"><contents>tốt</contents></highlight>
</annot></xfdf>''';
      final result = parsePdfXfdf(xml);
      expect(result.isSuccess, isTrue);
      expect(result.annotations, hasLength(1));
      expect(result.annotations.single.pageIndex, 2);
      expect(result.skippedCount, 1);
    });

    test('vượt trần ký tự → tooLarge thay vì cố phân tích', () {
      final result = parsePdfXfdf('<xfdf>' + 'x' * (kPdfXfdfMaxChars + 1));
      expect(result.problem, PdfXfdfProblem.tooLarge);
    });
  });
}
