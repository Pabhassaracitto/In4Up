/// Bounded audio before a VAD onset, used to avoid clipping partial results.
/// The VAD's own completed segments remain the source for final recognition.
class LivePreRoll {
  LivePreRoll({this.maxSamples = 4800});

  final int maxSamples;
  final List<double> _samples = [];

  void add(List<double> samples) {
    _samples.addAll(samples);
    if (_samples.length > maxSamples) {
      _samples.removeRange(0, _samples.length - maxSamples);
    }
  }

  List<double> take() {
    final result = List<double>.of(_samples);
    _samples.clear();
    return result;
  }

  void clear() => _samples.clear();
}
