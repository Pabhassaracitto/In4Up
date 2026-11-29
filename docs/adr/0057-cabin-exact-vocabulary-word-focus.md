# ADR-0057 — Exact Cabin word focus on vocabulary source reopening

- Date: 2026-11-29
- Status: proposed — implementation for review; device/accessibility QA open.
- Scope: PLAN-055 P3, following ADR-0056 and merged PR #244 provenance.

## Proposal implemented for review

Reuse the existing VocabContext sentence snapshot, anchorText and UTF-16 offsets.
Pass an optional validated display-only CabinTextFocus through CabinSourceButton
to the saved-session review route. The portable CabinSourceAnchor remains the
session/entry/timestamp identity; no schema migration, audio path, scheduler or
new persistence/sync channel is introduced. Recall snapshots without word ranges
continue reopening a sentence exactly as before.

Only highlight when offsets are in bounds, have positive width, the exact saved
substring equals anchorText, and both boundaries lie on extended grapheme-cluster
boundaries. This rejects surrogate halves, split combining marks and partial ZWJ
emoji. Use the stored occurrence, never indexOf or a nearest-match search.

At display time the entire current source sentence must still equal the saved
snapshot. If a sentence has been edited, normalized, truncated or otherwise
changed, reopen its exact row but show selectable plain text. Invalid/legacy
metadata similarly degrades to sentence-only focus; a malformed row anchor never
enables word focus. Missing/deleted/ambiguous local sources keep the existing
explicit unavailable behavior and independent vocabulary snapshot.

Render the original source text with theme semantic secondary-container colors,
bold and underline, retaining selectable text and natural script content. Do not
translate the source or rely on color alone. No autoplay or scoring is added.

## Evidence and limits

Six behavior tests cover repeated words, old/malformed ranges, source edits and
normalization, UTF-16 CJK/RTL/emoji/combining/ZWJ boundaries, and actual vocabulary
JSON round trips through the existing bridge. Four widget tests cover the exact
rendered occurrence, stale plain-text fallback, large RTL text and CJK content.
Execution is via fresh CI (no local Flutter SDK). Real screen-reader output,
contrast on devices and very large text in the complete review route remain QA.

This closes the implementation gap for exact word highlighting, not the entire
PLAN-055 acceptance gate. TTS isolation, low-storage/cache/concurrent-STT and
Android/Windows device validation remain open. Protected FFI and independent
skill schedules are unchanged.
