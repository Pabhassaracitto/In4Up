# ADR-0046 — Bong bóng tra từ Android (thử nghiệm)

Bổ sung service riêng không export; người dùng chủ động bật từ màn Từ điển,
được giải thích và tự cấp quyền overlay, có nút tắt trong app và notification
foreground. Service không tự khởi động lại, không dùng Accessibility, clipboard,
OCR, chụp màn hình hay mạng. Bong bóng kéo được; người dùng tự nhập từ/cụm từ,
bấm tra, xem bản rút gọn và cảnh báo lỗi/thiếu, bấm mở đầy đủ để về màn Từ điển.
Không tự đọc chữ được bôi chọn trong app khác; PROCESS_TEXT hiện hữu là đường
khác và không đồng nghĩa bong bóng. Không hứa overlay trên iOS/web/desktop.

Engine phụ chỉ chạy entrypoint lookup theo ADR-0045; không khởi singleton ghi
manifest. Mỗi lần tra đọc manifest, dùng SQLite đọc-only và resolver hiện có;
không ghi lịch sử trong bubble. Từ được lưu lịch sử nếu user mở trang đầy đủ.
Đóng popup/gõ từ khác làm vô hiệu kết quả cũ; timeout UI 15 giây cho retry,
không thể hủy truy vấn native bị treo. Chỉ cho một yêu cầu đang chạy; nếu I/O
treo phải tắt rồi bật lại bubble, không xếp hàng vô hạn. Trên Android 7 dùng loại overlay cũ TYPE_PHONE. Dừng service gỡ view
và destroy engine (không bảo đảm hủy I/O native).
`specialUse` foreground service Android 14+ cần khai báo Play Console/review;
permission notification bị từ chối hoặc quyền overlay bị thu hồi có thể làm
trải nghiệm khác nhau giữa phiên bản/ROM. Trả về full app qua PendingIntent có
thể bị hệ thống chặn khi chạy nền; nếu lỗi có thông báo. Không log từ tra.

Cần CI Flutter, Kotlin/manifest + APK và **QA máy Android thật**: khởi động lạnh,
nóng, quyền từ chối/thu hồi, notification, bàn phím, kéo/rotate/multi-window,
nhấn nhanh và kết quả cũ, đóng/kill, mở rộng/quay về app nguồn, low-memory,
locale, TalkBack và LAAD3/SAF. Không khẳng định chất lượng/release hoặc không
rò rỉ khi chưa đo; engine phụ tăng RAM, và manifest/DB không là snapshot atomic.
