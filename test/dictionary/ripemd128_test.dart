import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/services/ripemd128.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  test('RIPEMD-128 matches published test vectors', () {
    expect(hex(ripemd128(const [])), 'cdf26213a150dc3ecb610f18f6b38b46');
    expect(hex(ripemd128(utf8.encode('a'))),
        '86be7afa339d0fc7cfc785e72f578d33');
    expect(hex(ripemd128(utf8.encode('abc'))),
        'c14a12199c66e4ba84636b0f69144c77');
  });
}
