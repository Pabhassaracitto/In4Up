import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../core/language/app_language.dart';
import 'language_detector.dart';
import 'language_identification_policy.dart';
import 'mlkit_language_identifier.dart';

export 'language_identification_policy.dart' show LanguageCandidate;

typedef IdentifyLanguages = Future<List<LanguageCandidate>> Function(String text);

/// Optional mobile refinement of the synchronous, cross-platform detector.
///
/// No startup initialization, network request, persistent text or text logging.
/// One native request at a time; a hung request cannot build an unbounded queue.
/// Timeouts fall back without changing any user preference or document state.
class AutoLanguageIdentifier {
  AutoLanguageIdentifier({
    IdentifyLanguages? identify,
    bool? platformSupported,
    this.timeout = const Duration(milliseconds: 900),
  })  : _identify = identify ?? identifyWithMlKit,
        _platformSupported = platformSupported ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.android ||
                    defaultTargetPlatform == TargetPlatform.iOS));

  static final instance = AutoLanguageIdentifier();

  final IdentifyLanguages _identify;
  final bool _platformSupported;
  final Duration timeout;
  static const cacheCapacity = 64;
  final _cache = LinkedHashMap<String, List<LanguageCandidate>>();
  String? _pendingSample;
  Future<List<LanguageCandidate>?>? _pending;

  /// Also used by synchronous UI getters: only an already-computed result may
  /// refine their heuristic. Never invoke a platform channel during build.
  AppLanguage detectCached(String text, {AppLanguage? fallback}) {
    final heuristic = LanguageDetector.detectLanguage(text, fallback: fallback);
    final sample = LanguageIdentificationPolicy.sample(text);
    if (!LanguageIdentificationPolicy.shouldIdentify(sample)) return heuristic;
    final candidates = _cache.remove(sample);
    if (candidates == null) return heuristic;
    _cache[sample] = candidates;
    return LanguageIdentificationPolicy.accept(candidates, heuristic: heuristic) ??
        heuristic;
  }

  /// [explicitCode] bypasses ALL automatic identification. Callers that accept
  /// languages outside AppLanguageCatalog must preserve their raw explicit
  /// locale themselves (TTS does this before entering this method).
  Future<AppLanguage> detect(
    String text, {
    AppLanguage? fallback,
    String? explicitCode,
  }) async {
    if (explicitCode != null &&
        explicitCode.trim().isNotEmpty &&
        explicitCode.trim().toUpperCase() != 'AUTO') {
      return AppLanguageCatalog.fromCode(explicitCode, fallback: fallback);
    }
    final heuristic = LanguageDetector.detectLanguage(text, fallback: fallback);
    final sample = LanguageIdentificationPolicy.sample(text);
    if (!_platformSupported ||
        !LanguageIdentificationPolicy.shouldIdentify(sample)) {
      return heuristic;
    }
    if (_cache.containsKey(sample)) {
      return detectCached(text, fallback: fallback);
    }
    if (_pending != null && _pendingSample != sample) return heuristic;
    final request = _pending ??= _start(sample);
    final candidates = await request.timeout(timeout, onTimeout: () => null);
    if (candidates == null) return heuristic;
    return LanguageIdentificationPolicy.accept(candidates, heuristic: heuristic) ??
        heuristic;
  }

  Future<List<LanguageCandidate>?> _start(String sample) async {
    _pendingSample = sample;
    // Ensure _pending is assigned before even a synchronously throwing backend
    // reaches finally. The production backend is async; fakes need not be.
    await Future<void>.value();
    try {
      final candidates = List<LanguageCandidate>.unmodifiable(
        await _identify(sample),
      );
      _cache[sample] = candidates;
      while (_cache.length > cacheCapacity) {
        _cache.remove(_cache.keys.first);
      }
      return candidates;
    } catch (_) {
      // MissingPluginException, platform/model failures: heuristic stays usable.
      return null;
    } finally {
      _pending = null;
      _pendingSample = null;
    }
  }
}
