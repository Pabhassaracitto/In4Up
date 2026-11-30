import 'dart:typed_data';

/// Converts a sequence of little-endian PCM16 byte chunks without losing a
/// sample when a chunk boundary falls between its two bytes.
class Pcm16ChunkDecoder {
  int? _pendingByte;

  Float32List convert(List<int> bytes) {
    final pending = _pendingByte;
    final length = bytes.length + (pending == null ? 0 : 1);
    final wholeLength = length - length % 2;
    final whole = Uint8List(wholeLength);
    var input = 0;
    var output = 0;
    if (pending != null && wholeLength > 0) {
      whole[output++] = pending;
    }
    while (output < wholeLength) {
      whole[output++] = bytes[input++];
    }
    if (input < bytes.length) {
      _pendingByte = bytes[input];
    } else if (pending != null && wholeLength == 0) {
      _pendingByte = pending;
    } else {
      _pendingByte = null;
    }

    final data = ByteData.sublistView(whole);
    final samples = Float32List(wholeLength ~/ 2);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return samples;
  }

  /// Do not join a dangling byte with the first sample of the next session.
  void reset() => _pendingByte = null;
}
