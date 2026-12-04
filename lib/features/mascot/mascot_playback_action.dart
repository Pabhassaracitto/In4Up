import 'shell_action_hub.dart';

/// Adapter over the existing audio player; no second playback engine.
class MascotPlaybackHost {
  const MascotPlaybackHost({
    required this.hasAudio,
    required this.isLoading,
    required this.isPlaying,
    required this.speed,
    required this.play,
    required this.pause,
    required this.next,
    required this.previous,
    required this.faster,
    required this.slower,
  });
  final bool Function() hasAudio;
  final bool Function() isLoading;
  final bool Function() isPlaying;
  final double Function() speed;
  final Future<void> Function() play, pause, faster, slower;
  final Future<bool> Function() next, previous;

  Future<MascotActionStatus> execute(String id, bool Function() current) async {
    if (!current()) return MascotActionStatus.cancelled;
    if (!hasAudio() || isLoading()) return MascotActionStatus.unsupported;
    bool completed;
    switch (id) {
      case 'playback_play':
        await play();
        completed = isPlaying();
      case 'playback_pause':
        await pause();
        completed = !isPlaying();
      case 'playback_next':
        completed = await next();
      case 'playback_previous':
        completed = await previous();
      case 'playback_faster':
        final before = speed();
        await faster();
        completed = speed() > before;
      case 'playback_slower':
        final before = speed();
        await slower();
        completed = speed() < before;
      default:
        return MascotActionStatus.unsupported;
    }
    if (!current()) return MascotActionStatus.cancelled;
    return completed ? MascotActionStatus.completed : MascotActionStatus.failed;
  }
}
