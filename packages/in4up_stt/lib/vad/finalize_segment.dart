/// Decode a completed VAD segment, then discard the partial transcript buffer.
/// Even a short segment or a decoder failure ends that segment: keeping its
/// partial samples would leak them into the next utterance or decode them a
/// second time as the stop fallback.
void finalizeVadSegment({
  required int sampleCount,
  required void Function() decode,
  required void Function() clearPartial,
  int minimumSamples = 3200,
}) {
  try {
    if (sampleCount >= minimumSamples) decode();
  } finally {
    clearPartial();
  }
}
