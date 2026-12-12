# `docs/prompts/` — lệnh giao việc cho agent

> **Tạo:** 2026-12-11 · đây là nơi **tất cả** prompt giao việc sống.
> **Trước 2026-12-11:** 32 file `PROMPT_*.md` nằm **ở gốc repo**, lẫn với `README.md`, `pubspec.yaml`, `lib/`.

---

## 1. Hai quy ước tên — và vì sao phải phân biệt

| Tên | Là gì | Guard kiểm? | Sống ở |
|---|---|---|---|
| **`PROMPT-<mã>-<ngày>.md`** (gạch ngang) | **LỆNH ĐANG CHẠY** — mỗi khối `# <MÃ> — …` có `**Mã việc:**`, agent phải xưng danh | ✅ `tool/ma_viec_guard.py` | `docs/Bangiao/` |
| **`PROMPT_AGENT_<việc>.md`** (gạch dưới) | **BẢN GIAO VIỆC CŨ** — tài liệu mô tả một việc đã/đang làm | ❌ không | **`docs/prompts/`** |

> **Vì sao tách:** guard quét `docs/Bangiao/PROMPT-*.md` và **bắt mỗi khối phải có `**Mã việc:**`**. 32 prompt cũ **không có** dòng đó — nếu để lẫn vào `docs/Bangiao/` thì CI đỏ ngay. Hai loại **khác bản chất**, nên **khác thư mục**.

---

## 2. Trong thư mục này có gì

### Nhóm A — `PROMPT_AGENT_*` (25) · bản giao việc cho agent

Mỗi file mô tả **một** việc: bối cảnh · luật phiên · việc phải làm · cách nghiệm thu.
**Không phải lệnh đang chạy** — muốn giao lại thì phải viết `PROMPT-<mã>-<ngày>.md` trong `docs/Bangiao/`.

### Nhóm B — `PROMPT_COUNCIL_*` (6) · prompt cho hội đồng AI

Dùng để **hỏi nhiều model cùng lúc** về một quyết định lớn (linh vật, mindmap, đánh giá từ vựng).
**Không giao việc** — chúng tạo *ý kiến*, không tạo *commit*.

### Nhóm C — `PROMPT_DEV_*` (1) · bàn giao giữa các nhánh dev

### Nhóm D — 3 tài liệu khác (ngoài prompt)

| File | Là gì |
|---|---|
| `AUDIT_MAT_MERGE_DEV.md` | Audit merge mắt |
| `SPEC_VOCAB_MASTERY_v4.md` | Đặc tả phiên bản 4 đánh giá từ vựng |
| `SO_TAY_CHU.md` | "Sổ tay chữ" — ghi chú tay |

---

## 3. Cái nào còn sống? (đo 2026-12-11)

Đối chiếu tên file với mã việc trong `KANBAN.md`:

| | Số | Nghĩa |
|---|---|---|
| **CÒN SỐNG** — mã việc đang `⏳ waiting` / `🔨 doing` | **10** | đọc được, còn giá trị |
| **ĐÃ CHẾT** — mã việc `✅ done` | **3** | giữ làm lịch sử, không đọc |
| **KHÔNG RÕ MÃ** | **19** | file cũ hơn quy ước mã việc — khó đối chiếu |

> **Không xoá file nào.** Chúng là **vết** (loại thứ ba trong `docs/tai-lieu/BAN-DO.md`), không phải **sự thật**.

---

## 4. Luật dùng thư mục này

| Làm | Không làm |
|---|---|
| Đặt prompt mới ở đây nếu là **tài liệu bàn giao** | Đặt ở gốc repo |
| Đặt `PROMPT-<mã>-<ngày>.md` ở `docs/Bangiao/` nếu là **lệnh đang chạy** | Trộn hai loại vào một thư mục |
| Trích bằng **đường dẫn đầy đủ** `docs/prompts/PROMPT_X.md` | Trích trần `PROMPT_X.md` (sẽ hỏng khi file đổi chỗ — **đã xảy ra 11 lần** khi dời) |
| Giữ file cũ làm lịch sử | Xoá vì "đã xong" |

---

## 5. Đã sửa gì khi dời (2026-12-11)

| | |
|---|---|
| File dời | **35** (32 `PROMPT_*` + 3 tài liệu) · thư mục có **36** file (thêm `README.md` này) |
| Gốc repo còn | **3** file `.md`: `README.md` · `README.vi.md` · `AGENTS.md` |
| File được sửa tham chiếu | **11** (ADR-0008, ADR-0010, ADR-0099, GOVERNANCE, PLAN-047/054/062/064, KANBAN, 1 plan khác) |
| Guard chạy lại | ✅ `tool/ma_viec_guard.py` vẫn xanh (8 mã prompt, 0 lỗi đỏ) |

> **Bài học:** dời **một thư mục** thì phải sửa **mọi chỗ trích**. Nếu chỉ đổi 1 file thì dễ; 35 file là **11 chỗ** phải vá. Đây là lý do luật "trích bằng đường dẫn đầy đủ" ở §4.

---

*Liên quan: `docs/tai-lieu/BAN-DO.md` (bản đồ tài liệu) · `docs/GOVERNANCE.md §3b` · ADR-0102 D25.*
