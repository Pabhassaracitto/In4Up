// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — sóng âm: THẬT hay ƯỚC LƯỢNG.
//
// HUB rà 2027-01-02: `_generateFakeWaveformStatic` vẫn đang giả dữ liệu khi
// thiếu file/giải mã lỗi mà UI không phân biệt. Bộ kiểm này khoá lại:
//   • nguồn sóng được phơi ra (`none` / `real` / `placeholder`);
//   • MẶC ĐỊNH CŨ KHÔNG ĐỔI: `displayWaveform` vẫn trả sóng ước lượng;
//   • đổi bài ⇒ xoá dữ liệu bài cũ NGAY (không dán sóng bài trước lên bài mới);
//   • bài cũ về muộn không ghi đè bài mới (race);
//   • trần mẫu cứng `maxSamples` nhưng giảm mẫu ĐỀU trên toàn file (giữ peak
//     ở đầu/giữa/cuối, không cắt cụt đuôi);
//   • chống đua theo SỐ HIỆU YÊU CẦU: A₁ → B → A₂ cùng path, `reset()` và
//     `dispose()` giữa lúc chờ;
//   • lỗi trích xuất không ném ra ngoài, chỉ hạ xuống `placeholder`;
//   • mẫu hỏng (NaN/∞) bị loại, giá trị được kẹp 0..1.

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

  test('trần mẫu: giảm ĐỀU trên toàn file, không cắt cụt đuôi', () async {
    // 12.000 mẫu: xung ở ĐẦU (0), GIỮA (6000) và CUỐI (11999); còn lại 0.1.
    const total = 12000;
    final samples = List<double>.filled(total, .1);
    samples[0] = 1.0;
    samples[total ~/ 2] = .9;
    samples[total - 1] = .8;
    final provider = WaveformProvider(
      extractor: (path) async => (samples: samples, real: true),
    );

    await provider.loadWaveform('/nhac/dai.mp3', _duration);

    expect(provider.waveformData.length, WaveformProvider.maxSamples);
    expect(provider.source, WaveformSource.real);
    final reduced = provider.waveformData;
    expect(reduced.first, 1.0, reason: 'xung ở ĐẦU phải còn');
    expect(
      reduced[reduced.length ~/ 2],
      greaterThan(.8),
      reason: 'xung ở GIỮA phải còn',
    );
    expect(reduced.last, greaterThan(.7), reason: 'xung ở CUỐI phải còn');
  });

  test('bỏ mẫu NaN/∞ và kẹp 0..1', () async {
    final provider = WaveformProvider(
      extractor: (path) async => (
        samples: const [.2, double.nan, double.infinity, 2.5, -.5],
        real: true,
      ),
    );

    await provider.loadWaveform('/nhac/hon-hop.mp3', _duration);

    expect(provider.waveformData, const [.2, 1.0, 0.0]);
    expect(provider.source, WaveformSource.real);
  });

  test('toàn NaN ⇒ KHÔNG có mẫu dùng được ⇒ sóng ước lượng (không giả là thật)',
      () async {
    final provider = WaveformProvider(
      extractor: (path) async => (
        samples: const [double.nan, double.nan],
        real: true,
      ),
    );

    await provider.loadWaveform('/nhac/nan.mp3', _duration);

    expect(provider.source, WaveformSource.placeholder);
    expect(provider.waveformData, isNotEmpty);
  });

  test('trong lúc ĐANG TẢI bài khác: nguồn là `none`, không gắn nhãn của bài cũ',
      () async {
    var gate = Completer<void>();
    final provider = WaveformProvider(
      extractor: (path) async {
        await gate.future;
        return (samples: const [.5], real: path.contains('a.mp3'));
      },
    );

    final first = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    gate.complete();
    await first;
    expect(provider.source, WaveformSource.real);

    gate = Completer<void>();
    final second = provider.loadWaveform('/nhac/b.mp3', _duration);
    await flushMicrotasks();
    expect(provider.isLoading, isTrue);
    expect(provider.source, WaveformSource.none);
    expect(provider.waveformData, isEmpty);
    gate.complete();
    await second;
    expect(provider.source, WaveformSource.placeholder);
  });

  test('A₁ → B → A₂ CÙNG PATH: A₁ về muộn không ghi đè A₂', () async {
    final gates = <String, List<Completer<void>>>{};
    final provider = WaveformProvider(
      extractor: (path) async {
        final gate = Completer<void>();
        final list = gates.putIfAbsent(path, () => <Completer<void>>[]);
        list.add(gate);
        final ordinal = list.length; // 1-based: A₁ = 1, A₂ = 2
        await gate.future;
        // Mỗi lần trích xuất trả một giá trị khác nhau để phân biệt ai ghi.
        return (samples: <double>[.1 * ordinal], real: true);
      },
    );

    final a1 = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    final b = provider.loadWaveform('/nhac/b.mp3', _duration);
    await flushMicrotasks();
    final a2 = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();

    // A₂ xong trước ⇒ state thuộc A₂.
    gates['/nhac/a.mp3']![1].complete();
    await a2;
    expect(provider.currentFilePath, '/nhac/a.mp3');
    expect(provider.waveformData, const [.2]);
    expect(provider.isLoading, isFalse);

    // A₁ và B về muộn: KHÔNG được ghi đè, KHÔNG được đổi cờ loading.
    gates['/nhac/a.mp3']![0].complete();
    await a1;
    gates['/nhac/b.mp3']![0].complete();
    await b;

    expect(provider.currentFilePath, '/nhac/a.mp3');
    expect(provider.waveformData, const [.2]);
    expect(provider.source, WaveformSource.real);
    expect(provider.isLoading, isFalse);
  });

  test('`reset()` giữa lúc chờ ⇒ yêu cầu cũ không ghi vào state mới', () async {
    final gate = Completer<void>();
    final provider = WaveformProvider(
      extractor: (path) async {
        await gate.future;
        return (samples: const [.7], real: true);
      },
    );

    final pending = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    provider.reset();
    expect(provider.currentFilePath, isNull);
    expect(provider.source, WaveformSource.none);
    expect(provider.isLoading, isFalse);

    gate.complete();
    await pending;

    expect(provider.currentFilePath, isNull);
    expect(provider.waveformData, isEmpty);
    expect(provider.source, WaveformSource.none);
    expect(provider.isLoading, isFalse);
  });

  test('`dispose()` giữa lúc chờ ⇒ không ghi, không ném', () async {
    final gate = Completer<void>();
    final provider = WaveformProvider(
      extractor: (path) async {
        await gate.future;
        return (samples: const [.7], real: true);
      },
    );

    final pending = provider.loadWaveform('/nhac/a.mp3', _duration);
    await flushMicrotasks();
    provider.dispose();

    gate.complete();
    await pending;

    expect(provider.source, WaveformSource.none);
    expect(provider.waveformData, isEmpty);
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
