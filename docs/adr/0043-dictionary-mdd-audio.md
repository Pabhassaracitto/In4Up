# ADR-0043 — Âm thanh MDD theo thao tác người dùng

Trạng thái: thử nghiệm, cần CI/review và QA thiết bị/nguồn thật.

Chỉ trích tối đa bốn key duy nhất từ `<a href="sound://…">`, `<audio src>`
và `<source src>` trong audio; chỉ key MDD tương đối hợp lệ `.mp3`/`.wav`,
không theo URL/file/đường dẫn từ HTML. Mỗi nút của bài đọc duy nhất đúng bộ
qua MDD worker đã đăng ký, tối đa 2 MiB; không tải khi chưa bấm, không tự phát.
WAV giới hạn PCM 8/16 bit, mono/stereo, 8–48 kHz và 30 giây; MP3 kiểm tra
header và không quá 30 giây phát. Các định dạng khác, key/mẫu hỏng, nguồn
không đọc được được báo không phát được. Kiểm tra header không sandbox codec.

Chép bytes vào tệp tên cố định trong thư mục tạm riêng do app tạo, dùng
just_audio cho file này; không gửi key của HTML cho codec làm đường dẫn.
Sau kết thúc/dừng/hủy/đổi entry/revision/đưa app xuống nền, dừng hoặc bỏ kết
quả cũ, dispose player và dọn thư mục tạm best-effort. Trong cùng widget thao
tác sau chờ cleanup trước; backend/provider treo có thể giữ handle và chặn
cleanup, timeout không thể dừng một native call bị treo. OS kill có thể để
lại thư mục tạm, không tự xóa thư mục khác; không hứa xóa an toàn mọi trường
hợp. Không chạy trên web. Không tích hợp lựa chọn nguồn phát âm chung PRON-005
hay `DictEntry.audioPath`, không xử lý OGG/M4A, audio inline tự chạy hoặc file
rời. Không đọc clipboard, mạng, hay sửa MDD.

Synthetic tests kiểm key an toàn, header, MDD worker thật, hủy/cancel muộn,
widget nguồn đổi và transport mock; không dùng âm thanh có bản quyền. Chưa
chứng minh codec, audio focus/TTS cạnh tranh, xoay màn hình, SAF/revoke, áp lực
bộ nhớ hoặc ghi tệp tạm trên Android/iOS/desktop thật. Bong bóng tra từ nằm
ngoài phạm vi ADR; không xem tính năng này là nghiệm thu hoàn chỉnh.
