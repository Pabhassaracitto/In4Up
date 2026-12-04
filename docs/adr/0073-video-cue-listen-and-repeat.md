# ADR-0073 — Nghe câu mẫu để tự nhại trong video local

- Trạng thái: **đề xuất, chờ code review và QA thiết bị**.
- Bổ sung ADR-0069: thêm bước nghe mẫu để tự luyện, chưa phải bộ shadowing đầy đủ.

## Quyết định

Bảng học câu có nút nghe lại đúng khoảng thời gian của cue đã chọn trên chính
`VideoPlayerController` đang mở, rồi dừng tại cuối cue. Người dùng có thể dừng
sớm hoặc nghe lại để tự nhại. Không mở nguồn thứ hai, không sao chép video, không
thay subtitle, transcript, tốc độ hay A–B đã chọn. Tạm ngưng logic tua vòng A–B
trong lúc bảng học đang sở hữu player; sau khi đóng bảng trả lại logic cũ và
để video tạm dừng. Khoảng không hợp lệ hoặc lỗi player được báo, không phát
phần còn lại cố ý. Phát/dừng/đóng tuần tự; đóng trong lúc seek không được phát
muộn. Đồng hồ chính là vị trí của player; timeout dự phòng theo tốc độ dừng
playback nếu plugin ngừng gửi vị trí, có thể trễ theo độ phân giải player/plugin.

Đây mới là **nghe và tự nhại**, UI nói rõ chưa có ghi âm/chấm. Không khởi tạo
micro, engine STT hay `ShadowingProvider` toàn cục; tránh tranh quyền player
Nghe và làm ảnh hưởng phiên nhận diện video. Các thành phần Shadowing hiện tại
sở hữu audio/nguồn/ghi âm riêng, không thể gắn nguyên widget vào video mà vẫn
bảo đảm lifecycle. Việc tích hợp ghi âm, nghe lại và phản hồi STT cần thiết kế
lifecycle/tệp tạm, quyền riêng tư, điều phối với STT và QA riêng.

## Kiểm chứng và giới hạn

Test fake transport cho cue hợp lệ/không hợp lệ, ngưỡng dừng, replay, lỗi,
stop/close trong khi seek, timeout và wiring UI. Chưa xác minh độ chính xác
ranh giới, seek không chính xác của codec, video dài, tốc độ thay đổi, content
URI, mất focus, nền/thoát, A–B cũ và plugin thật trên Android/iOS. Không coi
bước này là hoàn thành shadowing, QA thiết bị hay sửa lỗi văng Whisper.
