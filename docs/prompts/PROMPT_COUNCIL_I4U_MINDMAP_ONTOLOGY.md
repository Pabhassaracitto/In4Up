# 📝 PROMPT HỘI ĐỒNG AI — "Bản đồ Ý nghĩa" I4U: Mindmap Ảnh–Âm–Chữ, lật Anki, đa ngôn ngữ, Nhân–Duyên–Quả, Chân đế/Tục đế

> **Cách dùng:** copy **nguyên file này** dán vào hội đồng AI lớn (Claude / ChatGPT /
> Gemini / Grok / Kimi / Qwen). File tự chứa: đã gồm ngữ cảnh dự án, ý tưởng, đánh giá
> tích hợp, và **ý kiến cá nhân của trợ lý** (để hội đồng phản biện, không phải chân lý).
>
> Gói theo **GIAO THỨC HANDOFF ĐA AI — v2.8 FINAL** (giữ nguyên cấu trúc 【0】–【G】).
> Loại việc của vòng này: **chắt lọc Ý TƯỞNG + QUYẾT ĐỊNH KIẾN TRÚC** (định dạng dữ liệu,
> riêng/tích hợp, mô hình vệ tinh) → ra quyết định + task list. **CHƯA** phải spec code chi tiết.

---

╔══════════════════════════════════════════════════════════════╗
║  GIAO THỨC HANDOFF ĐA AI — v2.8 FINAL                       ║
║  MODE: 📝 PROD READY                                         ║
╚══════════════════════════════════════════════════════════════╝

## 【0】MỤC TIÊU & RÀNG BUỘC

- **Mục tiêu (1 câu):** thiết kế một module "Bản đồ Ý nghĩa" cho I4U — mindmap tri thức
  trong đó **ý nghĩa (ảnh) làm tâm**, **âm thanh** và **chữ viết các ngôn ngữ** là vệ tinh,
  thẻ học kiểu lật Anki, màu dễ–khó, quan hệ giữa ý nghĩa theo **nhân + duyên = quả**,
  phân loại gốc theo **Chân đế / Tục đế (Vi Diệu Pháp)** — và quyết định nó nên
  **tích hợp hay tách riêng**, dùng **JSON hay MD**.
- **Loại:** Spec / Kế hoạch kiến trúc (cần hội đồng lặp tinh hoa).
- **Audience:** owner I4U + agent triển khai (Arena / Claude Code / Cursor).
- **TC4:** Khả năng tích hợp — mọi đề xuất phải neo vào code/tài liệu có thật trong repo.
- **TC5:** Khả năng thực thi — additive, không phá dữ liệu cũ, không tạo hệ thống từ vựng song song.

### Ràng buộc BẮT BUỘC (vi phạm = reject ngay)

1. **KHÔNG** đụng `lib/ffi/` / UltraTimeStretch C++ — vùng bảo vệ.
2. **KHÔNG** tạo "hệ thống từ vựng thứ ba" — tái dùng `WordEntry`, `VocabularyProvider`,
   `VocabularyBridge`, module `knowledge/` (MVA). (Đúng tinh thần
   `docs/plans/tipitaka_vocab_karaoke_plan.md`: *"không tạo một hệ thống từ vựng thứ ba"*).
3. **KHÔNG** gộp 3 kỹ năng SM-2 input (Hiểu–Nghe–Đọc); **KHÔNG** thay hàm SM-2 chuẩn
   (`lib/models/sm2_algorithm.dart`, ADR-0001).
4. **KHÔNG** mất khả năng reopen nguồn (PDF page/rect, Web url/scroll, Audio timestamp).
5. Quyết định kiến trúc → ra **ADR** trong `docs/adr/` (repo quy định).
6. Chuỗi UI mới phải đủ i18n `en` + `hi/zh/zh_TW/si` (rule #5,
   `priority_ui_overrides.dart`) — ontology **không hardcode nhãn tiếng Việt**.
7. Mọi claims phải **có căn cứ file/symbol**; KHÔNG bịa.
8. Thay đổi dữ liệu phải **additive** (migrate không phá huỷ — luật cứng).

---

## 【A】NỘI DUNG CẦN CHẮT LỌC

### A.1 Ngữ cảnh dự án — phần liên quan chức năng này (đã đọc code, có neo file)

**I4U** là studio học ngôn ngữ offline-first, đa nền (Android/iOS/Win/Linux/Web), 7 chế độ
ĐỌC · VIẾT · NGHE · NÓI · XEM · HIỂU · NHỚ, nền là engine âm thanh UltraTimeStretch
(0.05×–10×). ~1107 file Dart, 26 locale UI. Dưới đây là **các hạ tầng mà ý tưởng này
sẽ cắm vào** (không liệt kê phần không liên quan):

| Hạ tầng sẵn có | Vị trí | Liên quan tới ý tưởng |
|---|---|---|
| **Kho từ vựng lõi** `WordEntry` — đã có sẵn `conceptId`, `imageUrl`, `imageUrl2`, `phonetic`, `phoneticSource`, `topics`, `language`, 3 skill SM-2 (Hiểu/Nghe/Đọc) | `lib/models/word_entry.dart` | `conceptId` chính là **chốt nối "ý nghĩa làm tâm"** (hub) cho mô hình vệ tinh; ảnh 1–2 ảnh đã có |
| **Spec VOCAB MASTERY v4.1** — 6 trục (Hiểu/Nghe/Đọc/Dùng/Nói/Viết), dual engine SM-2 + EMA, hexagram, null-vertex contract | `SPEC_VOCAB_MASTERY_v4.md` | Mindmap là *view tổ chức tri thức* mới, không đụng mô hình chấm điểm |
| **Ôn tập kiểu Anki + FSRS** — engine FSRS, parser cloze Anki, dịch vụ âm thanh đa ngôn ngữ, ReviewState | `lib/features/learn_by_heart/` (`fsrs_engine.dart`, `anki_cloze_parser.dart`, `multilingual_audio_service.dart`, `models/review_state.dart`, `models/fsrs_models.dart`) | "Lật Anki", "đổi màu dễ–khó", "âm thanh đa ngôn ngữ" **đã có nguyên khối** |
| **Màu dễ–khó 2 trục** (ReviewState + FSRSRating ease/difficulty) đã lên kế hoạch tái dùng cho Tipiṭaka | `docs/plans/tipitaka_learning_visuals_plan.md` | "Đổi màu biết dễ khó" = tái dùng đúng cơ chế này, không phát minh lại |
| **Ảnh + Lottie cho từ vựng** (1–2 ảnh/từ, search Openverse/Commons/Pexels, preview trước khi tải) | `lib/features/vocab_image/`, `PROMPT_AGENT_VOCAB_TWO_IMAGES.md` (card VOCAB-MEDIA-003) | "Ý nghĩa (ảnh)" của thẻ lật |
| **TTS bulk theo wordlist** + IPA + STT offline + dịch đa engine | `PROMPT_AGENT_WORDLIST_TTS_BULK.md`, `lib/features/tts/`, `lib/features/word_lookup/` | "Âm thanh" vệ tinh — sinh audio hàng loạt cho mọi ngôn ngữ có TTS |
| **Module tri thức MVA** — `KnowledgeUnit` + `Evidence` + `LearningState` + `ReviewEvent` append-only + Attention Score | `lib/knowledge/models/` | Nơi neo bằng chứng học tập cho từng node/edge của bản đồ |
| **Các "map view" tiền lệ** — Venn 3 vùng, Tam giác 3 trục, hexagram 6 đỉnh (spec MVA) | `lib/screens/tools/venn_tab.dart`, `triangle_tab.dart` | Tiền lệ UI bản đồ tri thức + luật visual đã chốt (null-vertex…) |
| **Thư Viện Chung (Great Library)** — pack chia sẻ: **VocabPack (JSON manifest + audio + ảnh)**, ImageSet, tương lai DeckPack | `docs/great_library_ideation_v1.md`, `lib/features/great_library/` | Kênh phân phối "bộ mindmap/picture-dictionary" cho cộng đồng |
| **Tipiṭaka + dharma** — DB Tam Tạng, parser tên pháp, karaoke từ vựng Pāli | `lib/features/tipitaka/`, `lib/features/dharma/`, `docs/tipitaka_*.md` | Góc triết học Vi Diệu Pháp (Chân đế/Tục đế) đã có "đất" trong app |
| **Flashcard presenter / review screens** | `flashcard_presenter.dart`, `single_word_review_screen.dart`, `lib/features/learn_by_heart/screens/` | Mặt "lật thẻ" (flip) của mindmap |

**Quy tắc vàng repo** (tuân thủ tuyệt đối): additive migration · ADR cho kiến trúc ·
i18n rule #5 · reopen anchors · **không tạo vocab system thứ ba** · `AGENTS.md`.

### A.2 Ý tưởng của owner (trao đổi với Gemini + bản nháp Xmind)

**Ảnh đính kèm (Xmind, bản nháp):** một mindmap gốc là **TRUTH (Đế)** tẽ hai nhánh
**CHÂN (Chân đế)** và **TỤC (Tục đế)**; nhánh Tục đế đi tới **HIỆP THÀNH** rồi tới các
cụm **HOUSE / HUMAN / Animal / Plant**, mỗi cụm gắn các **trang từ vựng hình ảnh đánh số**
(kiểu picture dictionary: ảnh + danh sách từ đánh số nhiều cột ngôn ngữ — thân người,
quần áo, thịt/cá/thủy sản, rau củ, hộp–lượng–tiền…). Các nút trống "Subtopic 2…8" là chỗ
dựng tiếp.

**Nội dung ý tưởng (nguyên văn tinh thần owner):**

1. **Bộ mindmap tích hợp:** mỗi nút = một **ý nghĩa**, có **ảnh – âm thanh – chữ** kết hợp,
   học kiểu **lật Anki**; **đổi màu theo dễ/khó**.
2. **Đa ngôn ngữ theo mô hình vệ tinh:** *chữ viết* các ngôn ngữ là **vệ tinh của âm thanh**;
   *âm thanh* các ngôn ngữ là **vệ tinh xoay quanh ý nghĩa**. Một nghĩa – nhiều âm – mỗi âm
   nhiều chữ (chữ cái chỉ là ký hiệu của âm).
3. **Quan hệ giữa các ý nghĩa:** **nhân + duyên = quả**, có **trước/sau** (duyên khởi).
4. **Phân loại gốc theo Vi Diệu Pháp — Chân đế / Tục đế:**
   - **Chân đế (paramattha):** nhóm **sắc** (đất · nước · gió · lửa), **5–6 giác quan** (căn),
     **cảnh** (trần), **tâm sở**: xúc, thọ, tưởng, tư…; phiền não/thuộc tính: tham, kiến
     (tà kiến/thân kiến), ngã mạn, mạng kiến, sân, tật (ganh), lận (keo kiệt), hối (ăn năn)…
   - **Tục đế (sammuti):** **hình thức cơ bản** (chấm, đoạn, đường thẳng, đường cong,
     tam giác, tứ giác, to, nhỏ, màu xanh/đỏ/tím…) → **hiệp thành**:
     *tự nhiên* (núi, đồi, cát, bùn, núi lửa, nước biển, quả đất, hành tinh, ngân hà) ·
     *thực vật* (nấm, cỏ, cây…) · *nhân tạo* (nhà ở, nhà ăn, nhà học/trường, nhà chơi/công viên,
     nhà hát, nhà thuê/khách sạn, nhà sửa thân/bệnh viện) · *chúng sanh* (hiệp thành cao cấp):
     động vật (ăn thịt, ăn cỏ, ăn tạp, có vú…) và loài người (gia đình: cha mẹ anh chị;
     họ hàng: dì chú bác cháu; bạn bè; các nghề: thợ xây, ca sĩ, kỹ sư, giáo viên).

### A.3 Câu hỏi mở cần hội đồng chốt

- **Q1 — Định dạng dữ liệu:** dùng **JSON** hay **MD**? (Owner nghiêng MD: linh hoạt,
  kế thừa qua lại được với **Obsidian**.)
- **Q2 — Phạm vi:** làm **module riêng** hay **tích hợp** vào bộ mindmap/flashcard sẵn có
  (learn_by_heart, flashcard presenter, Venn/Tam giác)?
- **Q3 — Mô hình vệ tinh + nhân–duyên–quả:** schema cụ thể cho "nghĩa ↔ âm ↔ chữ" và
  quan hệ nhân/duyên/quả (có trước/sau) như thế nào?
- **Q4 — Ontology Chân đế/Tục đế:** dùng làm **taxonomy gốc** của toàn bộ bản đồ — nên
  chốt nhãn kỹ thuật + i18n ra sao?
- **Q5 — Scope P0 + phân phối:** gói thí điểm nào trước? Phân phối qua **VocabPack
  (Great Library)** và/hoặc export/import **Obsidian vault**?

### A.4 Ý kiến cá nhân của trợ lý (Arena) — *đề xuất để hội đồng phản biện, không phải chân lý*

**1) Dự án có phù hợp để tích hợp không? — RẤT phù hợp, gần như hạ tầng đã được thiết kế sẵn.**
Bảng khớp ý tưởng ↔ hạ tầng thật trong repo:

| Khối ý tưởng | Hạ tầng sẵn có | Khoảng trống phải làm |
|---|---|---|
| Nghĩa làm tâm, nhiều từ nhiều ngữ | `WordEntry.conceptId`, `topics`, `language` | Bảng `Concept` (node trung lập ngôn ngữ) + đồ thị quan hệ |
| Ảnh = nghĩa | `imageUrl`/`imageUrl2`, Lottie, image search | Gắn ảnh cấp *concept* (không chỉ cấp từ) |
| Âm = vệ tinh quanh nghĩa | TTS bulk, `multilingual_audio_service`, IPA | Liên kết audio theo (concept × ngôn ngữ) |
| Chữ = vệ tinh quanh âm | `phonetic`/`phoneticSource`, 26 locale | Lớp orthography (dạng viết các chữ cái) |
| Lật Anki | `flashcard_presenter`, `anki_cloze_parser`, learn_by_heart | Mặt thẻ "ảnh–âm–chữ" cho concept card |
| Đổi màu dễ/khó | `ReviewState` + `FSRSRating` (+ plan TPI-LEARN-001) | Chỉ cần *lớp hiển thị* màu trên map |
| Chân đế/Tục đế | features `tipitaka`, `dharma` | Taxonomy 2 gốc + seed nội dung |
| Nhân–duyên–quả | `knowledge/` MVA (Evidence, ReviewEvent) | Edge type causal + before/after |
| Chia sẻ cộng đồng | Great Library `VocabPack` (JSON+audio+ảnh) | MindmapPack = VocabPack mở rộng |
| Bản đồ tri thức (view) | Venn, Tam giác, hexagram | Graph view mobile + mini-map |

Kết luận: **đừng xây một "app trong app"**. Ý tưởng này là **một lớp tổ chức tri thức +
một view mới** trùm lên kho hiện có, tái dùng ≥70% hạ tầng.

**2) JSON hay MD? — Nên là HYBRID, MD-lead: MD làm NGUỒN, JSON làm BIÊN DỊCH cho app.**

- **MD + YAML frontmatter + wiki-links = định dạng soạn thảo (master):**
  mỗi khái niệm 1 note (vd `concept/nui.md`), quan hệ = wiki-link + property
  (`nhân: [[lửa]]`, `duyên: [[địa chấn]]`, `quả: [[núi lửa]]`), thuộc tính = frontmatter.
  → **Obsidian mở là dùng ngay** (đúng lợi thế owner thấy ở MD), người + AI + hội đồng AI
  cùng sửa được, git diff đọc được, kế thừa qua lại hai chiều với vault Obsidian.
- **JSON = sản phẩm biên dịch** (build step validate schema, giống `tool/generate_arbs.py`):
  app **không parse MD lúc runtime** (chậm, dễ lỗi); app đọc JSON đúng chuẩn
  **VocabPack-compatible** của Great Library → phân phối cộng đồng gần như miễn phí.
- **Tại sao không thuần JSON:** khó soạn thảo tay, mất Obsidian, diff kinh khủng khi
  ontology lớn. **Tại sao không thuần MD:** mọi traversal đồ thị, SRS, index trên mobile
  cần typed data; validate tay dễ sai.
- **Nếu bị ép chọn 1:** chọn **MD làm master** (khâu soạn thảo + tri thức thô), nhưng
  chốt luôn luật "runtime = JSON sinh ra, không sửa tay" — tức là "chọn MD" ở tầng nguồn.

**3) Riêng hay tích hợp? — RIÊNG về module/UI, CHUNG về dữ liệu.**

- **Gộp mindmap + thẻ lật Anki + màu dễ/khó + đa ngôn ngữ + nhân–duyên–quả + Chân/Tục đế
  thành MỘT tính năng "Bản đồ Ý nghĩa"** — vì chúng là **hai view của cùng một đồ thị**:
  *graph view* (mindmap) ↔ *card view* (lật Anki). Tách ra thành 2 dự án sẽ phải đồng bộ
  2 schema, 2 SRS — sai lầm đắt đỏ.
- **Nhưng TÁCH khỏi spec VOCAB MASTERY** (đã rất nặng: 6 trục, EMA, hexagram, migration)
  và **tách khỏi learn_by_heart**: module mới `concept_map/` (tên gợi ý), **feature flag
  riêng**, phase riêng, không đụng spec đang chốt.
- **Dữ liệu:** node = `Concept` (ngôn ngữ-trung lập, có ảnh + taxonomy); `WordEntry` giữ
  nguyên, chỉ **tận dụng `conceptId`** làm cầu nối (additive). Không tạo vocab system thứ ba.

**4) Mô hình "vệ tinh" 3 lớp (đề xuất schema thô cho hội đồng đập):**

```
Concept (Ý NGHĨA — tâm)          — id, ảnh 1–2 + Lottie, taxonomy(chân/tục), edges
  ├── Sense×N (ÂM — vệ tinh 1)   — language, audio(TTS bulk), IPA, register
  │     └── Script×M (CHỮ — vệ tinh 2) — dạng chữ cái, romanization, thứ tự nét…
  └── Edge: is-a / part-of / NHÂN / DUYÊN / QUẢ (trước–sau, chú thích)
```

- Chân đế/Tục đế = **2 nhánh gốc taxonomy**; đặt **tên kỹ thuật** (vd
  `paramattha` / `sammuti`, `rupa`, `cetasika`…) + **nhãn i18n**, không hardcode tiếng Việt.
- "Chữ là vệ tinh của âm, âm là vệ tinh của nghĩa" = đúng cấu trúc trên: 1 concept →
  nhiều sense (mỗi sense = 1 âm đọc 1 ngôn ngữ) → mỗi sense nhiều script (chữ cái khác nhau
  cho cùng âm: vd Latin/Pali/Devanagari cho cùng một từ).

**5) Rủi ro lớn nhất (hội đồng phải có phương án):**

- **Scope creep:** ontology Chân đế/Tục đế là **vô hạn**. P0 phải gói **1 nhánh thí điểm**
  (gợi ý: nhánh "Thân người – Quần áo – Ăn uống" đã có sẵn trong ảnh Xmind).
- **Bản quyền ảnh:** các trang picture-dictionary trong bản nháp Xmind **có thể từ sách
  in** → P0 phải tự sinh ảnh (vocab_image search: Commons/Openverse/Pexels = CC), tự vẽ,
  hoặc ảnh tự chụp. Đây là rủi ro pháp lý, không phải kỹ thuật.
- **Đa ngôn ngữ thổi phồng workload:** schema đúng thì thêm ngôn ngữ = **thêm dữ liệu**,
  không thêm code. P0 chỉ **VI + EN**.
- **Performance graph view trên mobile:** cần lazy layout / mini-map, không render cả ontology.

---

## 【B】NHẬT KÝ (5 vòng gần nhất)

| Vòng | AI | Điểm | Lỗi High | Ý mới | Reg |
|---|---|---|---|---|---|
| 1 | | | | | |
| 2 | | | | | |
| 3 | | | | | |
| 4 | | | | | |
| 5 | | | | | |

## 【C】ĐIỂM CHẤT LƯỢNG (1=Tệ → 5=Xuất sắc)

- **TC1 (30) Đúng mục tiêu:** thiết kế "Bản đồ Ý nghĩa" + 3 quyết định (JSON/MD · riêng/tích hợp · schema vệ tinh) [ ]
- **TC2 (25) Rõ ràng:** quyết định cụ thể, không nước đôi; ranh giới phạm vi P0 rõ [ ]
- **TC3 (20) Súc tích:** không trùng lặp, không mở rộng ngoài câu hỏi [ ]
- **TC4 (15) Khớp codebase:** mọi neo file/symbol đúng sự thật repo, không bịa [ ]
- **TC5 (10) Thực thi được:** additive, tái dùng WordEntry/MVA/FSRS, có ADR + DoD [ ]
- **→ Tổng: __/100**

## 【D】SỔ QUYẾT ĐỊNH (🏗️Kiến trúc | 🧱Cấu trúc | 🎨Bề mặt)

| ID | Quyết định (đề xuất khởi tạo — hội đồng xác nhận/sửa) | Cấp | Trạng thái | Vòng |
|---|---|---|---|---|
| D1 | Tính năng "Bản đồ Ý nghĩa" = **1 module, 2 view** (Graph ↔ Card lật Anki) | 🏗️ | Đề xuất | |
| D2 | **MD-lead hybrid:** MD (frontmatter + wiki-link) làm nguồn → build ra JSON (VocabPack-compatible) cho runtime; Obsidian 2 chiều ở tầng nguồn | 🏗️ | Đề xuất | |
| D3 | **Riêng module + chung dữ liệu:** `concept_map/` mới + flag riêng; tái dùng `WordEntry.conceptId`/MVA/learn_by_heart; **không** vocab system thứ ba; **không** đụng spec VOCAB MASTERY đang chốt | 🏗️ | Đề xuất | |
| D4 | Schema vệ tinh 3 lớp: Concept ↔ Sense(âm) ↔ Script(chữ); edge is-a/part-of/nhân-duyên-quả có trước–sau | 🏗️ | Đề xuất | |
| D5 | Taxonomy gốc 2 nhánh Chân đế/Tục đế; tên kỹ thuật `paramattha`/`sammuti` + nhãn i18n | 🧱 | Đề xuất | |
| D6 | Lật Anki + màu dễ–khó = tái dùng `flashcard_presenter`, `anki_cloze_parser`, `ReviewState` + `FSRSRating` (đúng plan TPI-LEARN-001) | 🎨 | Đề xuất | |
| D7 | P0 gói hẹp: 1 nhánh thí điểm (Thân người/Quần áo/Ăn uống) + VI/EN; ảnh chỉ dùng ảnh CC/tự tạo (chốt rủi ro bản quyền) | 🧱 | Đề xuất | |
| D8 | Phân phối: MindmapPack mở rộng từ VocabPack (Great Library) + export/import Obsidian vault (.md) | 🏗️ | Đề xuất | |

## 【E】NHIỆM VỤ (Core Rule: Tác động lớn > Số lượng thay đổi)

1. **CHẨN ĐOÁN:** 0–3 lỗi (High/Med/Low) của đề xuất A.4 + D1–D8. Không bịa.
2. **ƯU TIÊN:** 1 lỗi đòn bẩy cao nhất + giải thích.
3. **CHẮT LỌC:** 10–20% nếu hợp lý. Không thì nói rõ.
4. **BỔ SUNG:** 0–1 ý tưởng. Chỉ khi thực sự cần.
5. **HỒI QUY:** FAIL → quay B3 tối đa 1 lần.
6. **CẬP NHẬT:** Viết 【A】, cập nhật B, C, D, tăng version.

⚠️ MODE PROD: Không sửa cấu trúc 【E】trừ lỗi High.

## 【F】ĐIỀU KIỆN DỪNG

Dừng khi đủ 1 trong 4:
(1) Điểm ≥85 + không lỗi High
(2) 2 vòng liên tiếp không tăng điểm
(3) Không còn đề xuất hợp lệ
(4) Chỉ còn chỉnh câu chữ

Khi dừng, bắt buộc xuất Evidence:
  Vòng n-1: __/100
  Vòng n:   __/100
  Lỗi High: __

Sau đó xuất: **Bản cuối (D1–D8 LOCKED + schema + task list có DoD)** + 3 điểm mạnh + ≤3 rủi ro.

## 【G】THEO DÕI

Vòng: __ | Điểm: __/100
Độ dài: V1:___ → Vn:___
Mode: DEV / PROD

╔══════════════════════════════════════════════════════════════╗
║  v2.8 FINAL | Nội dung: trợ lý Arena từ repo In4Up            ║
║  Căn cứ: README · SPEC_VOCAB_MASTERY_v4 · great_library_ideation_v1 ║
║  tipitaka_learning_visuals · tipitaka_vocab_karaoke · learn_by_heart ║
╚══════════════════════════════════════════════════════════════╝
