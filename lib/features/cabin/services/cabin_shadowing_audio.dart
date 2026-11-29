import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'cabin_playback_queue.dart';
import 'cabin_shadowing_controller.dart';

class CabinLocalShadowingRecorder implements CabinShadowingRecorder {
  AudioRecorder? _recorder;
  AudioRecorder get _native => _recorder ??= AudioRecorder();
  bool _started = false;

  @override
  Future<bool> hasPermission() => _native.hasPermission();

  @override
  Future<void> start(String path) async {
    // Include partial native starts in stop/dispose recovery.
    _started = true;
    await _native.start(const RecordConfig(encoder: AudioEncoder.wav,
        sampleRate: 44100, numChannels: 1), path: path);
  }

  @override
  Future<void> stop() async {
    if (!_started) return;
    await _native.stop();
    _started = false;
  }

  @override
  Future<void> dispose() async {
    final recorder = _recorder;
    await recorder?.dispose();
    _recorder = null;
    _started = false;
  }
}

class CabinLocalShadowingFiles implements CabinShadowingFiles {
  CabinLocalShadowingFiles._(this.directory);
  final Directory directory;

  static Future<CabinShadowingFiles> create() async {
    final root = await getTemporaryDirectory();
    return createIn(root);
  }

  /// Also usable with a host-test temporary root; always creates its own child.
  static Future<CabinShadowingFiles> createIn(Directory root) async {
    return CabinLocalShadowingFiles._(
        await Directory('${root.path}/cabin_practice_').createTemp());
  }

  @override
  String get takePath => '${directory.path}/take.wav';

  @override
  Future<bool> hasTake() async {
    final file = File(takePath);
    return await file.exists() && await file.length() > 44;
  }

  @override
  Future<void> delete() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}

/// A separate player, never the global TTS transport. All native mutations are
/// serialized; stop invalidates a pending file load before it can become audible.
class CabinLocalShadowingPlayback implements CabinShadowingPlayback {
  final AudioPlayer _player = AudioPlayer();
  final CabinPlaybackQueue _queue = CabinPlaybackQueue();
  Completer<Object?>? _completion;

  void _finish() {
    final completion = _completion;
    _completion = null;
    if (completion != null && !completion.isCompleted) completion.complete();
  }

  @override
  Future<void> play(String path, {Duration? start, Duration? end}) async {
    _finish();
    final done = Completer<Object?>();
    _completion = done;
    await _queue.run((current) async {
      await _player.stop();
      if (!current()) return;
      final duration = await _player.setFilePath(path);
      if (!current()) return;
      if (start != null && (duration == null || start < Duration.zero ||
          end == null || end > duration || end <= start)) {
        throw StateError('invalid_range');
      }
      await _player.setClip(start: start, end: end);
      if (!current()) return;
      await _player.setLoopMode(LoopMode.off);
      if (!current()) return;
      await _player.seek(Duration.zero);
      if (!current()) return;
      unawaited(_player.play().then((_) {
        if (!done.isCompleted) done.complete();
      }, onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.complete(error);
      }));
    });
    final error = await done.future;
    if (error != null) throw error;
  }

  @override
  Future<void> stop() {
    _finish();
    return _queue.run((_) => _player.stop());
  }

  @override
  Future<void> dispose() async {
    _finish();
    await _queue.run((_) => _player.stop());
    _queue.close();
    await _player.dispose();
  }
}
