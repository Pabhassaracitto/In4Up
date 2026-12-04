# SARA-ACTION-001 — Implementation handoff

Status: **doing**. Owner approved implementation on 2026-12-03.
Architecture: [ADR-0076](../../adr/0076-sara-action-receipts-and-cancellation.md).

## Implemented
- Typed completed/opened/dispatched/waiting/cancelled/failed/unsupported receipts.
- Exact VI/EN offline command policy; model proposals need explicit confirmation.
- Queue-item reply receipt, controller turn epochs, stop/clear/close invalidation.
- PDF picker → preflight → required durable copy → preflight → viewer route.
  A pushed route is **not** a claim of successful native rendering.
- Basic playback through existing PlayerProvider callbacks, validating observable
  play/pause/speed/queue results; no second player or ML Kit preview dependency.
- Receipt feedback in UI/TTS and priority locales; model tool claims are not
  rendered as execution evidence. PDF picker serialization excludes palette
  orchestration so explicit nested tool selections can still work.
- Regression seams cover model confirmation, delayed/cancelled turns, scoped
  replies, PDF order/errors/cancellation, player results and reentrant palette.

## Evidence and remaining gates
- `6783f6d4`: web-build-validation passed in run 47231283766; 5/6 jobs passed.
  Sara tests failed because fixture prompts containing “help” matched the
  existing offline FAQ and never reached the fake engine. Corrected fixtures
  in `8c35f1dc`; subsequent CI must pass before marking this card complete.
- Local Dart syntax parsing, generated locale-pack check and README stats check
  passed. There is no local Flutter SDK; these checks do not replace tests.
- Final branch-tip CI pending at report creation. Read current GitHub checks;
  do not infer completion from an older green web build.
- Still required: code/ADR review and real Android/iOS picker cancellation,
  persisted PDF reopen/render, audio backend and voice interruption QA.
- Contextual book/page lookup, selected text actions and optional on-device
  function calling remain future work, not supported by this change.

## Verification update — 2026-12-04 00:12 UTC

Code/test tip `c716e731295744a017c5ec8343f6626481da0bca` passed
[app run 47232858650](https://github.com/Pabhassaracitto/In4Up/actions/runs/47232858650):
**6/6 jobs successful**, including the full mascot test directory, full-app
analysis gate, locale tests and web build. The corrected model fixtures reached
the intended inference seam; cancellation/confirmation tests now pass.
README statistics and generated priority-locale pack also checked locally.

This supersedes the earlier pending-CI note, not the device/review limitations.
Status remains **doing** until those gates are satisfied. This follow-up only
records verification; it does not change the tested application code.

## PR #280 — history cleanup and target reconciliation

Owner requested grouped commits and conflict resolution. Rebuilt only the Sara
change set from `063c2181..7f1ab960` on target commit `6a60582`, preserving the
target's already-merged OCR, Cabin, Tipiṭaka and governance updates. The PR now
contains two focused commits: implementation/tests/ADR and project records.
Original CI links above remain historical evidence; CI for the rewritten head
must pass independently. Native/device/review gates remain open.
