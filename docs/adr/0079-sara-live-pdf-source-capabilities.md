# ADR-0079 — Sara: session-scoped live PDF capabilities

Date: 2026-12-03. Status: implemented; host CI/review/native QA pending.
Related: ADR-0076/0077/0078, SARA-DOC-001, PLAN-053.

## Context

A bare page number or "selection" cannot safely resolve through global recents.
The PDF reader owns the live document, viewer, selection and native lifecycle.
Opening a route or dispatching a viewer command is not completion evidence.
SelectionSaveSheet previously returned void, indistinguishable from dismissal.

## Decision

1. Add explicit Sara entries in PDF reader options and the selection bar. Bind a
   capability to that chat sheet only. It captures the actual document reference,
   path/title and an immutable viewer-selection snapshot with unchanged PDF
   page/offset/rect evidence. No global last-open-PDF fallback. Reader disposal,
   sheet close, replacement session, stop, clear and new turns invalidate work.
2. Parse anchored user-only VI/EN commands before the model. Bare `trang N` /
   `page N` / `go to page N` validates one-based bounds against the live document.
   The host awaits viewer navigation and verifies the viewer's resulting page;
   it does not claim raster/native rendering has been proven. Text mode navigation
   is unsupported rather than reporting a page the text viewport did not reach.
3. Translate the captured selection through the existing configured translation
   service, with target language captured before await. Suppress late results and
   do not record cancelled work as a learning activity. Configured translation
   routes may use the network; this is not an offline-only claim.
4. OCR only the captured current page using existing capped rasterization and
   OcrService availability/timeout/cancel-token behavior. Page movement invalidates
   pending OCR. Nonempty success is displayed as an OCR **draft**, with source
   title/page, not imported into the PDF text layer or silently saved. Latin OCR
   is the current default; this adds no claims for Sinhala/Thai/Myanmar/Pali.
5. Save opens the existing selection editor; it never silently saves from model
   output. Add optional pre-commit guard and positive callback to whole/detail/
   batch paths. Dismissal is cancellation, zero mutations failure. Existing callers
   retain the void API. Success means accepted by the existing vocabulary provider,
   not a new guarantee of durable Hive/cloud persistence. No schema/SRS changes.
6. Provide selection-translation/save/explanation and current-page OCR buttons in
   document chat. Explanation uses the existing bounded tutor source block; source
   text is not parsed as an action. Model proposals still require confirmation and
   cannot supply live command arguments. Long result bodies scroll and source
   output is not localized as chrome. New draft chrome has eight priority locales.

## Deliberate limits / follow-ups

- Text-mode selection uses document-global offsets. It is **not** bound by guessing
  currentPage: until an exact source mapping is added, selected-source commands in
  text mode are unsupported. Existing text-mode reader features are unchanged.
- Selection is frozen when Sara opens. Reopen Sara to capture a new selection.
  More than 20,000 selected characters is unsupported, not silently truncated for
  save/translation. Tutor explanation retains its existing smaller prompt budget.
- Cancellation stops accepting new side effects/results; it cannot undo already
  accepted vocabulary writes, kill a running native raster call, or revoke an
  already issued network translation request. Cancel token releases the OCR wait.
- OCR draft is inspectable/copyable only in this slice, not auto-promoted to an
  immutable study-source snapshot. Use the existing reviewed batch OCR flow for
  that. Preview function calling/Agent/AICore remains an optional separate backend.
- Physical Android/iOS tests for selection geometry, keyboard/stacked sheets,
  render/navigation callbacks, platform OCR availability, page change, close/stop,
  translation routing/errors, and save/dismiss/edit/batch interruption remain open.
  Host fakes and web build are not evidence of native render/plugin correctness.

## Verification

New host tests exercise exact grammar, bounds, dead/disposed sources, frozen source
context, wrong-source/oversized input, late-result suppression, supersession,
OCR draft/page-change/platform gates, empty output, save receipts and locale chrome.
Controller regressions pin no-source rejection and session replacement/expiration.
The existing complete `test/mascot/` CI step discovers the new tests automatically.


### Accepted-write timing

The save adapter resolves its receipt at provider acceptance, before the modal's
exit animation completes. Waiting only for route dismissal would leave a window
where Stop incorrectly labels an accepted write as cancelled. A receipt-vs-close
helper and regression tests cover this ordering; no receipt means cancellation.


## Verification update

Feature `ad9be23`: app runs **47356719807/47356736814** success **6/6**; docs
**47356719595/47356736938** success. All PR #285 checks passed before rebase merge
into 251e `b887940`. This supersedes the host-CI-pending portion of the initial
status, not review/native-device QA or the deliberately unsupported cases above.
Local priority pack 4444×8, README measurements, WASM Dart syntax and whitespace
checks pass. Full card/evidence: `docs/project/card_updates/SARA-DOC-001.md`.
