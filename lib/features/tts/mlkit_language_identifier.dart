import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';

import 'language_identification_policy.dart';

/// Lazy, bundled on-device model: no bootstrap work or model download API.
/// A client belongs to one request and is always closed, including failures.
/// The caller's timeout must not close a still-running native request early.
Future<List<LanguageCandidate>> identifyWithMlKit(String text) async {
  final client = LanguageIdentifier(confidenceThreshold: 0.01);
  try {
    final result = await client.identifyPossibleLanguages(text);
    return [
      for (final candidate in result)
        LanguageCandidate(candidate.languageTag, candidate.confidence),
    ];
  } finally {
    try {
      await client.close();
    } catch (_) {
      // Cleanup must not mask a valid result or the original native failure.
    }
  }
}
