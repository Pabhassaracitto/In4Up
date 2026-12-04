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
