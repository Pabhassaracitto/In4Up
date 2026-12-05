# ADR-0078 — Named PDF requests and validated page targets

Date: 2026-12-03. Status: implementation; review/native device QA pending.
Extends ADR-0076/0077, not a mandatory ML Kit backend.

## Decision

User-authored anchored commands `mở PDF "tên" [trang N]` or
`open PDF "title" [page N]` carry a typed title query and one-based page number.
No path or arguments are parsed from model output. Tutor excerpts cannot
activate this grammar. Bare page commands remain unsupported without an
unambiguous live document binding.

Resolution uses only recorded local PDFs. One exact case/whitespace-normalized
title (optionally ending .pdf) may open directly. Duplicate exact titles or
partial matches, including a single partial match, require explicit selection
from the actual candidates. The selection UI shows source titles and paths
without translating them. No network search, guessed path, or fallback to an
unrelated book is permitted. A forged selection not belonging to the snapshot
is rejected. Cancellation/host detach invalidates all awaited stages.

A requested page is validated against the actual native PDF page count before
navigation; the native handle is disposed even on cancellation/failure. Page
numbers are converted once (N→N-1) at the viewer boundary, never clamped or
silently replaced by a bookmark. The existing viewer's initial-page resolver
must accept zero as an explicit page so page 1 overrides a saved later page.
Without a requested page, the existing bookmark behavior remains intact.

The action uses the existing PDF receipt and operation lock. `opened` still
acknowledges route push, not page rendering. We do not change PDF identity,
geometry, SRS, FFI, app version, or translation/OCR backend dependencies.

## Gates

Regression seams cover grammar, exact/partial/ambiguous names, selection
membership, real filesystem preflight, page bounds/conversion, cancellation,
errors, offline controller routing, sheet selection/cancel/localization, and
page-zero bookmark precedence. Android/iOS native PDF count/render/bookmark QA
and code review remain open. Selected-text learning workflows remain a later
slice and must retain their own source and cancellation guards.
