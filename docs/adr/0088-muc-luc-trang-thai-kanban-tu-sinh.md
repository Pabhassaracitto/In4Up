# ADR-0088 — Mục lục trạng thái tự sinh ở đầu KANBAN.md (thay cho board kéo–thả)

- **Ngày:** 2026-08-21
- **Trạng thái:** accepted
- **Liên quan:** ADR-0087 (GitHub Issues là cửa vào), `docs/GOVERNANCE.md` §3,
  `docs/project/KANBAN-ACCESS-DECISION.md` §4 (việc 1 + 3)
- **Hiện thực:** `tool/kanban_index.py` + bước `--check` trong
  `.github/workflows/docs_stats_guard.yml`

## 1. Vấn đề

`docs/project/KANBAN.md` là **nguồn sự thật duy nhất** về trạng thái, nhưng nó là
file ~11.400 dòng. Đo ngày 2026-08-21:

| Số đo | Giá trị |
|---|---|
| Dòng của file | **11.418** |
| Dòng trong bảng `## Tổng quan` | **277** |
| Trong đó: done / doing / proposed / blocked | **140 / 112 / 21 / 4** |

Hệ quả: mở file ra **không thấy ngay việc đang chạy**. Người đọc phải `Ctrl+F`
hoặc tự đếm emoji. Đây chính là điểm yếu mà `KANBAN-ACCESS-DECISION.md` §1 đã
chỉ ra ("vấn đề thật nằm ở chỗ khác, không phải ở công cụ") và §4 đã đề xuất
sửa — nhưng **chưa làm**.

## 2. Quyết định

Sinh **mục lục trạng thái** ngay trên bảng `## Tổng quan` bằng script, có cổng CI:

1. `tool/kanban_index.py` đọc đúng bảng `## Tổng quan` (cùng phép đếm emoji với
   `tool/refresh_readme_stats.py` ⇒ **số trong README và số trong mục lục không
   thể lệch nhau**), chia 4 nhóm: 🔨 đang làm · ⏳ chờ nghiệm thu máy ·
   📋 đề xuất · 🚫 nghẽn.
2. Khối sinh ra nằm giữa hai marker
   `<!-- kanban-index:begin … -->` / `<!-- kanban-index:end -->`, ghi rõ
   **"ĐỪNG SỬA TAY"**. Chạy lại script là ghi đè — không có đường lệch tay.
3. `python3 tool/kanban_index.py --check` chạy trong CI (`docs_stats_guard.yml`)
   ⇒ ai sửa bảng tổng quan mà quên sinh lại mục lục thì **build đỏ**.

## 3. Vì sao không dùng GitHub Projects (board kéo–thả)

| | Projects board | Mục lục tự sinh |
|---|---|---|
| Nguồn dữ liệu | **thủ công**, kéo–thả từng thẻ | chính `KANBAN.md` |
| Khớp với `GOVERNANCE` §3 | không (Projects không có luật append-only) | có |
| Lệch khi có 2 agent | **có** (2 nơi ghi) | không (1 nơi ghi + sinh lại) |
| Diff được trong git | không | có |

Thêm board = thêm nguồn ghi thứ ba ⇒ đúng thứ `KANBAN-ACCESS-DECISION.md` §3
cấm. Mục lục tự sinh giữ nguyên tắc "một chỗ ghi".

## 4. Hệ quả

- Mở `KANBAN.md` là thấy ngay **112 việc đang làm + 21 đề xuất + 4 nghẽn** kèm ID.
- Nhóm ⏳ **chờ nghiệm thu máy** được tách riêng: đây là nhóm dễ bị bỏ quên nhất
  (mọi release 1.34.0 → 1.36.0 đều nằm trong tình trạng "code xong, chưa ai bấm
  thử trên máy thật"). Tách nhóm = nhìn thấy nợ nghiệm thu.
- Chi phí: một script ~150 dòng, một bước CI 5 giây, không dependency mới.
