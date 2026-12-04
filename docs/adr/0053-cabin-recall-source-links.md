# ADR-0053 — Cabin text snapshots into existing recall with portable source links

- Date: 2026-11-29
- Status: proposed — implementation for code review; device QA remains open.
- Scope: PLAN-055 P1/P3, follow-up to PR #243.

## Context

Saved Cabin practice can reveal answers but does not feed the established recall
workflow. A text copy without provenance loses the original session/timestamp.
Player loads also race stop/navigation, allowing obsolete requests to play late.

## Proposal implemented for review

1. Use the existing LearnByHeartItem/FSRS tool, never a second scheduler or a
   merged Hiểu–Nghe–Đọc score. A user confirms a text-only snapshot explicitly.
   No audio is copied; deleting a Cabin session does not delete the snapshot.
2. Persist optional `cabinSource` (session ID, optional entry ID, milliseconds)
   in the item JSON/copyWith/editor. Old data has no field and still loads.
   Cloud sync carries the anchor and text, not a device path or Cabin audio.
3. Deterministic snapshot IDs prevent duplicate taps. Reopening an existing item
   preserves its learner edits, due date, history and language choices. Creating
   a snapshot does not rate it or record study activity. Normal explicit ratings
   within the existing recall screen remain the learner's choice.
4. Resolve only in the local Cabin store, by session ID and effective journal
   entry ID. Legacy ID-less rows use timestamp matching only to ID-less rows.
   Missing/deleted local sources report unavailable; do not silently seek a
   different row. Review opens focused on the matching row without autoplay;
   the learner can show the full session and explicitly play from its timestamp.
5. Serialize native player mutations in a generation-invalidated queue. New
   play/stop/navigation supersedes pending loads; check validity after each await
   and before audible playback. Reset a previous practice clip before reuse.
   This does not cancel native work already running or isolate system-capture TTS.

## Limits and review gates

No new exact sentence-end metadata, no shadowing recorder, no automatic cleanup,
no changed recording defaults, no runtime machine translation of chrome. Portable
anchors do not synchronize Cabin recordings and cannot resurrect deleted rows.
Legacy rows sharing the same timestamp remain ambiguous. Hardware playback,
permissions, accessibility and cross-device UX still need manual QA. Tests must
exercise queue behavior, real temporary journals, JSON compatibility, independent
snapshot retention and no scheduling reset; source-scan pins alone are insufficient.
