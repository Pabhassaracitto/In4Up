# ADR-0067 — Mascot Lip-Sync Renderer Tiers and On-Demand 3D Model Gate

- Date: 2026-11-30
- Status: proposed — R0-Vector (P0) & R1-3D Push-Once + `MascotModelGate` (P1) implemented for review; CI & device QA open.
- Scope: PLAN-062 (LS-P0-4, LS-P1-2).

## Context

Bundling a 3D engine or `.glb` avatar in the base APK/installer inflates binary
size, competes with Sherpa Piper (378 MB–3.4 GB RAM) on low-memory devices, and
breaks Linux/Web parity where embedded WebViews are unavailable. At the same
time, learners need clear visibility into internal tongue placement (interdental
`TH` vs alveolar `DD` vs velar `kk`), which external 3D meshes often obscure.

## Decision

1. **Default P0 renderer: `R0-Vector` (`SaraArticulatoryPainter`):**
   - Pure Flutter `CustomPainter`, 0 bytes added to app bundle, 0 new plugins,
     running across Android, iOS, Windows, Linux, and Web.
   - Provides two views locked in dp (never overflowing under `textScale 2.0`):
     `front` (Hidden Gift 04A Midnight/Jade/Gold/Ivory Bodhi palette) and
     `sagittal` (jaw, teeth, and Bezier tongue tip/dorsum cross-section).
   - Driven by `SaraLipSyncStage` at ~30 FPS (33 ms step) strictly while active
     or settling back to `sil`, dropping to **0 active Tickers when idle**.
2. **Optional P1 renderer: `R1-3D` behind Spike `S0-4` + `MascotModelGate`:**
   - Uses existing WebView + Three.js with Push-Once `VisemeTimeline` transport
     (never per-frame JSON bridge polling).
   - **0 bytes downloaded at bootstrap** (verified via `HttpClient` spy); `.glb`
     assets download strictly on explicit user opt-in following the
     `OfflineModelGate` pattern (Wi-Fi/cellular consent, SHA-256 verification).
   - Automatically disabled on devices with `< 3 GB` RAM, Linux/Web, or upon
     `didHaveMemoryPressure` / corrupt model files, falling back seamlessly to
     `R0-Vector`.
