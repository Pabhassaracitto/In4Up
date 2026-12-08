# Pāḷi→Việt glossary: mục cần chuyên môn rà soát

- Ngày kiểm kê: 2026-12-08
- Tệp dữ liệu: `assets/glossary/buddhist_pi_en_vi.json` (226 mục)
- Trạng thái: **rà soát sơ bộ; chưa có người duyệt thuật ngữ; không coi là danh sách sửa đã được chấp thuận**.

`GlossaryStore` nạp asset vào Hive khi box còn trống. Entry seed không khai báo `locked`, nhưng parser mặc định `locked=true`; translation pipeline dùng glossary/protect-token trước engine, vì vậy một cặp sai có thể bị giữ nguyên trong kết quả. Sửa asset cũng không tự cập nhật box đã tồn tại trên thiết bị. Không thay dữ liệu mà không có migration và chính sách bảo toàn mục người dùng đã chỉnh.

## Các mục ưu tiên đối chiếu

| Pāḷi | Nghĩa seed hiện tại | Vì sao cần rà | Câu hỏi cho người duyệt |
|---|---|---|---|
| `upādāna` | `cấp` | Có dấu hiệu sai dữ liệu/không tương ứng nghĩa thông dụng “clinging/appropriation”. | Chọn thuật ngữ theo ngữ cảnh: duyên khởi, thủ uẩn, nhiên liệu hay cách dùng khác? |
| `saḷāyatana` | `xúc` | Có vẻ lẫn với `phassa`; DPD mô tả đây là sáu sense bases. | Dùng “lục xứ”, “lục nhập” hay cách dịch nhất quán với bản kinh In4Up? |
| `āyatana` | `xúc` | Nghĩa xứ/cơ sở/phạm vi phụ thuộc ngữ cảnh; không nên đồng nhất với contact. | Cần giữ nguyên Pāḷi, dùng “xứ”, hay tạo mục đa nghĩa theo ngữ cảnh? |
| `āhāra` | `thức` | Có thể lẫn với `viññāṇa`; thuật ngữ có cả nghĩa thức ăn và bốn món nuôi dưỡng. | Chọn gloss tổng quát hay chỉ khóa trong cụm như “bốn loại vật thực”? |
| `passaddhi` | `an` | Gloss hiện quá ngắn, thiếu thành tố định danh khái niệm. | Có cần “khinh an”/“tịnh chỉ” hoặc phân biệt thân–tâm không? |
| `māra` | `tử thần` | Có nguy cơ thu hẹp nghĩa; DPD/corpus có nhiều cách dùng nhân cách hóa và khái niệm. | Có nên giữ “Māra/Ma” rồi chú giải theo câu thay vì khóa “tử thần”? |
| `upāsaka`, `upāsikā` | `U-bà-đắc`, `U-bà-đắc-ki` | Hình thức hiện tại có dấu hiệu lỗi/không nhất quán với thuật ngữ tiếng Việt quen dùng. | Chọn dịch nghĩa “cư sĩ nam/nữ” hay phiên âm theo chuẩn được dự án chọn? |
| `pātimokkha` | `Bát-nhạ-la` | Có dấu hiệu phiên âm bị sai hoặc thiếu thành tố. | Đối chiếu chuẩn phiên âm của bản dịch/ấn bản được In4Up sử dụng. |

Đây là **danh sách nghi vấn**, không phải khuyến nghị thay thế đã xác minh. DPD là Pāḷi–Anh và giúp nhận diện sắc thái/ngữ pháp; nó không tự quyết định thuật ngữ Việt của In4Up. Cần nêu nguồn (bản dịch, từ điển Pāḷi–Việt hoặc quyết định biên tập), ngữ cảnh và người duyệt cho từng thay đổi.

## Quy trình cập nhật an toàn

1. Duyệt các mục theo từng nhóm; ưu tiên các mục bị khóa toàn cục có nguy cơ đổi nghĩa câu.
2. Ghi nhận nghĩa thay thế, nguồn và ví dụ câu kinh trong bản review; không lấy một từ English duy nhất làm chuẩn Việt.
3. Nếu sửa: thêm test glossary/protect-token; giữ nguyên dữ liệu cá nhân; migrate seed theo ID/phiên bản, chỉ thay seed còn nguyên priority, không ghi đè mục user đã chỉnh.
4. Cho phép xem mục “đang chờ rà soát” trong UI quản lý, tránh âm thầm loại mục khỏi prompt/engine.
5. Kiểm tra bản dịch trong ngữ cảnh Nikāya/Vinaya/Abhidhamma và QA với người dùng có chuyên môn trước khi xem là glossary chuẩn.
