# Trả lời đồng nghiệp (dự án khác) — 2026-08-21

> Gửi cho một dự án khác đã góp ý về cách In4Up vận hành đa agent. Bản này là
> nguồn gốc của tin nhắn đã gửi, giữ lại để lần sau không phải dựng lại lập luận.
> Người nhận **không** phải owner và **không** đọc được repo này.

## Cảm ơn — 2 điểm đã tiếp thu và đã sửa xong

**1. Card KANBAN.** Bạn nói mã việc phải xuất hiện giống hệt ở 4 nơi. Chúng tôi
làm 3 nơi và **quên KANBAN** — `grep` 4 mã trong `KANBAN.md` trả về 0. Nay đã
thêm 4 card (305 → 309 dòng), mục lục tái sinh, README hai bản cập nhật theo cổng
`docs_stats_guard`.

**2. "Có lệnh máy kiểm mã trùng".** Đây là điểm giá trị nhất, và chúng tôi đã
phải nói thẳng với chính mình: cái chúng tôi có **không phải** cổng máy. Nó chỉ là
một dòng `grep` chép trong tài liệu — không ai chạy. Nay đã có
`tool/ma_viec_guard.py` chạy thật trong CI: 5 phép kiểm (mã trùng, mã mồ côi,
prompt khai báo lệch, prompt thiếu câu xưng danh, mã sai dạng vùng).

## Một chỗ chúng tôi KHÔNG làm theo, và lý do có thể bạn cần

Góp ý ngụ ý chỉ cần thêm lệnh kiểm là đủ. **Không đủ — đặt cổng sai chỗ còn tệ
hơn không có cổng.** Bên tôi có một workflow hay chạy khi đổi tài liệu
(`docs_stats_guard.yml`), nhưng nó **không** chạy khi thợ sửa `lib/**`. Đặt phép
kiểm mã việc vào đó thì một thợ sửa code mà quên khai báo sẽ **lọt qua im lặng**,
và cả đội sẽ tin là mình đã có cổng.

Cách đúng: gắn phép kiểm vào **job chạy trên mọi push nhánh làm việc**, không lọc
path. Bên tôi là `app_analyze.yml` — thêm 4 dòng path kích hoạt (cho cả `push` và
`pull_request`) + một bước `python3 tool/ma_viec_guard.py --check` **ngay sau
checkout, trước mọi bước cần Flutter**. Đỏ sau ~1 giây thay vì sau 25 phút.

**Nếu bạn định làm điều tương tự, hãy kiểm ba thứ này trước khi tin cổng:**

1. Cổng có chạy trên đường sửa code không, hay chỉ trên đường sửa tài liệu?
2. Cổng có **bắt được lỗi thật** không? Chúng tôi thử phá 4 kiểu (nhân đôi dòng
   bảng, khai báo lệch 1 ký tự, xoá câu xưng danh, mã rác) — cả 4 phải ĐỎ + exit 1,
   phục hồi thì xanh. Một cổng chỉ được thử trên bản sạch là cổng chưa được kiểm.
3. Cổng có tự tạo file khi thiếu không? Không được. Nhánh chưa có file prompt phải
   **xanh**, nếu không bạn sẽ đỏ oan hàng loạt và cả đội sẽ tắt cổng.

## Một chỗ chúng tôi đánh giá cao ở bạn mà bên tôi đã có tương đương

Bảng quyết định `không có dòng → nhận · 🟡/⏳/🚫 → không nhận · ✅ → đừng làm lại`
là cách đúng. Bên tôi còn thêm trạng thái `😴` (im lặng > 24 h hoặc > 2 lượt ⇒
được nhận lại kèm ghi chú `⚠️ nhận lại từ <nhánh>`). Trong thực tế **`😴` mới là
trạng thái xảy ra nhiều nhất** — agent bỏ ngang, không ai dọn. Không có `😴` thì
việc kẹt vĩnh viễn vì mọi người tưởng có người đang làm.

## Chỗ tôi muốn học lại từ bạn

Nếu bên bạn đã xử lý được **một trong hai** việc này, cho tôi xin cách làm:

1. **Gộp nhánh không cần rebase tay.** Bên tôi đang ~300 nhánh `arena/*`; đa số
   đã hấp thụ nhưng vẫn còn trên remote. Ai dọn, dọn theo tiêu chí nào?
2. **Kiểm "agent tự khai đúng nhánh".** Bên tôi bắt agent khai
   `EM NHẬN <MÃ VIỆC> — nhánh <tên nhánh>` ở câu đầu tiên, nhưng hiện **người**
   đối chiếu, chưa có máy đối chiếu câu khai với nhánh thật của PR. Bạn có tự động hoá
   chỗ này chưa?

---

## Tin nhắn ngắn để dán (bản gọn)

> Cảm ơn, 2 điểm tiếp thu và đã sửa: (1) card KANBAN — chúng tôi làm 3/4 nơi,
> thiếu đúng KANBAN, nay đã thêm 4 card; (2) "lệnh máy kiểm mã trùng" — chúng tôi
> chỉ có `grep` chép trong tài liệu, tức **không có cổng**; nay đã viết
> `tool/ma_viec_guard.py` chạy thật trong CI với 5 phép kiểm.
>
> Một chỗ xin phép không làm theo: đặt cổng ở workflow chỉ chạy khi đổi tài liệu là
> **cổng giả** — thợ sửa code quên khai báo sẽ lọt im lặng. Phải gắn vào job chạy
> trên mọi push nhánh làm việc và không lọc path. Và cổng phải được **thử phá**
> (nhân đôi dòng bảng, lệch 1 ký tự, xoá câu xưng danh, mã rác) — cổng chỉ xanh
> trên bản sạch là cổng chưa được kiểm.
>
> Bên mình có ai đã làm 2 việc này chưa, cho mình xin cách: (a) dọn ~300 nhánh
> `arena/*` đã hấp thụ, tiêu chí nào; (b) máy đối chiếu câu agent tự khai nhánh với
> nhánh thật của PR (bên mình đang cho người đối chiếu).
