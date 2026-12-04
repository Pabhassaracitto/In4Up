import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_stt/vad/buffered_pcm_stream.dart';
import 'package:in4up_stt/vad/pcm16_chunk_decoder.dart';

void main() {
  test('retains bounded startup PCM and forwards subsequent chunks', () async {
    final source = StreamController<List<int>>.broadcast(sync: true);
    final buffer = BufferedPcmStream(source.stream, maxBytes: 4);
    source.add([1, 2]);
    source.add([3, 4]);
    source.add([5, 6]);
    final received = <List<int>>[];
    final sub = buffer.stream.listen(received.add);
    await Future<void>.delayed(Duration.zero);
    source.add([7, 8]);
    await Future<void>.delayed(Duration.zero);
    expect(received, [[3, 4], [5, 6], [7, 8]]);
    await sub.cancel();
    await buffer.dispose();
    await source.close();
  });

  test('initialization failure releases source without a consumer', () async {
    final source = StreamController<List<int>>.broadcast(sync: true);
    final buffer = BufferedPcmStream(source.stream);
    source.add([1, 2]);
    await buffer.dispose();
    expect(source.hasListener, isFalse);
    await source.close();
  });
  test('retains the tail when a single startup chunk exceeds the limit', () async {
    final source = StreamController<List<int>>.broadcast(sync: true);
    final buffer = BufferedPcmStream(source.stream, maxBytes: 4);
    source.add([1, 2, 3, 4, 5, 6]);
    final received = <List<int>>[];
    final sub = buffer.stream.listen(received.add);
    await Future<void>.delayed(Duration.zero);
    expect(received, [[3, 4, 5, 6]]);
    await sub.cancel();
    await buffer.dispose();
    await source.close();
  });

  test('copies a reused PCM buffer even after the listener attaches', () async {
    final source = StreamController<List<int>>.broadcast(sync: true);
    final buffer = BufferedPcmStream(source.stream);
    final received = <List<int>>[];
    final sub = buffer.stream.listen(received.add);
    final data = [1, 2];
    source.add(data);
    data[0] = 9;
    await Future<void>.delayed(Duration.zero);
    expect(received, [[1, 2]]);
    await sub.cancel();
    await buffer.dispose();
    await source.close();
  });

  test('drops whole PCM16 samples even across odd-sized startup chunks', () async {
    final source = StreamController<List<int>>.broadcast(sync: true);
    final buffer = BufferedPcmStream(source.stream, maxBytes: 4);
    source.add([1]);
    source.add([2, 3, 4, 5]);
    final received = <List<int>>[];
    final sub = buffer.stream.listen(received.add);
    await Future<void>.delayed(Duration.zero);
    expect(received.expand((chunk) => chunk).toList(), [3, 4, 5]);
    await sub.cancel();
    await buffer.dispose();
    await source.close();
  });

  test('decoder joins split PCM16 samples and resets between sessions', () {
    final decoder = Pcm16ChunkDecoder();
    expect(decoder.convert([0xff]), isEmpty);
    expect(decoder.convert([]), isEmpty);
    final first = decoder.convert([0x7f, 0x00]);
    expect(first.single, closeTo(32767 / 32768, 0.00001));
    expect(decoder.convert([0x80]).single, -1.0);
    decoder.convert([0xff]);
    decoder.reset();
    expect(decoder.convert([0x00, 0x00]).single, 0.0);
  });

}
