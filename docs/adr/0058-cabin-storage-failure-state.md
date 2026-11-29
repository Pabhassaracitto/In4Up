# ADR-0058 — Cabin storage failure is sticky and visible

- Date: 2026-11-29
- Status: Proposed (implementation in PR #246; review/device acceptance pending)
- Scope: PLAN-055 live session WAV/journal/export failure, not a new retention policy

## Context

The live WAV writer previously suppressed flush/close errors and accumulated PCM
without a limit while a disk flush was stalled. The recorder also suppressed
journal/export failures. That could make an incomplete recording look successful.
ASR consumes the same PCM stream; disk failure must not mutate the chunks it sees.

## Decision

1. Observe sink `done` errors immediately. WAV failure is sticky, observable and
   makes close fail, while still attempting sink close and header repair from
   actual file length. Close is idempotent; PCM additions after close are ignored.
2. Flush after approximately one second of PCM. Bound the copied during-flush
   queue to two seconds by default (64,000 bytes for 16 kHz mono PCM16). Oversized
   chunks or overflow fail the recording rather than silently drop PCM and
   continue claiming completeness. One outstanding write batch and the bounded
   queue are distinct; this is not a global process-memory cap.
3. The PCM tee returns the original chunks unchanged, including on disk failure.
   Its owner receives a storage warning and schedules live-session teardown.
   Concurrent stop callers join the same stop operation. A failed begin cannot
   continue to native capture as if recording had succeeded.
4. Add optional `storageIncomplete` metadata (absent means false for legacy
   sessions). Keep partial audio/text for recovery or explicit deletion, including
   failed empty sessions. Best-effort exports can salvage in-memory transcript.
   A failed metadata write cannot be promised durable; the current UI still warns.
5. Surface the warning in live UI, save sheet, saved-session list and review. The
   flag survives normal save/copy/JSON. Translate the warning in all eight priority
   locales and canonical English. No transcript, PCM or raw disk error is logged.
6. Add injectable audio/journal disk boundaries for behavior tests. Do not add a
   broad shared-cache sweeper, change recording defaults or alter STT/scoring.

## Limits and validation

`cabin_storage_failure_test.dart` covers bounded stalled flushes, copied PCM order,
add/flush/close/done failures, native batch flushing, unchanged ASR chunks, failed
open, failed journal/export and legacy metadata round trips. Existing WAV overlap
and repair tests remain applicable. New tests require fresh CI; no local Flutter
SDK is available in this sandbox.

This is reactive failure handling, not a cross-platform free-space meter or an
assurance that a full disk can persist a warning. A native filesystem operation
that never completes can still delay teardown; buffered PCM is bounded and no
forced deletion races the outstanding operation. Journal/history memory limits,
power-loss durability, STT/cache/TTS ownership and real low-space/revoked-permission
Android/Windows tests remain separate gates. CI is not hardware acceptance.
