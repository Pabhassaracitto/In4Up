# ADR-0066 — `i4u.viseme.v1` Schema, 4-Tier Timing Contract, and GOP Boundary

- Date: 2026-11-30
- Status: proposed — implemented in `lib/features/mascot/lipsync/`.
- Scope: PLAN-062 (LS-P0-1, LS-P0-2, LS-P0-3, LS-P0-6); complements ADR-0047.

## Context

`in4up` routes speech across heterogeneous TTS engines: Sherpa Piper and VieNeu
produce local WAV bytes, online engines produce cached MP3/WAV or streaming URLs,
and `OfflineTtsEngine` (`flutter_tts`) speaks directly on-device with neither PCM
output nor word-boundary callbacks. Furthermore, standard 15 Oculus visemes merge
pedagogically critical contrasts such as English `/θ/` (`TH` interdental) versus
Vietnamese `th` `/tʰ/` (`DD` aspirated alveolar).

## Decision

1. **Canonical schema `i4u.viseme.v1` (`VisemeTimeline`):**
   - Monotonic, non-overlapping `[startMs, endMs)` intervals within
     `[0, durationMs]`, 15 Oculus IDs (`sil, PP, FF, TH, DD, kk, CH, SS, nn, RR,
     aa, E, ih, oh, ou`), optional `ArticulatoryMeta` (`ipa`, `vowelLength`,
     `tonguePlace`, `aspirated`), and `Coarticulator` enforcing ≥ 60 ms hold on
     `PP / FF / TH` by borrowing from neighboring segments without shifting total
     duration.
   - Mapped deterministically to `ArticulatoryRig7` (`jawOpen`, `lipRound`,
     `lipSpread`, `lipPress`, `lipBite`, `tongueTip`, `tongueBack`).
   - English reuses `PhonemeAnalyzer` (CMU Dict → G2P rules); Vietnamese uses
     `ViSyllablePhonemeMapper` (onset + nucleus + coda, `th` → `DD [tʰ]`,
     `ư` → `ih`, `ơ` → `E`, `-p/-m` → `PP`, `-ng/-nh/-ch` → `kk`).
2. **4-tier timing waterfall (`TieredTimingEngine`):**
   - **Tier S (`sidecar_verified`):** `.viseme.json` verified against `audioId`,
     `speed`, and `durationMs` (±100 ms); falls back automatically on mismatch.
   - **Tier A (`pcm_anchored`):** A1 ships in P0 (10 ms RMS adaptive silence
     splitting ≥ 150 ms + weighted phoneme allocation on decoded WAV PCM). A2
     (ZCR + RMS Viterbi DP) is implemented behind `lipsync_eval_test.dart`
     (40-sentence EN/VI corpus) and stays gated until proven superior on real
     neural TTS corpora.
   - **Tier B (`word_boundary`):** Supported in contract when word timestamps are
     supplied.
   - **Tier C (`clause_illustrative`):** Weighted clause estimation paired with
     `PhonemeScrubber` ("Tap each phoneme") so word drills remain 100% accurate
     even on `System TTS`.
3. **Epoch-bound `LipSyncClock`:**
   - Binds to `TtsService.playbackEpoch`. `stop()` cancels timers/subscriptions
     synchronously (0 ms ≤ 60 ms barge-in requirement) and resets mouth to `sil`.
4. **Boundary with ADR-0047 (Pronunciation Assessment):**
   - Lip-sync provides articulatory visualization and target replay only. It does
     NOT perform acoustic Goodness of Pronunciation (GOP) scoring or alter SM-2
     flashcard intervals; acoustic GOP remains a separate future ADR.
