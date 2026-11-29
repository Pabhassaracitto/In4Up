# ADR-0061 — Cabin local record/replay without automatic assessment

- Date: 2026-11-29
- Status: proposed — implementation for review; device QA remains open.
- Scope: PLAN-055 P3 follow-up on PR #246, after ADR-0056 (originally proposed as ADR-0054).

## Proposal implemented for review

1. Add an explicit route from the existing Cabin practice screen for one fixed
   source line. Play its bounded original sample once when WAV and a usable
   estimated end exist; otherwise recording/replaying one's voice still works.
   Explain that sample boundaries are estimates. Never fall through to the
   remainder of the original file when range validation fails.
2. Keep this exercise non-scoring. ShadowingProvider currently invokes STT,
   pronunciation scoring, history and activity writes on stop. Do not embed
   that provider or invent an assessment from silence/waveforms. Reuse the
   installed `record`, `just_audio`, and existing CabinPlaybackQueue instead.
   This does not fork the shared ADR-0047 pronunciation engine: there is no
   pronunciation assessment here. No TTS, recognition, cloud upload, waveform,
   skill rating, flashcard schedule or automatic save in this route.
3. Lazily request microphone permission only after explicit Record. WAV mono
   44.1 kHz, maximum 30 seconds. A fresh private temporary subdirectory owns
   each take; re-recording removes its predecessor. Replay only an existing
   file with more than the WAV header. Ignore native recorder return paths for
   deletion: neither original Cabin WAV nor sibling scratch jobs are owned.
4. Serialize controller operations and native playback mutations. Invalidate
   pending permission/start/load work synchronously on stop/close. Playback
   completion must not block queued recorder preparation or stop. A late native
   recorder start is stopped before teardown; failure to stop attempts disposal
   and disables further recording in that controller. No late UI publication.
5. Use a synchronous service-level practice reservation acquired before awaits.
   It excludes active, paused, system-starting and pending microphone starts;
   startCabin and replayCaption are blocked while the practice route owns it.
   Stop the practice screen player and current TTS before opening the route.
   Release only after controller close, even on externally forced navigation.
   This is NOT general app-wide audio arbitration or the PLAN-055 TTS isolation
   spike: other tools/apps/native interruptions still require device validation.
6. Stop on lifecycle departure; never automatically resume capture. Back waits
   for asynchronous native stop/disposal and scratch cleanup. Dispose also
   starts idempotent teardown when route removal bypasses Back. Cleanup failure
   is reported after returning. App kill/crash cannot guarantee cleanup; orphan
   files remain OS-managed temporary cache, not a persistent recording library.

## Evidence and remaining gates

Host tests cover permission denial/retry, rapid taps, stop during permission,
late native start/close, partial start and stop failure, busy checks across
awaits, delayed playback, 30-second limit, idempotent cleanup failure, real
owned-directory deletion preserving originals/siblings, the practice/live
reservation, widget Back waiting for deletion, and background stop/no resume.

No local Flutter SDK: execution evidence must come from fresh GitHub CI. New
chrome has eight locale translations and English fallback. SafeArea, scrollable
layout and existing theme typography are used. Android/Windows mic permission,
focus/interruption, actual bounded playback, background/Back, denied disk access,
large text/screen reader and crash/cache recovery remain manual QA gates.

PLAN-055 remains doing. Word-range highlighting, general TTS isolation,
low-storage/cache/concurrent-STT work and device acceptance are not completed by
this increment. Protected native FFI and the three independent skills are untouched.
