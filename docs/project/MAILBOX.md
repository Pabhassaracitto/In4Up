<!-- MAILBOX: type=NOI-BO | repo=Pabhassaracitto/In4Up | pham-vi=giao-viec-trong-du-an | thu=THU-NN | ma-viec=PACK-* | moi-nhat-tren-cung | chi-cong-duoc-sua -->

# 📮 MAILBOX — Hòm thư NỘI BỘ In4Up (agent mới đọc file này ĐẦU TIÊN)

> ⚠️ **Có 2 hòm thư — đừng đọc nhầm.** File này = hòm NỘI BỘ (giao việc trong
> dự án In4Up, mã thư `THU-NN`, mã việc là mã KANBAN như `READ-RESUME-002`).
> Hòm ĐA DỰ ÁN (trao đổi giữa các HUB, mã `HUB-THU-NN` / `SKILL-*`) nằm ở
> `docs/hub/HUB-MAILBOX.md`. Sai hòm ⇒ dừng, mở đúng hòm theo mã việc được
> giao. Kiểm nhanh: `head -3` dòng máy đọc được đầu mỗi file —
> `type=NOI-BO` hay `type=HUB-DA-DU-AN`.

> **Cách gọi (owner chỉ cần 1 câu):** mở session Arena agent mới và nói
> **"Vào hòm thư nhận việc"** (agent tự đọc trang này, tự nhận thư, làm cho
> tới khi hết thư) — hoặc chỉ định thẳng: **"Nhận THU-02"**.
> Trạng thái thư do **CỔNG ghi** (có thể trễ) — **chứng nhận thật sự của việc
> đã nhận là dòng `AGENT-SYNC.md` + commit đầu mang tiền tố mã việc**.

## Quy trình 7 bước — NHẬN LIÊN TỤC (một session làm nhiều việc)

1. **ĐỌC HÒM THƯ:** chọn thư 📬 CHỜ NHẬN **cổ nhất** còn trống (hoặc thư
   owner chỉ định). Mỗi thư ở mục **SỔ THƯ** bên dưới, prompt tự chứa trong
   `docs/Bangiao/` hoặc ngay trong thư.
2. **KIỂM 3 LỚP CHỐNG TRÙNG** (mọi lớp phải sạch mới nhận):
   - Lớp 1: `python3 tool/hop_thu.py --trang-thai` — mã còn ở nhóm `proposed`.
   - Lớp 2: `gh pr list --state open --search '<MÃ VIỆC>'` — rỗng.
   - Lớp 3: `git log --oneline --all --grep='<MÃ VIỆC>'` — rỗng hoặc chỉ của mình.
   Vướng lớp nào ⇒ **KHÔNG nhận thư đó**, chọn thư 📬 kế tiếp.
3. **NHẬN NGAY — dấu nhận trong Git là chứng nhận:**
   ```bash
   python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/<tệp thư>   # phải hết ĐỎ
   python3 tool/hop_thu.py --nhan <MÃ> --nhanh arena/<session-id>-in4up
   ```
   chép dòng `AGENT-SYNC.md` mà lệnh in ra, commit đầu mang tiền tố mã việc,
   **push + mở PR sớm nhất có thể**. Timestamp PR là thứ bậc khi tranh chấp.
4. **LÀM THEO THƯ** — đúng luật nam châm (`KANBAN.md` không sửa), CI xanh.
5. **GOM COMMIT TRƯỚC KHI GỬI:** commit lẻ gom còn **≤5 commit chính** bằng
   `git reset --soft origin/arena/01a0251e-in4up` rồi commit lại theo cụm.
   `--force-with-lease` CHỈ trên nhánh của MÌNH; nhánh cổng KHÔNG BAO GIỜ force.
6. **GỬI & CHỜ MERGE:** CI xanh ⇒ dừng push (không thêm commit vào nhánh đã có
   PR mở). Cổng nghiệm thu bằng **rebase-merge** — nhánh tuyến tính.
7. **QUAY LẠI BƯỚC 1 — LÀM TIẾP:** PR merge xong ⇒ `git fetch origin` +
   `git reset --hard origin/arena/01a0251e-in4up` ⇒ chọn thư tiếp theo ⇒ làm
   cho tới khi HẾT THƯ. Việc kế có thể **giữ chỗ** bằng dòng
   `HÀNG ĐỢI TIẾP: <MÃ>` trong log, nhưng KHÔNG code trước khi PR hiện tại merge
   (một nhánh = một việc tại một thời điểm).

## 8 luật vận hành (áp từ SKILL-001 của MicroView, 2026-12-10)

1. Chỉ **CỔNG** sửa file hòm (nam châm) — agent ghi nhận bằng PR khai báo + log.
2. Nhận **LIÊN TỤC** nhiều thư trong một session tới khi hết thư.
3. Kiểm **3 lớp chống trùng** TRƯỚC khi nhận.
4. **PR khai báo sớm = chứng nhận** (timestamp GitHub là thứ bậc).
5. **Một nhánh = một việc** tại một thời điểm.
6. **Gom commit lẻ ≤5 commit chính** trước khi PR.
7. Cổng nghiệm thu bằng **rebase-merge** — nhánh tuyến tính.
8. **Chống đọc nhầm 3 lớp:** đường dẫn khác · tên file khác · dòng máy đọc
   được đầu file.

## Ghi chú riêng của In4Up (khác MicroView — cố ý, không phải thiếu sót)

- **Mã việc In4Up là mã KANBAN** (`READ-RESUME-002`, `DICT-002-EUDIC-PARITY`…),
  KHÔNG dùng `PACK-*` như MicroView. Cổng `ma_viec_guard.py` + `ban_giao_guard.py`
  + `hop_thu.py` đã canh dạng mã này; đổi sang `PACK-*` sẽ làm đỏ cả 3 cổng.
- **`tool/hop_thu.py` là validator chính thức** (24 ca tự kiểm) — giữ nguyên,
  đây là SKILL-002 mà MicroView đang xem xét dùng.
- **`KANBAN.md` là file nam châm** — không sửa; cổng `nam_cham.yml` chặn.

## SỔ THƯ — In4Up (cập nhật 2026-12-10, tip `80d251f`)

| Thư | Mã việc | Nội dung | Trạng thái |
|---|---|---|---|
| THU-01 | `HUB-THU-001` | Nhận SKILL-001-MAILBOX từ MicroView, dựng 2 hòm thư | ✅ ĐÃ XONG (2026-12-10) |

## HÀNG ĐỢI VIỆC — giao cho thợ (agent đọc mục này để nhận)

> Đây là phần **Hub điều phối** ghi. Mỗi dòng = một thư sẽ được cấp khi owner
> nói "nhận việc". Thứ tự đã xếp theo rủi ro tăng dần.

| # | Mã việc | Việc | Vì sao thứ tự này | Trạng thái |
|---|---|---|---|---|
| 1 | `DICT-002-EUDIC-PARITY` | Land PR #340 — rebase lên tip 251e, CI đã 24/24 xanh | Code xong, chỉ kẹt conflict sau khi P2 push | 📬 CHỜ NHẬN |
| 2 | `MASCOT-LIPSYNC-001` | **Nghiệm thu** P0/P1 trên máy thật — xem mục riêng dưới | Cần thiết bị, không phải code | 📬 CHỜ NHẬN |
| 3 | `TTS-001-VOICE-FOLDER` | PR #341 — rebase + xử 24 check đỏ | Conflict + đỏ, nặng nhất trong 2 PR | 📬 CHỜ NHẬN |
| 4 | `AI-MODEL-002` | Land nhánh `6eccfa26` (+734/2 tệp, code thật) | Không PR, chỉ cần mở PR | 📬 CHỜ NHẬN |
| 5 | `PIPER-SRC-001` | Land nhánh `8490cea7` (+78/4 tệp) | Nhỏ | 📬 CHỜ NHẬN |
| 6 | `VOCAB-IMG-002` | Land nhánh `2950fe23` (+34) | Nhỏ | 📬 CHỜ NHẬN |
| 7 | `ZIPFORMER-LANG-001` | Land nhánh `fcdda5a0` (+30/1 tệp) | Nhỏ nhất | 📬 CHỜ NHẬN |
| 8 | `READ-GRAM-001` | P2 còn nợ: port (A2)+(C) sang Dart | Cần Flutter SDK — sandbox không có | 📬 CHỜ NHẬN |
| 9 | `READ-RESUME-002` | Bỏ hộp thoại "▶ Tiếp tục phát?" chắn giữa màn hình | Có thư riêng `docs/Bangiao/THU-8-...` | 📬 CHỜ NHẬN |

### THU-02 — NGHIỆM THU MASCOT-LIPSYNC-001 (P0 & P1) — thư chi tiết

> CẤP VIỆC: `MASCOT-LIPSYNC-001`

**Tình trạng đo được (2026-12-10, không suy đoán):**

- `KANBAN.md` dòng 594 ghi: **⏳ chờ nghiệm thu máy thật** — cổng ĐÃ hợp
  PR #339 (rebase tuyến tính 20 commit lên 251e `c475022`), các cổng
  `ma_viec_guard`/`kanban_index`/`refresh_readme_stats` đều xanh.
- Nghĩa là: **code ĐÃ vào `lib/`**, không phải "chưa làm". Cái thiếu là **QA
  thiết bị**.
- Nhánh `arena/ec1978f1-in4up` còn sống trên origin (21 commit trên tip 251e,
  35 tệp, +7760/−658) và **CHƯA merge** vào `arena/01a0251e-in4up`. Đây là
  điểm cần xác minh TRƯỚC khi làm bất cứ gì: nếu `c475022` đã chứa nội dung
  nhánh này thì nhánh là bản sao cũ; nếu chưa thì phải land trước mới QA được.

**Việc phải làm — theo đúng thứ tự:**

1. **Xác minh trạng thái thật của MASCOT** (KHÔNG đoán):
   ```bash
   git merge-base --is-ancestor origin/arena/ec1978f1-in4up origin/arena/01a0251e-in4up
   git diff --stat c475022 origin/arena/ec1978f1-in4up | tail -5
   grep -rn "MascotModelGate\|PhonemeScrubber\|i4u.viseme" lib/ | head
   ```
   Ba kết quả này quyết định: (a) đã land rồi ⇒ chỉ QA; (b) chưa land ⇒ land
   trước rồi QA; (c) code không có trong `lib/` ⇒ KANBAN ghi sai, phải sửa
   nhận định trong log.
2. **Nếu chưa land:** mở PR từ `arena/ec1978f1-in4up` → `arena/01a0251e-in4up`,
   chờ CI xanh, rebase-merge. Đây là nhánh LỚN NHẤT (+7760/35 tệp) nên làm
   riêng một PR, không gộp.
3. **QA thiết bị — đúng 6 hạng mục KANBAN đã liệt kê, ghi kết quả từng cái:**
   - 6 diện mạo (gồm Mitta áo trắng): chính diện & X-Ray
   - tỉ lệ `0.65× / 1.0× / 1.25×` với EdgeTts và ExoPlayer **thật**
   - barge-in (ngắt lời) & unduck (trả âm lượng) cuối câu
   - nền ↔ tiền cảnh
   - text 200%
   - disableAnimations
   - nghe In4Up EN/VI + lệnh ASR tên app
4. **Ghi kết quả:** mỗi hạng mục ✅/❌/`chưa kiểm` + ảnh chụp hoặc logcat.
   Hạng mục nào ❌ thì ghi rõ tái hiện thế nào — đừng ghi "không ổn".

**Nghiệm thu thư này:** log có đủ 6 hạng mục với kết quả đo được; nếu land
thì có PR + CI xanh; nếu không land được thì ghi rõ lý do chặn.

## Hồ sơ

- Hòm HUB (đa dự án): `docs/hub/HUB-MAILBOX.md`
- Cổng canh: `tool/hop_thu.py`, `tool/ma_viec_guard.py`, `tool/ban_giao_guard.py`,
  `tool/hang_doi.py`
- Notion (bản đọc trên điện thoại): trang KANBAN In4Up
