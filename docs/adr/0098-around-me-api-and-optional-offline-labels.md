# ADR-0098 — Photo vocabulary suggestions: existing API + optional offline labels

Date: 2026-12-03. Status: implemented; CI and native/device acceptance pending.

## Owner decision

Provide both mechanisms. Default to the existing server/API configuration; allow
an optional downloaded model for offline use. This extends COLLECT-001, not the
separate source-study or vocabulary ontology proposals.

## Decision and privacy boundary

- Manual collection remains usable with no API/model. Recognition is a separate,
  explicit action after photo normalization, never on camera/gallery selection.
- Default API route uses the existing enabled chat provider/model, routing prefs,
  OpenAI-compatible client, endpoint validation, BYOK or Firebase relay identity.
  The model must support OpenAI-compatible image parts. No provider-name guessing,
  new account/key store, image URL host or automatic provider fallback. Text-only
  models may fail; the manual draft remains. Other native vision protocols are
  not advertised as supported by this first adapter.
- Confirm each upload with recipient host, provider label, model and cost warning.
  Send only the normalized JPEG, not the original file/EXIF/GPS. Freeze the approved
  recipient and reject disabled/changed configuration or explicit offline-only
  routing at dispatch. Never fallback from offline recognition to an upload.
- Extend existing OpenAiChatMessage with one bounded inline JPEG image part;
  text messages retain their exact wire shape. Limit JPEG to 3 MiB, response
  content to 16k characters, five suggestions, bounded word/meaning, timeout 45s.
  The existing HTTP client still buffers the HTTP response before content parsing;
  this is not a transport-level response-byte quota. No photos/keys/responses logged.
- Suggestions are untrusted strings, not actions. No tool execution, automatic
  save, ratings, citations or confidence guarantees. Ask the model not to follow
  image instructions or identify people/sensitive traits. Selection explicitly
  replaces word/meaning/language but preserves encounter notes; a separate Save
  retains existing duplicate confirmation and non-destructive free-slot rules.
- Offline v1 is Android only, using Play-services ML Kit base image labeling
  (`play-services-mlkit-image-labeling:16.0.8`). The small recognition runtime is
  linked, but the object-label model is NOT bundled. User explicitly requests a
  Google Play module installation. An accepted request is NOT "download complete";
  query availability again. No manifest install-time prefetch or arbitrary model
  URL. Availability is checked before inference to avoid implicit model downloads.
- Offline output is broad English labels, not translated vocabulary definitions,
  object boxes, fine-grained species, OCR or a multimodal LLM. At most five labels
  over 0.65 native score; scores aren't displayed as calibrated correctness.
  User supplies the meaning; choosing offline changes the language to English.
  No GMS / missing model / iOS / desktop: manual and configured API remain options.
  This is not generic GGUF/TFLite import or an iOS model implementation.
- Model lifecycle/storage/update/removal is owned by Google Play services; the app
  does not claim per-app model deletion, fixed download size, download progress,
  or Google service telemetry being globally disabled. Pixels are not uploaded by
  the native label path. Download requires network and may use mobile data.
- Preference is device-local (API by default; offline if explicitly selected).
  Closing discards late results and closes the active HTTP transport; an already
  uploaded photo cannot be recalled. Native inference can complete after leaving
  but cannot mutate vocabulary. No camera stream or background image collection.

## Verification / still required

Host tests cover image wire format, existing endpoint/auth transport, malformed
suggestion responses, bounds/deduplication and native channel calls. Widget tests
cover upload rejection/approval, suggestion review without vocabulary writes and
all earlier manual/duplicate/lifecycle regressions. The existing media CI suite
runs them; a small native compile oracle uses real Android/ML Kit/GMS dependencies
and stubs only Flutter channel registration interfaces, avoiding audio/NDK builds.
It does not prove the full signed APK or runtime model installation.

Required on-device acceptance: GMS missing/outdated, mobile-data install consent,
install pending/fail/retry, airplane-mode recognition AFTER successful installation,
rotation/leave during inference/upload, real API vision vs text-only model, relay
image-payload allowance, authentication/quota failures, multilingual candidate
quality and screen/keyboard usability. Full CI and device acceptance remain open
at creation. No new release/version bump; no arbitrary model download/import,
iOS offline, automatic cloud fallback or live detection is implied.
