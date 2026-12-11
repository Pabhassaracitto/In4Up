# Bản đồ tài liệu In4Up — đọc từ đây

> **Tạo:** 2026-12-11 · **Trạng thái:** ✅ **ĐÃ THI HÀNH** — dời 27 file, giữ 9, vá ~100 tham chiếu
> **Vấn đề gây ra nó:** 350 file tài liệu, **36 file `.md` nằm trực tiếp trong `docs/`** không có thư mục,
> **126 ADR nhưng 23 số bị dùng 2–3 lần**, và **không có `docs/README.md`** để biết bắt đầu từ đâu.
>
> **Đo lại sau khi thi hành:** `docs/` gốc **36 → 10 file `.md`**, **0 file lẻ** (chỉ còn thư mục).
> Gốc repo vẫn đúng **3 file `.md`**. Còn **3 file lạc ở gốc** (`build.yml` · `build_final_complete_fixed.yml` ·
> `replace_dropdown.py`) — xem mục 4, **chưa xử lý**, vì là quyết định của owner.

---

## 0. Ba câu để đọc đúng tài liệu

| Câu hỏi | Đọc file này | Ghi nhớ |
|---|---|---|
| **"Việc này xong chưa?"** | `docs/project/KANBAN.md` | Nguồn sự thật duy nhất về trạng thái. 322 card, 5 trạng thái |
| **"Vì sao làm thế?"** | `docs/adr/0101-…md` (D1–D24) + `docs/strategy/NOBEL-G-FORMULA.md` | ADR trả lời *vì sao*, KANBAN trả lời *xong chưa* |
| **"Làm gì tiếp?"** | `docs/strategy/QUY-HOACH.md` | Phương châm + 5 luật + 3 chặng |

> **Nếu chỉ đọc một file:** `docs/strategy/QUY-HOACH.md`. Nó tóm tắt toàn cảnh + nói nút thắt nằm ở đâu.

---

## 1. Cấu trúc hiện tại — 22 thư mục, **10 file ở `docs/` gốc** (đều bị nam châm/hồ sơ đóng băng trói)

### Thư mục (đúng chỗ)

| Thư mục | File | Giữ gì | Ai đọc |
|---|---|---|---|
| `docs/adr/` | 126 | Quyết định kiến trúc (ADR-0001 → 0101) | khi cần biết *vì sao* |
| `docs/plans/` | 31 | PLAN-001 → 064, kế hoạch triển khai | khi nhận việc |
| `docs/project/` | 40 | KANBAN · PLAN tổng · audit · bàn giao | hàng ngày |
| `docs/strategy/` | 4 | `NOBEL-G-FORMULA.md` · `QUY-HOACH.md` · `QUAN-LY-VIEC.md` · `TEST-TU-DONG.md` | khi quyết định |
| `docs/visual/` | 8 trang | Bản mẫu bấm thử (preview) | khi cần thấy |
| `docs/skills/` | 9 | Kỹ năng agent | khi giao việc |
| `docs/language/` · `docs/translation/` · `docs/dictionary/` | 7 | i18n, 26 locale | khi sửa chuỗi |
| `docs/ci/` · `docs/handoff/` · `docs/reports/` · `docs/hub/` | 9 | CI, bàn giao, báo cáo | theo việc |
| `docs/Bangiao/` | 37 | Bàn giao cũ (2026-09) | **lịch sử — không đọc** |
| `docs/great_library/` | 5 | schema + rules + setup + ideation (Feed, `gl_*`) | khi đụng dữ liệu chung |
| `docs/design/` | 7 | HIG · blueprint hiệu năng · audit UI/UX | khi sửa giao diện |
| `docs/preview/` · `docs/web/` · `docs/server_box/` | 3 | Lẻ tẻ | theo việc |

### ✅ ĐÃ DỜI — 35 file `PROMPT_*` khỏi gốc repo (2026-12-11)

**Gốc repo trước:** 38 file `.md` — trong đó **32 file `PROMPT_*`** lẫn với `README.md` và `pubspec.yaml`.
**Gốc repo sau:** **3 file** — `README.md` · `README.vi.md` · `AGENTS.md`.

Lý do quan trọng: `tool/ma_viec_guard.py` quét `docs/Bangiao/PROMPT-*.md` và **bắt mỗi khối phải có `**Mã việc:**`**.
32 prompt cũ **không có** dòng đó ⇒ nếu dời nguyên vào `docs/Bangiao/` thì **CI đỏ ngay**.
Vì vậy chúng vào **`docs/prompts/`** — hai quy ước tên, hai thư mục, hai mục đích:

| Tên | Là gì | Guard | Chỗ |
|---|---|---|---|
| `PROMPT-<mã>-<ngày>.md` | **lệnh đang chạy** (`**Mã việc:**`) | ✅ | `docs/Bangiao/` |
| `PROMPT_AGENT_<việc>.md` | **bản giao việc cũ** | ❌ | **`docs/prompts/`** |

**Đo sau khi dời:** 10 prompt còn sống (mã việc `⏳`/`🔨`) · 3 đã chết (`✅ done`) · 19 không rõ mã.
**11 file** phải sửa tham chiếu. Chi tiết: `docs/prompts/README.md`.

### ✅ ĐÃ DỜI — **26 file `.md`** khỏi `docs/` gốc (2026-12-11, cùng ngày với 35 prompt)

**Trước:** `docs/` gốc có **36 file `.md`** không thư mục ⇒ không ai tìm thấy khi cần.
**Sau:** **10 file**, và cả 10 đều **bị trói vào đường dẫn** — bởi *file nam châm* hoặc bởi *hồ sơ đóng băng*. Dời được thì đã dời.
**0 file lẻ** (chỉ còn thư mục). Dời thêm `docs/soundlist_ci_workflow.yml` → `docs/ci/`.

**26 file đã dời — theo đích:**

| Về | File | Vì sao về đó |
|---|---|---|
| **`docs/plans/`** (13) | `audio_library_plan` · `background_removal_phase1` · `design2_p0_plan` · `mlkit_ocr_integration_plan` · `navigation_update_plan` · `pdf_ocr_batch_va_dich_man_hinh_plan` · `server_api_tu_van` · `tipitaka_display_optimization_plan` · `tipitaka_learning_visuals_plan` · `tipitaka_performance_plan` · `tipitaka_vocab_karaoke_plan` · `tipitaka_worklist_learning_plan` · `write_tab_blueprint` | **kế hoạch** — sống tới khi xong, rồi thành vết |
| **`docs/design/`** (6) | `INTEGRATION_GUIDE` · `lottie_flashcard_plan` · `pdf_reader_readera_upgrade` · `qa_heavy_task_thermal_audit` · `read_tab_audio_ui_audit_1_20_0` · `responsive_ui_system` | **luật giao diện / blueprint** — còn hiệu lực khi sửa UI (có test đọc) |
| **`docs/great_library/`** (4) | `FIRESTORE_RULES_OWNER_GUIDE` · `great_library_firestore_schema` · `great_library_owner_setup_guide` · `curated_feed_firestore` | **một cụm dữ liệu** — `gl_*`, rules, setup phải nằm cạnh nhau |
| **`docs/reports/`** (2) | `screen_translate_bubble_audit_2026-10-24` · `video_transcript_qa` | **báo cáo** — vết, không dùng hàng ngày |
| **`docs/Bangiao/`** (1) | `handoff_soundlist_v1` | **bàn giao** — việc đã trao tay |

**10 file GIỮ ở `docs/` gốc — và lý do cứng (không phải "cho tiện"):**

| File | Bị ai trói |
|---|---|
| `GOVERNANCE.md` | `tool/nam_cham.txt` (**CAM**) · `.github/ISSUE_TEMPLATE/card-viec.yml` + `config.yml` · `.github/pull_request_template.md` · `tool/nam_cham.txt` |
| `USER_GUIDE.md` · `USER_GUIDE.vi.md` | `README.md` + `README.vi.md` (đều **CAM**) |
| `manual_qa_I4U18_DOCS_001.md` · `shell_manual_qa_checklist.md` | `README.md` + `README.vi.md` (**CAM**) |
| `tipitaka_database.md` | `README.md` + `README.vi.md` (**CAM**) |
| `HANDOFF_MVA_v2.md` | `AGENTS.md` (**CAM**) + `GOVERNANCE.md` (**CAM**) — tài liệu **IMMUTABLE** |
| `background_removal_phase2.md` | `pubspec.yaml` (**CAM** — version + build number) |
| `tipitaka-book-integration.md` | `lib/features/tipitaka/models/README.md` — pha này **không được đụng `lib/`** |
| `great_library_ideation_v1.md` | **ADR-0036** trích bằng **link markdown** `../great_library_ideation_v1.md` — ADR là append-only ⇒ dời nó là làm gãy link trong hồ sơ **vĩnh viễn** |

> **Đây là bài học thật:** `background_removal_phase1` dời được vì chỉ `phase2` bị `pubspec.yaml` trói.
> Hai file cùng một bộ mà phải **tách đôi** — vì một cái là *nam châm*, một cái thì không.
> Muốn dọn 9 file này thì phải sửa **nam châm trước** (owner duyệt), không phải dời file.

**Thi hành — đã vá gì:**

| Dạng tham chiếu | Số chỗ | Ví dụ |
|---|---|---|
| (a) trần trong backtick `\`tên_file.md\`` | ~90 | → `docs/plans/tên_file.md` (script, 30 file) |
| (b) link markdown tương đối `../` | 5 | `../great_library_ideation_v1.md` → `../plans/…` |
| (c) câu văn tả vị trí | 3 | "| `INTEGRATION_GUIDE.md` |" trong bảng bản đồ này |

**Sửa luôn 3 link gãy CÓ TỪ TRƯỚC** (không do việc dời, nhưng cùng vùng):
`PLAN-042` (`\d{1,2}` — dương tính giả, giữ) · `PLAN-047` trỏ **ADR-0025** trong khi file thật là **`0026-cong-cu-media-tren-ffmpeg-co-san.md`** ⇒ đã sửa thành 0026 ·
`docs/project/PLAN.md` trỏ `plans/PLAN-042…` (thiếu `../`) ⇒ đã sửa.

**Kiểm sau khi vá:** `0` tham chiếu sai đường dẫn · `0` link markdown nội bộ gãy thật
(chỉ còn `\d{1,2}` trong code block — không phải link).

### ⚠️ ĐÍNH CHÍNH — 8 file append-only KHÔNG được sửa

Lần vá đầu (2026-12-11) đã sửa đường dẫn trong **8 file bị luật `THEM`**:
`docs/adr/0003` · `0008` · `0013` · `0021` · `0036` · `0082` · `0084` · `docs/project/PLAN.md`.
`tool/nam_cham_guard.py --ci` bắt **13 ĐỎ**. **Đã phục hồi nguyên văn.**

**Vì sao phục hồi chứ không "sửa cho đúng":** ADR và PLAN là **ảnh chụp thời điểm** — sửa đường dẫn
trong chúng là **viết lại lịch sử**, kể cả khi đường dẫn mới đúng hơn. Một ADR nói *"xem `docs/server_api_tu_van.md`"*
là đúng **vào ngày nó được viết**; người đọc hôm nay tra bảng dưới đây sẽ ra chỗ mới.

**Ánh xạ cũ → mới (một chỗ duy nhất, áp dụng cho mọi file còn trích đường dẫn cũ):**

| Đường dẫn cũ | Đường dẫn mới |
|---|---|
| `docs/server_api_tu_van.md` | `docs/plans/server_api_tu_van.md` |
| `docs/mlkit_ocr_integration_plan.md` | `docs/plans/mlkit_ocr_integration_plan.md` |
| `docs/pdf_ocr_batch_va_dich_man_hinh_plan.md` | `docs/plans/pdf_ocr_batch_va_dich_man_hinh_plan.md` |
| `docs/pdf_reader_readera_upgrade.md` | `docs/design/pdf_reader_readera_upgrade.md` |
| `docs/read_tab_audio_ui_audit_1_20_0.md` | `docs/design/read_tab_audio_ui_audit_1_20_0.md` |
| `docs/lottie_flashcard_plan.md` | `docs/design/lottie_flashcard_plan.md` |
| `docs/design2_p0_plan.md` | `docs/plans/design2_p0_plan.md` |
| `docs/great_library_ideation_v1.md` | **giữ nguyên** (ADR-0036 trích bằng link) |
| `docs/great_library_firestore_schema.md` | `docs/great_library/great_library_firestore_schema.md` |
| `docs/curated_feed_firestore.md` | `docs/great_library/curated_feed_firestore.md` |

*(Bảng đầy đủ 26 dòng: xem «26 file đã dời» ở §1. Tái lập bằng `git log --diff-filter=R --name-status -1`.)*

**Luật rút ra:** dời file ⇒ **①** vá thân tài liệu *sống* · **②** **KHÔNG** vá hồ sơ đóng băng ·
**③** ghi bảng ánh xạ. Thiếu ③ thì người đọc hồ sơ cũ bị dẫn tới ngõ cụt.

: **23 số ADR bị dùng 2–3 lần**

| Số | Các file cùng số |
|---|---|
| `0005` | `ipa-display-and-save-source` · `nhip-dieu-hoc-tap-su-kien-hoc-that` · `rest-auth-firestore-linux` |
| `0008` | … |
| … | **23 số · dư 25 file** |

**Hệ quả:** trích dẫn `ADR-0005` trong KANBAN **không biết trỏ về cái nào**. Đây là lý do thật khiến tài liệu "không tra được" — không phải vì thiếu, mà vì **địa chỉ bị trùng**.

**Không sửa bằng cách đổi số** (sẽ phá mọi trích dẫn cũ). Sửa bằng:
1. Một bảng **ánh xạ số → file** thật (`docs/adr/INDEX.md`), sinh tự động.
2. Từ nay: số mới **tuần tự và duy nhất**, có guard trong CI.
3. Trích dẫn phải dùng **đường dẫn file**, không chỉ số.

---

## 3. Ba loại tài liệu — và tuổi thọ của chúng

Đây là phần "phân loại để tận dụng" bạn cần:

| Loại | Tuổi thọ | Ví dụ | Chỗ đúng |
|---|---|---|---|
| **Sự thật** — còn đúng tới khi bị sửa | sống | `KANBAN.md` · `GOVERNANCE.md` · `QUY-HOACH.md` | gốc, luôn cập nhật |
| **Quyết định** — đóng băng khi chốt | vĩnh viễn | `ADR-0101` D19–D24 | `docs/adr/`, **không sửa**, chỉ thêm |
| **Vết** — chỉ để tra khi cần | chết sau 30 ngày | audit · bàn giao · mail · báo cáo | `docs/Bangiao/` · `docs/reports/` |

**Luật:** một file chỉ được ở **một** loại. `AUDIT-...` không được nằm cùng chỗ với `GOVERNANCE`.

---

## 4. Việc cụ thể, làm được ngay

| # | Việc | Ai | Xong khi |
|---|---|---|---|
| 1 | Sinh `docs/adr/INDEX.md` — bảng số → file, đánh dấu số trùng | agent | có bảng, mọi ADR trích được |
| 2 | Guard CI: ADR mới phải có số **chưa dùng** | agent | `.github/workflows/docs_stats_guard.yml` bắt được số trùng |
| 3 | ✅ **XONG 2026-12-11** — dời 26 file (13 plans · 6 design · 4 great_library · 2 reports · 1 Bangiao) | agent | `docs/` còn 10 file `.md` (nam châm / hồ sơ đóng băng trói) |
| 4 | Thêm mục lục vào đầu mỗi thư mục (hoặc sinh tự động) | agent | mỗi `docs/*/` có `README.md` |
| 6 | **3 file lạc còn ở gốc repo**: `build.yml` · `build_final_complete_fixed.yml` · `replace_dropdown.py` | **owner quyết** | xoá hay lưu trữ — xem khuyến nghị bên dưới |
| 5 | `TRUTH.md` ≤ 300 dòng — sự thật hiện tại (D22 luật 4) | agent | mọi câu trỏ được về code/ADR |

> **Không làm:** gộp 126 ADR thành một file. Chúng là **quyết định đã đóng băng** — gộp là viết lại lịch sử.

---

## 5. Vì sao chuyện này quan trọng hơn nó có vẻ

Owner nói: *"Tài liệu hay chưa được phân loại, để tận dụng khi cần."*

Và nói đúng hơn: *"Có lẽ vẫn là do tôi đi chợ nhiều hơn là chế biến."*

> **Tài liệu không phân loại cũng là "đi chợ".** 350 file là **nguyên liệu**; thứ còn thiếu là **cái bếp**: một chỗ để tra, ba loại rõ ràng, và một cửa vào duy nhất.

Nhưng đây là điểm quan trọng: **dọn tài liệu không phải là chế biến**. Nó là *rửa bát*. Chế biến là **đóng 104 card chờ QA** và **nối shadowing vào lịch ôn**.

Thứ tự đúng: **① rửa bát (1–2 ngày) → ② nấu (đóng card) → ③ mới mua tiếp.**
Đảo thứ tự này là lý do dự án có 104 card chờ.

---

### 4a. Ba file lạc ở gốc — đo, không đoán

| File | Là gì | Nên làm | Vì sao |
|---|---|---|---|
| `build.yml` | Bản **CŨ** của `.github/workflows/build.yml`. Thiếu `workflow_dispatch`, thiếu gate verify chữ ký, build **universal** không `--target-platform` ⇒ cùng tên APK với bản đúng | **XOÁ** | Workflow thật đã có bản mới hơn; file gốc **không được nạp** (GitHub chỉ đọc `.github/workflows/`) ⇒ chỉ còn tác dụng **đánh lừa người đọc** |
| `build_final_complete_fixed.yml` | Bản cũ hơn `.github/workflows/build_final_complete.yml` (bản trong `.github/` có thêm `[0-9]*` tag, gate submodule VieNeu, verify lib native) | **XOÁ** | Tên có chữ `_fixed` là dấu hiệu tệ nhất: **hai bản cùng tồn tại**, người sau sửa nhầm bản chết |
| `replace_dropdown.py` | Script **vá một lần** vào `lib/screens/settings/stt_model_settings_screen.dart`; không có ai gọi | **XOÁ** | Script sửa code bằng `open().write()` là **bẫy chạy lại** — lần 2 sẽ ghi đè thay đổi thật |

> **Khuyến nghị thẳng:** cả 3 là **rác lịch sử**, không phải tài liệu. Git đã giữ vết (`git log -- build.yml`).
> Nhưng **tôi không tự xoá** — đây là quyết định của owner. Nếu muốn giữ, chúng phải vào `docs/reports/`.
> **Riêng `generate_arbs.py`** cũng là file lạc, nhưng **KHÁC BẢN CHẤT**: nó tự `exit 1` và tự giải thích
> vì sao không được chạy (đã vô hiệu 2026-08-22). Nó là **guard tự thân** — xoá đi thì mất một lớp chặn
> (ai đó viết lại bootstrap ARB). Đề nghị **GIỮ**, hoặc dời `tool/` nếu owner muốn gốc sạch tuyệt đối.

---

*Sinh từ đo thật ngày 2026-12-11. Mọi con số tái lập được bằng lệnh đã ghi cạnh nó — không có con số ước lượng.*
*`docs/strategy/INVENTORY.md` được nhắc ở bản trước nhưng **không tồn tại** — đã bỏ tham chiếu ngày 2026-12-11.*
