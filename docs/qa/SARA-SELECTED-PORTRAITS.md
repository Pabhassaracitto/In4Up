# Sara — selected complete portraits and occasional rear-fin motion

Owner approved completing the selected portraits and occasional tail movement.
This is asset/code completion, **not a claim of physical-device acceptance**.

## Active set (4)

- `origin_lotus_boy`: original selected jade/water fusion with a compact petal collar.
  Owner rejected the subsequently added leaf body; do not restore that revision.
- `sara_bodhi_girl`: approved female portrait, complete neck/shoulders/hoodie.
- `mitta_bodhi_boy`: matching male bust, with his boom microphone retained.
- `in4up_signature`: approved fish-bodied In4Up, visible rear fin.

Both previous blue-lotus choices resolve to the fusion. `water_lotus_boy`
is explicitly decoded as `originLotusBoy`; its obsolete asset/tile/enum are
removed. Existing `origin_lotus_boy`, Sara, Mitta and In4Up IDs stay stable.
Removed red/pink lotus and Sunny IDs continue falling back to the default.

## Assets and normalized UVs

All shipped WebPs are 512×512 with actual alpha (not a checkerboard texture).
Landmarks in `mascot_skin_preference.dart` were remeasured for these complete
portraits, including eye centers, lip seam, nose/chin/neck locks and skin colors.
These are authored calibration values, not a device/audio-sync measurement.

The asymmetric fish is reframed with scale .9, x translation
`.5 - .9 * (220/512)` and y translation .03 to center the face without cutting
off the tail. Static thumbnails use the complete fish. Live rendering uses
`mascot_in4up_fish_body.webp` and a separate `mascot_in4up_fish_tail.webp` behind
it, on the **same UV canvas**. Only the rear texture rotates around its root;
the lip-sync mesh samples the body texture, not the moving tail.

`prepare_selected_portraits.py` is an offline authoring utility requiring
Pillow/NumPy/SciPy plus the approved design masters in the workspace's
`brand/chatbot-concepts/`. Masters/proofs are not packaged or required at
runtime; only small final WebPs ship. Background keying is edge-connected
except the keyed male master; explicit face foreground protection prevents
white porcelain being mistaken for the pale background. Review alpha on both
light and dark surfaces after changing a master.

## Motion contract

One 1.1-second two-swish envelope, maximum .06 radians, every 14–22 seconds
while eligible. No ticker between pulses. No auto-expansion or media commands.
Pause/reset while busy/speaking/dimmed, global Sara hidden, focus mode,
reduced-motion/accessible-navigation, TickerMode disabled, or app not resumed.
Dispose cancels the timer/controller. The tail is IgnorePointer and excluded
from semantics; it adds no controls, hit targets or labels.

Reader visuals OFF still means a static full portrait; no animation is snuck
past that preference. Reader selection/keyboard yielding remains unchanged.

## Automated checks / remaining QA

- Migration and skin selector tests updated for the four-character set.
- Binary image decode tests check real alpha, clear corners, opaque facial
  landmarks, rear-only tail region, and rest-pose alpha compositing.
- Motion tests check finite pulses, envelope bounds and cancellation gates.
- Existing mesh, blink, pause/scrub, HUD geometry and reader tests still apply.

Physical Android/iOS/Windows visual and screen-reader QA remains deferred to
the combined beta: alpha edges on real pages, fin-root seam during movement,
perceived distraction, lip alignment with actual TTS, 200% text, native WebView
layering and touch/keyboard interactions. Do not infer those from widget tests.

## Owner revision: restored lotus, comparison and articulation preview

- The restored lotus is an RGBA resize of
  `brand/chatbot-concepts/revision-unified-jade-water-lotus.png`, not a new
  generation or background key. Near-opaque alpha (≥245) is normalized to
  255 before resizing so the face stays opaque, while the outline remains soft.
  Its larger head has its own remeasured UVs.
  `scripts/mascot/prepare_selected_portraits.py` now preserves that selection.
- Both preview pages show explicit **BẢN CŨ / BẢN MỚI** In4Up references.
  The old reference is comparison-only, never a restored runtime preference.
- The anatomy preview (`live-preview`, port 8765) uses current production
  eye, mouth and jaw coordinates for all four runtime skins, including
  Sara (06) and Mitta (09A). Deleted lotus/pink-child tiles and stale missing
  asset routes were removed; tutor/bird/water-spirit concepts stay labelled
  as concepts, not app additions. Run `python3 scripts/mascot/check_preview_calibration.py`.
- The gallery/reading mock (`live-selected`, port 8766) uses the same runtime
  images but does **not** implement lip-sync or TTS.
- Both the JS sagittal mock and Flutter painter remove the extra apex vertex.
  A bounded cubic outline connects the sampled tip to the underside using a
  small rounded cap, retaining geometry-owned contacts and continuous poses.
  `sagittal_tongue_contour_test.dart` checks all visemes and interpolated poses
  for exact contact endpoints, tangents and bounded cap excursions.
- The anatomy mock's HUD also keeps 48px buttons without shrinking and does
  not fade while keyboard-focused. This is not device accessibility acceptance.

Local evidence: headless Chromium loaded all 16 anatomy candidates without
missing images or JS errors; inspected Sara blink, Mitta open-mouth, restored
lotus, In4Up comparison and sagittal poses. Gallery checks passed tail motion,
48px targets, centered HUD, reduced-motion/focus gating and 390px layout.
Flutter tests/analyze require CI (no Flutter SDK locally); browser checks are
not evidence of Flutter rendering, audio sync, or physical-device QA.

Design advice only, not blanket redraw approval: use a softly horizontal
lower chest edge for human busts, like Bảo Châu, with natural shoulder sides;
keep humans and mascots available in compact groups. No tutor portraits were
recropped and no group was removed while awaiting the Owner's decision.
