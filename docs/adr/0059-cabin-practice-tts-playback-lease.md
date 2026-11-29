# ADR-0059 — Global TTS playback lease for Cabin recording practice

- Date: 2026-11-29
- Status: Proposed (PR #246; review and native/device verification pending)

## Context

Stopping current TTS once before opening shadowing did not prevent another tab,
voice preview or delayed synthesis from starting playback during microphone use.
The separate practice player must remain usable for explicit source/take replay.

## Decision

The singleton TtsService owns a small synchronous counted playback gate. Acquiring
a lease reserves before awaiting stop; stop increments the playback epoch and
silences existing global audio. All global playback entry points (speak, line and
repeat sequences, resume and VieNeu preview) reject new requests while blocked.
Async epoch checks also reject blocked work. File/URL players recheck immediately
before play, including after notifying listeners; the system TTS path rechecks
before native speech. Repeat sequences retain their initial epoch.

Cabin acquires this lease before stopping its local review player and holds it
throughout the shadowing route until awaited controller teardown finishes. A
finally block releases it even after permission/navigation/cleanup failure. Each
lease has its own idempotent release; releasing one cannot release another.
Rejected speech is not queued or automatically resumed. Eight-locale chrome
explains the temporary block. File-only synthesis remains allowed: it plays no
sound. Explicit source/take playback still uses the separate serialized player.

The live-session directory allocator also uses OS-atomic createTemp under the
existing session root, retaining the date prefix and opaque stable ID. The old
exists-then-create loop allowed concurrent begins to choose the same directory.
Existing stored session paths/IDs do not change.

## Verification and limits

Six host tests exercise gate reservation/nested ownership/idempotence, async
preparation and non-replay, wiring contracts for all playback entry points and
route teardown, and 24 simultaneous same-time session directory allocations with
independent contents/deletion. Wiring source checks supplement, not replace,
behavior tests. Fresh Flutter CI is required; local SDK is unavailable.

This blocks playback routed through TtsService, not unrelated app players,
third-party apps, direct engine callers, hardware/system sounds or accessibility
speech. It does not isolate process/UID loopback capture losslessly. Existing live
Cabin dubbing still uses its PCM silence gate; missing source audio during that
gate is not recovered. Native stop/focus/headphone/permissions, other global
players, interruption and recording completeness still need Android/Windows QA
and the PLAN-055 capture-exclusion spike. No protected FFI or skill schedules change.
