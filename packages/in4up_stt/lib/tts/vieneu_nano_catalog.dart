// VieNeu v3 Nano voice catalog adapter (THU-46 / VIENEU-NANO-001 WP1).
// Pure Dart, no Flutter/plugin dependency. Nano presets have NO acoustic codes:
// each voice is a 192-d x-vector plus a 50x256 style-token matrix.
//
// Namespace: logical ids are `nano/<name>`, kept separate from Turbo
// `preset_<id>` / `minh_quan_pro`. Same display name ≠ same region (Mỹ Duyên /
// Đức Trí are Bắc in Nano, Nam in Turbo), so Nano voices never share ids with Turbo.
import 'dart:convert';

import 'vieneu_tts_paths.dart';

const int kVieneuNanoEmbeddingSize = 192;
const int kVieneuNanoStyleRows = 50;
const int kVieneuNanoStyleCols = 256;
const String kVieneuNanoIdPrefix = 'nano/';
const String kVieneuNanoDiskPrefix = 'nano__';

class VieneuNanoVoice {
  VieneuNanoVoice({
    required this.name,
    required this.gender,
    required this.description,
    required this.speakerEmbedding,
    required this.style,
  });

  /// Catalog key, e.g. «Minh Quân». Shown to the user as the voice name.
  final String name;
  final String gender;
  final String description;

  /// 192 finite floats (x-vector).
  final List<double> speakerEmbedding;

  /// 50 rows × 256 finite floats (style tokens).
  final List<List<double>> style;

  /// Logical id used by the app: `nano/<name>`.
  String get id => '$kVieneuNanoIdPrefix$name';

  /// Filesystem-safe folder name. `/` is forbidden by sanitizeVieneuVoiceId,
  /// so the namespace separator becomes `__`.
  String get diskId => '$kVieneuNanoDiskPrefix${sanitizeVieneuVoiceId(name)}';
}

class VieneuNanoCatalog {
  VieneuNanoCatalog({
    required this.defaultVoiceName,
    required this.voices,
    required this.rejected,
  });

  final String defaultVoiceName;
  final List<VieneuNanoVoice> voices;

  /// Names of catalog entries that failed validation (skipped, not fatal).
  final List<String> rejected;

  /// Logical id of the default voice, e.g. `nano/Minh Quân`.
  String get defaultVoiceId => '$kVieneuNanoIdPrefix$defaultVoiceName';

  VieneuNanoVoice? byId(String id) {
    for (final v in voices) {
      if (v.id == id) return v;
    }
    return null;
  }
}

class VieneuNanoCatalogException implements Exception {
  const VieneuNanoCatalogException(this.message);
  final String message;
  @override
  String toString() => 'VieneuNanoCatalogException: $message';
}

List<double>? _vector(Object? raw, int size) {
  if (raw is! List || raw.length != size) return null;
  final out = <double>[];
  for (final v in raw) {
    if (v is! num || !v.isFinite) return null;
    out.add(v.toDouble());
  }
  return out;
}

List<List<double>>? _style(Object? raw) {
  if (raw is! List || raw.length != kVieneuNanoStyleRows) return null;
  final out = <List<double>>[];
  for (final row in raw) {
    final v = _vector(row, kVieneuNanoStyleCols);
    if (v == null) return null;
    out.add(v);
  }
  return out;
}

/// Parses upstream `voices_v3_nano.json`:
/// `{default_voice, presets: {name: {gender, description, speaker_emb[192],
/// style[50][256], ref_seconds}}}`.
///
/// Throws [VieneuNanoCatalogException] when the file is not a catalog or the
/// default voice is missing/invalid. Individual malformed presets are skipped
/// and listed in [VieneuNanoCatalog.rejected].
VieneuNanoCatalog parseVieneuNanoCatalog(String source, {String? preferredDefault}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const VieneuNanoCatalogException('not valid JSON');
  }
  if (decoded is! Map) {
    throw const VieneuNanoCatalogException('root is not an object');
  }
  final defaultVoice = decoded['default_voice'];
  final presets = decoded['presets'];
  if (defaultVoice is! String || defaultVoice.trim().isEmpty) {
    throw const VieneuNanoCatalogException('missing default_voice');
  }
  if (presets is! Map) {
    throw const VieneuNanoCatalogException('missing presets');
  }

  final voices = <VieneuNanoVoice>[];
  final rejected = <String>[];
  final seenDiskIds = <String>{};
  for (final entry in presets.entries) {
    final name = entry.key.toString();
    final body = entry.value;
    final emb = body is Map ? _vector(body['speaker_emb'], kVieneuNanoEmbeddingSize) : null;
    final style = body is Map ? _style(body['style']) : null;
    if (body is! Map || emb == null || style == null || sanitizeVieneuVoiceId(name).isEmpty) {
      rejected.add(name);
      continue;
    }
    final voice = VieneuNanoVoice(
      name: name,
      gender: (body['gender'] ?? '').toString(),
      description: (body['description'] ?? '').toString(),
      speakerEmbedding: emb,
      style: style,
    );
    // Two names that sanitize to the same folder (e.g. «a/b» and «a_b») would
    // overwrite each other on disk: keep the first, reject the rest.
    if (!seenDiskIds.add(voice.diskId)) {
      rejected.add(name);
      continue;
    }
    voices.add(voice);
  }

  // Owner chỉ định mặc định Nano = Adam (THU-46). Nếu được yêu cầu, mặc định
  // phải là preset hợp lệ; không lặng lẽ rơi về default_voice của upstream.
  final chosen = preferredDefault ?? defaultVoice;
  if (!presets.containsKey(chosen) || !voices.any((v) => v.name == chosen)) {
    throw const VieneuNanoCatalogException('default voice is not a valid preset');
  }
  return VieneuNanoCatalog(
    defaultVoiceName: chosen,
    voices: voices,
    rejected: rejected,
  );
}
