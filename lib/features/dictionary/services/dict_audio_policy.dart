import 'dart:typed_data';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import 'mdd_reader.dart';

/// Untrusted entry markup can only name a key in its own registered MDD.
class DictAudioPolicy {
  static const maxKeys = 4;
  static const maxBytes = 2 * 1024 * 1024;
  static const maxDuration = Duration(seconds: 30);

  static String? key(String raw, {bool requireScheme = false}) {
    var value = raw.trim();
    if (value.toLowerCase().startsWith('sound://')) {
      value = value.substring(8);
    } else if (requireScheme) {
      return null;
    }
    final key = MddReader.normalizeReference(value);
    if (key == null || !(key.endsWith('.wav') || key.endsWith('.mp3'))) return null;
    return key;
  }

  static List<String> extract(String definition, {String? audioPath}) {
    final found = <String>{};
    final explicit = audioPath == null ? null : key(audioPath);
    if (explicit != null) found.add(explicit);
    const blocked = {'script', 'style', 'head', 'iframe', 'object', 'embed',
      'svg', 'video', 'template', 'form', 'noscript'};
    void visit(dom.Node node, int depth, bool inAudio) {
      if (depth > 100 || found.length >= maxKeys || node is! dom.Element) return;
      final tag = node.localName?.toLowerCase() ?? '';
      if (blocked.contains(tag)) return;
      String? result;
      if (tag == 'a') result = key(node.attributes['href'] ?? '', requireScheme: true);
      if (tag == 'audio' || (tag == 'source' && inAudio)) {
        result = key(node.attributes['src'] ?? '');
      }
      if (result != null) found.add(result);
      for (final child in node.nodes) { visit(child, depth + 1, inAudio || tag == 'audio'); }
    }
    for (final node in html.parseFragment(definition).nodes) { visit(node, 0, false); }
    return found.toList(growable: false);
  }

  /// Header checks reduce unsupported content; the platform codec is not sandboxed.
  static bool validBytes(String key, Uint8List b) {
    if (b.isEmpty || b.length > maxBytes) return false;
    if (key.endsWith('.wav')) return _pcmWave(b);
    if (!key.endsWith('.mp3') || b.length < 4) return false;
    var p = 0;
    if (b.length >= 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
      if (b[3] < 2 || b[3] > 4 || b.sublist(6, 10).any((x) => x >= 128)) return false;
      final length = (b[6] << 21) | (b[7] << 14) | (b[8] << 7) | b[9];
      p = 10 + length + ((b[3] == 4 && b[5] & 0x10 != 0) ? 10 : 0);
    }
    if (p + 4 > b.length) return false;
    // MPEG audio frame sync, legal version/layer/bitrate/sample-rate fields.
    return b[p] == 0xff && b[p + 1] & 0xe0 == 0xe0 &&
      b[p + 1] & 0x18 != 0x08 && b[p + 1] & 0x06 != 0 &&
      b[p + 2] & 0xf0 != 0 && b[p + 2] & 0xf0 != 0xf0 &&
      b[p + 2] & 0x0c != 0x0c;
  }

  static bool _pcmWave(Uint8List b) {
    if (b.length < 44 || String.fromCharCodes(b.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(b.sublist(8, 12)) != 'WAVE') return false;
    final data = ByteData.sublistView(b);
    if (data.getUint32(4, Endian.little) + 8 != b.length) return false;
    int? bytesPerSecond;
    var foundData = false;
    var pos = 12;
    var count = 0;
    while (pos + 8 <= b.length && ++count <= 256) {
      final type = String.fromCharCodes(b.sublist(pos, pos + 4));
      final n = data.getUint32(pos + 4, Endian.little);
      final start = pos + 8;
      if (n > b.length - start || start + n + (n & 1) > b.length) return false;
      if (type == 'fmt ') {
        if (n < 16 || bytesPerSecond != null) return false;
        final fmt = data.getUint16(start, Endian.little);
        final channels = data.getUint16(start + 2, Endian.little);
        final sampleRate = data.getUint32(start + 4, Endian.little);
        final rate = data.getUint32(start + 8, Endian.little);
        final align = data.getUint16(start + 12, Endian.little);
        final bits = data.getUint16(start + 14, Endian.little);
        if (fmt != 1 || channels < 1 || channels > 2 || sampleRate < 8000 ||
            sampleRate > 48000 || (bits != 8 && bits != 16) ||
            align != channels * (bits ~/ 8) || rate != sampleRate * align) return false;
        bytesPerSecond = rate;
      } else if (type == 'data') {
        if (foundData || bytesPerSecond == null || n == 0 ||
            n > bytesPerSecond * maxDuration.inSeconds) return false;
        foundData = true;
      }
      pos = start + n + (n & 1);
    }
    return pos == b.length && foundData && bytesPerSecond != null;
  }
}
