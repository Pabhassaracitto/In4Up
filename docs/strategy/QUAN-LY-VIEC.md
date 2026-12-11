# Quản lý công việc — chọn cái nào, và vì sao **không** cần thêm công cụ

> **Ngày:** 2026-12-11 · **Trạng thái:** đề xuất (dựa trên ADR-0087 đã chốt 2026-08-21)
> **Câu hỏi của owner:** *"Trước check bên Linear rất tiện, nhưng nay nó hết cho mở thêm issue, nên đang xem quản lý qua Notion (kết nối Arena AI) hay GitHub."*

---

## 0. Trả lời ngắn

**Đã quyết rồi — từ 2026-08-21, trong ADR-0087.** Và điều đó đúng, không cần đổi:

> **GitHub Issues là CỬA VÀO. `KANBAN.md` là SỔ CÁI.**

| Câu hỏi | Trả lời |
|---|---|
| Linear? | **Chết vì quota** (250 issue/workspace, đã chạm trần 7 lần liên tiếp 2026-12-04→05). Chỉ còn để **đọc lịch sử** |
| Notion? | **Không nên làm sổ cái.** Sẽ thành **bản sao thứ ba** của cùng một sự thật |
| GitHub Issues? | **Đúng** — và agent **đã có toàn quyền**: tạo/sửa/comment/label/đóng |

---

## 1. Số đo hôm nay (2026-12-11)

| Kiểm tra | Kết quả |
|---|---|
| Token agent trên GitHub | ✅ **Pabhassaracitto**, quyền đầy đủ |
| Issues bật trên repo | ✅ `hasIssuesEnabled: true` |
| Issue đang mở | **1** (`#354`) |
| Issue đã đóng | **11** |
| Link Linear còn sót trong KANBAN | **0** — ✅ đã dọn 2026-12-11 (trước: 52) |
| …vì sao chúng chết | Linear **đổi team key `IN4` → `PSRC`, số giữ nguyên** ⇒ 42 link `IN4-*` trỏ vào key không còn. 10 link `PSRC-*` còn sống nhưng thiếu slug. **Đo được:** `IN4-17` → `PSRC-17`, `IN4-78` → `PSRC-78`, `IN4-109` → `PSRC-109` (đọc qua API, khớp 100% số) |
| Link Linear còn trong repo | **4** — 2 là **mẫu cú pháp** `PSRC-<số>` · 1 link **project** `i4u` · 1 trong **ADR-0033** (append-only, không sửa) |

> **Đã thay bằng gì:** mỗi link markdown của issue → **mã việc trong backtick** (ví dụ `IN4-78`). **Không đoán URL mới** — viết lại URL là bịa
> một địa chỉ chưa kiểm. Mã việc là *sự thật*, tra được bằng `grep 'IN4-78'` trong KANBAN.
>
> **Nghĩa là:** cơ chế đã chạy, nhưng **rất ít dùng**. 322 card KANBAN đối lại **1** issue mở.

---

## 2. Vì sao Notion không nên làm sổ cái — dù nó tiện

Notion tiện để **đọc** và **trình bày**. Nhưng nếu đặt nó làm sổ cái:

| Vấn đề | Hệ quả |
|---|---|
| Sự thật nằm ở **2 nơi** (Notion + KANBAN.md) | Chúng sẽ lệch. Đây **đúng là bệnh** đang có với Linear |
| **Không nằm trong git** | Không có lịch sử commit, không `git blame`, không review được thay đổi trạng thái |
| **Không có cổng CI** | `kanban_index.py --check` và `refresh_readme_stats.py --check` chỉ đọc được file trong repo |
| Agent đọc được KANBAN.md bằng `grep` trong 0,1 giây | Notion phải qua connector, chậm hơn, và **có thể mất kết nối** |

> **Nguyên tắc (ADR-0087):** một sự thật, một chỗ. Notion **được** dùng để *xem*, không được dùng để *là*.

---

## 3. Ba tầng — mỗi tầng một công cụ, đừng trộn

```
┌──────────────────────────────────────────────────────────┐
│  TẦNG 1 — CỬA VÀO:  GitHub Issues                        │
│  Nơi THẢ một ý / một lỗi / một yêu cầu, từ điện thoại    │
│  Nhẹ, nhanh, có số #, có thể đóng                         │
└───────────────────────┬──────────────────────────────────┘
                        │  agent biến issue → card KANBAN
                        ▼
┌──────────────────────────────────────────────────────────┐
│  TẦNG 2 — SỔ CÁI:  docs/project/KANBAN.md                │
│  Sự thật duy nhất về trạng thái: 15 xây · 104 chờ QA     │
│  Nằm trong git · có cổng CI · append-only                │
└───────────────────────┬──────────────────────────────────┘
                        │  tool/kanban_index.py sinh mục lục
                        ▼
┌──────────────────────────────────────────────────────────┐
│  TẦNG 3 — ĐỌC:  README · trang preview · Notion (tuỳ)    │
│  Chỉ để NHÌN. Không sửa ở đây. Không ai ghi ở đây.       │
└──────────────────────────────────────────────────────────┘
```

**Luật:** nếu bạn sửa trạng thái ở **tầng 3**, nó sẽ bị tầng 2 ghi đè ở lần chạy cổng sau. Đó là **cách hoạt động đúng**, không phải lỗi.

---

## 4. Việc cụ thể để cái này chạy thật

| # | Việc | Ai | Vì sao |
|---|---|---|---|
| 1 | **Xử 52 link Linear chết** (41 issue) — thay bằng `GitHub #n` nếu có, hoặc bỏ link giữ mã `IN4-nn` | agent | Link chết làm tài liệu mất tin cậy |
| 2 | **Mẫu issue** (`.github/ISSUE_TEMPLATE/`) có sẵn: *loại* · *tab nào* · *cách nghiệm thu* | agent | Thả ý nhanh từ điện thoại, không phải viết văn |
| 3 | **Agent quét issue mở mỗi phiên** → nếu là việc thật thì tạo card KANBAN, gắn `GitHub #n` | agent | Nối hai chiều, không phải nhớ |
| 4 | **Đóng issue khi card `✅ done`** | agent | Không để issue mồ côi |
| 5 | Notion (nếu muốn): **chỉ đồng bộ một chiều** KANBAN → Notion, để đọc trên điện thoại | owner duyệt | Không ghi ngược |

> **Một điều quan trọng:** bạn **không cần** một công cụ mới. Cần **dùng cái đã có** — và hiện **1 issue mở** trên 319 card là dấu hiệu cửa vào đang bị bỏ không, không phải thiếu công cụ.

---

## 5. Vì sao chuyện này khớp với việc bạn vừa nói

> *"Có lẽ vẫn là do tôi đi chợ nhiều hơn là chế biến."*

Chọn công cụ mới **cũng là đi chợ**. Ba công cụ (Linear → Notion → GitHub) cho cùng một việc là **ba cái chợ**, và mỗi lần đổi chợ là một lần **mất dấu**.

Việc đúng không phải chọn chợ, mà là **dùng một cái cửa thật rẻ**: mở GitHub trên điện thoại, bấm **New issue**, gõ một dòng, gửi. Agent làm phần còn lại.

> **Đo được:** nếu cửa vào rẻ, số issue mở sẽ tăng từ 1 lên 5–10 trong hai tuần. Nếu không tăng, thì vấn đề không phải công cụ — mà là **chưa có gì cần thả vào**.

---

## 6. Nếu vẫn muốn Notion

Được, nhưng theo đúng **một** cách:

| Làm | Không làm |
|---|---|
| Đồng bộ **một chiều** KANBAN.md → Notion, mỗi ngày | Sửa trạng thái trong Notion |
| Dùng để **đọc trên điện thoại** | Dùng làm nguồn cho agent |
| Trang "tuần này" cho owner xem | Tạo card mới trong Notion |

Script đề xuất: `tool/kanban_to_notion.py` — đọc bảng `## Tổng quan`, đẩy sang Notion, **chỉ đọc**. Không có chiều ngược lại, nên **không thể lệch**.

---

*Nguồn: ADR-0087 (chốt 2026-08-21) · đo lại 2026-12-11: **1** issue mở / **11** đóng · **52 → 0** link Linear chết trong KANBAN · token agent đủ quyền. Tái lập: `gh issue list --state open` · `grep -c 'https://linear.app' docs/project/KANBAN.md` (nay = **0**).*
*Vì sao chết: **team key đổi `IN4` → `PSRC`**, số giữ nguyên — đo 2026-12-11 bằng `get_issue("IN4-17")` trả về `PSRC-17`.*
