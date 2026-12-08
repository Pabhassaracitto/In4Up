# ADR-0097 — Around-me photo vocabulary collection, basic manual flow

Date: 2026-12-03. Status: implemented; CI/review/device acceptance pending.
Owner explicitly requested the basic collection flow now and deferred online /
offline model recognition to a later phase.

## Decision

- Add an accessible Home entry: Collect around me → camera/gallery → preview →
  manual word, meaning, language code and encounter note/example → explicit save.
  No existing word is needed to start. Camera button is limited to Android/iOS;
  desktop uses gallery. Picker cancellation leaves the previous draft untouched.
- This is **manual naming**, not object detection or OCR. No camera stream,
  recognition API/model, automatic translation, background removal, GPS request
  or new dependency. Keep scene/background cues; advanced crop/object selection,
  cutout variants and recognition are future work. Existing image editors remain.
- Reuse camera/gallery bytes and app-managed vocabulary photo storage. Validate
  compressed input ≤12 MiB and decoded dimensions ≤24 million pixels; decode one
  still frame, bake orientation, resize long edge ≤1024 and rebuild fresh RGB
  pixels before JPEG encoding. EXIF/GPS metadata is not copied. Gallery originals
  are never modified. Decode/normalize runs in a worker isolate on native.
- Required manual meaning plus 2–120-character word, bounded note and 2–4-letter
  language code. Preview and editable fields are the review surface; a duplicate
  requires an additional confirmation. No model-generated names or fake confidence.
- Exact, language-scoped duplicate matching, never an alias/stem guess. Ambiguous
  same-language exact entries require managing the existing WordList first.
  A unique existing word keeps its meaning, notes, scores and occupied media;
  add only a free image slot and a manual encounter context. Two occupied image
  slots block collection without side effects, rather than silently replacing one.
- Recheck duplicate ID/media slots after photo storage and before synchronous
  provider mutation. One save at a time; disposal/epoch guards reject late results.
  Image-store failure creates no word and leaves the editable draft for retry.
- Uses existing provider canonical save path to avoid writing through confirmed
  spelling aliases or cross-language homographs. Existing provider IPA enrichment
  and user-enabled sync policies are unchanged; no blanket "all app IO offline"
  claim. Photos are not uploaded to recognition services by this feature.
- Encounter note is stored as manual VocabContext, not an invented OCR-image or
  PDF locator. Photo is available through normal vocabulary media slots. No new
  schema, rating, automatic SRS grade, collection database or original-file path.
- Success means provider acceptance and visible media attachment, NOT a new
  durability/cloud transaction guarantee. Existing content-addressed photo store
  may retain a reusable unreferenced image if cancellation occurs after storage;
  never delete by hash on rollback because another word may reference that image.
  Drafts before Save live in memory only; leaving discards them. OS camera temp
  files follow the existing image-picker lifecycle, not an app gallery deletion.
- All new chrome has en/hi/zh/zh_TW/si/my/th/ja plus reviewed English source.
  Existing Material/theme tokens, scrollable form and SafeArea are reused.

## Verification and acceptance

New host tests: photo validation/resize/metadata stripping, invalid drafts,
duplicate approval, full/ambiguous slots, cancellation during storage, concurrent
creation/media change, double submit, store failure/retry, exact language matching,
provider source/media preservation and locale chrome. Widget tests: capture
cancellation, required fields, explicit save, duplicate dismissal, error retry
state and late picker completion after leaving. Added to existing VOCAB-MEDIA CI
step; no existing tests or checks removed. No local Flutter SDK; WASM syntax and
Python guards are not native plugin/device proof.

Required device QA: Android/iOS camera permission denial, cancel/retry, rotation,
HEIC/unsupported format, gallery large/corrupt input, process/lifecycle interruption,
small-screen keyboard/back, duplicate slot handling and actual vocabulary review
showing the captured photo offline. Review and full CI remain open at creation.
Advanced model recognition, real-time camera scanning, multiple-object selection,
automatic examples/translation and background-removed alternate photos are
explicit follow-ups, not advertised as implemented. No release/version bump.
