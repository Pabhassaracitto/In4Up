# ADR-0076 — Sara action receipts, cancellation and conservative commands

Date: 2026-12-03. Status: implementation requested; review/device QA pending.

## Findings

The chat controller parsed the last assistant in shared history, including a
partially cancelled reply. The tool hub treated completion of a void callback
as success even when PDF selection was cancelled. Playback was advertised in
the registry but deliberately not connected. Existing hub tests mocked dispatch,
not a loaded PDF. Do not equate generated prose with an execution receipt.

## Decision

- Add structured action statuses (completed, opened, dispatched, waiting,
  cancelled, failed, unsupported). Legacy void tool callbacks are dispatch-only.
  `opened` acknowledges a viewer route, not successful PDF rasterization.
- Per-turn epoch guards invalidate Sara actions on stop, clear, new send,
  session close and dispose. Shell checks the guard again after awaited pick,
  copy and before navigation. Already committed actions are not undone.
- The AI facade delivers a reply receipt from the individual queue item before
  draining another item; cancelled/stale/error replies cannot authorize tools.
  Do not read shared last-assistant history for execution.
- Exact, deliberately small VI/EN command grammar can dispatch offline. No
  substring/fuzzy matching for execution. Negative, compound, quoted, tutorial
  and ambiguous requests must not auto-run. Non-exact model action proposals
  require a separate visible user confirmation before execution; document
  excerpts and model output are not authority to operate the app.
- PDF actions use a picker, durable import copy, preflight and route opening.
  Cancel, error and route-open are distinct. Specific book/page lookup remains
  a separate capability; no invented paths, no silent book choice.
- Connect basic audio playback through existing PlayerProvider APIs, not a new
  audio engine. Unsupported lyric/translation actions report unsupported.
  Keep those actions out of model prompts until a reliable host is available.
- UI/TTS action acknowledgements are produced from localized receipts, never
  the model's unsupported claim. No new ML Kit GenAI/AICore dependency here.

## Gates

Tests: exact/negative grammar, callback errors, cancellation and detach, PDF
pick/copy/open order and failure paths, individual chat receipts, controller
stop/new-send/clear, playback empty queue and failures, localized feedback.
Host tests do not prove a physical device picker/PDF or native audio backend.
No change to DSP/FFI, SRS, PDF identity/geometry or app version.
