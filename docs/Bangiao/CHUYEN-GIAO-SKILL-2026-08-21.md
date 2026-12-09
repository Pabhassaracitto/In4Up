# Chuyển giao cho dự án khác — tận dụng lại, không viết lại

Xuất phát từ trao đổi In4Up ↔ MicroView ngày 2026-08-21. Mục tiêu: hai dự án
**hiểu nhau đủ để không làm lại** thứ bên kia đã làm.

## 1. Nguyên tắc chia skill: chung phần LUẬT, riêng phần ĐẤT

| Loại | Thuộc về | Vì sao | Ví dụ |
|---|---|---|---|
| **Skill chung** (portable) | không dự án nào sở hữu | chỉ nói về *quan hệ giữa người–agent–CI*, không phụ thuộc ngôn ngữ/framework | khớp lệnh, cổng máy, nghiệm thu, dọn nhánh, debug CI đỏ |
| **Skill riêng** (repo-local) | từng dự án | gắn với token, màn hình, model, quy ước file cụ thể | design-tokens, ui-ux, i18n chuỗi UI, engine TTS |

**Phép thử để biết một skill có port được:** xoá hết tên riêng của dự án đi, skill
còn đọc hiểu được không? Còn → chung. Không còn → riêng, đừng cố chia sẻ.

Đừng chia sẻ bằng cách copy file — copy sẽ trôi. Chia sẻ bằng **giao kèo**: mỗi
bên giữ bản của mình, nhưng **cùng tên skill + cùng frontmatter + cùng số hiệu
phép kiểm**, để khi đọc bản của nhau là hiểu ngay.

## 2. Giao kèo kỹ thuật tối thiểu (đủ để không phải hỏi lại)

**a) Frontmatter skill** — dùng đúng các khoá này, thêm gì thì thêm ở dưới:

```yaml
---
name: <kebab-case, KHÔNG đổi giữa các dự án>
version: <semver>
language: vi
maturity: draft | proven-in-battle
description: >   # 1 đoạn: làm gì + DÙNG KHI NÀO
use_when: [...]        # dấu hiệu nhận biết — quan trọng hơn mô tả
do_not_use_when: [...] # chống lạm dụng; thiếu mục này là skill bị dùng sai
origin: <dự án + ngày + bằng chứng đã trả giá>
---
```

`maturity: proven-in-battle` chỉ được ghi khi skill đã **thực sự cứu một lần**.
Đây là thứ để bên kia biết nên tin phần nào.

**b) Mã việc** — `<VÙNG>-<SỐ>-<VIỆC>`, giống hệt từng ký tự ở 4 nơi: tiêu đề
prompt · subject commit đầu · cột đầu bảng tiến độ · card trạng thái.

**c) Trạng thái** — dùng đúng 5 ký hiệu, ngữ nghĩa cố định:

| Ký hiệu | Nghĩa | Agent mới được làm gì |
|---|---|---|
| 🟡 | mới nhận, chưa có commit | KHÔNG nhận |
| ⏳ | đang làm | KHÔNG nhận |
| 🚫 | chờ owner quyết | KHÔNG nhận |
| ✅ | xong, đã push | đừng làm lại |
| 😴 | im > 24 h hoặc > 2 lượt | **được nhận lại** + ghi `⚠️ nhận lại từ <nhánh>` |

**d) Cổng máy** — cùng số hiệu phép kiểm để bên kia đối chiếu được:

| # | Phép | Mức |
|---|---|---|
| 1 | Mã trùng | ĐỎ |
| 2 | Mã mồ côi | VÀNG |
| 3 | Prompt lệch khai báo | ĐỎ |
| 4 | Thiếu câu xưng danh | ĐỎ |
| 5 | Mã sai dạng vùng | ĐỎ |
| 6 | Nhánh khai ≠ nhánh CI thật (`GITHUB_HEAD_REF`) | ĐỎ |

Bên nào thêm phép **7, 8…** thì báo bên kia để giữ dãy số không lệch nghĩa.

## 3. Cái In4Up đưa — dùng được ngay, không cần hỏi

| Thứ | Đường dẫn trong repo In4Up | Ghi chú |
|---|---|---|
| Skill vận hành đa agent | `docs/skills/multi-agent-gate-protocol/SKILL.md` | **portable**, đọc là áp được |
| Skill debug CI đỏ khi không có log/SDK | `docs/skills/ci-red-debugging/SKILL.md` | portable, đã trả giá 15+ vòng CI |
| Cổng kiểm mã việc (Python, không phụ thuộc Flutter) | `tool/ma_viec_guard.py` | chạy `--check`, exit 1 khi ĐỎ |
| Cách nối cổng ĐÚNG CHỖ | `.github/workflows/app_analyze.yml` | thêm path kích hoạt + bước sau checkout |
| Luật khớp lệnh đầy đủ | `docs/project/MA-VIEC-KHOP-LENH.md` | gồm mục 6: chỗ nào máy kiểm, chỗ nào chưa |

**Cảnh báo khi port `ma_viec_guard.py`:** nó đọc `docs/project/AGENT-SYNC.md`,
`docs/project/KANBAN.md`, `docs/Bangiao/PROMPT-*.md`. Đổi 3 hằng số đường dẫn
đầu file + `VALID_AREAS` là chạy. Đừng chép nguyên si rồi sửa dần — sẽ lệch.

## 4. Cái In4Up muốn học lại

1. **Skill nào bên bạn đã `proven-in-battle`** mà không dính Flutter? Đặc biệt:
   quy trình release, xử lý migration dữ liệu, kiểm chi phí API.
2. **Cách bạn giữ 2 bản README/2 ngôn ngữ không lệch số liệu** — bên tôi phải
   viết cổng riêng (`refresh_readme_stats.py --check`), nếu bên bạn có cách nhẹ
   hơn thì đáng đổi.
3. **Notion làm nơi owner đọc:** bên tôi đang chụp bản sang Drive. Nếu bên bạn
   dùng Notion, xin cấu trúc trang + cách giữ nó không trôi so với Git.

## 5. Nhịp trao đổi — để không phải hỏi lại từ đầu

- Mỗi bên giữ **một file `CHUYEN-GIAO.md`** trong repo mình, ghi: skill đã share,
  version, và phần "muốn học lại".
- Khi một bên đổi **luật** (không phải đổi code), ghi một dòng vào file đó kèm
  ngày — bên kia đọc là biết, không cần họp.
- **Không copy skill của nhau vào repo mình.** Trỏ tới nguồn + ghi version. Copy
  là cách chắc chắn nhất để hai bên lệch nhau mà không ai biết.
