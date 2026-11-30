/// Mark a live stream complete and decode every ready frame before reading
/// its final result. Reading the result before this flush drops trailing audio.
T finishOnlineStream<T>({
  required void Function() inputFinished,
  required bool Function() isReady,
  required void Function() decode,
  required T Function() getResult,
}) {
  inputFinished();
  while (isReady()) {
    decode();
  }
  return getResult();
}
