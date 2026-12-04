<div align="center">

<img src="assets/icons/app_icon.png" width="112" alt="In4Up logo" />

# In4Up

## Current branch measurements — 2026-12-03

These are the current measurements for this branch. They supersede the inherited
target-branch snapshot numbers in the overview below; they are not device acceptance.

<<<<<<< HEAD
- Kanban: **355** rows; **155** done, **124** in flight, **69** proposed, **5** blocked (**100** cards await on-device acceptance).
- **1175** Dart files; **489,905** lines in `lib/`; **638** `*_test.dart` files.
- **127** ADR files; **61** PLAN entries; **26** ARB catalogues; **656** message keys.
- **32** self-contained domain modules; **700 files** in features; **7,822** lines native; 30 workflows.
- Roadmap: **124** cards in flight; CI/review/device gates remain per card.
=======
- Kanban: **278** rows; **140** done, **113** in flight, **21** proposed, **4** blocked.
- **1056** Dart files; **434,342** lines in `lib/`; **519** `*_test.dart` files.
- **102** ADR files; **59** PLAN entries; **26** ARB catalogues; **649** message keys.
- **29** self-contained domain modules; **624 files** in features; **7,697** lines native; 16 workflows.
- Roadmap: **113** cards in flight; CI/review/device gates remain per card.
>>>>>>> d75caa90 (docs(KANBAN+README): card PERF-001 sau rebase 251e + cập nhật số liệu README)


ML Kit rollout: [PLAN-064](docs/plans/PLAN-064-mlkit-learning-pipeline.md) — Auto language-ID code/CI ready; device QA and OCR follow-ups remain open.

---

### Listen · Speak · Watch · Read · Write · Understand · Remember

**An offline-first study studio for deep listening and language learning**, built on the
**UltraTimeStretch V2** native audio engine — playback from **0.05× to 10×** with a voice that still sounds human.

[![Release](https://img.shields.io/github/v/release/Pabhassaracitto/In4Up?style=flat-square&color=F4C95D&labelColor=06121E&label=release)](https://github.com/Pabhassaracitto/In4Up/releases)
[![App version](https://img.shields.io/badge/pubspec-1.41.0%2B53-53D6BD?style=flat-square&labelColor=06121E)](pubspec.yaml)
[![Flutter](https://img.shields.io/badge/Flutter-3.44.1-53D6BD?style=flat-square&labelColor=06121E&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/Android%20%C2%B7%20iOS%20%C2%B7%20Windows%20%C2%B7%20Linux%20%C2%B7%20Web-06121E?style=flat-square&labelColor=091A2A)](#platform-support)
[![Languages](https://img.shields.io/badge/UI%20locales-26-F4C95D?style=flat-square&labelColor=06121E)](#status-at-a-glance)
[![App Analyze](https://github.com/Pabhassaracitto/In4Up/actions/workflows/app_analyze.yml/badge.svg)](https://github.com/Pabhassaracitto/In4Up/actions/workflows/app_analyze.yml)
[![License](https://img.shields.io/badge/license-Source--Available%20%C2%B7%20Non--Commercial-F8F4EA?style=flat-square&labelColor=06121E)](LICENSE)

**English** · [🇻🇳 Tiếng Việt](README.vi.md)

</div>

---

## In 30 seconds

Most learning apps make you switch tools: one to slow audio down, one to read the PDF, one to translate,
one to drill flashcards. Every switch costs attention, and attention is the scarce resource in deep study.

**In4Up puts the whole loop in one place, on one device, mostly offline:**

| | |
|---|---|
| 🎧 **Hear every syllable** | Native C++ time-stretch, 0.05×–10×, formant-preserving — a 0.3× Dhamma talk or English lecture stays intelligible. |
| 📖 **Decode what you hear** | Read mode with IPA layers, CEFR/part-of-speech colouring, multi-engine translation, PDF/Web/Tipiṭaka readers. |
| 🎙️ **Produce it yourself** | Shadowing with phoneme scoring, live STT cabin, dictation, cloze, paraphrase & summary studio. |
| 🌱 **Keep it** | One canonical SM-2 engine + FSRS for recitation, Memory Garden, attention scoring, cross-device sync. |
| 🔒 **Stay private** | Whisper, Sherpa-ONNX, Piper and llama.cpp run **on device**; cloud AI is opt-in, BYOK, never bundled with keys. |

---

## Contents

- [Status at a glance](#status-at-a-glance)
- [The Studio: seven modes](#the-studio-seven-modes)
- [The learning loop](#the-learning-loop)
- [What shipped recently](#what-shipped-recently)
- [Feature catalogue](#feature-catalogue)
- [On-device AI & the model centre](#on-device-ai--the-model-centre)
- [Architecture](#architecture)
- [Design system](#design-system)
- [Getting started](#getting-started)
- [Platform support](#platform-support)
- [Quality gates](#quality-gates)
- [Roadmap](#roadmap)
- [How these numbers are produced](#how-these-numbers-are-produced)
- [How this project is run](#how-this-project-is-run)
- [License & credits](#license--credits)

---

## Status at a glance

> Single source of truth for work status is [`docs/project/KANBAN.md`](docs/project/KANBAN.md).
> Every number below was **measured from the repository on 2026-11-29** (commands in
> [How these numbers are produced](#how-these-numbers-are-produced)) — no estimates.

| Signal | Value |
|---|---|
<<<<<<< HEAD
| Work cards on the board | **355** rows — ✅ **155** done · 🔨 **124** in flight · 📋 **69** proposed · 🚫 **5** blocked · ⏳ **100** awaiting device |
| Latest release | **[1.37.0](https://github.com/Pabhassaracitto/In4Up/releases/tag/1.37.0)** — **5/5 platform jobs green** (Android · iOS · Windows · Linux · SHA256SUMS) |
| App version in `pubspec.yaml` | `1.41.0+53` (`versionCode 53` ⇒ in-place update over 1.38.0-Beta / 1.37.0 / 1.36.1) |
| Architecture decisions | **127** ADR files in [`docs/adr/`](docs/adr) — ADR-0001 → ADR-0100 |
| Accepted plans | **61** PLAN entries in [`docs/project/PLAN.md`](docs/project/PLAN.md) |
| Code size | **1175** Dart files · **489,905** lines in `lib/` · **638** `*_test.dart` files |
| Hand-written native code | **7,822** lines C/C++ (DSP + FFI glue) on top of the `llama.cpp` / `audio.cpp` submodules |
| UI locales | **26** ARB catalogues · **656** message keys in `app_en.arb` |
| CI oracles (20 workflows) | `app_analyze.yml` (analyze + rule #5 locale + targeted suites), `listen_queue_tests.yml`, `read_translation_tests.yml`, `build.yml`, `build_final_complete.yml` (4 platforms), `deploy-web.yml`, `cabin-android-native.yml`, `cabin-windows-native.yml`, `glib_seed_release.yml`, `vieneu_engine_build.yml`, `vieneu-render-android.yml`, `vieneu-engine-windows.yml`, `web-core-validation.yml`, `web_preview_branch.yml`, plus `docs_stats_guard.yml` (README number guard), `design_guard.yml` (5-tab palette + four shout mechanisms), `size_guard.yml` (release size budget), `pr_identity.yml` (per-PR work-code + branch identity), `nam_cham.yml` (magnet files: agents may not edit README/KANBAN/workflows/the gates themselves) |
=======
| Work cards on the board | **278** rows — ✅ **140** done · 🔨 **113** in flight · 📋 **21** proposed · 🚫 **4** blocked |
| Latest release | **[1.35.0](https://github.com/Pabhassaracitto/In4Up/releases/tag/1.35.0)** — **5/5 platform jobs green** (Android · iOS · Windows · Linux · SHA256SUMS) |
| App version in `pubspec.yaml` | `1.35.0+39` (`versionCode 39` ⇒ in-place update over 1.34.0 / 1.34.0-Beta / 1.33.0) |
| Architecture decisions | **93** ADR files in [`docs/adr/`](docs/adr) — ADR-0001 → ADR-0055 |
| Accepted plans | **58** PLAN entries in [`docs/project/PLAN.md`](docs/project/PLAN.md) |
| Code size | **1056** Dart files · **434,342** lines in `lib/` · **519** `*_test.dart` files |
| Hand-written native code | **7,697** lines C/C++ (DSP + FFI glue) on top of the `llama.cpp` / `audio.cpp` submodules |
| UI locales | **26** ARB catalogues · **649** message keys in `app_en.arb` |
| CI oracles (16 workflows) | `app_analyze.yml` (analyze + rule #5 locale + targeted suites), `listen_queue_tests.yml`, `read_translation_tests.yml`, `build.yml`, `build_final_complete.yml` (4 platforms), `deploy-web.yml`, `cabin-android-native.yml`, `cabin-windows-native.yml`, `glib_seed_release.yml`, `vieneu_engine_build.yml`, `web-core-validation.yml`, `web_preview_branch.yml`, plus `docs_stats_guard.yml` (README number guard), `design_guard.yml` (5-tab palette + four shout mechanisms), `size_guard.yml` (release size budget) |
>>>>>>> d75caa90 (docs(KANBAN+README): card PERF-001 sau rebase 251e + cập nhật số liệu README)
| Known blockers | None for **building**; several cards wait on the owner's **on-device acceptance** (each Kanban card lists its own) |

**Legend used throughout this document:** ✅ shipped & CI green · 🔄 in progress · 📋 planned · 🚫 blocked.
"Shipped" means the code is on the development trunk with green CI; several items additionally await
on-device acceptance by the owner, which the Kanban card records per item.

---

## The Studio: seven modes

The shell keeps **five destinations** in the bottom bar so navigation stays inside working memory
(Home · **Read · Listen** · Understand · Remember — Read sits **before** Listen by default, and the two
can be swapped in Settings). Inside Listen and Read, a secondary switch reveals the sibling modes, and
Home surfaces all seven as the **Studio Room** grid in the order
**ĐỌC · VIẾT · NGHE · NÓI · XEM · HIỂU · NHỚ**.

The content order is a single shared model ([`lib/models/shell_content_order.dart`](lib/models/shell_content_order.dart)):
bottom navigation *and* both library drawers read it, so a reorder can never pair the Listen tab with the
Read library. A pure-Dart CI gate (`test/shell_content_order_test.dart`) pins it.

Rows are listed in the order the Studio grid shows them (**ĐỌC · VIẾT · NGHE · NÓI · XEM · HIỂU · NHỚ**).

| Mode | Where | What you actually do |
|---|---|---|
| 📖 **ĐỌC / Read** | Read tab (left of Listen by default) | Interactive reader: IPA layers, CEFR + part-of-speech colouring, tap-to-save vocabulary with context, batch selection save, PDF / Web / Tipiṭaka / dictionary integration, auto-scroll to the spoken line. |
| ✍️ **VIẾT / Write** | Read ▸ sub-mode | Write Studio: copy, cloze, multiple choice, "rewrite the idea", "short summary" — local heuristic scoring first, optional local-AI second tier. |
| 🎧 **NGHE / Listen** | Listen tab | Rolling waveform with a fixed playhead, A–B loops with configurable silence gaps, LRC/subtitle curtain, Soundlist index, **cancellable media export**, speed 0.05×–10×. |
| 🎙️ **NÓI / Speak** | Listen ▸ sub-mode | Shadowing hub: record, align, phoneme-level pronunciation scoring, presets (built-in + personal), speaking history with exportable feedback. |
| 📺 **XEM / Watch** | Listen ▸ sub-mode | Local video library and player with subtitles, A–B loop clipping, audio extraction and word capture from what you watch. |
| 💡 **HIỂU / Understand** | Understand tab | Audio↔text synchronisation, bilingual playback, comprehension checks, translation across tabs. |
| 🌱 **NHỚ / Remember** | Remember tab | Memory Garden (Seed → Sprout → Tree → Branch → Bud → Bloom), six-axis skill view, SM-2 review queues, word lists, timeline, stats, knowledge map, Learn-by-Heart. |

Tools are **not** a sixth tab. They live in a context-aware **quick-actions overlay** (⚡) whose ordering
adapts to the current tab and recent usage — Cabin, YouTube, PDF, Web Reader, YouGlish, Soundlist,
Dictionary, Video library, Word list, Review, Stats, Word map, Tipiṭaka, and more.

---

## The learning loop

```mermaid
flowchart LR
  A["Sources<br/>PDF · Web · Audio · Video<br/>YouTube · Tipiṭaka · Dictionary"] --> B["Capture<br/>tap a word · select a phrase<br/>quick voice note"]
  B --> C["Knowledge Unit + Evidence<br/>keeps the exact spot:<br/>PDF page/rect · web url/scroll · audio timestamp"]
  C --> D["Practice<br/>shadowing · dictation · cloze<br/>paraphrase · recitation"]
  D --> E["Review<br/>canonical SM-2 · FSRS<br/>attention score"]
  E --> C
  C --> F["Sync<br/>Hive offline-first<br/>Firestore / REST across devices"]
```

Two product rules protect this loop and are enforced in code review:

1. **Reopening the source must never break.** Evidence stores the coordinates that let you jump back to
   the precise page rectangle, scroll offset, or timestamp (ADR-0003).
2. **Reading is never interrupted by a modal.** The Dual-Memory lifecycle
   (Observed → Captured → Promoted → Practicing → Maintained) promotes items in the background;
   five minutes of reading must produce zero blocking dialogs.

---

## What shipped recently

Highlights from the current development cycle. Each line maps to a Kanban card ID you can search in
[`docs/project/KANBAN.md`](docs/project/KANBAN.md).

<details open>
<summary><b>🎬 Media tools, Edge TTS & shell polish (releases 1.22 → 1.25)</b></summary>

- ✅ **AVTOOL-001 — media tools on the FFmpeg you already have** ([ADR-0026](docs/adr/0026-cong-cu-media-tren-ffmpeg-co-san.md)).
  Every command is built as an **argument vector**, never a shell string, so file names with spaces,
  quotes or Vietnamese diacritics cannot inject anything. Long jobs are **cancellable** within seconds,
  stream progress, and classify failures into actionable messages. 12 test files cover the command
  builder, probe parser, progress parsing, naming, estimates, diagnostics and the cancel path.
- ✅ **AVTOOL-002/003 — export the part you actually study**: cut an **A–B segment** out of a long
  recording, and **extract the audio track from a video**, both with automatic naming + follow-up actions.
- ✅ **TTS-EDGE-001 / PSRC-18 — Microsoft Edge neural voices**: Sec-MS-GEC **v2** tokens with clock-skew
  correction, **8 Edge Neural locales**, per-language voice catalogue, and a routing guard so a weak
  connectivity check can never silently disable the chosen voice. The Server-API settings screen and the
  Home server form were unified in the same pass.
- ✅ **SAFE-INSET-001 — nothing hides under the system navigation bar.** Android 15 (`targetSdk 35`) forces
  edge-to-edge, and Flutter only pads `Scaffold.bottomNavigationBar`. A single helper
  ([`lib/utils/system_insets.dart`](lib/utils/system_insets.dart)) now owns that maths, and every bottom
  surface uses it: the PDF TTS bar, the web-reader legends, the video subtitles, the read dock.
  `test/system/bottom_nav_inset_test.dart` pins the helper *and* source-scans the surfaces, so a regression
  fails CI instead of hiding behind a gesture bar.
- ✅ **UI-ORDER-001 — Read before Listen** everywhere (bottom bar, both library drawers, Studio grid), with a
  one-shot migration flag for existing installs.
- ✅ **1.19 → 1.31 releases** are cut from this trunk by `build_final_complete.yml` and ship **all four**
  platform artefacts (APK · IPA · Linux tarball · Windows zip) — 4/4 green on every release from 1.22.0 through 1.33.0.

</details>

<details open>
<summary><b>🧠 Six-axis knowledge, voice cloning & new readers (releases 1.21 → 1.24)</b></summary>

- ✅ **Knowledge 6-axis engine, P1 → P4** (ADR-0015/0017, ADR-0025): `SkillKind` schema with
  `EvidenceMetadata`, an EMA patch-A′ scorer plus `MasteryVector`, archetype detection and a network
  bundler, then the UI layer (hexagram + scatter views, calibration and rollback). The six skills are a
  **read-only projection** — the three legacy SM-2 scores stay untouched (golden rule #2).
- ✅ **VieNeu-TTS voice cloning**: record samples in-app, native `vieneu_tts_clone_voice` builds the voice,
  and **model variants** (`q8_0` ≈170 MB / `bf16` ≈292 MB) are selectable and persisted, with the TTS cache
  keyed by variant so two models can never collide. *(Known limit: without the optional
  `libspeaker_encoder` the embedding is a placeholder — the card says so.)*
- ✅ **Dictionary `.db` import (DICT-SQLITE-001)**: SQLite dictionaries are now picked up by the folder scan
  and the file picker, with a pure `pickDefinitionMapping()` that scores tables/columns, skips
  `sqlite_*`/`android_metadata`/`room_master_table`, never mistakes `id` for a headword, and infers the
  language pair from the file name (`Pháp-Việt.db` → FR→VI).
- ✅ **YouTube → Read pipeline hardened (YT-LRC-LONG-001)**: absolute-minute LRC timestamps (a 1 h 05 video no
  longer wraps to `[05:00]`), a new pure parser that survives `[125:03.45]`, and a bridge that reports *why*
  it failed instead of popping silently. 14 tests in CI.
- ✅ **Cabin keeps every sentence (CABIN-FLUSH-001)**: the active partial is flushed before the recogniser
  closes, on both **stop** and **pause**, with a `hasNewerPartial` guard so an async translation can never
  overwrite newer text; the transcript card shows ĐANG NHẬN / ĐÃ CHỐT / ĐÃ DỊCH.
- ✅ **Tipiṭaka data management**: the demo canon is purged as soon as real data is imported, the target
  language is restored in the reader, and imported databases can be listed and deleted from Settings.
- ✅ **Listen tab**: follow the spoken line without fighting manual drags (real drag vs indexed scroll are
  distinguished), and typing a song title no longer auto-opens the lyric-creation sheet.

</details>

<details open>
<summary><b>🔊 Sound, speech & the offline speech stack</b></summary>

- ✅ **Soundlist / Âm mục** — turn any recording into a navigable talking book: sound marks, book-style
  table of contents, saved A–B segments, **auto-TOC** (Silero VAD splits by silence, Whisper titles each
  chapter), searchable transcripts, and "you looped this 3× in 14 days" smart suggestions.
- ✅ **Sherpa-ONNX stack** — Silero VAD replaces the energy-based fallback (`SHERPA-001`), **Piper neural TTS**
  offline (`SHERPA-002`), 30-minute VAD chunking pipeline (`SHERPA-003`), speaker waveform + **voice commands**
  (`SHERPA-WP23-01`), and **Zipformer live STT** — Vietnamese offline + English streaming (`SHERPA-WP4-01`).
- ✅ **Whisper hardening** — serialized native requests and pre-flight checks killed the `libwhisper.so`
  SIGSEGV crash (`STT-CRASH-001`); LRC generation now offers 14 languages plus `auto` detection (`STT-LRC-LANG-01`).
- ✅ **Cabin (live interpretation booth)** — self-healing microphone sessions, no 2-minute cap, dictation mode,
  and 🔨 **Cabin Save**: WAV recording + bilingual LRC saved as a session you can reopen in the Read tab.
- ✅ **Audio library** — Android MediaStore/SAF scanning, `content://` playback fixes, persistent audio imports.

</details>

<details open>
<summary><b>📖 Reading, IPA & text intelligence</b></summary>

- ✅ **IPA suite (READ-IPA-001 → 004)** — three-state IPA toggle with a phonetic line under the text,
  provenance-aware resolution (**MDX dictionary → CMUdict → grapheme-to-phoneme fallback**), ruby-style
  word chips that pulse with TTS playback, and phoneme colouring derived from the colour-blind-safe
  **Okabe-Ito** palette, with mastered words fading out.
- 🔄 **READ-IPA-006** — interactive IPA colour panel (hide categories individually), liaison colouring and
  stressed-word marking; code complete, awaiting CI + device acceptance.
- ✅ **Save what you read, properly** — multi-line phrase/sentence capture with topic + language, an edit
  sheet that never loses fields, an optional "already saved" marker with a legend, and smart batch save
  shared by the PDF and Web readers.
- ✅ **PDF reader waves 0–2 + audit hardening** — selection bridge, sentence TTS, stable file identity
  (`md5(size|mtime)`), a documented coordinate system (ADR-0003/0004), outline, in-file search, thumbnails,
  page jump, keyboard shortcuts, reading themes, annotation export/import (JSON / XFDF / stamped PDF), and an
  **open preflight** that explains a missing/corrupt file instead of letting PDFium throw `FPDF_ER_FILE:2`.
  21 test files guard it, including the translated-overlay layout rules.
- ✅ **Dictionary MDX/MDD + SQLite** (`DICT-001`, `DICT-SQLITE-001`) — import, look up and manage multilingual
  dictionaries on device; `.db` bundles are auto-detected with scored table/column mapping and a language pair
  inferred from the file name.
- ✅ **Tipiṭaka module** — normalised SQLite reader with bilingual view, search, 26 language packs and an
  import script; see [`docs/tipitaka_database.md`](docs/tipitaka_database.md).
- 📋 **READ-GRAM-001** — phrase and sentence-structure analysis next to "part of speech / CEFR".
  A truthful spike measured 17/25 frozen cases (68 %); the plan and root-cause analysis live in
  PLAN-031 + ADR-0007 before any code is written.

</details>

<details open>
<summary><b>🧠 Knowledge, memory & AI</b></summary>

- ✅ **Knowledge MVA layer** (`lib/knowledge/`, MVA-T1 → T8) — KnowledgeUnit · Evidence · LearningState ·
  ReviewEvent · LearningAction, undoable merge/split, append-only review log with compaction,
  Dual-Memory lifecycle, **Attention Score v1**, and **chat grounding with a citation validator**.
- ✅ **One canonical SM-2** (ADR-0001) — the fourth dead copy of the algorithm was deleted and a 384-case
  equivalence grid protects the semantics. Listen / Read / Understand keep **separate** skill scores by design.
- ✅ **Learn by Heart (Thuộc lòng)** — FSRS cold start, four-tier vanishing cloze, first-letter mnemonics,
  **voice recall** with fuzzy alignment, chained recitation, Anki `{{c1::}}` cloze, and multi-device sync
  with tombstones + pending queue (ADR-0006, 47 tests in CI).
- ✅ **Real local AI chat** — llama.cpp / Gemma GGUF backend with a FIFO queue, bounded context budget,
  finite timeouts, isolate self-recovery, and an eight-branch status banner. CI builds the native backend
  on Android, iOS and Windows.
- ✅ **Server API layer WP0** (`API-001`, ADR-0008) — one OpenAI-compatible client for **Ollama, LM Studio,
  llama-server, Groq, Gemini-compat, OpenRouter, OpenAI**; provider CRUD with connection test and dynamic
  model list; per-capability routing (`offlineFirst` default · `onlineFirst` · `offlineOnly`); **BYOK** —
  the app ships no keys, and with nothing configured **no request ever leaves the device**.
- ✅ **Translation** — Buddhist/Pāli glossary with protected tokens applied before every engine,
  ML Kit offline pairs (EN↔VI, EN↔HI, HI↔VI pivoted through EN), plus an online-first smart default that
  silently falls back offline. Engines: Google (free) · DeepLX · Libre · MyMemory · ML Kit · **Hy-MT (local
  llama.cpp, with 2-bit quants rejected pre-flight)** · **LLM-MT through your Server API** · offline.
  A link guard keeps pasted URLs out of translation and remembers DeepLX endpoints without leaking tokens.

</details>

<details open>
<summary><b>🏠 Shell, Home & platform</b></summary>

- ✅ **Home as command centre** — Studio Room with all seven modes, real learning-event streak
  (`HOME-STREAK-001`), knowledge-graph preview, and **quick capture**: one microphone flow that prefers
  offline Sherpa and falls back to the system recogniser, writing straight into your word list.
- ✅ **Navigation restructure** — five destinations, quick-actions overlay instead of a Tools tab,
  compact/auto-hide mode switch, long-press to cycle sub-modes, per-tab memory of the last sub-mode.
- ✅ **Responsive system** — clamped text scale, `ResponsiveContentFrame`, adaptive grid columns and fixed
  card extents so accessibility font sizes cannot overflow the layout.
- ✅ **Internationalisation governance** (ADR-0002) — tiered rollout vi → en → {hi, zh, zh_TW, si} → rest,
  with a CI ratchet: coverage can only go up, and a machine test fails the build if any non-Vietnamese
  locale still shows Vietnamese chrome.
- ✅ **Linux sign-in** (ADR-0005) — Google login and vocabulary sync through Firebase REST where the native
  FlutterFire plugins do not exist, with zero new dependencies.
- 🔄 **YouTube learning** in the style of Language Reactor, local-first with no yt-dlp server — captions →
  sentence-level transcript → Read tab, with long-video LRC timing fixed and explicit failure reasons.
- ✅ **Screen translation, OCR and YouGlish** — bubble overlay for on-screen text, ML Kit OCR with a crash
  shield, and pronunciation examples sourced from one place of truth.

</details>

---

## Feature catalogue

<details>
<summary><b>Audio engine — UltraTimeStretch V2</b></summary>

- Native C++ DSP reached through Dart FFI (`lib/ffi/`, sources in `native/`).
- Speed **0.05× – 10×**, pitch shifting in semitones, formant preservation via cepstral analysis so voices
  never turn into chipmunks.
- Multi-resolution phase vocoder plus harmonic/percussive separation to suppress artefacts at extreme slowdown.
- SIMD paths (NEON / AVX) for low latency on mobile and desktop.
- ⚠️ **Protected area.** Golden rule #1: `lib/ffi/` and the UltraTimeStretch C++ core are not modified without
  the owner's explicit approval — real-time audio regressions are expensive and hard to detect in CI.

</details>

<details>
<summary><b>Content sources</b></summary>

| Source | Capability |
|---|---|
| Local audio | MediaStore / SAF scanning, persistent imports, waveform cache, fingerprint-based identity |
| Local video | Library + player with subtitles, capture words while watching |
| PDF | Render + text extraction (pdfrx/PDFium), annotations, outline, search, export |
| Web | In-app reader with extraction candidates, batch capture, word tap sheet |
| YouTube | Search, audio download, multi-language captions → study material |
| Google Drive | Browse and stream personal audio |
| Tipiṭaka | Normalised SQLite canon, bilingual reader, search, downloadable language packs |
| Dictionaries | MDX/MDD import, offline lookup, IPA source for saved words |
| Text files | `.txt`, `.md`, `.json`, `.docx`, LRC/SRT — pure-Dart loaders, no extra dependencies |
| Media tools | Cut an **A–B segment**, extract audio from video, shift LRC timings — driven by **argument vectors** through the FFmpeg already on the device, cancellable |
| Screen | On-device **screen translation** bubble and **ML Kit OCR** with a crash shield |
| Pronunciation examples | **YouGlish** lookups behind one source-of-truth resolver |

</details>

<details>
<summary><b>Speech in and out</b></summary>

- **STT (`packages/in4up_stt`)** — hybrid facade over the system recogniser, **whisper.cpp** (FFI on Windows,
  plugin on mobile) and **sherpa-onnx Zipformer** (offline Vietnamese, streaming English), with a model
  manager, audio conversion (FFmpegKit on mobile, `ffmpeg` process on desktop), LRC conversion, and
  speaker diarization sidecars.
- **TTS — nine engines, one cache.** `lib/features/tts/engines/` ships Google · **Microsoft Edge neural**
  (edge-tts v2 tokens, 8 locales) · FPT · Zalo · **Piper** (offline) · **VieNeu-TTS** (native audio.cpp,
  Vietnamese, voice cloning) · **OpenAI-compatible** (your own server) · the OS engine · an offline fallback.
  The cache key is `engine + language + voice + model variant + speed + pitch`, so switching any of them
  cannot serve you the previous voice, and a wrong-variant hit is impossible.
- **Pronunciation** — CMUdict + rule-based G2P, phoneme analyser, waveform comparison, score cards.

</details>

<details>
<summary><b>Sync, storage & privacy</b></summary>

- Offline-first **Hive** storage for everything the learner creates; the network is an enhancement, never a gate.
- **Firebase Auth** (Google / anonymous) + **Cloud Firestore** for vocabulary, Learn-by-Heart items, SRS state
  and streaks; a pending-operation queue survives offline periods, with last-writer-wins merge plus tombstones.
- **Firestore REST fallback** on platforms without native plugins (Linux).
- Cloud AI is strictly opt-in and BYOK; cleartext HTTP is only permitted for LAN addresses.

</details>

---

## On-device AI & the model centre

Nothing large is bundled into the app binary. Open **Home ▸ AI Model Manager** to import a file you already
have or download on demand — the app never downloads a model on its own. The current end-user walkthrough
(Vietnamese) is [`docs/USER_GUIDE.vi.md`](docs/USER_GUIDE.vi.md); developer model layouts are documented in
[`docs/project/MODELS.md`](docs/project/MODELS.md).

| Model | Folder under `documents/` | Size | Used for | Needed? |
|---|---|---|---|---|
| **Whisper** (ggml) | `in4up_whisper_models/` | 37–75 MB | transcription, LRC, auto-TOC titles | for STT |
| **Silero VAD** (onnx) | `sherpa_vad_models/` | 2–5 MB | silence splitting, fast long-file processing | recommended |
| **Piper TTS** | `sherpa_piper_models/` | ~75 MB / voice | neural offline speech | for offline TTS |
| **Zipformer ASR** | `sherpa_asr_models/` | 20–32 MB | live offline speech recognition | for the Cabin |
| **Parakeet ASR** | model centre | per-export | alternative live STT engine, selectable in the Cabin / Listen routing | optional |
| **VieNeu-TTS GGUF** | `vieneu_tts/` | **~170 MB** (`q8_0`) / **~292 MB** (`bf16`) | Vietnamese neural TTS on-device (audio.cpp), voice cloning from recorded samples | optional |
| **Gemma / llama.cpp GGUF** | model centre | 0.6–2 GB | local chat, analysis, writing feedback | optional |
| **Hy-MT GGUF** | model centre | ~600 MB | offline machine translation (2-bit quants are rejected pre-flight) | optional |

> The **Server API layer** exists precisely because heavy models cost RAM, heat and load time on phones:
> point In4Up at Ollama or LM Studio on your PC over the LAN, or at a cloud endpoint with your own key,
> and keep the offline path as the default fallback.

---

## Architecture

```mermaid
flowchart TB
  subgraph Shell["Shell · 5 destinations + 7 studio modes"]
    Home["Home command centre"]
    Listen["Listen · Speak · Watch"]
    Read["Read · Write"]
    Understand["Understand"]
    Remember["Remember"]
  end

  subgraph Features["lib/features · 31 domain modules"]
    F1["pdf_reader · web_reader · tipitaka · dictionary · video · youtube"]
    F2["shadowing · cabin · vad · voice_command · tts · translation"]
    F3["learn_by_heart · writing · grammar · word_lookup · vocab_image · canon · text"]
  end

  subgraph Knowledge["lib/knowledge · MVA layer"]
    K1["KnowledgeUnit · Evidence · LearningState"]
    K2["ReviewEvent store + compaction"]
    K3["Attention score · lifecycle · chat grounding"]
  end

  subgraph Packages["packages/*"]
    P1["in4up_core<br/>canonical SM-2 · text parser"]
    P2["in4up_stt<br/>system · whisper.cpp · sherpa-onnx"]
    P3["in4up_ai<br/>Gemma/llama.cpp · OpenAI-compatible providers"]
  end

  subgraph Native["Native & data"]
    N1["UltraTimeStretch V2 C++ via FFI"]
    N2["Hive offline-first"]
    N3["Firebase Auth · Firestore · REST fallback"]
  end

  Shell --> Features --> Knowledge
  Features --> Packages
  Knowledge --> N2
  Packages --> N1
  Knowledge --> N3
```

### Repository map

| Path | What lives there |
|---|---|
| `lib/screens/` | Shell, five tabs, Studio modes, tools, settings — **646 files** |
| `lib/features/` | **32** self-contained domain modules — **700 files** (`pdf_reader`, `web_reader`, `tipitaka`, `dictionary`, `video`, `youtube`, `media_tools`, `tts`, `translation`, `cabin`, `shadowing`, `vad`, `ocr`, `screen_translate`, `learn_by_heart`, `writing`, `grammar`, `word_lookup`, `vocab_image`, `voice_command`, `understand_ai`, `dharma`, `canon`, `text`, `background_removal`) |
| `lib/knowledge/` | Knowledge MVA + six-axis models, review store, attention, grounding — **646 files** |
| `lib/services/` | Storage, sync, IPA resolution, audio library, auto-TOC, text loaders, system insets — **646 files** |
| `lib/providers/` | Player, text, vocabulary, waveform, focus state — **646 files** |
| `lib/core/` | Language catalogue (26 locales), responsive system, i18n runtime — **646 files** |
| `lib/l10n/` | 26 ARB catalogues × **656** keys + generated localisations |
| `lib/ffi/`, `lib/native/`, `native/` | UltraTimeStretch bindings and C++ sources (**protected**) · **429,302** lines hand-written C/C++ |
| `packages/` | `in4up_core`, `in4up_stt`, `in4up_ai` — plus two legacy `vipsound_*` packages excluded from analysis |
| `third_party/` | Submodules `llama.cpp` and `audio.cpp` (checked out by CI before native builds) |
| `android/ ios/ windows/ linux/ web/` | Platform shells, native CMake, flavors |
| `assets/` | Icons, CMUdict, glossary, Tipiṭaka demo DB, model drop-folders |
<<<<<<< HEAD
| `docs/` | Governance, Kanban (+ self-generated status index), **61** plans, **127** ADR files, agent skills, handovers, user guide |
| `test/`, `tool/`, `scripts/` | **638** `*_test.dart` files, i18n tooling, CI helpers, importers |
=======
| `docs/` | Governance, Kanban, **58** plans, **93** ADR files, agent skills, handovers, user guide |
| `test/`, `tool/`, `scripts/` | **519** `*_test.dart` files, i18n tooling, CI helpers, importers |
>>>>>>> d75caa90 (docs(KANBAN+README): card PERF-001 sau rebase 251e + cập nhật số liệu README)

---

## Design system

The interface is built for long, low-light study sessions: a dark canvas, one warm accent for meaning,
one cool accent for growth, and colour used as **information**, never decoration.

### Brand tokens

| Swatch | Token | Hex | Role & intent |
|---|---|---|---|
| ![](https://img.shields.io/badge/-%20-06121E?style=flat-square) | Midnight | `#06121E` | App canvas. Low luminance reduces eye fatigue and keeps the waveform the brightest object on screen. |
| ![](https://img.shields.io/badge/-%20-091A2A?style=flat-square) | Deep knowledge | `#091A2A` | Cards and sheets — a single step of elevation, so depth is felt rather than announced. |
| ![](https://img.shields.io/badge/-%20-F4C95D?style=flat-square) | Bodhi gold | `#F4C95D` | Insight, wisdom, the upward stroke of the mark. Reserved for the one action that matters most on a screen. |
| ![](https://img.shields.io/badge/-%20-53D6BD?style=flat-square) | Growth jade | `#53D6BD` | Progress, streaks, success. Paired with gold it reads as "calm growth" rather than "gamified win". |
| ![](https://img.shields.io/badge/-%20-F8F4EA?style=flat-square) | Warm ivory | `#F8F4EA` | Body text. Softer than pure white, which lowers halation on dark backgrounds during long reading. |

### Mode colours

Each studio mode owns one hue, and the same hue follows you into the app bar, the mode chip and the card —
so you always know where you are without reading a label.

| ![](https://img.shields.io/badge/-%20-6C63FF?style=flat-square) Listen `#6C63FF` | ![](https://img.shields.io/badge/-%20-B388FF?style=flat-square) Speak `#B388FF` | ![](https://img.shields.io/badge/-%20-FFB300?style=flat-square) Watch `#FFB300` | ![](https://img.shields.io/badge/-%20-2196F3?style=flat-square) Read `#2196F3` |
|---|---|---|---|
| ![](https://img.shields.io/badge/-%20-26C6DA?style=flat-square) **Write** `#26C6DA` | ![](https://img.shields.io/badge/-%20-FFB300?style=flat-square) **Understand** `#FFB300` | ![](https://img.shields.io/badge/-%20-4CAF50?style=flat-square) **Remember** `#4CAF50` | |

Phoneme colouring in Read mode uses the **Okabe-Ito** colour-blind-safe palette, and every colour cue has a
non-colour partner (icon, label, or legend) so no information is lost to colour vision deficiency.

### Layout rules

- **Five destinations maximum** in the bottom bar; secondary modes are revealed, not stacked.
- Breakpoints `compact · medium · expanded · large`, with `ResponsiveContentFrame` capping line length on
  desktop and `adaptiveGridColumns` choosing 1–5 columns for the Studio grid.
- Card heights are fixed by `mainAxisExtent` instead of aspect ratio, so large system fonts cannot cause
  `RenderFlex` overflow.
- System text scale is clamped app-wide in `MaterialApp.builder`.
- Touch targets stay at or above 44 × 32 dp; contextual menus anchor to the chip, not the list.
- Headers and banners auto-hide after a few seconds; the mode switch can be compact, auto-hiding, or replaced
  by a long-press on the tab.
- Manual QA scenarios are written down in [`docs/shell_manual_qa_checklist.md`](docs/shell_manual_qa_checklist.md).

---

## Getting started

### Prerequisites

- **Flutter 3.44.1** — the exact version pinned in all 12 workflows (Dart `>=3.0.0 <4.0.0`)
- **Android**: JDK 17 · compileSdk **36** · targetSdk **35** · minSdk 24 · NDK `28.2.13676358` · CMake
- **iOS**: Xcode with deployment target **15.5+** · **Linux**: `webkit2gtk` + CMake · **Windows**: Visual
  Studio C++ toolchain + CMake (all needed for the native engines)
- **Git submodules** — the native AI/audio engines live in `third_party/`:
  `git submodule update --init --depth 1 third_party/llama.cpp third_party/audio.cpp third_party/sea-g2p`
- Optional: a Firebase project — without it the app still runs, sync is simply disabled

### Clone & run

```bash
git clone https://github.com/Pabhassaracitto/In4Up.git
cd In4Up
flutter pub get

# Android — flavors: stable | dev | beta  (com.in4up[.dev|.beta])
flutter run --flavor stable

# Desktop
flutter run -d windows
flutter run -d linux

# iOS
flutter run -d ios
```

### Firebase (optional but recommended)

| Platform | File | Location |
|---|---|---|
| Android | `google-services.json` | `android/app/` — one file covers all three flavors |
| iOS / macOS | `GoogleService-Info.plist` | `ios/Runner/` |
| Other | generated options | `lib/firebase_options*.dart` per environment |

### Build a release APK (Android)

```bash
flutter build apk --release --flavor stable            # → build/app/outputs/flutter-apk/app-stable-release.apk
scripts/ci/android_verify_apk_signed.sh build/app/outputs/flutter-apk/*.apk   # must print "đã ký"
```

Release builds are **always signed** — an unsigned APK cannot be installed on Android
(`INSTALL_PARSE_FAILED_NO_CERTIFICATES`, shown to users as "package appears to be invalid"):

- With `android/key.properties` (copy `android/key.properties.example`, point `storeFile` at your
  keystore) → signed with your **release keystore**; users can update in place.
- Without it → signed with the **debug keystore** (installable, but each machine has a different
  key, so updating over an APK signed with another key requires uninstalling first).

Gradle prints one `[in4up-sign] …` line telling you which key was used. Never commit
`key.properties` / `*.jks` (already gitignored). CI signs with the `ANDROID_KEYSTORE_*`
secrets — see `scripts/ci/README.md`.

### Verify before you push

```bash
# The same oracle CI uses — only real errors are fatal
flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings

# Golden rule #5: no Vietnamese chrome when the locale is not vi
flutter test test/locale_chrome_no_vietnamese_test.dart

# Focused suites
flutter test test/knowledge/ test/pdf_reader/ test/cabin/
flutter test                      # everything
```

---

## Platform support

| Platform | Status | Notes |
|---|---|---|
| **Android** | ✅ primary, **shipping** | minSdk 24 · target 35 · compileSdk 36 · NDK 28.2.13676358 · Java 17 · flavors `stable`/`dev`/`beta` · native UltraTimeStretch, whisper.cpp, llama.cpp, sherpa-onnx, audio.cpp |
| **Windows** | ✅ **builds green & ships** | CMake-built native libraries, `just_audio_windows`, `webview_windows`, Whisper via FFI/CLI; the old release-zip blocker (`CI-WINDOWS-01`) is closed — the 1.22 → 1.25 releases all carry `in4up-Windows-<tag>.zip` |
| **iOS** | ✅ **builds green & ships** | deployment target 15.5, ATS allows local networking for LAN AI servers; sideload IPA published per release |
| **Linux** | ✅ **builds green** | Google sign-in and sync run through the Firebase REST fallback (ADR-0005); the old `webkit2gtk-4.1` CI blocker is gone — `in4up-Linux-<tag>.tar.gz` is published per release |
| **Web** | 🔄 limited on purpose | The web entrypoint (`lib/main_web.dart`) is deployed to GitHub Pages on every push; native FFI engines (time-stretch, Whisper, llama.cpp, sherpa, VieNeu) are unavailable by design, so the site is a light reader — not the full studio |

Builds are produced by GitHub Actions and published to [Releases](https://github.com/Pabhassaracitto/In4Up/releases);
In4Up is not distributed through app stores.

---

## Quality gates

| Gate | What it protects |
|---|---|
| `app_analyze.yml` | Full-app analyze (**errors fatal only**) + rule #5 locale test + ~40 targeted suites (knowledge, PDF, Cabin, LHB, dictionary, YouTube, Hy-MT, media, SAFE-INSET…); each step uploads its log as an artifact |
| `listen_queue_tests.yml` | 14 parallel jobs over the playback/queue matrix — the regression net for the Listen tab |
| `build.yml` | Release builds for Android, iOS and Windows, including the native llama.cpp / whisper pipeline |
| `build_final_complete.yml` | **The release gate**: Android · iOS · Linux · Windows, signed-APK verification, asset upload to the tag's release |
| `deploy-web.yml` | Compiles the web entrypoint, then force-pushes `gh-pages` (verifies `.nojekyll` + the loader was replaced) |
| Knowledge suite | `test/knowledge/` (**26** files) — schema, merge/split, SM-2 equivalence grid, compaction, lifecycle, six-axis scorers, grounding |
| PDF suite | `test/pdf_reader/` (**21** files) — geometry, file identity, open preflight, outline, search, shortcuts, i18n coverage |
| Media suite | `test/media_tools/` (**12** files) — command builder, probe, progress, naming, cancel, diagnostics |
| i18n ratchet | ADR-0002 tier floors in `tool/lang_rollout_report.py`; **T2 (hi/zh/zh_TW/si) must stay at 100 %**, T3 floors may only rise |
| Agent skill | [`docs/skills/ci-red-debugging/SKILL.md`](docs/skills/ci-red-debugging/SKILL.md) — how to diagnose a red run without log access |

> ⚠️ `test/workspace_shell_integration_test.dart` is deliberately **not** in CI: it hangs > 8 minutes on a
> runner. Run it by hand before touching shell navigation. The order contract itself is pinned by the pure
> `test/shell_content_order_test.dart` gate instead.

---

## Roadmap

<<<<<<< HEAD
Tracked live on the Kanban board (**124** cards in flight, **69** proposed, **105** waiting on device acceptance). The shape of the queue today:
=======
Tracked live on the Kanban board (**113** cards in flight, **21** proposed). The shape of the queue today:
>>>>>>> d75caa90 (docs(KANBAN+README): card PERF-001 sau rebase 251e + cập nhật số liệu README)

**Now (in flight, code often already green — waiting on device acceptance or owner review)**

- `VOCAB-MASTERY-001` — merge the six-axis knowledge layer while keeping the Venn view safe (ADR-0025).
- `READ-UI-121` — Read tab: restore the five legacy buttons, auto-scroll to the spoken line, ABC→IPA (ADR-0024).
- `PLAN-039` / `KARAOKE-001` — Listen-tab session queue and the two karaoke modes.
- `CONCEPT-001`, `WORDLIST-TTS-001`, `WORDLIST-AI-IMPORT-001`, `IMG-WEB-002`, `LOTTIE-LIB-001` — the PLAN-043
  vocabulary cluster (multilingual concepts, word+nghĩa playback, bulk AI import, Pixabay search, offline
  animation library).
- `DHRM-001` — Dhamma talks from Drive: catalogue by teacher/course, resume by content identity.
- `TTS-EDGE-ROUTE-001` — Edge voice selection must survive every connectivity state on Windows.

**Next (accepted plans, not started)**

- `DHRM-002 → 004` — durable Drive audio, then "golden quote" capture and per-segment transcription.
- `READ-GRAM-001` / PLAN-031 — phrase and sentence structure beside part-of-speech and CEFR.
- `I18N-001` — clear the backlog of unclassified UI literals and raise T3 locale coverage.
- Real speaker-encoder support for VieNeu cloning (today the embedding is a placeholder).

**Deliberately out of scope** (reopen only with a new ADR): embeddings, vector databases, automatic LLM
summarisation pipelines, GGUF fine-tuning, and a full knowledge-graph UI.

---

## How these numbers are produced

Every figure in this README is reproducible from a clean clone — no estimates, no marketing rounding:

```bash
grep '^version:' pubspec.yaml                                   # app version + build number
ls lib/l10n/app_*.arb | wc -l                                   # UI locales
python3 -c "import json;d=json.load(open('lib/l10n/app_en.arb'));print(len([k for k in d if not k.startswith('@')]))"
find lib -name '*.dart' | wc -l                                 # Dart files in lib/
find lib -name '*.dart' -exec cat {} + | wc -l                   # lines in lib/
find test -name '*_test.dart' | wc -l                           # test files
ls -d lib/features/*/ | wc -l                                   # domain modules
ls docs/adr/ | grep -c '^[0-9]'                                 # ADRs
grep -cE '^### PLAN-|^\| PLAN-' docs/project/PLAN.md             # accepted plans
find native packages/*/native -name '*.cpp' -o -name '*.h' \
  | grep -vE 'llama\.cpp|audio\.cpp' | xargs wc -l              # hand-written C/C++
gh release view --json tagName,assets                           # what actually shipped
```

Release evidence (job-by-job results) is always the linked GitHub Actions run, not a claim in prose.
The Kanban board remains the only source of truth for **status**; this file only mirrors **measurements**.

---

## How this project is run

This repository is worked on by the owner **and** by AI agents, so the process is written down rather than
remembered. Read these before changing anything:

| Document | Purpose |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Entry point for any agent: skills to load, architecture docs, golden rules, CI lore |
| [`docs/GOVERNANCE.md`](docs/GOVERNANCE.md) | The constitution: how status is recorded, how history is appended, who may cancel work |
| [`docs/project/KANBAN.md`](docs/project/KANBAN.md) | The single source of truth for status — status-only edits, append-only history, nothing is deleted |
| [`docs/project/PLAN.md`](docs/project/PLAN.md) | Milestones, acceptance tests, and the intake point for new plans from the owner |
| [`docs/adr/`](docs/adr) | Architecture Decision Records — every structural decision, with its postmortem |
| [`docs/skills/`](docs/skills) | Reusable agent skills, starting with CI red-run debugging |
| [`docs/Bangiao/`](docs/Bangiao) | Handover briefs per subsystem (Sherpa, dictionary, Tipiṭaka, video, images) |
| [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) / [`vi`](docs/USER_GUIDE.vi.md) | User walkthrough: offline models, Server/API, MDX, Tipiṭaka, media, PDF/OCR/TTS/IPA |
| [`docs/manual_qa_I4U18_DOCS_001.md`](docs/manual_qa_I4U18_DOCS_001.md) | On-device cross-lane acceptance checklist for the owner |

### Golden rules

1. **Do not touch** `lib/ffi/` or the UltraTimeStretch C++ core — real-time audio is a protected area.
2. **Do not merge** the three SM-2 skill scores (Understand / Listen / Read) into one number — the split is intentional.
3. **Never break reopening a source** at its exact position (PDF page + rect, web url + scroll, audio timestamp).
4. **Architectural changes need an ADR** and a code review — not a committee of AI opinions.
5. **Locale ≠ Vietnamese ⇒ no Vietnamese chrome.** Missing translations fall back to English, never to `vi`.
   User content — text, lyrics, notes, AI output, transcripts — is never translated by this rule.

### Contributing

Contributions are welcome for personal, educational and non-commercial purposes. Please open an issue to
discuss substantial changes first, keep commits small, and update the Kanban card in the same pull request
as the code it describes.

---

## License & credits

Released under the **Source-Available License (Non-Commercial)** — see [`LICENSE`](LICENSE).
You may use, copy and modify the source for personal, educational and non-commercial research.
Commercial use requires prior written permission from the author.

Standing on the shoulders of: [whisper.cpp](https://github.com/ggerganov/whisper.cpp) ·
[sherpa-onnx (k2-fsa)](https://github.com/k2-fsa/sherpa-onnx) · [Piper voices](https://github.com/rhasspy/piper-voices) ·
[llama.cpp](https://github.com/ggerganov/llama.cpp) · [pdfrx / PDFium](https://github.com/espresso3389/pdfrx) ·
[CMUdict](http://www.speech.cs.cmu.edu/cgi-bin/cmudict) · the Okabe-Ito accessible colour palette ·
OpenTipitaka / Pa-Auk canon data · and the Flutter ecosystem.

> Please respect copyright when importing external content such as YouTube audio or published books.

<div align="center">

**In4Up** — *go in, to rise up.*

</div>
