import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/playback_anchor.dart';

/// Why a saved listening position cannot safely be resumed.
enum PlaybackResumeStaleReason {
  documentChanged,
}

/// Rules for deciding whether a stored playback anchor still points at the
/// current text. Kept pure so the stale-position behavior is testable without
/// widgets or an audio engine.
class PlaybackResumePolicy {
  PlaybackResumePolicy._();

  /// Fingerprints source lines, not transient TextDocument timestamps: those
  /// timestamps are regenerated when some local documents are parsed.
  static String fingerprintLines(Iterable<String> lines) {
    final canonicalLines = lines.toList(growable: false);
    return sha256
        .convert(utf8.encode(jsonEncode(canonicalLines)))
        .toString();
  }

  /// No anchor-specific expiration duration exists in the current app data or
  /// settings. In particular, the seven-day weekly-statistics window is not a
  /// playback-resume policy. Expire only when the saved text revision or
  /// position can be shown to no longer match; legacy anchors without a content
  /// fingerprint remain readable and are still checked for file/line validity.
  static PlaybackResumeStaleReason? staleReason({
    required PlaybackAnchor anchor,
    required String fileId,
    required int lineCount,
    required String documentFingerprint,
  }) {
    if (anchor.fileId != fileId ||
        anchor.lineIndex < 0 ||
        anchor.lineIndex >= lineCount) {
      return PlaybackResumeStaleReason.documentChanged;
    }

    final savedFingerprint = anchor.documentFingerprint;
    if (savedFingerprint != null &&
        savedFingerprint != documentFingerprint) {
      return PlaybackResumeStaleReason.documentChanged;
    }

    return null;
  }
}
