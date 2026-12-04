# ADR-0092 — Sara Streamer Cam PiP, Natural Prosody Sync & Offline Companion Rig

Date: 2026-11-30. Status: implemented; host CI/review/device QA pending.
Related: ADR-0071, PLAN-053, PLAN-062, PLAN-065.

## Context

Two high-impact usability and pedagogical gaps remained after `PLAN-062` (Sara Lip-Sync P0/P1):

1. **Avatar visibility vs. content obstruction**: `MascotBubble` was fixed at `40–54 dp` in the bottom-right corner (`42 dp` inside `MascotChatSheet`), making mouth shapes too small to study during real lessons, with no user mechanism to enlarge Sara without blocking study material.
2. **Speech-to-mouth desynchronization & static head feel**:
   - `OfflineTtsEngine` (`FlutterTts`) did not emit word-boundary progress events and `just_audio` typically emits `positionStream` updates every `200–250 ms` (only ~4 updates/sec — slower than human syllables at 5–7 phonemes/sec).
   - `TieredTimingEngine.buildFallback` assigned uniform `75 ms` per phoneme with zero clause pauses (`sil`) and never rescaled when the real `AudioPlayer.durationStream` resolved.
   - Visually, mouth overlays rendered flat Bezier arcs without eyelid blinks, 2.5D head tilt/nods, or expressive companion gestures. Downloading heavy video clips per word/sentence would violate the offline-first, low-APK-footprint architecture.

## Decision

1. **Adaptive "Streamer Cam" PiP Overlay (`MascotStagePreference` + `MascotStreamerDock`)**:
   - Introduce 4 persistent sizing modes (`MascotCamMode.orb` `40–62 dp`, `streamerM` `136 dp`, `streamerL` `188 dp`, `streamerXL` `248 dp` — scaling by `1.16×` up to `288 dp` on wide desktop/Windows viewports `>= 960 pt`), 4-corner magnetic drag-and-snap (`MascotCamCorner`), **Auto-Expand When Speaking** (`autoExpandWhenSpeaking`: blooms from `orb` to `streamerM`/`streamerL` during active TTS and tucks back `1.4 s` after speech ends), **Ghost Peek** (`50%` opacity pass-through), and Windows mouse hover wake-up + right-click (`onSecondaryTap`) quick expand/cycle.
   - Add `showSaraLiveStageSheet` (`176–204 dp` close-up Front + `108 dp` Sagittal X-Ray side-by-side stage, `1.0×` and `0.65×` slow-motion practice, interactive `PhonemeScrubber`), auto-expanded Hero Stage on wide desktop viewports (`>= 960×680`), and per-reply `🔊 Đọc` / `Khẩu hình` triggers in `MascotChatSheet` and `AiChatScreen`.
2. **Real-Life Biomechanical Lip-Sync Timing**:
   - Add `TieredTimingEngine.buildNaturalProsody` with phonetic class durations (plosives `PP`/`KK`/`DD` `48–56 ms`, fricatives/nasals `64–74 ms`, vowels/diphthongs `92–118 ms`), punctuation `sil` pauses (`,` `160 ms`, `.?!` `280 ms`), and `ProsodicWordAnchor` word offsets.
   - Phase-lock a `33 ms` (`30 fps`) sub-frame `Stopwatch` interpolator + `+42 ms` natural visual anticipation lead (`kNaturalVisualLeadMs`) inside `LipSyncClock` (opt-in for live media utterances so deterministic unit tests remain exact).
   - Rescale active timelines dynamically when `AudioPlayer.durationStream` resolves (`TtsLipSyncCoordinator` duration listener) and snap to hardware `FlutterTts.setProgressHandler` word boundaries (`onRealtimeWordBoundary`).
3. **100% Offline Procedural Companion Rig (`SaraExpressiveRig` + 3D `SaraArticulatoryPainter`)**:
   - Add zero-MB procedural `SaraExpressivePose` (`SaraCompanionMood`, `SaraHandGesture`, natural blink envelope, 2.5D head pitch/roll/scale, asymmetric brow lift) and spring-damper coarticulation (`smoothArticulatoryRig`).
   - Upgrade `SaraArticulatoryPainter` with anatomical Cupid's bow upper lip, specular lower-lip cushion, upper/lower teeth, `PP` bilabial seal, `FF` labiodental bite, shaded tongue body/tip, eyelid blink over pixel-measured skin coordinates for all 5 `.webp` portraits, and a separate `SaraCompanionGesturePainter` for floating 2.5D hands and jade/gold aura motes.
   - Enforce **zero idle `Ticker`s** when `speaking == false` and neither TTS nor mic VAD is active so widget tests (`pumpAndSettle`) and idle battery remain unaffected.

## Consequences

- **Zero new binary assets (`0 KB` APK delta)**: reuses the existing 5 `.webp` portraits (`129 KB` total) and pure-Dart `Canvas` rendering.
- Learners can inspect every consonant/vowel transition at `122–204 dp` (or `0.65×` slow motion + Sagittal tongue cross-section) completely offline without downloading video files.
- Native device QA on Android/iOS/Windows remains open to tune per-engine TTS latency perception across hardware voices.
