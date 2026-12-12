# Sara — selected complete portraits and occasional rear-fin motion

Owner approved completing the selected portraits and occasional tail movement.
This is asset/code completion, **not a claim of physical-device acceptance**.

## Active set (4)

- `origin_lotus_boy`: approved jade/water fusion with lotus-leaf calyx body.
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
