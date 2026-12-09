# PLAN — Milestone & Kế hoạch dự án

> Milestone đổi trạng thái theo luật GOVERNANCE.md (status-only + append).
> "Kế hoạch mới" ở cuối file là nơi tiếp nhận ý tưởng từ người sở hữu.

## Milestone

### M0 — Hạ tầng kiến thức (schema + chuẩn hóa + migrate) · ✅ done 2026-08-20
- MVA-T1, MVA-T2, MVA-T3 — CI xanh, ADR-0001, skill ci-red-debugging.
- Lịch sử:
  - 2026-08-20 | doing→done | agent | CI runs 32287539067/32293474036/32302871487

### M1 — Pipeline & Vận hành ghi nhớ · ✅ done 2026-08-20
- MVA-T4 ✅ (TextPipeline + isolate worker — nền cho T5/T7).
- MVA-T5 ✅ (compaction + store append-only + worker op — 2026-08-20).
- MVA-T6 ✅ (lifecycle engine — 2026-08-20).
- Đầu ra kiểm chứng: AT4, AT5 (mục 9 bàn giao).
- Lịch sử:
  - 2026-08-20 | doing→done | agent | CI runs 32358239999/32371603413/32380422644

### M2 — Trí tuệ gợi ý · ✅ done 2026-08-20
- MVA-T7 ✅ + MVA-T8 ✅ (Chat grounding — 2026-08-20).
- Lịch sử:
  - 2026-08-20 | todo→done | agent | CI runs 32381534996/32382509679
- Đầu ra kiểm chứng: AT2, AT3, AT6 (mục 9).

### M3 — Phạm vi P2+ · 📌 out-of-scope (theo bàn giao)
- Embedding, vector DB, LLM summarizer tự động, fine-tune GGUF,
  knowledge graph UI. KHÔNG làm trong giai đoạn này — mở lại bằng ADR mới.

## Acceptance Test bàn giao (mục 9) — theo dõi

| AT | Nội dung | Trạng thái |
|---|---|---|
| AT1 | 1 từ gặp ở PDF + audio → 1 unit, 2 evidence, reopen đúng | 🔶 mô hình hỗ trợ ✓; kịch bản e2e chờ INTEGRATE-1 |
| AT2 | Giống chữ khác nghĩa không tự merge | ✅ phủ bởi unit test T1 |
| AT3 | Web đổi nội dung → phát hiện "nguồn đã đổi" | 🔶 phần cơ chế (verifyAgainst) ✅; phần UI còn thiếu |
| AT4 | Đổi tokenizer → unitId & lịch sử KHÔNG đổi | ✅ phủ bởi unit test T1/T3 |
| AT5 | 2 thiết bị conflict → không nhân đôi/mất | 🔶 resolver ✅; tích hợp sync còn thiếu |
| AT6 | Xóa nguồn PDF → xử lý evidence theo policy | 📋 (chờ INTEGRATE-1 + policy xóa ADR mới) |
| AT7 | Tắt AI/GGUF → 4 luồng vẫn chạy | 🔶 OfflineQuoteFirstModel ✓ (không phụ thuộc model); e2e chờ INTEGRATE-1 |
| AT8 | Audio 0.3x + isolate nặng → không giật | 🔶 kiến trúc isolate ✓; đo trên máy thật khi INTEGRATE-1 |

## Trạng thái lineage (LINEAGE-1 done)

- main = vipsound (417-commit lineage) + governance — mọi session mới tự kế thừa.
- Knowledge-work (8/8 task) nằm trên `arena/01a019bb-in4up` — vào main qua INTEGRATE-1.
- Đồng bộ governance-mới-nhất lên main (khi cần):
  `git checkout main && git pull && git checkout origin/arena/01a019bb-in4up -- docs/project docs/GOVERNANCE.md docs/skills AGENTS.md && git commit -m "docs(governance): sync snapshot" && git push origin main`

## Kế hoạch mới (tiếp nhận từ người sở hữu)

> TEMPLATE khi thêm:
> ```
> ### PLAN-<số> — <tên>
> - Nguồn: người sở hữu (YYYY-MM-DD, qua agent <session>/trực tiếp)
> - Trạng thái: proposed
> - Milestone đề xuất: M?
> - Chi tiết: <mô tả>
> - Lịch sử:
>   - YYYY-MM-DD | created | ...
> ```

### PLAN-001 — Bubble TTS cho audio karaoke + đọc
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M2+ / M3
- Chi tiết:
  - Tương tự bubble wordlist đã làm (persistent playback + floating round bubble mute + auto-hide 4s + hide khi quay lại wordlist)
  - Áp dụng cho tab Nghe (audio kèm chữ karaoke): bubble hiển thị chế độ karaoke nhiều chế độ (1 chữ hiện thời, 1 dòng hiện thời, full), có thể draggable, tap để mute, auto-hide sau vài giây
  - Tương tự cho tab Đọc TTS: bubble đọc văn bản, hiện dòng đang đọc, tap mute, auto-hide
  - Yêu cầu: playback không dừng khi đổi tab, bubble chỉ hiện khi không ở tab gốc
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | ý tưởng từ issue 4

### PLAN-002 — Đánh giá hàng loạt từ vựng trong tab Đọc (pen + tray màu)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M2
- Chi tiết:
  - Trong tab Đọc, đánh giá dễ/vừa/khó/rất khó thủ công từng từ rất lâu
  - Thêm chế độ đánh giá hàng loạt: tay như cây bút, có khay màu tương ứng dễ (xanh), vừa (vàng), khó (cam), rất khó (xám/đỏ)
  - Khi chạm vào khay màu loại nào thì sau đó chỉ cần vẽ chạm lên từ nào thì nó lây chuyển qua thuộc tính đó luôn rất nhanh
  - Cần: bulk update trong VocabularyProvider, HapticFeedback, undo, hiệu ứng lây màu
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 5

### PLAN-003 — Mô hình 4 mức độ thành thạo đề xuất (tư vấn)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound) + tư vấn agent
- Trạng thái: proposed
- Milestone đề xuất: M2
- Chi tiết:
  - Đề xuất gốc:
    - Dễ: hiểu + nhận diện khi nghe + có thể phát âm
    - Vừa: hiểu + nhận ra âm thanh mà không viết hay phát âm được
    - Khó: hiểu + viết mà không phát âm được
    - Rất khó: không được tất cả = vùng mù (blind spot)
  - Tư vấn thêm:
    - Nên tách 4 kỹ năng SM-2 hiện có (Hiểu-Nghe-Đọc-Viết) nhưng gộp vào UI 4 mức để dễ thao tác nhanh
    - Dễ = mastery cao + listen/understand/read/write đều >0.7
    - Vừa = hiểu + nghe được nhưng recall viết/yếu phát âm → gợi ý luyện viết + shadowing
    - Khó = hiểu + viết được nhưng nghe/phát âm yếu → gợi ý luyện nghe + shadowing
    - Rất khó = blind spot → đưa vào review ưu tiên, SM-2 due
    - Không nên gộp thành 1 điểm số duy nhất (vi phạm golden rule AGENTS.md Rule 2) — giữ 4 skill SM-2 tách biệt trong model, chỉ gộp ở lớp UI đánh giá nhanh
    - Thêm bulk evaluation (PLAN-002) sẽ map vào 4 mức này
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 6

### PLAN-004 — Thêm hàng loạt câu/cụm vào wordlist kèm chủ đề
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M2
- Chi tiết:
  - Bổ sung vào phần thêm hàng loạt vào wordlist: có thể chọn cả nhiều câu hay nhiều cụm thêm vô một lần luôn
  - Có thể thêm chủ đề cho cả cụm/đoạn đó (topic batch)
  - UI: WordImportSheet mở rộng — chọn nhiều dòng, detect type (phrase/sentence), nhập topic chung, saveDecomposeResults
  - Lưu context từ story nếu đang đọc
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 7

### PLAN-005 — Hoàn thiện merge 630 không mất cũ
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M0-M2 INTEGRATE-1
- Chi tiết:
  - Issue 1: đen màn hình khi AI doc + thêm Cloud → fix TextProvider._parsePlainText luôn tạo id mới, resetTranslationForNewDocument(), try-catch analyzedLines, CloudPickerSheet try-catch + snackbar
  - Issue 2: bản dịch cũ chưa lưu → TextLibraryEntry thêm translations field Map<lang, List>, TextProvider.applySavedTranslations() + saveCurrentTranslationsToCloud() auto sau translateAll, load từ Firestore + Hive fallback
  - Issue 3: phần Viết mất AI chấm điểm sau merge → đảm bảo WriteStudioScreen giữ _buildAiReviewCard, _buildRewriteAiReviewCard, _buildSummaryAiReviewCard (2 tầng local + AI local), không xóa
  - Quy trình merge trọn vẹn: theo GOVERNANCE.md rule 4b — không rewrite main, dùng path-checkout sync snapshot: `git checkout origin/arena/01a019bb-in4up -- docs/project docs/GOVERNANCE.md docs/skills AGENTS.md`, commit nhỏ, push ngay, dùng ci_check.sh để tự check CI đỏ, không clean build (giữ cache)
  - Checklist: sau merge chạy `docs/skills/ci-red-debugging/scripts/ci_check.sh` để xác nhận analyze xanh, test xanh, không mất file .bin verification >1MB
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue 8 + handover SECTION1+2


### PLAN-006 — Check chéo đa chiều Hiểu ↔ Nghe ↔ Viết (cross-modal mastery)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M2 / M3 (sau INTEGRATE-1)
- Chi tiết:
  - Nguyên lý: Hiểu nối với âm thanh 2 chiều qua lại, âm thanh nối với chữ viết 2 chiều, mở rộng hiểu nối với chữ viết 2 chiều → ma trận 3x3 = 9 hướng kiểm tra nhanh cho 1 từ/cụm/câu
  - Các chế độ check nhanh đề xuất (tận dụng pipeline đã có):
    - **Hiểu → Nghe (mô tả nghĩa → nói từ):** hiện nghĩa/định nghĩa → user phải nói được từ/cụm đó càng sớm càng tốt, STT (whisper.cpp / sherpa streaming) check đúng đáp án → pass. Nếu sai, AI gợi ý như phần Viết (summary + action_items)
    - **Nghe → Hiểu (nghe từ → mô tả nghĩa):** phát âm từ → user phải mô tả nghĩa bằng lời nói (STT) hoặc gõ, AI chấm điểm như đã có ở WriteStudio (summary + topics + grammar)
    - **Nghe → Viết (nghe → gõ / viết tay):** nghe từ/câu → gõ lại hoặc dùng Android pen viết xuống, AI chấm chính tả + thứ tự + gợi ý tức thì
    - **Viết → Nghe (thấy từ → đọc đúng):** hiện từ → user đọc, STT check phát âm + shadowing score
    - **Hiểu ↔ Viết:** cho nghĩa → viết câu chứa từ đó, hoặc cho câu → tóm tắt ý → AI chấm như rewrite/summary hiện tại
  - Mục đích: hình thành đa chiều thông tin, thông suốt mọi khía cạnh của từ/cụm, làm chủ hoàn toàn (mastery)
  - Kiến trúc:
    - Tận dụng `VadWhisperPipeline` + `SttServiceFacade` đã có cho STT check
    - Tận dụng `AiServiceFacade` (local GGUF) cho chấm điểm mô tả nghĩa / viết
    - Mỗi lượt check là 1 `ReviewEvent` append-only → đưa vào SM-2 lifecycle (MVA-T5/T6) để tính Attention Score
    - UI: thêm tab `ReviewTab` mở rộng với 9 nút chế độ, mỗi chế độ có bubble riêng (kế thừa PLAN-001)
  - Tư vấn agent:
    - Ý tưởng rất đúng với khoa học ghi nhớ: **cross-modal retrieval** mạnh hơn single-modal. Nên làm!
    - Không nên làm 9 chế độ cùng lúc — bắt đầu với 4 cốt lõi: Hiểu→Nói, Nghe→Hiểu, Nghe→Viết, Nhìn→Nói (đã có 70% nền)
    - Thêm pen viết tay là điểm mạnh trên tablet — cần lưu ý `RECORD_AUDIO` + `WRITE_EXTERNAL_STORAGE` đã có, và cần thêm `android:largeHeap`
    - Tránh OOM: mỗi lần check chỉ load 1 từ/cụm, không load cả list, dùng singleton TTS/STT pointer
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 1 + tư vấn agent

### PLAN-007 — Tab Viết mở rộng: nhật ký, sáng tác, bóng đổ (trace writing)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: proposed
- Milestone đề xuất: M3
- Chi tiết:
  - Thêm vào tab Viết:
    - **Nhật ký / sáng tác / viết văn:** user viết tự do, có gợi ý AI nếu không rành tiếng Anh thì cứ viết tiếng Việt rồi AI chuyển hoặc dạy cách chuyển sang tiếng Anh
    - **Gợi ý bằng từ khóa:** AI đưa 3-5 từ khóa, user viết đoạn văn chứa chúng
    - **Bóng đổ / trace writing:** hiện chữ xám mờ (ghost text) rồi user viết theo dấu chân chữ viết ấy — như luyện chữ
    - **Dịch Việt→Anh có hướng dẫn:** user viết tiếng Việt → AI local (gemma GGUF) chuyển sang tiếng Anh + giải thích từng bước chuyển (grammar pattern, subject/verb/object) như đã có ở `_buildAiReviewCard`
  - Kiến trúc:
    - Tận dụng `WritingAssignment` + `WritingDraftStore` đã có
    - Thêm `WritingTaskType.journal`, `WritingTaskType.composition`, `WritingTaskType.trace`
    - Ghost text dùng `TextStyle(color: Colors.white.withAlpha(60))` + `Stack` + `TextField` transparent overlay
    - AI Việt→Anh dùng `AiServiceFacade.analyzeSentence()` với prompt dạng `in4up_TRANSLATE_VI_EN` tương tự `in4up_WRITE_REVIEW`
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 2

### PLAN-008 — Sẵn sàng tích hợp sherpa (live stream, cabin dịch STS EL)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/019fe630-vipsound)
- Trạng thái: doing (VAD + TTS xong, còn Zipformer streaming + STS cabin)
- Milestone đề xuất: M3 — Sherpa Integration
- Chi tiết:
  - **Mục tiêu:** Live Streaming STT + Speech Translation (STS) cabin:
    - Sound EL (English Listening) → text ngôn ngữ đích (VI/EN) hiện ra màn hình theo thời gian thực
    - Có lựa chọn phát âm thanh dịch nếu muốn (TTS via sherpa-onnx VITS/Piper)
    - Nhắc thông minh: ví dụ đeo tai nghe để tránh làm ồn phòng họp/lớp giảng (detect headphone plugged + show banner)
  - **Sẵn sàng hiện tại:**
    - `SherpaVadService` đã tạo singleton, absolute path, verification, chỉ load VAD module nhẹ 2-5MB
    - `VadWhisperPipeline` đã chạy trong Isolate, cleanup chunk ngay, tránh OOM
    - `ChunkAudioExtractor` + `VadPipelineIntegration` đã sẵn sàng cho chunk streaming
    - AndroidManifest đã thêm `RECORD_AUDIO`
    - Đã có `lib/features/vad/README_VAD_TTS_STREAMING.md` định hướng format: Whisper .bin, Sherpa .onnx
  - **Khi bạn đưa thông tin dự án có sẵn liên quan:**
    - Agent sẽ lấy tinh túy thừa kế: copy VAD model `silero_vad.onnx`, Zipformer/RNN-T streaming model, VITS TTS model vào `getApplicationDocumentsDirectory()/sherpa_vad_models/` với verification >1MB
    - Thay `EnergyVad` fallback bằng `sherpa_onnx.Vad` thật trong `_ensureInitialized()`
    - Thêm `SherpaSttStreamingService` singleton giữ Pointer C-struct (tránh re-init liên tục, tránh xung đột FFI với whisper.cpp)
    - Thêm `SttsCabinService` (Speech Translation): audio EL → Whisper/Sherpa STT → TranslationService → TTS (sherpa-onnx) → UI stream
    - UI: thêm `LiveCaptionBubble` (kế thừa bubble wordlist) hiển thị 1 chữ hiện thời / 1 dòng hiện thời / full transcript, có nút phát âm + nhắc đeo tai nghe
  - **Đề xuất hay hơn nếu có:**
    - Thay vì STS 2 bước (STT → Translation → TTS), thử **direct speech-to-speech translation** với sherpa-onnx nếu model có (giảm latency)
    - Dùng `sherpa_onnx` offline TTS trước (VITS) thay vì Google TTS để giữ offline hoàn toàn, phù hợp cabin họp
    - Thêm `auto_hide_banner` (đã có widget) để nhắc tai nghe: khi phát TTS mà không có headphone → hiện banner 3s
    - Triết lý bạn nói rất hay: đãi cát tìm đồng, đãi đồng tìm vàng, luyện thành ngọc/kim cương — nên đi theo lộ trình: **VAD (xong) → Live STT (streaming) → TTS (VITS) → STS cabin** mỗi bước 1 milestone, mỗi milestone có AT riêng, không gộp
  - **Checklist sẵn sàng:**
    - [x] VAD singleton + absolute path + verification
    - [x] Pipeline Isolate + cleanup
    - [x] RECORD_AUDIO permission
    - [x] Branch sherpa mẫu — `origin/arena/019fe27a-vipsound` (6d26aaa
      PoC + c614276 Strategy) đã fetch tham khảo; kế thừa từ trước ở 8c6ec9e
    - [x] Model .onnx trên local device (user không đưa lên GitHub vì nặng)
      — cách đặt: `<app documents>/sherpa_vad_models/silero_vad.onnx`
    - [x] Agent tích hợp `sherpa_onnx.Vad` THẬT — `SherpaVadCore`
      (in4up_stt, API v1.13.4 verify từ source k2-fsa) + SherpaVadService
      gọi Silero VAD trước, EnergyVad chỉ còn là fallback
    - [ ] User chạy trên thiết bị: push model → log "Silero VAD: N segments"
    - [x] TTS VITS/Piper — `SherpaPiperTtsCore` + `PiperTtsEngine` (SHERPA-002)
    - [ ] Zipformer streaming (step kế tiếp lộ trình)
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound | issue mới 3 + handover Section3
  - 2026-08-22 | VAD done (SHERPA-001, 4a50a77+cd9cccf) + TTS Piper done code (SHERPA-002) | agent arena/01a0251e-in4up | còn chờ build nghiệm thu + Zipformer streaming

### PLAN-009 — Học tinh hoa Google dịch cabin mới (Gemini 3.5 Live + Gemma Translator offline) → bộ vượt trội
- Nguồn: người sở hữu (2026-08-21) + web search Google 2026 + branch sherpa 019fe27a
- Trạng thái: proposed
- Milestone đề xuất: M3 — Sherpa Integration + Google Cabin Essence
- Chi tiết:
  - **Thông tin Google mới 2026 đã học (từ web search):**
    - **Gemini 3.5 Live Translate (09/06/2026):** model audio mới nhất, speech-to-speech near real-time 70+ ngôn ngữ, tự động detect không cần config tay, giữ nguyên intonation/pacing/pitch của người nói, generate liên tục (continuous) cân bằng giữa chờ context để tăng quality và dịch ngay để đồng bộ, chỉ chậm vài giây sau người nói, noise robustness cho môi trường ồn, dùng cho multilingual calls/meetings/lessons/broadcasts. Đang rollout: Gemini Live API + AI Studio (public preview), Google Meet private preview cho Workspace business, Google Translate app Android/iOS. Đối tác Grab test với 10M voice calls/tháng driver-traveler.
    - **Live Translate upgrade cho travelers (31/03/2026):** trong Google Translate app, Live Translate + Listening mode qua tai nghe, giữ emotional tone (vui, bực, thì thầm), xử lý idioms/slang/local expressions thay vì dịch từng từ, hỗ trợ 70+ languages, markets: US, India, Mexico beta 12/2025 → mở rộng FR, DE, IT, JP, ES, TH, UK.
    - **Gemma Translator offline (10/08/2026):** Raspberry Pi 5 + mic/speaker portable, chạy Gemma 4 E2B lightweight LLM, màn hình cảm ứng nhỏ hiện text, núm xoay chọn ngôn ngữ, nút push-to-talk, chassis in 3D, open-source trên GitHub, cho phép real-time voice translation không cần WiFi/cellular. Khác Timekettle Fluentalk T1 ở chỗ open-source + hardware rẻ → mở cửa cho creators/startups.
    - **TranslateGemma (15/01/2026):** family open translation models trên Gemma 3, 4B/12B/27B, 55 ngôn ngữ, SFT trên parallel data human + synthetic từ Gemini + RL phase, 12B vượt Gemma 3 27B với <50% params, giữ multimodal (dịch text trong ảnh).
    - **Google Meet speech translation GA (27/01/2026):** general availability cho business, bidirectional EN <-> ES, FR, DE, PT, IT, dubbed audio đè lên giọng gốc mô phỏng tone/cadence, 1 language pair per meeting, không có trong recording, admin ON by default. Với Gemini 3.5 private preview: 70+ languages, 2000+ combos trong 1 meeting (trước chỉ EN<->X).
  - **Tinh hoa sẵn có của mình (đã có):**
    - Whisper.cpp offline .bin GGML q4_0 (37MB) đã chạy, VAD pipeline đã xong (SherpaVadService singleton absolute path, ChunkAudioExtractor lazy delete ngay, VadWhisperPipeline Isolate + offset corrector)
    - Sherpa-ONNX spike PoC từ branch 019fe27a (6d26aaa): SherpaSttEngine OfflineRecognizer + OnlineRecognizer, Strategy Pattern, registry SttEngineType.sherpa, model .onnx nhẹ 2-5MB VAD
    - Wordlist bubble persistent playback đã làm (draggable, auto-hide 4s, tap mute, hide khi về tab gốc) — kế thừa cho karaoke bubble
    - Cross-modal mastery PLAN-006 (Hiểu↔Nghe↔Viết 9 hướng) + bulk evaluation pen+tray màu PLAN-002
  - **Tích hợp thành bộ vượt trội (đề xuất):**
    - **Offline-first như Gemma Translator:** dùng sherpa_onnx VAD (2-5MB) + Whisper tiny q4_0 (37MB) cho file → LRC karaoke, sherpa streaming Zipformer cho live mic (<100ms), TranslateGemma 4B cho text translation 55 languages (thay Google Free/Libre/MyMemory), VITS/Piper TTS cho output → chạy hoàn toàn offline trên tablet ARM64, giống Gemma Translator open-source trên Pi5
    - **Online-enhanced như Gemini 3.5 Live:** khi có mạng, switch sang Gemini Live API để có tone/emotion preservation, 70+ languages, continuous generation (không turn-by-turn), noise robustness, auto detect
    - **Cabin mode như Google Meet + Cabin AI:** UI side-by-side (original | translation) + dubbed audio giữ tone, listening mode (đưa phone lên tai như call thường) + headphone mode, per-viewer language setting, 1 pair per meeting nhưng hỗ trợ 2000+ combos khi dùng Gemini 3.5, reminder đeo tai nghe (auto_hide_banner) khi phát TTS mà không có headphone để tránh ồn phòng họp/lớp
    - **Học thêm cho cộng đồng:** open-source model paths, dynamic download (giống SttModelManager) thay vì đóng gói APK tránh phình, giữ Pointer singleton tránh xung đột FFI whisper.cpp + sherpa_onnx, cung cấp STL 3D print chassis như Gemma Translator để makers tự build device dịch offline giá rẻ
  - **Lộ trình đãi cát tìm vàng:**
    - VAD (xong) → Live STT streaming (Zipformer) → TTS VITS → TranslateGemma 4B → STS cabin (STT→Translation→TTS) → S2S direct nếu có model → bundle thành In4Up Super Translator Device (tablet + bubble karaoke 1 chữ/1 dòng/full)
    - Mỗi bước có AT riêng, không gộp, CI check qua `ci_check.sh`
- Lịch sử:
  - 2026-08-21 | created | owner via arena/019fe630-vipsound + agent web search | học Google cabin mới + sherpa branch 27
  - 2026-08-22 | lộ trình step "TTS VITS" done (code) | agent arena/01a0251e-in4up | SHERPA-002 — Piper offline hoàn toàn; step kế: Zipformer streaming live STT
### PLAN-010 — Tab Đọc: chủ đề + ngôn ngữ xuyên suốt lưu từ (READ-630-01/02)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/01a0251e-in4up — kế thừa 019fe630)
- Trạng thái: done (code 2026-08-21, chờ nghiệm thu build)
- Milestone đề xuất: M2
- Chi tiết:
  - Model: `WordEntry` thêm `topics: List<String>` + `languages: List<String>`
    (từ/cụm/câu thuộc N chủ đề, M ngôn ngữ). Migration lossless từ `topic`/`language`
    cũ; filter WordList dùng `.contains()`; xóa tag không xóa từ + ngữ cảnh.
  - `SelectionSaveSheet` chung PDF + Web cho đoạn chọn nhiều dòng (mode không màu):
    lưu nguyên cụm/câu HOẶC lưu thông minh (hàng loạt), đều có chọn/tạo topic +
    language (chip có sẵn + ô nhập mới).
  - Tap/long-press sheet (các mode wordType/CEFR/difficulty): hiện đủ IPA,
    từ/cụm/câu, topic, language của entry đã lưu; nút "Sửa thông tin" mở
    `VocabEntryEditSheet` (IPA, loại, thêm/bớt topic, thêm/bớt language) —
    chỉ sửa tag + meta, KHÔNG đụng word/context/SM-2.
- Lịch sử:
  - 2026-08-21 | created | owner via chat | issue tab đọc #1, #2 (+ rà soát #2)

### PLAN-011 — Tab Đọc: marker "từ đã lưu" theo nhu cầu + lưu hàng loạt (READ-630-03/04)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/01a0251e-in4up — kế thừa 019fe630)
- Trạng thái: done (code 2026-08-21, chờ nghiệm thu build)
- Milestone đề xuất: M2
- Chi tiết:
  - Marker bao quanh từ đã lưu (green = đã lưu, amber = có ghi chú, red = đến kỳ ôn):
    MẶC ĐỊNH TẮT (đọc sạch, "đơn giản mặc định"), nút toggle trong toolbar PDF + Web
    ("sẵn sàng phức tạp khi cần"), khi bật kèm legend giải thích. Persist
    SharedPreferences key `reader_show_recall_markers`.
  - Lưu hàng loạt thông minh: tách extractor/model/importer sang
    `lib/services/vocab_batch/` (dùng chung); Web batch sheet thêm field
    **language** (bulk apply + edit + import); PDF thêm nút "Lưu hàng loạt" từ
    đoạn chọn / cả trang (từ + cụm + câu → 1 topic + language cùng lúc).
- Lịch sử:
  - 2026-08-21 | created | owner via chat | issue tab đọc #3 + lưu hàng loạt

### PLAN-012 — Tab Nghe: sửa AB loop bottom overflow + lặp câu tiếp theo (LISTEN-630-01)
- Nguồn: người sở hữu (2026-08-21, qua agent arena/01a0251e-in4up — kế thừa 019fe630)
- Trạng thái: proposed
- Milestone đề xuất: M2
- Chi tiết:
  - Bug: audio + chữ tiny + bật lặp AB → bottom overflow 24px che thanh điều hướng
    (Lặp bài, Lặp AB, tốc độ, AI...) và che 1/2 nút "Looping passage"
    (Next loop; Save; Delete). Sửa layout (Flexible/ConstrainedBox/safe area).
  - Tính năng: nút "Lặp câu tiếp theo" — sau khi xong chu kỳ AB ở câu hiện,
    tự chuyển sang câu kế tiếp rồi lặp (giúp người học "lười vận động thân
    mà nhận được tâm" — dưỡng chất tự thấm, không cần mò xa). Đặt cạnh
    Next loop / Save / Delete.
  - Owner chỉ đạo: làm SAU khi READ-630-* hoàn tất và đã push.
- Lịch sử:
  - 2026-08-21 | created | owner via chat | "Trước khi làm phần này... hoàn tất các task trước và push"
### PLAN-013 — Rule locale chrome + import WordList thật + nguồn text md/json/docx
- Nguồn: người sở hữu (2026-08-21, qua agent arena/01a0251e-in4up — item 3,4,5)
- Trạng thái: done (code 2026-08-21, chờ nghiệm thu build)
- Chi tiết:
  - **Rule #5 (GOV-2):** locale ≠ vi → chrome UI không tiếng Việt; thiếu dịch
    → English; không bao giờ fallback vi. Máy bắt: generator + test
    `locale_chrome_no_vietnamese_test.dart` + QA tay EN/JA/BN.
  - **Import WordList (WORDLIST-630-01):** bảng header word/meaning/ipa/
    topic/example/example_simple/example_complex/language — CSV quotes,
    không _minLength cho hàng cấu trúc, từ đã có được smart-fill (nền merge
    từ điển + trò chơi nhìn chữ–nghe âm–viết nghĩa AI chấm).
  - **Nguồn text (SRC-630-01):** TextSourceLoader thuần Dart: .md (strip),
    .json (gom string), .docx (ZIP + ZLibCodec raw-deflate + <w:t>);
    loadTextFile → Future<bool>; picker 4 điểm; .doc cũ báo rõ.
- Lịch sử:
  - 2026-08-21 | created | owner via chat
  - 2026-08-21 | doing→done | agent arena/01a0251e-in4up | 3 commit (rule, import, loader)

### PLAN-017 — AI Chat thật: tích hợp llama.cpp native backend (hết mock)
- Ghi chú ID: từng ghi PLAN-014 trên nhánh 01a02601; đổi PLAN-017 khi merge
  01a0251e vì PLAN-014 (Sứ giả ngôn ngữ) và PLAN-015 (READ-630-05) đã có sẵn —
  tránh trùng ID.
- Nguồn: người (2026-08-21) — yêu cầu "Hoàn thiện chat AI" kèm audit nhánh
  arena/01a0251e-in4up (chat UI/wiring chạy nhưng câu trả lời vẫn mock;
  native binding có sẵn nhưng chưa nối; llama.cpp chưa có submodule/CMake).
- Trạng thái: done (code 2026-08-21, chờ nghiệm thu build) — agent arena/01a02601-in4up, PR #8; card KANBAN AICHAT-01.
- CI: workflow full build đỏ sẵn trên baseline (bisect 5 vòng bằng tag oracle — xem card AICHAT-01).
- Milestone đề xuất: M3 (ngoài hợp đồng bàn giao MVA) — AI local offline.
- Chi tiết: submodule llama.cpp pin b10567; CMake Android (file riêng, không
  đụng vùng bảo vệ UltraTimeStretch) + Windows; nối AiNativeBindings vào
  isolate AiEngineGemma với mock fallback; hasModel trung thực; mock→real
  re-init; validate GGUF magic; CMake tự init submodule (token thiếu quyền
  workflows). Đã verify local (build + ABI smoke) và chờ CI full build.
### PLAN-014 — Sứ giả ngôn ngữ: lộ trình bậc vi → en → hi/zh/si → … (LANG-630-01)
- Nguồn: người sở hữu (2026-08-22, qua agent arena/01a0296a-in4up — "EL HIN CH SH")
- Trạng thái: done (code + ADR-0002 + máy bắt; chờ CI + nghiệm thu bản dịch)
- Chi tiết:
  - Bất biến rule #5 mở rộng xuống tầng ARB: locale ≠ vi thiếu dịch → English
    (không bao giờ vi); mọi ARB giữ key parity với template `app_en.arb`.
  - Tier lộ trình + sàn ratchet: `lib/core/language/language_roadmap.dart`,
    `tool/lang_rollout_floors.json`, chính sách giữ-English
    `tool/lang_keep_english.json`, báo cáo `tool/lang_rollout_report.py`,
    máy bắt group ADR-0002 trong `test/locale_chrome_no_vietnamese_test.dart`
    (CI app_analyze.yml đã chạy file này sẵn).
  - Wave 1 (2026-08-22): hi/zh/zh_TW/si phủ 100% message chrome; vá word-salad
    cũ; key ARB mới phải dịch đủ 4 locale T2 ngay trong cùng PR.
  - Bước sau (đề xuất, chờ owner chọn): nâng locale T3 tiếp theo lên T2
    (ứng viên theo độ phủ: ar/ru 41.7%, ja/ko/th 41.4%) — làm bằng wave mới,
    nâng sàn, không đổi ADR này.
- Lịch sử:
  - 2026-08-22 | created | owner via chat | "I4U | Language EL HIN CH SH"
  - 2026-08-22 | doing→done | agent arena/01a0296a-in4up | ADR-0002 + wave 1 + ratchet test

### PLAN-015 — Tab Đọc: nhận diện text ĐÃ LƯU khi lưu + gợi ý hành động tiếp (READ-630-05)
- Nguồn: người sở hữu (2026-08-23, qua agent arena/01a0251e-in4up)
- Trạng thái: proposed
- Milestone đề xuất: M2
- Chi tiết:
  - Khi lưu dạng NHIỀU text (lưu hàng loạt / lưu thông minh), nếu đoạn text
    ấy ĐÃ CÓ trong WordList:
    1. **Nhận diện + cho người dùng biết** (không im lặng skip, không im lặng
       ghi đè) — badge/khối báo "đã có" rõ ràng từng mục.
    2. **Gợi ý hành động tiếp theo hợp lý**:
       - **Thêm ngữ cảnh** nếu đó là ngữ cảnh MỚI (câu/chương/khoá học khác
         với các context đã lưu của entry) — action một chạm.
       - **Cập nhật** (bổ sung nghĩa/note/tag) nếu thông tin mới có giá trị.
       - **Bỏ qua** nếu không có gì mới.
  - Nền có sẵn (tận dụng, không làm lại):
    - `SelectionSaveSheet` chế độ "Lưu thông minh (hàng loạt)" đã có badge
      `đã có`/`mới` + nút "Chỉ chọn mục MỚI" (READ-630-04).
    - `addWithAutoClassify` đã smart-fill entry cũ: bổ sung context + tag,
      KHÔNG ghi đè nghĩa/IPA có sẵn.
    - `WordEntry.contexts` (List<VocabContext>) — so sánh context mới với
      context đã có để biết "ngữ cảnh mới hay trùng".
  - Lưu ý: KHÔNG thay đổi chính sách "không ghi đè dữ liệu cũ"
    (READ-630-02) — mọi cập nhật phải qua hành động người dùng chọn.
- Lịch sử:
  - 2026-08-23 | created | owner via chat | "khi lưu dạng nhiều text nếu đoạn đã có thì nhận diện + gợi ý hành động (cập nhật, thêm ngữ cảnh nếu mới)"

### PLAN-016 — Tab Nghe: curtain LRC + AI sheet theo thói quen + dịch xuyên tab
- Nguồn: người sở hữu (2026-08-23, qua agent arena/01a02fee-in4up)
- Trạng thái: done (fix source-binding + CI, chờ QA đổi file trên thiết bị)
- Milestone đề xuất: M2
- Chi tiết:
  - Khi STT/cached LRC hoàn tất, rèm lời thoại mở tối đa an toàn sát waveform.
  - AI là bottom sheet riêng có một chuỗi gesture tự nhiên: cuộn nội dung; khi
    nội dung về đầu thì kéo tiếp hạ cả sheet; kéo hết hoặc chạm ngoài để ẩn.
  - Layout lấy chiều cao viewport thật của Listen trong shell để loại bỏ bottom
    overflow khoảng 126px khi LRC + bộ chọn AI cùng xuất hiện.
  - Tab Hiểu và Nghe dùng chung resolver bản dịch từ `TextProvider`, bảo đảm
    bản dịch tạo/lưu ở tab Đọc xuất hiện theo cùng cài đặt karaoke.
- Lịch sử:
  - 2026-08-23 | created→doing | agent arena/01a02fee-in4up | triển khai LISTEN-823-01, chờ CI + nghiệm thu
  - 2026-08-23 | 18:52 UTC | doing→done | agent arena/01a02fee-in4up | bf83fdc; App Analyze + Locale run 32659292077 xanh
  - 2026-08-24 | 00:43 +0530 | done→reopened | owner + agent arena/01a02fee-in4up | lời audio cũ vẫn bám khi đổi file; bổ sung source identity + chặn callback/cache cũ
  - 2026-08-24 | 00:46 +0530 | reopened→done | agent arena/01a02fee-in4up | 1d05ce9; CI 32660616256 xanh

### PLAN-018 — Trung tâm model: quản lý AI Chat (Gemma GGUF) 1 chỗ + UX import rõ ràng
- Nguồn: người sở hữu (2026-08-23) — "sau khi import model không thấy biểu hiện gì,
  người dùng nghi ngờ không biết nạp chưa; nên quản lý models 1 chỗ nơi setting
  của home, import trực quan và tải online nếu muốn".
- Trạng thái: doing — thu hoạch từ arena/01a02a4a-in4up vào 251e (2026-08-25); card KANBAN MODELS-002.
- Chi tiết:
  - Chat screen: banner trạng thái model LUÔN HIỆN (chưa nạp / copy X% / tải X% /
    đang nạp native 1–2 phút / lỗi + Thử lại / sẵn sàng + tên file + dung lượng).
  - Engine báo model-load thật (isolate gửi tín hiệu sau khi llama_model_load xong)
    — facade chờ signal trước khi trả lời chat; mock response luôn kèm disclaimer
    "⚠️ Chưa nạp model AI — đây là trả lời MẪU".
  - Trung tâm "Quản lý Model AI" (stt_model_settings_screen — đã mở từ home settings):
    thêm section 4 "Chat — Gemma (LLM)" — status + Import .gguf + Tải về (URL,
    default HuggingFace Gemma-2-2B-it Q4_K_M, chỉ WiFi, progress) + Xóa.
  - Import copy file theo chunk kèm tiến độ (file ~1.5GB); download có verify
    header GGUF sau tải.
- Lịch sử:
  - 2026-08-25 | created→doing | agent arena/01a0251e-in4up | thu hoạch từ 01a02a4a (26571af/38e8865/b84e571/2868af2) + fix 3 lỗi compile, chờ CI + nghiệm thu

### PLAN-019 — Dịch offline: glossary Phật học/Pali + protect-tokens + ML Kit (XLAT-001)
- Nguồn: người sở hữu (2026-08-23, qua prompt giao việc cho agent
  arena/01a02ffc-in4up — "Dịch offline + glossary Phật học / Pali (+ Hindi)")
- Trạng thái: proposed
- Milestone đề xuất: ngoài M0–M3 (phạm vi Đọc/Dịch, không đụng knowledge MVA)
- Chi tiết:
  - **Vòng 1 (mọi nền tảng):** glossary Hive + lookup longest-match
    (normalize Pali/Việt qua CanonTokenizer) + protect-tokens `__G{n}__`
    cắm TRƯỚC mọi engine; hạt giống 226 mục Pali/EN → VI (locked);
    đồng bộ 1 chiều WordEntry(Pali/Phật học) → glossary domain=user;
    UI "Thuật ngữ dịch".
  - **Vòng 2 (Android/iOS):** ML Kit on-device (google_mlkit_translation)
    — engine dịch câu offline, EN↔VI, EN↔HI; HI↔VI pivot qua EN
    (2 bước + glossary hai đầu); model chỉ tải khi user bấm; thiếu model
    → failure rõ, không rơi về ráp từ.
  - **Vòng 3:** toggle "chỉ offline"; KANBAN XLAT-001.
  - Pipeline: cache MD5 → glossary → ML Kit → online (nếu mạng + không
    khóa offline) → từ điển offline (last resort) → restore.
  - KHÔNG phải RAG/embedding/vector DB. KHÔNG gọi chat GGUF là "dịch giả
    Phật học". Pali không phải ngôn ngữ MT — Pali = glossary + giữ nguyên + gloss.
  - **Chưa làm (đề xuất tiếp theo):** Windows `GgufTranslateEngine` stub
    (chỉ khi PR #8 đã nằm trên 251e); hạt giống HI (chờ bảng từ chủ gửi);
    seed tiếng HI hiện để trống theo lệnh chủ.
- Bằng chứng: card XLAT-001 (KANBAN) + test/translation_glossary_test.dart.
  Lưu ý: sandbox không có Flutter SDK — code + test chưa chạy máy,
  chờ `flutter pub get` + CI + nghiệm thu thiết bị của chủ.
- Lịch sử:
  - 2026-08-23 | created | owner via prompt | "I4U | READ Translate"

### PLAN-020 — YouTube học ngôn ngữ kiểu Language Reactor (nối nốt, local-first)
- Nguồn: người sở hữu (2026-08-30) — tham khảo yt-dlp + Language Reactor;
  agent arena/01a01580-in4up tư vấn kiến trúc (không copy server Node/Python).
- Trạng thái: proposed
- Milestone đề xuất: ngoài M0–M3 (phạm vi Tools/YouTube + tab Nghe; không đụng
  knowledge MVA, không tab thứ 6)
- Chi tiết: xem mục dưới. Card KANBAN: YT-LR-001.
- Lịch sử:
  - 2026-08-30 | created | owner via chat + agent arena/01a01580-in4up |
    "tùy biến youtube tải về / phụ đề / chạy luôn + công cụ sẵn có như langua reaction"

#### 0. Quyết định kiến trúc (đọc trước khi code)

**Không** dựng backend Node.js/Python trên cloud để chạy `yt-dlp`. In4Up là
local-first: máy chủ cloud bị YouTube chặn IP; cookie/proxy trên server = rủi ro
Tài khoản + ToS; CI GitHub Actions không phải máy học của user; dịch đã có
`TranslationService` + glossary (XLAT-001), không thêm DeepL/Libre server.

`yt-dlp` **không** phải trụ cột mặc định trên mobile. App **đã có**:

| Nhu cầu LR | Đã có trên DEV | Ghi chú |
|---|---|---|
| Phát video | iframe + IFrame API (`yt_player_screen.dart`, WebView) | Đúng ToS hơn tải video |
| Phụ đề + timestamp | `YtService.fetchCaptions` 3 tầng (explode / timedtext / HTML) | `youtube_explode_dart` |
| Song ngữ | `fetchBilingualCaptions` + merge overlap + `TranslationService.translateBatch` | Nối XLAT glossary, đừng engine mới |
| Tải audio | `YtDownloader` / `youtube_download_service` → `PlayerProvider.loadSong` | Tab Nghe karaoke/LRC sẵn |
| Lưu lời | `YtService.saveLrc` từ tab Captions | Reopen LRC (REOPEN-001) |
| Tra từ / POS | `word_analysis_sheet` + WordList / SM-2 | Player đã phác Known/Learning |
| YouGlish | `lib/screens/tools/youglish/` | Giữ, không làm lại |
| Shadowing | tab Nghe / Understand | Câu YouTube → clip audio đã tải |

`yt-dlp` chỉ **WP-Z (tuỳ chọn, desktop)**: binary user tự cài, Process spawn,
không đóng gói APK, không chạy trên GitHub Actions / VPS. Dùng khi explode
gãy (YouTube đổi client). Mobile = explode + iframe.

Pháp lý: học cá nhân, không redistributive video/audio, không cache YouTube
trên server. UI nói rõ "tải audio để học offline trên máy bạn".

Không tab thứ 6. Không player mp4 local first-class. Không HTTP lúc bootstrap.

#### 1. Sư phạm (vì sao LR hiệu quả — giữ đúng, đừng làm "máy dịch phụ đề")

Language Reactor thắng vì **i+1 trong dòng chảy**: nghe + chữ cùng lúc, bấm
dừng đúng câu, nhìn L1 khi kẹt, lưu từ **trong ngữ cảnh video**.

Bắt buộc:

1. **Phụ đề gốc (L2) là nguồn sự thật** — thường EN (hoặc ngôn ngữ video).
   Bản L1 (VI/HI/…) là lớp phủ, không thay lời gốc.
2. **Một câu = một vòng lặp học**: phát lại câu, chậm 0.75–0.9, shadow,
   rồi mới câu sau. Timestamp caption = AB loop, không cắt video.
3. **Từ phải về WordList có ngữ cảnh** (title video, dòng, offset thời gian)
   — Known/Learning/Ignored trong player = view lên vocabulary, không hộp
   đếm riêng chết.
4. **Không auto-play dịch TTS đè tiếng gốc** trừ khi user bật (cabin ≠ LR).
   LR = đọc chữ + nghe gốc. Cabin STS là PLAN-008, kênh khác.
5. **Pali/Phật học**: glossary XLAT protect-tokens nếu dịch caption — không
   để ML Kit dịch *sati/nibbāna*.

#### 2. Việc còn thiếu (không viết lại explorer)

`yt_player_screen.dart` (~1216 dòng) đã: iframe sync `getCurrentTime`,
subtitle lớn + translation, tab văn bản, Known/Learning/Ignored **phác**.
Khe cần đóng:

- A. Đồng bộ ổn: poll IFrame API + highlight câu; seek khi bấm dòng;
  pause-on-click từ (LR).
- B. Known/Learning **ghi WordList** (`VocabularyBridge` / `addWithAutoClassify`)
  + `VocabContext.sourceRef = youtube:<id>`, `textStartOffset` thời gian.
- C. Dịch caption đi `TranslationService` (glossary + ML Kit + cache MD5),
  không `translateBatch` tách pipeline.
- D. "Học offline": audio đã tải + LRC đã lưu → mở tab Nghe (karaoke,
  AB, shadowing) — một nút, không pipeline thứ hai.
- E. Loop câu / câu kế từ timestamp caption (LISTEN-630-01 đã có nút
  "lặp câu tiếp" cho LRC — tái dùng, đừng viết AB YouTube riêng nếu audio
  path có LRC).
- F. Gộp `youtube_download_service.dart` vs `YtDownloader` (hai stack).
- G. YouTube Data API key đang `''` — explorer kênh/list phụ thuộc key;
  dán link video phải **chạy không cần key** (oEmbed + explode đã có).

#### 3. Work package (mỗi WP 1 commit xanh + AT; harvest riêng)

**WP0 — Kiểm kê (không code):** bảng file × hành vi trên thiết bị
(explode captions EN/VI, tải audio, iframe sync, save LRC → Nghe).
Báo SHA + lỗ hổng thật. Không thêm package.

**WP1 — Player LR dùng được:** seek dòng, highlight câu theo
`getCurrentTime`, pause khi tap từ, hiện L2 + L1. AT: 1 video có CC EN,
bấm dòng nhảy đúng ±0.4s.

**WP2 — Từ → WordList:** tap từ mở sheet có sẵn; Known/Learning/Ignored
persist Hive; ngữ cảnh = câu + `youtube:<id>` + ms. AT: lưu từ, tắt app,
mở WordList còn context.

**WP3 — Dịch caption = XLAT:** `fetchBilingualCaptions` gọi
`TranslationService` (protect-tokens). Thiếu model ML Kit → failure rõ,
không rơi từ điển 670 từ im lặng. AT: câu có *sati* không bị dịch bậy.

**WP4 — Một nút "Học trong tab Nghe":** nếu đã có audio path + LRC,
`loadSong` + áp LRC. Chưa có audio → tải (YtDownloader) rồi mở Nghe.
AT: từ player YouTube sang Nghe, karaoke khớp timestamp.

**WP-Z — (tuỳ chọn, desktop) yt-dlp sidecar:** `Process` gọi `yt-dlp`
nếu user đã cài (`yt-dlp --version`); `--write-sub --write-auto-sub
--skip-download` hoặc `-x --audio-format m4a`. Không binary trong APK;
Android/iOS không hiện. Cập nhật yt-dlp = việc của user, không `pip`
trong CI.

Thứ tự: WP0 → WP1 → WP2 → WP3 → WP4. WP-Z sau cùng, có thể không làm.

#### 4. Cấm

- Server/VPS/`yt-dlp` trong GitHub Actions để lấy YouTube.
- Tab thứ 6; player mp4 local như nguồn hạng nhất.
- Tải full video 1080p mặc định (chỉ audio khi user bấm, chất lượng chọn được — đã có).
- LLM chat GGUF dịch phụ đề (không gọi Gemma là dịch giả).
- Embedding/vector DB / RAG.
- HTTP lúc `main()` / `ensureModel`.

#### 5. Prompt topic

Copy `PROMPT_AGENT_YOUTUBE_LANGUA.md` (gốc repo) cho agent topic **nhánh mới
từ tip DEV**. Không merge 580. Path-checkout file YouTube + test nhỏ vào DEV.

### PLAN-021 — Tipiṭaka (OpenTipitaka Pa-Auk): nối tiếp module kinh điển
- **Nguồn:** owner (2026-09-03), triển khai trên session
  `arena/019ff2f6-in4up` (workspace Linux + worktree Windows).
- **Trạng thái:** doing — DEMO đã nằm trong DEV (commit `18813d6`),
  các bước production làm trên **nhánh mới từ tip DEV**.
- **Tài liệu bàn giao (BẮT BUỘC đọc trước khi giao việc):**
  - `docs/Bangiao/bangiao_tipitaka.md` — gom đủ INTEGRATION_GUIDE + README
    module + AGENT_PROMPT_TIPITAKA + TIPITAKA_HANDOFF (ngữ cảnh, 4 bước
    F/C/B/D, ràng buộc, nguồn DB).
  - `lib/features/tipitaka/models/README.md` — schema DB chuẩn hóa.
  - KANBAN card `TIPITAKA-001`.

#### 1. Đã làm (đang chạy trong DEV)
- Module `lib/features/tipitaka/`: models (Collection/Book/Segment —
  Equatable), `services/db_service.dart` (sqflite, schema chuẩn, tìm
  kiếm LIKE + index), screens (Library 2 cột theo Piṭaka → sách;
  Reader song ngữ Pāli/Việt/Anh + bookmark/ghi chú; Search toàn văn;
  Download; Language Pack 26 ngôn ngữ), `tipitaka.dart` barrel.
- Tích hợp app: `main_shell.dart` — quick-action bolt "tipitaka"
  (Home → ⚡ → Tipiṭaka).
- `pubspec.yaml`: +`sqflite`, +`path`.
- Dữ liệu DEMO: `assets/db/tipitaka.sqlite` (~1.69MB, ~10k đoạn, import
  từ 3 file nguồn Pali-roman + Vi + En) + `scripts/import_tipitaka.py`
  (Windows/Linux, dynamic repo_root).
- i18n: `language_pack_screen.dart` fallback vi/en; 26 gói tải từ nguồn
  Pa-Auk (chỉ khi user bấm — quy tắc model, không auto lúc mở app).

#### 2. Phải làm (production — MỖI NHÁNH MỚI chọn 1 bước, đừng làm tất)
- **Bước F — Full DB import:** cập nhật `scripts/import_tipitaka.py`
  nhập TẤT CẢ bảng nguồn (`vin01t_tik`, `e0101n_mul`, …) thay vì chỉ
  `e0703n_nrf` + LIMIT 10000 (hoặc adapter đọc trực tiếp 2 file `.db`
  nguồn). Kết quả: `tipitaka.sqlite` ~500MB đầy đủ.
- **Bước D — Production/Offline/Citation:** DB KHÔNG bundle assets
  production — download về `getApplicationDocumentsDirectory` khi user
  mở lần đầu (hoặc ADB/file manager với bản test); hoàn thiện
  bookmark/note persistence qua restart (`tipitaka_user_notes`); nút
  "Copy Citation" (format `DN 1.1` / `Dīgha Nikāya 1.1`).
- **Bước B — Spaced repetition/học thuộc:** bảng `tipitaka_learning_items`
  (đã có trong schema, chưa dùng) ↔ `memory_mode`; nút "Thêm vào bộ
  nhớ" trên đoạn kinh; SM-2 hoặc `next_review_at` + `memory_strength`.
- **Bước C — AI-RAG với citation:** `TipitakaRAGService` (đặt trong
  `in4up_ai` hoặc module tipitaka): câu hỏi → tìm đoạn kinh qua
  `tipitaka_fts`/LIKE → trả lời DUY NHẤT từ đoạn đã lấy + citation chuẩn
  (`Dīgha Nikāya 1.1, paragraph N` + link `read/:segmentId`).
  **Không có citation từ DB → KHÔNG trả lời như kinh điển.**

#### 3. Sẽ làm (sau F/D/B/C)
- FTS5 thay LIKE (typo-tolerant, nhanh) — yêu cầu SQLite build có FTS5.
- Ngôn ngữ nguồn thêm: Miến, Thái (schema đã để chỗ đa ngôn ngữ).
- Nối Reader tipitaka với tab Đọc (mở đoạn kinh trong TextProvider).

#### 4. Cấm / ràng buộc
- Không trả lời giáo pháp tùy tiện — AI layer phải có trích dẫn.
- Tôn trọng giấy phép OpenTipiṭaka / Pa-Auk khi đóng gói data.
- Không commit DB 500MB vào `assets/` (production) — chỉ bản DEMO 1.69MB
  được phép bundle; file nguồn tải từ
  `https://dhamma.paauksociety.org/Root/Tipitaka/SqlLite%20Database`
  (server chỉ cho browser — sandbox TLS bị chặn, tải bằng trình duyệt).

#### 5. Mở nhánh mới để giao việc
- Branch mới **từ tip DEV** (`arena/01a0251e-in4up`). Code module đã có
  sẵn trong DEV (`18813d6`) — KHÔNG copy lại từ workspace 019ff2f6.
- Prompt topic: trỏ vào `docs/Bangiao/bangiao_tipitaka.md` + "chọn bước
  F/D/B/C duy nhất" + quy trình harvest/CI như PLAN-020 mục 5.
- Nghiệm thu: Home → ⚡ → Tipiṭaka → Library → Reader; DB thiếu →
  `python scripts\import_tipitaka.py`.

- **Lịch sử:**
  - 2026-09-03 | created | owner via session arena/019ff2f6-in4up | module
    tipitaka + DB DEMO + quick-action; bàn giao qua
    docs/Bangiao/bangiao_tipitaka.md (commit 5374214)
  - 2026-09-03 | doing | agent arena/01a0251e-in4up | module đã nằm trong
    DEV từ 18813d6; PLAN-021 ghi rõ đã làm/phải làm/sẽ làm cho các
    branch tiếp theo

### PLAN-022 — Sherpa WP2/WP3: nối tiếp speaker waveform + voice commands
- **Nguồn:** owner (2026-09-03), session `arena/01a039e9-in4up`; code đã
  thâu hoạch vào DEV (KANBAN `SHERPA-WP23-01`: cherry-pick `-x` 4cdaffb
  → 01f5235 + fix scope 8c2e868; CI xanh 33336160268).
- **Trạng thái:** code done + CI xanh — **chờ nghiệm thu thiết bị**; các
  việc còn lại làm trên **nhánh mới từ tip DEV**.
- **Tài liệu bàn giao (BẮT BUỘC đọc):** `docs/Bangiao/bangiao_sherpa.md`
  (prompt handoff WP3: nhiệm vụ, bẫy không được lặp lại, checklist báo
  cáo), PLAN-008/009 (lộ trình sherpa/cabin), `lib/features/vad/README_VAD_TTS_STREAMING.md`,
  KANBAN SHERPA-001/002/003 + SHERPA-WP23-01.

#### 1. Đã làm (đang chạy trong DEV)
- **SHERPA-001:** Silero VAD (sherpa_onnx) thay EnergyVad fallback
  (4a50a77 + cd9cccf).
- **SHERPA-002:** TTS Piper offline (sherpa_onnx): core + engine trong
  TtsService (CI 32524455212; model push vào thiết bị của owner).
- **SHERPA-003:** VAD pipeline 30p: cắt chunk FFmpegKit (Android) +
  quét async + guard (43c3545, CI 32617775840).
- **SHERPA-WP23-01 — WP2:** parse timestamp LRC khi load →
  `WaveformSegmentRef` + `SpeakerSidecar.loadSpeakerMap` (sidecar `.spk`
  cạnh LRC — offline overlay, không re-run STT) → waveform tô màu theo
  speaker + legend "Người N"; file cũ fallback mono.
- **SHERPA-WP23-01 — WP3:** `lib/features/voice_command/` — parser thuần
  8 nhóm lệnh VI/EN (+ không dấu): phát/tạm dừng/tiếp theo/bài trước/
  nhanh hơn/chậm hơn/ẩn lời/dịch; `VoiceCommandService` dùng DUY NHẤT
  `SttServiceFacade.startListening()` + `partialResultStream`, một mic
  session, first-match debounce, silence 1.5s/max 6s; UI mic button +
  indicator + partial preview trên Stack waveform tab Nghe; i18n
  en/vi/hi/zh/zh_TW/si.
- **Fix scope (8c2e868):** nút voice không đặt trong StatelessWidget
  độc lập dùng state màn hình; khôi phục nút Shadowing gốc.

#### 2. Phải làm (nghiệm thu thiết bị trước khi code tiếp)
- Lệnh giọng nói: "phát/tạm dừng/tiếp theo/nhanh hơn/chậm hơn/ẩn lời"
  trên audio có LRC; thiếu model STT phải hiện "No speech model
  available" (không crash, không im lặng).
- WP2: waveform nhiều speaker cần audio đã qua STT pipeline (sidecar
  `.spk` tạo tự động) — kiểm tra file cũ không sidecar không crash.
- SHERPA-002: build + push model Piper vào thiết bị, nghiệm thu TTS.

#### 3. Sẽ làm (nhánh mới, sau khi nghiệm thu xanh)
- **WP3 action `translate`:** nối lệnh "dịch" vào provider toggle
  translation — CHỈ nối sau khi owner xác nhận API; không giả lập
  hành vi (known limitation bàn giao).
- **WP-Z (có thể không làm):** sidecar desktop `yt-dlp` khi explode gãy
  — chỉ khi user đã cài, không binary trong APK, không chạy trong CI.
- Meetily Rust/Zipformer: KHÔNG chờ — pipeline hiện dùng
  `SttServiceFacade`; nếu có sẽ là engine bổ sung, không thay kiến trúc.
- Diarization heuristic nâng cấp (sidecar chất lượng hơn) khi có model
  thật (pyannote v.v.) — thay `HeuristicDiarizationService`.

#### 4. Cấm / bẫy (từ bàn giao — không được lặp lại)
- Không khai báo trùng `_voiceCommandService`, `_voiceListening`,
  `_lastVoiceText`, `_startVoiceCommands` — tất cả field/method nằm
  trong `_ListenModeScreenState`.
- Không chèn snippet vào file bằng mắt khi đã có conflict — kiểm tra
  `git diff`.
- Không sửa `.github/workflows/`; docs bị ignore thì `git add -f`.
- Không bịa URL/model Zipformer; không auto-download model.
- Một phiên voice chỉ fire command đầu tiên; dispose
  subscription/timer/mic sạch.
- CI là oracle (skill `docs/skills/ci-red-debugging/SKILL.md`); chạm
  path app để paths-filter trigger đúng workflow.

#### 5. Mở nhánh mới để giao việc
- Branch mới **từ tip DEV**; code WP2/WP3 đã có sẵn trong DEV —
  KHÔNG cherry-pick lại từ 01a039e9.
- Prompt topic: trỏ `docs/Bangiao/bangiao_sherpa.md` + mục 3 PLAN-022
  (chọn 1 việc duy nhất) + checklist báo cáo "WP DONE" trong file bàn giao.

- **Lịch sử:**
  - 2026-09-03 | created | owner via session arena/01a039e9-in4up |
    bàn giao WP2/WP3 (docs/Bangiao/bangiao_sherpa.md, commit 5374214)
  - 2026-09-03 | doing | agent arena/01a0251e-in4up | PLAN-022 ghi rõ
    đã làm/phải làm/sẽ làm + bẫy; chờ nghiệm thu thiết bị trước khi
    mở nhánh code tiếp

### PLAN-023 — Sherpa WP4: Live STT offline qua Zipformer (cabin không phụ thuộc speech service)
- **Nguồn:** owner (2026-09-05, qua session DEV arena/01a0251e-in4up —
  tiếp nối CABIN-001: cabin hiện chạy bằng speech service hệ thống,
  máy không có Google/Speech Services thì không khởi động được mic).
- **Trạng thái:** ✅ done (chờ CI + nghiệm thu máy)
- **Tài liệu bàn giao (BẮT BUỘC đọc):** `docs/Bangiao/bangiao_sherpa_wp4_live_stt.md`
  (nhiệm vụ N1-N4, thực tế model đã verify, bẫy, AT thiết bị, format
  báo cáo "WP DONE").

#### 1. Mục tiêu
Cabin dịch (và sau này shadowing/voice command nếu owner muốn) có live
STT **offline** qua sherpa-onnx Zipformer — chạy mọi máy, airplane
mode, không phụ thuộc speech service hệ thống:
- **Source VI** → simulated streaming: OfflineRecognizer
  (`sherpa-onnx-zipformer-vi-30M-int8-2026-02-09`, ~32MB, 6000h VI,
  RTF ~0.011) + Silero VAD (đã có trong app) endpointing.
- **Source EN** → streaming thật: OnlineRecognizer
  (`csukuangfj/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17`
  int8) + endpoint rules tune → partial token-by-token.
- KHÔNG có Zipformer streaming-thật tiếng Việt (đã verify từ docs
  k2-fsa) — VI phải simulated streaming; ghi rõ trade-off trong AT.

#### 2. Scope (chốt trong bàn giao)
- N1: hoàn thiện `SherpaSttEngine` trên PoC có sẵn (engine nhận PCM
  stream, app pipe mic — không thêm `record` vào in4up_stt) + test unit.
- N2: `SherpaModelManager` + UI "Quản lý Model AI" — import/tải/verify
  2 profile model (vi-30M-int8, en-20M-streaming-int8), KHÔNG
  auto-download, size guard, message thiếu model dẫn đường.
- N3: facade live engine selection (system | sherpa-offline, persisted)
  + chip đổi engine trong cabin; voice command/shadowing KHÔNG đổi
  (scope không phình).
- N4: docs (MODELS.md, README) + i18n rule #5 + KANBAN.

#### 3. Bẫy (chi tiết trong bàn giao)
- Không bịa URL/model; không auto-download (quy tắc MODELS.md).
- Không duplicate dependency `sherpa_onnx` (đã có ^1.13.6).
- Pointer C-struct: initBindings 1 lần, free đúng thứ tự (bẫy FFI).
- `Timer.periodic` closure 1-arg `(_)`; `Map.map()` trả Iterable.
- Một mic pipeline; stop sạch trước start lại (bẫy mic treo CABIN-001).
- CI là oracle; chạm path app để trigger; không sửa workflows.

- **Lịch sử:**
  - 2026-09-05 | created | agent arena/01a0251e-in4up (leader DEV) —
    prompt bàn giao docs/Bangiao/bangiao_sherpa_wp4_live_stt.md +
    KANBAN SHERPA-WP4-01; chờ owner mở nhánh sherpa


### PLAN-024 — Từ điển MDX/MDD đa ngữ: import, tra từ, quản lý
- **Nguồn:** owner (2026-09-05) — "tích hợp từ điển dạng mdd mdx vào dự án"
- **Trạng thái:** doing — triển khai trên session arena/01a07234-in4up
- **Milestone đề xuất:** ngoài M0–M3 (phạm vi Tools/Dictionary; không đụng knowledge MVA)
- **Chi tiết:** xem mục dưới. Card KANBAN: DICT-001.
- **Tài liệu bàn giao (BẮT BUỘC đọc):** `docs/Bangiao/bangiao_dictionary.md`

#### 1. Mục tiêu

Tích hợp từ điển MDX/MDD đa ngôn ngữ vào In4Up:
- Tra từ tức thì khi đọc PDF, TXT, Web, YouTube (tap từ → hiện nghĩa)
- Quản lý đa từ điển: import `.mdx` (+`.mdd`), xóa, bật/tắt
- Đa ngôn ngữ: EN↔VI, EN↔ZH, JA↔EN, Pali↔VI…
- Lưu vào WordList: auto-fill meaning/IPA từ kết quả từ điển
- Offline-first: tra từ không cần mạng

#### 2. Kiến trúc (Approach C: MDX → SQLite)

```
User import .mdx → MdxParser.parse() [isolate] → SQLite dict_entries
  → DictionaryService.registerDb(dictId, dbPath)
  → lookup(word) → List<DictEntry> (multi-dict, không phân biệt hoa/thường)
```

File structure:
```
lib/features/dictionary/
├── models/       (dict_entry.dart, dict_info.dart)
├── services/     (mdx_parser.dart, dict_db_service.dart, dictionary_service.dart, dict_import_service.dart)
├── widgets/      (dict_result_sheet.dart, dict_entry_card.dart, dict_manager_screen.dart)
└── dictionary.dart
```

#### 3. Tích hợp

- **Read mode:** WordActionsSheet → DictionaryService.lookup() → hiển thị nghĩa từ từ điển
- **YouTube:** WordAnalysisSheet → DictionaryService.lookup() → hiển thị
- **WordList:** auto-fill meaning khi lưu từ (addWithAutoClassify)
- **Quick-action:** ⚡ → "Từ điển" → DictManagerScreen (quản lý import/xóa)

#### 4. Quy tắc ngôn ngữ

- Chrome UI: rule #5 AGENTS.md (locale ≠ vi → English, không bao giờ vi)
- Nội dung từ điển: giữ nguyên ngôn ngữ gốc (KHÔNG dịch)
- Import UI: mô tả i18n, tên file giữ nguyên

#### 5. Work packages

**WP0 — Models + DB service:** DictEntry, DictInfo, DictDbService (SQLite CRUD)
**WP1 — MDX parser:** Dart parser trong isolate, parse header + index + records
**WP2 — Dictionary service facade:** lookup multi-dict, register/unregister
**WP3 — Import flow:** file_picker → parse → SQLite, progress, error handling
**WP4 — Dict manager screen:** list, delete, toggle, entry count
**WP5 — Tích hợp Read mode:** WordActionsSheet + auto-fill meaning
**WP6 — Tích hợp YouTube + i18n:** WordAnalysisSheet + ARB keys

#### 6. Cấm

- Không auto-download từ điển (quy tắc MODELS.md)
- Không đụng vùng bảo vệ UltraTimeStretch FFI
- Không render HTML unsafe (sanitize trước khi hiển thị)
- Không parse MDX runtime (convert 1 lần → SQLite)

- **Lịch sử:**
  - 2026-09-05 | created | owner via agent arena/01a07234-in4up | "tích hợp từ điển dạng mdd mdx vào dự án"
  - 2026-09-05 | doing | agent arena/01a07234-in4up | bàn giao + PLAN + code WP0

### PLAN-025 — Video Player local: xem video + phụ đề + học từ (VID-001)
- **Nguồn:** owner (2026-09-05) — "làm phần video kết hợp A+B"
- **Trạng thái:** doing — triển khai trên session arena/01a07234-in4up
- **Milestone đề xuất:** ngoài M0–M3 (phạm vi Tools/Video; không đụng knowledge MVA)
- **Chi tiết:** xem mục dưới. Card KANBAN: VID-001.
- **Tài liệu bàn giao:** `docs/Bangiao/bangiao_video.md`

#### 1. Mục tiêu

Xem video local với phụ đề + học từ vựng:
- **A:** Sub-tab "Xem" trong tab Nghe (Nghe | Nói | Xem)
- **B:** Quick-action "Video" trong ⚡ menu
- Phụ đề SRT overlay + tap từ → tra từ điển
- Tốc độ phát + A-B loop per subtitle line

#### 2. Kiến trúc

```
lib/features/video/
├── models/video_info.dart
├── services/video_library_service.dart
├── widgets/video_player_screen.dart
└── widgets/video_library_screen.dart
```

Package: `video_player: ^2.8.0` (Flutter official)

#### 3. Work packages

**WP0:** Models + video library service (quét thiết bị)
**WP1:** Video player screen (play + controls + speed)
**WP2:** SRT subtitle parser + overlay
**WP3:** Sub-tab "Xem" trong Listen mode + quick-action
**WP4:** Tích hợp từ điển (tap subtitle → lookup)
**WP5:** A-B loop per subtitle line + i18n

#### 4. Quy tắc ngôn ngữ

- Chrome UI: rule #5 (locale ≠ vi → English, dùng uiText)
- Nội dung phụ đề: giữ nguyên gốc
- Tên file: giữ nguyên

#### 5. Cấm

- Không auto-download subtitle từ mạng
- Không đụng vùng bảo vệ UltraTimeStretch FFI
- Không parse video binary format (dùng video_player package)

- **Lịch sử:**
  - 2026-09-05 | created | owner via agent arena/01a07234-in4up | "làm phần video kết hợp A+B"
  - 2026-09-05 | doing | agent arena/01a07234-in4up | bàn giao + PLAN + code WP0-WP3

### PLAN-026: Vocabulary Image Feature (IMG-001)
- **Mục tiêu**: Thêm hình ảnh ghi nhớ cho từ vựng (dual-coding theory)
- **Phạm vi**: 
  - VocabImageService: pick từ gallery, lưu vào app documents, hash-based dedup
  - VocabImagePicker: widget chọn ảnh với preview
  - VocabImageThumbnail: thumbnail compact cho danh sách từ
  - Tích hợp vào word_actions_sheet (Read mode) và word_list_screen (edit sheet)
  - Hiển thị thumbnail trong compact list items
  - Hiển thị preview lớn hơn trong expanded detail section
  - Wire VocabImagePicker đến VocabularyProvider.updateImageUrl
- **Trạng thái**: ✅ Hoàn thành
- **Commit**: `c15b0b7` on `arena/01a07234-in4up`
- **Lý thuyết**: Dual-coding theory (Paivio 1971) - hình ảnh giúp tăng cường mã hóa ký ức

  - 2026-09-05 | proposed→done | agent arena/01a0692a-in4up | hoàn thành N1-N4 (SherpaSttEngine simulated streaming VI + streaming EN, SherpaModelManager 2 Zipformer profiles, UI Quản lý Model AI, Cabin engine toggle, priority i18n, test unit).

### PLAN-027 — VieNeu-TTS (tùy chọn, sau này)
- Nguồn: người sở hữu (2026-09-15, qua agent arena/01a08043-in4up)
- Trạng thái: proposed — **chỉ ghi kế hoạch, chưa code**
- Milestone đề xuất: sau khi Piper VI ổn + có bộ ONNX VieNeu đã verify
- Chi tiết:
  - Không thay Piper. Engine bổ sung cho tiếng Việt nếu chất lượng hơn vais1000.
  - Dùng `OfflineTts` sherpa đã có; family phải verify (Matcha vs VITS) trước khi viết core.
  - Không bundle APK; không auto-download; một pointer OfflineTts tại một thời điểm; generate trong isolate.
  - Cần URL/tarball chính thức (onnx + vocoder/lexicon/tokens) — owner giữ local.
  - A/B 5 câu VI (thanh hỏi/ngã, Pali, câu dài) trước khi implement.
- Lịch sử:
  - 2026-09-15 | created | owner via arena/01a08043-in4up | thảo luận VieNeu; chốt “sau này tiện thì làm”

### PLAN-028 — Catalog tải Piper TTS trong Quản lý Model (HF rhasspy/piper-voices)
- Nguồn: người sở hữu (2026-09-15, qua agent arena/01a08043-in4up)
- Trạng thái: doing
- Chi tiết:
  - UI “Tải giọng”: ưu tiên VI / EN / ZH / HI, nút xem thêm ngôn ngữ khác.
  - Nguồn catalog: https://huggingface.co/rhasspy/piper-voices/tree/main
  - Cài: thử k2-fsa `vits-piper-*.tar.bz2` trước (có tokens+espeak), fallback HF onnx+json + tokens fallback.
  - Sinhala: piper-voices chưa có giọng si — ghi rõ, không bịa model.
    (Đúng ở thời điểm 2026-09; **hết hiệu lực 2026-11-28** — xem lịch sử.)
- Lịch sử:
  - 2026-09-15 | created→doing | agent arena/01a08043-in4up
  - 2026-12-09 | cập nhật sự thật nguồn (PIPER-SRC-001, nhánh `arena/8490cea7-in4up`)
    | piper-voices **ĐÃ có** `si_LK-google-medium` (HF commit `7d19129`,
    2026-11-28; ONNX 76.772.275 B) ⇒ câu "chưa có giọng si" ở trên không còn
    đúng. Đã thêm offer + bỏ `si_LK` khỏi `unavailableLanguages`; KHÔNG đưa vào
    nhóm ưu tiên (owner chưa chốt). `my_MM` + `ta_LK` vẫn chưa có giọng
    (kiểm lại cùng ngày)

### PLAN-029 — Đồng bộ lưu trữ Learn by Heart đa thiết bị (LHB-006)
- Nguồn: người sở hữu (2026-09-23, qua agent arena/01a0d016-in4up) —
  "đồng bộ lưu trữ cho các bài lưu trong tool học thuộc lòng, như WordList đã có".
- Trạng thái: done (code + CI xanh trên `arena/01a0d016-in4up`; còn nghiệm thu 2 thiết bị)
- Milestone đề xuất: cùng đợt với hạ tầng sync hiện có (ADR-0005/WordList) —
  không cần milestone mới.
- Vì sao có plan này: rà `docs/project/**` + `docs/adr/**` ngày 2026-09-23 →
  **chưa từng có kế hoạch/card cho sync LHB**:
  - `INTEGRATE-1` chỉ nói knowledge module (evidence/ReviewEvent).
  - `AUDIT-2026-08-21` §4: sync hiện tại phạm vi `vocabulary_v2` + meta.
  - LHB chỉ lưu SharedPreferences cục bộ ⇒ đổi máy là mất tiến độ SRS.
- Chi tiết kế hoạch (đã triển khai):
  - Nguyên tắc: offline-first như WordList — local ghi trước, cloud là lớp phủ;
    pull-trước/push-sau; pending queue + bia mộ; LWW "cloud thắng" trừ khi bản
    cục bộ đang chờ đẩy và mới hơn; mọi mutation `markPending` (kể cả khi chưa
    đăng nhập); lần đầu bật sync + cloud trống → đẩy toàn bộ lên.
  - Phạm vi dữ liệu: bài thuộc lòng (nội dung + tiến độ FSRS + yêu thích) +
    nhịp học (streak/lastActiveDate). KHÔNG sync audio/cue image URL file local.
  - Kênh: Firestore plugin (Android/iOS/Windows/Web) hoặc Firestore REST
    (Linux — ADR-0005), cùng uid, cùng schema.
  - UI: icon trạng thái + sheet đồng bộ ở hub LHB; chuỗi 6 ngữ (rule #5).
  - Quyết định kiến trúc: **ADR-0006** (đọc trước khi sửa vùng này).
- Nghiệm thu (AT 6 bước trong ADR-0006 §AT): 2 thiết bị thật + 1 máy Linux
  (REST). Ghi kết quả vào card KANBAN LHB-006.
- Bằng chứng CI (2026-09-23): run 35922641394 🟢 (analyze + rule #5) và
  35923191460 🟢 (thêm bước "LHB tests": 47 test, gồm 19 test LHB-006).
- Lịch sử:
  - 2026-09-23 | created→doing | agent arena/01a0d016-in4up | chưa có kế hoạch
    cũ → viết PLAN-029 + ADR-0006 và triển khai code (merge thuần + sync
    service + pending/bia mộ + badge/sheet hub + test); chờ CI + nghiệm thu
  - 2026-09-23 | 21:35 UTC | doing→done (code + CI xanh) |
    agent arena/01a0d016-in4up | commits `6c96d0e`→`fc1e0d3`; App Analyze
    run 35922641394 🟢 + 35923191460 🟢 (47 test LHB); còn nghiệm thu 2 thiết bị
### PLAN-030 — Cabin Save: lưu ghi âm + text phiên dịch, gửi sang Tab Đọc (CABIN-SAVE-001)
- Nguồn: người sở hữu (2026-09-24, qua agent arena/01a0d363-in4up)
- Trạng thái: accepted (chốt phạm vi: cả 3 bước)
- Milestone đề xuất: M3
- Quyết định đã chốt với người sở hữu:
  - Text mặc định: **song ngữ** (nguồn + dịch); sheet cho đổi Nguồn / Dịch / Song ngữ.
  - Ghi âm mặc định **WAV** (PCM16 16 kHz mono); Settings có tùy chọn **nén** (xem rủi ro R2).
  - Khi Dừng: **hiện sheet hỏi lưu**; Settings có công tắc **tự lưu không hỏi**.
- Kiến trúc:
  - Engine Offline (sherpa): **tee** luồng PCM `AudioRecorder.startStream` hiện có → (a) Zipformer, (b) `CabinSessionRecorder` ghi WAV streaming xuống đĩa (không mở mic lần 2).
  - Engine hệ thống: không ghi âm song song (Android giữ mic độc quyền) → chỉ lưu text; nút ghi âm mờ + tooltip gợi ý chuyển Offline.
  - Mỗi phiên: `AppDocuments/cabin_sessions/<yyyyMMdd_HHmmss>/` gồm `audio.wav`, `transcript.lrc` (mốc = caption final − lúc bắt đầu ghi), `session.json` (lang, engine, thời lượng, số câu).
  - Chống mất dữ liệu: WAV ghi dần + caption final append ngay; mở lại app → vá header WAV phiên dở, liệt kê là "phiên chưa hoàn tất".
  - Tab Đọc: dùng luồng `.lrc` sẵn có (`TextProvider.loadTextFile` + `RecentFilesService.addOrUpdate`); bước 3 gắn WAV làm audio kèm LRC.
- Bước:
  1. Lưu text LRC/TXT + "Lưu & mở trong Tab Đọc" (cả 2 engine) + Settings (định dạng, tự lưu).
  2. Ghi WAV (engine Offline) + phục hồi phiên dở.
  3. Ghép audio+LRC trong Tab Đọc + màn "Phiên đã lưu" (nghe lại / mở Đọc / chia sẻ / xoá).
- File: mới `features/cabin/models/cabin_session.dart`, `services/cabin_session_recorder.dart`, `services/cabin_transcript_exporter.dart`, `widgets/cabin_save_sheet.dart`, `screens/cabin_sessions_screen.dart`; sửa `stts_cabin_service.dart`, `live_cabin_screen.dart`; ARB vi/en + hi/zh/zh_TW/si; test exporter (LRC timestamp), WAV header, recovery.
- Rủi ro:
  - R1: không có Flutter SDK trong sandbox agent → dựa CI `app_analyze.yml`.
  - R2: repo chưa có thư viện nén audio; `record` không transcode được PCM đã ghi. Tuỳ chọn nén cần hoặc thêm dependency mới, hoặc MediaCodec native (Android) — cần người sở hữu duyệt trước khi thêm (có thể để tuỳ chọn nén ở trạng thái "sắp có" trong bước 1–3).
  - Không đụng `lib/ffi/` / UltraTimeStretch.
- Lịch sử:
  - 2026-09-24 | created+accepted | agent arena/01a0d363-in4up | lập kế hoạch, người sở hữu chốt 4 quyết định
  - 2026-09-25 | accepted→doing | agent arena/01a0d363-in4up | code bước 1–3 (Tab Đọc nhận LRC; nghe lại audio trong màn Phiên đã lưu, WAV+LRC cùng tên để tab Nghe tự bắt sidecar); tuỳ chọn nén để "sắp có"

### PLAN-032 — Tầng Server API cho AI: cloud + LAN server, BYOK, offline-first (API-001..006)
- Nguồn: người sở hữu (2026-09-26/27, qua agent arena/01a0ddd1-in4up) — yêu
  cầu tư vấn + triển khai tầng API để giải phóng RAM/nhiệt/thời gian load
  model cho app; kèm câu hỏi chốt mô hình đặt server (cloud / PC LAN /
  cùng Android) → chốt A+B, bỏ C (Phụ lục B `docs/server_api_tu_van.md`).
- Trạng thái: doing (WP0 done trên `arena/01a0ddd1-in4up`; WP1 code+CI 🟢
  trên `arena/01a0df5b-in4up` — run 36346119791; WP2 code+CI 🟢 trên
  `arena/01a0df5b-in4up` — run 36348644820; WP1+WP2 còn AT thiết bị)
- Kiến trúc (ADR-0008):
  - Chuẩn duy nhất OpenAI-compatible; 1 client dùng cho mọi nhà cung cấp
    (cloud: Groq/Gemini/OpenRouter/OpenAI; LAN: Ollama/LM Studio/llama-server/
    Speaches/Kokoro). BYOK — app không kèm key; mặc định TẮT + offlineFirst.
  - Routing từng năng lực: offlineFirst (mặc định) / onlineFirst /
    offlineOnly + fallback 2 chiều. Giữ on-device: live STT (Zipformer),
    VAD Silero, ML Kit + engine offline (lớp fallback cuối).
  - Engine remote cắm vào interface có sẵn: AiEngine (WP1), SttEngine (WP2),
    TranslationEngine (WP3), TtsEngine (WP4) — không viết lại facade.
  - Bảo mật: cleartext http chỉ host nội bộ; không log key; apiKey tạm
    SharedPreferences (chờ duyệt flutter_secure_storage để migrate).
- Work package (chi tiết đầy đủ `PROMPT_AGENT_SERVER_API.md`):
  - WP0 (API-001) — nền: ADR + provider store + client + màn "Server & API"
    (test `/v1/models`, model list động, routing prefs). KHÔNG đụng engine.
  - WP1 (API-002) — AiEngineRemote: chat/analysis + SSE streaming, fallback
    Gemma/mock. WP2 (API-003) — SttEngineRemote: bóc băng file dài theo chunk
    VAD, ghi cùng LRC cache. WP3 (API-004) — LlmMtEngine dịch (giữ slot
    glossary `__G{n}__`). WP4 (API-005) — TTS OpenAI-compat vào engine-order.
    WP5 (API-006, tùy chọn) — docker-compose "Server Box" cho LAN.
- Lịch sử:
  - 2026-09-26 | created (doing WP0) | agent arena/01a0ddd1-in4up | tư vấn
    `docs/server_api_tu_van.md` + prompt giao việc + ADR-0008 + code WP0
  - 2026-09-26 | WP1 doing (API-002) | agent arena/01a0df5b-in4up |
    AiEngineRemote (chatStream SSE + analysis qua fromGemmaJson) + routing
    facade theo AiRoutingPrefs + màn chat streaming/nút Dừng + test thuần
    `test/ai_wp1_remote_test.dart`; chi tiết card API-002 trong KANBAN
  - 2026-09-27 | WP1 CI 🟢 (API-002) | agent arena/01a0df5b-in4up | run
    36346119791 xanh toàn bộ sau khi fix 4 lỗi analyze qua 21 vòng bisect CI
    (chi tiết + bài học: card API-002 KANBAN, bẫy 5.23/5.24 trong skill
    ci-red-debugging); còn nghiệm thu AT trên thiết bị thật (Ollama LAN +
    Gemini streaming, cắt mạng giữa lúc generate, routing offline-only)
  - 2026-09-27 | WP3 (API-004) code | agent arena/01a0df5e-in4up | WP0 đã
    xong (API-001 done); code WP3 trên nhánh con của tip WP0:
    `LlmMtEngine` (giữ slot `__G{n}__`, routing chèn chuỗi dịch) +
    `chatCompletion` vào client WP0 + test thuần — chi tiết card API-004
    trong KANBAN
  - 2026-09-28 | merge leader 251e | agent arena/01a0df5e-in4up | pull
    `origin/arena/01a0251e-in4up` vào nhánh WP3; adopt numbering của leader
    cho plan này (PLAN-031→032, ADR-0007→0008) — nội dung WP3 không đổi
  - 2026-09-28 | WP2 doing (API-003) | agent arena/01a0df5b-in4up |
    transcribeAudio multipart + AiTranscription (in4up_ai); SttEngineRemote
    (chunking + offset stitch + single-flight + energy-scan silence) +
    enum remote + registry (in4up_stt, +path dep in4up_ai — acyclic);
    facade processingRemote + transcribeAuto fallback API; UI auto-TOC
    "Whisper qua API" + i18n rule #5; test thuần
    `test/ai_wp2_stt_api_test.dart`. Run đầu 36347966404 ĐỎ (2 lỗi analyze
    — xem card API-003); chờ run kế sau fix
  - 2026-09-28 | WP2 CI 🟢 (API-003) | agent arena/01a0df5b-in4up | run
    36348644820 xanh toàn bộ (analyze + rule #5 + LHB + Cabin) sau khi fix
    2 lỗi analyze bằng static review (không cần bisect — log/artifact vẫn
    bị chặn khỏi sandbox); còn nghiệm thu AT trên thiết bị thật
    (whisper-large-v3 Groq/Speaches, file 30–60p, cắt mạng giữa chừng)

### PLAN-031 — Cụm từ + cấu trúc câu trong tab Đọc (chỗ "Loại từ, CEFR") · 📋 proposed
- *(Số cũ PLAN-029 — đổi thành 031 ngày 2026-09-27 khi gộp nhánh tích hợp `arena/01a0251e-in4up`,
  vì 251e đã dùng PLAN-029 cho LHB-006 và PLAN-030 cho Cabin Save.)*
- **Nguồn:** người sở hữu (2026-09-24, qua agent `arena/01a0d344-in4up`).
- **Yêu cầu:** nhận diện **cụm** (NP/VP/AdvP/"cụm …") + **cấu trúc câu** (hỏi/khẳng định/phủ định;
  thì quá–hiện–vị; hoàn thành; tiếp diễn) + **công thức** `S + V + …`, gắn đúng chỗ badge
  "Loại từ · CEFR" trong tab Đọc.
- **Trạng thái:** 📋 proposed — kế hoạch đầy đủ ở `docs/project/PLAN-031-cau-truc-cau-read-tab.md`;
  ADR: `docs/adr/0007-cau-truc-cau-lop-rieng-line-first.md`; KANBAN: `READ-GRAM-001`.
- **Đặc tả đã kiểm chứng:** `tool/grammar_probe/` (engine + 3 corpus JSON + runner). Số **trung thực**
  trên bộ đóng băng: **17/25 case (68%)** lúc đóng băng; **18/25 (72%)** sau khi người sở hữu chốt
  quy ước câu hỏi đuôi (đổi do quy ước, không do engine). 7 lỗi còn lại ⇒ 3 nguyên nhân gốc.
- **Lộ trình:** P1 sheet-section (2,5–4 ngày) → P2 sửa 4 lỗi + ghép câu vắt dòng + nút bật/tắt nhanh
  trên thanh công cụ đáy (2–2,5 ngày) → P3 panel + block AI (1–2 ngày).
- **Đã chốt (2026-09-24):** câu hỏi đuôi = "khẳng định + hỏi đuôi"; câu vắt dòng = phân tích theo dòng
  rồi ghép ở P2; khối trong sheet ON, nhãn cấp dòng OFF **kèm nút bật/tắt nhanh trên thanh công cụ**.
- **Lịch sử:**
  - 2026-09-24 | created→proposed | ai (arena/01a0d344-in4up) | spike + kế hoạch; chờ chốt 3 điểm §10
  - 2026-09-24 | proposed (giữ nguyên) | ai (arena/01a0d344-in4up) | chốt §10.1 câu hỏi đuôi; còn 2 điểm
  - 2026-09-24 | proposed (giữ nguyên) | ai (arena/01a0d344-in4up) | chốt đủ 3 điểm (§10.1–§10.3);
    kế hoạch sẵn sàng code P1 — chờ lệnh bắt đầu
### PLAN-034: Whisper đúng bảng chữ + Ảnh từ vựng lấy từ mạng (IMG-WEB-001 · STT-LATIN-001)
- **Nguồn (owner 2026-09-14):**
  1. "Sao sound to text tạo lời từ file mp3 tiếng Hindi và đã chọn đúng ngôn ngữ
     này thì nó ra chữ latin thay vì chữ hindi?"
  2. "Worklist đã có thể thêm hình, tuy nhiên thường nên ưu tiên chọn hình trên
     mạng vì hình ở máy ít khi có… sau này mới kết hợp thêm chụp hình/xóa phông
     để thêm vào hình từ vựng (ML Kit)" + "lưu ý là tìm kiếm ảnh phải có key api nhé".
- **STT-LATIN-001 — mục tiêu:** đã chọn ngôn ngữ thì lời ra ĐÚNG bảng chữ.
  - `WhisperLanguage` (in4up_stt/utils): whitelist đúng `g_lang` của
    whisper.cpp (100 mục), bỏ region ('hi-IN'→'hi'), alias (fil→tl, iw→he,
    ISO-639-2/T), mã Whisper không có (Pali 'pi') → 'auto' thay vì giết job.
  - Chuẩn hóa ở MỌI biên: mobile plugin (chunked + 1-shot), FFI, CLI, strategy.
  - Bỏ ep 'auto'→'en' ở auto-TOC (auto-detect thật, qua `whisper.h` contract).
  - Model theo script: AUTO chọn base/small… cho ngôn ngữ ngoài Latin
    (`getBestModelLevelForLanguage`); chip model người dùng bấm được tôn trọng
    (`honorWhisperModel`/`allowModelDowngrade`) — hết cảnh "chọn SMALL vẫn chạy tiny".
  - Script guard: `latinizedFor` → `PlayerProvider.lastSttScriptWarning` →
    cảnh báo + hướng dẫn ở tab Nghe (đã dịch en/hi/zh/zh_TW/si).
- **IMG-WEB-001 — mục tiêu:** chạm ô hình = tìm ảnh TRÊN MẠNG trước, qua API key.
  - `VocabImagePickerSheet` (web mặc định, tự tìm khi mở; "Trong máy" thứ hai;
    bỏ ảnh; chừa enum cho `camera`).
  - `VocabImageWebService`: Pexels/Unsplash (cần key) → Openverse (token
    khuyến nghị) → Wikimedia Commons; parser thuần + test; chặn HTML giả ảnh.
  - `VocabImageApiConfig`: key theo provider trong SharedPreferences HOẶC
    `--dart-define=VOCAB_IMAGE_PROVIDER/API_KEY`; **không commit key vào repo**.
  - `VocabImageService.saveFromUrl/saveFromBytes` → ảnh nằm trong app storage
    (ôn offline được), dedup MD5 như ảnh gallery.
- **Owner chốt (2026-09-15):** Pexels + Unsplash CÙNG bật (fallback
  Openverse → Wikimedia Commons khi chưa có key); key đặt ở CẢ HAI nơi: dán
  trong app (SharedPreferences) và `--dart-define` trong `build.yml`
  (secret `VOCAB_IMAGE_API_KEY` + var `VOCAB_IMAGE_PROVIDER`, đã nối vào 3 job
  build); "thêm từ" nhanh cũng có nút/action gán hình
  (`VocabImageQuickAddButton` + `attachVocabImage`).
- **Chờ owner:** dán key thật (app hoặc GitHub secrets); nghiệm thu máy:
  Hindi + chip SMALL phải ra Devanagari.
- **Bước sau (đề xuất):** camera + ML Kit Subject Segmentation (xóa phông) +
  Object Label → chụp đồ vật thật gán vào từ vựng.
- **Mở rộng 2026-09-28 (owner chốt):** cách gán ảnh = **mặc định tự tìm rồi chạm
  chọn**; ai muốn nhanh hơn thì bật toggle **"Tự gán ảnh đầu tiên"** trong dialog
  Cài đặt ảnh (key `vocab_image_auto_assign`, lưu theo máy, mặc định tắt). Bật
  thì thêm từ là gán luôn ảnh đầu tiên tìm được mà không mở sheet; không gán
  được (thiếu key/mạng/không ra ảnh) thì bỏ qua im lặng, KHÔNG chặn việc lưu từ.
- **Ghi chú đánh số:** khởi đầu là `PLAN-027`; `arena/01a0251e-in4up` đã dùng
  027…032 ⇒ đổi thành `PLAN-033` khi rebase (2026-09-28); `OCR-001` (PR #61) lại
  chiếm `PLAN-033` ⇒ số chốt là **`PLAN-034`**. Nội dung không đổi, chỉ đánh số
  lại — không đụng entry của agent khác.

### PLAN-033 — OCR: ML Kit Text Recognition v2 + Document Scanner làm nguồn văn bản thứ 4 (OCR-001)
- Nguồn: người sở hữu (2026-09-15, qua agent arena/01a09c9a-in4up) — chốt phạm vi
  CHỈ làm Text Recognition v2 (OCR) + Document Scanner, bỏ qua phần còn lại của ML Kit.
- Trạng thái: doing (code xong T1–T5 + T7–T8; CI 🟢 run 36348760217; chờ nghiệm thu thiết bị)
- Milestone đề xuất: M2
- Chi tiết: ảnh chụp trang sách / sách scan / PDF image-only → văn bản nạp vào Text
  Studio, để những nguồn này vào được pipeline CEFR · tra từ · Read Mode như PDF có
  text layer. Quyết định kiến trúc: `docs/adr/0009-mlkit-text-recognition-ocr.md`.
  Kế hoạch thi công + trạng thái từng task: `docs/mlkit_ocr_integration_plan.md`.
  On-device hoàn toàn (model ship kèm Play services / iOS SDK) → không tải gì lúc
  bootstrap, khác ML Kit Translation. Chỉ Android + iOS; desktop/web ẩn nút.
  Ghép vào `TextProvider.loadFromString` để kế thừa pipeline phân tích sẵn có,
  KHÔNG xây pipeline song song; provenance dùng `TextSourceType.ocr` + refType
  `'ocrImage'` để reopen = QUÉT LẠI ảnh (không gọi `loadTextFile` trên JPEG).
- Lịch sử:
  - 2026-09-15 | created | agent arena/01a09c9a-in4up | ADR + plan + T1–T5, T7, T8
  - 2026-09-27 | doing | agent arena/01a09c9a-in4up | sandbox re-clone làm mất 5
    commit → pull lại `arena/01a0251e-in4up` (755b474, +48 commit) và re-apply toàn
    bộ phần OCR; đổi số ADR-0005→0009, PLAN-029→033 vì upstream đã chiếm số
  - 2026-09-27 | doing | agent arena/01a09c9a-in4up | CI xanh sau khi sửa 2 error
    (Document Scanner 0.5.0 dùng `documentFormats` dạng Set + `images` nullable —
    khác API master/0.6.x đã đối chiếu nhầm); merge tip `b90ba3e` (PR #57)

### PLAN-035 — PDF Batch OCR + Dịch màn hình in-app (PDF-OCR-002 · XLAT-SCR-001/002)
- Nguồn: người sở hữu (2026-10-05, qua agent arena/01a10b7e-in4up) — kèm tư vấn
  Gemini về 2 hướng dịch màn hình (in-app ~95% khả thi thuần Flutter trước;
  system-wide native sau).
- Trạng thái: doing (phần in-app + batch OCR: code + test thuần xong, chờ CI +
  nghiệm thu thiết bị; system-wide: proposed, prompt bàn giao
  `PROMPT_AGENT_DICH_MAN_HINH.md` cho agent khác)
- Milestone đề xuất: M2
- Chi tiết: kế hoạch đầy đủ `docs/pdf_ocr_batch_va_dich_man_hinh_plan.md`; quyết
  định kiến trúc `docs/adr/0010-dich-man-hinh-in-app-truoc.md`. Ba mảnh:
  (1) **Batch OCR PDF** — sheet chọn phạm vi trang hiện tại / khoảng / toàn bộ,
  runner bền lỗi + cancel + skip trang có lớp chữ, kết quả qua preview/SỬA của
  OcrFlow rồi nạp TextProvider (mở rộng ADR-0009, 0 dependency mới);
  (2) **Dịch màn hình in-app** — nút 🌐 trên PdfToolbar → dịch trang hiện tại
  (câu từ `extractSentences`, trang scan tự OCR 1 trang) → panel song ngữ trên
  thanh TTS, cache ~6 trang, tái dùng 100% TranslationService + TranslationCache
  + glossary; (3) **System-wide** (XLAT-SCR-002) — lane native riêng:
  MediaProjection + bubble overlay Android, Dart OCR + dịch, prompt bàn giao
  có sẵn 8 task + 7 tiêu chí nghiệm thu.
- Lịch sử:
  - 2026-10-05 | created → doing | agent arena/01a10b7e-in4up | ADR-0010 +
    plan + code in-app/batch (5 file lib + 2 file test + i18n 30 entry
    priority overrides) + prompt XLAT-SCR-002; chờ CI + nghiệm thu thiết bị

### PLAN-036 — Dịch màn hình TOÀN HỆ THỐNG trên Android: thi công P1 (XLAT-SCR-002)
- Nguồn: người sở hữu (2026-10-05, prompt giao việc "XLAT-SCR-002 · System-wide
  Screen Translator") — qua agent arena/01a10bdd-in4up. Đây là MẢNH (3) của
  PLAN-035 được tách ra thi công; PLAN-035 giữ nguyên phần in-app + batch OCR.
- Trạng thái: doing (code P1 xong; chờ CI + nghiệm thu thiết bị thật)
- Milestone đề xuất: M2
- Chi tiết: bong bóng nổi trên mọi ứng dụng → bấm → chụp màn hình
  (MediaProjection) → OCR ML Kit có bbox → dịch bằng ĐÚNG engine user đang
  chọn → overlay đè bản dịch lên từng khối chữ (kiểu Google Lens/NormCap).
  Kiến trúc: `docs/adr/0011-dich-man-hinh-toan-he-thong-lane-native.md` —
  chụp + vẽ ở native Kotlin, hiểu chữ + dịch ở Dart (engine Flutter nền qua
  FlutterEngineGroup), tái dùng 100% OcrService + TranslationService + cache,
  KHÔNG tải model tự động (thiếu gói offline thì báo rõ `missingModel`).
  Phạm vi P1 = Android. iOS KHÔNG làm (hệ thống không cho overlay toàn cục).
  P2 ghi nhận, chưa làm: desktop Linux/Windows (maim/scrot + Tesseract +
  cửa sổ trong suốt), script OCR ngoài Latin (CJK — cần ADR riêng), capture
  liên tục theo vòng lặp.
- Lịch sử:
  - 2026-10-05 | created | agent arena/01a10bdd-in4up | ADR-0011 + card
    KANBAN XLAT-SCR-002 + lane Dart/native/UI/i18n/test thuần
  - 2026-10-05 | rebase lên 251e | agent arena/01a10bdd-in4up | đổi số
    PLAN-035→036 vì upstream (arena/01a10b7e-in4up) đã chiếm PLAN-035 cho
    mảnh in-app + batch OCR; ADR giữ số 0011 (0010 là lane in-app)
  - 2026-10-05 | CI xanh sau rebase | agent arena/01a10bdd-in4up | run
    37337092117 xanh toàn bộ trên nền tip 251e (kèm fix `intl` 0.20.3→0.20.2
    vì flutter_localizations của Flutter 3.44.1 ghim đúng 0.20.2); phần còn
    lại bàn giao trong `PROMPT_AGENT_DICH_MAN_HINH_P2.md`

### PLAN-037 — Dịch màn hình toàn hệ thống trên Windows (XLAT-SCR-WIN-001)
- Nguồn: người sở hữu (2026-10-20) — Windows `.exe` hiện báo tính năng 7
  chỉ có Android; yêu cầu chụp/dịch toàn màn hình và kéo chọn vùng.
- Trạng thái: proposed — đã lập phạm vi/kiến trúc/AT; chưa có code Windows,
  chưa build native, chưa nghiệm thu.
- Milestone đề xuất: M2.
- Chi tiết: `docs/plans/windows_screen_translate_plan.md`. Tách lane Windows
  khỏi native Android; ưu tiên capture một frame theo thao tác người dùng, chọn
  display, kéo khung vùng + Esc/Enter, OCR bounding boxes và overlay dịch.
  Tái dùng models/controller/cache/`TranslationService`; ML Kit OCR hiện không
  hỗ trợ desktop nên W0 phải chọn Windows OCR adapter (so sánh Windows OCR API
  và Tesseract) cùng capture API/interop, minimum OS, DPI, packaging trong ADR
  bổ sung trước khi code. Không capture nền, không lưu/upload ảnh, không lách
  protected content. Phases W0–W4 và 7 tiêu chí nghiệm thu nằm trong plan.
- Lịch sử:
  - 2026-10-20 | proposed | agent Arena | chuyển yêu cầu “Chỉ Android” thành
    kế hoạch Windows có WGC/Win32 spike, full-screen + drag-region flow,
    multi-monitor/DPI, OCR seam, privacy, CI và nghiệm thu máy thật.

### PLAN-038 — Nguồn phát âm thống nhất (TTS · từ điển · YouGlish) + nối vào mọi chỗ tra từ (PRON-001..005)
- Nguồn: người sở hữu (2026-10-24) — "I4U · different voice video": nghe giọng
  người thật cho **từ đang chọn** và **từ đã lưu**; đề bài ban đầu do Gemini gợi ý
  (thêm tab YouGlish vào `word_detail_sheet` ở Tab Đọc) — đã phản biện và sửa
  hiện trạng trong ADR-0015 (Tab Đọc không dùng file đó, sheet không có tab,
  YouGlish đang có 3 bản copy chứ không phải 1 service).
- Trạng thái: **PRON-001 ✅ done** (code + CI 🟢 run 40161591892 + **đã merge
  PR #107** vào `arena/01a0251e-in4up`; còn owner nghiệm thu máy). **PRON-002 🟡
  code xong 2026-10-26** trên `arena/508531fd-in4up` (hàng Phát âm dùng chung ở
  tab Đọc: policy nguồn thuần Dart + `WordPronunciationRow` 3 mode +
  pause/restore + watchdog 8 s + nợ iOS inline playback của PRON-001 đã trả —
  chi tiết PLAN-038 §2.1) ⇒ **CI 🟢 run 40235361999**, còn owner QA máy, chờ merge
  qua PR #112. PRON-003 / 004 / 005: proposed — khung + 4 quyết định đã chốt:
  (1) giữ cách nạp trang youglish.com trong WebView như hiện tại, owner xin phép
  YouGlish song song, có kill-switch `youglish.enabled`; (2) phạm vi = **mọi**
  điểm vào tra từ (Đọc · Vườn nhớ · WordList · PDF · YouTube); (3) kích hoạt =
  **một nút, lazy** (WebView chỉ dựng khi bấm), không tab, không preload;
  (4) mở sheet phát âm thì **pause & restore** playback/TTS.
- Kiến trúc: `docs/adr/0015-nguon-phat-am-va-ban-tin-youglish.md`.
- Chi tiết thi công + tiêu chí nghiệm thu từng PR: `docs/plans/PLAN-038-nguon-phat-am-youglish.md`.
- Milestone đề xuất: M2 (PRON-001/002) → M3 (PRON-003); PRON-004 blocked chờ
  trả lời của YouGlish + sửa Điều khoản/Privacy (link YouTube ToS, Google Privacy
  Policy, "powered by YouGlish.com" luôn thấy, player ≥200×200).
- Lịch sử:
  - 2026-10-24 | proposed | agent Arena | kiểm code (word_actions_sheet 1179 dòng
    không có TabBar; youglish_mini_sheet tự copy _buildUrl và bị `.take(5)`;
    YouGlishScreen không nhận initialWord; DictEntry.audioPath không UI nào dùng;
    chưa có setMediaPlaybackRequiresUserGesture) → ra ADR-0015 + plan 4 PR,
    chưa sửa dòng code nào.
  - 2026-10-24 | proposed→doing | agent Arena `arena/06e5aef5-in4up` | PRON-001
    thi công xong (gom `YouGlishView`/`YouGlishUrl`/`YouGlishPrefs`, 3 điểm vào
    thành shell, golden test + bước CI); PRON-002..004 chờ duyệt PR này.
  - 2026-10-24 | proposed | agent Arena `arena/06e5aef5-in4up` | owner duyệt
    khung → rebase lên tip 251e `3986433` (12 commit: DICT-CLEAN-001/
    WORD-INSIGHT-001, screen-translate, STT); đối chiếu lại từng nhận định, sửa
    ADR thành số 0015 (0014 đã bị nhánh 251e dùng), thêm điểm vào #7
    `dict_entry_detail_sheet.onSpeak` vào bảng phạm vi.
  - 2026-10-26 | doing | agent Arena `arena/508531fd-in4up` | docs đối chiếu 12
    commit mới (PR #112) rồi **thi công PRON-002**: 4 file mới trong
    `features/word_lookup/` (policy · row · session · prefs), `git mv` mini sheet
    về `screens/tools/youglish/`, cấy vào `word_actions_sheet` + `word_mini_pop`,
    `YouGlishView.onLoaded` + `WKWebViewParams` (pubspec + lock), 7 chuỗi vào
    `priority_ui_overrides`, test thuần Dart + bước CI "PRON-002 tests".

### PLAN-039 — Tab Nghe: phát nhiều bài và chuyển bài
- Nguồn: người sở hữu (2026-10-27, qua agent `arena/bf95d3ae-in4up`).
- Trạng thái: doing — đã viết code và test; chờ CI, review độc lập và nghiệm thu thiết bị.
- Milestone đề xuất: M2, mở rộng thư viện Nghe `I4U18-LISTEN-LIB-001`.
- Chi tiết: [phương án Tab Nghe](../plans/PLAN-039-tab-nghe-danh-sach-phat.md).
  Tái dùng playlist và bộ phát hiện có; bổ sung queue phiên phát, tự chuyển
  bài và nút bài trước/bài sau, giữ tua ±10 giây. Phương án gồm chính sách
  tiếp tục vị trí, lặp A–B, xử lý lỗi/định danh nguồn và nghiệm thu thiết bị;
  chủ dự án đã duyệt các mặc định trong phương án.
- Lịch sử:
  - 2026-10-27 | created→proposed | agent `arena/bf95d3ae-in4up` | fetch/rebase
    251e `0556f82`, khảo sát các điểm vào và lập phương án; chưa thay đổi code.
  - 2026-10-28 | 2026-10-27 19:41 UTC | proposed→doing | agent
    `arena/bf95d3ae-in4up` | owner duyệt mặc định; code, test dự thảo,
    ADR-0019 và hồ sơ review; chưa chạy Flutter/CI hay nghiệm thu thiết bị.


### PLAN-040 — Karaoke đồng bộ trên Nghe và Hiểu
- Nguồn: người sở hữu (2026-10-28, qua agent `arena/bf95d3ae-in4up`).
- Trạng thái: doing — CI code tích hợp xanh; rebase Kanban 251e `de52915`,
  chờ CI PR, review độc lập, build Android và nghiệm thu thiết bị.
- Milestone đề xuất: M2, card KARAOKE-001.
- Chi tiết: theo thời gian phát/seek kể cả khi LRC vừa tạo xong lúc tạm dừng;
  đưa dòng vào vùng nhìn dựa trên vị trí thật với dòng cao thấp khác nhau;
  hai lựa chọn dùng chung và lưu lại (chỉ dòng hiện hành / dòng khác nhỏ mờ),
  giữ tương tác seek và ưu tiên cuộn tay của người dùng; dịch UI, test,
  review và nghiệm thu trên thiết bị. Không thay đổi/mất file LRC cũ.
- Lịch sử:
  - 2026-10-28 | created→doing | agent `arena/bf95d3ae-in4up` | owner yêu cầu
    trực tiếp; đang sửa timing và xây widget dùng chung.


### PLAN-041 — Tab Đọc: chrome theo nhóm và một cửa vào TTS (READ-UI-120)
- Nguồn: người sở hữu (2026-11-02, qua agent `arena/bada56c3-in4up`) — duyệt
  toàn bộ điều chỉnh sau biên bản audit `docs/read_tab_audio_ui_audit_1_20_0.md`.
- Trạng thái: doing — code + ADR-0021 + test pin + QA checklist đã có; PR
  #126 CI 16/16 xanh (`flutter analyze` + locale test + build + 13 job test),
  `mergeable = CLEAN`; còn nghiệm thu thiết bị 360×640.
- Card: `READ-UI-120` (KANBAN). Milestone đề xuất: M2.
- Phạm vi: gộp UI/state TTS nhưng **KHÔNG gộp 2 engine**; bỏ lệ thuộc bản dịch
  trước khi phát; dời toàn bộ chrome công cụ xuống một dock đáy như tab Nghe;
  gom «Hiển thị»/«Cài đặt» vào overflow cạnh ⚡; 3 nhóm × 3 trạng thái với
  mặc định gộp. Nguồn giữ nguyên ở trên cùng theo ý owner.
- Không làm: drag-drop nhóm, ẩn từng icon, auto-hide theo thời gian, đưa action
  cấp từ (`word_mini_pop` / `word_actions_sheet` / PRON-002) vào dock.
- Nghiệm thu: `docs/shell_manual_qa_checklist.md` mục 4.3 / 8.1 / 11.1;
  `test/read_chrome_layout_test.dart`, `test/read_ui_120_contract_test.dart`.
- Lịch sử:
  - 2026-11-02 | created→doing | agent | owner duyệt điều chỉnh, triển khai
    P0 (TTS) → P1 (dock) → P2 (nhóm/state/i18n/docs/test); sandbox không có
    Flutter SDK nên analyze/test chạy trên CI.
  - 2026-11-02 | doing | agent | PR #126; giải quyết xung đột KANBAN.md với
    base bằng merge giữ cả 2 card; CI 16/16 xanh sau khi sửa 1 pin nguồn;
    rút gọn nhánh thành 1 commit tuyến tính để mở lại lựa chọn *Rebase and
    merge* trên GitHub.

### PLAN-042 — Pháp thoại từ Drive: nguồn nội dung + tiến độ nghe (DHRM-001..004)
- Nguồn: người sở hữu (2026-11-03, qua agent `arena/c61e07dd-in4up`) — thư mục
  Drive công khai "12. PHÁP THOẠI CÁC NGÀI THIỀN SƯ HỆ THỐNG PA AUK - TIẾNG VIỆT"
  + bản nháp đặc tả `DharmaTalk`; kèm yêu cầu "lên kế hoạch tích hợp".
- Trạng thái: doing — P1 (DHRM-001) có code + test + i18n, **CI xanh**
  (`7e3be6b`); còn nghiệm thu thiết bị. P2–P5 proposed.
- Milestone đề xuất: M2 (mở rộng tab Nghe), tiếp sau PLAN-039.
- Chi tiết: [phương án](plans/PLAN-042-phap-thoai-drive-tich-hop.md), ADR-0022.
  - Đính chính 3 điểm của bản nháp: (a) khoá phải là **danh tính nội dung**
    (`episodeKey = drive:<fileId>`), không phải `driveFileId` gắn với path cache
    tạm; (b) `lastPosition`/`isCompleted` phải ở **store tiến độ riêng** để sync
    Drive không xoá trạng thái người dùng; (c) STT là hành động có chủ đích cho
    đoạn đang nghe, không tự chạy cả file 60–90 phút (pin/nhiệt).
  - Taxonomy thật (đọc công khai 2026-11-03): 7 collection A–G — không chỉ pháp
    thoại mà còn kinh tụng, sách nói, ebook, biểu đồ. Trọng tâm: 39 series pháp
    thoại ở C + 1 series đang giảng ở D.
  - Metadata: vị Thầy ở **tên thư mục series**, chủ đề ở **tên file**; cùng vị
    Thầy có nhiều cách viết (Revata/Reveta, Kumārābhivaṃsa/Kumurabhivamsa,
    SU Kovida/Ngài U Kovida) ⇒ cần `speakerKey` chuẩn hoá + bảng alias + sửa tay.
  - Bộ phân tích tên là **hàm thuần có test trên 44 tên thật**
    (`test/fixtures/dharma_drive_names.csv`, probe `tool/dharma_name_probe.py`);
    đã phát hiện 8 bẫy (B1..B13 không khớp `^\d+[.)]` và bị Drive sắp sai thứ tự
    `B10 < B2`; ngày `ddMMyy` không phân cách; một file chứa 2 buổi `05-06`;
    `(54 phút)`; `- end sound`; `En-Vi` bị nhận sai là `vi`…).
  - Nguồn phát theo thứ tự **đã-tải → tải-bền-vững (`audio_imports/dharma/`) →
    stream**; không lưu nội dung nghe dài ở `getTemporaryDirectory()/drive_cache`
    (bị dọn ⇒ mất vị trí). Stream phải dùng **header** `Authorization`, không
    nhét token vào query string.
  - Tái dùng: `AudioQueueItem`/queue PLAN-039, `SoundMark(kind: quote)` +
    `MemoryItem` cho "lời vàng" (P4), `AudioImportService`, i18n rule #5.
  - Sóng: P1a model+parser → P1b danh mục trên audio đã import → P2 import bền
    vững + sửa 13 chuỗi hard-code trong `google_drive_browser.dart` → P3 stream
    bằng header → P4 lời vàng → P5 STT theo đoạn. 9 acceptance test + bước CI
    mới `flutter test test/dharma/`.
  - Chờ chủ dự án chốt 6 mặc định (Q1–Q6, mục 13 của phương án).
- Không làm: ebook/PDF của Drive (thuộc tab Đọc), tóm tắt bằng LLM, đổi khoá dữ
  liệu cũ sang `episodeKey`, Drive trên Windows/Linux (không có plugin
  `google_sign_in` cho desktop).
- Lịch sử:
  - 2026-11-03 | created→proposed | agent `arena/c61e07dd-in4up` | đọc mã
    (`google_drive_service.dart`, `google_drive_browser.dart`,
    `player_provider.dart`, `player_stats_mixin.dart`), đọc taxonomy thật của
    thư mục Drive (7 collection), viết probe + fixture 44 tên thật, ADR-0022;
    chưa sửa code, chưa chạy Flutter (sandbox không có SDK).

### PLAN-043 — Worklist đa ngữ theo khái niệm trung tâm + 4 nâng cấp
- Nguồn: người sở hữu (2026-11-02); phạm vi được duyệt qua bản trực quan ngày 2026-11-03 và danh mục animation ngày 2026-11-05.
- Trạng thái: doing — code các mục 1 Pha A, 2, 3, 4 và 5 Pha 1–2 đã có; Analyze + PLAN-043 tests 🟢 run `42092342813`; `listen_queue_tests` 🟢 `42092342832`; web build 🟢 `42092329815`; còn nghiệm thu trên thiết bị.
- Milestone đề xuất: M2.
- Chi tiết: [kế hoạch Worklist](../plans/PLAN-043-worklist-da-ngu-khai-niem-trung-tam.md), [bản trực quan](../plans/PLAN-043-visual.html), [gói 100 concept](../plans/PLAN-043-animation-core-concepts.md), [ADR-0023](../adr/0023-nut-khai-niem-da-ngu-additive.md).
- Phạm vi: (1) ConceptNode additive, Pha A, nối chỉ khi user xác nhận; (2) đọc Từ + Nghĩa tuỳ chỉnh; (3) import hàng loạt qua prompt + AI trong app; (4) ảnh Pixabay/gộp nguồn/phân trang/normalize; (5) LottieFiles hướng dẫn + gói offline 100 pictogram CC0. Không bao gồm Concept phases B–E hay provider IconScout.
- Định danh: bản thảo ở nhánh feature ban đầu mang số PLAN-041/ADR-0021; sau rebase, 251e đã dùng PLAN-041 cho READ-UI-120 và ADR-0021 cho Tab Đọc, nên đổi sang PLAN-043/ADR-0023 để tránh trùng, không đổi nội dung/phạm vi.
- Lịch sử:
  - 2026-11-06 | proposed→doing | agent `arena/d2aeb948-in4up` | đăng ký lại trên tip 251e `c9135d2` sau rebase; CI pending.
  - 2026-11-05 | doing→doing (rebase CI xanh) | agent `arena/d2aeb948-in4up` | Analyze + PLAN-043 tests `42092342813`, listen_queue `42092342832`, web build `42092329815` đều xanh; chờ nghiệm thu máy.

### PLAN-044 — Tab Đọc: khôi phục thanh công cụ, nhãn IPA, tự cuộn theo dòng đọc (READ-UI-121)
- Nguồn: người sở hữu (2026-11-06, qua agent `arena/0f9bbb45-in4up`) — gửi 12
  issue sau bản 1.21.0, yêu cầu «issue cũ thì xem xét và giải quyết, còn lại để
  gửi AI khác»; kèm yêu cầu rebase newest từ 251e.
- Trạng thái: doing — đã rebase lên tip 251e `95f9e2f` (251e nhận thêm 25 commit
  trong lúc PR #135 mở); code + ADR-0024 + test pin + KANBAN `READ-UI-121` +
  QA 4.4 có trên nhánh; chờ CI và nghiệm thu thiết bị 360×640.
- Card: `READ-UI-121` (KANBAN). Milestone đề xuất: M2.
- Định danh: bản thảo dùng PLAN-043 / ADR-0023; sau rebase tip 251e `95f9e2f` đã
  có PLAN-043 (Worklist đa ngữ) và ADR-0023 (Nút Khái niệm đa ngữ) của agent
  `arena/d2aeb948-in4up`, nên đổi thành **PLAN-044 / ADR-0024**. Chỉ đổi số,
  không đụng entry của agent khác, không đổi nội dung/phạm vi (GOVERNANCE 3.3).
- Phạm vi (3 issue cũ của PR #126 / ADR-0021):
  1. Khôi phục «Không màu / Thông tin màu / Box từng từ ↔ Bôi nhiều chữ / Màu
     IPA / Đồng bộ tự động / ? / Chế độ Focus» bằng MỘT `ReadDisplayControls`
     dùng chung, 3 lối vào theo ngữ cảnh (icon dock 1 chạm, overflow ⚡, sheet
     Hiển thị); «Vị trí công cụ: Trên» lấy lại `ReadTopBar`.
  2. «Đồng bộ tự động» mở rộng: tự cuộn danh sách thường theo
     `PlaybackController.activeLineNotifier`, nhường 5s sau cú kéo tay, vẫn tắt
     được qua `read_auto_sync`. Giải thích công dụng cho owner trong ADR-0024.
  3. Dock đổi `Icons.abc` → `textIcon: 'IPA'` như thanh cũ.
- Không làm (để AI khác có ngữ cảnh tương ứng): bong bóng dịch, crash TTS ưu
  tiên sherpa, dịch Cabin nhân đôi dòng, PDF «Gần đây», pop từ vựng 4 mức độ,
  DeepLX/URL rác, offline Parakeet/sherpa chưa nạp model, vietnew/worlist,
  thông báo import bản NeMo. Danh sách đầy đủ trong card `READ-UI-121`.
- Không đụng: 2 engine TTS, `PlaybackEngine`/anchor/`TtsPlaybackOwner`, 4 cấm
  animation trên dock, pin `if (!readLibraryFull && _readModeIndex == 0)`,
  gate CI (chỉ nối thêm 1 file test thuần vào bước `read-act-tests`),
  `generated_legacy_ui_fallbacks.dart` (generator lệch sẵn).
- Nghiệm thu: `docs/shell_manual_qa_checklist.md` mục 4.4;
  `test/read_ui_121_contract_test.dart`, `test/read_ui_120_contract_test.dart`.
- Lịch sử:
  - 2026-11-06 | created→doing | agent `arena/0f9bbb45-in4up` | rebase 251e
    `c9135d2` (up-to-date), audit 12 issue, tách 3 issue cũ; triển khai
    D1–D4 của ADR-0024, 2 chuỗi i18n (pack 3508 × 8), 1 file test pin mới,
    cập nhật 1 pin cũ; nối test vào CI; sandbox không có Flutter SDK.
  - 2026-11-06 | doing→doing (rebase + giải xung đột) | agent | 251e tiến tới
    `95f9e2f` (M4U-IMPORT-003 + PLAN-043 Worklist) ⇒ hợp nhất `PLAN.md` theo
    append-only; sửa `tool/legacy_ui_english_overrides.json` (một merge sai đã
    chèn 4 entry SAU dấu `}` ⇒ `JSONDecodeError: Extra data` làm đỏ test
    Rule #5) thành JSON hợp lệ gồm đủ 4 chuỗi Parakeet + 2 chuỗi READ-UI-121;
    đổi ID như trên; lịch sử PR #135 rút gọn thành 1 commit tuyến tính.
    Chờ CI xanh trên head mới.

### PLAN-045 — I4U - Audit v1.21.0: 8 phản hồi nghiệm thu sau release 1.21.0
- Nguồn: người sở hữu (2026-11-06, qua agent `arena/4e91ed51-in4up`).
- Định danh: bản thảo trên nhánh `arena/4e91ed51-in4up` mang số **PLAN-043**;
  khi mở PR, tip `arena/01a0251e-in4up` (`b2ee8a4`) ĐÃ có PLAN-043 (Worklist đa
  ngữ) và PLAN-044 (READ-UI-121) ⇒ đổi thành **PLAN-045** để tránh trùng ID.
  Chỉ đổi số, không đổi nội dung/phạm vi (theo đúng cách xử lý của PLAN-044).
- Trạng thái: doing — code + 8 file test thuần + KANBAN/docs + **CI 42135090013 🟢** đã có; **chờ nghiệm thu máy/`adb logcat`**.
- Milestone đề xuất: M2 (ổn định sau release 1.21.0), card `AUDIT-1.21.0-01`.
- Chi tiết: [`AUDIT_1_21_0.md`](AUDIT_1_21_0.md).
  - Cụm overlay/đọc: #1 khung dịch nhiều khối, #4 PDF «Gần đây» stale path, #5 pop từ vựng 4 mức độ khó.
  - Cụm model/offline (giữ chung, KHÔNG tách): #2 TTS sherpa văng app + #7 Parakeet/sherpa chưa nạp model vẫn chọn được.
  - Cụm dịch: #6 link-only output + endpoint DeepLX dán nhầm link bài hướng dẫn.
  - Cụm live/nghe: #3 Cabin đang dịch mà nói thêm ⇒ 2 dòng trùng; #8 popup A-B thiếu chỉnh số lần lặp + trùng `∞`.
  - Quyết định của owner giữ nguyên: #2/#7 cần `adb logcat`; #3 cần AI ngữ cảnh Cabin recheck; #5 chỉ `WordMiniPop` trong tab Đọc; #8 chỉ để 1 `∞`; #6 xử lý cả hai khả năng (link-only + bad endpoint), không đoán nguyên nhân duy nhất.
- Không làm: mở rộng #5 sang `WordlistBubble`/review/knowledge graph; tự nhận "đã fix" crash native khi chưa có log thiết bị; regenerate toàn bộ catalog i18n (generator legacy đỏ sẵn — `I18N-001`).
- Lịch sử:
  - 2026-11-06 | created→doing | agent `arena/4e91ed51-in4up` | 8 mục code + test thuần + KANBAN `AUDIT-1.21.0-01` + `docs/project/AUDIT_1_21_0.md`.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | CI `app_analyze.yml` run **42133600485 🟢** (analyze 0 error, rule #5, 8 file test mới; 3 vòng đỏ đã sửa compile/test); vẫn chờ logcat/QA máy.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | recheck 3 điểm treo (DeepLX query token, setter A-B, deduper Cabin): 1 lỗi mất câu sửa + 7 test/pin mới; CI **42135090013 🟢**. Chờ logcat/QA máy.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | đổi ID PLAN-043→**PLAN-045**; hợp nhất tip 251e 1.22.0+22; mở PR [#140](https://github.com/Pabhassaracitto/In4Up/pull/140) (checks 🟢) → **MERGED** `8a76573`. Chờ logcat/QA máy.
  - 2026-11-06 | doing | agent `arena/4e91ed51-in4up` | PR #140 merge thành công (`gh pr merge --merge`, merge commit `8a76573`); lỗi UI "không thể merge" là transient status-check, không phải conflict. CI post-merge 🟢. Vẫn chờ nghiệm thu thiết bị.


### PLAN-046 — Hợp nhất Venn ba kỹ năng và view sáu kỹ năng an toàn
- **Nguồn:** người dùng (2026-11-06), chấp thuận tích hợp nhánh 251e.
- **Trạng thái:** doing — ADR-0025, card `VOCAB-MASTERY-001`; CI sau rebase
  xanh trên `fde949a`, chờ review và nghiệm thu thiết bị. Output chưa nối.
- **Milestone đề xuất:** M2 — công cụ từ vựng và nền Knowledge.
- **Ranh giới:** giữ ba lịch SM-2, lấy điểm legacy trực tiếp, không giả lập
  EMA hoặc output; feature flag có thể tắt, không tự deploy web khi thử.
- **Lịch sử:**
  - 2026-11-06 | created→proposed | agent `arena/075510c6-in4up` | người dùng chấp thuận hợp nhất an toàn.
  - 2026-11-06 | proposed→doing | agent `arena/075510c6-in4up` | merge, sửa compile/test, thiết kế projection + view theo ADR-0025; chờ xác minh CI.
  - 2026-11-06 | doing | agent `arena/075510c6-in4up` | baseline `0f0112e` [CI 42272699948](https://github.com/Pabhassaracitto/In4Up/actions/runs/42272699948) xanh; Knowledge 281 pass/2 skip, tools 21 pass, analyze/regression + web rút gọn pass không deploy. Review, nghiệm thu thiết bị, persistence output chưa xong; follow-up đang chờ CI.
  - 2026-11-07 | doing | agent `arena/075510c6-in4up` | [CI 42299611378](https://github.com/Pabhassaracitto/In4Up/actions/runs/42299611378) phát hiện tràn layout ở 320×640/Hindi 1.25×; sửa cho nhãn xuống dòng, chờ CI xác nhận.
  - 2026-11-07 | doing | agent `arena/075510c6-in4up` | `ec95a2c` [CI 42300212909](https://github.com/Pabhassaracitto/In4Up/actions/runs/42300212909) xanh 4/4, tools 24 pass, Knowledge 281 pass/2 skip, web rút gọn build không deploy. Chờ review độc lập, thiết bị thật và thiết kế lưu output.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | mở [PR #149](https://github.com/Pabhassaracitto/In4Up/pull/149); đồng bộ 251e `6578d88`, giữ bản dịch cả hai phía; ARB voice-clone ở 251e làm tụt sàn locale, CI sau đồng bộ đang chờ.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | sửa locale voice-clone và thêm test đổi ngôn ngữ; báo cáo coverage/parity/placeholder chạy local đạt, chờ CI Flutter sau rebase. Review độc lập, thiết bị và lưu output vẫn chưa hoàn tất.
  - 2026-11-08 | doing | agent `arena/075510c6-in4up` | CI sau rebase [42413018969](https://github.com/Pabhassaracitto/In4Up/actions/runs/42413018969) xanh 4/4 trên `fde949a`, gồm Rule 5 và build web không deploy. Chỉ cập nhật tài liệu sau run; review, thiết bị và lưu output vẫn chờ.
### PLAN-047 — Công cụ Âm thanh/Video: chuyển đổi · cắt · tách · nối (AVTOOL-001..005)
- Nguồn: người sở hữu (2026-11-06, qua agent `arena/c231303f-in4up`) — gửi 2 phản
  hồi của Gemini về `ffmpeg_kit_flutter` (MP4/M4A→MP3; cắt/tách/nối audio) + yêu
  cầu «khảo sát dự án để lên kế hoạch tối ưu phù hợp nhất để tích hợp thông minh
  các chức năng vào app».
- Trạng thái: **P0+P1+P2 đã code** (owner chốt 2026-11-06); CI `app_analyze` 🟢
  run 42273702318 — 128 test `test/media_tools`, Analyze 0 error, Rule 5 🟢.
  Còn QA máy thật. Sandbox không có Flutter/Dart SDK ⇒ mọi kết luận là đọc mã.
- Milestone đề xuất: M2 (sau khi nghiệm thu 1.23.0), card `AVTOOL-001..005`.
- Chi tiết: [`plans/PLAN-047-cong-cu-am-thanh-video.md`](../plans/PLAN-047-cong-cu-am-thanh-video.md)
  · **ADR-0026** `adr/0026-cong-cu-media-tren-ffmpeg-co-san.md`.
- Kết luận khảo sát (ngắn):
  - **Không thêm thư viện nào.** `ffmpeg_kit_flutter_new ^4.6.2` đã có trong
    `packages/in4up_stt` (+ `libmp3lame` qua `ffmpeg-kit-full-gpl`) ⇒ 0 MB tăng
    APK. Gói `ffmpeg_kit_flutter_full` của Gemini đã **archive**.
  - **Không tái dùng** `AudioConverter` (ép 16 kHz mono PCM — dành cho STT).
  - Cần lớp mới `lib/features/media_tools/` 4 tầng, tầng đáy THUẦN (bộ dựng lệnh
    trả `List<String>`, parse progress, dịch mốc LRC, đặt tên) ⇒ test được trên CI.
  - 5 pha: **P0** vá `runFFmpegKit` (argument + huỷ + clearSessions) · **P1** lớp
    + màn tự chẩn đoán · **P2** xuất đoạn A–B + video→âm thanh · **P3** tách
    chương/nối/YouTube/TTS · **P4** `HeavyTaskKind.mediaExport` + i18n 8 locale + QA.
  - Điểm khác biệt so với app chuyển đổi thông thường: bản xuất đi qua
    `AudioImportService` + `SourceArtifactStore` + `RecentAudioService` ⇒ **clip
    xuất ra còn karaoke, mở lại đúng vị trí, lặp A–B được**.
- Không làm: tab «Media» riêng / trang chủ «Converter»; burn phụ đề vào video;
  tải YouTube (đã có luồng riêng); đổi `AudioSource` enum (tránh migration);
  đụng `lib/ffi/` hay 3 skill SM-2.
- Lịch sử:
  - 2026-11-06 | created (proposed) | agent `arena/c231303f-in4up` | PLAN-047 +
    ADR-0026 + 5 card `AVTOOL-*`; đính chính 6 điểm trong tư vấn Gemini (gói đã
    archive; `-c copy` không luôn đúng; quên `content://`; thiếu huỷ/progress/
    dung lượng; `WRITE_EXTERNAL_STORAGE` sai với targetSdk 35; thiếu vòng lặp học).
  - 2026-11-06 | §5.6 + §12 | owner chốt 4 câu: phạm vi P0+P1+P2, **không** đóng
    gói `ffmpeg.exe` (tải lazy), clip mặc định MP3 192 kbps, P2 chỉ âm thanh.
  - 2026-11-06 | code P0+P1+P2 | agent `arena/c231303f-in4up` | 46 file
    (`packages/in4up_stt` 5 · `lib/features/media_tools/` 20 · 11 file test ·
    i18n 67 entry) — CI 🟢 run 42273702318, 128 test. Test bắt **bug thật**:
    `m4aCopy` khai `lossless: true` ⇒ mọi lần xuất "copy" bị hạ xuống AAC 96 kbps.
    Đánh số lại **PLAN-046 → PLAN-047** / **ADR-0025 → ADR-0026** sau rebase lên
    251e (hai số đó đã bị nhánh khác dùng).
  - Còn lại: QA máy thật (clip A–B trên Android, "Tạo lời thoại" sau P0, tải
    FFmpeg trên Windows, huỷ giữa đường) + P3/P4 (card `AVTOOL-004/005`).

### PLAN-048 — I4U Tab Video: A–B loop và luyện nghe bằng audio engine (VID-AB-001)
- Nguồn: người sở hữu (2026-11-09, qua agent `arena/879a40d0-in4up`).
- Trạng thái: doing — V1–V3 export-to-Listen code; pure and wiring tests added; Flutter CI xanh (run `42693444830`), device QA pending.
- Milestone đề xuất: M2 — hoàn thiện học bằng video local.
- Chi tiết: [`plans/PLAN-048-video-ab-audio-learning.md`](../plans/PLAN-048-video-ab-audio-learning.md).
  A/B thủ công, lặp theo cue phụ đề, xuất đúng range qua Media Tools và có thể mở clip vào Tab Nghe; chưa tuyên bố realtime UltraTimeStretch cho video vì chưa có audio PCM integration path. V4 chờ feasibility spike và ADR nếu cần.
- Lịch sử:
  - 2026-11-09 | 12:44 UTC | created→doing | agent `arena/879a40d0-in4up` | triển khai A/B, lặp cue, export A/B action + tests; sandbox chưa có Flutter SDK.
  - 2026-11-09 | 20:26 UTC | doing→doing | agent session `arena/afaff427-in4up` | nối follow-up export sang `PlayerProvider.loadSong` và Tab Nghe; title giữ video + timestamp clip; thêm wiring test, Flutter CI pending.
  - 2026-11-09 | 20:36 UTC | doing→doing | agent session `arena/afaff427-in4up` | Flutter analyze/locale + video/A-B/media tests xanh tại run `42693444830`; QA Android/iOS vẫn pending.

### PLAN-049 — Thư Viện Chung I4U (Great Library): thư viện cộng đồng audio · hình ảnh · từ vựng (GLIB-001..008)
- Nguồn: người sở hữu (2026-11-15, qua agent `arena/a04e4405-in4up`) — ideation
  [`docs/great_library_ideation_v1.md`](../great_library_ideation_v1.md) v1.2,
  **6/6 quyết định D1–D6 LOCKED**.
- Trạng thái: 🔨 **doing** (owner duyệt 2026-11-15; GLIB-001/002 code + test thuần, chờ CI).
- Milestone đề xuất: nhánh milestone mới «Cộng đồng / Thư Viện Chung» — owner xếp khi duyệt.
- Chi tiết: [`plans/PLAN-049-thu-vien-chung-i4u.md`](../plans/PLAN-049-thu-vien-chung-i4u.md);
  kiến trúc: [ADR-0036](../adr/0036-thu-vien-chung-pack-storage-moderation.md)
  (gói `.i4upack`, catalog Firestore REST, `PackStorageBackend` pluggable
  Firebase→Supabase, moderation pending-first, admin in-app gate uid owner).
- Tóm tắt: màn **Thư Viện Chung I4U** — duyệt/xem trước/tải pack **không cần
  đăng nhập**, import thẳng vào Studio (Vocab→Vườn nhớ, Audio→Tab Nghe, Ảnh→
  flashcard); P0 = khung pack + catalog + UI + import + **~22 pack seed EN→VI
  do team soạn** (NGSL/NAWL + TTS bulk + LibriVox/Tatoeba/CC0); P1 = wizard
  đóng góp (AI gợi ý metadata opt-in BYOK) + màn admin moderation.
- Lịch sử:
  - 2026-11-15 | created (proposed) | agent `arena/a04e4405-in4up` | PLAN-049 +
    ADR-0036 + 8 card GLIB-001..008; chưa code, chờ owner duyệt.
  - 2026-11-15 | proposed→doing | owner duyệt («Duyệt, hãy tiến hành»); agent
    `arena/a04e4405-in4up` | GLIB-001 (pack_manifest + pack_file) + GLIB-002
    (backend interface + Firebase REST + DownloadManager) code + 3 file test
    thuần + bước CI `GLIB tests` trong app_analyze.yml. Chờ CI.
  - 2026-11-15 | doing — CI 🟢 | agent `arena/a04e4405-in4up` | run
    45074714897: analyze + GLIB tests xanh (run đầu 45073927840 đỏ 2 analyzer
    ERROR: `storageBucket` String? + const-interpolation → sửa, verify() bắt
    thêm ArchiveException khi giải nén vùng hỏng). GLIB-001/002 ✅ done.
  - 2026-11-15 | doing — CI 🟢 run 45079525127 | agent `arena/a04e4405-in4up` |
    GLIB-003 ✅ (code): catalog service (TTL cache + offline fallback) +
    transport public (không cần token — D5) + schema/rules doc; owner deploy
    rules theo `docs/great_library_firestore_schema.md` §4.
  - 2026-11-23 | doing — CI 🟢 run 45182347010 | agent `arena/a04e4405-in4up` |
    GLIB-005 ✅: PackImportService pack→Studio — schema data/ (vocab entries,
    audio tracks+LRC, image items) + sinks thuần (route theo loại, chặn import
    lặp cùng version, update additive giữ SM-2) + sinks production (Vocab→
    VocabularyProvider fill-empty, Audio→audio_imports+LRC bind, Image→kho
    vocabulary_images) + installed store (prefs) + nút Nhập vào Studio + chip
    Có bản mới. Owner vẫn nợ deploy rules (§4 schema doc).
  - 2026-11-23 | doing — CI 🟢 run 45226505832 | agent `arena/a04e4405-in4up` |
    GLIB-004b ✅: preview nội dung theo loại (Vocab 20 thẻ + nghe thử TTS;
    Audio tracks + LRC; Image grid) + GlCatalogFileCache persist catalog
    snapshot ra đĩa (offline mở app vẫn có catalog cũ).
  - 2026-11-23 | done — CI 🟢 run 45257255992 | agent `arena/a04e4405-in4up` |
    GLIB-007 ✅ (P1): màn admin moderation — gate uid ∈ gl_config/admins,
    state machine pending→published/rejected/hidden (reject/hide bắt buộc lý
    do), màn hàng chờ + entry AppBar gate. 10 test thuần.
  - 2026-11-23 | done — CI 🟢 run 45251116597 | agent `arena/a04e4405-in4up` |
    GLIB-006 ✅ (P1): wizard đóng góp 3 bước + AI gợi ý metadata BYOK opt-in +
    quota 10/tháng + màn Đóng góp của tôi (pending/published/rejected + lý do).
    Luồng submit pin bằng service test (fake backend/transport).
  - 2026-11-23 | done — CI 🟢 run 45231501777 | agent `arena/a04e4405-in4up` |
    GLIB-008 ✅: seed pipeline `tool/great_library_seed/` — 22 pack .i4upack
    theo ideation §9.3, đúng schema GLIB-001/005, validator 22/22 pass; v1
    nội dung tự soạn CC0 + audio/ảnh placeholder (TTS bulk/LibriVox/ảnh CC0
    thật thay lúc soạn máy chủ); seed_publish.py publish nội bộ. Chặn: owner
    deploy rules §4 mới đọc catalog được.
  - 2026-11-23 | doing — CI 🟢 run 45114987418 | agent `arena/a04e4405-in4up` |
    GLIB-004 ✅: UI browse/search/lọc/sắp xếp + chi tiết pack + tải với
    progress + entry Home/Quick Actions; i18n 19 key gl* qua ARB ×26 locale
    (T2 hi/zh/zh_TW/si dịch native cùng PR); download store file (native) /
    memory (web) pluggable; 14 test (controller + widget). Preview theo loại +
    persist cache = GLIB-004b. Owner vẫn nợ deploy rules (§4 schema doc).
### PLAN-050 — Beta 1.29.0: hub tổng hợp & kiểm thử 9 lane audit v1.28.0
- Nguồn: người sở hữu (2026-11-12, qua agent `arena/60e35d65-in4up`).
- Trạng thái: doing — hub mở, chờ 9 nhánh agent land.
- Milestone đề xuất: M2 — ổn định bản phát hành 1.29.0.
- Chi tiết: [`BETA-1.29.0.md`](BETA-1.29.0.md) + card `BETA-1.29.0` trong `KANBAN.md`.
  - 9 lane / 30 issue Linear `PSRC-199…228` (audit v1.28.0): cabin · âm thanh–video ·
    Đọc+PDF/OCR · bong bóng dịch · Web/YouTube Linux · VieNeu · tệp & "Mở bằng" ·
    TTS hệ thống Android · Shadowing + UI Nói/Hiểu.
  - Luồng: nhánh agent → **land vào `arena/60e35d65-in4up`** → CI + nghiệm thu máy →
    chỉ khi xanh mới sang nhánh cha `arena/01a0251e-in4up` (251e) để phát hành 1.29.0.
  - Cổng G0–G5 trong `BETA-1.29.0.md` §5; version giữ `1.28.0+28` tới G4 rồi bump một lần
    `1.29.0+29`; tag beta `1.29.0-beta.N` là **prerelease**.
- Lịch sử:
  - 2026-11-12 | created→doing | agent `arena/60e35d65-in4up` | dựng hợp đồng land cho
    9 agent, sửa `deploy-web.yml` (không auto-publish beta) + `build_final_complete.yml`
    (tag beta ⇒ prerelease), thêm `scripts/beta/beta_board.sh`.

### PLAN-051 — Beta 1.30.0: hợp nhất GLIB (Thư Viện Chung) vào dòng 1.29.2 và phát hành beta
- Nguồn: người sở hữu (2026-11-24, qua agent `arena/395208ef-in4up`).
- Trạng thái: doing — rebase tuyến tính xong, chờ CI + build 4 nền tảng.
- Milestone: M2 — ổn định bản phát hành 1.30.0.
- Chi tiết: card `REL-1.30.0-Beta` trong [`KANBAN.md`](KANBAN.md).
  - Nhánh `arena/a04e4405-in4up` (GLIB-001…008b) được rebase **tuyến tính**
    (0 merge commit) lên dòng 1.29.x; `pubspec` `1.29.2+31` → `1.30.0+32`.
  - Trùng số tài liệu sau hợp nhất đã xử: ADR Thư Viện Chung `0031` → `0036`,
    card Beta 1.29.0 `PLAN-049` → `PLAN-050` (card Thư Viện Chung giữ `PLAN-049`).
- Lịch sử:
  - 2026-11-24 | created→doing | agent `arena/395208ef-in4up` | rebase 166 commit,
    gộp KANBAN/PLAN giữ cả hai phía, bump `1.30.0+32`, thêm pattern tag beta.

### PLAN-052 — Beta 1.30.1: tiếp nhận sprint 4 (59b6e40a) tuyến tính vào nhánh phát hành
- Nguồn: người sở hữu (2026-11-26, qua agent `arena/395208ef-in4up`).
- Trạng thái: doing — đã tiếp nhận 4 commit, chờ CI + build 4 nền tảng.
- Milestone: M2 — ổn định bản phát hành 1.30.1.
- Chi tiết: card `REL-1.30.1-Beta` trong [`KANBAN.md`](KANBAN.md).
  - 4 commit sprint 4 (`36b5ec2e`, `fd980fb9`, `8dfd7302`, `4efcab69`) được
    cherry-pick tuyến tính (0 merge); `pubspec` `1.30.0+32` → `1.30.1+33`.
  - Vì lịch sử đã viết lại ở 1.30.0, `rebase --onto` sẽ replay từ gốc ⇒ dùng
    cách append + `cherry-pick -x` để giữ tuyến tính và truy vết nguồn commit.
- Lịch sử:
  - 2026-11-26 | created→doing | agent `arena/395208ef-in4up` | tiếp nhận 4 commit,
    bump `1.30.1+33`, giữ nguyên tag/commit của 1.30.0.

### PLAN-055 — Live Cabin: môi trường ngôn ngữ nghe, nhìn và ôn lại
- Nguồn: người sở hữu (2026-11-29, qua agent `arena/bff364cb-in4up`).
- Trạng thái: doing — bắt đầu P0; chưa hoàn thành hoặc nghiệm thu.
- Milestone đề xuất: M2+ / M3.
- Chi tiết: [PLAN-055](../plans/PLAN-055-live-cabin-moi-truong-ngon-ngu.md) — bong bóng hai dòng vào/đích xanh tinh tế cho micro và hệ thống; ghép cặp thông minh, xem/nghe lại, nhập ghi âm và ôn tập theo pha. Phân biệt bong bóng trong app với overlay toàn hệ thống, chỉ hỗ trợ theo khả năng nền tảng.
- Lịch sử:
  - 2026-11-29 | created | agent `arena/bff364cb-in4up` | khảo sát Cabin hiện có; đề xuất P0–P3, kiểm thử và câu hỏi cần xác nhận; chưa triển khai.
  - 2026-11-29 | proposed→proposed | người sở hữu qua agent `arena/bff364cb-in4up` | không phát thì ưu tiên ghi; khi phát có thể gián đoạn, đồng thời nghiên cứu tách TTS để vừa phát vừa ghi đủ (§3.4 PLAN-055).
  - 2026-11-29 | proposed→proposed | người sở hữu qua agent `arena/bff364cb-in4up` | bổ sung tiết kiệm dung lượng khi dùng Cabin thường xuyên: ghi nhận cài đặt tắt WAV đã có, đề xuất lựa chọn lưu và quản lý dung lượng an toàn (PLAN-055 §5.1).
  - 2026-11-29 | proposed→doing | người sở hữu qua agent `arena/bff364cb-in4up` | bắt đầu P0 một phần; theo dõi CABIN-BUBBLE-001, còn overlay micro và các pha tiếp theo.
  - 2026-11-29 | doing→doing | agent `arena/bff364cb-in4up` | rebase 251e `a2ae9bb`, đổi ID PLAN-054→PLAN-055 tránh trùng; bổ sung overlay micro và review phiên ban đầu, còn các pha sau và QA.
  - 2026-11-29 | 16:48 UTC | doing→doing | agent `arena/a8b63361-in4up` | tiếp nhận PLAN-055 từ PR #238 (`10019490`) bằng content-sync phần chênh so với 251e `5aa716fe` lên nền `051d56ab`; giữ cả lịch sử KANBAN và Tipiṭaka #242, không force-push/merge commit; PR kế tiếp chỉ rebase-and-merge, chờ CI mới và QA thiết bị.
  - 2026-11-29 | 17:26 UTC | doing→doing | agent `arena/0596a382-in4up` | sau PR #243 (`88e82430`): nối snapshot câu Cabin sang Thuộc Lòng với anchor phiên/câu/mốc, giữ lịch ôn cũ; hàng đợi playback chặn load cũ phát sau dừng/chuyển câu; ADR-0053 + test hành vi, chờ CI/review/QA. Shadowing ghi âm và tách TTS còn mở.
  - 2026-11-29 | 17:57 UTC | doing→doing | agent `arena/8f353863-in4up` | sau PR #244 (`f2c66992`): lưu từ/cụm vào VocabularyProvider với anchor Cabin, giữ 3 kỹ năng; bảo toàn endMs STT qua journal/edit/export và dùng khi lặp; gom thao tác phụ; ADR-0054 + 18 test mới, chờ CI/review/QA. Shadowing ghi âm, TTS isolation và low-storage còn mở.

  - 2026-11-29 | 18:26 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: thêm ghi/nghe lại Cabin cục bộ tối đa 30 giây, reservation loại trừ live capture, teardown/xóa cache thuộc sở hữu; không STT/chấm điểm/lịch ôn. ADR-0055 + 23 test mới, chờ CI/review/QA; PLAN-055 chưa hoàn tất.
  - 2026-11-29 | 18:34 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: bổ sung báo lỗi teardown native và test thứ 24; phân loại nhãn lastError runtime, generator legacy giữ nguyên lỗi stale baseline 1.006 override (đã tái hiện trên f2d3875), không phát sinh stale mới. CI mới chờ xác nhận.
  - 2026-11-29 | 19:00 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: CI 46297437973 bắt lỗi thật createTemp (nhầm parent/prefix) và transition lifecycle của widget test; sửa root.createTemp(prefix), mô phỏng đủ inactive/hidden/paused. Bỏ trộn fake/real async zone gây treo test timer; chờ CI mới, không tuyên bố xanh.
  - 2026-11-29 | 19:20 UTC | doing→doing | agent `arena/8f353863-in4up` | tiếp tục cùng nhánh theo owner; đọc PLAN-055 + PR #243/#244, content-sync code đã merge tới fbc9e8c (không merge commit/rebase/force-push). Union 4.177 mục i18n, giữ đủ dòng lịch sử cả hai phía và phục hồi phần đích từng làm rơi; ADR từ vựng 0054→0056 tránh trùng. merge-tree thử không xung đột, chờ CI cây kết hợp; không merge PR.
  - 2026-11-29 | 19:22 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: nối highlight đúng occurrence từ Vocabulary về câu Cabin bằng snapshot/range UTF-16 kiểm biên grapheme; câu sửa hoặc metadata lỗi chỉ hiện chữ gốc, không đoán vị trí. ADR-0057 + 10 test hành vi/widget, chờ CI cây kết hợp; không merge, còn TTS/low-storage/cache/STT và QA thiết bị.
  - 2026-11-29 | 19:28 UTC | doing→doing | agent `arena/8f353863-in4up` | sửa lỗi kế thừa size_guard.yml thiếu run block gây workflow failure 0 giây; thêm GH_TOKEN và truyền release tag qua env, không nhúng dữ liệu vào shell. Parse cả 15 YAML + bash -n xanh. Do file cùng được thêm từ nền cũ, sửa thật tạo add/add còn lại với đích fbc9e8c; không giấu lỗi, không force-push/merge PR. CI head mới tiếp tục.
  - 2026-11-29 | 19:54 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: ADR-0058, WAV có buffer hữu hạn và lỗi sticky, recorder giữ cờ storageIncomplete tương thích JSON cũ, cảnh báo 8 locale và dừng live an toàn khi ghi lỗi. Thêm 12 test hành vi disk/PCM/journal/export; chờ CI, không nhận nghiệm thu thiết bị. Baseline legacy vẫn 1018 stale; không hạ guard. Chưa merge, TTS/cache/STT/QA còn mở.
  - 2026-11-29 | 19:56 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: ADR-0059, lease chặn playback TtsService mới/pending suốt route luyện ghi âm, release sau teardown; epoch chặn repeat cũ. Cấp thư mục phiên nguyên tử tránh 2 begin cùng ID. Thêm 6 test policy/wiring/concurrent dirs; chờ CI. Không coi đây là lossless loopback hay QA native; không merge.
  - 2026-11-29 | 19:59 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: ADR-0060, AudioConverter cấp scratch riêng nguyên tử và chỉ cleanup path có ownership, không dò tên _converted/_chunk để xóa. File session chặn overlap và loại kết quả native trả muộn sau cancel trước cache/LRC. Thêm 6 scratch + 2 mutex/cancel test; chờ CI. Không sweep cache chung, không nhận QA native, không merge.
  - 2026-11-29 | 20:03 UTC | doing→doing | agent `arena/8f353863-in4up` | CI 46303423540 bắt test journal treo 30s: fake StreamConsumer chờ EOF trong khi IOSink.flush là barrier, không phải EOF. Đổi fake IOSink mô phỏng flush/close/done trực tiếp và kiểm đã close, giữ assertion lỗi sticky/export. Không đổi production để né test, chạy CI mới; các job analyze/web/knowledge/vocabulary đã qua, chưa nhận toàn bộ xanh.
  - 2026-11-29 | 20:08 UTC | doing→doing | agent `arena/8f353863-in4up` | PR #246: siết chuẩn bị luyện ghi âm: sau Stop best-effort phải xác nhận stop cả 2 transport TTS không nuốt lỗi; lỗi native không cấp lease mở micro. Thêm 2 test delayed/failed stop và ownership lồng nhau (28 test mới tổng storage/TTS/STT đợt này). CI cũ chỉ đỏ test journal fake đã sửa a4bd4a5, chờ CI mới; không merge.
  - 2026-11-29 | 20:09 UTC | doing→doing | agent `arena/8f353863-in4up` | phép hợp thử phát hiện 2 nhãn cảnh báo vừa append cuối JSON chạm hunk union cuối file từ đích. Chỉ chuyển vị trí 2 entry trong priority_native_pack, xác nhận mapping 4179×8 bằng nhau tuyệt đối và generated Dart không đổi; không xóa/đổi bản dịch nào. Giữ sửa thật size guard và không merge PR; CI code 01c3d13 đang chạy.
  - 2026-11-29 | 20:16 UTC | doing→doing | agent `arena/8f353863-in4up` | CI 46304788044 trên code 01c3d13 XANH cả 4 job: full analyze/locale, toàn Cabin (26 test mới), file-session/mutex (2 test mới), knowledge/vocabulary/web. 46303912726 Nghe 19 job xanh; 46303723791 Đọc xanh; head ad231e2 chỉ đổi thứ tự JSON có mapping bằng tuyệt đối, web 46304900170/docs 46304900156 xanh. Native Android 46304788071 còn chạy; baseline legacy1018 không đổi, hợp thử còn đúng size_guard add/add. Không merge; QA thiết bị/lossless loopback và policy cache chưa chốt còn mở.
  - 2026-11-29 | 20:27 UTC | doing→doing | agent `arena/8f353863-in4up` | owner chọn rebase nhánh hiện tại để xử lý conflict PR #246; rebase 18 commit từ f2c66992 lên target mới 01f352d (kế thừa PLAN-057 controls) không merge commit. Giữ size_guard YAML sửa đúng, listen workflow có test 5-slot mới; runtime lib/packages/test bằng cây hợp thử đã kiểm. Giữ mọi dòng không rỗng hai bản governance và mọi mapping i18n (union4190×8); ADR recording0055→0061 tránh trùng ADR controls đã vào đích. Chờ CI mới; force-with-lease khóa remote e937ce1 theo owner cho phép, không merge PR.

### PLAN-053 — Linh vật AI In4Up: quản gia · gia sư · hướng dẫn dùng app (chat + giọng nói + mở nhanh)
- Nguồn: người sở hữu (2026-11-25, qua agent `arena/4ad3035e-in4up`).
- Trạng thái: doing — owner chốt DQ1–DQ5 (2026-11-25: Sara lá bồ đề · vi+en
  trước · routing hiện có · duyệt P0); P0 (MASCOT-001+002) đang thi công.
- Milestone đề xuất: M3 — lớp trợ lý AI nền tảng (phạm vi mới ngoài bàn giao M0–M2;
  không đụng danh mục M3 cũ của Knowledge).
- Chi tiết: [`plans/PLAN-053-linh-vat-ai-i4u.md`](../plans/PLAN-053-linh-vat-ai-i4u.md)
  + [ADR-0041](../adr/0041-linh-vat-ai-assistant-overlay-intent-registry.md) (proposed)
  + card `MASCOT-001..008` trong `KANBAN.md`.
  - 3 vai trò: quản gia (chủ động từ dữ liệu thật — LearningActivityService/providers),
    gia sư (theo ngữ cảnh tab, quiz dueWords, nối coach Hiểu), hướng dẫn dùng app
    (tour + FAQ "cách làm X" offline).
  - 2 hình thức: chat chữ (tái dùng AiServiceFacade) + hội thoại âm thanh
    (SttServiceFacade → MascotVoiceLoop → TtsService, có barge-in, không tự TTS khi
    audio đang phát).
  - Mở nhanh: một registry hành động (nguồn sự thật cho palette + lệnh giọng + LLM)
    + chỉ mục tìm kiếm hợp nhất (tools ~28 id + tab/mode + file/audio/video/Tipiṭaka/
    từ điển/WordList) + cầu điều hướng mở rộng `ShellNavigationRequest`.
  - Tái dùng tối đa facade/provider hiện có; KHÔNG đụng FFI UltraTimeStretch, KHÔNG
    gộp SM-2, KHÔNG thêm dependency; i18n chrome T2 trong cùng PR từng card.
- Lịch sử:
  - 2026-11-25 | created | agent `arena/4ad3035e-in4up` | khảo sát shell/AI/STT/TTS/
    voice_command/libraries/brand/governance ⇒ PLAN-053 + ADR-0041 + 8 card KANBAN
    (proposed); chờ DQ1–DQ5 (tên, ngôn ngữ giọng, não mặc định, vị trí bong bóng,
    duyệt P0).
  - 2026-11-25 | created→doing | agent `arena/4ad3035e-in4up` | owner chốt DQ1–DQ5
    (Sara lá bồ đề · vi+en trước · routing hiện có · P0 làm ngay) ⇒ thi công P0
    (MASCOT-001+002): `lib/features/mascot/` (registry + search index + hub thuần
    Dart), `ShellNavigationRequest` mở rộng, palette «Mở nhanh» trong main_shell,
    i18n 9 chuỗi T2, test thuần `test/mascot/` + bước CI mới.
  - 2026-11-25 | doing→doing | agent `arena/4ad3035e-in4up` | P0 qua 4 vòng CI:
    3 lỗi compile (mất import foundation khi viết lại shell_navigation_request;
    import sai cấp trong shell_action_hub; Text ambiguous trong palette khi
    import material+localized_material) rồi 1 lỗi analyzer (KeyboardListener vs
    Focus.onKeyEvent) — **app_analyze 🟢 run 45573131816**. Phát hiện BUG CÓ SẴN
    của app: `_normalize` voice_command_parser lệch map dấu (to=65 vs from=67 ⇒
    RangeError vòng 65 với MỌI chuỗi có dấu) do test mồ côi không nằm trong bước
    CI nào — sửa cả mascot lẫn parser, đưa test về oracle.
  - 2026-11-25 | doing→doing | agent `arena/4ad3035e-in4up` | thi công P1
    (MASCOT-003+004): persona prompts + context builder (ngân sách 1200/500, cắt
    biên câu) + reply parser ([[action:id]] chính, JSON fallback) + MascotController
    (tái dùng AiServiceFacade, tự thực thi qua ShellActionHub) + bong bóng nổi
    trong Stack body (autohide 12 s, prefs `mascot_bubble_visible_v1`) + chat
    sheet (chip Ôn từ đến hạn/Mở AI Chat, nút Dừng khi streaming) + provider ở
    main.dart sau facade; i18n 10 chuỗi T2 mới («Mở AI Chat»/«Gửi» dùng lại
    catalog có sẵn); test thuần 3 file mới; giao thức chính đổi sang
    directive-line (ghi nhận ở PLAN-053 §5).

### PLAN-054 — Tối ưu I4U (Performance & Maintainability)
- Nguồn: người sở hữu (2026-11-29, qua agent `arena/07736fef-in4up` — "Được hãy thực thi")
- Trạng thái: doing (Phase 0 done — code + guards; Phase 1 done — code + audit + benchmark tool; Phase 2 split 5 màn hình lớn done)
- Milestone đề xuất: M4 (tối ưu)
- Chi tiết: kế hoạch đầy đủ ở [`docs/project/OPTIMIZATION_PLAN_I4U_v1.md`](OPTIMIZATION_PLAN_I4U_v1.md):
  - **Phase 0 (done 2026-11-29):** gỡ 5 dependency/asset dư (`graphview`,
    `device_preview`, `audio_service`, `audio_session`, `cupertino_icons`); refresh
    README số liệu thực tế; CI guards (`docs_stats_guard.yml`, `size_guard.yml` +
    `tool/refresh_readme_stats.py`, `tool/size_guard.py`, baseline
    `tool/baseline_app_sizes.json`).
  - **Phase 1 (đang làm 2026-11-29):** lazy-init startup 3 phase **done code**
    (TextDevice/Soundlist/Dharma load + AI init + OCR probe chuyển lazy, choke
    point trong facade); audit rebuild + virtualization 5 màn hình lớn **done**
    ([OPTIMIZATION_PHASE1_AUDIT.md](OPTIMIZATION_PHASE1_AUDIT.md)); benchmark pack
    i18n **tool sẵn** (`tool/i18n_pack_benchmark.dart`) — quyết định ADR chờ
    baseline thực tế.
  - **Phase 2 (done 2026-11-29):** split **5 màn hình lớn** (tách widget thuần,
    rename class công khai, hành vi không đổi): yt_player 3.818→3.613,
    main_shell 3.714→3.229, listen_mode 3.708→3.551, word_list 3.619→2.508,
    write_studio 3.533→2.740 (tổng 18.382→15.641 dòng, ~15%); file widget mới:
    `yt_player_widgets.dart`, `main_shell_workspace_widgets.dart`,
    `listen_mode_control_widgets.dart`, `word_list_widgets.dart`,
    `write_studio_widgets.dart`. còn lại: dependency quarterly review,
    golden/widget/perf tests; coverage gate báo cáo.
  - **Phase 3 (đề xuất):** Crashlytics/telemetry (cần owner); web/desktop parity.
- Lịch sử:
  - 2026-11-29 | created→doing | agent `arena/07736fef-in4up` | thi công Phase 0
    xong (pubspec gỡ dep dư; README refresh; guards + 2 workflow; stats guard
    `--check` exit 0). Chờ `flutter pub get` tái tạo lock + CI validate + nghiệm thu.

### PLAN-059 — Đồng bộ «Hiệu ứng gương» về bảng màu Sara (Jade · Deep Ocean)
- Nguồn: người sở hữu (2026-11-24, agent `arena/a8f06ada-in4up`): *«Hiện trạng tôi thấy hiệu
  ứng gương có nhiều chỗ chưa được áp dụng. Và hãy tránh trường hợp gương sáng trùng chữ trắng.
  Khung chat Sara tôi thấy gương xanh rất hài hoà, bạn có thể giúp tôi đồng bộ dạng này được
  không (Kiểu chọn hiệu ứng gương sẽ được áp dụng đồng bộ dạng này)»*
- Trạng thái: done (2026-11-24) — chờ nghiệm thu trên máy thật
- Milestone: M4 (giao diện) · ADR: [`ADR-0064`](../adr/0064-unified-sara-jade-glass.md)
- Phạm vi đã làm:
  1. **Một bảng màu duy nhất** — `AppColors` nay là bảng Sara (`#06121E` nền · `#0B1B2B`
     kính chìm · `#12283C` kính nổi · `#53D6BD` ngọc · `#F8F4EA` ngà · `#F4C95D` vàng Bodhi).
     `mascot_chat_sheet.dart` + `mascot_palette.dart` alias về token, không còn mã màu chép tay.
  2. **Chống «gương sáng trùng chữ trắng»** — `AppGlassTokens`: sàn `minAlpha = 0.84`,
     `darken()` hạ sáng mọi màu nền về ≤ 0.06 luminance, vân sheen chuyển **xuống dưới**
     `child` (bỏ `foregroundDecoration`). Đo tương phản nền trắng tinh: 8.3–10.9 : 1 (AAA).
  3. **Đồng bộ mọi bề mặt** — AppBar / BottomNav / mode switch / header workspace / Drawer
     thư viện / ~160 bottom sheet (`showAppGlassModalSheet`) / Tools overlay / MiniPlayer /
     3 bong bóng nổi / trang Giọng đọc & engine / Nhà cung cấp AI / Quản lý Model AI / AI Chat /
     pallet Sara. `AppTheme.dark({glass})` đổi cả theme ngay khi bật công tắc.
  4. **Giữ luật an toàn** — không blur trong `ReadBottomDock` (`READ-TOOLBAR-001`) hay trên
     `yt_player_screen`; `MiniPlayer` tắt blur khi app ẩn; tôn trọng `disableAnimations`.
- Kiểm thử: `test/glass_sync_sara_jade_test.dart` (màu, sàn tối, đường đi của sheet, GPU).
- i18n: 2 khoá mới trong `tool/priority_native_pack.json` (8 ngôn ngữ ưu tiên), sinh lại
  `generated_priority_native_pack.dart`; README stats refresh.

### PLAN-062 — Khẩu hình Linh vật Sara (Lip-Sync P0 & P1 — ADR-0065..0068)
- Nguồn: người sở hữu (2026-11-30, qua agent `arena/b88f963c-in4up`)
- Trạng thái: doing (S0 + P0 `LS-P0-1..LS-P0-6` + P1 `LS-P1-1..LS-P1-2` + 2 diện mạo Cậu bé tóc sen xong code + 11 suite test; chờ nghiệm thu máy thật)
- Milestone đề xuất: M4 (linh vật học tập & phát âm trực quan)
- Chi tiết: xem [`docs/plans/PLAN-062-lipsync-sara.md`](../plans/PLAN-062-lipsync-sara.md), [`docs/plans/PLAN-062-S0-audit.md`](../plans/PLAN-062-S0-audit.md) và các ADR `0065`–`0068`:
  - **S0 (`LS-S0-1`)**: kiểm kê 6 engine TTS + 4 bề mặt gắn không đè nội dung, tu chính ADR-0041 D7 (`ADR-0065`).
  - **P0 (`LS-P0-1..LS-P0-6`)**: schema `i4u.viseme.v1` 15 Viseme × 7 kênh cơ mặt + mặt cắt lưỡi–răng (`ADR-0066`), mapper âm vị EN (CMUdict/ARPAbet) + VI 6 thanh & âm đầu/vần/coda (`p/m`, `n/t/c`, `k/ng/nh`), bộ định thời 3 tầng A/B/C + đồng hồ `LipSyncClock` khóa `playbackEpoch` (barge-in ≤1 frame), renderer `R0-Vector` + 2 diện mạo Cậu bé tóc sen (`originLotusBoy` / `waterLotusBoy`) + 0 Ticker khi rảnh + thanh `PhonemeScrubber`, điều phối `TtsLipSyncCoordinator` + 3 công tắc ngữ cảnh độc lập (`chat=true`, `practice=true`, `reading=false` — `ADR-0068`), CLI `tools/gen_viseme_sidecar.dart` & Eval Gate tự động.
  - **P1 (`LS-P1-1`, `LS-P1-2`)**: cue sóng thu âm `SaraMicVadCue` + thẻ replay khẩu hình mẫu `SaraTargetPhonemeReplay` tại âm lệch (kèm nhãn minh bạch ADR-0047, 0 đụng SM-2); Spike `S0-4` renderer `R1-3D` trên WebView sẵn có với giao thức **Push-Once Timeline** + cổng tải on-demand `MascotModelGate` (0 byte cài đặt gốc, hỏi xác nhận Wi-Fi/4G, khóa `<3 GB` RAM & Linux/Web, tự lùi nóng về `R0-Vector` — `ADR-0067`).
- Lịch sử:
  - 2026-11-30 | created→doing | agent `arena/b88f963c-in4up` | hoàn thành S0 + P0 (`LS-P0-1..6`) + P1 (`LS-P1-1..2`) + hợp nhất 2 diện mạo Cậu bé tóc sen (`d2e67b07`), i18n đủ 8 locale ưu tiên, rebase tuyến tính lên tip `arena/01a0251e-in4up`.

### PLAN-063 — Beta 1.34.0: phát hành thử nghiệm khẩu hình Sara P0 & P1 trên nền 1.33.0
- Nguồn: người sở hữu (2026-11-30 — *"Hãy rebase từ 251e sau đó tạo bản release beta với version phù hợp."*)
- Trạng thái: done (rebase tuyến tính lên `1.33.0` + bump `1.34.0+37` + phát hành prerelease `1.34.0-Beta` 5/5 job 🟢)
- Milestone đề xuất: Release Beta `1.34.0-Beta`
- Chi tiết: rebase tuyến tính `arena/b88f963c-in4up` lên `1.33.0+36`, nâng MINOR lên `1.34.0+37` (`versionCode 36 → 37` để cài đè `1.33.0`/`1.32.0` trên Android), phát hành tag `1.34.0-Beta` (`prerelease: true` đủ 4 nền tảng + `SHA256SUMS.txt`, build `46546040344` 5/5 🟢).
- Lịch sử:
  - 2026-11-30 | created→done | agent `arena/b88f963c-in4up` | phát hành `1.34.0-Beta` 5/5 job 🟢, tiếp tục rebase lên `dce534f` (`PLAN-059`) để hợp nhất tuyến tính vào `251e`.


### PLAN-064 — ML Kit: Auto ngôn ngữ và vòng học từ sách scan
- Nguồn: owner (2026-12-03) — lưu khảo sát ML Kit và tiến hành đề xuất chốt;
  có thể xuất prompt giao agent Arena khác làm cùng.
- Trạng thái: doing — P1 Language Identification đã code + CI 6/6 xanh, chờ review/thiết bị;
  P2/P3 đã triển khai trên cùng nhánh, CI host 6/6 xanh, chờ review/native QA;
  GenAI chỉ lưu hướng optional, chưa bật.
- Milestone đề xuất: M2 (Đọc/Hiểu/Nhớ); GenAI sau nghiệm thu pipeline nền.
- Chi tiết: [PLAN-064](../plans/PLAN-064-mlkit-learning-pipeline.md),
  [ADR-0074](../adr/0074-optional-mlkit-language-identification.md).
- Card: `MLKIT-LANG-001`, `MLKIT-STUDY-001`, `MLKIT-SCRIPT-001`, `MLKIT-GENAI-001`.
- Không đổi version/release, không thêm tab, không tự tải model lúc bootstrap,
  không thay nguồn user đã chọn hoặc gửi cloud khi local thiếu hỗ trợ.
- Lịch sử:
  - 2026-12-03 | 19:18 UTC | created→proposed | agent `arena/2e233497-in4up` | owner yêu cầu lưu và tiến hành đề xuất.
  - 2026-12-03 | 19:18 UTC | proposed→doing | agent `arena/2e233497-in4up` | P1 `dcb4357`, CI run 47183584788; lưu roadmap và hai prompt P2/P3.
  - 2026-12-03 | 19:38 UTC | doing→doing | agent `arena/2e233497-in4up` | `96231be`, [CI 47185237985](https://github.com/Pabhassaracitto/In4Up/actions/runs/47185237985) xanh 6/6; cập nhật README theo bộ đo để Docs stats guard khớp. Chưa QA thiết bị, native build, dung lượng/pin.
  - 2026-12-03 | 20:42 UTC | doing→doing | agent `arena/2e233497-in4up` | owner yêu cầu thực hiện hai prompt; `3008187`, `a34c3d5`: P2/P3 scripts + study snapshot/page provenance, ADR-0075, tests và reports. CI sau sửa test I/O đang chạy; chưa native build/binary delta/device QA, không release.
  - 2026-12-03 | 20:57 UTC | doing→doing | agent `arena/2e233497-in4up` | P2/P3 `d3b2f72`: [CI 47199882887](https://github.com/Pabhassaracitto/In4Up/actions/runs/47199882887) **success 6/6**, Docs 47199882977 xanh; báo cáo MLKIT-SCRIPT/STUDY có schema/ma trận/test/native gates. Chưa native build/size/device/ADR review, không release.


### Sara Action Reliability — bổ sung PLAN-053 (owner 2026-12-03)
- Trạng thái: doing — SARA-ACTION-001, ADR-0076; chờ CI/review/QA thiết bị.
- P1: executor trả kết quả thật, không báo mở PDF khi đã hủy; receipt theo
  lượt chat, epoch stop/clear/close; command exact offline; nối playback sẵn có.
- P2: lệnh có ngữ cảnh tài liệu (tên sách/trang/đoạn chọn) chỉ sau P1.
- P3: khảo sát ML Kit Function Calling/Agent như backend optional, cần gate
  thiết bị/AICore/ngôn ngữ/toolchain; không thêm dependency preview ở P1.
- Lịch sử:
  - 2026-12-03 | proposed→doing | agent `arena/2e233497-in4up` | owner chấp thuận khuyến nghị audit, bắt đầu P1; chưa release.

- 2026-12-04 | 00:12 UTC | doing→doing | agent `arena/2e233497-in4up` | Sara Action Reliability / SARA-ACTION-001: host CI 47232858650 xanh 6/6 tại `c716e731`; chưa đóng gate review/QA thiết bị, P2/P3 chưa triển khai.

### Sara P2a — Mở lại PDF gần nhất (tiếp PLAN-053 / SARA-DOC-001)
- Nguồn: owner 2026-12-03 yêu cầu tiếp tục sau PR #280.
- Trạng thái: doing — code/test; chờ CI, review và QA thiết bị. ADR-0077.
- P2a chỉ dùng PDF local có lần mở gần nhất trong RecentFilesService;
  thiếu/hỏng/mơ hồ không tự chọn sách khác; viewer giữ identity/bookmark.
- Phạm vi tiếp theo vẫn mở: phân giải tên sách, trang, trích đoạn và các thao
  tác học theo nguồn. Không thêm ML Kit preview dependency ở P2a.
- Lịch sử:
  - 2026-12-03 | proposed→doing | agent `arena/2e233497-in4up` | bắt đầu P2a bằng command exact VI/EN và executor có cancellation/receipt; không tuyên bố đã xong toàn bộ P2.

  - 2026-12-04 | 03:36 UTC | doing→doing | agent `arena/2e233497-in4up` | Sara P2a / SARA-DOC-001: `19a2758`, app run 47258674697 xanh 6/6, Docs 47258674582 xanh; named-book/page/selected-text và native/device gates vẫn mở.

### Sara P2b — Tên sách và trang PDF có xác thực (SARA-DOC-001)
- Nguồn: owner 2026-12-03 yêu cầu tiếp tục các phần còn lại sau PR #283.
- Trạng thái: doing — code/test; chờ CI, review và native/device QA.
- ADR-0078: tên exact duy nhất hoặc chọn trong danh sách khớp, không đoán path;
  page N one-based được kiểm tra với page count thật rồi đổi N-1 ở viewer.
- Model/tutor text không có quyền tạo args/path; lệnh chỉ nhận trực tiếp từ user.
- P2c thao tác đoạn chọn và lệnh trang trần có live binding vẫn mở; preview ML Kit
  không trở thành dependency bắt buộc; không thay DSP/FFI/SRS/identity PDF.
- Lịch sử:
  - 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | triển khai P2b + test page-zero/bookmark precedence; chưa tuyên bố native rendering đã QA.

  - 2026-12-04 | 03:58 UTC | doing→doing | agent `arena/2e233497-in4up` | Sara P2b `70f6854`: app CI 47261715721 xanh 6/6, Docs 47261715720 xanh; không đóng native/thiết bị hoặc thao tác nguồn đang chọn.


### Sara P2c — Thao tác trên nguồn PDF đang mở (SARA-DOC-001)
- Nguồn: owner yêu cầu rebase/merge 251e tuyến tính rồi hoàn thiện phần còn lại.
- Trạng thái: doing — ADR-0079, code/host tests mới; chờ CI/review/native QA.
- #284 đã rebase-merge 251e (`bc7d9d7` + `0ad0e7b`), app 47351328846 xanh 6/6.
- Session-scoped source capability: trang có xác thực viewer, bản dịch đoạn chọn,
  OCR trang có nhãn nháp, editor lưu từ vựng có receipt/guard, tutor theo nguồn.
- Chưa hứa hỗ trợ text-mode selection khi chưa map global offset; không tự nhập
  nháp OCR; preview backend vẫn optional, không thêm dependency bắt buộc.
- Lịch sử:
  - 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | bắt đầu P2c trên tree đã tích hợp #284; tests mới chưa có kết quả CI, chưa QA native/thiết bị.


- 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | Sara P2c / SARA-DOC-001: #285 rebase-merge 251e `b887940` sau app 47356719807 + 47356736814 success 6/6, docs 47356719595 + 47356736938 xanh và toàn bộ PR checks xanh. #284/#285 đã tích hợp tuyến tính; vẫn mở review/QA Android/iOS, nguồn chọn text mode, promotion OCR nháp và backend preview optional; không release/bump version.


### Sara — Dẫn nguồn và phiên học ngắn có duyệt (tiếp SARA-DOC-001)
- Nguồn: owner 2026-12-03 chấp thuận khuyến nghị ưu tiên 1 rồi 2.
- Trạng thái: doing — ADR-0081 code/test; chờ CI/review/native QA.
- App-owned per-reply provenance + live PDF reveal; review local cloze drafts,
  attempt/reveal và editor từ vựng explicit. Không tự lưu/chấm SRS/đổi schema.
- Chưa bao gồm durable citations, text-mode source mapping hoặc semantic question
  generation bằng AI. Không thêm preview dependency hoặc release mới.
- Lịch sử:
  - 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | triển khai trên 251e `8fd6f2e`, giữ tab palette mới; tests mới và bằng chứng CI sẽ cập nhật sau khi chạy.

  - 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | source/study app 47414126533 + 47414163285 success 6/6 trên `088ee08`; refresh lên 251e `caa7e8b` (`7346a42`), giữ Design guard và bảng màu. App/test tree giống bản xanh; chờ fresh integrated checks/review/native QA, không release.

  - 2026-12-03 | doing→doing | agent `arena/2e233497-in4up` | `b71d175` fresh app 47416595846/47416604189 success 6/6 và docs/design guards xanh; tiếp tục refresh 251e `54a5d2e` để giữ dictionary media mới. ADR Sara chuyển 0081 (0080 đã thuộc từ điển), pack 4456×8; combined CI/review/native QA còn mở.


### PLAN-065 — Sara Streamer Cam PiP, Khẩu Hình Thực Tế & Cử Chỉ Đồng Hành Ngoại Tuyến (owner 2026-11-30)
- Nguồn: owner phản hồi: (1) nhân vật hiện quá nhỏ (đặc biệt trên màn hình Windows rộng), cần phóng lớn thông minh kiểu cửa sổ bình luận viên/streamer mà không che nội dung; (2) khẩu hình cần khớp lời nói thực tế kèm cử chỉ biểu cảm kiểu Grok chạy 100% offline nhẹ nhàng để người học không phải tải video nặng chỉ để xem miệng.
- Trạng thái: done — `ADR-0092` đã hợp nhất tuyến tính qua PR `#310` (`57883a7`) vào `arena/01a0251e-in4up` với CI xanh.
- Phạm vi đã triển khai (0 KB asset mới):
  - **Module 1 (Real-Life Lip-Sync Sync)**: `TieredTimingEngine.buildNaturalProsody` (độ dài sinh cơ học từng nhóm âm vị + nhịp nghỉ dấu câu + `ProsodicWordAnchor`), đồng hồ nội suy sub-frame `Stopwatch` 0-timer + bù trễ thị giác tự nhiên `+42 ms` (`LipSyncClock`), tự co giãn tổng thời lượng theo `AudioPlayer.durationStream` và bám ranh giới từ phần cứng `FlutterTts.setProgressHandler` (`onRealtimeWordBoundary`).
  - **Module 2 (3D Mouth & Offline Grok-Style Companion Rig)**: `SaraExpressivePose` & `smoothArticulatoryRig` thuần Dart, vẽ môi 3D Cupid's bow + răng trên/dưới + lưỡi có chiều sâu + bặm môi `PP` / cắn môi `FF`, chớp mắt tự nhiên trên tọa độ mắt đo thực tế của cả 5 skin `.webp`, nghiêng/gật đầu 2.5D và đôi tay nổi `SaraCompanionGesturePainter` (0 `Ticker` khi nghỉ).
  - **Module 3 (Streamer Cam PiP & Windows/Desktop Live Stage)**: `MascotStagePreference` (`orb` / `streamerM` / `streamerL` / `streamerXL`, tự nhân hệ số trên màn hình rộng Desktop/Windows, tự phóng khi nói `autoExpandWhenSpeaking`, nhìn xuyên `ghostPeek`), hỗ trợ hover chuột / click phải trên Windows, `MascotStreamerDock` kéo thả hút nam châm 4 góc, `showSaraLiveStageSheet` (cận cảnh HD + Mặt cắt lưỡi X-Ray + tua âm vị `PhonemeScrubber` + đọc chậm `0.65×`), cùng Hero Stage tự mở trên màn rộng & nút `🔊 Đọc` / `Khẩu hình` trong `MascotChatSheet` và `AiChatScreen`.
- Lịch sử:
  - 2026-11-30 | created→doing | agent `arena/b88f963c-in4up` | rebase nhánh lên `origin/arena/01a0251e-in4up` (`6e5eb3f`), triển khai Module 1–3 + `ADR-0092` + tối ưu phóng đại trên Windows Desktop + i18n 8 locale + bộ test hồi quy.
  - 2026-11-30 | doing→done | agent `arena/b88f963c-in4up` | CI xanh & rebase-merge PR `#310` (`57883a7`) vào `arena/01a0251e-in4up`.

### PLAN-066 — Lưới Khuôn Mặt 2.5D Live2D (Split-Seam GPU Mesh) & Đồng Cấu Âm Khớp Năng Lượng Giọng Đọc (owner 2026-11-30)
- Nguồn: owner nghiệm thu thực tế phản hồi nhiều nhân vật có miệng 3D rộng nhưng vùng mấp máy vẽ đè nhỏ hơn miệng thật, cằm 3D đứng yên khiến ảnh 3D và hoạt động mấp máy chưa tự nhiên, chưa dung hợp một khối và cần khớp lời nói linh hoạt hơn nữa.
- Trạng thái: doing — `ADR-0093`, lưới GPU `SaraPortraitMeshGeometry` cho cả 5 `MascotSkin`, bộ đồng cấu âm liên tục `coarticulateTimelineRig` + phong bì âm học `.wav` RMS 20 ms + hiệu chuẩn tốc độ đọc EMA thực tế và bộ test đơn vị/widget hoàn tất trên `arena/b88f963c-in4up`; chờ CI xanh & hợp nhất PR.
- Phạm vi đã triển khai (0 KB asset mới):
  - **Live2D Split-Seam GPU Facial Mesh (`sara_portrait_mesh.dart` + `mascot_skin_preference.dart`)**: đo chính xác từng pixel rãnh miệng cong `vSeam(u)`, khóe môi, chân mũi và đáy cằm trên cả 5 chân dung `512×512`; tách đôi đường rãnh trên lưới tam giác `17×21` vẽ bằng `Canvas.drawVertices` + `ui.ImageShader` để chính đôi môi 3D thật, má lúm và chiếc cằm 3D của nhân vật mở/khép, chu tròn (`ou/oh`) hay căng rộng (`e/ih`) đúng 100% bề rộng miệng thật, kết hợp vòm răng cửa cong đổ bóng khối trụ & lưỡi 3D bên dưới vành môi thật (xóa bỏ hoàn toàn miếng vá màu da gây mờ nhòe).
  - **Continuous Dominance Coarticulation & Acoustic Sync (`sara_expressive_rig.dart` + `tts_lip_sync_coordinator.dart` + `lip_sync_clock.dart`)**: nội suy Hermite `C^1` qua ranh giới âm vị, trích xuất phong bì năng lượng RMS `20 ms` từ file `.wav` để tự khép hàm ở quãng nghỉ hơi và nhấn mở theo trọng âm thực tế, nâng cấp lò xo vật lý độc lập tần số quét `60–120 FPS` (`smoothArticulatoryRigDt`, giữ nguyên `0 Ticker` khi nghỉ) và tự hiệu chuẩn `playbackSpeed` theo tốc độ đọc phần cứng `FlutterTts`.
- Lịch sử:
  - 2026-11-30 | created→doing | agent `arena/b88f963c-in4up` | thiết kế & triển khai `ADR-0093`, kiểm chứng trực quan lưới 5×5 trên cả 5 chân dung 3D và bổ sung `sara_portrait_mesh_test.dart`.


### Sưu tầm quanh tôi — basic photo-to-vocabulary (COLLECT-001)
- Nguồn: owner 2026-12-03 muốn sưu tầm từ từ đồ vật quen thuộc; chấp thuận
  chụp/chọn ảnh và tự nhập trước, nhận diện model online/offline làm đợt sau.
- Trạng thái: doing — ADR-0097 code/test mới; chờ CI/review/device acceptance.
- Không cần từ có sẵn; ảnh thật + nghĩa/ngôn ngữ/ghi chú, explicit save và duyệt
  duplicate/free-slot; không thay schema/SRS/dependency/version.
- Future: object selection/crop, optional recognition/model routing, alternate
  cutouts, contextual examples and live camera; chưa triển khai/quảng cáo.
- Lịch sử:
  - 2026-12-03 | proposed→doing | agent `arena/2e233497-in4up` | COLLECT-001 trên 251e `5c2fe4a`; giữ toàn bộ cập nhật nhánh đích, thêm basic flow + kiểm thử.

### Gợi ý ảnh quanh tôi — API + offline tùy chọn (COLLECT-002)
- Nguồn: owner 2026-12-03 chọn cả hai cơ chế; mặc định API server sẵn có,
  có thiết lập tải model phù hợp để dùng offline.
- Trạng thái: doing — ADR-0098; API OpenAI-compatible vision và model nhãn đồ vật
  Android qua Google Play services, tải theo yêu cầu; chờ CI/device acceptance.
- Không tự lưu, không âm thầm gửi ảnh hoặc fallback cloud; offline v1 là nhãn
  tiếng Anh, không sinh nghĩa. iOS offline/custom model import/live scan để sau.
