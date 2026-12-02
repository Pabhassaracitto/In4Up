import 'package:flutter/foundation.dart';

/// A transient, source-scoped translation job. It never owns or edits cues.
/// Only one request is in flight; cancellation stops before the next request
/// and discards the in-flight result. The underlying engine may not cancel.
class VideoCueTranslationSession extends ChangeNotifier {
  VideoCueTranslationSession(List<String> source)
      : _source = List<String>.unmodifiable(source),
        _translations = List<String?>.filled(source.length, null);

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
