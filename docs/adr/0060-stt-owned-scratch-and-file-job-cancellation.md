# ADR-0060 — Exact STT scratch ownership and file-job cancellation

- Date: 2026-11-29
- Status: Proposed (PR #246; review and native execution pending)
- Scope: PLAN-055 shared AudioConverter scratch and independent file sessions

## Context

Audio conversion used a shared `<basename>_converted.wav` in the OS temp root.
Concurrent sources with the same basename could overwrite one another, while
cleanup used filename substring guesses. A user source named `_converted.wav`
or `_chunk_` could be mistaken for scratch. Chunk names based on milliseconds
were also not an ownership guarantee. File sessions had independent cancellation
but a late native return could still be cached/published as successful, and two
calls on one file session could reset each other's cancellation flag.

## Decision

- `OwnedSttScratch` atomically allocates one private temporary child directory per
  conversion/chunk. Only exact output paths registered by that instance may be
  cleaned. Another owner, original input or similarly named source is untouched.
- A failed or missing output triggers cleanup of just that operation's directory.
  Cleanup failure retains ownership for retry; no root-wide sweep or deletion
  based on filename patterns is permitted. No runtime transcript/PCM is logged.
- AudioConverter conversion/chunk APIs retain their signatures. WAV passthrough
  remains the original path and is never registered as scratch. Segment export
  to explicit caller-selected destinations is unchanged.
- A dedicated file session accepts only one in-flight `transcribeFile` call.
  Overlap returns failure without resetting cancellation. Different file sessions
  continue to use the process-wide Whisper mutex and independent progress/flags.
- Cancellation/disposal during native work is checked again before file-session
  success, cache insertion or LRC publication. The native operation may finish;
  it is not forcibly terminated and no cancellation is sent to the Listen singleton.
  Existing singleton partial-result semantics are unchanged.

## Evidence and limits

Six new Cabin host tests exercise 24 concurrent same-name outputs, exact cleanup
and original-file preservation via real AudioConverter cleanup APIs, failed and
missing outputs, active foreign owners and basename traversal rejection. Two
additional file-session tests use the actual facade/mutex with a delayed fake
native runner to check running cancellation, independent neighbors, no cancelled
cache result, retry and same-session overlap. Existing queued-cancellation tests
remain. Fresh CI is required; no local Flutter SDK or FFmpeg execution is claimed.

Ownership is isolate-local; the caller that creates output must clean it. Crash
or isolate termination can leave OS-managed temporary folders; no automatic
orphan policy is introduced. This does not cover picker caches, CLI subtitle
sidecars, external tools, persistent result-cache invalidation for mutated files,
native model memory or free-space prediction. Real concurrent import/Listen,
FFmpeg/platform temp behavior, cancellation and low-storage tests remain device
QA. No protected FFI code, recording defaults or independent skill scores change.
