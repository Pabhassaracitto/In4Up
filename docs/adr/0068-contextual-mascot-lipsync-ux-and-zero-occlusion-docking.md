# ADR-0068 — Contextual Mascot Lip-Sync UX and Zero-Occlusion Docking

- Date: 2026-11-30
- Status: proposed — implemented in `MascotLipSyncSettings` & `SaraInlineDockedSlot`.
- Scope: PLAN-062 (LS-P0-5), Apple HIG & Golden Rule #5 (i18n).

## Context

Floating a mouth avatar over PDF, Web, or Tipiṭaka text occludes words, breaks
reading concentration, and risks perturbing scroll/page reopen positions. Users
who previously hid Sara via `mascot_bubble_visible_v1` must never see lip-sync
reappear uninvited, while learners turning off visuals during a chat or reading
session expect TTS audio to keep playing uninterrupted.

## Decision

1. **Parent gate + 3 contextual switches (`MascotLipSyncSettings`):**
   - Master gate: `MascotBubbleVisibility.instance.visible`
     (`mascot_bubble_visible_v1`). When `false`, all lip-sync surfaces hide
     immediately; `isFocusMode == true` likewise suppresses visuals.
   - Three independent Hive-persisted switches exposed in `ShellUiSettingsScreen`:
     - `reading` (`mascot_lipsync_reading_v1`): default **`false`** (zero
       distraction unless opted in).
     - `chat` (`mascot_lipsync_chat_v1`): default **`true`** (`MascotChatSheet`
       header avatar + quick toggle).
     - `practice` (`mascot_lipsync_practice_v1`): default **`true`** (Shadowing
       `WordDetailPanel` with sagittal toggle + `PhonemeScrubber`).
2. **Visual / Audio separation:**
   - Toggling any visual switch (including long-pressing `SaraInlineDockedSlot`
     to dismiss it) hides only the renderer and stops its Ticker; it NEVER calls
     `TtsService.stop()` or interrupts audio playback.
3. **Zero-occlusion `SaraInlineDockedSlot` (44×44 dp):**
   - Docked inline inside `PdfTtsBar`, Web Reader’s TTS bar, and Tipiṭaka’s
     active TTS bar (`AppSpacing.minTouchTarget = 44 dp`).
   - Occludes **0 px** of reading viewport rectangles and never mutates reader
     `ScrollController` offsets or reopen state. On narrow viewports (`< 400 dp`),
     secondary `PdfTtsBar` buttons collapse into the existing tune menu to
     prevent horizontal overflow at 320 dp.
4. **Same-PR i18n compliance (Golden Rule #5 / ADR-0002):**
   - All chrome strings ship simultaneously in `vi` plus priority native locales
     (`en, hi, zh, zh_TW, si`) and English legacy fallbacks so `locale != vi`
     never leaks Vietnamese text.
