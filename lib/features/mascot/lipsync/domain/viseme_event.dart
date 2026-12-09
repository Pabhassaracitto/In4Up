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

/// Mức trọng âm ngữ điệu (ADR-0100 D1/D5).
///
/// `none` = không gắn (mặc định, không ghi vào JSON v1 cũ);
/// `unstressed` = hư từ / âm tiết lướt; `secondary` = `ˌ` CMU;
/// `primary` = `ˈ` CMU, từ mang trọng tâm hoặc đỉnh mệnh đề.
enum ProsodicStress { none, unstressed, secondary, primary }

/// Đọc [ProsodicStress] từ tên enum một cách an toàn (lạ / null → `none`).
ProsodicStress prosodicStressFromName(Object? raw) {
  if (raw is! String) return ProsodicStress.none;
  for (final s in ProsodicStress.values) {
    if (s.name == raw) return s;
  }
  return ProsodicStress.none;
}

/// Trích dấu trọng âm IPA `ˈ` / `ˌ` (CMU gắn ngay trước nguyên âm).
ProsodicStress prosodicStressFromIpa(String ipa) {
  if (ipa.contains('ˈ')) return ProsodicStress.primary;
  if (ipa.contains('ˌ')) return ProsodicStress.secondary;
  return ProsodicStress.none;
}

T? _enumByNameSafe<T extends Enum>(List<T> values, Object? raw) {
  if (raw is! String) return null;
  for (final v in values) {
    if (v.name == raw) return v;
  }
  return null;
}

const Object _kUnsetField = Object();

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

  /// Hữu thanh (`true`) / vô thanh (`false`) khi biết; `null` khi không áp dụng.
  final bool? voiced;

  /// Việt hóa môi kèm cấu âm sau (`[ŋ͡m]`, `[k͡p]` sau `u/ô/o`) — ADR-0100 D3.
  final bool labialized;

  /// Là phần đích (offglide) của nguyên âm đôi / âm lướt — ADR-0100 D2/D3.
  final bool glide;

  /// Dấu trọng âm gắn với âm vị (từ CMU `ˈ`/`ˌ` hoặc tầng prosody).
  final ProsodicStress stress;

  const ArticulatoryMeta({
    this.ipa,
    this.vowelLength,
    this.tonguePlace,
    this.aspirated = false,
    this.voiced,
    this.labialized = false,
    this.glide = false,
    this.stress = ProsodicStress.none,
  });

  ArticulatoryMeta copyWith({
    Object? ipa = _kUnsetField,
    Object? vowelLength = _kUnsetField,
    Object? tonguePlace = _kUnsetField,
    bool? aspirated,
    Object? voiced = _kUnsetField,
    bool? labialized,
    bool? glide,
    ProsodicStress? stress,
  }) {
    return ArticulatoryMeta(
      ipa: identical(ipa, _kUnsetField) ? this.ipa : ipa as String?,
      vowelLength: identical(vowelLength, _kUnsetField)
          ? this.vowelLength
          : vowelLength as VowelLength?,
      tonguePlace: identical(tonguePlace, _kUnsetField)
          ? this.tonguePlace
          : tonguePlace as TonguePlace?,
      aspirated: aspirated ?? this.aspirated,
      voiced: identical(voiced, _kUnsetField) ? this.voiced : voiced as bool?,
      labialized: labialized ?? this.labialized,
      glide: glide ?? this.glide,
      stress: stress ?? this.stress,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{};
    if (ipa != null) json['ipa'] = ipa;
    if (vowelLength != null) json['vowelLength'] = vowelLength!.name;
    if (tonguePlace != null) json['tonguePlace'] = tonguePlace!.name;
    if (aspirated) json['aspirated'] = true;
    if (voiced != null) json['voiced'] = voiced;
    if (labialized) json['labialized'] = true;
    if (glide) json['glide'] = true;
    if (stress != ProsodicStress.none) json['stress'] = stress.name;
    return json;
  }

  factory ArticulatoryMeta.fromJson(Map<String, dynamic> json) {
    return ArticulatoryMeta(
      ipa: json['ipa'] as String?,
      vowelLength: _enumByNameSafe(VowelLength.values, json['vowelLength']),
      tonguePlace: _enumByNameSafe(TonguePlace.values, json['tonguePlace']),
      aspirated: (json['aspirated'] as bool?) ?? false,
      voiced: json['voiced'] as bool?,
      labialized: (json['labialized'] as bool?) ?? false,
      glide: (json['glide'] as bool?) ?? false,
      stress: prosodicStressFromName(json['stress']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArticulatoryMeta &&
      other.ipa == ipa &&
      other.vowelLength == vowelLength &&
      other.tonguePlace == tonguePlace &&
      other.aspirated == aspirated &&
      other.voiced == voiced &&
      other.labialized == labialized &&
      other.glide == glide &&
      other.stress == stress;

  @override
  int get hashCode => Object.hash(
        ipa,
        vowelLength,
        tonguePlace,
        aspirated,
        voiced,
        labialized,
        glide,
        stress,
      );

  @override
  String toString() => 'ArticulatoryMeta(${ipa ?? '—'}'
      '${vowelLength != null ? ', ${vowelLength!.name}' : ''}'
      '${tonguePlace != null ? ', ${tonguePlace!.name}' : ''}'
      '${stress != ProsodicStress.none ? ', ${stress.name}' : ''})';
}

/// Một khoảng khẩu hình `[startMs, endMs)` với trọng số và metadata tùy chọn.
class VisemeEvent {
  final int startMs;
  final int endMs;
  final VisemeId viseme;

  /// Trọng số hiển thị trong `[0.0, 1.0]` (1.0 = giữ nguyên hình viseme).
  final double weight;

  final ArticulatoryMeta? meta;

  /// Chỉ số âm vị trong `ProsodicTimelineResult.phonemes` (ADR-0100 D1).
  ///
  /// Thay cho việc UI đoán bằng `indexWhere((p) => p.viseme == ev.viseme)` —
  /// vốn luôn trúng âm ĐẦU TIÊN cùng viseme trong cả câu (`have [DD]`, `tạo [PP]`).
  final int? phonemeIndex;

  /// Chỉ số từ trong `ProsodicTimelineResult.wordAnchors` (null với pause).
  final int? wordIndex;

  /// Trọng âm mức event (nếu `none` thì rơi về `meta?.stress`).
  final ProsodicStress stress;

  const VisemeEvent({
    required this.startMs,
    required this.endMs,
    required this.viseme,
    this.weight = 1.0,
    this.meta,
    this.phonemeIndex,
    this.wordIndex,
    this.stress = ProsodicStress.none,
  });

  int get durationMs => endMs - startMs;

  /// Trọng âm hiệu dụng (ưu tiên `stress` mức event, rồi `meta.stress`).
  ProsodicStress get effectiveStress => stress != ProsodicStress.none
      ? stress
      : (meta?.stress ?? ProsodicStress.none);

  /// Viseme đóng/chạm rõ cần giữ tối thiểu (coarticulation, V6 §5.2).
  bool get needsHold =>
      viseme == VisemeId.pp || viseme == VisemeId.ff || viseme == VisemeId.th;

  /// True nếu là nguyên âm / âm r-color (kể cả offglide).
  bool get isVowelLike =>
      viseme == VisemeId.aa ||
      viseme == VisemeId.e ||
      viseme == VisemeId.ih ||
      viseme == VisemeId.oh ||
      viseme == VisemeId.ou ||
      ((viseme == VisemeId.rr) &&
          (meta?.ipa == 'ɝ' || meta?.ipa == 'ɚ'));

  VisemeEvent copyWith({
    int? startMs,
    int? endMs,
    VisemeId? viseme,
    double? weight,
    Object? meta = _kUnsetField,
    Object? phonemeIndex = _kUnsetField,
    Object? wordIndex = _kUnsetField,
    ProsodicStress? stress,
  }) {
    return VisemeEvent(
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      viseme: viseme ?? this.viseme,
      weight: weight ?? this.weight,
      meta: identical(meta, _kUnsetField) ? this.meta : meta as ArticulatoryMeta?,
      phonemeIndex: identical(phonemeIndex, _kUnsetField)
          ? this.phonemeIndex
          : phonemeIndex as int?,
      wordIndex:
          identical(wordIndex, _kUnsetField) ? this.wordIndex : wordIndex as int?,
      stress: stress ?? this.stress,
    );
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'startMs': startMs,
      'endMs': endMs,
      'viseme': viseme.jsonValue,
      'weight': weight,
    };
    if (meta != null) json['meta'] = meta!.toJson();
    if (phonemeIndex != null) json['phonemeIndex'] = phonemeIndex;
    if (wordIndex != null) json['wordIndex'] = wordIndex;
    if (stress != ProsodicStress.none) json['stress'] = stress.name;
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
      phonemeIndex: (json['phonemeIndex'] as num?)?.toInt(),
      wordIndex: (json['wordIndex'] as num?)?.toInt(),
      stress: prosodicStressFromName(json['stress']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VisemeEvent &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.viseme == viseme &&
      other.weight == weight &&
      other.meta == meta &&
      other.phonemeIndex == phonemeIndex &&
      other.wordIndex == wordIndex &&
      other.stress == stress;

  @override
  int get hashCode => Object.hash(
        startMs,
        endMs,
        viseme,
        weight,
        meta,
        phonemeIndex,
        wordIndex,
        stress,
      );

  @override
  String toString() => 'VisemeEvent([$startMs..$endMs) ${viseme.jsonValue}'
      '${meta?.ipa != null ? '/${meta!.ipa}' : ''}'
      '${phonemeIndex != null ? ' #$phonemeIndex' : ''})';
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
    final idx = eventIndexAt(timeMs);
    return idx < 0 ? null : events[idx];
  }

  /// Chỉ số event chứa [timeMs] bằng tìm kiếm nhị phân (`O(log n)`), hoặc `-1`
  /// khi ngoài timeline / rơi vào khoảng trống giữa hai event (ADR-0100 D5).
  int eventIndexAt(num timeMs) {
    if (events.isEmpty || timeMs < 0) return -1;
    var lo = 0;
    var hi = events.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final e = events[mid];
      if (timeMs < e.startMs) {
        hi = mid - 1;
      } else if (timeMs >= e.endMs) {
        lo = mid + 1;
      } else {
        return mid;
      }
    }
    return -1;
  }

  /// Chỉ số event gần nhất tại [timeMs] (cho scrubber khi rơi vào gap < frame),
  /// hoặc `-1` nếu timeline rỗng.
  int nearestEventIndexAt(num timeMs) {
    if (events.isEmpty) return -1;
    final exact = eventIndexAt(timeMs);
    if (exact >= 0) return exact;
    if (timeMs <= events.first.startMs) return 0;
    if (timeMs >= events.last.endMs) return events.length - 1;
    var lo = 0;
    var hi = events.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (events[mid].endMs <= timeMs) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    final nextIdx = lo.clamp(0, events.length - 1);
    final prevIdx = (nextIdx - 1).clamp(0, events.length - 1);
    final prev = events[prevIdx];
    final next = events[nextIdx];
    if (prevIdx == nextIdx) return prevIdx;
    return (timeMs - prev.endMs) <= (next.startMs - timeMs) ? prevIdx : nextIdx;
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
