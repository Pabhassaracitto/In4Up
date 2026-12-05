# ADR-0081 — Sara source citations and reviewed micro-study

Date: 2026-12-03. Status: implemented; CI/review/device QA pending.
Owner accepted the recommendation to implement source navigation first, then a
small learning loop from the selected passage. Continues SARA-DOC-001/ADR-0079.

## Decision

- The explicit contextual-explanation action freezes an app-owned citation: PDF
  title, page, original selection locator and at most 200 characters of source.
  Attach it by the actual successful reply ID only if the excerpt was included
  in that request's one-shot context. Generic replies, restored chat history,
  errors and stopped/superseded turns do not acquire inferred citations.
- Show the original quote/title as source data, not translated chrome. Label it
  as **attached provenance**, not semantic verification of the generated answer.
  Neither model-supplied URLs nor action strings can create source capabilities.
- Source navigation requires the original live host and captured selection.
  The reader validates the page/rect, awaits goToRectInsidePage, verifies its
  resulting page and sets the existing focus cue. On success the chat closes to
  expose that source. Invalid/disposed/replaced sources fail truthfully; there
  is no guessed page, global recent-file fallback or silent opening of a new PDF.
- Citations are bounded to 40 reply records, ephemeral and not serialized into
  shared chat storage. Closing/replacing the session drops navigation host
  references; old visible provenance remains read-only. Cross-session durable
  citations/reopen are a separate schema/lifecycle decision, not claimed here.
- Add one primary "Study this passage" action; put secondary PDF actions into
  a menu rather than adding more chips to a dense toolbar.
- Build at most three deterministic cloze drafts from exact Unicode source
  tokens, retaining the original selection locator. No invented definition,
  semantic keyword claim, network call or model request is needed to practice.
  Empty/numeric/oversized or unsupported tokenization produces no drafts.
- All drafts start unselected. User reviews/checks drafts, attempts recall,
  explicitly reveals the answer and can optionally open the existing vocabulary
  editor for that source word. Saving requires a source-member word and current
  host/sheet/turn guards. The editor retains its editable meaning/IPA/topic flow
  and positive provider-acceptance receipt; dismissal is not success.
- Practice questions and answers are ephemeral; only the explicitly reviewed
  vocabulary word can be saved through the existing editor. No question-card
  schema is added. No automatic persistence, grading, SRS update or combining
  Understand/Listen/Read scores. A correct-looking answer is never auto-rated.
- New chrome has en/hi/zh/zh_TW/si/my/th/ja translations and English fallback.
  Use existing theme/spacing/material controls, scrollable safe-area sheets.

## Verification / limits

Host tests cover deterministic source drafts, Unicode/dedup/bounds, exact source
identity, source membership for saving, expired/late reveal and eight-locale
chrome. Controller tests cover reply-specific attribution, no attribution to
unrelated/late replies and source expiration/clear. Widget tests cover raw source
content, truthful reveal failure, explicit review/reveal/save sequencing,
cancel/retry/accepted-write UI and compact scrollable layout. Existing full
`test/mascot/` CI discovers these tests. Local Dart WASM syntax is not Flutter
analysis or device proof; no Flutter SDK is installed in the workspace.

Native Android/iOS rect/focus/keyboard/stacked-sheet/voice-interruption QA and
review remain required. Text-mode selection mapping and cross-page precision
are not expanded by this slice. Cloze extraction is heuristic, not semantic AI
question generation; no claim of equivalent tokenization for every language.
No DSP/FFI, SRS, dependency, storage schema, release/version or preview backend
change. Pending-CI status above must be superseded with actual run evidence.
