class PlaybackAnchor {
  final String fileId;
  final int lineIndex;
  final int lineRepeatIndex;
  final DateTime savedAt;
  final String? documentFingerprint;

  const PlaybackAnchor({
    required this.fileId,
    required this.lineIndex,
    required this.lineRepeatIndex,
    required this.savedAt,
    this.documentFingerprint,
  });

  String get ageText {
    final age = DateTime.now().difference(savedAt);
    return age.inMinutes < 60
        ? '${age.inMinutes}p trước'
        : '${age.inHours}g trước';
  }

  String get displayText => 'Câu ${lineIndex + 1}  •  $ageText';

  Map<String, dynamic> toJson() => {
    'fileId':     fileId,
    'line':       lineIndex,
    'lineRepeat': lineRepeatIndex,
    'savedAt': savedAt.toIso8601String(),
    if (documentFingerprint != null)
      'documentFingerprint': documentFingerprint,
  };

  factory PlaybackAnchor.fromJson(Map<String, dynamic> j) => PlaybackAnchor(
    fileId:          j['fileId'] as String,
    lineIndex:       j['line'] as int,
    lineRepeatIndex: j['lineRepeat'] as int? ?? 0,
    savedAt: DateTime.parse(j['savedAt'] as String),
    documentFingerprint: j['documentFingerprint'] is String
        ? j['documentFingerprint'] as String
        : null,
  );
}
