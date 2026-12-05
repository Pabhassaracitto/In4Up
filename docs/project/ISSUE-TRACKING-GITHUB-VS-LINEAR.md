# ISSUE-TRACKING — GitHub Issues thay Linear (đã đo lại 2026-08-21)

- **Ngày đo đầu:** 2026-11-27 · **Đo lại:** 2026-08-21 · repo `Pabhassaracitto/In4Up`
- **Bối cảnh:** Linear báo giới hạn thêm issue (plan/quota) ⇒ owner hỏi có chuyển
  sang quản lý issue bằng GitHub được không.
- **⚠️ Tài liệu này đã có QUYẾT ĐỊNH thay thế:** `docs/adr/0087-github-issues-cua-vao-kanban-so-cai.md`
  (owner chọn phương án **C** ngày 2026-08-21). Đọc ADR trước, tài liệu này giữ
  lại toàn bộ **số đo gốc** để tra cứu — không sửa số cũ, chỉ thêm mục "Đo lại".

## 0. Đo lại 2026-08-21 — lý do loại GitHub Issues KHÔNG CÒN ĐÚNG

| Phép thử | 2026-11-27 | **2026-08-21** |
|---|---|---|
| Tạo issue | ✅ | ✅ |
| **Sửa issue** (title/state) | ❌ 403 | ✅ **được** |
| **Comment** | ❌ 403 | ✅ **được** |
| **Gắn/gỡ label** | ❌ 403 | ✅ **được** |
| Đóng issue | ❌ 403 | ✅ **được** |
| Tạo/xoá label | ✅ | ✅ |

GitHub App `arena-ai-coding-agent` khai báo `issues: write`, `pull_requests: write`,
`contents: write`, `actions: write`, `workflows: write` ⇒ phiên agent **cập nhật
được** issue. Vì vậy phương án B/C bị loại năm 2026 vì lý do kỹ thuật, nay lý do
đó không còn.

## 1. Đo thực tế 2026-11-27 (giữ nguyên, không sửa)

| Phép thử | Kết quả |
|---|---|
| `repos/…/issues` — cấu hình | Issues **bật**, Projects **bật**, repo public |
| Quyền của phiên agent | `viewerPermission = ADMIN` (thuộc chủ repo) |
| **Tạo issue** | ✅ **được** — đã tạo thử #209/#210/#211 |
| Gắn label khi tạo | tạo được nhưng **label bị bỏ qua** (server trả `labels=[]`) |
| Tạo label riêng | ✅ được (đã thử `probe-tmp`, đã xoá) |
| **Sửa issue (title/state)** | ❌ `403 Resource not accessible by integration` |
| **Comment** | ❌ 403 |
| **Gắn label vào issue đã có** | ❌ 403 |
| **Đóng/xoá issue** | ❌ 403 (cả REST `PATCH` lẫn GraphQL `deleteIssue`) |
| Sửa mô tả repo | ❌ 403 |
| Milestone hiện có | 0 |

**Kết luận của lần đo cũ:** token GitHub của Arena trong phiên đó là token của
một GitHub App **chỉ được cấp quyền tạo issue**. Kết luận này **đã hết hiệu lực
2026-08-21** — xem §0.

## 2. Hiện trạng quản lý việc của repo

Repo **đã có** hệ thống issue trong Git, không phải ngoài:

- `docs/project/KANBAN.md` — **277 dòng** trong bảng tổng quan (đo 2026-08-21:
  ✅ 140 done · 🔨 112 doing · 📋 21 proposed · 🚫 4 blocked) + **mục lục trạng
  thái tự sinh** ở đầu file (ADR-0088).
- `docs/GOVERNANCE.md` §3 — luật status-only / append-only: không xoá dòng,
  đổi trạng thái phải thêm dòng `Lịch sử` theo format cố định.
- `.github/pull_request_template.md` — PR đã buộc khai báo *Card Kanban*, phạm vi,
  agent/branch, base.

Thêm GitHub Issues là **hệ thống thứ ba**. Rủi ro chính không phải kỹ thuật mà là
**hai nguồn sự thật**: một việc tồn tại ở cả Linear/GitHub Issues lẫn KANBAN thì
sớm muộn lệch nhau. ADR-0087 giải quyết bằng cách chỉ cho **KANBAN ghi trạng thái**.

## 3. Ba phương án (giữ nguyên phân tích gốc)

### A. Ở lại Linear, dùng KANBAN khi hết quota
- Linear vẫn **đọc** được bình thường (đã kiểm: 2 team `PSRC`/`UIUX`, project
  `I4U`/`VDP`, đọc được issue + label + state).
- Hết quota ⇒ tạo card trong `KANBAN.md` (agent ghi được, không giới hạn, có
  governance sẵn). Việc vẫn chạy tiếp, không bị chặn.
- Không sinh nguồn thứ hai.

### B. Chuyển hẳn sang GitHub Issues
- Ưu: không quota; PR ↔ issue liên kết tự động (`Fixes #123`); search/label/board
  sẵn; owner đã có toàn quyền.
- Nhược: (1) phải dựng quy ước nhãn mới, migrate 277 card; (2) dễ lệch với KANBAN
  nếu không cắt hẳn Linear.
- Cần làm trước: tạo nhãn, tạo issue template — **đã làm 2026-08-21**.

### C. Lai: GitHub Issues là cửa vào, KANBAN là sổ cái ← **ĐÃ CHỌN**
- Issue = yêu cầu thô từ owner; khi nhận việc, agent tạo card KANBAN và ghi
  `GitHub #<n>` vào card; đóng issue khi card `done` (`Fixes #<n>`).
- Chịu được giới hạn quyền: agent chỉ cần *tạo* card + đọc issue; đóng issue do
  owner hoặc do PR merge (`Fixes #n`).

## 4. Quy ước nếu chọn B/C (đã hiện thực)

Nhãn (thay cho `P1/P2` + `agent-handoff` của Linear) — tạo bằng `gh label create`
ngày 2026-08-21, kiểm bằng `gh label list`:

| Nhãn | Nghĩa |
|---|---|
| `prio:P0` / `prio:P1` / `prio:P2` / `prio:P3` | mức ưu tiên |
| `area:read` · `area:pdf` · `area:tts` · `area:dict` · `area:glib` · `area:i18n` · `area:ui` · `area:ci` · `area:release` | vùng tính năng |
| `needs-device` | chưa nghiệm thu trên máy thật |
| `agent-handoff` | giao cho agent |
| `needs-review` | chờ owner duyệt |

Template: `.github/ISSUE_TEMPLATE/card-viec.yml`, `loi-bug.yml`, `config.yml`
(blank issue bị tắt ⇒ mọi yêu cầu đi qua template có mục **Nghiệm thu** bắt buộc).

Tiêu đề giữ đúng thói quen hiện tại: `[MÃ-CARD] (P?) mô tả ngắn`.
Thân issue: triệu chứng → kỳ vọng → nơi đọc code → nghiệm thu (giống card Linear).

## 5. Việc còn treo do lần đo 2026-11-27

3 issue thử được tạo để đo quyền (nay đã đóng được):

- #209 `[probe] kiểm quyền tạo issue — sẽ đóng ngay`
- #210 `[probe-2] test khả năng`
- #211 `[probe-3] với label`

8 issue `#212`–`#219` (audit v1.30.1) **đã có card KANBAN** `AUDIT-1.30.1-*`
trạng thái ✅ done (chờ nghiệm thu máy) ⇒ đóng kèm link card, **không tạo card trùng**.
