# ADR-0093 — Live2D-Style Split-Seam GPU Facial Mesh, Dominance Coarticulation & Acoustic Envelope Sync

Date: 2026-11-30. Status: implemented; host CI/review/device QA pending.
Related: ADR-0071, ADR-0092, PLAN-062, PLAN-065, PLAN-066.

## Context

Following `ADR-0092` (`PLAN-065` — 4-tier Streamer Cam PiP up to `288 dp` on desktop), owner visual QA highlighted a fundamental structural gap across the 5 character skins (`originLotusBoy`, `waterLotusBoy`, `saraBodhiGirl`, `sunnyBodhiSprout`, `kalyanaLotusKid`):

1. **Mouth scale & fusion mismatch on 3D portraits ("Mấp máy nhỏ nhưng miệng lớn, ảnh 3D và mấp máy chưa dung hợp")**:
   - The 5 `.webp` portraits (`512×512`) depict rich Pixar-style 3D faces whose real mouth widths span `10.6%` (`sunnyBodhiSprout`) to `20.2%` (`kalyanaLotusKid`) and `18.8%` (`saraBodhiGirl`) of portrait width, with curved smiling mouth corners (`mouthCornerLiftY ≈ 1.45%–2.35%`).
   - Painting a flat skin-colored oval bridge (`size.width * 0.14`) and synthetic Bezier lips (`2 × rx ≈ 10%–14%` width) on top of the static image left outer corners of wide 3D mouths exposed, produced a blurry patch over skin highlights, and left the real 3D chin completely frozen while synthetic lips moved above it.
2. **Discrete viseme stepping & offline rate drift**:
   - Sampling discrete `VisemeEvent` targets stepped abruptly at phoneme boundaries instead of blending overlapping articulatory gestures (`C^1` coarticulation).
   - Fixed `33 ms` (`30 Hz`) frame stepping and fixed `16 ms` spring constants did not scale cleanly to `60–120 Hz` VSync displays, and hardware `FlutterTts` voices whose actual speaking speed differed from nominal `150 WPM` caused cumulative drift between word boundaries.

## Decision

1. **Zero-Asset-Overhead Split-Seam 2.5D GPU Facial Mesh (`SaraPortraitMeshGeometry` + `MascotPortraitImageCache`)**:
   - Measure pixel-accurate normalized `512×512` anatomical landmarks on all 5 `.webp` portraits (`mouthLeftX`, `mouthRightX`, `mouthCenterX`, `realMouthWidthRatio`, `mouthCenterY`, `mouthCornerLiftY`, `noseLockY`, `chinBottomY`, `jawBottomLockY`, `jawCheekRx`) in `MascotSkin`.
   - Build a `17×21` curvilinear triangle mesh (`ui.Vertices` + `ui.ImageShader`, `0 KB` extra assets) whose split seam (`upperSeam` row 9 and `lowerSeam` row 10) follows the exact parabolic lip line `vSeam(u) = mouthCenterY - mouthCornerLiftY * t^2`.
   - At rest (`sil`), `upperSeam` and `lowerSeam` coincide to `0.0 px` and every vertex maps `1:1` to `(u, v)`, yielding an exact pixel match with the original 3D portrait.
   - During speech, the character's **own 3D upper lip, lower lip, cheeks, and 3D chin** deform biomechanically (`22%` upper-lip lift / `78%` lower-jaw drop proportional to each character's `realMouthWidthRatio`, `lipRound` 3D pucker, `lipSpread` smile stretch, `lipPress` bilabial compression, plus subtle brow lift and upper-eyelid descent), while upper eyes, hair, headphones, and `waterLotusBoy`'s water ripple ring remain locked (`0.0 px` drift).
   - Behind the parted real 3D lips (`apertureHeight > 0.45 px`), `SaraArticulatoryPainter` clips to the live aperture polygon and renders warm subsurface oral cavity shading, a cylindrically shaded curved 3D upper dental arch, lower teeth glint, and 3D shaded tongue. While the GPU mesh renders, the static `Image.asset` switches to `Opacity(0.0)` so no static chin ghosts behind the dropped jaw while keeping widget-tree contracts intact.
2. **Continuous Dominance Coarticulation & Acoustic Envelope Sync (`coarticulateTimelineRig` + `smoothArticulatoryRigDt`)**:
   - Replace discrete viseme lookups in `TtsLipSyncCoordinator.targetRig` with `C^1`-continuous Hermite dominance coarticulation (`coarticulateTimelineRig`), transitioning smoothly through boundary midpoints while preserving crisp consonant closures (`PP`, `FF`, `DD`) and natural syllable breathing arcs on sustained vowels.
   - Extract a lightweight `20 ms` PCM RMS acoustic envelope (`_extractAcousticEnvelope20ms`) whenever `.wav` audio is played (local neural Piper / VieNeu / cached WAV), automatically closing the jaw during intra-clause micro-silences and modulating vowel aperture with real vocal stress.
   - Upgrade `MascotAvatar` and `SaraLipSyncStage` to `8 ms` (`60–120 FPS` VSync) frame-rate-independent exponential spring physics (`smoothArticulatoryRigDt`) while preserving **0 active `Ticker`s** when idle, and dynamically calibrate `LipSyncClock.playbackSpeed` via EMA on real-time `FlutterTts` word-boundary callbacks (`onRealtimeWordBoundary`).

## Consequences

- **True 3D portrait fusion (`0 KB` APK size increase)**: every character speaks with their own full-width 3D lips and moving 3D chin at `44–288 dp` without blurry skin-bridge patches or double mouths.
- **Fluid 60–120 Hz speech motion & tighter sync**: syllable transitions glide naturally across vowels and plosives, `.wav` playback tracks real acoustic energy frame-by-frame, and offline OS voices self-calibrate to actual hardware speaking rates.
