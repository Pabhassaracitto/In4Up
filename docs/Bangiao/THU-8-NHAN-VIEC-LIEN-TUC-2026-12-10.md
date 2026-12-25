# THƯ 8 — owner → mọi agent In4Up: NHẬN VIỆC LIÊN TỤC, chỉ dừng khi hết (2026-12-10)

> CẤP VIỆC: `READ-RESUME-002`
> TRẠNG THÁI: 📋 proposed (chưa nhận)

## Việc

Làm `READ-RESUME-002` — **bỏ hộp thoại "▶ Tiếp tục phát?"** chắn giữa màn hình mỗi
lần bấm phát (owner đã chụp ảnh: "Câu 4 • 0p trước", nút *Từ đầu* / *Tiếp tục*).

Chỉ dẫn đầy đủ, tự chứa: `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md`, mục
`READ-RESUME-002`.

**Và từ nay áp dụng LUẬT NHẬN VIỆC LIÊN TỤC** (mục dưới) — đây là phần owner vừa chốt.

## LUẬT NHẬN VIỆC LIÊN TỤC — mọi agent, mọi lượt

Nhận việc **như bình thường**. Khác đúng **một** điểm: **xong một việc thì KHÔNG nghỉ,
mà tự hỏi "còn việc không?"**

```
LÀM TRỌN VẸN một việc → tự kiểm → ĐÁNH DẤU ĐÃ NHẬN việc kế (Git) → LÀM tiếp → ...
                                              ↓
                              python3 tool/hang_doi.py trả rỗng ⇒ DỪNG
```

**Đòi việc bằng lệnh, không bằng mắt:** xong một việc thì chạy

```bash
python3 tool/hang_doi.py
```

Nó trả về việc **được phép nhận NGAY**, sau khi đã trừ: việc đang có người giữ,
việc **bị khoá** trong `tool/hang_doi.txt` (owner đặt fence), việc của dự án khác.
Không tự chọn mã proposed đầu tiên trong KANBAN — làm thế là phá fence một cách
im lặng (`READ-HORIZ-001` hiện là khảo sát, CHƯA được code).

Hết việc ⇒ lệnh trả về `HẾT VIỆC` và **im lặng**, không báo "không có việc".

1. **Đánh dấu trước khi làm, không sau.** Mỗi việc mới phải có dấu nhận trong Git
   *trước* khi viết code (dòng `AGENT-SYNC.md` + commit đầu tiên mang mã việc).
   Dấu chỉ có giá trị trong Git — Notion chỉ để đọc.
2. **Kiểm "còn việc không" bằng lệnh, không bằng cảm giác:**
   `python3 tool/hop_thu.py --trang-thai` → nhóm `proposed` còn mã nào **chưa có dấu
   nhận** thì nhận tiếp.
3. **Hết việc ⇒ im lặng, không báo "không có việc".** Đây là luật đã có; "dừng" nghĩa là
   kết thúc lượt, không phải gửi tin nhắn báo rỗng.
4. **Một lượt chỉ nên giữ 2–3 việc trong tay.** Nhận thêm khi chưa xong cái trước là
   tự tạo cảnh "gãy giữa đường" (xem mục dưới).
5. **Không nhận việc của dự án khác.** Hộp thư dùng chung với MicroView/MicroGems; mã
   không có thẻ trong `KANBAN.md` của In4Up thì **không nhận**. Cổng đã chặn.

## Phương án khi bị gãy GIỮA ĐƯỜNG (hết hạn mức · lỗi · đổi lượt)

Đây là câu owner hỏi: *"làm tới prompt thứ 3 đã xong, sang prompt thứ 4 làm giữa chừng
thì hết hạn mức — sao?"*

**Nguyên tắc: việc đang dở KHÔNG bị mất, vì trạng thái nằm trong Git chứ không trong
đầu agent.** Bốn mức, làm đúng thứ tự:

| Mức | Khi nào | Làm gì |
|---|---|---|
| **0. Trước khi làm** | luôn luôn | Chia việc thành **lát cắt bỏ túi được** (≤1 commit). Đẩy từng lát lên nhánh riêng ngay, đừng gộp 1 commit khổng lồ cuối buổi |
| **1. Đang làm dở** | thấy sắp hết hạn mức | **Đẩy nhánh ngay** dù code chưa xong. Commit tin cậy: `wip(<MÃ>): con dở — <việc còn lại>`. Nhánh rác vẫn hơn công sức mất |
| **2. Đã gãy** | agent bị cắt đột ngột | Không cần agent cũ sống lại. Mở `AGENT-SYNC.md` xem dòng nhận việc → nhánh → `git log` nhánh đó. Agent mới **tiếp quản từ commit cuối**, không làm lại từ đầu |
| **3. Không ai tiếp** | quá 1 ngày không ai đụng | Việc treo trong `AGENT-SYNC.md`. Owner thấy dòng "nhận" mà nhánh không tiến ⇒ giao lại cho agent khác, ghi lý do vào cột ghi chú |

**Bắt buộc để mức 1–3 hoạt động được:**

- **Commit WIP phải nói rõ còn gì.** `wip(READ-FOCUS-003): xong co giãn dòng hiện tại,
  CÒN nút chuyển câu + test chạm từ` — câu này là thứ duy nhất agent sau đọc được.
- **Mỗi việc một nhánh.** Không dồn 3 việc vào 1 nhánh: gãy giữa chừng là mất cả 3.
- **Không `--amend`, không `push --force` lên nhánh đã chia sẻ.** Công sức đang dở là thứ
  duy nhất không được đánh cược.
- **Đừng nhận việc mới khi việc cũ chưa có commit nào.** Đây là cách biến "hết hạn mức"
  từ *mất 10 phút* thành *mất cả buổi*.

## Ràng buộc

- Thẻ `READ-RESUME-002` **phải có** trong `KANBAN.md` trước khi nhận (cổng kiểm).
- Không sửa `KANBAN.md` / `AGENT-SYNC.md` / `README*`: cổng ghi.
- Nhánh `arena/<session-id>-in4up`, rebase tuyến tính lên tip 251e, không merge commit.
- Không bỏ tính năng nào đang có: vẫn phải phát tiếp được từ câu đang dở, vẫn có
  *Từ đầu* khi người dùng muốn.

## Nghiệm thu

- Test chứng minh: bấm phát khi đang có câu dở ⇒ **phát tiếp ngay**, KHÔNG hiện hộp thoại.
- Test chứng minh: đường *Từ đầu* vẫn còn dùng được (ở thanh điều khiển, không phải modal).
- Ảnh chụp trước/sau của màn hình nghe.
- Phần cảm giác thật trên máy ghi `chưa kiểm`.
- Dòng đầu báo cáo: `EM NHẬN READ-RESUME-002 — nhánh <tên nhánh>`.

## Phải làm khi nhận — theo đúng thứ tự

1. `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-8-NHAN-VIEC-LIEN-TUC-2026-12-10.md`
   → phải hết lỗi ĐỎ.
2. `python3 tool/hop_thu.py --nhan READ-RESUME-002 --nhanh arena/<session-id>-in4up`
   → chép dòng đó vào `AGENT-SYNC.md`. **Chép được = đã nhận.**
3. Làm theo `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` mục `READ-RESUME-002`.
4. **Xong ⇒ chạy lại `--trang-thai`, nhận tiếp việc proposed kế tiếp. Hết mới dừng.**
