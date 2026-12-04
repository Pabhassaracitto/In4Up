import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Narrow disk boundary for deterministic full-disk/stalled-write tests.
abstract interface class CabinWavSink {
  void add(List<int> bytes);
  Future<void> flush();
  Future<void> close();
  Future<void> get done;
}

class _IoWavSink implements CabinWavSink {
  _IoWavSink(this.sink);
  final IOSink sink;
  @override
  void add(List<int> bytes) => sink.add(bytes);
  @override
  Future<void> flush() => sink.flush();
  @override
  Future<void> close() async { await sink.close(); }
  @override
  Future<void> get done => sink.done;
}

/// Streaming PCM with bounded buffering and observable, sticky storage failure.
/// A failed sink is never treated as a complete recording. ASR owns its stream;
/// this writer reports failure to its owner instead of throwing from PCM.map.
class CabinWavWriter {
  CabinWavWriter.forSink(this.path, CabinWavSink sink, {
    this.sampleRate = 16000, this.channels = 1, int? maxBufferedBytes,
  }) : _sink = sink,
       maxBufferedBytes = maxBufferedBytes ?? sampleRate * channels * 4 {
    unawaited(sink.done.then<void>((_) {}, onError: (Object error, StackTrace _) {
      _fail(error);
    }));
  }

  static const headerBytes = 44;
  static const bitsPerSample = 16;
  final String path;
  final int sampleRate;
  final int channels;
  final int maxBufferedBytes;
  CabinWavSink? _sink;
  Future<void>? _flushInProgress;
  Future<void>? _closeFuture;
  final List<List<int>> _duringFlush = [];
  int _bufferedBytes = 0;
  int _unflushedBytes = 0;
  int _dataBytes = 0;
  Object? _failure;
  void Function()? _onFailure;

  int get dataBytes => _dataBytes;
  int get bufferedBytes => _bufferedBytes;
  bool get failed => _failure != null;
  int get bytesPerSecond => sampleRate * channels * bitsPerSample ~/ 8;
  Duration get duration => durationForBytes(_dataBytes,
      sampleRate: sampleRate, channels: channels);

  set onFailure(void Function()? callback) {
    _onFailure = callback;
    if (failed) callback?.call();
  }

  void _fail(Object error) {
    if (failed) return;
    _failure = error;
    _duringFlush.clear();
    _bufferedBytes = 0;
    _onFailure?.call();
  }

  static Duration durationForBytes(int dataBytes,
      {int sampleRate = 16000, int channels = 1}) {
    final bps = sampleRate * channels * bitsPerSample ~/ 8;
    if (bps <= 0) return Duration.zero;
    return Duration(microseconds: (dataBytes * 1000000) ~/ bps);
  }

  static Future<CabinWavWriter> open(String path, {
    int sampleRate = 16000, int channels = 1,
  }) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final sink = _IoWavSink(file.openWrite(mode: FileMode.writeOnly));
    final writer = CabinWavWriter.forSink(path, sink,
        sampleRate: sampleRate, channels: channels);
    try {
      sink.add(buildHeader(0, sampleRate: sampleRate, channels: channels));
      await sink.flush(); // Fail before claiming that audio recording opened.
      if (writer.failed) throw FileSystemException('Cannot open Cabin audio', path);
      return writer;
    } catch (_) {
      try { await sink.close(); } catch (_) {}
      rethrow;
    }
  }

  void add(List<int> pcm) {
    final sink = _sink;
    if (sink == null || _closeFuture != null || failed || pcm.isEmpty) return;
    if (pcm.length > maxBufferedBytes ||
        _bufferedBytes + pcm.length > maxBufferedBytes) {
      _fail(StateError('Cabin audio buffer limit exceeded'));
      return;
    }
    try {
      if (_flushInProgress != null) {
        _duringFlush.add(List<int>.of(pcm));
        _bufferedBytes += pcm.length;
      } else {
        sink.add(pcm);
        _unflushedBytes += pcm.length;
      }
      _dataBytes += pcm.length;
      // Bound even the first outstanding disk batch, not just periodic flushes.
      if (_unflushedBytes >= bytesPerSecond && _flushInProgress == null) {
        unawaited(flush());
      }
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> flush() {
    if (_flushInProgress != null) return _flushInProgress!;
    final sink = _sink;
    if (sink == null || failed) return Future<void>.value();
    return _flushInProgress = _flushAndDrain(sink);
  }

  Future<void> _flushAndDrain(CabinWavSink sink) async {
    try {
      do {
        await sink.flush();
        _unflushedBytes = 0;
        if (failed) break;
        final batch = List<List<int>>.of(_duringFlush);
        _duringFlush.clear();
        _bufferedBytes = 0;
        for (final chunk in batch) {
          sink.add(chunk);
          _unflushedBytes += chunk.length;
        }
        // Drain bursts before accepting an unbounded new native write batch.
      } while (_unflushedBytes > 0 && !failed);
    } catch (error) {
      _fail(error);
    } finally {
      _duringFlush.clear();
      _bufferedBytes = 0;
      _flushInProgress = null;
    }
  }

  /// Always attempt close even after flush failure. Repair from actual file
  /// length, not the number of bytes optimistically accepted into an IOSink.
  Future<void> close() => _closeFuture ??= _close();

  Future<void> _close() async {
    final sink = _sink;
    if (sink == null) return;
    try {
      await _flushInProgress;
      if (!failed) await sink.flush();
    } catch (error) {
      _fail(error);
    } finally {
      try { await sink.close(); } catch (error) { _fail(error); }
      _sink = null;
    }
    try {
      if (!await File(path).exists() || await File(path).length() < headerBytes) {
        throw FileSystemException('Missing Cabin audio header', path);
      }
      _dataBytes = await repairHeader(path, sampleRate: sampleRate, channels: channels);
    } catch (error) {
      _fail(error);
    }
    if (failed) throw FileSystemException('Cabin audio storage is incomplete', path);
  }

  static Future<int> repairHeader(String path, {
    int sampleRate = 16000, int channels = 1,
  }) async {
    final file = File(path);
    if (!await file.exists()) return 0;
    final length = await file.length();
    if (length < headerBytes) return 0;
    var dataBytes = length - headerBytes;
    if (dataBytes.isOdd) dataBytes -= 1;
    final raf = await file.open(mode: FileMode.append);
    try {
      await raf.setPosition(0);
      await raf.writeFrom(buildHeader(dataBytes, sampleRate: sampleRate, channels: channels));
      if (length - headerBytes != dataBytes) await raf.truncate(headerBytes + dataBytes);
    } finally {
      await raf.close();
    }
    return dataBytes;
  }

  static Uint8List buildHeader(int dataBytes, {
    int sampleRate = 16000, int channels = 1,
  }) {
    final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
    final blockAlign = channels * bitsPerSample ~/ 8;
    final h = ByteData(headerBytes);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        h.setUint8(offset + i, s.codeUnitAt(i));
      }
    }
    ascii(0, 'RIFF');
    h.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, channels, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, byteRate, Endian.little);
    h.setUint16(32, blockAlign, Endian.little);
    h.setUint16(34, bitsPerSample, Endian.little);
    ascii(36, 'data');
    h.setUint32(40, dataBytes, Endian.little);
    return h.buffer.asUint8List();
  }
}
