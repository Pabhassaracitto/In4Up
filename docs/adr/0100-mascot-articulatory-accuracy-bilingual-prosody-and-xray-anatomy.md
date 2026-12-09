# ADR-0100 — Mascot Articulatory Accuracy, Bilingual Prosody & Anatomical X-Ray (Amending 0041 D7 / 0065–0068 / 0092 / 0093 within 0099)

- **Date:** 2026-12-09
- **Status:** proposed — implemented on `arena/ec1978f1-in4up` for gate review & device QA
- **Branch / report:** `arena/ec1978f1-in4up` · `design/lipsync/KHAO_SAT_KHOP_MIENG_2026-12-09.md` · `docs/project/card_updates/MASCOT-LIPSYNC-001-gemini-audit-2026-12-09.md`
- **Amends / refines:** ADR-0041 D7 (keeps *no new heavy dependency*), ADR-0065 & ADR-0066 (additive `i4u.viseme.v1` fields + phoneme-conditioned rig), ADR-0067 (anatomical sagittal renderer), ADR-0068 (keeps parent gate, 3 switches, zero-occlusion dock), ADR-0092 (prosody, labels, blink & settle), ADR-0093 (commissure spline, upper-lip volume, channel-asymmetric coarticulation), ADR-0095 (`TtsService.speechTextFor` single speech-text choke point).
- **Stays inside:** ADR-0099 D1/D2/D6 (2D default, 0 bundled 3D, 0 new runtime package, Rive/3D renderer remain un-locked).

## Context

Two independent Gemini video reviews of the white-shirt headset male character
(`mittaBodhiBoy`, `design/mascot/v3_ao_trang_DANG_DUNG.webp`, asset
`assets/icons/mascot_bodhi_boy_headset.webp`) exposed defects shared by all six
`MascotSkin` portraits:

1. **Wrong labels & word anchors** (`have [DD]`, `tạo [PP]`, `worklist [CH]`,
   `In4Up [SIL]`):
   - `SaraLiveStageSheet` / `SaraLipSyncStage` resolve the active phoneme via
     `phonemes.indexWhere((p) => p.viseme == ev.viseme)` — always the *first*
     matching viseme in the whole text (`sil` → index 0).
   - `TieredTimingEngine.buildNaturalProsody` records `wordStartMs/wordEndMs`
     **before** `Coarticulator.apply` borrows up to 60 ms per `PP/FF/TH`, so
     `ProsodicWordAnchor`s drift from the emitted events.
   - `TtsLipSyncCoordinator._mapPhonemes` chooses **one** mapper for the whole
     utterance. In `vi-VN` utterances `worklist` / `In4Up` go through
     `ViSyllablePhonemeMapper`; in `en-US`, `PhonemeAnalyzer.getPhonemes`
     strips `RegExp(r'[^\w]')` (ASCII-only `\w`), deleting Vietnamese vowels
     (`bài→bi`, `một→mt`, `tạo→to`, `dụng→dng`) before English G2P, and unknown
     IPA falls back to `sil` mid-word.
   - Brand `In4Up` has no pronunciation expansion for TTS or visemes; engines
     read the mixed letter/digit token literally (reviewed as `"IN4UV"`).
2. **Merged articulatory targets**:
   - `kVisemeRigTable` is intentionally coarse (15 IDs), but `ArticulatoryMeta`
     (`ipa`, `vowelLength`, `tonguePlace`, `aspirated`) is never consumed by
     rig generation: `/æ, ɛ, ə, e, eɪ, h/` all render `E (J=.55,S=.50)`;
     `/i/ vs /ɪ/`, `/u/ vs /ʊ/`, `/ɑ/ vs /ʌ/` collapse; diphthongs
     `aɪ/aʊ/eɪ/oʊ/ɔɪ` are static single targets; CMU stress `ˈ/ˌ` is discarded.
   - Vietnamese: `d` mapped `[d]` instead of Northern `[z]` (while `gi→[z]`),
     `nh` onset mapped `[ŋ]` (velar) instead of `[ɲ]` (palatal), `-ch/-nh` carry
     velar meta `[k]/[ŋ]` instead of `[c]/[ɲ]`, `kh` modeled as aspirated stop
     `kʰ` instead of fricative `x`, `ư` gets `ih` (`S=.85`) like palatal `i`,
     short `ă/â` equal long `a/ơ`, and only `nucleus[0]` is used (`iê/uô/ươ`
     and `-i/-u` offglides dropped).
   - Front view paints a large pink oval whenever `tongueTip > .32`, so
     `DD/nn/SS/RR/CH` look alike; sibilant vs postalveolar vs labiodental cues
     are weak.
3. **Jerky motion & thrashing**:
   - `coarticulateTimelineRig` blends toward `0.5*(prev+curr)` over a fixed
     fraction (`0.34`, or `0.22` for `PP/FF`) on all 7 channels uniformly:
     vowels next to `sil` lose ~half opening at edges, closures get smeared,
     and jaw/lips/tongue move in lockstep.
   - `Coarticulator.apply` may shrink a neighbor vowel or pause to **1 ms**.
   - `LipSyncClock.attachPositionStream(enableSubFrameInterpolation: true)`
     starts a `Stopwatch` but **no sub-frame timer**: `SaraLiveStageSheet` X-Ray
     has no ticker and rebuilds only on event-change `notifyListeners()`, so it
     steps every ~200–300 ms; manual scrub uses unrefined `rigForViseme`.
   - `updateTimeline` swaps duration without preserving progress ratio; pause
     snaps `_currentEvent = sil`.
   - `_SaraLiveStageBody._speakSample(0.65)` restores `prevSpeed` in `finally`
     immediately after `TtsService.speak()` returns — but for `just_audio`,
     `speak()` returns when playback *starts*, not when it finishes, changing
     audio speed mid-utterance while the lip clock still runs at `0.65×`.
4. **Expression, end-freeze & mesh artifacts**:
   - Stop immediately resets `_displayRig = sil` / `_displayPose = rest` (no
     settle ease), then stays completely frozen (no post-speech blink/breath).
   - Blink uses a fixed 3,600 ms cycle anchored at `elapsed = 0` on every ticker
     start; mesh row 2 adds `+0.004*blink` (pulls eyebrows *down* while
     blinking) with asymmetric `1.08/0.92`; speaking `browLift` is always
     `≥0.22 + 0.58*jawOpen`, unmotivated by prosodic stress.
   - Whole-canvas rotate/scale up to ~3.8° / ~2.3% resamples headset & eye
     edges; eye boxes are ~20–25% larger than the palpebral fissure (Mitta eye
     landmarks were ±0.03 estimates).
   - `mouthAperturePath` starts at `mid(upper[0], upper[1])` and ends with
     `lineTo(lower[0]); close()`, cutting a chord across the left commissure
     while rounding the right; `_buildExpandedAperturePath` is a `lineTo`
     polygon; upper-lip rows 7/8 follow `0.25/0.65` of seam lift (handoff D).
5. **X-Ray lacks teachable anatomy**: `_paintSagittal` draws two horizontal
   jade lines, two ivory `RRect` blocks on the right, and a flat quadratic
   tongue ribbon inside `size*0.10` padding — no lips, incisor crowns, gingiva /
   alveolar ridge, hard vs soft palate (velum/uvula), pharynx, nasal port, or
   contact-point differentiation.

## Decision

### D1 — Backward-compatible `i4u.viseme.v1` extension (no schema fork)

Keep `schema = 'i4u.viseme.v1'`, all 15 `VisemeId` JSON values, all interval
invariants, and all `kVisemeRigTable` constants locked by V6 §5.2 tests. Add
only **optional** fields (omitted from JSON when default/null so old sidecars
round-trip byte-for-byte):

- `VisemeEvent.phonemeIndex` (`int?`): index into `ProsodicTimelineResult.phonemes`.
- `VisemeEvent.wordIndex` (`int?`): index into `ProsodicTimelineResult.wordAnchors`.
- `VisemeEvent.stress` (`ProsodicStress { none, unstressed, secondary, primary }`,
  default `none`).
- `ArticulatoryMeta.voiced` (`bool?`), `ArticulatoryMeta.labialized` (`bool`,
  default `false`), `ArticulatoryMeta.glide` (`bool`, default `false`),
  `ArticulatoryMeta.stress` (`ProsodicStress`, default `none`).

Readers that do not know the new keys continue to parse v1 unchanged.

### D2 — Canonical brand & bilingual per-word mapping (`SpeechBrandLexicon` + `BilingualLipSyncMapper`)

1. **Brand `In4Up` never spoken as `"IN4UV"`**:
   - Pure-Dart `SpeechBrandLexicon` recognizes case-insensitive `In4Up`
     (plus `in-4-up` / `in 4 up` and STT brand misrecognition `in4uv`) and
     expands **only the speech copy**, never displayed source text:
     - English voice/context → `In four Up` (`/ˈɪn fɔːr ˈʌp/`).
     - Vietnamese voice/context → `In bốn áp`.
     - `worklist` → `work list` for TTS/G2P when compound is absent from CMU.
   - Applied inside `TtsService.speechTextFor` after `speechTextForTts` cleaning
     so direct read, prefetch, «Tạo bản đọc», export, and cache keys stay
     consistent (ADR-0095 single choke point). `TtsService` passes both the
     expanded `spokenText` (for timing) and the unexpanded display text (for
     word labels) to `TtsLipSyncCoordinator`, so UI still labels `In4Up`.
   - `MascotVoiceWiring` normalizes recognized brand `in4uv` → `In4Up` on
     finalized voice turns before intent/prompt handling.
2. **Per-word EN/VI routing**: `BilingualLipSyncMapper` classifies each token
   independently (VI-specific letters/tone vowels or valid VI orthographic
   syllable not in English lexicon → VI; English lexicon/CMU/ASCII loanword
   → EN; ambiguous ASCII → clause/utterance dominant language). Language-switch
   clause boundaries insert a natural pause (`sil`) rather than mangling tokens.
3. **English phonetic refinement**:
   - Preserve `PhonemeAnalyzer` CMU-first behavior and existing G2P tests
     (`think`, `thank`, `see`, `say`), but add a small built-in core lexicon for
     high-frequency/audit words when CMU is not yet initialized (`have`, `of`,
     `point`, `view`, `cause`, `suffering`, `creator`, `this`, `god`, `will`,
     `be`, `you`, `not`, `four`, `up`, `in`, `work`, `list`, …).
   - Carry CMU `ˈ/ˌ` stress into `PhonemeViseme.stress`.
   - Expand diphthongs at the **word-mapping** layer into head + offglide
     (`aɪ→a+ɪ`, `aʊ→a+ʊ`, `eɪ→e+ɪ`, `oʊ→o+ʊ`, `ɔɪ→ɔ+ɪ`) with `glide: true` on
     the target; `phonemeVisemeForIpa` single-symbol contract stays unchanged.
   - Never emit mid-word `sil` for an unrecognized ASCII letter/IPA; fall back
     to a neutral vowel/consonant target instead of silence flaps.

### D3 — Vietnamese orthographic phonetics (Northern standard, V6 Q9 compatible)

- Keep `mapSyllable` default V6 Q9 viseme sequence (locked tests: `thanh`,
  `tiếng`, `nghiêng`, `-p/-m→PP`, `-ng/-nh/-ch→kk`, 12 base nuclei) while fixing
  `ArticulatoryMeta` and adding `expandGlides: true` used by `mapText`:
  - Onsets: `d→[z]` (`SS`), `đ→[ɗ]` (`DD`), `nh→[ɲ]` (`nn` + palatal meta),
    `kh→[x]` (velar fricative, not aspirated stop), `s→[ʂ]` (retroflex) vs
    `x→[s]` (alveolar), `ch/tr→[tɕ]` (palatal/postalveolar affricate).
  - Codas: `-ch→[c]` and `-nh→[ɲ]` keep viseme `kk` (V6 Q9) but carry
    `TonguePlace.palatal`; `-ng/-c` after rounded nuclei `u/ô/o` carry
    `labialized: true` (`[ŋ͡m]/[k͡p]` lip rounding).
  - Nuclei meta: `a [aː]` long vs `ă [a]` short; `ơ [ɤː]` long unrounded vs
    `â [ɤ̆]` short; `e [ɛ]` vs `ê [e]`; `o [ɔ]` vs `ô [o]`; `u [u]`; `ư [ɯ]`
    high-back unrounded (`lipRound = 0`, lower spread than `i`); `i/y [i]`.
  - With `expandGlides: true`: `iê/yê→i+ê`, `uô→u+ô`, `ươ→ư+ơ`, `ia/ua/ưa`,
    `-i/-y` offglides (`ai, ay, ây, oi, ôi, ơi, ui, ưi, …`), `-u/-o` offglides
    (`ao, au, âu, eo, êu, iu, ưu, …`), and `[w]` onglide in `oa/oă/oe/oai/…`
    (non-`qu` onsets) become compact two-part trajectories.

### D4 — Phoneme-conditioned rig & channel-asymmetric C¹ coarticulation

- New pure function `refineRigForPhoneme(base, meta)` disambiguates within each
  viseme without mutating `kVisemeRigTable`:
  - EN: `/æ/` wide-low front (`J≈.78,S≈.42`) vs `/ɛ/` (`J≈.55,S≈.45`) vs `/ə/`
    relaxed schwa (`J≈.30,S≈.12`) vs `/e/` (`J≈.42`); `/i/` (`J≈.18,S≈.88`) vs
    `/ɪ/` (`J≈.28,S≈.62`); `/u/` (`J≈.16,R=1`) vs `/ʊ/` (`J≈.28,R≈.72`);
    `/ɑ/` low-back unrounded vs `/ʌ/` central mid-open (`J≈.55`); `/ɔ/` open-rounded
    vs `/o/` closer-rounded; `/ɝ, ɚ/` rhotic mid vowel (no palate contact);
    `/h/` low-dominance aspiration; `/w, j/` short labial/palatal approximants.
  - VI: short `ă/â` smaller jaw & shorter weight than `a/ơ`; `ư [ɯ]` unrounded
    high-back (`R=0, S≈.25, K≈.55`); `ê [e]` closer than `e [ɛ]`; `ô [o]`
    closer/more rounded than `o [ɔ]`; `[ɲ]/[c]` palatal blade raise; `[x]` velar
    narrow fricative gap; labialized velar codas add `lipRound`.
- `coarticulateTimelineRig` uses per-event refined rigs and **time-based (ms),
  channel-specific dominance windows**:
  - `lipPress` (`PP`) & `lipBite` (`FF`) fast attack (~24–32 ms) with protected
    full-closure plateau; `TH` protects interdental tip target.
  - Jaw follows vowel prominence with slower release (~60–95 ms into pauses /
    end-of-utterance) and anticipatory rounding (~45–65 ms before `ou/oh/w/CH`);
    `sil` has low jaw dominance except in true pauses ≥90 ms, so vowels are not
    uniformly halved at boundaries.
  - Curves remain C¹ (smoothstep/Hermite) and keep existing `sara_portrait_mesh_test`
    invariants (`aa` mid > 0.80, `pp` mid sealed, `ou` mid round > 0.85,
    boundary step < 0.08, acoustic-energy gating on PCM).
- `Coarticulator.apply` preserves `phonemeIndex/wordIndex/stress`, never borrows
  a vowel below 45 ms or a pause below 80 ms, and merges adjacent identical
  non-silence events produced by sub-frame time-warp instead of leaving 1 ms
  spikes.

### D5 — Prosody, exact anchors & drift-free clock (incl. `0.65×`)

- `buildNaturalProsody`:
  - Uses `BilingualLipSyncMapper` when `mapWord` is not overridden, distinguishes
    function words (shorter, lower weight) from stressed content/focus words
    (`primary` stress, contrastive `not`, brand `In4Up`, clause content peaks),
    applies short/long vowel & glide weights here (leaving A1 `kDurationWeights`
    compatible with Golden-40 synthetic eval), and inserts clause /
    language-switch pauses (comma ~150 ms, semicolon/dash ~190 ms,
    sentence/newline ~250 ms, EN↔VI switch bonus ~70 ms).
  - Computes `ProsodicWordAnchor`s **after** scaling and `Coarticulator.apply`
    from final event spans; `currentWord` clears during inter-clause `sil`.
- `VisemeTimeline.eventIndexAt` (binary search) + `TtsLipSyncCoordinator.currentPhonemeIndex`
  drive every label/scrubber — `indexWhere` first-match lookup is removed.
- `LipSyncClock`:
  - Runs a real 16–33 ms sub-frame timer while `enableSubFrameInterpolation` is
    on so coordinator/X-Ray advance smoothly between ~200 ms hardware ticks.
  - Small hardware corrections (`≤48 ms`) are absorbed via rate/offset easing
    rather than backward mouth snaps; seeks >120 ms snap immediately.
  - `updateTimeline` preserves fractional progress when `durationStream` reveals
    the real MP3 duration; pause freezes the current rig (stages may relax
    gently) instead of snapping event identity to `sil`.
- `SaraLiveStageSheet` slow/normal playback restores previous TTS speed only
  after `TtsService.awaitLineFinished()` (guarded by a local request generation
  so stop/replay/dispose never restores over a newer utterance).

### D6 — Front mesh, commissure spline, friendly eyes & settle/idle life

- `mouthAperturePath` & `_buildExpandedAperturePath`: symmetric corner-anchored
  closed quadratic spline through both commissures (`upper.first` → `upper.last`
  → `lower.last` → `lower.first`), no chord across either corner; padding fades
  to 0 at commissures.
- Upper-lip volume (handoff D): philtrum row 7 follows ~0.18 and vermilion row 8
  ~0.72 of seam motion with perioral falloff; `lipRound` concentrates horizontal
  pinch on rows 8–11 near the mouth center; `lipBite` tucks lower vermilion
  toward upper incisors without dragging cheeks or headset mic.
- Front oral interior by manner/place:
  - `SS` near-closed incisor slit + spread corners (no big pink oval);
  - `CH` protruded/rounded lips + postalveolar aperture;
  - `DD/nn` tongue tip mostly hidden behind upper incisors;
  - `TH` tip visible between incisors;
  - `FF` upper incisors on lower vermilion;
  - `OH/OU` rounded/protruded opening (not a curved smile);
  - `AA` wide vertical jaw drop with low tongue floor.
- Eyes/brows:
  - Remove eyebrow pull-down on blink; reduce brow asymmetry to ≤2%.
  - Speaking brow lift = low friendly baseline + prosodic stress / rounding,
    not `0.22 + 0.58*jawOpen` on every syllable; remove blink-induced squint
    outside actual blinks; tighten eye boxes to measured palpebral fissures.
  - Reduce whole-canvas tilt (≤0.024 rad) and scale (≤1.010) to avoid headset /
    eye resampling blur; keep expression primarily in the mesh.
- Settle & idle:
  - On stop, stages/avatar ease rig → `sil` and pose → `rest` (~160–240 ms),
    then stop the Ticker (**0 active Ticker at idle**, `pumpAndSettle` safe).
  - On large surfaces (`size >= 76 dp`, not the 44 dp inline dock), sparse
    one-shot `Timer`s (deterministic per-skin phase, ~3.6–6.0 s) trigger a brief
    ~170 ms blink + subtle breath via the existing ticker and then stop it
    again; timers are cancelled on hide/dispose/`TickerMode` off. No perpetual
    idle ticker is introduced.
  - During active speech, blink timing uses a continuous per-skin phase offset
    (not resetting to blink at ~1.45 s after every activation); default pure
    `SaraExpressivePose.sample` keeps deterministic test behavior.

### D7 — Anatomical mid-sagittal X-Ray (`SaraArticulatoryPainter` + optional `ArticulatoryMeta`)

Replace the two lines + two blocks with a parametric mid-sagittal oral cavity
(facing right), using only existing painter anatomical palette / `AppColors`
(0 new UI tokens, 0 new chrome strings — IPA/place symbols live outside the
painter):

- Maxilla & vaulted **hard palate**, distinct **alveolar ridge + gingiva**
  immediately behind **upper central/lateral incisors** (crown + root).
- **Soft palate / velum + uvula** and nasal port (slightly lowered velum / closed
  nasal port for oral stops & vowels; relaxed/open port cue for `m/n/ŋ/ɲ`).
- Posterior **pharyngeal wall** & shaded oral cavity depth.
- **Mandible + lower incisors + gingiva + chin** hinged at TMJ: rotates/translates
  down-back with `jawOpen`.
- **Upper & lower lips (vermilion)**: part with jaw, seal & compress with
  `lipPress`, protrude/narrow with `lipRound`, and lower lip tucks under upper
  incisors with `lipBite`.
- **Volumetric shaded tongue** (root, dorsum, blade, apex) driven by refined
  `(tongueTip, tongueBack, jawOpen)` + `TonguePlace`:
  - `interdental`: apex between upper & lower incisors (`θ/ð`).
  - `alveolar`: apex at alveolar ridge behind upper incisors (`t/d/n/l/tʰ/ɗ`);
    narrow grooved channel for `s/z`.
  - `palatal`: blade raised toward post-alveolar/hard-palate vault
    (`ʃ/ʒ/tʃ/dʒ`, VI `ch/tr/nh/-ch/-nh`).
  - `retroflex`: apex curled up/back without contact (`r/ɝ/ɚ`, VI `s`).
  - `velar`: dorsum seals velum (`k/ɡ/ŋ`) or narrows (`x`), with lip rounding
    when `labialized`.
  - Vowels: continuous front/low/back height & advancement (no steep-slope ↔
    tiny-curve flip).
- Soft jade/gold constriction highlight at the active contact/narrowing site;
  reduced view padding so anatomy is legible at 108–148 dp and `textScale 2.0`.

### D8 — Tutor prompt & verification gates

- `mascot_prompts.dart`: keep brand spelling `In4Up`, separate quoted English
  sentences/terms from Vietnamese explanation with clear clause punctuation,
  avoid unpronounceable letter+digit mashups — improves TTS clause pausing
  without changing action protocol or snapshot-invariant action IDs.
- Regression tests cover: brand & mixed `worklist`/`tổng quát`/`In4Up`, audit EN
  sentence viseme order & stress, post-coarticulation word anchors, exact active
  phoneme index, VI onsets/codas/vowel length/glides, channel co-articulation
  smoothness & hold floors, sub-frame clock & `updateTimeline` ratio, `0.65×`
  restore timing, commissure symmetry across all 6 skins, eyebrow-vs-blink
  decoupling, X-Ray sub-frame interpolation & settle-to-zero-ticker, and 15
  visemes × all `TonguePlace` paint smoke tests.
- Sandbox has no Flutter/Dart SDK: CI `App Analyze` (`flutter test test/mascot/`)
  is the compile/test oracle. `README.md` / `README.vi.md` / `KANBAN.md` / ARBs /
  `generated_*` remain gate-owned; stat deltas & card notes are handed to gate
  `251e` via `docs/handoff/` + PR body.

## Consequences

- **Positive:** Distinct rounding vs open vs spread vs bilabial vs labiodental
  vs sibilant shapes across all 6 skins; accurate word/viseme labels; `In4Up`
  pronounced correctly in EN & VI; smooth C¹ phrase-level motion on both front
  and X-Ray; teachable tongue–teeth–ridge–palate contact; no end-of-speech
  freeze; `0.65×` stays synchronized; **0 bytes** new assets/deps and **0**
  perpetual idle tickers.
- **Trade-offs:** Optional JSON fields add a few bytes per event when present;
  built-in EN core lexicon is a fallback only (CMU remains authoritative when
  initialized); Northern VI is the single dialect model (`d/gi→[z]`, `ch/tr`
  merged, `r` kept distinct as `[r]/retroflex` for spelling pedagogy) — Southern
  dialect selection is out of scope until a user dialect setting exists.
- **Out of scope / unchanged:** `lib/ffi/` (`UltraTimeStretch`), SM-2 skills,
  Evidence reopen positions, GOP scoring boundary (ADR-0047 / 0066), Rive
  adoption (ADR-0099 D4), bundled or locked 3D renderer (ADR-0099 D2/D5).
