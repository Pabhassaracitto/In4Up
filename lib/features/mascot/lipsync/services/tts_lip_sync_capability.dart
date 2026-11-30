// lib/features/mascot/lipsync/services/tts_lip_sync_capability.dart
//
// LS-P0-3 — Khả năng đồng bộ khẩu hình của một lần phát TTS (PLAN-062 D2).
// Engine chọn tầng timing cao nhất khả thi theo thứ tự S > A > B > C:
//   S sidecar_verified — có file .viseme.json khớp audioId (+ speed).
//   A pcm_anchored     — có PCM giải mã được (Piper/VieNeu/online bytes).
//   B word_boundary    — có callback mốc từ (hiện chưa có engine nào — S0).
//   C clause_illustrative — luôn khả thi (ước lượng theo mệnh đề).

/// Khả năng đồng bộ của một lần phát TTS.
class TtsLipSyncCapability {
  /// Có sidecar `.viseme.json` đi kèm (đã kiểm audioId/speed/duration).
  final bool hasSidecar;

  /// Có PCM giải mã được trước khi phát (Piper/VieNeu/online bytes).
  final bool hasPcm;

  /// Có callback mốc từ (word boundary) — S0: chưa engine nào có.
  final bool hasWordBoundaries;

  /// Định danh audio (sha256 hoặc session epoch) để khớp sidecar.
  final String audioId;

  /// Tốc độ phát (1.0 = bình thường) để khớp sidecar.
  final double speed;

  const TtsLipSyncCapability({
    this.hasSidecar = false,
    this.hasPcm = false,
    this.hasWordBoundaries = false,
    required this.audioId,
    this.speed = 1.0,
  });

  /// Tầng cao nhất khả thi (theo thứ tự S > A > B > C).
  LipSyncTier get bestTier {
    if (hasSidecar) return LipSyncTier.sidecarVerified;
    if (hasPcm) return LipSyncTier.pcmAnchored;
    if (hasWordBoundaries) return LipSyncTier.wordBoundary;
    return LipSyncTier.clauseIllustrative;
  }
}

/// Tầng timing (khớp `LipSyncProvenance` của timeline).
enum LipSyncTier {
  sidecarVerified,
  pcmAnchored,
  wordBoundary,
  clauseIllustrative,
}
