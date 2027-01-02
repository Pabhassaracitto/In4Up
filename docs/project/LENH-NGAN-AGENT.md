# Lệnh ngắn cho Owner và agent In4Up

Đây là **quy ước hiểu tin nhắn**, không phải bot/lệnh shell hay cơ chế tự đánh thức. Owner gửi vào đúng phiên agent đang làm việc. Agent đọc `AGENTS.md`, quy tắc phiên hiện tại và PR/thư trước khi hành động; chỉ thực hiện trong quyền và nhánh của phiên đó. Không suy diễn lệnh ngắn là chấp thuận thay đổi phạm vi, xóa dữ liệu, merge, push nhánh khác hoặc phát hành.

## Bảng lệnh

| Owner gửi | Agent thực hiện |
|---|---|
| **HUB** | Tiếp tục việc hiện tại: tìm PR gắn với nhánh/session, đọc phản hồi mới nhất của Owner và HUB, thư gốc và bảng beta; kiểm chứng trạng thái trên SHA mới. Xử lý yêu cầu còn thiếu theo phạm vi đã giao, chạy kiểm tra phù hợp, sửa lỗi trong khả năng và báo kết quả. Nếu mình là HUB thì rà/điều phối PR đang được nói đến thay vì giả làm agent của nhánh khác. |
| **THƯ 51** | Chọn thư 51 làm ngữ cảnh: đối chiếu thư, mã việc, nhánh và PR liên quan; sau đó làm như `HUB` trong quyền của phiên. Thay `51` bằng số thư. Đối với **việc mới**, vẫn phải tuân thủ quy trình nhận việc trong `AGENTS.md`; không tự tạo việc trùng. |
| **PR 416** | Chọn PR #416 làm ngữ cảnh và làm như `HUB` trong quyền của phiên. Thay `416` bằng số PR. Chỉ chọn để đọc/rà, không tự chuyển sang nhánh PR khác hay coi là lệnh merge. |
| **BÁO** | Không sửa code. Báo ngắn: việc đã làm, SHA/nhánh, test hoặc CI **đã chạy** và kết quả, việc chưa làm/rủi ro, bước tiếp theo. Nếu hỏi toàn bộ beta thì dùng `BETA`. |
| **RÀ** | Không sửa code theo mặc định: rà việc/PR đang chọn, so với thư và phản hồi mới, tìm thiếu sót, hồi quy/cờ build, an toàn dữ liệu và bằng chứng test; báo mức độ và vị trí cụ thể. Có thể chạy kiểm tra không phá hủy. Không tự tuyên bố đã nghiệm thu. |
| **BETA** | HUB đối chiếu bảng beta với trạng thái PR, SHA, CI, tag/build và cờ build hiện tại; tóm tắt đã nhập/chưa nhập/rủi ro. Agent nhánh chỉ báo phần việc mình và thông tin xác minh được, không thay mặt HUB. Không build, phát hành hoặc nhập PR chỉ vì nhận lệnh này. |
| **TIẾP** | Tiếp tục tác vụ đang dở trong phiên; đọc lại trạng thái thực tế trước, không lặp thao tác đã chạy. Nếu không có tác vụ rõ ràng thì hỏi ngắn. |

Lệnh không phân biệt chữ hoa/thường; có thể kèm ý bổ sung, ví dụ `HUB #416`, `BÁO PR 416`, `RÀ THƯ 51`. Câu chỉ có `THƯ` hoặc `PR` mà không có số chỉ chọn việc hiện tại nếu phiên xác định được duy nhất; nếu không, hỏi một câu ngắn. Không đoán khi số thư, PR, dự án hoặc session mơ hồ. Các chỉ dẫn cụ thể mới hơn của Owner được ưu tiên trong phạm vi quy tắc hệ thống và an toàn.

## Bắt buộc khi thực hiện `HUB`, `THƯ N` hoặc `PR N`

1. Dùng trạng thái **hiện tại** của repo và GitHub: nhánh/SHA, base và head PR, bình luận mới, thư gốc và test/CI. Không coi bảng ảnh chụp là trạng thái sống: `docs/Bangiao/BETA-TONG-HOP-TRANG-THAI-PR.md` chỉ là điểm bắt đầu; kiểm ngày/SHA và đối chiếu trực tiếp. Nếu thư/PR chưa nằm trong checkout, dùng nguồn GitHub được phép; không yêu cầu Owner chép lại những gì agent có thể đọc.
2. Giữ chức năng, đường vào, dữ liệu, cài đặt, cờ build và mặc định cũ; đối chiếu trước–sau và hợp nhất cả hai phía. Nếu có nguy cơ mất dữ liệu, rò rỉ hoặc thay đổi hành vi ngoài phạm vi, dừng phần nguy hiểm, báo cụ thể. Không coi CI xanh hoặc code hiện diện là chức năng người dùng chắc chắn nhìn thấy.
3. Test phù hợp và báo **đúng SHA/lệnh/job** với trạng thái pass, fail, skipped hoặc chưa chạy. Phân biệt tác giả báo với HUB đã rà; nêu giới hạn không kiểm được. Không bịa kết quả, không bỏ qua lỗi hoặc nới test chỉ để xanh.
4. QA thiết bị được gom vào **beta tổng hợp**, không yêu cầu Owner nghiệm thu từng nhánh. Điều này không bỏ qua kiểm tra tự động, an toàn dữ liệu hoặc rà cây hợp. Nano theo quyết định hiện tại để beta sau; beta tổng hợp không đồng nghĩa main/stable.
5. Báo tối giản: **Đã làm · Bằng chứng · Còn lại/Chặn · Bước tiếp theo**. Nếu không có quyền truy cập PR/môi trường, nói rõ và yêu cầu đúng thứ cần thiết. Một bình luận trên PR không đảm bảo agent khác được kích hoạt.

## Ví dụ Owner dùng hằng ngày

- Vào đúng agent đang làm thư 51 → gửi `HUB`.
- Vào phiên mới nhưng biết PR → gửi `PR 416`; nếu phiên cố định nhánh khác, agent sẽ rà/báo thay vì tự chuyển nhánh.
- Muốn xem kết quả, không sửa tiếp → gửi `BÁO`.
- Muốn HUB xem toàn bộ chuẩn bị phát hành → gửi `BETA`.

Tài liệu này áp dụng khi agent đã đọc được phiên bản kho có tài liệu. Nhánh cũ/phiên cũ chưa đồng bộ có thể chưa biết quy ước: lần đầu gửi `HUB — đọc docs/project/LENH-NGAN-AGENT.md` hoặc liên kết GitHub tới tài liệu, sau đó dùng lệnh ngắn.
