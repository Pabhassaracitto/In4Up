# ADR-0087 — GitHub Issues là CỬA VÀO, KANBAN.md là SỔ CÁI; Linear chỉ còn để đọc

- **Ngày:** 2026-08-21
- **Trạng thái:** accepted (owner chọn phương án C ngày 2026-08-21)
- **Thay thế:** phần "phương án" trong `docs/project/ISSUE-TRACKING-GITHUB-VS-LINEAR.md`
  (2026-11-27) — tài liệu đó **không bị sửa**, chỉ được thay thế bởi ADR này.
- **Liên quan:** `docs/GOVERNANCE.md` §3 (status-only, append-only),
  `docs/project/KANBAN-ACCESS-DECISION.md`, ADR-0088.

## 1. Bối cảnh (số đo, không suy đoán)

Linear workspace `in4up` báo **"usage limit exceeded"** với `create_issue`
**7 lần liên tiếp** từ 2026-12-04 đến 2026-12-05:

| Lần | Việc định tạo | Kết quả |
|---|---|---|
| 1–3 | `REL-1.34.0`, `REL-1.35.0`, `REL-1.36.0` | ❌ limit |
| 4–7 | MASCOT-3SKINS, PLAN-064-WEBREADER, TPI-LEARN-002, BG-IMPORT-CABIN-GLIB-REMEMBER | ❌ limit |

`get_issues` sau mỗi lần đều **rỗng** ⇒ chưa có issue nào được tạo, tức không có
dữ liệu rơi vào trạng thái "nửa vời". Nguyên nhân là **trần gói miễn phí của
Linear: 250 issue chưa archive / workspace, tối đa 2 team** — không phải lỗi
của connector. Workspace hiện có 2 team (`PSRC`, `UIUX`) ⇒ trần đã chạm.

Hệ quả thực tế: **mỗi bản release đều có nguy cơ không ghi được dấu vết ở Linear**,
trong khi quy trình release (tag → build 4 nền tảng → publish) vẫn phải chạy.
Một công cụ có quota đặt trên đường găng của release là rủi ro kiến trúc.

## 2. Đo lại quyền của agent trên GitHub (2026-08-21)

Tài liệu `ISSUE-TRACKING-GITHUB-VS-LINEAR.md` loại GitHub Issues vì lý do
**agent không cập nhật được issue** (403 với sửa/comment/label/đóng). Lý do đó
**không còn đúng**. Đo lại bằng chính token của phiên agent:

| Phép thử | 2026-11-27 (tài liệu cũ) | **2026-08-21 (đo lại)** |
|---|---|---|
| Tạo issue | ✅ | ✅ |
| **Sửa issue** (`PATCH` title/state) | ❌ 403 | ✅ **được** |
| **Comment** | ❌ 403 | ✅ **được** |
| **Gắn/gỡ label** | ❌ 403 | ✅ **được** |
| Tạo/xoá label | ✅ | ✅ |
| Đóng issue | ❌ 403 | ✅ **được** (xem §6) |

GitHub App `arena-ai-coding-agent` khai báo: `issues: write`,
`pull_requests: write`, `contents: write`, `actions: write`, `workflows: write`.

Repo: Issues **bật**, Projects **bật**, public, **0 quota**.

## 3. Quyết định

```
   YÊU CẦU THÔ                    SỔ CÁI (ghi DUY NHẤT)              ĐỌC
   ────────────                   ────────────────────              ────
   GitHub Issue  ──nhận việc──▶   docs/project/KANBAN.md   ──▶  GitHub UI (file)
   (không giới hạn)               (GOVERNANCE §3)               script export
        ▲                              │                        (Notion/Drive 1 chiều)
        └──── `Fixes #n` khi merge ────┘
   Linear  ── CHỈ ĐỌC. Không tạo mới, không cập nhật trạng thái.
```

1. **GitHub Issues = cửa vào.** Mọi yêu cầu mới (audit, bug, tính năng) đi vào
   bằng issue. Không giới hạn số lượng, cùng chỗ với code/PR/release.
2. **`docs/project/KANBAN.md` = sổ cái duy nhất về trạng thái.** Khi agent nhận
   việc, nó tạo/cập nhật **card KANBAN** và ghi `GitHub #<n>` vào card. Trạng
   thái sống ở KANBAN, không sống ở issue.
3. **Đóng issue bằng `Fixes #<n>`** trong commit/PR khi card đã `done` — vừa
   đóng issue vừa để lại dấu vết trong lịch sử git. Không đóng bằng tay nếu
   `Fixes` được.
4. **Linear: chỉ đọc.** Không gọi `create_issue`/`update_issue` trong quy trình
   thường nữa. Dữ liệu cũ giữ nguyên làm lịch sử; khi connector hoạt động lại,
   Linear chỉ còn là **bản xuất một chiều** của KANBAN.
5. **Không thêm nguồn thứ ba.** Nguyên tắc trong `KANBAN-ACCESS-DECISION.md`
   §3 vẫn nguyên giá trị: một chỗ ghi (KANBAN), nhiều cửa đọc (GitHub UI, issue,
   script export). GitHub Issues **không** được ghi trạng thái song song.

## 4. Quy ước (đã hiện thực trong repo)

**Nhãn** (`.github/ISSUE_TEMPLATE`, đo bằng `gh label list`):

| Nhãn | Nghĩa |
|---|---|
| `prio:P0` · `prio:P1` · `prio:P2` · `prio:P3` | mức ưu tiên (thay `P0..P3` của Linear) |
| `area:read` · `area:pdf` · `area:tts` · `area:dict` · `area:glib` · `area:i18n` · `area:ui` · `area:ci` · `area:release` | vùng tính năng |
| `needs-device` | chưa nghiệm thu trên máy thật |
| `needs-review` | chờ owner duyệt |
| `agent-handoff` | giao cho agent Arena |

**Tiêu đề:** `[MÃ-CARD] (P?) mô tả ngắn` — giữ thói quen cũ để grep được cả hai phía.

**Thân issue:** triệu chứng → kỳ vọng → nơi đọc code → **nghiệm thu** (điều kiện
đóng). Thiếu mục nghiệm thu thì không nhận việc.

**Card KANBAN tương ứng:** bắt buộc có dòng `GitHub #<n>` trong `Bằng chứng`
hoặc `Lịch sử`, để hai phía bấm được sang nhau.

## 5. Hệ quả

**Được:**
- Không còn quota trên đường găng của release.
- `Fixes #n` nối issue ↔ commit ↔ card, không cần đồng bộ tay hai chiều.
- Tìm kiếm/label/board/milestone có sẵn, miễn phí, kể cả trên mobile.

**Mất / phải chấp nhận:**
- GitHub Issues **không** có board kéo–thả đọc từ file ⇒ bù bằng
  **mục lục trạng thái tự sinh** ở đầu `KANBAN.md` (ADR-0088) thay vì một board
  thứ hai phải cập nhật tay.
- Issue có thể "trôi" nếu không ai đóng ⇒ luật §3.3 + `needs-device`/`needs-review`
  để lọc.

## 6. Việc còn treo của lần đo này

- 3 issue probe `#209`, `#210`, `#211` (2026-11-27) tạo để thử quyền, chưa đóng
  được vì lúc đó thiếu `issues: write` ⇒ **đóng được rồi**, xử lý ngay khi triển
  khai ADR này.
- 8 issue `#212`–`#219` (audit v1.30.1) **đã có card KANBAN** `AUDIT-1.30.1-*`
  ở trạng thái `✅ done (chờ nghiệm thu máy)` ⇒ đóng bằng `Fixes` hoặc bằng tay
  kèm link card; **không** tạo card trùng.

## 7. Phương án bị loại

| Phương án | Vì sao loại |
|---|---|
| **A. Ở lại Linear, archive bớt issue** | Archive chỉ dời trần, không bỏ. Trần sẽ chạm lại; release vẫn phụ thuộc connector có quota. |
| **B. Chuyển hẳn sang GitHub Issues, bỏ KANBAN** | `KANBAN.md` là 11.418 dòng lịch sử + 66 file link tới nó + `GOVERNANCE` §3 + PR template buộc khai card. Bỏ = mất lịch sử, không phải "chuyển". |
| **Notion** | Hai chiều ⇒ lệch dữ liệu; connector đang tắt; không nằm cạnh code. Chỉ dùng làm bản xuất. |
| **Drive** | Không diff/lịch sử theo dòng, không link tới PR. |
| **Vercel** | Host web, không phải tracker. Repo đã có `gh-pages`. |
| **Jira / Trello / ClickUp** | Thêm quota + thêm nguồn thứ ba; không giải quyết vấn đề gốc (một chỗ ghi). |
