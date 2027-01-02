// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — sóng âm: THẬT hay ƯỚC LƯỢNG.
//
// HUB rà 2027-01-02: `_generateFakeWaveformStatic` vẫn đang giả dữ liệu khi
// thiếu file/giải mã lỗi mà UI không phân biệt. Bộ kiểm này khoá lại:
//   • nguồn sóng được phơi ra (`none` / `real` / `placeholder`);
//   • MẶC ĐỊNH CŨ KHÔNG ĐỔI: `displayWaveform` vẫn trả sóng ước lượng;
//   • đổi bài ⇒ xoá dữ liệu bài cũ NGAY (không dán sóng bài trước lên bài mới);
//   • bài cũ về muộn không ghi đè bài mới (race);
//   • trần mẫu cứng `maxSamples`;
//   • lỗi trích xuất không ném ra ngoài, chỉ hạ xuống `placeholder`.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/waveform_source.dart';
import 'package:in4up/providers/waveform_provider.dart';

const _duration = Duration(seconds: 30);

Future<void> flushMicrotasks() => Future<void>.delayed(Duration.zero);

void main() {
  test('chưa tải gì ⇒ nguồn none; `displayWaveform` vẫn như cũ (không đổi '
      'hành vi mặc định)', () {
    final provider = WaveformProvider();

    expect(provider.source, WaveformSource.none);
    expect(provider.hasRealData, isFalse);
    expect(provider.isPlaceholder, isFalse);
    expect(provider.waveformData, isEmpty);
    expect(provider.displayWaveform, isNotEmpty);
  });

  test('mẫu THẬT từ file ⇒ nguồn real, đúng số mẫu, hết loading', () async {
    final provider = WaveformProvider(
      extractor: (path) async =>
          (samples: List<double>.filled(10, .5), real: true),
    );

    await provider.loadWaveform('/nhac/a.mp3', _duration);

    expect(provider.source, WaveformSource.real);
    expect(provider.hasRealData, isTrue);
    expect(provider.isPlaceholder, isFalse);
    expect(provider.waveformData.length, 10);
    expect(provider.isLoading, isFalse);
  });

  test('sóng ước lượng ⇒ nguồn placeholder, KHÔNG giả là thật', () async {
    final provider = WaveformProvider(
      extractor: (path) async => (samples: const [.1, .2, .3], real: false),
    );

    await provider.loadWaveform('/nhac/khong-co.mp3', _duration);

    expect(provider.source, WaveformSource.placeholder);
    expect(provider.isPlaceholder, isTrue);
    expect(provider.hasRealData, isFalse);
    expect(provider.waveformData.length, 3);
  });

  test('extractor ném lỗi ⇒ placeholder, không ném ra ngoài', () async {
    final provider = WaveformProvider(
      extractor: (path) async => throw StateError('boom'),
    );

    await provider.loadWaveform('/nhac/hong.mp3', _duration);

    expect(provider.source, WaveformSource.placeholder);
    expect(provider.waveformData, isNotEmpty);
    expect(provider.isLoading, isFalse);
  });

  test('trần mẫu cứng: cắt về `maxSamples`', () async {
    final many = List<double>.generate(
      WaveformProvider.maxSamples + 500,
      (index) => .5,
    );
    final provider = WaveformProvider(
      extractor: (path) async => (samples: many, real: true),
    );

    await provider.loadWaveform('/nhac/dai.mp3', _duration);

    expect(provider.waveformData.length, WaveformProvider.maxSamples);
    expect(provider.source, WaveformSource.real);
  });

  test('ĐỔI BÀI ⇒ xoá dữ liệu bài cũ NGAY khi bắt đầu tải bài mới', () async {
    final gates = <String, Completer<void>>{};
    final provider = WaveformProvider(
      extractor: (path) async {
        final gate = Completer<void>();
        gates[path] = gate;
        await gate.future;
        return (samples: const [.9], real: true);
      },
    );

    final first = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    gates['/nhac/a.mp3']!.complete();
    await first;
    expect(provider.source, WaveformSource.real);
    expect(provider.waveformData, const [.9]);

    final second = provider.loadWaveform('/nhac/b.mp3', _duration);
    await flushMicrotasks();
    // Ngay khi đổi bài: không còn dữ liệu của bài trước.
    expect(provider.waveformData, isEmpty);
    expect(provider.source, WaveformSource.none);
    expect(provider.isLoading, isTrue);

    gates['/nhac/b.mp3']!.complete();
    await second;
    expect(provider.source, WaveformSource.real);
  });

  test('bài CŨ về muộn không ghi đè bài mới (race)', () async {
    final gates = <String, Completer<void>>{};
    final provider = WaveformProvider(
      extractor: (path) async {
        final gate = Completer<void>();
        gates[path] = gate;
        await gate.future;
        return (samples: path.contains('a.mp3') ? const [.1] : const [.8],
            real: true);
      },
    );

    final first = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    final second = provider.loadWaveform('/nhac/b.mp3', _duration);
    await flushMicrotasks();

    // Bài mới xong trước, bài cũ xong sau.
    gates['/nhac/b.mp3']!.complete();
    await second;
    gates['/nhac/a.mp3']!.complete();
    await first;

    expect(provider.currentFilePath, '/nhac/b.mp3');
    expect(provider.waveformData, const [.8]);
    expect(provider.source, WaveformSource.real);
  });
}
