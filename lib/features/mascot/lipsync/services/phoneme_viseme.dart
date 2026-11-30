// lib/features/mascot/lipsync/services/phoneme_viseme.dart
//
// LS-P0-2 — Một âm vị đã ánh xạ sang viseme (PLAN-062 D1).
// Dùng chung cho mapper EN (`TextPhonemeMapper`) và VI
// (`ViSyllablePhonemeMapper`) — timing engine (LS-P0-3) tiêu thụ danh sách này.

import '../domain/viseme_event.dart';

/// Một âm vị kèm viseme tương ứng.
class PhonemeViseme {
  /// Viseme để renderer vẽ.
  final VisemeId viseme;

  /// Metadata phát âm (gồm `ipa`) — null khi không có thông tin thêm.
  final ArticulatoryMeta? meta;

  /// Nguồn chính tả/IPA để debug (vd `θ` cho EN, `th` cho VI).
  final String source;

  const PhonemeViseme({
    required this.viseme,
    this.meta,
    required this.source,
  });

  String? get ipa => meta?.ipa;

  @override
  bool operator ==(Object other) =>
      other is PhonemeViseme &&
      other.viseme == viseme &&
      other.meta == meta &&
      other.source == source;

  @override
  int get hashCode => Object.hash(viseme, meta, source);

  @override
  String toString() => 'PhonemeViseme($source → ${viseme.jsonValue})';
}
