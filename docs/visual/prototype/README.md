# In4Up · Smart Hide — bộ prototype HTML

> **Đây là tư liệu thiết kế để thảo luận, KHÔNG phải mã sản phẩm.**
> Mở thẳng bằng trình duyệt (không cần dựng web, không gọi mạng ngoài — mỗi tệp
> tự chứa CSS/JS). Sửa prototype **không** làm đổi app; sửa app cũng **không**
> tự đổi prototype.

## Vì sao tách riêng

Bộ này được dựng trong phiên làm **PR #357** nhưng **cố ý không** nằm trong PR đó:
#357 là thay đổi mã chạy thật (rail tiện ích, tab Đọc/Nghe/Hiểu), còn đây là
hình ảnh đề xuất. Trộn hai thứ vào một PR thì người duyệt không biết dòng nào
là hành vi mới của app, dòng nào chỉ là bản vẽ.

## Bản đồ 7 tệp

| Tệp | Nói về | Trạng thái so với mã thật |
|---|---|---|
| `smart-hide/index.html` | 4 tab, kệ thông minh, kính trong (v2 · đề xuất) | một phần — rail + «Về mặc định» đã có trong mã |
| `smart-hide/parity.html` | đối chiếu 35 chức năng tab Đọc — “không mất gì” | **danh sách kiểm**, mỗi mục cần test thật mới tính là xong |
| `smart-hide/library.html` | 9 cửa nhập tài liệu, không chôn cửa nào vào `⋯` | yêu cầu đã chốt, chưa đối chiếu hết 9 cửa |
| `smart-hide/listen.html` | tab Nghe đồng bộ Đọc, một cửa Tiện ích, ghim `+`/`−` | **đã có trong mã** (`listen_rail.dart`) |
| `smart-hide/understand.html` | Hiểu chuyên sâu: 4 mục · 5 cổng · neo 1 chạm | **một phần** — 4 mục + 5 cổng đã có; 2/5 cổng còn thiếu máy đo |
| `smart-hide/ab-modes.html` | lặp A–B giữ “câu tiếp”, mode thông minh | đã có A–B; phần “mode thông minh” là đề xuất |
| `smart-hide/modes.html` | chức năng chuyên sâu & tab phụ của Viết · Nói · Xem | đề xuất — chưa áp rail cho 3 màn này |

## Điều prototype **không** được dùng để làm

- Không trích số liệu từ đây vào README/ADR (số liệu thật đo bằng `tool/refresh_readme_stats.py`).
- Không coi ảnh trong đây là bằng chứng “đã xong” — bằng chứng là test trong `test/`.
- Không suy ra quyết định thiết kế đã duyệt. Cái gì đã chốt thì nằm ở ADR + test.
