# agent-kit — bộ cổng dùng chung cho dự án nhiều agent

Bộ này là **bản sao dùng chung** của các cổng đang chạy thật trong In4Up. Dự án khác
**không cần fork** In4Up: chỉ `git sparse-checkout` đúng thư mục này.

Thư mục này **không phải** một gói Dart, không nằm trong `packages/`, không ảnh hưởng
build app. Nó chỉ là công cụ dòng lệnh + tài liệu.

## Vì sao có

In4Up chạy nhiều agent song song trên **một** nhánh cổng. Ba thứ đã thực sự cứu dự án
khỏi hỏng âm thầm:

1. **Mã việc khớp lệnh** — mỗi việc có MỘT mã (`VÙNG-SỐ-VIỆC`, ví dụ
   `READ-COLOR-004`), xuất hiện ở 4 nơi: prompt bàn giao, `AGENT-SYNC.md`, `KANBAN.md`,
   tiền tố commit. Lệch một nơi là cổng đỏ.
2. **Dọn nhánh** — nhánh con đã hấp thụ vào nhánh cổng thì phải xoá, nhưng chỉ xoá khi
   đủ điều kiện. Xoá sai là mất việc.
3. **Cổng phải chứng minh nó ĐỎ ĐƯỢC** — một `grep` chép vào tài liệu không phải cổng.
   Bộ này có `test_ma_viec_guard.py` bắn các ca phá thật vào cổng; cổng không đỏ với ca
   phá nghĩa là cổng đang mù.

## Nội dung

| Tệp | Việc |
|---|---|
| `ma_viec_guard.py` | Cổng CI: kiểm mã việc khớp giữa prompt ⇄ `AGENT-SYNC` ⇄ `KANBAN` ⇄ commit. `--check` để CI dùng (exit 1 khi sai), không cờ thì in bảng tổng hợp và luôn exit 0. |
| `test_ma_viec_guard.py` | Tự kiểm cổng: **24 ca phá** (16 ca repo + 8 ca danh tính PR). Phải chạy **trước** cổng trong CI. |
| `don_nhanh.py` | Liệt kê (mặc định, an toàn) / xoá (`--xoa`) nhánh con đã hấp thụ. |
| `hop_thu.py` | Hộp thư đa agent: kiểm một THƯ cấp việc trước khi giao, đánh dấu nhận, xuất thẻ dán Notion. Chặn hai agent nhận trùng một việc. |
| `test_hop_thu.py` | Tự kiểm hộp thư: **19 ca phá**. |
| `nam_cham_guard.py` | Chặn agent con sửa file nam châm (README, KANBAN, workflow, **và chính các cổng**). |
| `nam_cham.txt` | Danh sách nam châm: `CAM` = cấm sửa, `THEM` = chỉ được thêm dòng. |
| `test_nam_cham_guard.py` | Tự kiểm cổng nam châm: **11 ca phá**. |
| `readme_stats_fix.py` | Cổng TỰ CẬP NHẬT số liệu README sau khi land — để agent không bao giờ phải sửa README. |
| `test_readme_stats_fix.py` | Tự kiểm cổng cập nhật số liệu: **5 ca**. |
| `skills/SKILL.md` | Giao thức cổng nhiều agent: 4 cổng, cách nghiệm thu, cách gỡ khi kẹt. |
| `workflows/pr_identity.yml` | Kiểm danh tính PR (xem mục dưới). Bản chạy thật của In4Up nằm ở `.github/workflows/pr_identity.yml`. |

## ⚠️ Bản trong thư mục này KHÔNG chạy được tại chỗ — và đó là điều tốt

Đã đo thật (2026-12-10): chạy `python3 tool/agent-kit/ma_viec_guard.py --check` ngay
trong In4Up cho ra

```
Tổng: 0 mã trong prompt · 0 mã ở AGENT-SYNC · 0 lỗi ĐỎ · 2 cảnh báo VÀNG
OK: mã việc khớp lệnh
```

Repo thật có **8 mã**. Bản sao đọc được **0 mã** mà vẫn in **OK**. Nguyên nhân:
`REPO = Path(__file__).resolve().parent.parent` — đặt sâu thêm một cấp thì `REPO` trỏ
sai, cổng không thấy tệp nào, và **im lặng báo xanh**.

Đây chính là kiểu hỏng nguy hiểm nhất của loại cổng này. Nên:

- **Đừng** trỏ CI của bạn vào `tool/agent-kit/`. Luôn copy ra `tool/` của dự án rồi sửa
  `REPO` cho đúng, và trỏ CI vào bản đã sửa.
- Bản trong thư mục này là **khuôn**, không phải bản chạy.
- In4Up tự bảo vệ bằng bước CI "Bản sao agent-kit khớp bản thật" (`diff` 4 tệp): sửa
  bản thật mà quên chép sang kit ⇒ đỏ. Sửa kit mà không sửa bản thật ⇒ cũng đỏ.

## Dùng cho dự án khác

```bash
git clone --filter=blob:none --sparse https://github.com/Pabhassaracitto/In4Up.git
cd In4Up
git sparse-checkout set tool/agent-kit
cp -r tool/agent-kit/{ma_viec_guard.py,test_ma_viec_guard.py,don_nhanh.py} <dự-án>/tool/
cp -r tool/agent-kit/skills /<dự-án>/docs/skills/multi-agent-gate-protocol
```

Cập nhật về sau: `git sparse-checkout` lại + `git pull` — **không** copy tay từng tệp,
không fork.

## Phải sửa gì sau khi copy (bắt buộc)

Bộ này cố ý **không** tự đoán đường dẫn của dự án mới. Sau khi copy, sửa 4 chỗ:

1. `ma_viec_guard.py` dòng ~47: `AGENT_SYNC`, `PROMPT_GLOB`, `KANBAN` trỏ đúng tệp của
   dự án mới.
2. Bảng tiền tố vùng việc (hằng số danh sách vùng) — thay bằng vùng của dự án mới.
   **Đừng để lại vùng của In4Up**: mã việc của In4Up sẽ "hợp lệ" một cách vô nghĩa.
3. `don_nhanh.py --hub` mặc định (`251e`) → nhánh cổng của dự án mới.
4. Tên bước CI "Tự kiểm cổng KHỚP LỆNH (**16** ca phá)" → số ca thật của bạn.

Rồi **chạy `test_ma_viec_guard.py` hai lần**: một lần với mã đúng (phải xanh), một lần
cố tình làm sai một dòng `AGENT-SYNC` (phải đỏ). Xanh ở lần hai nghĩa là cổng mù — dừng
lại, sửa cổng trước khi làm việc thật.

## `pr-identity.yml` — đọc kỹ trước khi bật

Tệp này kiểm rằng thân PR có câu khai `CON NHẬN \`<MÃ>\` — nhánh \`<nhánh>\``.

- Giá trị truyền qua **env** (`PR_BODY`, `PR_HEAD`), **không** nội suy `${{ }}` vào
  chuỗi lệnh — nội suy thẳng là lỗ hổng chèn lệnh qua thân PR.
- Quét **thân của chính PR**, không quét log agent. Nhờ vậy log cũ của agent khác
  không làm PR mới đỏ oan — đây là lỗi đã gặp thật và đã bỏ.
- Cần `ma_viec_guard.py --pr`, **đã có** trong bản này. Dữ liệu đi qua biến môi
  trường `PR_BODY` / `PR_HEAD`, không qua argv.

## `--pr` kiểm đúng 4 thứ

| Kiểu phá | Kết quả |
|---|---|
| Thân PR **không** có câu khai | ĐỎ |
| Khai **quá một** mã (một PR = một việc) | ĐỎ |
| Mã sai dạng / vùng không có trong danh sách | ĐỎ |
| Khai nhánh **khác** nhánh nguồn của PR | ĐỎ |
| `PR_HEAD` trống (chạy tay) | bỏ phép kiểm nhánh, **không đỏ oan** |

Câu khai chấp nhận cả `—`, `–`, `-` và có/không có backtick:
`CON NHẬN \`<MÃ>\` — nhánh \`<nhánh>\``.

## Chưa có (đừng tưởng là có)

- Chưa có cổng nào bắt buộc **nghiệm thu trên máy thật**. CI xanh **không** bằng đã
  xong — xem `skills/SKILL.md`.
- Chưa có cổng chặn **file nam châm** (README, AGENT-SYNC, KANBAN do cổng sở hữu).
  PR #340 của một agent khác đang sửa `README.md` + `app_analyze.yml` mà không cổng
  nào đỏ — muốn chặn thì phải viết thêm.

## Hộp thư đa agent — dùng khi owner không muốn copy-paste chỉ dẫn

Vấn đề: mỗi agent mới phải được dán chỉ dẫn. Owner không muốn làm việc đó.
Giải pháp: chỉ dẫn nằm trong **THƯ**; agent mới đọc thư và tự nhận.

**Nhưng dấu "đã nhận" KHÔNG được nằm trên Notion.** Hai agent mở cùng lúc sẽ nhận
trùng, và Notion thành sổ trạng thái thứ hai. Vì vậy:

| | Ở đâu | Ai đọc |
|---|---|---|
| Nội dung thư | Notion | người + agent, trên điện thoại |
| **Đã nhận hay chưa** | **`KANBAN.md` (thẻ 📋 → 🔨) + `AGENT-SYNC.md`** | **cổng CI** |

Thư cấp việc chỉ cần đúng **một** dòng máy đọc được:

```
> CẤP NHÁNH: `READ-FOCUS-003` → `arena/ab12cd34-in4up`
```

Quy trình 3 bước cho agent nhận việc: `--kiem-thu` (thư phải hết ĐỎ) →
`--nhan <MÃ>` (đọc `KANBAN.md` thật, in ra 3 việc phải làm) → mở nhánh + commit
đầu mang tiền tố mã. Bước 2 in rõ cả dòng `AGENT-SYNC.md` cần chép.

Cổng từ chối cấp việc khi: mã không có trong KANBAN · mã đang 🔨/✅/🚫 · một thư
cấp 2 việc · nhánh còn để mẫu `{session-id}` · mã sai dạng.

## Cổng nam châm — luật chỉ tính khi có cổng đỏ được

Một luật viết trong tài liệu **không phải** luật. Muốn thành luật thì phải có cổng
CI có thể chuyển ĐỎ. `nam_cham_guard.py` + `nam_cham.txt` làm việc đó: mỗi dòng
trong `nam_cham.txt` là một luật thật.

```
CAM|README.md|chứa số liệu đo — chỉ cổng ghi sau khi đo lại
THEM|docs/project/AGENT-SYNC.md|chỉ THÊM dòng của mình; xoá dòng người khác là cướp việc
```

**Dòng quan trọng nhất:** `CAM|tool/*.py` — chính các cổng cũng là nam châm. Nếu
không có dòng đó, agent chỉ cần sửa cổng cho luôn `exit 0` là mọi luật thành đồ
trang trí.

**Nhưng như thế vẫn chưa đủ.** CI phải chạy cổng **từ bản của nhánh nền**:

```bash
git checkout "$BASE_SHA" -- tool/
python3 tool/nam_cham_guard.py --ci
```

Không có bước `checkout` đó thì bản cổng đã bị sửa sẽ là thứ được chạy — và một file
bị sửa thành comment vẫn thoát `0`. Bộ tự kiểm có ca dựng đúng tình huống này.

Ngoại lệ duy nhất: PR có nhãn `nam-cham:owner-duyet` ⇒ hạ ĐỎ thành VÀNG. Không có
nhãn thì đỏ, kể cả PR của chính người viết cổng.

## Phiên bản

Xem `VERSION`. Đổi hành vi cổng (thêm phép kiểm, đổi mã thoát) ⇒ **tăng minor**.
Chỉ sửa lời nhắn in ra ⇒ tăng patch. Đổi cách gọi CLI ⇒ tăng major, và ghi lý do vào
cuối tệp này.
