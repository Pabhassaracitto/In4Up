# ADR-0096 — Tra từ nhanh: dùng lại kết nối SQLite + một cửa Từ điển trong Tools

Trạng thái: đề xuất, code + test; chờ CI và QA máy thật. Tiếp nối ADR-0018,
0017, 0080 và 0089; không đổi định dạng index hay thứ tự gộp nghĩa.

## Vì sao

Bản 1.37.0 có hai vấn đề người dùng thấy trực tiếp:

1. **Tra từ chậm.** `DictDbService.lookup/lookupPrefix/containsHeadword` mở rồi
   đóng một kết nối SQLite read-only cho **mỗi bộ, mỗi lần gọi**. Với bộ lớn
   (hàng trăm nghìn mục, WAL), chi phí mở file + đọc schema + phục hồi WAL lớn
   hơn nhiều so với câu query. Màn tra từ còn gọi `suggest()` sau 220 ms gõ và
   pop từ có thể gọi `containsHeadword` cho nhiều biến thể, nên chi phí này
   nhân lên theo số bộ.
2. **Ba mục từ điển rời rạc trong Tools**: “Từ điển”, “Từ điển MDX”, “Tải bộ từ
   điển”. Người dùng muốn tra lại bấm nhầm sang quản lý, muốn quản lý lại bấm
   sang tải. Trong màn tra từ cũng có hai icon tải và quản lý cạnh nhau.

## Quyết định

1. **LRU kết nối đọc**: tối đa 8 handle read-only cho các đường dẫn DB đang
   dùng, truy cập gần nhất được giữ. `lookup`, `lookupPrefix` và
   `containsHeadword` dùng chung handle; `suggest` và redirect cũng hưởng lợi.
2. **Mọi thao tác ghi/xoá/thay file phải vô hiệu hoá handle trước**:
   `createDb`, `insertBatch`, `deleteDb` và `_promoteBuiltIndex` gọi
   `closeReader(path)`. Lý do: sqflite single-instance theo path; một handle
   read-only còn cache sẽ được trả lại cho lệnh ghi và làm insert thất bại,
   hoặc giữ dữ liệu cũ sau khi rename index mới.
3. **Prewarm khi mở màn Từ điển**: mở trước handle của các bộ đang bật trong
   nền, không chặn UI và bỏ qua lỗi. Đây là best-effort; lookup thật vẫn báo
   lỗi theo tên bộ nếu file hỏng.
4. **Một mục Tools duy nhất**: `dictionary` với phụ đề “Tra từ · Quản lý ·
   Tải bộ từ điển”. Hai id cũ `dict_manager`/`dict_packs` vẫn được
   `_handleTool` chấp nhận cho deep link, widget, Sara và dữ liệu đã pin, nhưng
   không còn xuất hiện trong danh sách Tools/palette.
5. **Hub 2 tab**: `DictManagerScreen` có tab “Đã cài” (mặc định) và “Tải &
   cài”. Tab tải nhúng `DictPackScreen(embedded: true)` để dùng lại toàn bộ
   logic catalog/link trực tiếp/checksum, không nhân đôi. Chỉ dựng tab tải khi
   người dùng mở, nên xem bộ đã cài không gọi mạng danh mục.
6. **Một nút trong màn tra từ**: icon “Bộ từ điển” mở hub tab 0. Khi chưa có
   bộ, nút “Tải bộ từ điển” mở thẳng tab 1; “Import file .mdx của tôi” mở tab
   0. Không còn hai icon tải/quản lý cạnh nhau.

## Hệ quả

- Bộ nhớ: tối đa 8 SQLite handle; mỗi handle giữ page cache mặc định của
  SQLite. Người dùng thường có 2–4 bộ nên không đáng kể; LRU đảm bảo không mở
  vô hạn nếu manifest có nhiều bộ.
- Handle có thể bị đóng khi thao tác xoá/ghi xen vào lúc đang tra. Lỗi được
  bắt ở `lookupSources` (báo bộ lỗi) và lần tra sau tự mở lại; không treo app.
- Không thay đổi thứ tự gộp nghĩa, giới hạn 10 mục/bộ, redirect hay nội dung
  từ điển. Không có cache **kết quả** theo từ, nên sửa/tải lại bộ không bao giờ
  trả nghĩa cũ.
- Vẫn chưa xử lý LZO hay engine MDD khác 2.0; đó là việc của ADR-0089.

## Kiểm chứng

- Unit test `dict_db_service_test.dart` chứng minh ba lần tra liên tiếp chỉ mở
  một kết nối; xoá DB đóng handle và tạo lại vẫn tra được.
- CI `app_analyze` chạy suite từ điển. Chưa đo trên Android thật; QA cần ghi
  thời gian tra lần đầu/sau đó với 3+ bộ lớn, RAM và hành vi khi xoá bộ đang mở.
