import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'dict_audio_policy.dart';
import 'dict_media_issue.dart';
import 'dict_mdd_worker.dart';
import 'dictionary_service.dart';

abstract interface class DictAudioRead {
  Future<Uint8List?> get result;
  Future<void> cancel();
}

class _MddAudioRead implements DictAudioRead {
  final MddReadTask task;
  _MddAudioRead(this.task);
  @override
  Future<Uint8List?> get result => task.result;
  @override
  Future<void> cancel() => task.cancel();
}

abstract interface class DictAudioTransport {
  Future<void> prepare(Uint8List bytes, String extension);
  Future<void> play();
  Future<void> stop();
  Future<void> dispose();
}

/// A private temporary file, never the HTML-provided key or a source path.
class _PlatformAudioTransport implements DictAudioTransport {
  final AudioPlayer _player = AudioPlayer();
  Directory? _directory;

  @override
  Future<void> prepare(Uint8List bytes, String extension) async {
    final root = await getTemporaryDirectory();
    final dir = _directory = await root.createTemp('in4up-dict-audio-');
    final file = File('${dir.path}/clip.$extension');
    await file.writeAsBytes(bytes, flush: true);
    await _player.setFilePath(file.path);
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> dispose() async {
    try { await _player.dispose(); } finally {
      final dir = _directory;
      if (dir != null) {
        try { await dir.delete(recursive: true); } catch (_) { /* best effort */ }
      }
    }
  }
}

/// One explicit play request with cooperative cancellation and cleanup.
/// A stuck native provider/player can delay cancellation until I/O returns.
class DictAudioPlayback {
  final Future<DictAudioRead> Function(String id, String key) _startRead;
  final DictAudioTransport Function() _transportFactory;
  DictAudioRead? _read;
  DictAudioTransport? _transport;
  bool _cancelled = false;
  bool _playing = false;
  Future<void>? _cancellation;
  static DictAudioPlayback? _active;
  late final Future<void> done;

  DictAudioPlayback(String id, String key, {
    Future<DictAudioRead> Function(String, String)? startRead,
    DictAudioTransport Function()? transportFactory,
  }) : _startRead = startRead ?? _defaultRead,
       _transportFactory = transportFactory ?? _PlatformAudioTransport.new {
    final previous = _active;
    _active = this;
    done = _runExclusive(id, key, previous);
  }

  Future<void> _runExclusive(String id, String key, DictAudioPlayback? previous) async {
    try {
      if (previous != null) await previous.cancel();
      if (!_cancelled) await _run(id, key);
    } finally {
      if (identical(_active, this)) _active = null;
    }
  }

  static Future<DictAudioRead> _defaultRead(String id, String key) async => _MddAudioRead(
    await DictionaryService.instance.startMddResourceBatch(id, [key],
      maxItemBytes: DictAudioPolicy.maxBytes, maxTotalBytes: DictAudioPolicy.maxBytes));

  Future<void> _run(String id, String key) async {
    try {
      if (DictAudioPolicy.key(key) != key) throw const FormatException('Invalid audio key');
      final read = await _startRead(id, key);
      // Attach an error handler immediately even if cancellation preceded start.
      final result = read.result;
      if (_cancelled) {
        unawaited(result.then<void>((_) {}, onError: (Object _) {}));
        await read.cancel();
        return;
      }
      _read = read;
      final bytes = await result;
      _read = null;
      if (_cancelled) return;
      if (bytes == null) throw const DictMediaException(DictMediaIssue.missing);
      if (!DictAudioPolicy.validBytes(key, bytes)) {
        throw const DictMediaException(DictMediaIssue.invalidMedia);
      }
      final transport = _transport = _transportFactory();
      await transport.prepare(bytes, key.endsWith('.wav') ? 'wav' : 'mp3');
      if (_cancelled) return;
      _playing = true;
      try {
        await transport.play().timeout(DictAudioPolicy.maxDuration, onTimeout: () async {
          await transport.stop();
          throw TimeoutException('Dictionary audio exceeded the time limit');
        });
      } finally { _playing = false; }
    } finally {
      _read = null;
      final transport = _transport;
      _transport = null;
      if (transport != null) await transport.dispose();
    }
  }

  Future<void> cancel() => _cancellation ??= _cancel();

  Future<void> _cancel() async {
    _cancelled = true;
    final read = _read;
    if (read != null) {
      try { await read.cancel(); } catch (_) {}
    }
    final transport = _transport;
    if (_playing && transport != null) {
      try { await transport.stop(); } catch (_) {}
    }
    try { await done; } catch (_) {}
  }
}
