import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/cabin/models/cabin_caption.dart';
import 'package:in4up/features/cabin/models/cabin_control_state.dart';

void main() {
  group('Live Cabin transport control contract', () {
    test('idle and error expose Start', () {
      for (final state in [CabinState.idle, CabinState.error]) {
        final controls = CabinControlState.from(state: state, isStarting: false);
        expect(controls.primaryAction, CabinPrimaryAction.start);
        expect(controls.isPaused, isFalse);
      }
    });

    test('all capture and processing states expose Stop', () {
      for (final state in [
        CabinState.listening,
        CabinState.translating,
        CabinState.speaking,
      ]) {
        final controls = CabinControlState.from(state: state, isStarting: false);
        expect(controls.primaryAction, CabinPrimaryAction.stop);
        expect(controls.isPaused, isFalse);
      }
    });

    test('paused retains Stop as primary and Resume as secondary', () {
      final controls = CabinControlState.from(
        state: CabinState.paused,
        isStarting: false,
      );
      expect(controls.primaryAction, CabinPrimaryAction.stop);
      expect(controls.isPaused, isTrue);
    });

    test('startup disables transport action', () {
      final controls = CabinControlState.from(
        state: CabinState.idle,
        isStarting: true,
      );
      expect(controls.primaryAction, CabinPrimaryAction.disabled);
    });
  });
}
