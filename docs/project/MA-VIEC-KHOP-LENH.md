# Giao thức "KHỚP LỆNH" — agent mới đọc AGENT-SYNC là biết mình ở đâu

> **Vì sao có file này.** Owner giao việc bằng prompt, agent làm trên nhánh
> riêng. Trước đây agent mới chỉ biết "có người đang làm gì đó" — không biết
> **mình là ai trong dòng việc**, đã có ai làm chưa, làm tới đâu. Dẫn tới làm
> trùng, hoặc nhận việc mà không biết việc trước đã chốt gì.
>
> Giao thức dưới đây khiến AGENT-SYNC thành **sổ khớp lệnh**: mỗi prompt có một
> MÃ VIỆC, agent tra mã là ra đúng dòng của mình.

---

## 1. Mã việc (BẮT BUỘC có trong mọi prompt giao việc)

Định dạng: `<VÙNG>-<SỐ>-<VIỆC>` — viết HOA, dùng gạch nối, **không dấu cách**.

- `<VÙNG>` = 3–6 ký tự: `DICT`, `TTS`, `WEB`, `AI`, `VOCAB`, `MASCOT`, `STT`…
- `<SỐ>` = số thứ tự trong vùng (3 chữ số): `001`, `002`…
- `<VIỆC>` = 2–3 từ nói ĐÚNG việc, không nói cảm xúc: `VOICE-FOLDER`,
  `MODEL-FALLBACK`, `RECENT-SITES`.

Ví dụ hợp lệ: `TTS-001-VOICE-FOLDER`, `AI-001-CHAT-DEPTH`,
`WEB-001-RECENT-SITES`, `DICT-002-EUDIC-PARITY`.

**Mã việc xuất hiện ở 4 chỗ, phải giống hệt nhau từng ký tự:**

1. **Tiêu đề prompt** gửi agent.
2. **Subject commit đầu tiên** của nhánh: `feat(tts): TTS-001-VOICE-FOLDER — …`
3. **Cột "Mã việc"** trong bảng AGENT-SYNC (cột MỚI, xem mục 2).
4. **Card KANBAN** (ID card = mã việc).

⇒ `git log --oneline | grep TTS-001` và `grep TTS-001 docs/project/AGENT-SYNC.md`
phải ra cùng một việc. Đó chính là "khớp lệnh".

## 2. Bảng AGENT-SYNC thêm cột "Mã việc"

Cột mới nằm **đầu tiên** trong bảng tiến độ:

```
| Mã việc | Nhánh | Việc (1 mục tiêu) | Trạng thái | Commit đã push | CI | Chặn bởi |
```

Dòng cũ không có mã ⇒ để `—` (không bịa mã hồi tố). Cổng 251e điền mã cho dòng
cũ khi có dịp sửa dòng đó.

## 3. Quy trình 4 bước của agent mới

**Bước 1 — Tra sổ (trước khi viết bất kỳ dòng code nào):**

```bash
git fetch origin
grep '<MÃ VIỆC>' docs/project/AGENT-SYNC.md      # dòng của tôi đã có chưa?
git log --oneline --all --grep='<MÃ VIỆC>' | head -5   # đã ai làm chưa?
```

Đọc kết quả ra **một trong ba kết luận**, rồi hành động tương ứng:

| Tra ra | Nghĩa | Làm gì |
|---|---|---|
| **Không có dòng nào** | Việc còn trống | Tạo dòng mới với `🟡 mới nhận — chưa có commit` rồi làm |
| **Có dòng `🟡`/`⏳`/`🚫`** | **ĐANG có người làm** | **KHÔNG nhận việc.** Báo owner "đã có `<nhánh>` giữ việc này" |
| **Có dòng `✅`** | Đã xong | **KHÔNG làm lại.** Đọc commit đã ghi, chỉ nhận phần "Chặn bởi" còn treo |
| **Có dòng `😴 im lặng`** | Người trước bỏ ngang | Được phép nhận, ghi rõ `⚠️ nhận lại từ <nhánh>` |

**Bước 2 — Tự đăng ký NGAY, trước khi code.** Commit đầu tiên **chỉ sửa
AGENT-SYNC** (1 dòng của mình). Không gộp vào commit code. Lý do: nếu agent chết
giữa đường, sổ vẫn phản ánh đúng "việc này đã có người nhận".

**Bước 3 — Cập nhật theo mốc:** `🟡 mới nhận` → `⏳ %  + commit` → `🔴 CI đỏ`
(không được ghi ✅ khi CI chưa xanh) → `✅ đã push` + SHA + số CI run.

**Bước 4 — Khi dừng:** đổi sang `✅ BÀN GIAO` (hoặc `😴 im lặng` nếu bỏ ngang),
ghi phần còn treo vào `docs/Bangiao/<mã việc>.md`.

## 4. Luật chống làm trùng (máy kiểm được)

Hai agent không được cùng giữ một mã việc. Nếu phát hiện 2 dòng cùng mã ở trạng
thái đang chạy ⇒ **cả hai dừng**, owner phân xử. Cổng 251e kiểm bằng:

```bash
grep -oE '\| [A-Z]{3,6}-[0-9]{3}-[A-Z0-9-]+ \|' docs/project/AGENT-SYNC.md \
  | sort | uniq -d      # rỗng = không có mã trùng
```

## 5. Xưng danh tính — vì owner không nhớ nổi chuỗi hex

Tên nhánh Arena luôn dạng `arena/<sha>-in4up` (`arena/2950fe23-in4up`…). Owner
**không thể** nhớ chuỗi đó ứng với prompt nào, nên không biết đóng nhánh nào sau
khi nghiệm thu. Vì vậy **mọi prompt giao việc phải nhúng câu bắt buộc**:

> **EM NHẬN `<MÃ VIỆC>` — nhánh `arena/<sha>-in4up`**

đặt ở **câu đầu tiên** trong báo cáo đầu tiên của agent con gửi owner. Các báo
cáo sau chỉ cần mở đầu bằng `<MÃ VIỆC>`.

Cổng giữ **Sổ cấp nhánh** ngoài Git để owner tra cứu nhanh trên điện thoại:
thư mục Drive `In4Up — Sổ cấp nhánh (agent ↔ prompt)`, file `SO-CAP-NHANH.md`
(<https://drive.google.com/drive/folders/1RECla6EMtLuOIJVdguywHcSL8-fcP_-n>).

**Sổ đó là MỘT CHIỀU: cổng ghi, owner đọc.** Nó không phải nguồn sự thật về tiến
độ (nguồn đó là `AGENT-SYNC.md` trong repo) và không phải kênh trao đổi giữa
agent — vì agent con chạy trong sandbox **không có mạng tới `googleapis.com`**
(chỉ tới `github.com`/`codeload`/`api.github.com`/`registry.npmjs.org`/`pypi.org`/
`files.pythonhosted.org`). Kênh trao đổi thật giữa các agent là
`docs/project/AGENT-SYNC.md` + `docs/handoff/` + `docs/contracts/`.

### Cách owner đóng nhánh đúng cái

Khi agent con báo xong: tra **mã việc** ở cột 1 của AGENT-SYNC (hoặc Sổ cấp
nhánh) → ra tên nhánh + số PR → cổng nghiệm thu → cổng đóng PR. Owner **không
cần** mở nhánh nào.
