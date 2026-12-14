# I4U AI Refinement — lõi dùng chung cho OCR, Cabin và tài liệu

- **Ngày:** 2026-12-11
- **Phạm vi:** rà đúng luồng “Tinh chỉnh bằng AI” trong OCR đang có và đề xuất chuẩn hóa để Cabin transcript có thể dùng chung hạ tầng mà không làm hỏng ngữ nghĩa riêng của từng nguồn.
- **Trạng thái:** design/implementation plan; chưa sửa app code.
- **Liên quan:** [Cabin AI transcript review](I4U-CABIN-AI-TRANSCRIPT-REVIEW.md), `lib/features/ocr/ocr_ai_refine_service.dart`, `lib/features/ocr/ocr_result_dialog.dart`, `docs/adr/0075-ocr-scripts-and-immutable-study-sources.md`, PSRC-209, `test/ocr/ocr_ai_refine_test.dart`.

## Kết luận

Đồng bộ **nên làm**, nhưng cần đồng bộ **hạ tầng, provenance, cách duyệt và các nguyên tắc an toàn**, không ép OCR và STT dùng cùng prompt/validator/chunk algorithm.

Repo đã có một nền tảng đáng tái dùng: `OcrAiRefineService` kết nối cấu hình AI của app, chẩn đoán provider/model/mạng, gọi OpenAI-compatible backend, chia lô văn bản và có test cho việc giữ cấu trúc dòng. Cabin không nên dựng thêm một client/model/provider song song. Hướng hiệu quả hơn là:

> **Tách lõi điều phối refinement dùng chung từ kinh nghiệm OCR; giữ adapter/policy riêng theo loại nội dung; chuẩn hóa proposal/diff/revision để cùng một trải nghiệm duyệt.**

OCR là consumer đầu tiên được chuyển sang proposal/revision contract nhưng không mất API cũ; Cabin transcript là consumer kế tiếp. Các consumer OCR/PDF khác chỉ tham gia khi flow đã được rà, không thêm AI tự động vào mọi lần quét.

## Rà soát chính xác tính năng OCR hiện hữu

| Mảng | Hiện trạng đọc từ code | Ý nghĩa với kế hoạch chung |
|---|---|---|
| Provider / model | `_StoreEnv` đọc `AiProviderStore`, khả năng chat hoặc translation, routing được chọn và provider/model đã cấu hình; `OpenAiCompatRefineBackend` gọi `OpenAiCompatClient`. Hỗ trợ cấu hình tương thích OpenAI; local server có thể không cần API key, cloud provider cần key theo policy. | **Tái sử dụng cấu hình/model hiện tại**; không thêm một kho API key hay provider cabin riêng. Mỗi yêu cầu vẫn phải dùng route/capability thực tế và thể hiện data path. |
| Điều kiện gọi | `OcrAiRefinePolicy.missingPrerequisite` trả mã lỗi riêng cho provider/model/routing offline/network/key, và refresh network trước khi resolve. Hành động OCR là opt-in: user bấm “Tinh chỉnh bằng AI”. | Dùng chung error taxonomy/setup diagnosis, nhưng policy consent phải theo use-case. Cabin cần lựa chọn live buffer, end-of-session, text-only/audio; không suy ra từ việc user từng bấm nút OCR. |
| Chia lô | `OcrAiRefineBlocks`: dòng, 1200 chars/lô, tối đa 40 lô; dòng dài tách/ghép có glue, blank lines giữ nguyên. | Đây là **OCR layout contract** rất hữu ích nhưng không áp nguyên xi vào transcript: Cabin cần nhóm segment theo `entryId`, timestamp, speaker/language và ranh giới câu. Có thể tái dùng token/length budget, batch runner và limits sau khi tách abstraction. |
| Prompt / output | OCR system prompt cho phép sửa nhận dạng, chính tả, dấu câu, ngữ pháp rõ ràng; giữ ngôn ngữ/ý nghĩa/tên/số/paragraph/line breaks. Output hiện là chuỗi; parser buộc đúng số dòng, retry format, sửa lẻ, fallback giữ nguyên dòng gốc. | Không dùng prompt OCR cho STT. OCR nhìn thấy chữ trên trang; ASR phải sửa hypothesis theo âm thanh/ngữ cảnh, không “sửa văn phong”. Cần domain policy và typed output. |
| Retry / error | Chunk request có timeout 90 s, retry 429/5xx tối đa 1 lần, delay; mã lỗi cấu trúc. Test có fake backend, chunk, lệch dòng, lỗi cấu hình. | Tái dùng nguyên tắc hạn mức/retry/diagnostics, tránh tự viết lại các lỗi PSRC-209; điều chỉnh timeout, queue/cancel/priority riêng cho Cabin. |
| Preview / undo | `OcrResultDialog` giữ `_beforeAiText`/`_aiText` trong state màn hình, sau refinement đưa kết quả vào editor; có nút xem qua lại bản cũ/bản AI. User sửa được, AI refine theo page hiện tại. | Đã có tiền lệ UX “trước AI / sau AI”, nhưng thiếu diff theo token, trạng thái proposal, revision bền vững, accept/reject riêng từng vùng và provenance model trên tài liệu đã lưu. Nâng cấp có lợi cho OCR lẫn Cabin. |
| Nguồn OCR | `OcrStudyDocument` giữ page text + ảnh/PDF anchor; ADR-0075 yêu cầu snapshot nguồn bất biến, refine trang hiện tại, xác nhận trước khi nạp. | Proposal phải giữ `pageIndex`/image/PDF source identity; không làm rơi mapping trang hay ghi ngược vào ảnh/PDF gốc. |
| Mức tích hợp | `ocr_result_dialog.dart` gọi service trực tiếp; test chuyên biệt ở `test/ocr/ocr_ai_refine_test.dart`. PLAN-064 gọi AI refine là đã có trong flow và dặn không xây lại. | Cần refactor additive với facade cũ, giữ caller/test/wire behavior trong sóng đầu. Không tự thêm refine tự động vào batch PDF, screen translate, OCR reopen hay scanner nếu chưa có user action và review. |

### Gaps cần cải thiện, không phải lý do viết lại

1. Output chuỗi đơn và toggle hai bản không cho thấy chính xác token AI đã thay. Sau khi user sửa, lịch sử gốc/proposal có thể chỉ còn ở state dialog chứ không phải revision lâu dài.
2. OCR line-count/structure guard rất tốt cho OCR, nhưng không bảo vệ đặc thù transcript như thời gian, speaker, số/negation nhạy nghĩa, ngôn ngữ xen kẽ hoặc kết quả async đã stale.
3. UI đang đặt AI output vào editor ngay sau khi request hoàn tất; dù có thể toggle về trước AI, shared UX tốt hơn nên lưu proposal trước và chờ lựa chọn, giữ edit tay mà không lẫn với output model.
4. Lỗi/provider setup của OCR đã được làm kỹ; tạo `CabinAiRefineService` riêng sẽ dễ tái phát lỗi cấu hình, retry, API key, network cache và logging.

## Target architecture: shared core, domain adapters

```text
AiProviderStore + AiConnectivityRouter (đang có)
                     │
                     ▼
Shared Refinement Runtime (mới; không phải một model mới)
  ├─ resolve capability/provider/model + refresh network
  ├─ chunk queue / rate limit / timeout / retry / cancellation
  ├─ request IDs + stale-result suppression + redacted errors
  └─ backend port → OpenAiCompatClient hiện hữu; provider khác chỉ qua adapter
                     │
        ┌────────────┴─────────────┐
        ▼                          ▼
 OCR Refinement Adapter       Transcript/ASR Adapter
 page + script + layout       entryId + time + context + speaker/language
 OCR prompt + 1:1 lines       ASR prompt + segment-boundary validation
        └────────────┬─────────────┘
                     ▼
RefinementProposal (typed, immutable, diff, risk, provenance)
                     │
                     ▼
Shared Review primitives: compare → accept / edit / reject / undo
                     │
       ┌─────────────┴─────────────┐
       ▼                           ▼
OcrStudyDocument revision     Cabin transcript revision
```

### Hợp đồng chung tối thiểu

`RefinementRequest<TSource>`:

- `operationId`, `sourceRevisionId`, `contentKind` (`ocr_page`, `asr_segment`, later `document_text`), explicit user locale/script/target language.
- Snapshot immutable: source text and typed anchors, with context limited to the current use-case. Audio/image bytes are **not implied** by a text request.
- `policyId` and opt-in mode (`suggestOnly`, future `autoApplyLowRisk`), provider route selected through existing settings.

`RefinementProposal<TAnchor>`:

- input revision ID, candidate text or candidate segment list, minimal token/line edits, domain-specific risk flags, provider/model/version, `createdAt`, status, structured error.
- No repository write inside backend; proposal is returned to caller. Validator checks request identity, shape, language/structure, boundaries, risk and staleness before it reaches UI/store.
- User action creates a revision/audit event: `accepted`, `edited`, `rejected`, or `undone`; `raw` remains recoverable.
- For translations, each translation revision records `sourceRevisionId`; source changes create a new translation suggestion, never silently replace hand-edited translation.

Keep `OcrAiRefineService.refine(String) → Future<String>` as a compatibility facade while migrating its internals. New callers use typed request/proposal APIs. Do not force Cabin into OCR-only `OcrAiRefinePlan`, nor refactor all callers in one commit.

## Implementation sequence recommended

### 0 — Pin current behavior

- Run and inspect `test/ocr/ocr_ai_refine_test.dart`, `test/ocr/ocr_study_ui_test.dart`, relevant i18n and PDF batch tests in CI.
- Capture stable behavior: one-page refine, line/block preservation, cancellation/route change, explicit provider errors, raw OCR and source anchor remain intact.
- Add focused tests for current before/after toggle and user editing, to know exactly what can be safely upgraded. Flutter SDK unavailable in this sandbox; CI is required before claiming test success.

### 1 — Extract shared runtime without user-visible changes

- Extract provider setup/policy/backend/request/retry/limits to `lib/features/ai_refinement/` (exact directory reviewed against repository layering before coding).
- Retain OCR `OcrAiRefinePolicy` and `OcrAiRefineService` APIs as delegates during migration; keep existing error codes/actionable i18n.
- Keep `OcrAiRefineBlocks` in the OCR adapter until another use-case justifies a shared generic text batch planner. Generalize only scheduler/token-budget primitives with pure tests.
- Preserve current OCR prompt and exact-line fallback; no prompt tuning mixed into infrastructure extraction.

### 2 — Proposal + compare UX for OCR first

- Add a pure `RefinementProposal` + `TextDiff` seam. Compute diff locally; model need not be trusted to describe its own edits.
- Make current OCR action produce a proposal. Preview raw/candidate side by side or line/token diff; user can accept, keep raw, edit candidate, rerun or undo.
- Keep current ability to manually edit before saving, current per-page scope, immutable source and page anchors. Existing entry point remains explicit.
- Persist chosen page text as the new immutable OCR study snapshot as ADR-0075 specifies. Whether AI proposal history is persisted alongside source needs a small additive schema decision; don't silently rewrite old manifests.

### 3 — Cabin adapter using the same configured runtime

- Use the exact shared provider/routing/model and actionable setup errors used by OCR. Do not introduce Cabin API-key settings.
- Add ASR-specific small-batch request with transcript `entryId`, timestamps, previous/next text context and optional speaker/language metadata. No image/OCR line planner reuse.
- Require a separate Cabin opt-in for background/live refinement, and separate consent for audio upload. Use text-only by default; provider routing does not equal permission to send audio.
- Return typed proposals to the Cabin review queue; enforce stale-result guards, no raw overwrite, source revision linkage for translation and post-session before/after review.
- Translation refines only after a source revision is selected. An online provider can be used only if the user already has configured/allowed that route; if offline-only/no matching model, report unsupported and keep raw + first translation.

### 4 — Other consumers only by evidence

- **PDF batch OCR:** keep current OCR batch/page boundary and user confirmation; offer page-scoped proposals only where the user explicitly requests it. Don't auto-run refinement for hundreds of pages.
- **Screen translation / captured screen text:** separate privacy and latency; no automatic reuse solely because OCR is underneath it.
- **Manual text / writing:** only connect where “proofread” is a user-requested action with a task-specific prompt. Do not conflate grammar tutor feedback, translation, OCR cleanup and spoken-word recovery.
- Measure reuse and false changes per source type; shared backend is not proof that a prompt is appropriate everywhere.

## Quality gates: improve behavior before expanding automation

- **OCR regression:** same line count and blank-line behavior; row/paragraph/page anchor preserved; no regression in chunk fallback/error guidance; review/diff does not lose hand edits; no write back to image/PDF source.
- **ASR quality:** held-out noisy VI/EN recordings with consent; measure WER/CER plus semantic critical errors (negation, numbers, names, Pāḷi), per engine/accent/noise. Model's self-reported confidence is not ground truth.
- **Common runtime:** configured local endpoint stays local; cloud calls visible; API keys never logged; rate/timeout/cancel stale work safely; no unbounded parallel requests.
- **User control:** original recoverable; only explicit mode can auto-apply; “not reviewed” distinct from “reviewed no change”; every accepted edit undoable; selected translation names its source revision.
- **Release gate:** focused OCR/AI/Cabin tests, i18n catalog and data migrations, CI green, then actual device QA. No broad auto-apply until false-positive target is owner-approved from reviewed test corpus.

## Product decision update

Because OCR already uses the app’s configured AI provider, there is **no need to choose a new AI vendor to design the shared feature**. Before implementation, confirm only policy questions:

1. Keep OCR's current explicit click behavior, and make Cabin live refinement a separately opted-in setting? **Recommendation: yes.**
2. Cabin sends text only by default; should second-pass audio be a distinct consent toggle? **Recommendation: text-only default, audio opt-in later.**
3. Should OCR's first shared-review release persist AI proposal history or only persist accepted page text? **Recommendation: persist accepted result/provenance in a versioned additive manifest; keep raw OCR and source anchors, make proposal history optional/compact.**
4. Is local endpoint plus configured cloud provider acceptable under existing AI routing? **Recommendation: use the existing route but show exact destination and model before first cloud use in each new feature.**

## Bottom line

**Nâng cấp hiệu quả nhất không phải thay OCR service bằng một “AI engine” mới.** Giữ phần đã chứng minh được của OCR — provider resolution, chẩn đoán lỗi, chunk limits, retry và bảo toàn layout — rồi nâng phần còn thiếu thành proposal/diff/revision. Sau đó Cabin dùng cùng runtime nhưng adapter riêng theo âm thanh. Một cấu hình AI, một quy tắc kiểm soát và một trải nghiệm duyệt; nhiều domain prompt/validator để AI không nhầm một trang scan với lời đang nói.
