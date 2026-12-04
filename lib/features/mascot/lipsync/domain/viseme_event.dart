// lib/features/mascot/lipsync/domain/viseme_event.dart
//
// LS-P0-1 — Hợp đồng dữ liệu khẩu hình `i4u.viseme.v1` (PLAN-062, V6-MAX D1/D2).
//
// File THUẦN Dart (chỉ dart:convert) — không import Flutter — để test được
// bằng bảng ca trong CI mà không cần thiết bị. Renderer (R0-Vector / R1-3D)
// đọc timeline này; timing engine (LS-P0-3) sinh timeline này.
//
// Quy tắc bất biến (V6 §5.1):
//   * `startMs < endMs`, các khoảng `[startMs, endMs)` tăng đơn điệu,
//     không chồng lấn, nằm trong `[0, durationMs]`.
//   * `viseme` thuộc đúng 15 ID Oculus.
//   * `weight` trong `[0.0, 1.0]`.
//   * `meta` tùy chọn — phục vụ vẽ mặt cắt lưỡi–răng và thanh PronunciationTips.

/// 15 Viseme chuẩn Oculus (V6-MAX D1).
///
/// JSON value giữ đúng chữ hoa/thường của spec (`PP`, `FF`, `TH`, `DD`, `kk`,
/// `CH`, `SS`, `nn`, `RR`, `aa`, `E`, `ih`, `oh`, `ou`, `sil`).
enum VisemeId {
  sil,
  pp,
  ff,
  th,
  dd,
  kk,
  ch,
  ss,
  nn,
  rr,
  aa,
  e,
  ih,
  oh,
  ou,
}

/// Giá trị JSON của từng viseme (khớp spec `i4u.viseme.v1`).
extension VisemeIdJson on VisemeId {
  String get jsonValue {
    switch (this) {
      case VisemeId.sil:
        return 'sil';
      case VisemeId.pp:
        return 'PP';
      case VisemeId.ff:
        return 'FF';
      case VisemeId.th:
        return 'TH';
      case VisemeId.dd:
        return 'DD';
      case VisemeId.kk:
        return 'kk';
      case VisemeId.ch:
        return 'CH';
      case VisemeId.ss:
        return 'SS';
      case VisemeId.nn:
        return 'nn';
      case VisemeId.rr:
        return 'RR';
      case VisemeId.aa:
        return 'aa';
      case VisemeId.e:
        return 'E';
      case VisemeId.ih:
        return 'ih';
      case VisemeId.oh:
        return 'oh';
      case VisemeId.ou:
        return 'ou';
    }
  }
}

/// Đọc [VisemeId] từ JSON value. Ném [FormatException] nếu lạ.
VisemeId visemeIdFromJson(String value) {
  for (final id in VisemeId.values) {
    if (id.jsonValue == value) return id;
  }
  throw FormatException('Unknown viseme id: $value');
}

/// Độ dài nguyên âm (cho `ArticulatoryMeta`).
enum VowelLength { short, long }

/// Vị trí đầu lưỡi (cho `ArticulatoryMeta`).
enum TonguePlace { interdental, alveolar, retroflex, palatal, velar }

/// Metadata phát âm tùy chọn kèm mỗi event (V6-MAX D1).
///
/// Giúp phân biệt các cặp mà 15 viseme thuần túy gộp chung:
/// `/iː/` vs `/ɪ/`, `/uː/` vs `/ʊ/`, `th` tiếng Việt `[tʰ]` vs `th` tiếng Anh
/// `[θ]` — để vẽ mặt cắt dọc lưỡi–răng và thanh `PronunciationTips`.
class ArticulatoryMeta {
  /// IPA của âm (vd `tʰ`, `θ`, `iː`).
  final String? ipa;

  /// Độ dài nguyên âm (null với phụ âm).
  final VowelLength? vowelLength;

  /// Vị trí đầu lưỡi.
  final TonguePlace? tonguePlace;

  /// Có bật hơi không (vd `tʰ` tiếng Việt).
  final bool aspirated;

  const ArticulatoryMeta({
    this.ipa,
    this.vowelLength,
    this.tonguePlace,
    this.aspirated = false,
  });

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    if (ipa != null) json['ipa'] = ipa;
    if (vowelLength != null) json['vowelLength'] = vowelLength!.name;
    if (tonguePlace != null) json['tonguePlace'] = tonguePlace!.name;
    if (aspirated) json['aspirated'] = true;
    return json;
  }

  factory ArticulatoryMeta.fromJson(Map<String, dynamic> json) {
    VowelLength? vowelLength;
    final vl = json['vowelLength'];
    if (vl != null) {
      vowelLength = VowelLength.values.byName(vl as String);
    }
    TonguePlace? tonguePlace;
    final tp = json['tonguePlace'];
    if (tp != null) {
      tonguePlace = TonguePlace.values.byName(tp as String);
    }
    return ArticulatoryMeta(
      ipa: json['ipa'] as String?,
      vowelLength: vowelLength,
      tonguePlace: tonguePlace,
      aspirated: (json['aspirated'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArticulatoryMeta &&
      other.ipa == ipa &&
      other.vowelLength == vowelLength &&
      other.tonguePlace == tonguePlace &&
      other.aspirated == aspirated;

  @override
  int get hashCode => Object.hash(ipa, vowelLength, tonguePlace, aspirated);
}

/// Một khoảng khẩu hình `[startMs, endMs)` với trọng số và metadata tùy chọn.
class VisemeEvent {
  final int startMs;
  final int endMs;
  final VisemeId viseme;

  /// Trọng số hiển thị trong `[0.0, 1.0]` (1.0 = giữ nguyên hình viseme).
  final double weight;

  final ArticulatoryMeta? meta;

  const VisemeEvent({
    required this.startMs,
    required this.endMs,
    required this.viseme,
    this.weight = 1.0,
    this.meta,
  });

  int get durationMs => endMs - startMs;

  /// Viseme đóng/chạm rõ cần giữ tối thiểu (coarticulation, V6 §5.2).
  bool get needsHold =>
      viseme == VisemeId.pp || viseme == VisemeId.ff || viseme == VisemeId.th;

  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'startMs': startMs,
      'endMs': endMs,
      'viseme': viseme.jsonValue,
      'weight': weight,
    };
    if (meta != null) json['meta'] = meta!.toJson();
    return json;
  }

  factory VisemeEvent.fromJson(Map<String, dynamic> json) {
    return VisemeEvent(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      viseme: visemeIdFromJson(json['viseme'] as String),
      weight: (json['weight'] as num?)?.toDouble() ?? 1.0,
      meta: json['meta'] == null
          ? null
          : ArticulatoryMeta.fromJson(
              Map<String, dynamic>.from(json['meta'] as Map),
            ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VisemeEvent &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.viseme == viseme &&
      other.weight == weight &&
      other.meta == meta;

  @override
  int get hashCode => Object.hash(startMs, endMs, viseme, weight, meta);
}

/// Nguồn gốc (provenance) của timeline — 4 tầng timing (V6-MAX D2).
enum LipSyncProvenance {
  sidecarVerified,
  pcmAnchored,
  wordBoundary,
  clauseIllustrative,
}

extension LipSyncProvenanceJson on LipSyncProvenance {
  String get jsonValue {
    switch (this) {
      case LipSyncProvenance.sidecarVerified:
        return 'sidecar_verified';
      case LipSyncProvenance.pcmAnchored:
        return 'pcm_anchored';
      case LipSyncProvenance.wordBoundary:
        return 'word_boundary';
      case LipSyncProvenance.clauseIllustrative:
        return 'clause_illustrative';
    }
  }
}

LipSyncProvenance lipSyncProvenanceFromJson(String value) {
  for (final p in LipSyncProvenance.values) {
    if (p.jsonValue == value) return p;
  }
  throw FormatException('Unknown provenance: $value');
}

/// Timeline khẩu hình hoàn chỉnh cho một đoạn audio (`i4u.viseme.v1`).
class VisemeTimeline {
  static const String schemaVersion = 'i4u.viseme.v1';
  static const String defaultTimebase = 'media_ms';

  final String schema;
  final String locale;
  final String audioId;
  final String timebase;
  final int durationMs;
  final LipSyncProvenance provenance;
  final List<VisemeEvent> events;

  const VisemeTimeline({
    this.schema = schemaVersion,
    required this.locale,
    required this.audioId,
    this.timebase = defaultTimebase,
    required this.durationMs,
    required this.provenance,
    required this.events,
  });

  /// Danh sách lỗi vi phạm bất biến (rỗng = hợp lệ).
  List<String> validate() {
    final errors = <String>[];
    if (schema != schemaVersion) {
      errors.add('schema must be $schemaVersion, got $schema');
    }
    if (durationMs < 0) {
      errors.add('durationMs must be >= 0, got $durationMs');
    }
    var prevEnd = 0;
    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      if (e.startMs >= e.endMs) {
        errors.add('event $i: startMs (${e.startMs}) must be < endMs (${e.endMs})');
      }
      if (e.startMs < 0 || e.endMs > durationMs) {
        errors.add(
          'event $i: [${e.startMs}, ${e.endMs}) outside [0, $durationMs]',
        );
      }
      if (e.startMs < prevEnd) {
        errors.add(
          'event $i: startMs (${e.startMs}) overlaps previous end ($prevEnd)',
        );
      }
      if (e.weight < 0.0 || e.weight > 1.0) {
        errors.add('event $i: weight ${e.weight} outside [0.0, 1.0]');
      }
      prevEnd = e.endMs;
    }
    return errors;
  }

  bool get isValid => validate().isEmpty;

  /// Event chứa [timeMs] (theo `[startMs, endMs)`), hoặc null nếu ngoài timeline.
  VisemeEvent? eventAt(int timeMs) {
    for (final e in events) {
      if (timeMs >= e.startMs && timeMs < e.endMs) return e;
    }
    return null;
  }

  Map<String, Object?> toJson() {
    return {
      'schema': schema,
      'locale': locale,
      'audioId': audioId,
      'timebase': timebase,
      'durationMs': durationMs,
      'provenance': provenance.jsonValue,
      'events': events.map((e) => e.toJson()).toList(),
    };
  }

  factory VisemeTimeline.fromJson(Map<String, dynamic> json) {
    final timeline = VisemeTimeline(
      schema: (json['schema'] as String?) ?? schemaVersion,
      locale: json['locale'] as String,
      audioId: json['audioId'] as String,
      timebase: (json['timebase'] as String?) ?? defaultTimebase,
      durationMs: (json['durationMs'] as num).toInt(),
      provenance: lipSyncProvenanceFromJson(json['provenance'] as String),
      events: (json['events'] as List)
          .map(
            (e) => VisemeEvent.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
    final errors = timeline.validate();
    if (errors.isNotEmpty) {
      throw FormatException('Invalid viseme timeline: ${errors.join('; ')}');
    }
    return timeline;
  }
}
