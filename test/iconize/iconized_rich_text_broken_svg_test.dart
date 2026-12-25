// ICONIZE-001 — nghiệm thu HUB #355 mục 5: SVG hỏng chỉ lộ KHI DECODE
// (bất đồng bộ trong flutter_svg) — try/catch quanh constructor không
// chứng minh được keep-text. Test này đóng gói bundle THẬT chứa bytes
// rác theo đúng format ICNB0001 rồi render KHÔNG override: kỳ vọng
// errorBuilder trả về đúng từ gốc, không exception lọt ra ngoài.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/iconize/data/iconize_binary.dart';
import 'package:in4up/features/iconize/models/iconize_span.dart';
import 'package:in4up/features/iconize/widgets/iconized_rich_text.dart';

/// Đóng gói icons_bundle.bin tối thiểu: 1 entry tên [name] với payload
/// [data] (hợp đồng tool/iconize/README.md — header 16B, TOC 14B/entry,
/// name blob rồi data blob, offset relative vào từng blob).
Uint8List _bundleWith(String name, List<int> data) {
  final nameBytes = ascii.encode(name);
  final out = BytesBuilder();
  out.add(ascii.encode('ICNB0001'));
  final header = ByteData(8)
    ..setUint32(0, 1, Endian.little) // version
    ..setUint32(4, 1, Endian.little); // count
  out.add(header.buffer.asUint8List());
  final toc = ByteData(14)
    ..setUint32(0, 0, Endian.little) // dataOff
    ..setUint32(4, data.length, Endian.little) // dataLen
    ..setUint32(8, 0, Endian.little) // nameOff
    ..setUint16(12, nameBytes.length, Endian.little); // nameLen
  out.add(toc.buffer.asUint8List());
  out.add(nameBytes);
  out.add(data);
  return out.toBytes();
}

void main() {
  testWidgets('SVG rác trong bundle → errorBuilder giữ CHỮ, không throw',
      (tester) async {
    final bundle = IconsBundle(
        _bundleWith('bad', utf8.encode('đây chắc chắn không phải svg')));

    const text = 'The cat sleeps.';
    final result = IconizeResult(
      plainText: text,
      spans: const [
        IconizeSpan(
          start: 4,
          end: 7,
          surfaceForm: 'cat',
          lemma: 'cat',
          pos: 'NOUN',
          concreteness: 4.9,
          iconAssetRef: 'bundle:bad',
          source: IconizeSource.localTwemoji,
        ),
      ],
      density: IconizeDensity.medium,
      actualIconPercent: 25,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: IconizedRichText(result: result, iconsBundle: bundle),
      ),
    ));
    await tester.pumpAndSettle();

    // Keep-text: từ gốc quay lại dạng chữ, không ô trống, không crash.
    expect(find.text('cat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tên không có trong bundle → giữ chữ ngay từ build',
      (tester) async {
    final bundle = IconsBundle(_bundleWith('1f408', utf8.encode('<svg/>')));

    const text = 'A dog runs.';
    final result = IconizeResult(
      plainText: text,
      spans: const [
        IconizeSpan(
          start: 2,
          end: 5,
          surfaceForm: 'dog',
          lemma: 'dog',
          pos: 'NOUN',
          concreteness: 4.8,
          iconAssetRef: 'bundle:khong-ton-tai',
          source: IconizeSource.localTwemoji,
        ),
      ],
      density: IconizeDensity.medium,
      actualIconPercent: 33,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: IconizedRichText(result: result, iconsBundle: bundle),
      ),
    ));

    final rich = tester.widget<Text>(find.byType(Text).first);
    final flat = rich.textSpan!.toPlainText();
    expect(flat, text); // nguyên văn — keep-text
    expect(tester.takeException(), isNull);
  });
}
