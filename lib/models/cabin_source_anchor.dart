/// Portable provenance, not a device path or a copy of private audio.
/// On another device a missing local session must be reported, never replaced
/// by a similarly named session. Legacy rows without IDs use their timestamp.
class CabinSourceAnchor {
  const CabinSourceAnchor({required this.sessionId, this.entryId,
      required this.offsetMs});

  final String sessionId;
  final String? entryId;
  final int offsetMs;

  String get stableKey => '$sessionId:${entryId == null ? 'ms:$offsetMs' : 'id:$entryId'}';

  bool matches({required String? id, required int milliseconds}) =>
      entryId != null ? id == entryId : id == null && milliseconds == offsetMs;

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    if (entryId != null) 'entryId': entryId,
    'offsetMs': offsetMs,
  };

  static CabinSourceAnchor? tryParse(Object? value) {
    if (value is! Map) return null;
    final session = value['sessionId'];
    final entry = value['entryId'];
    final offset = value['offsetMs'];
    if (session is! String || session.trim().isEmpty ||
        session.contains(RegExp(r'[/\\]')) || session == '.' || session == '..' ||
        offset is! int || offset < 0 ||
        (entry != null && (entry is! String || entry.trim().isEmpty))) return null;
    return CabinSourceAnchor(sessionId: session, entryId: entry as String?, offsetMs: offset);
  }
}
