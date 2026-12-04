# SARA-DOC-001 — Contextual document commands, P2a

Status: **doing**. Decision: [ADR-0077](../../adr/0077-sara-reopen-recent-pdf.md).
Owner requested continuing after PR #280; not a request to ship preview ML Kit.

## Implemented in this slice
- Exact offline commands: “mở lại PDF gần nhất”, “mở lại tệp PDF gần nhất”,
  “reopen last PDF”, “reopen latest PDF”. Bare “mở lại” remains ambiguous.
- New registry/tool action `pdf_reopen_recent`; model proposals still require
  explicit confirmation, and the prompt does not advertise named-book/page lookup.
- The real RecentFilesService supplies local PDF records. The helper sorts a
  copy, rejects ambiguous newest timestamps and checks the actual newest path.
- Missing/corrupt newest PDF fails instead of silently opening another book;
  empty/ambiguous history is unsupported. No picker, invented path or model IO.
- The shell reuses the recorded path/metadata and the existing viewer bookmark
  restoration (not RecentFile.lastReadLine as a page). Writing mode is preserved.
- Epoch/host guards, PDF operation serialization and localized receipt feedback
  remain the same as P1. The new label has all eight priority-locale translations.

## Tests and validation gates
- Added host tests for actual filesystem preflight, immutable/unsorted history,
  persisted RecentFilesService records, failures, ambiguity, cancellation,
  typed hub routing, offline controller command and localization.
- Source wiring pin: no PDF picker or initial-page override in the reopen host.
- Local syntax/generator/README/whitespace checks are not native device proof.
- CI pending at creation; no local Flutter SDK. Device/native bookmark/render
  QA and code/ADR review are still required; do not mark the full P2 done.

## Next slices, not supported yet
Named-book resolution with explicit disambiguation; page commands bound to a
live document; selected-text OCR/translation/vocabulary actions. ML Kit GenAI
remains a separate optional experiment. No DSP/FFI/SRS/version/schema changes.

## Verification update — 2026-12-04 03:36 UTC

Application/test commit `19a2758cc887c30471e60649f63fbbc656fa4580` passed
[app run 47258674697](https://github.com/Pabhassaracitto/In4Up/actions/runs/47258674697)
**6/6 jobs**, including the complete mascot test directory (new recent-PDF
filesystem/service/hub/controller/wiring cases), full-app analysis gate,
locale regression suite and web build.
[Docs guard 47258674582](https://github.com/Pabhassaracitto/In4Up/actions/runs/47258674582)
also passed. Local generated priority pack, README measurements, Dart syntax
parsing and whitespace checks passed.

This supersedes the pending-CI note at creation. It does not close native/device
bookmark/render QA or review; P2 as a whole remains incomplete. The follow-up
verification commit changes project records only, not tested application code.

## P2b — Named PDF and explicit page requests

Owner asked to continue after merged PR #283. Decision: ADR-0078.
- Added a typed, anchored user-only grammar: `mở PDF "tên" [trang N]` or
  `open PDF "title" [page N]`. Path-like input/negation/compound commands are
  not accepted as named PDF requests. Model output supplies no arguments.
- Exact unique titles from recent local PDFs open directly. Duplicate titles
  and partial matches require explicit selection; the sheet shows untranslated
  source titles/paths. A forged/nonmember selection is rejected.
- Page requests validate the actual native PDF page count before navigation;
  the temporary handle is disposed in finally. Unsupported/out-of-range data
  never clamps or silently changes the selected book or requested page.
- Fixed initial page-zero precedence so requested human page 1 can override a
  later bookmark; absent an explicit page, normal bookmark restore is retained.
- The existing PDF-operation lock, epoch cancellation and truthful opened
  receipt cover the new arguments. Added parser/resolver/controller/page-bound
  tests, candidate-sheet interaction/raw-source/localization tests and viewer
  wiring tests; new chrome is translated in all eight priority locales.

CI pending for P2b at this entry. P2a green runs above remain historical evidence,
not validation of the new code. Physical Android/iOS PDF count/password/render,
bookmark restore, selection UI and interruption QA plus review remain open.
Bare page commands and selected-text OCR/translation/vocabulary operations are
still separate follow-ups requiring an unambiguous live source binding.

## P2b validation update

Application/test commit `70f68549f55675034248f55c9df49f3534206691` passed
[app run 47261715721](https://github.com/Pabhassaracitto/In4Up/actions/runs/47261715721)
**6/6 jobs**, including the complete mascot regression directory (named-book,
page validation, controller guards and candidate-sheet widget tests), analysis,
locale suites and web build.
[Docs guard 47261715720](https://github.com/Pabhassaracitto/In4Up/actions/runs/47261715720)
also passed. The follow-up only records verification and adds the new label's
reviewed English override; application code/priority runtime translations are
unchanged from the tested commit.

Priority locale pack generation, syntax parsing, README statistics and whitespace
checks passed locally. The full legacy fallback generator remains blocked by
**1064 stale reviewed overrides**, reproduced identically on base `796fb73` in
an isolated archive. No old override/exclusion was removed and no generator
check was weakened. The new choice label is covered by both the reviewed English
source and the generated priority runtime pack (including English fallback).
Full design-lint also contains inherited repository-wide violations; the new
sheet uses existing spacing/theme/glass tokens rather than adding hardcoded
palette/font tokens. No claim of a clean global design-lint baseline.

These host results supersede the P2b pending-CI note, not the remaining review,
Android/iOS native count/password/render/bookmark and interruption QA gates.
Bare-page live-context commands and selected-source workflows remain open.

## Owner-requested rebase / linear integration

Rebased the two P2b commits onto 251e `e437665` (release 1.35.0+39), preserving
both release/governance history and Sara history. Resolved README measurement
conflicts by recomputing against the combined tree; no release/version rollback.
Implementation/tests remain one focused commit; verification/English review
records remain the second. Fresh CI is required before rebase-merging to 251e.


## Linear integration completed; P2c source-bound implementation

PR [#284](https://github.com/Pabhassaracitto/In4Up/pull/284) was **rebase-merged**
into 251e at `0ad0e7b` (feature `bc7d9d7` + verification `0ad0e7b`, zero merge
commits above `e437665`). Fresh pre-merge app run **47351328846** passed **6/6**;
all PR checks passed, including docs runs **47351328975/47351318517**. Local
working branch aligned to the integrated tree before starting P2c.

P2c now implements ADR-0079: explicit reader/selection Sara entry, sheet-scoped
live document capability, one-based page commands with awaited viewer-page
verification, captured-selection translation, source-bound vocabulary editor
receipts, current-page OCR draft and bounded tutor explanation. Stop/clear/new
turn/close/replacement/disposal invalidate pending results. OCR draft is never
silently saved or installed into the PDF text layer. Existing configured
translation engines may use the network. New draft chrome has eight priority
translations; source title/text/evidence is not translated as chrome.

Added host grammar/lifecycle/source/receipt/OCR tests, public save-editor widget
regressions and controller session-expiration tests. CI for **this new P2c code**
is pending; P2b's green CI above does not validate it. Native/device QA, review,
text-mode global-offset selection mapping, reviewed OCR-draft promotion and the
optional preview function-calling backend remain open. Vocabulary receipts mean
provider acceptance, not a new durable/cloud-write guarantee. No release bump,
DSP/FFI/SRS/schema change or preview dependency.


## P2c verification and integration completed

Feature/test commit `ad9be23412c096cbf7e515a9843ae8710ccc9e43` passed
[app run 47356719807](https://github.com/Pabhassaracitto/In4Up/actions/runs/47356719807)
**6/6 jobs**; duplicate PR app run **47356736814** also passed. This includes full
app analysis, the complete mascot directory (new live-PDF and save-editor widget
regressions), locale checks, PDF OCR/TTS/page-translation regressions and web build.
[Docs 47356719595](https://github.com/Pabhassaracitto/In4Up/actions/runs/47356719595)
and duplicate docs **47356736938** passed. All PR checks were green before merge.

PR [#285](https://github.com/Pabhassaracitto/In4Up/pull/285) was **rebase-merged**
into 251e as `b887940`. The target tree is identical to the tested feature tree;
there are zero merge commits above the original integration base `e437665`.
P2b and P2c are now both in 251e, not merely in open pull requests.

Local WASM Dart syntax, priority pack **4444 × 8**, README measurements and
whitespace checks passed. Design lint exits **0** under the repository's existing
ratchet; its 2 contrast/637 legacy Material findings remain, not claimed clean.
The first P2c analyzer run caught repeated `_` callback parameters under the repo's
language version; these were renamed and the final runs above passed. No check
was disabled. Obsolete intermediate app runs were cancelled after replacement.

The save adapter also delivers acceptance before the editor's exit animation:
Stop cannot turn that accepted write into a cancellation during route dismissal.
This ordering has receipt-vs-close regression tests. Whole/detail/batch editor
paths retain the source context and pre-commit guard; no new persistence guarantee.
Tutor source excerpts/title are bounded before assembly to retain source metadata.

This supersedes the P2c pending-CI notes at creation, **not** the remaining gates:
review and physical Android/iOS QA; exact text-mode selection offset mapping;
reviewed OCR-draft promotion; and optional preview function-calling experimentation.
The full SARA-DOC-001 card remains doing, with no release/version/schema/DSP/SRS
change. This follow-up verification record changes documentation only.


## Source citations and reviewed micro-study — owner accepted recommendation

Owner approved the two recommended priorities: source-attributed explanations
with a verifiable navigation capability, then a short selected-passage learning
loop. Implemented ADR-0081 on integration base `8fd6f2e`, retaining its tab-palette
changes. Explicit PDF explanation now attaches bounded app-owned source metadata
by actual reply ID; only an included excerpt on a successful current turn can
receive provenance. The citation label does not claim the answer is fully fact
checked. Source navigation awaits the live viewer, checks its page and sets the
existing selection focus cue; expired sources are read-only, not guessed/reopened.

The new primary study action builds up to three local cloze drafts from exact
source words. All start unchecked. Review → attempt → reveal → optional vocabulary
editor; no automatic save, model grading or SRS update. Questions are ephemeral;
only explicitly approved source words can be saved via the existing editable
editor/receipt boundary. Source context is preserved; source-member/host/turn/
sheet guards block stale or forged saves. Secondary document actions now live
in an overflow menu. New chrome has all eight priority translations.

New host/controller/widget regressions and local syntax/theme/translation checks
are included. Fresh Flutter CI pending for this implementation; no local SDK.
Native source rect/focus/keyboard/voice/stacked-sheet QA/review, durable citations,
text-mode selection and AI-generated semantic questions remain outside this slice.
No release/version/schema/dependency/DSP/SRS changes or mandatory preview backend.


### Source/study validation and target refresh

Feature `088ee08` passed app runs **47414126533** and **47414163285**, both
**success 6/6**, including new host/controller/widget tests in the complete Sara
suite, full-app analysis, Rule 5 locale tests, PDF OCR/TTS/page-translation
regressions and web build. Docs **47414126580/47414163421** also passed.

251e advanced with the automatic Design guard in PR #287. Rebased onto
`caa7e8b`, preserving that workflow and all prior palette changes; feature commit
is now `7346a42`. README conflict resolution retains measured source/test/ADR
counts and **16 workflows**. Verified that `lib/` and `test/` are byte-identical
to the pre-rebase green tree. Fresh checks for this integrated head remain required.
Local design lint, tab-palette/preview generators, glass lint, priority pack
4450×8, README statistics, Dart WASM syntax and whitespace checks passed.

The full legacy fallback generator still fails on the same **1064 stale reviewed
overrides** previously reproduced on the base; no reviewed override was deleted
and no check weakened. New chrome is supplied by the reviewed generated priority
pack, including canonical English fallback. Native source rect/focus/keyboard/
stacked-sheet/voice QA and review remain open; not a release acceptance claim.


### Dictionary integration refresh

Integrated-head `b71d175` subsequently passed app **47416595846/47416604189**,
both success **6/6**; docs **47416595888/47416604200** and both new Design guard
checks passed. Before landing, 251e advanced again with dictionary media work
`c4456ab` and measured-stat follow-up `54a5d2e`. Rebased onto `54a5d2e` without
changing Sara application/tests; retained the dictionary implementation and all
six dictionary translation additions alongside the six new Sara entries.

Renumbered the not-yet-integrated Sara ADR to **0081** because target now owns
0080-dictionary-media-compatibility. Final generated pack is **4456 × 8**;
README is recomputed against the combined tree. Source/study feature is now
`5a56ace`; fresh combined checks are required. Native/review gates remain open.
