# ADR-0065 — Sara Lip-Sync Architecture (Amending ADR-0041 D7)

- Date: 2026-11-30
- Status: proposed — P0 implemented for review; CI & device QA open.
- Scope: PLAN-062 (Sara Lip-Sync V6-MAX), amends ADR-0041 Decision D7.

## Context

ADR-0041 D7 originally specified 2D vector / Lottie animations for all mascot
states (`idle`, `listening`, `thinking`, `speaking`) and prohibited bundling 3D
engines or heavy AI video generators (`Wav2Lip`, `SadTalker`). While flat leaf
pulses work for `idle`, `listening`, and `thinking`, learners practicing English
and Vietnamese pronunciation need real-time articulatory mouth shapes
synchronized with speech — free (0đ), 100% offline-capable, lightweight in RAM,
and completely isolated from the protected C++ DSP realtime audio zone
(`lib/ffi/`).

## Decision

1. **Amend ADR-0041 D7 by splitting mascot visual states:**
   - `idle`, `listening`, and `thinking` keep existing 2D vector / Lottie cues
     with zero continuous frame loop when idle.
   - `speaking` and phoneme drill inspection delegate to `SaraLipSyncStage`,
     driven by a unified `VisemeTimeline` (`i4u.viseme.v1`) and 7-channel
     articulatory rig (`ArticulatoryRig7`: `J, R, S, P, T, N, K`).
2. **Prohibit neural video lip-sync and in-app Rhubarb binaries:**
   - `Wav2Lip`, `SadTalker`, and GPU video synthesis remain banned.
   - Precomputed lesson sidecars use offline authoring CLI
     (`tools/gen_viseme_sidecar.dart`), adding 0 bytes to the shipped app.
3. **Strict audio/DSP isolation (Golden Rule #1):**
   - `lib/ffi/` and UltraTimeStretch C++ DSP remain untouched (`git diff lib/ffi/`
     must be empty).
   - Lip-sync observes `TtsService` playback epochs and `just_audio`
     `positionStream` / WAV cache files asynchronously; any mapper or decoder
     failure degrades visuals gracefully without blocking or muting audio.
