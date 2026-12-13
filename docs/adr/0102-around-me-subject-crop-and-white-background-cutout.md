# ADR-0102 — Around Me: crop thủ công và tách nền PNG alpha

- **Status:** Proposed — implementation and CI pending on this branch; device QA remains open
- **Date:** 2026-12-13
- **Task:** `VOCAB-CUTOUT-FIX-002` (THƯ-20; handoff of the unfinished THƯ-15 delta)
- **Related:** ADR-0097 (manual photo collection), ADR-0098 (optional recognition and upload consent)

## Context

Around Me already normalizes a picked photo, lets the user enter vocabulary by
hand, and keeps API recognition behind explicit confirmation. THƯ-15 started a
crop-and-cutout change but its open PR has known coordinate, concurrency, input
bound and fallback-test defects. THƯ-20 transfers that work without merging the
old PR wholesale.

The feature must let the user choose a region before segmentation, compare the
source and result, retain the source, and keep image processing separate from
network recognition. The UI must say whether the saved cutout is a white-flattened
image or a transparent image.

## Decisions proposed for review

1. **Crop is manual, not object detection.** A drag in the `BoxFit.contain`
   viewport is mapped through the actual displayed image rectangle, including
   horizontal or vertical letterboxing, to normalized source pixels. The drag
   is clipped to image bounds, and an empty/small/invalid region is rejected.
   No model is claimed to identify the main object.

2. **Normalize and bound before allocating decoded pixels.** Picked photos use
   `prepareAroundMePhoto`: compressed input ≤12 MiB, header dimensions ≤24 MP,
   EXIF orientation baked, metadata stripped, and longest edge ≤1024 px. Crop
   and cutout helpers repeat byte/header pixel checks before full decode. Crop
   runs through `compute`, returns a bounded JPEG, and never mutates the gallery
   source. An invalid crop leaves the current draft untouched.

3. **Reuse the existing on-device removal service, only after crop.** The
   removal action stays disabled until the user applies a crop (the accessible
   “Use entire photo” action is an explicit full-image crop). Around Me calls
   `BackgroundRemovalService`; it does not add a model or send an image to an
   API. Recognition remains a separate action with its existing upload
   confirmation. If the platform/plugin/model cannot produce a valid alpha PNG,
   the original/previous valid result remains available, an error is shown, and
   the user can retry.

4. **Store PNG alpha; use white only for preview.** The selected cutout is saved
   as a PNG with its alpha channel intact. The preview places that PNG on exact
   `#FFFFFF`; white is not composited into the stored bytes. The user can select
   the untouched source or the processed output (crop-only or cutout) for Save.
   Undo returns to the untouched source and clears only the current in-memory
   crop/cutout; it never deletes or overwrites an already stored image.

5. **One active operation per draft.** Picking, crop application, removal,
   recognition and Save share one busy lock. The UI disables competing actions
   while an operation is active. Epoch checks reject late results after leaving
   the screen; a failed or canceled operation does not strand the busy state.

## Consequences

- Users explicitly choose the crop and explicitly choose which image to save.
- Segmentation output remains reusable on transparent-capable backgrounds; the
  white preview keeps the subject legible in this screen.
- Unsupported-platform behavior is a recoverable fallback, not a promise that
  segmentation works on every device.
- Widget/unit tests can verify image geometry, output pixels, alpha preservation,
  fallback, and operation locking. Hair edges, tiny objects, and the native ML
  Kit model still require real-device QA; CI is not a substitute for that check.
