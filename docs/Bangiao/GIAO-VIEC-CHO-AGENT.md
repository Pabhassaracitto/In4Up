# GIAO VIỆC CHO AGENT — lấy prompt ở đâu, nói gì (2026-12-10)

> **Vì sao có tệp này:** owner hỏi *"giờ làm sao để tôi giao prompt, lấy ở đâu"*.
> Trả lời ngắn: **anh không viết prompt nữa.** Anh chọn một mã việc còn trống, rồi
> nói đúng một câu với agent mới. Mọi chỉ dẫn nằm trong repo.

---

## 1. CÂU DUY NHẤT anh cần nói với agent mới

```
Vào hộp thư Notion "MicroView ⇄ MicroGems — Thư trao đổi đa-agent",
nhận việc <MÃ VIỆC>, làm theo đúng các bước trong thư, tự kiểm rồi báo lại.
```

Thế là hết. Không dán chỉ dẫn, không copy luật, không nhớ rebase nằm ở đâu — agent
đọc thư, thư trỏ vào repo, repo là nguồn sự thật.

**Nếu agent không truy cập được Notion:** thay câu trên bằng

```
Chạy: python3 tool/hop_thu.py --xem <MÃ VIỆC>
rồi làm theo đúng thư in ra.
```

> ### ⚠️ Bắt buộc: đọc thư từ **origin**, không đọc worktree
> **Ca thật 2026-12-10:** thư đã `push` và có trên `origin/arena/01a0251e-in4up`,
> nhưng agent báo *"không thấy THƯ 7, working tree sạch"* — **đúng**, vì checkout của
> nó đứng ở commit cũ hơn, và nhánh `arena/<session-id>` của nó **không tồn tại trên
> origin**. Đọc worktree là đọc một **bản chụp có thể cũ hàng giờ**.
>
> `--xem` đọc thẳng từ `origin/<nhánh cổng>` và **in ra commit đang đọc**. Không tìm
> thấy thư ⇒ in SHA để agent tự thấy mình có cũ không, và nói rõ **"đừng nhận"**.

---

## 2. Anh cấp việc MỚI bằng 3 lệnh

```bash
# a) Xem mã nào còn trống (chỉ nhóm proposed là nhận được)
python3 tool/hop_thu.py --trang-thai

# b) Sinh thẻ THƯ để dán vào Notion (điền phần Việc / Ràng buộc / Nghiệm thu)
python3 tool/hop_thu.py --xuat-mau READ-FOCUS-003 --so 7

# c) Kiểm thư TRƯỚC khi dán (bắt cấp trùng, mã đã có người, sai dạng)
python3 tool/hop_thu.py --kiem-thu --tep <tệp thư>
```

Lệnh (c) là chỗ chặn lỗi. Cổng **từ chối** khi:

| Tình huống | Cổng báo |
|---|---|
| mã đang 🔨/✅/🚫 | ĐỎ — hai thợ cùng làm một việc |
| mã **không có thẻ** trong `KANBAN.md` | ĐỎ — **sai dự án** (xem dưới) |
| còn `<...>` ở phần Việc / Ràng buộc / Nghiệm thu | ĐỎ — **thư mẫu chưa điền, không phải cấp việc** |
| tiêu đề còn `<bên giao>` / `<bên nhận>` | ĐỎ — phải ghi tên thật |

> ### ⚠️ Bài học 2026-12-10 — chỗ giữ chỗ làm agent báo nhầm
> Anh dán **nguyên mẫu** `--xuat-mau` vào Notion. Phần máy đọc của mẫu đã điền sẵn
> (`> CẤP VIỆC:` + `📋 proposed`), nên một agent đọc thấy và **báo "đã có thư giao
> việc"**, trong khi phần Việc vẫn là `<một mục tiêu, kèm mã việc>` ⇒ không có gì để làm.
> Cổng cũ còn **cho mẫu đó qua** vì nó chỉ kiểm phần máy đọc.
> Đã sửa: **mẫu chưa điền ⇒ cổng ĐỎ.** Quy tắc: *mẫu mà qua cổng được là cổng hỏng.*
>
> ### ⚠️ Hộp thư Notion là DÙNG CHUNG — đừng nhầm dự án
> Hộp thư này có cả thư của **MicroView / MicroGems**. Mã việc của họ (ví dụ
> `SCI-003-SCIENCE-PACK`) **không** nằm trong `KANBAN.md` của In4Up.
> Luật: **không có thẻ trong KANBAN.md của In4Up ⇒ không phải việc ở đây** ⇒ không
> nhận, và báo lại owner. Cổng giờ chặn sẵn bằng lỗi ĐỎ *"sai dự án"*.

---

## 3. Prompt đã có sẵn ở đâu (lấy ở đây, đừng viết lại)

| Cần gì | Tệp |
|---|---|
| **Chỉ dẫn chung: thẩm mỹ · 4 prompt tab Đọc · luật rebase/land · trạng thái việc** | `docs/Bangiao/CHI-DAN-XUAT-LAI-2026-12-10.md` |
| **4 prompt tab Đọc** (tự chứa, có mã việc, có câu xưng danh bắt buộc) | `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` |
| Điền rule Firestore / admin / API / YouTube | `docs/Bangiao/DIEN-RULE-O-DAU-2026-12-10.md` |
| Giao thức cổng nhiều agent (4 cổng, cách nghiệm thu) | `docs/skills/multi-agent-gate-protocol/SKILL.md` |
| Chuẩn thẩm mỹ (tối giản nhưng mạnh mẽ) | `docs/skills/aesthetic-consolidation/SKILL.md` |
| Luật ghi / luật lịch sử / append-only | `docs/GOVERNANCE.md` |
| Bảng việc + trạng thái | `docs/project/KANBAN.md` |
| Ai đang làm việc gì, nhánh nào | `docs/project/AGENT-SYNC.md` |
| Prompt cũ theo từng mảng (YouTube, từ điển, tipitaka, cabin…) | `docs/Bangiao/` — 27 tệp |

**Nguyên tắc: prompt mới KHÔNG viết vào tin nhắn.** Viết thành tệp có mã việc, rồi
chỉ nói mã. Lý do: tin nhắn trôi, tệp thì còn. Đây chính là lý do anh phải hỏi lại
"lấy ở đâu" — nên từ nay prompt là tệp.

---

## 4. Điều kiện để một agent được coi là ĐÃ NHẬN việc

Ba thứ, thiếu một là chưa nhận:

1. Một **dòng mới** trong `docs/project/AGENT-SYNC.md` (chỉ thêm, không sửa dòng cũ).
2. Nhánh `arena/<session-id>-in4up` tạo từ `origin/arena/01a0251e-in4up`.
3. Commit đầu tiên có **tiền tố mã việc**.

`KANBAN.md` **không** phải việc của agent — cổng `nam_cham.yml` chặn, và cổng đổi
thẻ khi land. Agent nào tự sửa KANBAN là bị đỏ ngay.

---

## 5. "Nó tự chạy nếu có việc, không báo không" — chỗ này cần nói rõ

Anh nói: *"chỉ cần nói vô agent sync nhận việc, nó tự chạy nếu có việc nó làm, không
báo không"*. Đồng ý phần lớn, nhưng có **ba chỗ một agent bắt buộc phải báo**, vì im
lặng ở đó là hỏng âm thầm:

| Tình huống | Phải báo vì |
|---|---|
| Không có việc nào còn trống | Im lặng thì anh không biết nó đang chờ hay đã chết |
| Không có `flutter`/`dart` để chạy | Sandbox không có SDK ⇒ **chỉ CI là oracle**; agent phải ghi rõ "chưa chạy" chứ không được nói "xong" |
| Cổng đỏ mà nó cho là cổng sai | Nếu nó tự sửa cổng cho xanh thì mất luôn cổng — phải báo, không tự nới |

Ngoài ba chỗ đó: cứ im lặng mà làm, xong thì một dòng trong `AGENT-SYNC`.

---

## 6. Trình tự land — nhắc lại 1 dòng

Agent rebase nhánh mình lên `origin/arena/01a0251e-in4up` (KHÔNG merge commit), mở
PR với base `arena/01a0251e-in4up`, thân PR có câu
`CON NHẬN \`<MÃ>\` — nhánh \`<nhánh>\``. Chi tiết 7 bước:
`docs/Bangiao/CHI-DAN-XUAT-LAI-2026-12-10.md` mục C.

**CI xanh KHÔNG phải đã xong.** Thẻ chỉ sang ✅ khi có nghiệm thu trên máy thật
(ảnh chụp / số đo / owner bấm thử).

---

*Ghi ngày 2026-12-10. Đọc trên điện thoại: mở tệp này trước, nó trỏ tới phần còn lại.*
