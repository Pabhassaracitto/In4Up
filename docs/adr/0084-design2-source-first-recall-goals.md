# ADR-0084 — Design 2 P0: quote-first Sara, recall reuse, local goals

- Date: 2026-12-04
- Status: proposed implementation; pending code review / device acceptance
- Owner scope: SARA-GUARD-001, TPI-LEARN-003, PATH-001-lite

## Decision

Use a deterministic, offline **source-first receipt** for Sara's bounded Dharma
flow. Reader supplies a structured TipitakaSourceAnchor + context snapshot.
Sara displays the exact selected passage, a scope disclaimer and a reflective
question, with a reopen source link. No generated doctrinal paraphrase in P0.
Source text is never routed through action parsing, nor automatically spoken.
Like the existing offline FAQ, this receipt belongs to MascotController, not a
second AI engine/history. General AI chat continues to use AiServiceFacade.
Detected open doctrinal questions without an explicit source receive a refusal
to assert and an invitation to consult a passage. Keyword detection is a UX
backstop, not a complete multilingual semantic classifier. The guaranteed
boundary is the explicit reader source flow; expanding to open Q&A is excluded.

Reuse LearnByHeartItem/Provider and ActiveRecallScreen, retaining source evidence
and FSRS. New recall IDs include source database, segment and study language.
Do not migrate stableKey globally: other evidence consumers depend on it.
Legacy item adoption requires same database and study language/content.

Learning goals are local preferences with optional onboarding embedded in Home,
not a modal, curriculum, extra mode or spiritual attainment metric. Reuse Home
navigation callbacks and show only one primary action per goal card.

## Trade-offs

Quote-first is narrower than a model answer, but avoids displaying/voicing a
hallucination before validation and works offline. It does not prove the selected
passage answers a user's question; the receipt explicitly says so. Full semantic
support checking, curated Dharma curricula and retrieval remain future work.

See docs/design2_p0_plan.md for acceptance criteria and exclusions.
