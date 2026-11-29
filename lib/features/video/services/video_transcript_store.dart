import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/video_info.dart';
import 'subtitle_parser.dart';

/// App-owned transcripts, separate from the source video and its subtitle.
/// Each save writes an immutable revision before switching the current pointer.
class VideoTranscriptStore {
  VideoTranscriptStore({Future<Directory> Function()? directory})
      : _directory = directory ?? _defaultDirectory;

  static final VideoTranscriptStore instance = VideoTranscriptStore();
  final Future<Directory> Function() _directory;
  final Map<String, Future<void>> _tails = {};

  static Future<Directory> _defaultDirectory() async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, 'video_transcripts'));

  static String _key(String id) => sha256.convert(utf8.encode(id)).toString();

  Future<Directory> _videoDirectory(String id) async {
    final root = await _directory();
    return Directory(p.join(root.path, _key(id)));
  }

  Future<VideoTranscript?> load(VideoInfo video) async {
    final directory = await _videoDirectory(video.id);
    final pointer = File(p.join(directory.path, 'current.json'));
    if (!await pointer.exists()) return null;
    final index = jsonDecode(await pointer.readAsString()) as Map<String, dynamic>;
    final revision = index['revision'];
    // Never let an index escape the app-owned directory.
    if (revision is! String || !RegExp(r'^[a-f0-9-]+\.json$').hasMatch(revision)) {
      throw const FormatException('Invalid transcript revision');
    }
    final content = await File(p.join(directory.path, revision)).readAsString();
    if ('${sha256.convert(utf8.encode(content))}.json' != revision) {
      throw const FormatException('Corrupt transcript revision');
    }
    final data = jsonDecode(content) as Map<String, dynamic>;
    if (data['version'] != 1 || data['videoId'] != video.id) return null;
    final size = data['sourceSize'] as int? ?? 0;
    final modified = data['sourceModified'] as int?;
    if (size > 0 && video.sizeBytes > 0 && size != video.sizeBytes) return null;
    if (modified != null && video.dateModified != null &&
        modified != video.dateModified!.millisecondsSinceEpoch) return null;
    final raw = data['cues'] as List<dynamic>;
    final cues = raw.map((item) {
      final cue = item as Map<String, dynamic>;
      return SubtitleCue(
        start: Duration(milliseconds: cue['startMs'] as int),
        end: Duration(milliseconds: cue['endMs'] as int),
        text: cue['text'] as String,
      );
    }).toList();
    _validate(cues);
    return VideoTranscript(cues: cues, enabled: index['enabled'] == true);
  }

  Future<void> save(VideoInfo video, List<SubtitleCue> cues, {bool enabled = true}) =>
      _serialized(video.id, () async {
        _validate(cues);
        final dir = await _videoDirectory(video.id);
        await dir.create(recursive: true);
        final content = jsonEncode({
          'version': 1,
          'videoId': video.id,
          'sourceSize': video.sizeBytes,
          'sourceModified': video.dateModified?.millisecondsSinceEpoch,
          'cues': [
            for (final cue in cues)
              {'startMs': cue.start.inMilliseconds, 'endMs': cue.end.inMilliseconds, 'text': cue.text},
          ],
        });
        final digest = sha256.convert(utf8.encode(content)).toString();
        final revision = '$digest.json';
        final file = File(p.join(dir.path, revision));
        if (!await file.exists() || await file.readAsString() != content) {
          final temporary = File(p.join(dir.path, '$digest.tmp'));
          try {
            await temporary.writeAsString(content, flush: true);
            await temporary.rename(file.path);
          } finally {
            if (await temporary.exists()) await temporary.delete();
          }
        }
        await _writePointer(dir, revision, enabled);
      });

  Future<void> setEnabled(VideoInfo video, bool enabled) =>
      _serialized(video.id, () async {
        final existing = await load(video);
        if (existing == null) throw StateError('Transcript not found');
        final dir = await _videoDirectory(video.id);
        final pointer = File(p.join(dir.path, 'current.json'));
        final index = jsonDecode(await pointer.readAsString()) as Map<String, dynamic>;
        await _writePointer(dir, index['revision'] as String, enabled);
      });

  Future<void> _writePointer(Directory dir, String revision, bool enabled) async {
    final temp = File(p.join(dir.path, 'current-${DateTime.now().microsecondsSinceEpoch}.tmp'));
    try {
      await temp.writeAsString(jsonEncode({'revision': revision, 'enabled': enabled}), flush: true);
      await temp.rename(p.join(dir.path, 'current.json'));
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  Future<void> _serialized(String id, Future<void> Function() action) {
    final previous = _tails[id] ?? Future<void>.value();
    final future = previous.catchError((Object _) {}).then((_) => action());
    _tails[id] = future;
    future.whenComplete(() {
      if (identical(_tails[id], future)) _tails.remove(id);
    }).ignore();
    return future;
  }

  static void _validate(List<SubtitleCue> cues) {
    if (cues.isEmpty || cues.any((c) => c.start < Duration.zero ||
        c.end <= c.start || c.text.trim().isEmpty)) {
      throw const FormatException('Invalid transcript cues');
    }
  }
}

class VideoTranscript {
  const VideoTranscript({required this.cues, required this.enabled});
  final List<SubtitleCue> cues;
  final bool enabled;
}
