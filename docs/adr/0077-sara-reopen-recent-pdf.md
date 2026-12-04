# ADR-0077 — Sara: conservative recent-PDF context

Date: 2026-12-03. Status: implemented; review and device QA pending.
Extends ADR-0076 without a new backend or LLM dependency.

## Decision

The first contextual document action is deliberately narrow: “mở lại PDF gần
nhất” / “reopen last PDF”. Bare “mở lại”, a named book or a requested page is
not an exact executable command. Model proposals still need explicit user
confirmation under ADR-0076.

`pdf_reopen_recent` loads real recent entries, filters local PDFs and orders by
lastOpened. It does not mutate the service cache or assume its ordering. Equal
latest timestamps for different paths are ambiguous and return unsupported.
An empty PDF history is unsupported. A missing, unreadable or invalid newest
PDF fails; never skip it and open a different book silently. Loading and viewer
failures return failed, invalidated turns return cancelled, and a successful
route push returns opened (not a native render acknowledgement).

The shell passes the recorded path, preserves the RecentFile metadata and
uses the existing PDF viewer's own identity/bookmark restoration. It does not
copy the file, invent paths or reinterpret a text line index as a PDF page.
All guards, PDF-operation serialization and localized feedback from ADR-0076
remain applicable. No PDF geometry/identity or SRS schema is changed.

## Gates and next steps

Host regression tests cover actual filesystem preflight, ordering, failures,
ambiguity, cancellation, offline grammar/controller routing and hub dispatch.
Physical Android/iOS reopen/bookmark/render QA and code review remain required.
Named-book resolution, page navigation, selected-text workflows and optional
ML Kit function calling are separate follow-ups, not capabilities of this action.
