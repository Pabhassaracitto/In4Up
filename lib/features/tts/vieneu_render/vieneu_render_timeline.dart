// lib/features/tts/vieneu_render/vieneu_render_timeline.dart
//
// PSRC-VIENEU-RENDER — phần THUẦN của "Tạo bản đọc" (không Flutter/plugin):
//   * header WAV PCM cho file ghép;
//   * mốc thời gian từng câu ⇒ phụ đề `.lrc` (tab Nghe tự nạp) + `.srt` (xuất);
//   * khoá job ổn định ⇒ bị gián đoạn thì chạy lại TIẾP từ đoạn đã xong;
//   * tên file an toàn.
//
// Test: test/tts/vieneu_render_timeline_test.dart.

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Khoảng lặng chèn giữa hai câu trong bản đọc (ms) — đủ để tai nghỉ, đủ
/// ngắn để không thành "ngắt quãng".
const int kVieneuRenderGapMs = 300;

/// Một câu trong bản đọc và khoảng thời gian của nó.
@immutable
class RenderCue {
  const RenderCue({
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final int startMs;
  final int endMs;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is RenderCue &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.text == text;

  @override
  int get hashCode => Object.hash(startMs, endMs, text);

  @override
  String toString() => 'RenderCue($startMs–$endMs: $text)';
}

/// Dựng mốc thời gian từ thời lượng từng câu: câu i bắt đầu sau câu i-1 +
/// [gapMs]. Câu rỗng (sau trim) vẫn chiếm thời gian nhưng không sinh cue.
List<RenderCue> buildRenderCues(
  List<String> texts,
  List<int> durationsMs, {
  int gapMs = kVieneuRenderGapMs,
}) {
  if (texts.length != durationsMs.length) {
    throw ArgumentError('texts (${texts.length}) và durationsMs '
        '(${durationsMs.length}) phải cùng độ dài');
  }
  final cues = <RenderCue>[];
  var cursor = 0;
  for (var i = 0; i < texts.length; i++) {
    final duration = durationsMs[i] < 0 ? 0 : durationsMs[i];
    final text = texts[i].replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isNotEmpty) {
      cues.add(RenderCue(startMs: cursor, endMs: cursor + duration, text: text));
    }
    cursor += duration;
    if (i < texts.length - 1) cursor += gapMs;
  }
  return cues;
}

String _two(int v) => v.toString().padLeft(2, '0');

/// `HH:MM:SS,mmm` (SRT).
String formatSrtTimestamp(int ms) {
  final v = ms < 0 ? 0 : ms;
  final h = v ~/ 3600000;
  final m = (v ~/ 60000) % 60;
  final s = (v ~/ 1000) % 60;
  final milli = (v % 1000).toString().padLeft(3, '0');
  return '${_two(h)}:${_two(m)}:${_two(s)},$milli';
}

/// `[MM:SS.cc]` (LRC) — phút có thể vượt 59 (bản đọc dài > 1 giờ).
String formatLrcTimestamp(int ms) {
  final v = ms < 0 ? 0 : ms;
  final m = v ~/ 60000;
  final s = (v ~/ 1000) % 60;
  final cs = (v % 1000) ~/ 10;
  return '[${_two(m)}:${_two(s)}.${_two(cs)}]';
}

String buildSrt(List<RenderCue> cues) {
  final out = StringBuffer();
  for (var i = 0; i < cues.length; i++) {
    final cue = cues[i];
    out
      ..writeln(i + 1)
      ..writeln(
          '${formatSrtTimestamp(cue.startMs)} --> ${formatSrtTimestamp(cue.endMs)}')
      ..writeln(cue.text)
      ..writeln();
  }
  return out.toString();
}

/// LRC: một dòng `[mm:ss.cc]câu` mỗi câu. [title] ⇒ thẻ `[ti:]`.
String buildLrc(List<RenderCue> cues, {String? title}) {
  final out = StringBuffer();
  final t = title?.replaceAll(RegExp(r'[\r\n\[\]]'), ' ').trim();
  if (t != null && t.isNotEmpty) out.writeln('[ti:$t]');
  for (final cue in cues) {
    out.writeln('${formatLrcTimestamp(cue.startMs)}${cue.text}');
  }
  return out.toString();
}

/// Header WAV PCM 44 byte cho [dataBytes] byte dữ liệu.
Uint8List buildWavHeader({
  required int sampleRate,
  required int channels,
  required int dataBytes,
  int bitsPerSample = 16,
}) {
  final header = Uint8List(44);
  final view = ByteData.sublistView(header);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      header[at + i] = s.codeUnitAt(i);
    }
  }

  final blockAlign = channels * (bitsPerSample ~/ 8);
  tag(0, 'RIFF');
  view.setUint32(4, 36 + dataBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little); // PCM
  view.setUint16(22, channels, Endian.little);
  view.setUint32(24, sampleRate, Endian.little);
  view.setUint32(28, sampleRate * blockAlign, Endian.little);
  view.setUint16(32, blockAlign, Endian.little);
  view.setUint16(34, bitsPerSample, Endian.little);
  tag(36, 'data');
  view.setUint32(40, dataBytes, Endian.little);
  return header;
}

/// Số byte PCM (đã căn theo khung) cho [ms] mili-giây lặng.
int silenceBytes({
  required int ms,
  required int sampleRate,
  required int channels,
  int bitsPerSample = 16,
}) {
  final blockAlign = channels * (bitsPerSample ~/ 8);
  final frames = (sampleRate * ms) ~/ 1000;
  return frames * blockAlign;
}

/// Khoá job: cùng văn bản + giọng + biến thể + tốc độ/cao độ + cách cắt ⇒
/// cùng thư mục đoạn ⇒ chạy lại sau gián đoạn sẽ bỏ qua các đoạn đã tạo.
///
/// `v2` (TTS-RENDER-REUSE-001): đoạn được cắt THEO DÒNG và làm sạch
/// ([cleaned]) — `chunk_NNNN.wav` của job `v1` (cắt xuyên dòng) đánh số khác
/// hẳn, nên KHÔNG được dùng lại.
String renderJobKey({
  required String text,
  required String voiceId,
  required String modelVariant,
  required double speed,
  required double pitch,
  required int chunkChars,
  bool cleaned = true,
}) {
  final input = 'v2|$voiceId|$modelVariant|${speed.toStringAsFixed(2)}|'
      '${pitch.toStringAsFixed(2)}|$chunkChars|${cleaned ? 'clean' : 'raw'}|'
      '$text';
  return md5.convert(utf8.encode(input)).toString();
}

/// Tên file an toàn trên Android/Windows: bỏ ký tự cấm, gộp khoảng trắng,
/// cắt độ dài (giữ dấu tiếng Việt — người dùng nhận ra bài của mình).
String sanitizeRenderTitle(String raw, {String fallback = 'VieNeu', int maxLength = 60}) {
  var s = raw
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // Không kết thúc bằng dấu chấm/khoảng trắng (Windows từ chối).
  s = s.replaceAll(RegExp(r'[. ]+$'), '');
  if (s.length > maxLength) {
    s = s.substring(0, maxLength).trimRight();
    // Không xẻ đôi cặp surrogate ở cuối.
    if (s.isNotEmpty) {
      final last = s.codeUnitAt(s.length - 1);
      if (last >= 0xD800 && last <= 0xDBFF) s = s.substring(0, s.length - 1);
    }
  }
  return s.isEmpty ? fallback : s;
}

/// Tiêu đề gợi ý từ văn bản: dòng đầu không rỗng, tối đa [maxLength] ký tự.
String suggestRenderTitle(String text, {int maxLength = 48}) {
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    final t = line.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isEmpty) continue;
    if (t.length <= maxLength) return t;
    final cut = t.substring(0, maxLength);
    final space = cut.lastIndexOf(' ');
    return '${(space > maxLength ~/ 2 ? cut.substring(0, space) : cut).trimRight()}…';
  }
  return 'VieNeu';
}
