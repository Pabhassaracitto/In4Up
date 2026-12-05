import 'dart:typed_data';

/// RIPEMD-128, required by MDict's keyword-index obfuscation. Implemented from
/// the public specification; used only to derive a local decryption key from
/// the block checksum. It performs no I/O and reads no user identity.
Uint8List ripemd128(List<int> message) {
  const r = <int>[
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    7, 4, 13, 1, 10, 6, 15, 3, 12, 0, 9, 5, 2, 14, 11, 8,
    3, 10, 14, 4, 9, 15, 8, 1, 2, 7, 0, 6, 13, 11, 5, 12,
    1, 9, 11, 10, 0, 8, 12, 4, 13, 3, 7, 15, 14, 5, 6, 2,
  ];
  const rp = <int>[
    5, 14, 7, 0, 9, 2, 11, 4, 13, 6, 15, 8, 1, 10, 3, 12,
    6, 11, 3, 7, 0, 13, 5, 10, 14, 15, 8, 12, 4, 9, 1, 2,
    15, 5, 1, 3, 7, 14, 6, 9, 11, 8, 12, 2, 10, 0, 4, 13,
    8, 6, 4, 1, 3, 11, 15, 0, 5, 12, 2, 13, 9, 7, 10, 14,
  ];
  const s = <int>[
    11, 14, 15, 12, 5, 8, 7, 9, 11, 13, 14, 15, 6, 7, 9, 8,
    7, 6, 8, 13, 11, 9, 7, 15, 7, 12, 15, 9, 11, 7, 13, 12,
    11, 13, 6, 7, 14, 9, 13, 15, 14, 8, 13, 6, 5, 12, 7, 5,
    11, 12, 14, 15, 14, 15, 9, 8, 9, 14, 5, 6, 8, 6, 5, 12,
  ];
  const sp = <int>[
    8, 9, 9, 11, 13, 15, 15, 5, 7, 7, 8, 11, 14, 14, 12, 6,
    9, 13, 15, 7, 12, 8, 9, 11, 7, 7, 12, 7, 6, 15, 13, 11,
    9, 7, 15, 11, 8, 6, 6, 14, 12, 13, 5, 14, 13, 13, 7, 5,
    15, 5, 8, 11, 14, 14, 6, 14, 6, 9, 12, 9, 12, 5, 15, 8,
  ];
  const kl = <int>[
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x5a827999, 0x5a827999, 0x5a827999, 0x5a827999,
    0x5a827999, 0x5a827999, 0x5a827999, 0x5a827999,
    0x5a827999, 0x5a827999, 0x5a827999, 0x5a827999,
    0x5a827999, 0x5a827999, 0x5a827999, 0x5a827999,
    0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1,
    0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1,
    0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1,
    0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1, 0x6ed9eba1,
    0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc,
    0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc,
    0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc,
    0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc, 0x8f1bbcdc,
  ];
  const kr = <int>[
    0x50a28be6, 0x50a28be6, 0x50a28be6, 0x50a28be6,
    0x50a28be6, 0x50a28be6, 0x50a28be6, 0x50a28be6,
    0x50a28be6, 0x50a28be6, 0x50a28be6, 0x50a28be6,
    0x50a28be6, 0x50a28be6, 0x50a28be6, 0x50a28be6,
    0x5c4dd124, 0x5c4dd124, 0x5c4dd124, 0x5c4dd124,
    0x5c4dd124, 0x5c4dd124, 0x5c4dd124, 0x5c4dd124,
    0x5c4dd124, 0x5c4dd124, 0x5c4dd124, 0x5c4dd124,
    0x5c4dd124, 0x5c4dd124, 0x5c4dd124, 0x5c4dd124,
    0x6d703ef3, 0x6d703ef3, 0x6d703ef3, 0x6d703ef3,
    0x6d703ef3, 0x6d703ef3, 0x6d703ef3, 0x6d703ef3,
    0x6d703ef3, 0x6d703ef3, 0x6d703ef3, 0x6d703ef3,
    0x6d703ef3, 0x6d703ef3, 0x6d703ef3, 0x6d703ef3,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
    0x00000000, 0x00000000, 0x00000000, 0x00000000,
  ];

  final bytes = Uint8List.fromList(message);
  final bitLength = bytes.length * 8;
  final paddedLength = ((bytes.length + 8) ~/ 64 + 1) * 64;
  final padded = Uint8List(paddedLength)..setRange(0, bytes.length, bytes);
  padded[bytes.length] = 0x80;
  final lengthView = ByteData.sublistView(padded);
  lengthView.setUint32(paddedLength - 8, bitLength & 0xffffffff, Endian.little);
  lengthView.setUint32(paddedLength - 4, (bitLength ~/ 0x100000000) & 0xffffffff,
      Endian.little);

  var h0 = 0x67452301, h1 = 0xefcdab89, h2 = 0x98badcfe, h3 = 0x10325476;
  final words = ByteData.sublistView(padded);
  for (var block = 0; block < paddedLength; block += 64) {
    final x = List<int>.generate(
        16, (i) => words.getUint32(block + i * 4, Endian.little));
    var a = h0, b = h1, c = h2, d = h3;
    var ap = h0, bp = h1, cp = h2, dp = h3;
    for (var j = 0; j < 64; j++) {
      var t = _rol(
          _add4(a, _f(j, b, c, d), x[r[j]], kl[j]), s[j]);
      a = d;
      d = c;
      c = b;
      b = t;
      t = _rol(
          _add4(ap, _f(63 - j, bp, cp, dp), x[rp[j]], kr[j]), sp[j]);
      ap = dp;
      dp = cp;
      cp = bp;
      bp = t;
    }
    final t = _add3(h1, c, dp);
    h1 = _add3(h2, d, ap);
    h2 = _add3(h3, a, bp);
    h3 = _add3(h0, b, cp);
    h0 = t;
  }

  final out = ByteData(16)
    ..setUint32(0, h0, Endian.little)
    ..setUint32(4, h1, Endian.little)
    ..setUint32(8, h2, Endian.little)
    ..setUint32(12, h3, Endian.little);
  return out.buffer.asUint8List();
}

int _f(int j, int x, int y, int z) {
  if (j < 16) return (x ^ y ^ z) & 0xffffffff;
  if (j < 32) return ((x & y) | (~x & z)) & 0xffffffff;
  if (j < 48) return ((x | ~y) ^ z) & 0xffffffff;
  return ((x & z) | (y & ~z)) & 0xffffffff;
}

int _rol(int value, int bits) =>
    ((value << bits) | (value >>> (32 - bits))) & 0xffffffff;

int _add3(int a, int b, int c) => (a + b + c) & 0xffffffff;
int _add4(int a, int b, int c, int d) => (a + b + c + d) & 0xffffffff;
