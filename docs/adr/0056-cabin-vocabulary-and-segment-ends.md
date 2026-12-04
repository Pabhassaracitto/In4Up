# ADR-0056 — Cabin vocabulary provenance and optional STT segment ends

- Date: 2026-11-29
- Renumbered from the unmerged proposed ADR-0054 after target `fbc9e8c`
  introduced ADR-0054 for unified library import. No decision text discarded.
- Status: proposed — implementation for code review; device QA remains open.
- Scope: PLAN-055 P2/P3 follow-up to merged PR #244 and ADR-0053.

## Proposal implemented for review

1. Reuse the existing VocabularyProvider and VocabQuickSaveSheet. The learner
   enters an exact source substring (up to 120 UTF-16 code units, including
   single-character CJK); the source sentence is shown for selection/copy.
   A separate details sheet confirms saving. Do not infer a word definition
   from a translation of the whole sentence or perform automatic bulk extraction.
2. Save an ordinary VocabContext: `sourceType=cabin`,
   `sourceRefType=cabinSession`, JSON sourceRef with the portable ADR-0053
   session/entry/start anchor. Keep source text and UTF-16 word range as context;
   never store an audio path in the portable link. No new WordEntry schema or
   word database, no combined Hiểu–Nghe–Đọc rating. Existing additive provider
   behavior retains nonempty definitions/IPA/examples and skill histories.
3. Reopen from UnifiedKnowledgeSheet via the existing CabinSourceButton and
   local journal resolver. Missing/deleted/ambiguous sources remain unavailable;
   snapshots in vocabulary are independent of Cabin deletion. Invalid sourceRef
   JSON must not become a file path. Only the sentence is focused on reopening;
   word-range highlight is not implemented. Cloud vocabulary sync does not copy
   Cabin sessions/audio, and uses the user's established sync policy.
4. Add optional `endMs` to CabinTranscriptEntry JSON. Imported WAV segments keep
   their STT-reported end when positive and within the source file. Validate all
   nonempty segments before translation/publication. Zero-width segments retain
   a start only. Old/malformed optional ends do not prevent loading a row.
   Preserve the optional end through recorder edits and effective journal export.
5. Practice prefers a usable reported end (minimum 50 ms, within file duration),
   otherwise preserves the old full-timeline next-start/end-of-file approximation.
   Both are estimates, not guaranteed sentence boundaries. Never synthesize an
   exact end for old/live journals. Group review's secondary actions in a
   scrollable SafeArea sheet instead of adding more inline action buttons.

## Remaining gates

Behavior tests cover real Hive vocabulary/context round trips, additive saving,
three-skill preservation, CJK/RTL ranges, malformed refs, missing local sources,
selection cancellation/validation, optional end compatibility and preservation,
preflight segment bounds, and approximate fallback. Native playback/selection,
word-range highlighting, shadowing recording, TTS isolation, accessibility/contrast,
low storage and cache/concurrent-STT verification still need further work or QA.

This does not change recording defaults, add audio compression, implement a new
scheduler, or claim STT timestamps are manually verified sentence boundaries.
