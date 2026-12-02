import 'package:flutter/foundation.dart';

import 'subtitle_parser.dart';

/// In-memory display state scoped to the exact cue list and language pair.
/// It is never written to a transcript or the source video.
class VideoCueTranslationSnapshot {
  VideoCueTranslationSnapshot({
    required List<SubtitleCue> cues,
    required this.languageKey,
    required List<String?> translations,
    required this.visible,
  })  : _sourceToken = cues,
        _cues = List<SubtitleCue>.unmodifiable(cues),
        translations = List<String?>.unmodifiable(translations) {
    if (translations.length != cues.length) {
      throw ArgumentError('A translation slot is required for each cue');
    }
  }

  final List<SubtitleCue> _sourceToken;
  final List<SubtitleCue> _cues;
  final String languageKey;
  final List<String?> translations;
  final bool visible;

  bool matches(List<SubtitleCue> cues, String key) {
    if (!identical(cues, _sourceToken) || key != languageKey || cues.length != _cues.length) return false;
    for (var i = 0; i < cues.length; i++) {
      if (!identical(cues[i], _cues[i])) return false;
    }
    return true;
  }

  /// Resolve against the same clock and first-match policy as the player.
  String? atPosition(List<SubtitleCue> cues, String key, Duration position) {
    if (!visible || !matches(cues, key)) return null;
    final cue = SubtitleParser.cueAt(cues, position);
    if (cue == null) return null;
    final index = cues.indexOf(cue);
    if (index < 0) return null;
    final expected = _cues[index];
    if (cue.start != expected.start || cue.end != expected.end || cue.text != expected.text) return null;
    return translations[index];
  }
}

/// A transient, source-scoped translation job. It never owns or edits cues.
/// Only one request is in flight; cancellation stops before the next request
/// and discards the in-flight result. The underlying engine may not cancel.
class VideoCueTranslationSession extends ChangeNotifier {
  VideoCueTranslationSession(List<String> source, {List<String?>? initial})
      : _source = List<String>.unmodifiable(source),
        _translations = initial == null
            ? List<String?>.filled(source.length, null)
            : List<String?>.of(initial) {
    if (_translations.length != _source.length) {
      throw ArgumentError('A translation slot is required for each cue');
    }
  }

  final List<String> _source;
  final List<String?> _translations;
  final Set<int> _failed = <int>{};
  bool _running = false;
  bool _cancelling = false;
  bool _disposed = false;
  int _processed = 0;

  bool get running => _running;
  bool get cancelling => _cancelling;
  int get processed => _processed;
  int get total => _source.length;
  int get failed => _failed.length;
  int get translatedCount => _translations.whereType<String>().length;
  List<String?> get translations => List<String?>.unmodifiable(_translations);
  String? translationAt(int index) => _translations[index];

  void cancel() {
    if (!_running || _cancelling) return;
    _cancelling = true;
    _emit();
  }

  /// Retry only untranslated cues. A failure stays visible, not a fake
  /// translation, and successful translations from earlier passes are kept.
  Future<void> start(Future<String?> Function(String) translate) async {
    if (_running || _disposed) return;
    _running = true;
    _cancelling = false;
    _failed.clear();
    _processed = translatedCount;
    _emit();
    try {
      for (var i = 0; i < _source.length; i++) {
        if (_disposed || _cancelling) break;
        if (_translations[i] != null) continue;
        String? translated;
        try {
          translated = await translate(_source[i]);
        } catch (_) {
          translated = null;
        }
        if (_disposed || _cancelling) break;
        final value = translated?.trim();
        if (value == null || value.isEmpty) {
          _failed.add(i);
        } else {
          _translations[i] = value;
          _failed.remove(i);
        }
        _processed++;
        _emit();
      }
    } finally {
      _running = false;
      _cancelling = false;
      _emit();
    }
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
