// tools/gen_viseme_sidecar.dart
//
// LS-P0-6 — CLI sinh file `.viseme.json` (schema `i4u.viseme.v1`, Tầng S
// `sidecar_verified`) cho audio bài học cố định (PLAN-062 D4).
//
// Không nhúng Rhubarb vào binary app (0 MB tăng thêm). Trên máy build/authoring:
//   1. Có thể chuyển đổi đầu ra JSON của Rhubarb (`--rhubarb <file.json>`) sang
//      `i4u.viseme.v1` đã qua `Coarticulator` (giữ PP/FF/TH ≥60 ms).
//   2. Hoặc căn chỉnh trực tiếp từ file WAV 16-bit/float + lời thoại EN/VI
//      (`--wav <audio.wav> --text "..." --locale vi-VN`).
//
// Chạy thử:
//   dart run tools/gen_viseme_sidecar.dart \
//     --wav lesson01.wav --text "xin chào bạn" --locale vi-VN \
//     --audio-id lesson01 --out lesson01.viseme.json

import 'dart:convert';
import 'dart:io';

import 'package:in4up/features/mascot/lipsync/domain/coarticulator.dart';
import 'package:in4up/features/mascot/lipsync/domain/viseme_event.dart';
import 'package:in4up/features/mascot/lipsync/services/phoneme_viseme.dart';
import 'package:in4up/features/mascot/lipsync/services/text_phoneme_mapper.dart';
import 'package:in4up/features/mascot/lipsync/services/tiered_timing_engine.dart';
import 'package:in4up/features/mascot/lipsync/services/vi_syllable_phoneme_mapper.dart';
import 'package:in4up/features/mascot/lipsync/services/wav_pcm_decoder.dart';

/// Ánh xạ 9 Preston Blair mouth shapes của Rhubarb (`A..H`, `X`) sang 15 Oculus Viseme.
VisemeId mapRhubarbShape(String shape) {
  switch (shape.trim().toUpperCase()) {
    case 'A':
      return VisemeId.pp; // m, b, p khép môi
    case 'B':
      return VisemeId.ss; // phụ âm khép nhẹ / k, s, t
    case 'C':
      return VisemeId.e; // eh, ae mở vừa
    case 'D':
      return VisemeId.aa; // aa mở rộng
    case 'E':
      return VisemeId.oh; // ao, er hơi tròn
    case 'F':
      return VisemeId.ou; // uw, ow chúm môi
    case 'G':
      return VisemeId.ff; // f, v răng chạm môi
    case 'H':
      return VisemeId.nn; // l lưỡi chạm lợi
    case 'X':
    default:
      return VisemeId.sil;
  }
}

/// Chuyển JSON Rhubarb (`mouthCues: [{start, end, value}]`) sang `VisemeTimeline`.
VisemeTimeline convertRhubarbJson({
  required Map<String, dynamic> rhubarb,
  required String locale,
  required String audioId,
}) {
  final cues = (rhubarb['mouthCues'] as List?) ?? const [];
  final rawEvents = <VisemeEvent>[];
  var maxEnd = 0;

  for (final item in cues) {
    if (item is! Map) continue;
    final startSec = (item['start'] as num?)?.toDouble() ?? 0.0;
    final endSec = (item['end'] as num?)?.toDouble() ?? 0.0;
    final value = (item['value'] as String?) ?? 'X';
    final startMs = (startSec * 1000).round();
    final endMs = (endSec * 1000).round();
    if (endMs <= startMs) continue;
    rawEvents.add(VisemeEvent(
      startMs: startMs,
      endMs: endMs,
      viseme: mapRhubarbShape(value),
    ));
    if (endMs > maxEnd) maxEnd = endMs;
  }

  final metaDurationSec =
      ((rhubarb['metadata'] as Map?)?['duration'] as num?)?.toDouble();
  final durationMs = metaDurationSec != null
      ? (metaDurationSec * 1000).round().clamp(maxEnd, 1 << 30)
      : maxEnd;

  final smoothed = Coarticulator.apply(rawEvents);
  return VisemeTimeline(
    locale: locale,
    audioId: audioId,
    durationMs: durationMs,
    provenance: LipSyncProvenance.sidecarVerified,
    events: smoothed,
  );
}

List<PhonemeViseme> _mapText(String text, String locale) {
  if (locale.toLowerCase().startsWith('vi')) {
    return ViSyllablePhonemeMapper.mapText(text);
  }
  return TextPhonemeMapper.mapText(text);
}

Future<void> main(List<String> args) async {
  String? argValue(String flag) {
    final idx = args.indexOf(flag);
    if (idx >= 0 && idx + 1 < args.length) return args[idx + 1];
    return null;
  }

  if (args.contains('--help') || args.contains('-h') || args.isEmpty) {
    stdout.writeln(
      'Usage:\n'
      '  dart run tools/gen_viseme_sidecar.dart --rhubarb cues.json '
      '--audio-id <id> --locale <en-US|vi-VN> [--out out.viseme.json]\n'
      '  dart run tools/gen_viseme_sidecar.dart --wav audio.wav '
      '--text "hello world" --audio-id <id> --locale <en-US|vi-VN> '
      '[--out out.viseme.json]',
    );
    return;
  }

  final rhubarbPath = argValue('--rhubarb');
  final wavPath = argValue('--wav');
  final text = argValue('--text') ?? '';
  final locale = argValue('--locale') ?? 'en-US';
  final outPath = argValue('--out');
  final audioId = argValue('--audio-id') ??
      (wavPath ?? rhubarbPath ?? 'sidecar').split(Platform.pathSeparator).last;

  VisemeTimeline timeline;
  if (rhubarbPath != null) {
    final content = await File(rhubarbPath).readAsString();
    final map = jsonDecode(content) as Map<String, dynamic>;
    timeline = convertRhubarbJson(
      rhubarb: map,
      locale: locale,
      audioId: audioId,
    );
  } else if (wavPath != null) {
    final decoded = await decodeWavPcmFile(wavPath, maxBytes: 128 * 1024 * 1024);
    if (decoded == null) {
      stderr.writeln('Error: cannot decode WAV PCM from $wavPath');
      exitCode = 2;
      return;
    }
    final phonemes = _mapText(text, locale);
    final anchored = TieredTimingEngine.buildPcmAnchored(
      locale: locale,
      phonemes: phonemes,
      samples: decoded.samples,
      sampleRate: decoded.sampleRate,
      audioId: audioId,
    );
    timeline = VisemeTimeline(
      locale: anchored.locale,
      audioId: anchored.audioId,
      durationMs: anchored.durationMs,
      provenance: LipSyncProvenance.sidecarVerified,
      events: anchored.events,
    );
  } else {
    stderr.writeln('Error: pass either --rhubarb <json> or --wav <wav>');
    exitCode = 2;
    return;
  }

  final errors = timeline.validate();
  if (errors.isNotEmpty) {
    stderr.writeln('Generated invalid timeline: ${errors.join('; ')}');
    exitCode = 3;
    return;
  }

  final encoded = const JsonEncoder.withIndent('  ').convert(timeline.toJson());
  if (outPath != null) {
    await File(outPath).writeAsString('$encoded\n');
    stdout.writeln('Wrote ${timeline.events.length} events to $outPath');
  } else {
    stdout.writeln(encoded);
  }
}
