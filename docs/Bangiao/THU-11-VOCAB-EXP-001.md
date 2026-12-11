# THƯ 11 — HUB In4Up → agent In4Up: sửa phép mũ độ nhớ (2026-08-21)

> CẤP VIỆC: `VOCAB-EXP-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận

## Việc và bằng chứng

Tại HUB `023581b92c89483899058c11b7880dcef03d4064`, `lib/screens/memory_mode/models/memory_item.dart` tính `strength` bằng stage × 0,4 + accuracy × 0,3 + recency × 0,3. Recency dùng `_exp(-0.693 * hoursSinceReview / halfLife)`. Hàm `_exp` hiện cộng đa thức Taylor tới bậc 10, clamp 0..1 và chỉ trả 0 khi x < -10. Đối chiếu số học ở 7 chu kỳ bán rã: đa thức cho khoảng 0,628, trong khi exp(-0,693 × 7) khoảng 0,00782. Đó là **giá trị thành phần recency**, không phải toàn bộ strength. `seed` có half-life 1 giờ; các stage khác có chu kỳ riêng.

Owner đồng ý cấp riêng việc sửa phép mũ trước. Đây là lỗi tab Nhớ độc lập, không triển khai giao diện quãng nhớ `READ-RECALL-001`; việc đó chưa được cấp và cần chốt thang tín hiệu sau. Xem thêm `docs/Bangiao/DINH-CHINH-READ-RECALL-001.md`; khi tài liệu khác mâu thuẫn, thư này là phạm vi việc hiện tại.

## Phạm vi

1. Thay phép xấp xỉ sai bằng `dart:math` `exp` hoặc giải pháp chuẩn tương đương; giữ hệ số 0,693, trọng số, half-life của mỗi stage, cách lấy số giờ nguyên và clamp 0..1. Không đổi công thức thiết kế, các dữ liệu đã lưu hay lịch ôn. Phân tích trường hợp đồng hồ tương lai và `lastReviewedAt == null`, giữ hành vi an toàn hiện có. Nếu muốn thay chính sách, dừng xin HUB quyết định.
2. Khảo sát tất cả nơi dùng getter `MemoryItem.strength` và tác động số đang hiển thị: giá trị với dữ liệu cũ có thể thay đổi khi tính lại; ghi rõ trong PR. Không khẳng định mọi điểm số đều giảm. Không sửa hàm khác trùng tên nếu không thuộc lỗi này.
3. Không sửa nền shell, tab Đọc, ngưỡng màu hay thêm các tính năng mới. Không sửa README, KANBAN, hộp thư hoặc dòng AGENT-SYNC có sẵn; chỉ thêm dòng của mình theo luật.

## Nghiệm thu

- Test `MemoryItem.strength` dùng đầu vào kiểm soát thời gian hoặc dung sai tránh lỗi ranh giới do `DateTime.now()` và `difference().inHours`. Đối chiếu kết quả **strength đầy đủ** với công thức tính tay và `exp`; kiểm chưa ôn/null, thời điểm hiện tại, 1, 3, 5, 7, 9, 10 và hơn 14 chu kỳ bán rã, mọi stage, accuracy 0 và 1, thời điểm tương lai và clamp. Kiểm tính không tăng khi thời gian trôi với stage và accuracy cố định.
- Ví dụ bloom, accuracy = 1: 0 / 1 / 10 chu kỳ cho `1,0` / khoảng `0,85002` / khoảng **`0,70029`**; không dùng `0,60` ở mốc 10. Kiểm 7 chu kỳ để bắt lỗi cũ và test hồi quy các nơi hiển thị nếu phù hợp.
- Chạy `flutter analyze`, test liên quan và cổng CI trên SHA cuối; báo lệnh, exit code và số run. Nếu không có Flutter thì ghi **chưa kiểm**, không tuyên bố xanh. Kiểm trên máy thật và so trực quan trước/sau: **chưa kiểm**, gộp vào QA beta sau nghiệm thu, không build riêng để QA.

## Nhận việc

Đọc `docs/Bangiao/PROMPT-VOCAB-EXP-001.md`, kiểm ba lớp chống trùng theo `docs/project/MAILBOX.md`, chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-11-VOCAB-EXP-001.md` và `python3 tool/hop_thu.py --nhan VOCAB-EXP-001 --nhanh` với nhánh session thật. Thêm dòng AGENT-SYNC của mình, commit và push chứng nhận trước khi code; mở PR sớm. Dòng báo cáo đầu tiên: **EM NHẬN `VOCAB-EXP-001` — nhánh của mình**; PR khai danh tính đúng cổng trên nhánh thật. Không nhận nếu thấy có người đã nhận, card không còn proposed hoặc PR trùng.
