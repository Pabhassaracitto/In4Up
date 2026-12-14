# I4U Cabin Live Update — ý tưởng sản phẩm & sơ đồ kiến trúc

- **Ngày rà soát:** 2026-12-11
- **Mục đích:** đề xuất hướng nâng cấp Cabin cho họp và nghe pháp thoại; đây là concept để chủ dự án duyệt, **không phải tuyên bố tính năng đã có**.
- **Đối tượng:** người nghe pháp thoại Pa-Auk bằng tiếng Việt; người học/họp cần ghi nhớ nội dung; người dùng muốn truy ngược lời nói về nguồn.

## Kết luận ngắn

Rà soát giao diện Cabin đang chạy và hướng tái cấu trúc theo Apple HIG nằm trong [I4U-CABIN-LIVE-UI-APPLE-HIG-AUDIT.md](I4U-CABIN-LIVE-UI-APPLE-HIG-AUDIT.md), kèm [wireframe Live Studio](i4u-cabin-live-apple-hig-wireframe.svg).

### Bổ sung quan trọng: AI rà transcript và duyệt trước/sau

Yêu cầu “nghe sai → chữ sai → dịch sai” được đặc tả chi tiết trong [I4U-CABIN-AI-TRANSCRIPT-REVIEW.md](I4U-CABIN-AI-TRANSCRIPT-REVIEW.md) cùng [wireframe đối chiếu trước/sau](i4u-cabin-ai-review-wireframe.svg). Đã rà thêm AI refine OCR hiện có; hướng dùng chung được ghi trong [I4U-AI-REFINEMENT-SHARED.md](I4U-AI-REFINEMENT-SHARED.md): tận dụng provider/config, diagnostics, retry, chunk guard hiện có; prompt, validator, chunking và provenance vẫn riêng theo OCR hay ASR. Nguyên tắc cốt lõi: **hiện STT/dịch nhanh trước; AI rà trên buffer và tạo revision có track changes; không xóa bản thô; dịch lại theo đúng revision; cuối buổi cho người dùng đối chiếu, sửa hoặc hỏi AI sửa có kiểm soát.** Auto-insert chỉ là chế độ opt-in và không áp dụng ở beta cho thay đổi rủi ro cao.

### Hình dung sản phẩm

![Concept UI Cabin Live: caption, gợi ý kinh có nguồn và xử lý trên thiết bị](i4u-cabin-live-concept.png)

- [Mở sơ đồ kiến trúc dạng SVG](i4u-cabin-live-architecture.svg)
- Sơ đồ và wireframe Mermaid/text bên dưới là bản đặc tả dễ đọc; hình concept là minh họa thiết kế, không phải screenshot ứng dụng thật.

**Có nền tảng phù hợp để tiến hóa Cabin, nhưng chưa có một “AI meeting / Dharma live copilot” hoàn chỉnh.** Cabin đã có luồng PCM/STT, caption, phiên lưu cục bộ, WAV/journal, pause/resume và review. Tipiṭaka có SQLite cục bộ, tìm kiếm/đọc, reference ổn định và `TipitakaSourceAnchor`/resolver. Mối nối đúng là một lớp “Live Insight” độc lập chạy *sau* transcript, có thể bật/tắt theo phiên — không viết lại Cabin, không chặn caption và không sửa trực tiếp nội dung kinh.

Đề xuất sản phẩm: **một Cabin, hai lăng kính**:

1. **Họp / lớp học** — biên bản có cấu trúc: chủ đề, quyết định, việc cần làm, người phụ trách, mốc thời gian; mọi ý đều bấm về câu transcript và thời điểm gốc.
2. **Pháp thoại** — nhận diện chủ đề đang được giảng, tra các đoạn kinh *có khả năng liên quan* trong Tipiṭaka đã cài, mở đúng đoạn để người nghe tự đối chiếu; không khẳng định đó là trích dẫn nếu chưa khớp nguồn chính xác.

Điểm khác biệt nên theo đuổi: **“nghe → hiểu → kiểm chứng nguồn → quay lại đúng khoảnh khắc”**, thay vì chỉ “ghi âm rồi sinh một bản tóm tắt”.

## Rà soát tài liệu và mã hiện hữu

| Nền tảng | Bằng chứng trong repo | Có thể tận dụng | Ranh giới / việc còn thiếu |
|---|---|---|---|
| Cabin live + capture | `lib/features/cabin/screens/live_cabin_screen.dart`, `SttsCabinService`, `CabinAudioSource`; `docs/adr/0039-cabin-system-audio.md` | mic/PCM và một số nền tảng thu âm hệ thống; caption, dịch, pause/stop | ADR-0039 còn nhắc các cổng nghiệm thu thiết bị/overlay/capture. Không coi system audio hoạt động đồng đều trên mọi app/OS; tôn trọng consent và DRM. |
| Phiên và transcript | `CabinSessionRecorder`, `CabinSessionStore`, `CabinTranscriptEntry`, `CabinSessionReviewScreen`; ADR-0061 | WAV/journal local, timestamp offset, sửa/xóa, recovery, review | Ghi âm là lựa chọn riêng tư; mặc định tiếp tục tắt nếu đang tắt. Summary và gợi ý phải là lớp dữ liệu dẫn xuất, không ghi đè lời gốc. |
| STT offline | `docs/project/PLAN.md` §PLAN-023, `docs/Bangiao/bangiao_sherpa_wp4_live_stt.md`, `SherpaModelManager` | Routing/model cục bộ và khả năng xử lý offline đã được mô tả/đưa vào codebase | PLAN-023 vẫn ghi “done (chờ CI + nghiệm thu máy)” trong tài liệu; phân biệt code có mặt với thiết bị đã được nghiệm thu. Tiếng Việt là simulated streaming theo VAD, không phải token-by-token. |
| Meetily | `PROMPT_AGENT_MEETILY_SHERPA.md`, `packages/in4up_stt/lib/meetily/meetily_adapter.dart`, `MeetilyRustDiarizationService` | Adapter dữ liệu Meetily→model STT và seam diarization là tài liệu tham khảo | Bridge Rust chưa sẵn sàng; code hiện fallback heuristic. Không chờ, không gọi adapter stub là Meetily đang chạy, không để sự tồn tại của nhánh/PoC cũ trở thành phụ thuộc sản phẩm. |
| Pháp thoại/Drive | ADR-0022, PLAN-042 | Định danh nội dung, tiến độ riêng, metadata, nghe từ Drive; ưu tiên P1 có code, P2–P5 còn proposed theo ADR | Nguồn Drive và Cabin Live transcript là hai đường khác nhau. Không giả định mọi bài có transcript hoặc quyền tải xuống; lấy audio/stt chỉ theo hành động rõ ràng. |
| Tipiṭaka | `docs/tipitaka_database.md`, `TipitakaSourceResolver`, `TipitakaSourceAnchor`, `TipitakaDb` | DB local/offline, book/segment/reference, mở vị trí đã neo và fallback sau khi đổi DB | DB asset là demo nhỏ, không phải toàn bộ Tam Tạng. Kết quả phụ thuộc bộ kinh/ngôn ngữ thực sự đã nhập; không được trình bày “không tìm thấy trong DB” thành “kinh không có”. |
| AI refine OCR (đã có) | `lib/features/ocr/ocr_ai_refine_service.dart`, `ocr_result_dialog.dart`, `test/ocr/ocr_ai_refine_test.dart`, PSRC-209 | Dùng provider/model/routing AI hiện có; OpenAI-compatible backend, chẩn đoán thiếu cấu hình, chunk văn bản, giữ cấu trúc dòng; người dùng bấm chủ động và có thể xem lại bản trước AI | Chỉ gắn với preview OCR hiện tại; output là chuỗi, review/diff chủ yếu nằm trong state dialog; planner/prompt được thiết kế cho OCR chứ không đủ cho ASR transcript. Nên tách shared runtime/proposal contract trước, giữ adapter/policy riêng. |
| DPD Pāḷi | ADR-0097 | Lookup Pāḷi ngoại tuyến theo yêu cầu, có provenance/license | Đây là từ điển Pāḷi, không phải bộ tìm kiếm/đối chiếu nội dung pháp thoại; không dùng định nghĩa DPD để chứng minh câu trích dẫn. |

### Mức độ phù hợp

- **Họp + tóm tắt:** phù hợp cao cho MVP ở tầng transcript/journal; tóm tắt còn cần engine/model, schema và UX review.
- **Pháp thoại + gợi ý kinh:** phù hợp về mặt cấu trúc dữ liệu và nguyên tắc local-first, nhưng chất lượng “tìm liên quan” chưa được chứng minh. Cần pipeline retrieval riêng, benchmark với bài giảng thật và khả năng chỉ hiện gợi ý có bằng chứng.
- **Meetily:** nên xem là nguồn ý tưởng/adapter tham khảo; không đặt dependency vào Rust/Meetily cho phiên bản đầu.

## Sơ đồ 1 — hai chế độ, một luồng gốc

```mermaid
flowchart LR
  A[Mic / nguồn âm thanh được phép] --> B[Cabin Capture + PCM]
  B --> C[STT live]
  C --> D[Raw transcript bất biến<br/>entryId + timecode]
  D --> E[Caption + dịch v0 tức thời<br/>gắn nhãn sơ bộ]
  D --> F{AI rà bật?}
  F -->|Không| E
  F -->|Có| G[Buffer câu đã final<br/>+ context giới hạn]
  G --> H[Đề xuất revision + diff<br/>không ghi đè raw]
  H --> I{Độ rủi ro / chế độ}
  I -->|Cần duyệt| J[Người dùng accept / sửa / bỏ]
  I -->|Auto-apply opt-in<br/>rủi ro thấp| K[Working transcript revision]
  I -->|Không chắc| L[Giữ nguyên, đánh dấu chưa rõ]
  J --> M[Revision được chọn]
  K --> M
  M --> N[Dịch v1 khóa vào sourceRevisionId]
  D --> O{Buổi kết thúc}
  N --> O
  O --> P[Đối chiếu STT gốc ↔ AI ↔ bản chốt]
  P --> Q[Hỏi AI sửa đoạn / nghe lại / undo]
  P --> R[Insight: họp hoặc pháp thoại]
  R --> S[Tipiṭaka retrieval có provenance]
  P --> T[Export do người dùng yêu cầu]
```

**Bất biến:** STT/caption không chờ insight. Lỗi model, DB thiếu, mất mạng, hoặc trễ retrieval không được làm dừng Cabin. Transcript gốc, bản dịch và nội dung insight là các lớp riêng.

## Sơ đồ 2 — màn hình trong phiên (wireframe)

```text
┌────────────────────── CABIN LIVE ─────────────────────┐
│ ● ĐANG NGHE   00:18:42     VI → VI     [Tạm dừng] [■] │
│ Nguồn: Mic  ·  Insight: Pháp thoại  ·  riêng tư: Máy  │
├───────────────────────────────┬────────────────────────┤
│ LỜI ĐANG NGHE                 │ GỢI Ý KINH ĐIỂN       │
│                               │                        │
│ “Khi tâm có chánh niệm,       │ Có thể liên quan · 78% │
│  hành giả nhận biết…”         │ Satipaṭṭhāna Sutta     │
│                               │ MN 10 · đoạn …         │
│ Bản gốc · 00:18:31            │ [Xem ngữ cảnh] [Mở]    │
│ [Caption tiếp tục chạy...]    │                        │
│                               │ Đối chiếu được: cụm    │
│                               │ “quán thân…”           │
├───────────────────────────────┴────────────────────────┤
│ [Transcript] [Insights 3] [Tắt gợi ý]  ·  Ghi âm: Tắt │
└────────────────────────────────────────────────────────┘
```

```text
┌────────────── REVIEW SAU BUỔI HỌP ─────────────────────┐
│ Tóm tắt nháp · 42 phút · 3 người (speaker chưa xác nhận)│
│                                                       │
│ CHỦ ĐỀ                                               │
│ • Kế hoạch quý tới                         [12:10 ↗] │
│                                                       │
│ QUYẾT ĐỊNH                                            │
│ • Thử nghiệm phương án B trong 2 tuần       [24:36 ↗] │
│                                                       │
│ VIỆC CẦN LÀM                                          │
│ □ “Gửi bản dự toán” · người phụ trách: chưa rõ [31:02]│
│                                                       │
│ [Sửa] [Chấp nhận mục đã chọn] [Xuất biên bản…]       │
│ Không có nội dung nào được gửi đi nếu chưa chọn.      │
└───────────────────────────────────────────────────────┘
```

Các nội dung trên là ví dụ wireframe, không phải nội dung đã sinh/tìm từ DB của dự án.

## Sơ đồ dữ liệu đề xuất

```text
CabinSession (đã có)
  ├─ transcript journal (nguồn sự thật; immutable về mặt lịch sử, có event sửa/xóa)
  ├─ audio WAV (tùy chọn, local, user-controlled)
  └─ LiveInsightBundle (mới; dẫn xuất, xóa/tạo lại độc lập)
       ├─ schemaVersion, sessionId, createdAt, mode, engine/model provenance
       ├─ summaryBlocks[]
       │    ├─ kind: topic | decision | action | open_question
       │    ├─ text, confidence, reviewState: draft | accepted | edited | rejected
       │    └─ evidence: entryId + startMs + endMs (một hoặc nhiều)
       ├─ speakers[]: id, optional user label, diarization method/confidence
       └─ dhammaMatches[]
            ├─ queryConcept, status: candidate | opened | dismissed
            ├─ TipitakaSourceAnchor (book/segment/reference/database identity)
            ├─ matched passage excerpt + match method + rank (không chỉ “AI score”)
            └─ quoteVerified: false mặc định; true chỉ sau so khớp văn bản/xác nhận
```

Không đưa audio, đường dẫn thiết bị, hay journal riêng tư vào cloud sync mặc định. Nếu sau này có đồng bộ transcript/insight, phải có consent riêng, giải thích dữ liệu nào được gửi và cách xóa.

## “Gợi ý kinh” — cách làm đáng tin cậy

1. **Lấy câu STT đã chốt**, không truy vấn mỗi token/partial; buffer khoảng 20–60 giây, khử câu lặp và giữ timestamp.
2. **Sinh truy vấn minh bạch:** trích cụm chủ đề/cụm Pāḷi/cụm Việt. Nếu dùng LLM để mở rộng truy vấn, giữ cả câu truy vấn gốc và từ khóa mở rộng; không coi phần mở rộng là lời giảng hay kinh văn.
3. **Tìm cục bộ trước:** full-text/text search trên Tipiṭaka DB đã cài; xếp hạng theo cụm từ/độ gần/ngữ cảnh. Semantic embedding là pha sau, chỉ khi index local, provenance và chất lượng được đo.
4. **Hiện thẻ candidate** với tên sách, reference, ngôn ngữ đoạn, trích đoạn đủ ngữ cảnh, lý do khớp (“có cụm…”, “chủ đề…”), và nút mở reader tại đúng anchor. Dùng `TipitakaSourceAnchor`/`TipitakaSourceResolver` thay vì chỉ lưu index hàng.
5. **Không khẳng định tương đương/trích dẫn** nếu chưa thấy đoạn khớp trực tiếp. Gắn nhãn “Có thể liên quan”, “DB chưa có bản dịch VI”, hoặc “Không có dữ liệu trong bộ Tipiṭaka hiện cài”. Hạn chế thẻ, ví dụ tối đa 3 mỗi cửa sổ, để không biến pháp thoại thành dòng thông báo.
6. **Người nghe phản hồi:** mở, bỏ qua, đánh dấu đúng/sai. Các phản hồi trở thành dữ liệu đánh giá offline, không tự sửa kinh văn.

## Họp — tóm tắt có chứng cứ

- Tạo **draft** theo nhóm: chủ đề, quyết định, việc cần làm, câu hỏi mở. Mỗi bullet phải mở về transcript/timecode.
- Không suy đoán tên người giao việc, deadline, hay speaker. Hiển thị “chưa xác định” nếu transcript không đủ; phân speaker chỉ là gợi ý cho tới khi người dùng sửa.
- Cho người dùng sửa/accept/reject từng bullet; lưu event/phiên bản để bản nháp mới không ghi đè chỉnh sửa đã duyệt.
- “Xuất biên bản” chỉ khi người dùng bấm rõ ràng. Định dạng TXT/Markdown trước; PDF/Docs/Drive là tích hợp sau.
- Tóm tắt họp là use-case riêng nhưng nên chạy qua shared AI runtime/provider đã cấu hình mà OCR refine đang dùng; dùng `MeetingSummaryAdapter`/prompt và review schema riêng. Route cloud cần consent trước khi gửi transcript; **không quảng cáo tóm tắt offline** cho tới khi model thực được chọn và benchmark.

## Meetily: tham khảo, không phụ thuộc

Trong repo có `MeetilyAdapter` chuyển `MeetilyResult` sang `SttResult` và placeholder `MeetilyRustDiarizationService` tự fallback `HeuristicDiarizationService`; tài liệu `PROMPT_AGENT_MEETILY_SHERPA.md` còn mô tả hợp đồng Rust/diarization/waveform. Điều này là **seam và bài học kiến trúc**, không phải tích hợp Meetily khả dụng. Nên giữ tầng app với interface riêng như `InsightGenerator`, `TipitakaRetriever`, `SpeakerLabeler`; sau này nếu Meetily tiếp tục và license/maintenance/bridge phù hợp thì mới viết adapter có test. MVP chạy bằng engine STT và local search sẵn có, bỏ qua Meetily Rust.

## Lộ trình đề xuất (cổng an toàn trước, không gom một lần)

| Pha | Phạm vi | Tiêu chí qua cổng |
|---|---|---|
| 0 — Discovery/QA | Xác nhận `SttsCabinService` start/stop hiện tại trên thiết bị; rà model, locale, database thật và quyền; định nghĩa 20–30 ví dụ kiểm thử | Có matrix nền tảng/engine, dữ liệu benchmark hợp pháp và privacy story được duyệt |
| 1 — Evidence rails | Chuẩn hóa `entryId → timestamp`, source links; insight bundle draft, không AI; jump-back từ thẻ về đúng caption | Không mất/sửa transcript gốc; 100% thẻ có evidence hoặc bị chặn; CI + restart/recovery tests |
| 2 — Meeting notes beta | Tóm tắt theo prompt/model đã chọn, async, giới hạn batch; review/edit; export Markdown | Benchmark độ đúng trên cuộc họp có consent; đo sai quyết định/tác vụ; không gán speaker/deadline không có căn cứ |
| 3 — Tipitaka retrieval | Truy vấn full text DB đã cài, anchor chính xác, candidate labeling và feedback | Bộ gold set được người hiểu kinh duyệt; precision/false-positive đo theo ngôn ngữ/bộ DB; fallback khi DB demo/thiếu |
| 4 — Dharma live beta | Tích hợp panel “Có thể liên quan”, nút mở tại reference, cấu hình tắt/mức nhẹ; cache truy vấn theo session | QA pháp thoại dài, thiết bị nhiệt/pin, không chặn caption, provenance hiển thị rõ |
| 5 — Nâng cấp tùy chọn | Diarization tốt hơn, embeddings local, Google Drive/catalog, export Docs/Drive sau consent | Benchmark/licensing/platform QA riêng; không khóa luồng core vào một provider |

**MVP nên làm trước:** Pha 1 rồi Meeting notes beta *hoặc* retrieval Tipiṭaka trên tập nhỏ được tuyển chọn. Đừng làm đồng thời model diarization, cloud AI, live recommendations, full Drive sync và UI redesign.

## Rủi ro và câu hỏi cần chủ dự án chốt

- Ngôn ngữ MVP của họp/pháp thoại: chỉ tiếng Việt, hay Việt + Anh?
- Chấp thuận tái dùng provider/model/routing AI hiện có của OCR refine qua shared runtime cho các tác vụ Cabin? Đề xuất: có, nhưng consent riêng theo tác vụ; tóm tắt họp và hiệu chỉnh transcript cần adapter/prompt riêng. Nếu route cloud, hỏi trước khi gửi transcript.
- “Nghe pháp thoại” là mic trong phòng, audio file/Drive, hay system-audio capture từ app khác? Mỗi nguồn có giới hạn/quyền khác nhau.
- Tipiṭaka sẽ lấy từ database nào được cài trên thiết bị? Bản demo hiện tại không đại diện đầy đủ canon.
- Ghi âm/transcript mặc định: hiện trạng cabin, chính sách tắt mặc định, thời hạn lưu, người dùng có cần xóa audio nhưng giữ ghi chú không?
- Có cần phân speaker? Nếu có, cho phép sửa tên; heuristic silence-gap không đủ để khẳng định danh tính người nói.

## Tiêu chí thành công sản phẩm

1. Caption vẫn đến trước, không bị insight làm chậm; insight có trạng thái đang phân tích/thử lại/tắt rõ.
2. Mỗi tóm tắt/gợi ý có đường về bằng chứng gốc; không có citation “mồ côi”.
3. Tipiṭaka candidate nói rõ nguồn và độ khớp; một kết quả sai dễ bị loại và không được lan thành “lời Phật dạy”.
4. Mọi lưu, ghi âm, export, cloud send là hành vi nhìn thấy và có thể thu hồi/xóa.
5. Chạy được khi offline; tính năng thiếu model/DB suy giảm an toàn, không giả lập kết quả.

## Tài liệu đã rà

- `docs/adr/0039-cabin-system-audio.md`
- `docs/adr/0061-cabin-local-record-and-replay.md`
- `docs/adr/0053-cabin-recall-source-links.md`
- `docs/adr/0022-phap-thoai-drive-danh-tinh-noi-dung.md`
- `docs/plans/PLAN-042-phap-thoai-drive-tich-hop.md`
- `docs/adr/0097-dpd-pali-lookup-in-tipitaka.md`
- `docs/tipitaka_database.md`, `docs/tipitaka-book-integration.md`
- `docs/project/PLAN.md` §PLAN-023; `docs/Bangiao/bangiao_sherpa_wp4_live_stt.md`
- `PROMPT_AGENT_MEETILY_SHERPA.md`
- `lib/features/ocr/ocr_ai_refine_service.dart`, `lib/features/ocr/ocr_result_dialog.dart`, `test/ocr/ocr_ai_refine_test.dart`, `docs/adr/0075-ocr-scripts-and-immutable-study-sources.md`
- `lib/features/cabin/screens/live_cabin_screen.dart`, `lib/features/cabin/services/stts_cabin_service.dart`, `lib/features/cabin/services/cabin_session_recorder.dart`, `lib/features/tipitaka/services/tipitaka_source_resolver.dart`
- `packages/in4up_stt/lib/meetily/meetily_adapter.dart`, `packages/in4up_stt/lib/diarization/diarization_service.dart`
