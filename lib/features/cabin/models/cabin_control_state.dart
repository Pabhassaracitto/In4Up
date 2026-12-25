import 'cabin_caption.dart';

/// Stable presentation contract for Live Cabin's transport controls.
///
/// Keep transport decisions out of widget conditionals so paused never looks
/// like a fresh start and startup cannot accept a second start tap.
enum CabinPrimaryAction { start, stop, disabled }

class CabinControlState {
  const CabinControlState({required this.primaryAction, required this.isPaused});

  final CabinPrimaryAction primaryAction;
  final bool isPaused;

  factory CabinControlState.from({
    required CabinState state,
    required bool isStarting,
  }) {
    if (isStarting) {
      return const CabinControlState(
        primaryAction: CabinPrimaryAction.disabled,
        isPaused: false,
      );
    }
    if (state == CabinState.listening ||
        state == CabinState.translating ||
        state == CabinState.speaking ||
        state == CabinState.paused) {
      return CabinControlState(
        primaryAction: CabinPrimaryAction.stop,
        isPaused: state == CabinState.paused,
      );
    }
    return const CabinControlState(
      primaryAction: CabinPrimaryAction.start,
      isPaused: false,
    );
  }
}
