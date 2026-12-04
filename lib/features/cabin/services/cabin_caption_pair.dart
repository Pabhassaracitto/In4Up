import 'package:in4up/features/cabin/models/cabin_caption.dart';

/// A caption and its translation are displayed as one atomic pair. Never reuse
/// a translation from a different partial while an asynchronous request runs.
class CabinCaptionPair {
  const CabinCaptionPair({required this.source, required this.target});

  factory CabinCaptionPair.fromCaption(CabinCaption? caption) => CabinCaptionPair(
        source: _singleLine(caption?.sourceText ?? ''),
        target: _singleLine(caption?.translatedText ?? ''),
      );

  final String source;
  final String target;

  static String _singleLine(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Always preserve two rows, even while waiting for speech or translation.
  String get overlayText =>
      '${source.isEmpty ? '…' : source}\n${target.isEmpty ? '…' : target}';

  /// The displayed partial must still be the exact one submitted for
  /// translation. IDs change for every STT update, including repeated text.
  static bool isCurrent(CabinCaption? current, String? submittedId) =>
      current != null && submittedId != null && current.id == submittedId;
}
