# I4U Cabin — AI nghe rà, hiệu chỉnh transcript và duyệt sau buổi

- **Ngày:** 2026-12-11
- **Loại tài liệu:** đặc tả sản phẩm/UX + kiến trúc đề xuất; **chưa phải tính năng đã triển khai**.
- **Liên quan:** [ý tưởng Cabin Live Update](I4U-CABIN-LIVE-UPDATE-CONCEPT.md), `CabinSessionRecorder`, `CabinSessionStore`, `SttsCabinService`, ADR-0039, ADR-0061.

## Hình hóa luồng và giao diện

- [Mở sơ đồ luồng AI rà transcript](i4u-cabin-live-architecture.svg)
- [Mở wireframe màn hình đối chiếu Before/After](i4u-cabin-ai-review-wireframe.svg)

![Wireframe AI review: STT gốc, diff đề xuất, dịch theo revision, hỏi AI và duyệt](i4u-cabin-ai-review-wireframe.svg)

## Mục tiêu

Giảm lỗi dây chuyền **nghe sai → chữ sai → dịch sai**, nhưng không để AI âm thầm biến lời nói thành câu khác. Cabin cần giữ được ba điều cùng lúc:

1. **Nhanh:** caption và bản dịch sơ bộ xuất hiện ngay, không chờ AI sửa.
2. **Có ích:** một bộ rà AI có ngữ cảnh phát hiện các đoạn nghi sai, đề xuất cách viết tốt hơn, và nếu chủ phiên bật chế độ chèn tự động thì thêm bản đã hiệu chỉnh vào transcript làm việc.
3. **Có trách nhiệm:** bản nghe gốc, đề xuất AI, bản người dùng chốt và bản dịch đều phân biệt được, so sánh được, quay lại được.

## Luồng xử lý — nhanh trước, chính xác hơn sau

```mermaid
flowchart LR
  A[Âm thanh / một PCM pipeline] --> B[STT: raw hypothesis]
  B --> C[Hiện caption thô ngay]
  B --> D[Chụp raw segment bất biến<br/>entryId + thời gian + engine]
  D --> E[Translate v0 từ raw<br/>gắn nhãn sơ bộ]
  D --> F[Buffer câu + ngữ cảnh cục bộ<br/>câu trước/sau, không vượt ranh giới]
  F --> G{AI review được bật?}
  G -->|Không / thiếu model| H[Giữ nguyên STT + v0]
  G -->|Có| I[Soát lỗi ASR, không diễn giải lại]
  I --> J{Mức chắc chắn / chế độ}
  J -->|Thấp hoặc đổi nghĩa| K[Đề xuất chờ người duyệt]
  J -->|Cao + auto-apply đã bật| L[Thêm revision AI vào transcript làm việc]
  J -->|Không cần sửa| M[Đánh dấu đã rà, giữ raw]
  K --> N[Accept / sửa / bỏ]
  L --> O[Translate v1 từ source đã sửa]
  N -->|Accept| O
  N -->|Sửa| O
  N -->|Bỏ| E
  E --> P[Cuối buổi: đối chiếu Before / After]
  O --> P
  P --> Q[Người dùng chốt từng đoạn hoặc giữ nguyên]
  Q --> R[Phiên bản cuối + lịch sử sửa + export chủ động]
```

**Nguyên tắc hiển thị:** bản dịch đầu tiên là *bản dịch theo transcript STT hiện tại*, không giả vờ là kết quả đã kiểm chứng. Khi sửa source, bản dịch tương ứng được tính lại và mang provenance mới. Không dùng bản dịch cũ dưới một source mới.

### Bộ đệm: đủ ngữ cảnh, không giữ âm thanh vô hạn

- Buffer trên **các segment văn bản đã final**, không gửi partial token liên tục cho AI.
- Nhóm mặc định có thể thử nghiệm: 2–4 câu hoặc 8–20 giây, kèm tối đa một câu trước/sau chỉ để hiểu ngữ cảnh; không nhập hai speaker/episode nếu ranh giới đã biết.
- Có `maxWait` để câu đơn không chờ mãi; có flush riêng khi Stop. Đây là giá trị cấu hình cần benchmark, không phải cam kết latency.
- AI chỉ nhận text + metadata tối thiểu và, khi model hỗ trợ an toàn, confidence/timing; **không gửi WAV mặc định**. Audio-assisted second pass là opt-in riêng, vì audio là dữ liệu nhạy cảm và có thêm chi phí/nhiệt.
- Kết quả phải khớp `sessionId + entryId + revision + language + generation`. Nếu segment đã bị sửa/xóa, phiên đổi ngôn ngữ, hoặc job cũ trả về sau job mới, loại kết quả cũ — không ghi đè âm thầm.

## Ba chế độ, lựa chọn rõ ràng

| Chế độ | Hành vi | Đề xuất mặc định |
|---|---|---|
| **Tắt AI rà** | STT + dịch như Cabin hiện tại; không gửi text tới AI | Bật sẵn để không đổi privacy mặc định |
| **Gợi ý để duyệt** | Chạy rà theo buffer; chỉ đánh dấu và đề xuất, nội dung chính không bị thay | Mặc định khi người dùng chủ động bật AI rà lần đầu |
| **Chèn tự động khi chắc chắn** | Chỉ thay *working transcript* sau ngưỡng tin cậy đã kiểm chứng; raw giữ nguyên, từng chỗ có nhãn và undo | Tùy chọn rõ ràng; không bật ngầm sau cập nhật |

“Chắc chắn” phải được xác định qua benchmark theo ngôn ngữ/engine, không phải chỉ tin điểm tự chấm của LLM. Ngưỡng ban đầu **không chốt bằng một số tùy ý**. Pha beta chỉ cho auto-apply với lỗi hình thức ít rủi ro (ví dụ viết hoa/dấu câu) nếu đã đo; mọi thay đổi từ/ý nghĩa, tên riêng, số, phủ định, thuật ngữ Phật học phải vào hàng chờ duyệt.

## Không cho AI “làm văn” thành lời người nói

Prompt và validator của `TranscriptCorrector` phải giới hạn công việc thành **sửa lỗi nhận dạng dựa trên ngữ cảnh và bằng chứng**, không tóm tắt/paraphrase, không dịch, không bổ sung nội dung thiếu. Kết quả máy trả về có cấu trúc:

```json
{
  "entryId": "...",
  "inputRevision": 0,
  "rawText": "...",
  "candidateText": "...",
  "changes": [{"before": "...", "after": "...", "reason": "..."}],
  "riskFlags": ["proper_noun"],
  "confidence": null,
  "status": "suggested"
}
```

- `confidence` không được coi là xác suất đúng nếu provider không định nghĩa/calibrate rõ; UI ưu tiên nhãn “cần kiểm tra”, “thay đổi có thể ảnh hưởng nghĩa”.
- Validator từ chối output rỗng, output thuộc entry khác, ngôn ngữ sai, đoạn sửa quá lớn so với input, tự thêm speaker/địa danh/số, hoặc đổi negation/đơn vị mà không có bằng chứng đủ.
- Khi model không chắc, output **không sửa** và giải thích ngắn. Tốt hơn là giữ lỗi STT để người dùng thấy, không “điền cho tròn câu”.
- Kinh/Pāḷi/tên vị Thầy/thuật ngữ chuyên môn dùng glossary người dùng có thể khóa; AI không tự Việt hóa hay chuẩn hóa làm đổi nghĩa. So khớp Tipiṭaka có thể đưa ra bằng chứng gợi ý, nhưng không được lấy ngữ nghĩa “điều kinh thường nói” để ép transcript thành một câu kinh quen thuộc.

## Trải nghiệm live

```text
┌──────────────────── CABIN · AI RÀ ĐANG BẬT ────────────────────┐
│ Caption tức thời · 00:18:42                         [Tắt AI rà] │
├────────────────────────────────────────────────────────────────┤
│ NGHE ĐƯỢC (gốc STT)                         00:18:31 · Sherpa  │
│ “Người ấy quán thân trên thân...”                               │
│                                                                │
│ BẢN LÀM VIỆC (đề xuất AI · chưa chốt)                           │
│ “Người ấy quán thân trên thân …”  [thay đổi được tô màu]        │
│ Vì sao: nghi lỗi ngắt câu; từ chuyên môn chưa đổi.              │
│ [Giữ gốc] [Chấp nhận] [Sửa tay] [Hỏi AI về đoạn này]           │
├────────────────────────────────────────────────────────────────┤
│ DỊCH THEO BẢN ĐANG CHỌN · BẢN NHÁP                             │
│ ...  ·  [Dịch lại từ bản đã hiệu chỉnh]                         │
└────────────────────────────────────────────────────────────────┘
```

Live mode không nên hiện modal cho mọi câu; các gợi ý xếp vào hàng nhỏ, người dùng có thể nghe/đọc tiếp. Nếu bật auto-apply, hiển thị trạng thái “Đã chèn bản AI” và nút hoàn tác; không tô xanh một bản sửa như thể user đã xác nhận.

## Kết thúc buổi: màn hình đối chiếu trước/sau

Khi người dùng bấm **Dừng buổi**, trước hết dừng capture/STT sạch và flush journal. Sau đó hỏi hoặc dùng preference rõ ràng:

1. **Xem transcript ngay** — không gọi AI.
2. **Rà AI rồi đối chiếu** — chạy final pass theo lô, báo tiến độ từng lô; có thể hủy, tiếp tục xử lý offline hoặc bỏ qua. Không bắt người dùng chờ export.
3. **Hoàn tất không rà** — giữ nguyên nội dung hiện có.

Mặc định an toàn cho lần đầu: gợi ý **“Rà soát transcript bằng AI?”**, kèm tên provider/model, online hay trên máy, dữ liệu sẽ được xử lý, nút **Rà soát**, **Không, xem transcript**, và **Chỉ rà văn bản**. Không upload audio/text chỉ vì nhấn Stop.

```text
┌──────────────────── ĐỐI CHIẾU TRANSCRIPT ─────────────────────┐
│ 00:18:31 · đoạn 24 / 68     2 gợi ý cần xem       [←] [→]     │
│                                                                │
│ TRƯỚC · STT gốc                   SAU · AI đề xuất             │
│ “... người ấy quan thân ...”       “... người ấy quán thân ...” │
│                         ──────── quán ────────                  │
│ Lý do: từ “quan” không hợp ngữ cảnh; đề xuất “quán”.           │
│ Dịch theo TRƯỚC: ...              Dịch theo SAU: ...            │
│ [Nghe đoạn] [Mở ngữ cảnh ±10s] [Hỏi AI sửa đoạn này…]          │
│                                                                │
│ [Chấp nhận] [Sửa bản sau] [Giữ bản trước] [Bỏ qua] [Undo]      │
│ 24/68 · đã chốt 16 · cần xem 2 · chưa rà 26                     │
├────────────────────────────────────────────────────────────────┤
│ [Chấp nhận các sửa ít rủi ro] [Lọc: cần xem / tên riêng / số] │
│ [Hoàn tất và mở Review]                  [Đóng, giữ nháp]       │
└────────────────────────────────────────────────────────────────┘
```

- Một màn hình tập trung **một đoạn/một khác biệt**, source song song, tô diff theo token, nút nghe lại đúng time range và mở thêm ngữ cảnh.
- Chỉ tự chấp nhận hàng loạt với nhóm rủi ro thấp mà người dùng chọn; không có nút “Accept all” mặc định nổi bật. Các mục chưa xem giữ trạng thái pending, không bị tính là đã chốt.
- Sau khi user sửa tay, có thể **“Hỏi AI sửa đoạn này”**. Đây là hội thoại giới hạn trong segment + ngữ cảnh được hiển thị; AI trả phương án và giải thích, không ghi đè trực tiếp. Người dùng chọn apply/reject.
- Nếu người dùng chỉnh bản dịch thủ công, đổi source sau đó phải cảnh báo “Bản dịch đã chỉnh tay — tạo bản dịch mới sẽ lưu một phiên bản, không ghi đè bản chỉnh”.
- Có hành động “Nghe trước/sau” khi audio tồn tại và dùng đúng offset; nếu audio không được lưu thì ẩn hành động, không báo giả.

## Mô hình dữ liệu: giữ nguồn, giữ provenance

Không sửa trực tiếp `CabinTranscriptEntry` thành chuỗi duy nhất. Bổ sung theo hướng sidecar/append-only hoặc schema version mới tương thích dữ liệu cũ:

```text
TranscriptSegment
  sessionId, entryId, startMs, endMs, sourceLanguage
  rawAsrText                 // bất biến: STT ban đầu
  asrEngine, asrModel, rawConfidence?
  revisions[]                // append-only; không thay raw
    revisionId, parentRevisionId, text
    author: asr | ai | user
    aiProvider/model/version?; createdAt
    diff[], reason?, riskFlags[], reviewState
  selectedRevisionId         // bản đang dùng cho dịch/hiển thị làm việc
  translations[]             // luôn khóa vào sourceRevisionId + targetLanguage
    text, translationEngine/model, createdAt, state
  auditEvents[]              // suggest / accept / reject / edit / undo / retry
```

Có thể dùng `rawText`, `workingText`, `selectedText` như API đọc tiện ích, nhưng không lưu cùng một nội dung ở nhiều nơi nếu không có quan hệ ID rõ. Thao tác edit/delete hiện hữu của journal phải chuyển thành event/version bảo toàn raw nếu người dùng đồng ý cơ chế này; nếu semantics hiện tại không giữ lịch sử thì **không lén đổi**, cần migration và ADR riêng.

### Trạng thái mỗi segment

`raw → queued → reviewing → suggested | unchanged | failed → accepted | user_edited | rejected | pending_review`

Trạng thái job và trạng thái quyết định của người dùng phải tách biệt. `failed` không biến thành `unchanged`; “AI chưa chạy” không đồng nghĩa “AI đã kiểm tra thấy đúng”.

## API/service seam đề xuất

- `TranscriptReviewCoordinator`: chia lô, giới hạn song song, cancel, retry, chống kết quả stale; không sở hữu mic/player.
- `TranscriptCorrector`: input thuần văn bản có context/locale/locked terms; output `CorrectionProposal`, không ghi store trực tiếp.
- `CorrectionValidator`: kiểm tra schema, entry/revision, ngôn ngữ, kích thước sửa, risk flags và bảo vệ số/tên/negation.
- `TranscriptRevisionStore`: lưu revision + audit một cách nguyên tử, replay/recovery sau app kill.
- `TranslationRevisionService`: chỉ tạo bản dịch mới trỏ đúng `sourceRevisionId`; giữ bản cũ và bản user-edited.
- `CorrectionProvider`: adapter phía use-case gọi **shared refinement runtime/provider-routing đã dùng bởi OCR**; ghi capability/data path/model version. Không tạo cấu hình AI Cabin riêng và không hardcode Meetily.

Tất cả thao tác phải nối tiếp theo `sessionId + entryId`; lúc dừng, capture stop/flush có ưu tiên cao hơn job AI. Worker không được ngăn Stop hoặc giữ foreground mic chỉ để hoàn tất AI.

## Privacy, an toàn và chất lượng

- Dùng provider/model/routing hiện có của app (đã được OCR dùng qua `OcrAiRefineService`); không tự tạo API key/config thứ hai. Cabin live review vẫn là opt-in riêng, không bật chỉ vì người dùng từng chạy OCR refine.
- Nếu route hiện tại là cloud, phải chỉ rõ text nào được gửi, provider/model, retention/chi phí khả dụng trước lần dùng đầu cho Cabin. Đồng ý gửi text không đồng nghĩa đồng ý gửi âm thanh.
- Transcript, phiên bản sửa, cache prompt và log không ghi vào debug log/analytics. Cho phép xóa gói AI/revisions; chính sách giữ audio tách biệt.
- Nếu mạng rớt, key hết hạn, model thiếu, thermal/battery guard hoạt động: đánh dấu job **chưa rà**, tiếp tục cho user đọc/sửa; không fail buổi nghe.
- Không dùng confidence đơn lẻ để quyết định auto-apply. Tín hiệu có thể kết hợp: biến động partial/final, engine confidence đã calibration, OOV/glossary, ngữ pháp như cảnh báo, và kiểm tra consistency — tất cả chỉ là tín hiệu rà, không phải chân lý.
- Cấm tự suy ra speaker, ngày giờ, số tiền, deadline, phủ định, danh từ riêng, Pāḷi hay lời trích dẫn. Các lớp rủi ro cao luôn duyệt tay ở beta.
- Không lưu prompt/audio lâu hơn phiên nếu provider/local runtime không cần; có thao tác xóa/retention dễ tìm.

## Kế hoạch thực hiện theo lát mỏng

| Lát | Phạm vi | Cổng chất lượng |
|---|---|---|
| A — Data contract | Revision IDs, raw preservation, translation-to-source link, JSON migration và recovery tests; UI chưa có AI | Mở được session cũ, edit/delete cũ không mất dữ liệu; test replay/rollback |
| B — Offline review UX giả lập | Fixture proposal cục bộ, diff, accept/reject/edit/undo, stale-result tests | Có thể duyệt toàn bộ không AI; accessibility, dài văn bản, locale; không đổi source raw |
| C — Shared runtime + ASR adapter | Dùng provider/model/routing đang cấu hình cho OCR; consent riêng cho Cabin, buffer bounded, retry/cancel; suggestion-only | benchmark câu thật có consent, đo WER/semantic errors/latency/thermal; audit privacy và xác nhận local/cloud destination |
| D — Re-translate + review | Dịch mới theo revision; side-by-side, nghe lại, hỏi AI constrained edit | Không bao giờ dùng translation có sourceRevision sai; giữ bản dịch user chỉnh |
| E — Auto-insert opt-in | Chỉ nhóm đã calibration; badge + undo + exception review | False auto-correction dưới ngưỡng owner duyệt theo bộ test; tắt tức thì; không đụng high-risk terms |

MVP đề xuất: **A → B → C suggestion-only → D**. Chỉ cân nhắc auto-apply sau đo chất lượng, có consent và undo. Như vậy vẫn đạt yêu cầu “AI đệm rà rồi chèn” theo lựa chọn của người dùng mà không đánh đổi độ tin cậy của bản gốc.

## Acceptance criteria bắt buộc

1. Cabin caption/raw transcript vẫn xuất hiện khi AI chậm, tắt, lỗi, offline hoặc thiếu model.
2. Mọi thay đổi hiển thị nguồn, author, model/provider (nếu AI), revision cha và trạng thái duyệt.
3. Có thể diff raw ↔ AI ↔ user-final; accept/reject/edit/undo không làm mất raw.
4. Bản dịch nêu rõ source revision; sửa transcript tạo translation revision mới, không phá bản dịch chỉnh tay.
5. AI trả muộn sau khi user edit/delete/stop không được ghi đè nội dung hiện hành.
6. Tên riêng, con số, phủ định, thuật ngữ Pāḷi và đoạn ngôn ngữ chưa hỗ trợ không được auto-apply ở beta.
7. Sau Stop, lựa chọn “không rà” hoạt động ngay; review AI có thể hủy/tiếp tục mà không khởi động lại capture.
8. Dữ liệu cũ load được; journal/storage partial, app kill, low storage, model lỗi, network loss được test.
9. Đo riêng tỷ lệ sửa đúng/sửa sai và lỗi nghĩa theo ngôn ngữ/engine/noise; không chỉ đo WER trung bình. Owner duyệt ngưỡng trước khi auto-apply.
10. AI cloud không nhận audio/transcript khi user chưa bật và đồng ý rõ; kiểm tra network calls và log.

## Quyết định cần duyệt trước khi code

1. V1 chỉ Việt hay Việt + Anh?
2. Xác nhận Cabin dùng cùng provider/model/routing đang cấu hình cho OCR refine; khi route là cloud, có yêu cầu consent riêng mỗi phiên hay chỉ lần đầu cho tính năng Cabin?
3. V1 dừng ở **suggest-only**, hay cho phép người dùng chủ động bật auto-insert rủi ro thấp?
4. Audio gốc được lưu (hiện đang là tùy chọn) hay AI chỉ dùng text? Có cho phép audio second-pass opt-in không?
5. Thuật ngữ/giọng giảng nào cần glossary khóa, và ai duyệt bộ gold set pháp thoại?
6. Stop xong tự mở review hay hỏi “Rà AI / Xem ngay / Bỏ qua”?

## Kết luận chuyên gia

Không nên coi AI là “bộ sửa transcript” có quyền thay lời người nói. Nên coi nó là **biên tập viên có track changes**: nghe/caption nhanh bằng STT, soi theo buffer, nêu chỗ đáng nghi, đề xuất sửa có lý do, dịch lại từ đúng revision, rồi trao quyền chốt cho người dùng. Chất lượng kiểu “tỉ mỉ từng nano mét” đến từ provenance, khả năng hoàn tác, kiểm thử lỗi nghĩa và không giấu bất định — không đến từ việc để model viết trôi chảy hơn.
