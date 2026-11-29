/// Synchronous mutual exclusion before any native permission/load await.
/// The practice route owns its reservation until native teardown completes.
/// Live paused/starting states are supplied by the service, not inferred here.
class CabinPracticeAudioGate {
  bool _practice = false;
  bool _capture = false;

  bool get practiceReserved => _practice;
  bool get captureRequested => _capture;

  bool reservePractice({required bool captureBusy}) {
    if (_practice || _capture || captureBusy) return false;
    _practice = true;
    return true;
  }

  void releasePractice() => _practice = false;

  bool beginCapture() {
    if (_practice || _capture) return false;
    _capture = true;
    return true;
  }

  void endCapture() => _capture = false;
}
