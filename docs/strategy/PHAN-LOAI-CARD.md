# PHÂN LOẠI CARD — "nhiều cái đã done" có đúng không?

> **Sinh:** 2026-12-11 · **Script:** `tool/qa_phan_loai.py` (chỉ đọc) · **Nguồn:** `docs/project/KANBAN.md`
> **Câu owner hỏi:** *"nhiều cái đã done"* — ứng với D26 ④ trong `docs/adr/0101-…md`.
> **Câu trả lời ngắn:** **đúng một nửa.** 48/104 card ⏳ **đã có code + test canh** — đó là *sổ sách chậm*,
> không phải *việc còn nợ*. Nhưng 45 card **thật sự cần người bấm**, và 11 card **không có dấu vết nào**.

---

## 1. Ba nhóm — và vì sao đúng ba

Mỗi card có **ba tín hiệu độc lập**. Không tín hiệu nào đủ một mình, nên phải xét cả ba.

| Nhóm | Tín hiệu máy đọc được | Nghĩa | Việc phải làm |
|---|---|---|---|
| **A · CÓ DẤU VẾT** ~~CHẮC DONE~~ | mã việc có trong `test/` **và** trong `lib/` | **có tên mã ở hai nơi** ⇒ *dấu vết*, KHÔNG phải bằng chứng test đã chạy hay đã qua | **liếc mắt** rồi đóng **phần logic**; phần cảm nhận (nếu có) đẩy sang B |
| **B · CẦN BẤM THỬ** | có code **hoặc** test **hoặc** mục `## <mã>` chi tiết | đã làm, chưa đủ chứng cứ máy | **người bấm trên máy thật** — không tự động được |
| **C · CHẮC CHƯA DONE** | không thấy ở `lib/` · `test/` · `AGENT-SYNC` | không có dấu vết | hoặc **chưa làm**, hoặc **làm mà không ghi mã việc vào code** |

## 2. Số đo — hai khối ⏳ của KANBAN

| Khối | Tổng | A · chắc done | B · cần bấm thử | C · chắc chưa done |
|---|---|---|---|---|
| `⏳ Chờ QA (code xong)` | **104** | **48** | **45** | **11** |
| `⏳ Chờ nghiệm thu máy thật` | **101** | **48** | **24** | **29** |

> **Đọc bảng này thế nào:** cùng 48 mã nằm ở nhóm A của cả hai khối — vì đó là những việc
> **đã có code + test**, mà KANBAN đang ghi ở ⏳. **48 card là sổ sách chậm.**
>
> Nhưng **29 card ở khối "chờ nghiệm thu máy thật" không có dấu vết nào** — mà khối đó lại có
> tiêu đề *"code/CI xong"*. **Tiêu đề đang nói sai.** Đây là phát hiện quan trọng hơn cả con số 48.

## 3. Vì sao KHÔNG dùng "file có tồn tại" làm tín hiệu

Đo trước khi viết script: **2/104** card có đường dẫn `.dart` trong mô tả.
102 card tả việc bằng **triệu chứng** ("bong bóng cắt chữ", "bấm không có gì xảy ra"), không bằng **đường dẫn**.
⇒ "file có tồn tại" hầu như luôn không có gì để kiểm, dùng nó sẽ ra "chưa done" cho gần hết — **đo sai**.

## 4. Script đã tự sai hai lần — ghi lại vì đó là bài học

Lần chạy đầu ra **73 card**. Mục lục KANBAN ghi **104**. Hai lỗi, cả hai đều **âm thầm**:

| Lỗi | Triệu chứng | Nguyên nhân thật |
|---|---|---|
| **Đọc nhầm khối** | 73 thay vì 104 | KANBAN có **hai** khối mở đầu bằng `⏳`: `Chờ nghiệm thu máy thật (101)` đứng **trước** `Chờ QA (code xong) (104)`. Script chỉ so emoji ⇒ đọc khối đầu |
| **Regex hẹp** | 97 thay vì 101 | Mã card có dạng `PSRC-187 (audit 1.27.0)` · `REL-1.34.0-Beta` · `PSRC-177/178/179/180` · `BETA-1.29.0` — regex đòi `[A-Z0-9-]` nên **bỏ rơi** 4 card |

> **Luật rút ra:** một script **đếm** phải tự chứng minh tổng của nó **khớp mục lục** KANBAN
> trước khi in bất kỳ kết luận nào. Nếu không khớp ⇒ script đang đọc sai, **không phải KANBAN sai**.
> Cách kiểm: `python3 tool/qa_phan_loai.py --khoi "Chờ nghiệm thu máy thật (101)"` phải ra **101**.

## 5. Việc phải làm — thứ tự, và cái gì KHÔNG làm

1. **Nhóm A (48) — đóng bằng cách liếc.** Không cần máy thật *cho phần logic*: test đã canh.
   Đây là **nửa ngày của một người**, và nó hạ `⏳` từ 104 xuống ~56.
   *Đây là việc rẻ nhất trong toàn bộ kế hoạch D26.*

   > **⚠️ GIỚI HẠN CỦA CHỨNG CỨ — đừng đọc quá mức (HUB bắt, 2026-12-11):**
   > `qa_phan_loai.py` **chỉ đếm sự xuất hiện của mã việc** trong `lib/` và `test/`.
   > Nó **KHÔNG** chứng minh: (a) test có **chạy** hay đã **qua**; (b) code có **đúng** như thẻ
   > mô tả; (c) thứ cần cảm nhận — **âm thanh, độ trễ, haptic, bố cục** — có ổn không.
   > Nhóm A là **"có dấu vết code + có test canh"**, KHÔNG phải **"chắc done"**.
   > **Cách đóng đúng:** liếc để xác nhận *"việc này đúng là đã có code cho phần logic"*, rồi
   > đóng **phần logic**; nếu thẻ còn phần cảm nhận thì **giữ lại phần đó** (chuyển sang nhóm B).
   > **Không** được "đóng không cần máy thật" cho toàn bộ thẻ nếu thẻ có hạng mục cảm nhận.
2. **Nhóm B (45) — chỉ owner làm được.** Không có cách tự động: âm thanh, quyền hệ điều hành, cảm giác
   độ trễ, haptic. Ước lượng cũ của D26 (~39 card cần máy thật) **khớp** với 45 này — hai cách đo độc lập ra cùng một cỡ.
3. **Nhóm C (11 ở khối QA · 29 ở khối máy thật) — phải phân xử từng cái.** Ba khả năng, không được đoán:
   (a) chưa ai làm · (b) đã làm nhưng **không ghi mã việc vào code** · (c) mã việc đã đổi tên.
4. **Sửa tiêu đề khối "chờ nghiệm thu máy thật"** — nó ghi *"code/CI xong"* trong khi 29 card không có dấu vết.
   Nếu để nguyên, mọi báo cáo sau đều **thổi phồng** mức hoàn thành.

> **KHÔNG làm:** dùng script này để **tự đổi trạng thái** KANBAN. Nó chỉ đọc.
> `tool/nam_cham.txt` ghi `CAM|docs/project/KANBAN.md` — trạng thái chỉ cổng được sửa.
> Một script tự đóng card là **đúng cái lỗi** mà cả bộ cổng này dựng ra để chặn.

---

*Tái lập: `python3 tool/qa_phan_loai.py` · `python3 tool/qa_phan_loai.py --chi-tiet A` · `--markdown`.*
*Số liệu đo trên `f533e4c`+ (sau khi dời 27 file). Không có con số ước lượng nào trong tài liệu này.*
