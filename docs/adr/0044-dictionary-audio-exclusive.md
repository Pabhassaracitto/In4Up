# ADR-0044 — Chỉ một lượt phát MDD trong một isolate

Các bài khác nhau có thể mở cùng lúc. Một yêu cầu phát MDD mới trong cùng
isolate chờ hủy/dọn request trước (kể cả đang nạp file/player), rồi mới đọc và
phát; nút dừng, đổi entry, thay nguồn và background cũng hủy. Nếu request cũ
kẹt trong native I/O, request mới chờ, không tự bật chồng. Không có khóa giữa
nhiều engine/isolate hay với TTS/nhạc khác; audio focus thực cần QA thiết bị.

Nhận thêm `DictEntry.audioPath` khi là key MDD tương đối an toàn hoặc sound://;
không truy cập file rời hay URL từ trường này, vẫn giới hạn bốn key như
ADR-0043. Nếu key không có trong MDD, báo không phát được. Mọi giới hạn codec,
temp, 30 giây và rủi ro dọn sau kill tiếp tục áp dụng. Synthetic tests dùng
hai player giả và cancellation trong lúc prepare; không phải QA audio thực.
