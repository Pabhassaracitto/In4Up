# PLAN-055 — Live Cabin: tạo môi trường ngôn ngữ có thể xem và nghe lại

- **Trạng thái:** doing — P0–P3 có các lát cắt triển khai nhưng chưa nghiệm thu thiết bị. Có overlay micro/hệ thống, xem lại, bản thử nhập WAV, bài luyện tự hiện đáp án và quản lý bản ghi từng phiên. Vẫn thiếu kiểm chứng thiết bị, khả năng tiếp cận, một số tính năng P1/P3, kiểm chứng cache/đồng thời và spike tách TTS; không coi kế hoạch là hoàn tất.
- **Nguồn:** người sở hữu, 2026-11-29; khảo sát mã trên nhánh `arena/bff364cb-in4up`, nền `12fb224`.
- **Mục tiêu:** đưa âm thanh từ micro, âm thanh hệ thống và về sau tệp ghi âm vào một vòng học: nghe → thấy câu nguồn và câu đích → nghe lại → chủ động ôn tập. Người học chọn ngôn ngữ nguồn và đích; không mặc định tiếng bản xứ là ngôn ngữ nguồn hay ngôn ngữ đích.

## 1. Khảo sát hiện trạng và khoảng trống

- Tại nền `12fb224`, `live_caption_bubble.dart` là bong bóng **trong ứng dụng**, dùng `shouldShowBubble` cho phiên đang nghe hoặc tạm dừng, không riêng nguồn hệ thống. Hiện chỉ chọn một đoạn để hiển thị (ưu tiên bản dịch), viền xanh lá và tự thu gọn sau 5 giây. Không nên nhầm nó với cửa sổ nổi trên ứng dụng khác.
- Tại nền `12fb224`, `live_cabin_screen.dart` có lựa chọn nguồn hệ thống và chip bong bóng toàn hệ thống cho nguồn đó; `_ensureOverlayPermission` hiện chỉ xét nguồn hệ thống. Cần mở đường điều khiển overlay tương ứng cho micro, không chỉ bỏ điều kiện trong UI.
- Tại nền `12fb224`, `stts_cabin_service.dart` nối nguồn hệ thống với Sherpa, overlay Android/Windows, lịch sử và `replayCaption` (TTS câu dịch; nếu chưa có dịch thì đọc nguồn). Logic overlay hiện ưu tiên dòng dịch trước dòng nguồn và có thể ghép bản dịch vừa hoàn tất với partial mới hơn — cần thiết kế lại ghép cặp. Android overlay hiện gắn vào service thu hệ thống; Windows có adapter cửa sổ nổi. Xem thêm ADR-0039 và phần cập nhật tích hợp của ADR; không dựa vào các câu trạng thái cũ trong ADR đã được cập nhật sau đó.
- Phiên đã lưu (`cabin_session.dart`, `cabin_sessions_screen.dart`, recorder/save sheet) đã có câu nguồn, câu dịch, mốc bắt đầu và ngôn ngữ theo câu tùy chọn; mốc kết thúc chưa có trong `CabinTranscriptEntry`. Có thể tận dụng nhưng không được hứa phát chính xác trọn một câu chỉ từ mốc bắt đầu. Màn live đã có nút đọc lại; kiểm tra và mở rộng trải nghiệm phiên đã lưu thay vì xây kho trùng lặp.
- Có cảnh báo khuyên dùng tai nghe. Với nguồn hệ thống, cơ chế chặn phản hồi TTS đang làm im đầu vào/ghi âm trong lúc đọc: sẽ có khoảng mất nội dung, không phải loại bỏ phản hồi mà vẫn giữ nguyên mọi âm thanh.

## 2. Nguyên tắc học tập và thiết kế

1. **Đầu vào dễ hiểu, vừa sức:** giữ âm gốc và ngữ cảnh, ghép bản dịch có thể kiểm tra/chỉnh sửa; giảm hỗ trợ theo lựa chọn của người học, không che bản dịch tự động khi họ còn cần. Đầu vào được nhận diện/dịch máy có thể sai, không trình bày như chân lý.
2. **Chữ + âm thanh hỗ trợ liên kết hình thức–nghĩa**, nhưng nghe thụ động hoặc nhìn hai dòng không bảo đảm ghi nhớ hay tạo được môi trường bản xứ thật. Phát câu dịch bằng TTS là âm thanh tổng hợp, phải ghi rõ, không gọi là bản ghi người bản xứ.
3. **Truy hồi chủ động và ôn giãn cách** là giả thuyết thiết kế: người học nghe/đoán rồi hiện đáp án, tự đánh giá, nghe lại theo nhu cầu. Không đưa ra cam kết hiệu quả thần kinh hay trộn các điểm SM-2 Hiểu–Nghe–Đọc của dự án. Thử nghiệm với người học trước khi kết luận.
4. **Tải nhận thức thấp:** bong bóng là lớp nhìn nhanh; lịch sử, chỉnh sửa, luyện tập và quyền riêng tư ở màn đầy đủ. Trạng thái chờ, sai và bị mất âm phải nhìn thấy được.

## 3. Hợp đồng trải nghiệm bong bóng — P0

### 3.1 Hai nguồn và hai loại bong bóng

- Micro **và** hệ thống đều có thể bật bong bóng trong app. Trên nền tảng hỗ trợ, người dùng có thể bật **bong bóng toàn hệ thống** cho cả hai nguồn; thể hiện rõ nó khác bong bóng trong app. Không yêu cầu MediaProjection chỉ để hiển thị overlay của micro.
- Ưu tiên Android và Windows theo nền hiện có; Android có quyền hiển thị trên ứng dụng khác, thu hệ thống còn cần consent MediaProjection và phụ thuộc ứng dụng nguồn cho phép capture; Windows phụ thuộc endpoint/loopback và cửa sổ topmost. Kiểm tra phiên bản, engine và thiết bị thật; không hứa overlay toàn hệ thống trên iOS, web hay nền tảng khác nếu chưa hỗ trợ. Ở nơi không hỗ trợ, nói rõ và dùng bong bóng trong app nếu khả dụng; không âm thầm đổi nguồn âm.
- Xin từng quyền đúng lúc, giải thích mục đích; từ chối/thu hồi phải có trạng thái dễ hiểu, cho tiếp tục nghe không có overlay nếu khả thi. Start/pause/resume/stop, đổi tab, lỗi, hủy consent, đóng app hoặc detach phải không bỏ rơi cửa sổ hay service. Điều phối hai loại bong bóng để không vẽ trùng; chỉ ẩn bong bóng trong app khi overlay ngoài **thực sự** mở thành công.

### 3.2 Hai dòng vào → ra

- Khi bong bóng hiển thị nội dung, luôn dành **đúng hai dòng phụ đề**: dòng 1 nguồn/vào, dòng 2 dịch/đích, cả hai dùng sắc xanh tinh tế khác độ nhấn, tương phản đủ đọc trên nền tối/sáng. Nhãn ngôn ngữ và điều khiển không thay thế hai dòng. Khi chưa nhận được câu/dịch, vẫn giữ dòng với trạng thái chờ ngắn, không dùng bản dịch cũ.
- Hai dòng là hai hàng giới hạn một dòng/hàng; văn bản dài rút gọn có dấu, chạm mở bản đầy đủ trong lịch sử. Hỗ trợ chữ lớn, screen reader, vùng chạm đủ lớn, hướng chữ RTL/CJK, không dựa vào màu để phân biệt. Kiểm thử độ tương phản theo WCAG AA cho cỡ chữ thực tế; người dùng chọn độ lớn/độ mờ nếu cần.
- Không tự thu gọn thành biểu tượng làm mất hai dòng khi người dùng đang cần đọc: mặc định giữ hiển thị; chỉ thu gọn/ẩn theo thao tác rõ ràng của người dùng hoặc một tùy chọn tự thu gọn **tắt mặc định**. Khi biểu tượng được thu gọn theo lựa chọn, chạm mở lại hai dòng; có cách đóng và mở lại, kéo vị trí và tránh che điều khiển hệ thống.

### 3.3 Cơ chế thông minh, có thể dự đoán

- Mỗi phiên có generation ID, mỗi đoạn có ID và revision; gắn bản dịch vào đúng `(session, đoạn, revision, ngôn ngữ nguồn/đích)` đã gửi. Partial mới hiển thị nguồn + «đang dịch», không lấy bản dịch của đoạn khác; kết quả đến trễ hoặc của phiên cũ không ghi đè cặp mới. Lưu câu đã chốt vào lịch sử ngay cả khi bản dịch đến muộn; trạng thái lỗi/đợi có thể thử lại. Thử cả đổi hướng ngôn ngữ giữa phiên và stop trong lúc dịch.
- Giảm nhấp nháy bằng debounce cập nhật partial, giữ bản chốt đủ lâu để đọc nhưng không che mất câu mới; các ngưỡng thời gian là tham số cần thử nghiệm, không xem là số liệu tối ưu đã chứng minh. Không tự đổi ngôn ngữ hoặc phát âm mà người dùng chưa chọn.
- **Quyết định của chủ 2026-11-29:** khi không phát câu dịch, ưu tiên ghi liên tục; nếu bật phát, chủ chấp nhận có thể gián đoạn, nhưng yêu cầu tìm cách vừa phát vừa ghi trọn vẹn. TTS chỉ tự phát khi người dùng bật; nhắc **khuyến khích tai nghe**, không bắt buộc. Mục 3.4 là hướng nghiên cứu ưu tiên, chưa được triển khai hay chứng minh trên thiết bị.

### 3.4 Spike: phát TTS mà vẫn thu được nguồn

- **Nguồn micro:** tai nghe giúp hạn chế TTS từ loa đi vào micro; tiếp tục ghi mic trong lúc phát và thử echo cancellation nếu thiết bị/engine hỗ trợ. Tiếng lọt tai nghe, tiếng loa ngoài, vị trí micro và độ trễ vẫn có thể gây phản hồi hoặc làm nhận dạng sai; không hứa loại sạch hoàn toàn. Thiết bị thật và nguồn STT khác nhau phải được thử riêng.
- **Âm thanh hệ thống Android:** khảo sát `AudioPlaybackCaptureConfiguration` loại UID của In4Up hoặc chính sách không cho capture đối với luồng TTS; xác minh giọng TTS phát từ UID/tiến trình nào trên từng engine. Loại UID In4Up cũng có thể loại âm thanh người dùng muốn thu nếu chính In4Up phát nó; TTS chạy ở dịch vụ bên ngoài có thể không bị loại. Capture còn phụ thuộc usage, chính sách của app nguồn và phiên bản/thiết bị. Cần đo thực tế, không khẳng định API này luôn tách được mọi giọng.
- **Âm thanh hệ thống Windows:** khảo sát process loopback có khả năng loại tiến trình phát TTS, khi phiên bản Windows và cấu trúc tiến trình cho phép; hoặc định tuyến TTS sang endpoint khác với endpoint loopback. TTS qua dịch vụ/tiến trình khác, app nguồn cùng tiến trình bị loại, cấu hình thiết bị và khả năng nghe cả hai luồng là những giới hạn phải đo. Không hứa WASAPI loopback theo endpoint hiện tại tự tách được TTS.
- Khi tách nguồn được xác minh, recorder nhận PCM nguồn liên tục trong lúc phát TTS; STT cũng không được bỏ mất âm trong khoảng đó. Nếu không tách tin cậy, giữ fallback chống vòng lặp hiện có: khi TTS được bật, có thể mute đầu vào, báo và đánh dấu đoạn mất; khi không phát, không chủ động mute vì TTS. Không âm thầm cho âm TTS vào bản thu rồi nói là ghi trọn nguồn. Có thể cho người học chủ động nghe câu dịch sau khi dừng phiên để tránh gián đoạn.
- **Nguồn kỹ thuật đã rà (chưa phải kết quả thiết bị):** [Android playback capture](https://developer.android.com/media/platform/av-capture) và [Builder](https://developer.android.com/reference/android/media/AudioPlaybackCaptureConfiguration.Builder) cho phép lọc UID/usage, nhưng không thể kết hợp matching và exclude trong cùng nhóm; policy của player/ứng dụng và usage quyết định có được thu. [Microsoft Application Loopback sample](https://learn.microsoft.com/en-us/samples/microsoft/windows-classic-samples/applicationloopbackaudio-sample/) mô tả exclude cây process trên Windows build 20348+ và capture không ràng buộc endpoint như loopback hiện tại. Cần xác minh TTS thực sự thuộc UID/PID nào và tránh loại nguồn In4Up cần thu; không tự thay capture path khi chưa đo và code review.
- **Kiểm chứng spike:** phát một nguồn thử có tín hiệu/mốc liên tục đồng thời TTS; đối chiếu waveform/thời lượng bản thu với nguồn tham chiếu, kiểm tra transcript có bỏ sót/ghi lặp TTS, thử headphone/loa và từng engine, app nguồn, endpoint; ghi kết quả + giới hạn thiết bị, sau đó mới chọn kiến trúc và làm ADR/review. Không dùng tai nghe như bảo đảm loại trừ hoàn toàn phản hồi.

## 4. Lộ trình thực hiện đề xuất

| Pha | Phạm vi và thứ tự | Kết quả nghiệm thu |
|---|---|---|
| **P0 — bong bóng đáng tin cậy** | Thống nhất model trạng thái/cặp caption; UI 2 dòng xanh; overlay micro Android/Windows độc lập với capture; permission, vòng đời và chống phản hồi. Tận dụng overlay hệ thống hiện có, đánh giá lại hợp đồng Android/Windows. | Cả 2 nguồn có thể bật/tắt overlay trên các nền tảng được hỗ trợ; không ghép sai câu, không có overlay mồ côi; từ chối quyền có fallback rõ; trường hợp unsupported có thông báo. Test + QA §6. |
| **P1 — xem/nghe lại theo câu** | Mở rộng lịch sử live và phiên đã lưu: tìm/lọc, chọn, sửa, sao chép, xóa theo câu; nghe bản ghi nguồn từ mốc câu và nghe TTS câu đích riêng, chọn giọng/tốc độ phù hợp; lặp theo yêu cầu, nhắc tai nghe. | Phiên mới và phiên cũ mở lại sau restart; từng nút đúng nguồn/đích/ngôn ngữ, báo rõ nếu thiếu âm thanh hoặc giọng. Dữ liệu cũ thiếu end timestamp: phát từ offset và cho dừng thủ công hoặc chặn bằng mốc kế tiếp khi hợp lệ; không khẳng định đó là ranh giới câu chính xác. |
| **P2 — ghi âm/tệp bên ngoài** | P0/P1 đã hỗ trợ micro nghe loa ngoài; bổ sung nhập tệp người dùng chọn → kiểm tra định dạng/dung lượng → STT theo đoạn → dịch → timeline có thể sửa/xem lại. Khảo sát và tái dùng pipeline import/STT file hiện có trước khi viết mới. | Có tiến trình/hủy/khôi phục an toàn, báo thiếu model/quyền/bộ nhớ hoặc lỗi; bảo toàn tệp gốc và mốc thời gian. Chỉ cam kết offline cho cặp ngôn ngữ/engine thực sự hỗ trợ; nếu dùng dịch vụ mạng phải xin đồng ý và nêu dữ liệu gửi đi. |
| **P3 — luyện tập và ôn tập** | Từ câu đã lưu: nghe–đoán–hiện đáp án, chỉ đích/song ngữ, lặp/shadowing tùy chọn, đưa câu/từ vào công cụ ôn hiện có kèm link về phiên và timestamp. | Người học tự chọn, chủ động tự đánh giá; quay lại đúng nguồn/mốc; không tự chấm hoặc gộp SM-2 các kỹ năng. Đo bằng thử nghiệm nhỏ trước khi mở rộng. |

Đây là **thứ tự ưu tiên**, không phải lịch phát hành hay cam kết tất cả nền tảng. P1 có thể bắt đầu bằng transcript chữ nếu không có file WAV; bản thử P2 đã được bắt đầu trước khi P0/P1 nghiệm thu và chưa được xem là sẵn sàng phát hành. P3 vẫn chờ đánh giá các pha trước. Các quyết định kiến trúc khi triển khai cần ADR/code review theo `AGENTS.md`, không ghi một đề xuất chưa được chấp thuận thành quyết định đã ban hành.

### P2 — bản thử đang phát triển (chưa nghiệm thu)

Từ danh sách phiên có thể chọn WAV PCM 16-bit, 16 kHz mono, tối đa một giờ và 512 MiB; định dạng chặt hơn vì bộ chuyển đổi STT hiện không chuyển WAV trước khi gọi backend desktop. Dùng Whisper offline theo ngôn ngữ nguồn và dịch theo cấu hình hiện tại sau hộp thoại cảnh báo văn bản có thể gửi trực tuyến. Giữ WAV mặc định tắt cho thao tác nhập; bật mới sao chép vào phiên. Transcript ghi theo mốc bắt đầu, câu dịch lỗi để trống để sửa lại. Hủy hợp tác, có thể chờ tác vụ đang chạy. Tệp gốc không bị sửa hoặc xóa; kiểm tra SHA-256 trước khi công bố phiên.

Có lựa chọn **xóa thủ công sau xác nhận** đối với thư mục nhập dở có marker và chưa có metadata; loại trừ các import đang chạy trong tiến trình và phiên đã công bố. Trước khi thêm marker, nếu app chết ngay sau khi tạo thư mục có thể để lại thư mục rỗng. Picker, bộ cắt chunk và pipeline STT vẫn có thể tạo cache ở nơi khác: cần kiểm chứng trên từng nền tảng và không xóa cache dùng chung một cách mù quáng. Không suy ra transcript đầy đủ vì engine có thể bỏ qua chunk lỗi hoặc trả kết quả từng phần. Sau rebase lên `4479ce5`, import dùng file session STT độc lập (hàng đợi Whisper vẫn dùng mutex chung); hủy tác vụ chờ/giữa chunk không gửi lệnh hủy tới singleton Nghe. Vẫn cần thử đồng thời và hủy trên thiết bị thật; native đang chạy có thể phải chờ hoàn tất.

### P3 — bài luyện cơ bản (chưa nghiệm thu)

Từ kết quả tìm trong màn xem lại, mở bài luyện với từng câu có cả nguồn và dịch, ẩn/hiện nguồn, chủ động hiện/ẩn đáp án, chuyển câu trước/sau, phát lại WAV từ mốc (tiếp tục phát cho đến khi dừng) và đọc bản dịch bằng TTS giọng máy. Có tùy chọn lặp từ mốc tới mốc kế tiếp trong toàn timeline hoặc hết bản ghi; đây chỉ là ranh giới gần đúng, cần QA playback trên thiết bị. Không có chấm điểm hay ghi lịch SM-2; dữ liệu và mốc gốc không bị thay đổi. Chưa nối chuyển câu/từ vào công cụ ôn, chưa tích hợp shadowing ghi âm hay thử nghiệm người học.

## 5. Dữ liệu, riêng tư và an toàn

### 5.1. Tiết kiệm dung lượng khi mở Cabin thường xuyên

**Hiện có:** trước khi bắt đầu, người dùng có thể vào `Cài đặt lưu phiên` và tắt `Ghi âm khi dịch (engine Offline)`; nhận dạng/dịch vẫn có thể chạy và recorder vẫn ghi journal văn bản vào đĩa. Khi đang có recorder, biểu tượng trạng thái không mở cài đặt, vì vậy đặt lựa chọn trước phiên. Cài đặt ghi âm mặc định hiện là bật, `Tự lưu khi dừng, không hỏi` mặc định tắt. Trong sheet cuối phiên có `Giữ ghi âm`: bỏ chọn rồi lưu sẽ xóa WAV theo cơ chế hiện có nhưng trong suốt phiên trước đó WAV vẫn đã chiếm dung lượng tạm; app bị tắt ngang có thể để lại phiên khôi phục/chưa lưu. Engine hệ thống hiện chỉ hỗ trợ lưu text theo logic `canRecordAudio`.

WAV hiện tại mặc định PCM 16 kHz, mono, 16-bit: khoảng 32.000 byte/giây, **115,2 MB/giờ** (chưa tính metadata, transcript, bản sao), tùy thời gian thực sự được ghi. Định dạng nén trong cài đặt chưa khả dụng. Tắt ghi âm không xóa các phiên cũ, không đồng nghĩa không ghi transcript, và không thể nghe lại **bản gốc đã không thu**; vẫn có thể dùng TTS cho chữ nếu engine/giọng khả dụng.

**Đã thêm:** danh sách phiên hiển thị dung lượng các file trong thư mục phiên và cho xóa riêng WAV sau xác nhận khi vẫn có journal; bản sao trong Nghe hoặc đã xuất không bị xóa. Tùy chọn không giữ văn bản nay xóa cả journal lẫn TXT/LRC; không thay đổi mặc định cài đặt.

**Đề xuất cho các pha sau, chưa triển khai:**
- Cho chọn rõ trước phiên: `Chỉ nghe/dịch` (không lưu âm, chính sách text giải thích riêng), `Lưu chữ` và `Lưu cả âm + chữ`; hiển thị trạng thái đang ghi và dung lượng ước tính/còn trống. Không thay đổi mặc định đã chốt hoặc thiết lập hiện có của người dùng khi chưa được chủ duyệt.
- Trường hợp cần giữ vài khoảnh khắc: khảo sát nút lưu đoạn từ khi bấm, hoặc bộ đệm vòng có giới hạn thời gian/dung lượng và chỉ lưu khi chủ động bấm. Cần giải thích sẽ không khôi phục được thời điểm trước phạm vi bộ đệm; không âm thầm lưu lâu dài, quy định rõ RAM/đĩa, quyền riêng tư và xử lý khi app đóng.
- Trang quản lý hiển thị dung lượng từng phiên, cho người dùng lọc và xóa có xác nhận, kiểm tra cả phiên gián đoạn và các bản sao đồng bộ sang Nghe. Không tự xóa phiên đã lưu; nếu đề xuất dọn tệp tạm theo tuổi/hạn mức thì phải có đồng ý, xem trước, bảo vệ phiên khôi phục/chưa quyết định và cơ chế an toàn khi app đang ghi.
- Cảnh báo dung lượng thấp, dừng ghi an toàn và báo rõ, không tuyên bố bản ghi đầy đủ nếu lỗi; cân nhắc nén khi có codec phù hợp, sau đánh giá chất lượng, chi phí, hỗ trợ và tương thích. Kiểm thử tắt/bật, restart, dung lượng thấp, xóa bản sao, khôi phục và không ảnh hưởng nhận dạng.

### 5.2. Toàn vẹn dữ liệu

- Xem lại schema `CabinTranscriptEntry`/journal: nếu cần end offset, trạng thái dịch, revision, nguồn gốc âm thanh hay khoảng mất dữ liệu, thêm trường **tùy chọn** và version/migration tương thích ngược; câu cũ không có ID/ngôn ngữ/mốc cuối vẫn mở được. Kiểm thử pause/resume, lỗi ghi và khôi phục phiên. Giữ mốc theo thời gian của tệp thực tế, không cộng thời gian pause nhầm.
- Chỉ ghi âm/lưu khi có lựa chọn rõ; giải thích nơi lưu, thời hạn, cách xóa phiên, chữ và tệp âm thanh, kể cả tệp nhập/cache. Không log transcript/PCM/token. Thu âm người khác hoặc âm thanh có bản quyền cần người dùng có quyền và tuân thủ pháp luật; nguồn DRM/app cấm capture có thể im lặng.
- Thông báo engine offline/online, loại dữ liệu và chi phí nếu có trước khi gửi mạng. Không giả định chất lượng STT, bản dịch hay TTS đồng đều theo ngôn ngữ; cho sửa và phân biệt âm nguồn thật với giọng tổng hợp.

## 6. Kiểm thử và tiêu chí phát hành

- **Unit/integration:** hai nguồn × overlay bật/tắt; matching ID/revision, partial cập nhật, dịch trả ngược thứ tự, swap ngôn ngữ, phiên bị hủy/lặp lại; quyền bị từ chối/thu hồi, lỗi native, close nhiều lần, start/stop race; playback TTS/PCM gate và khoảng khuyết; migration journal cũ/mới, tìm/sửa/xóa/seek và import hủy giữa chừng. Dùng fake engine và native channel để kiểm hành vi, không chỉ test tìm chuỗi mã nguồn.
- **Widget/accessibility/i18n:** đúng hai hàng kể cả chờ và lỗi; không nhân đôi overlay; dòng dài, scale chữ, screen reader, bàn phím, tương phản, RTL/CJK. Mọi chuỗi chrome mới theo quy tắc locale dự án; không fallback sang tiếng Việt với locale khác.
- **Thiết bị thật:** Android 10 và bản mới, quyền overlay và MediaProjection tách biệt, app nguồn cho phép/chặn capture, chuyển app, pause/resume và tắt đột ngột; Windows endpoint thay đổi/mất thiết bị, overlay trên ứng dụng khác, mic và loopback, tai nghe và loa. Xem `docs/ci/cabin-system-audio-manual-qa.md`; native CI chỉ chứng minh build/test tự động, không thay thế nghiệm thu phần cứng.
- **Chất lượng/đo lường:** đo latency từ cuối câu đến bản dịch, tỉ lệ cặp đúng và số khoảng âm bị gate trên tập thử có timestamp; so sánh trước/sau trên cùng máy và công khai các lỗi. Thử với người học ở mức trình độ khác nhau: đọc được hai dòng, tìm/nghe lại câu và nhận biết câu dịch tổng hợp. Thống nhất ngân sách latency và ngưỡng chấp nhận theo thiết bị/engine sau baseline; không tự đặt con số như kết quả đã đo.
- Mỗi pha chỉ coi là hoàn tất sau review, CI phù hợp và QA thiết bị, ghi rõ nền tảng/giới hạn còn lại.

## 7. Đề xuất cần chủ sản phẩm xác nhận trước triển khai

1. Ưu tiên Android + Windows trước, các nền tảng khác chỉ bong bóng trong app khi chưa có hỗ trợ toàn hệ thống?
2. Mặc định giữ hai dòng luôn hiện và tự thu gọn chỉ khi người học chủ động bật tùy chọn — phù hợp không?
3. P1 ưu tiên nút **nghe bản ghi nguồn** và **TTS bản dịch** riêng, sau đó mới P2 nhập tệp và P3 bài luyện?
4. **Đã trả lời 2026-11-29:** không phát thì ưu tiên ghi âm; khi phát, gián đoạn có thể chấp nhận nhưng cần khảo sát cách phát mà vẫn ghi trọn vẹn (§3.4).


## 8. Bàn giao sang Live Cabin second — 2026-11-29

- Nhánh tiếp tục: `arena/a8b63361-in4up`, nền 251e `051d56ab` (bao gồm Tipiṭaka #242).
- Nguồn bất biến: [PR #238](https://github.com/Pabhassaracitto/In4Up/pull/238), head `10019490085dbe3213724d937e095cce04b86b42`.
- Content-sync chỉ phần chênh PLAN-055 giữa nền tích hợp `5aa716fe` và head nguồn; áp dụng ba chiều để giữ các cập nhật mới của nền, gồm bản dịch Tipiṭaka. Không mang merge commit của PR cũ vào lịch sử nhánh mới, không rewrite hay force-push nhánh nguồn.
- Giữ nguyên yêu cầu **rebase and merge** cho PR kế tiếp; không thay bằng squash/merge commit. Chưa cho phép merge: CI nhánh mới và review/QA thiết bị vẫn là các cổng riêng.
- Giới hạn và phần chưa triển khai trong các mục trên vẫn có hiệu lực; việc chuyển nhánh không đồng nghĩa hoàn tất P0–P3 hay đã nghiệm thu thiết bị.


## 9. Sau PR #243 — snapshot ôn tập và an toàn playback (đang review)

Nhánh `arena/0596a382-in4up`, nền `88e82430`. Từ màn xem lại hoặc bài luyện,
người dùng chủ động xác nhận tạo bản sao văn bản vào Thuộc Lòng; không sao chép
âm thanh và không tự đánh giá. Ngôn ngữ theo từng câu được giữ; mở lại bản sao
đã có không ghi đè chỉnh sửa hay lịch FSRS. Xóa phiên nguồn không xóa bản sao.
Nút về nguồn trong Active Recall mở đúng phiên và câu (ID, hoặc mốc cho journal
cũ không ID), không tự phát. Có thể xem lại toàn bộ phiên. Thiếu phiên/câu trên
thiết bị thì báo rõ, không mở nhầm câu gần đó. Anchor được lưu cùng item khi sync;
âm thanh Cabin không tự đồng bộ. Xem ADR-0053 (đề xuất chờ review).

Hàng đợi playback cho review/practice vô hiệu hóa load cũ ngay khi có yêu cầu
mới/dừng/chuyển câu/rời màn; kiểm tra sau các await, reset clip cũ trước lần phát
mới. Không hứa hủy được native call đang chạy hay dừng mọi TTS của toàn app.

Kiểm thử mới: queue với load giả bị trì hoãn, stop/dispose/lỗi; snapshot idempotent,
JSON/copyWith, giữ lịch ôn, journal thật với tombstone/câu cùng mốc/nguồn bị xóa.
Chưa có SDK Flutter local; cần CI xác nhận. QA thiết bị, shadowing ghi âm, chuyển
từ riêng lẻ sang kho từ, isolation TTS, cache/low-storage và accessibility vẫn mở.


## 10. Sau PR #244 — từ/cụm từ và mốc cuối STT (đang review)

Nhánh `arena/8f353863-in4up`, nền `f2c66992`. Từ màn xem lại (menu Thêm) hoặc
bài luyện, người dùng mở hộp lưu từ/cụm, xem/copy câu nguồn và nhập đúng đoạn cần
lưu (tối đa 120 UTF-16 code unit; hỗ trợ CJK/RTL). Chỉ sau khi xác nhận ở sheet
chi tiết mới lưu qua VocabularyProvider hiện có. Không tự dùng bản dịch cả câu
làm nghĩa của từ, không tự chấm/ghép ba kỹ năng. Lưu ngôn ngữ từng câu, văn cảnh,
range của từ và anchor phiên/câu/mốc. Nút về nguồn trong UnifiedKnowledgeSheet
mở lại đúng câu; chưa highlight riêng range từ. Từ và văn cảnh được giữ độc lập
khi xóa Cabin, tuân theo cấu hình đồng bộ từ vựng hiện có, không sao chép audio.

Nhập WAV giữ endMs từ STT nếu hợp lệ, kiểm tra mọi đoạn không rỗng trước khi dịch.
Journal cũ không cần migrate; mốc cuối tùy chọn được giữ qua edit và stream export.
Bài luyện ưu tiên endMs dùng được; câu cũ hoặc mốc không dùng được vẫn lấy mốc kế
tiếp trong toàn timeline/hết tệp. UI phân biệt hai trường hợp và vẫn gọi ranh giới
là ước lượng, không phải câu đã được người kiểm chứng. Đoạn zero-width không tạo
mốc cuối giả. Xem ADR-0056 (ban đầu đề xuất là ADR-0054; đổi số để tránh trùng với
ADR thư viện đã vào nhánh đích, vẫn chờ review).

18 test mới: real Hive/provider, JSON/sync-shaped context, giữ 3 điểm kỹ năng và
nghĩa/IPA/ví dụ, UTF-16 CJK/RTL, anchor lỗi/nguồn thiếu; widget cancel/validation;
endMs cũ/lỗi, recorder/journal mutation/export, preflight timestamp và fallback.
Bản dịch mới đủ 8 locale; Flutter chỉ xác minh qua CI vì sandbox không có SDK.
PLAN-055 vẫn doing: còn shadowing ghi âm, highlight riêng từ, tách TTS, cache /
đồng thời STT, low-storage, accessibility và nghiệm thu Android/Windows thực tế.


## 11. PR #246 — luyện nói ghi/nghe lại cục bộ (đang review)

Nối từ bài luyện tới một màn cho câu nguồn cố định: nghe mẫu một lần theo mốc
cuối STT/mốc kế tiếp ước lượng (nếu có WAV), chủ động ghi tối đa 30 giây và nghe
bản thu của mình. Phiên chỉ có chữ vẫn ghi/nghe lại được. Không gọi STT, TTS,
chấm phát âm, history hay đổi lịch ôn. Không hiển thị waveform giả. Dùng `record`,
`just_audio` và CabinPlaybackQueue hiện có, không nhúng ShadowingProvider tự chấm.

Quyền micro chỉ hỏi khi nhấn Ghi âm. Bản WAV trong thư mục cache riêng từng lần
thu; ghi lại thay bản cũ. Thoát bình thường chờ dừng/dispose/xóa; báo nếu xóa lỗi.
Không đụng WAV phiên gốc hay thư mục thu khác, không dùng đường dẫn native trả về
để xóa. Crash/kill có thể để lại cache, chưa có chính sách dọn orphan tự động.

Reservation đồng bộ chặn cả hai chiều giữa màn luyện và Cabin đang chạy/tạm dừng/
đang khởi động; giữ reservation tới khi teardown xong. Dừng player và TTS hiện tại
trước khi mở màn. Lifecycle ra nền dừng ghi/phát, không tự resume. Hàng đợi và
invalidation chặn grant/load/start cũ khởi động lại sau stop/close. Đây chưa phải
tách TTS hay bộ phân xử âm thanh toàn ứng dụng. Xem ADR-0061 (ban đầu ADR-0055) chờ review.

24 test mới (controller, gate, đĩa thật và widget) được bổ sung vào `test/cabin/`
đã có trong CI; chưa coi là đã chạy cho tới CI mới xác nhận. Pack 4.139 × 8 và
sàn locale kiểm tra tại sandbox; không có Flutter SDK local. Generator legacy
fallback còn lỗi stale override từ nền, không hạ guard hoặc xóa catalog để né.
PLAN-055 vẫn doing: highlight riêng từ, TTS isolation, cache/đồng thời STT,
low-storage, orphan cache, accessibility và QA Android/Windows còn mở.


## 12. Kế thừa nền đã merge trên cùng nhánh — 2026-11-29

Đã đọc lại PR #243 (`88e82430`), PR #244 (`f2c66992`) và toàn bộ kế hoạch.
Tiếp tục `arena/8f353863-in4up`, không tạo nhánh khác và không merge PR.
Head trước đồng bộ `2b5083b` có CI 46298287424 xanh cả 4 job, gồm toàn bộ Cabin
và 24 test ghi/nghe lại mới; điều này không thay thế CI của cây kết hợp.

Content-sync chênh lệch nền `f2c66992` → đích `fbc9e8c`: kế thừa tối ưu startup,
widget split, thư viện nhập thống nhất/PDF intent, tooling/guard đã merge.
Không rewrite lịch sử đã push. Bảng i18n union 4.177 mục × 8 locale giữ nguyên
mọi giá trị của hai phía, sinh lại Dart. Khôi phục/di chuyển nguyên văn các card
và lịch sử Cabin, Tipiṭaka, mascot, harvest từng bị rơi trên đích; giữ cả OPT.
Kiểm tra phép hợp thử bằng merge-tree: không xung đột, mọi dòng dữ liệu không
rỗng từ hai bản tài liệu trung tâm vẫn còn; không nhận wholesale docs của đích.
ADR từ vựng chưa merge đổi 0054 → 0056; ADR-0054 thư viện đã merge giữ nguyên,
ADR-0055 ghi/nghe lại vẫn giữ số. Các dòng lịch sử cũ không sửa số ngược thời gian.

Phải chạy lại CI sau đồng bộ. Vẫn chưa hoàn tất các mục còn thiếu trong §10–11,
chưa nghiệm thu thiết bị và chưa cho phép merge. Chủ yêu cầu sửa tiếp trên nhánh
này, chỉ báo khi thực sự bị chặn.


## 13. Trở lại đúng từ đã lưu — đang chờ CI/review

Từ UnifiedKnowledgeSheet, context từ vựng Cabin truyền snapshot/range đã kiểm tra
qua nút về nguồn tới review. Chỉ tô đúng occurrence đã lưu khi toàn bộ câu nguồn
hiện tại vẫn bằng snapshot và hai biên UTF-16 đều ở ranh giới grapheme. Không tìm
lại từ gần giống, không cắt đôi emoji/surrogate, dấu tổ hợp hay ZWJ. Câu đã sửa
(kể cả Unicode normalization) hoặc metadata thiếu/lỗi chỉ hiện chữ gốc có thể
chọn; anchor phiên/câu thiếu hoặc mơ hồ vẫn báo không tìm thấy như PR #244.

Dùng màu semantic của theme, chữ đậm và gạch chân, không đổi nội dung user,
không autoplay, không chấm điểm/lịch ôn, không migrate schema. ADR-0057 chờ review.
10 test mới cho occurrence lặp, metadata cũ/lỗi, CJK/RTL, emoji/tổ hợp, JSON context
và widget large-text/fallback; phải chờ CI xác nhận. Không coi highlight đã nghiệm
thu screen reader/contrast trên thiết bị thật. Các cổng TTS isolation, low-storage,
cache/đồng thời STT, quyền/vòng đời Android/Windows vẫn còn mở.


### Kiểm tra phát sinh sau kế thừa

Workflow size guard trên nền đã merge có lỗi YAML (hai step shell thiếu `run: |`),
GitHub báo failure tức thời ở 46300472643. Đã sửa block, cấp GH_TOKEN từ token
workflow quyền contents:read và truyền tag qua env thay vì nhúng thẳng vào shell.
Parse 15 workflow và bash -n các shell step đều đạt ở sandbox. Không kích hoạt
release/download/build phát hành để giả vờ kiểm chứng trên thiết bị.

Sửa nội dung file workflow vốn được thêm độc lập trên hai đầu từ nền f2c66992
làm phép hợp thử còn đúng một add/add ở `.github/workflows/size_guard.yml`.
Không quay lại bản YAML lỗi chỉ để được báo không conflict; không force-push hay
merge PR khi các cổng còn mở. Các xung đột dữ liệu/tài liệu/i18n trước đó đã xử lý;
rebase-and-merge vẫn là hợp đồng cuối cùng sau nghiệm thu và tích hợp lịch sử.


## 14. Storage failure hardening — 2026-11-29 (PR #246)

WAV quan sát lỗi sink.done/add/flush/close, flush theo batch khoảng 1 giây PCM và
giới hạn queue trong lúc flush ở 2 giây PCM (64.000 byte mặc định). Khi tràn/lỗi,
không tiếp tục nhận byte như bản ghi đầy đủ: callback yêu cầu dừng live, vẫn trả
nguyên chunk cho ASR trước khi teardown. Close cố đóng sink/vá header từ độ dài
đĩa thật. Recorder không bỏ qua lỗi journal/export: metadata storageIncomplete
tùy chọn được giữ qua save/JSON, phiên lỗi không bị tự xóa như phiên rỗng. UI live,
sheet lưu, danh sách và màn xem lại cảnh báo với đủ 8 locale ưu tiên. Có 12 test
hành vi mới, cần CI mới xác nhận; xem ADR-0058 chờ review.

Chưa phải bộ đo dung lượng trống/cảnh báo trước lỗi hay giới hạn RAM toàn app.
Nếu đĩa không thể ghi metadata, cảnh báo chỉ có thể bảo đảm trong bộ nhớ/UI;
native I/O treo vẫn có thể trì hoãn close, không xóa file đang được ghi. Còn
cache/STT/TTS isolation, accessibility và low-space/quyền trên Android/Windows.


## 15. Practice TTS playback lease và concurrent session allocation

TtsService có lease chặn playback mới trong lúc luyện ghi âm, không chỉ gọi Stop
một lần. Acquire trước await stop, vô hiệu epoch công việc pending; giữ lease tới
sau close native/file của route. Speak/lines/repeat/resume/preview bị từ chối có
thông báo 8 locale, không xếp hàng tự phát sau khi release. File-only synthesis
vẫn được phép, player bản gốc/bản thu riêng vẫn hoạt động theo controller.
Thư mục phiên cấp bằng createTemp nguyên tử thay exists-then-create để không
ghi đè khi begin đồng thời. ADR-0059 và 6 test mới, chờ CI/review.

Chỉ phủ TtsService, không phải mọi player/engine trực tiếp hay app khác. Không
đóng spike lossless system-loopback: live dubbing vẫn gate bằng silence và có
thể bỏ phần nguồn trùng lúc TTS. Cache/STT, native focus và nghiệm thu vẫn mở.


## 16. STT scratch ownership và cancellation của file job

AudioConverter nay tạo thư mục tạm riêng nguyên tử cho mỗi conversion/chunk;
cleanup chỉ nhận đúng path do owner hiện tại cấp, không xóa theo tên chứa
_converted.wav/_chunk_. WAV passthrough là nguồn gốc và không có ownership tạm.
Lỗi/mất output chỉ dọn thư mục tác vụ tương ứng. File session không nhận 2 job
cùng lúc để tránh reset cancellation; job bị hủy khi native đang chạy được kiểm
tra lại trước success/cache/LRC, không hủy singleton Nghe hay job bên cạnh.
ADR-0060 có 6 test scratch thực + 2 test facade/mutex/cancel bổ sung, chờ CI.

Không sweep cache chung hay tự dọn orphan sau crash; ownership thuộc isolate tạo
output. Picker cache, CLI sidecar, invalidation persistent cache khi nguồn thay
đổi, native memory và đo trước dung lượng trống vẫn cần audit/QA riêng. Chưa
khẳng định concurrent native Whisper/Nghe hay low-storage trên thiết bị đạt.


### 15a. Native stop failure trước khi luyện ghi âm

Sau lệnh Stop thông thường (best-effort), chuẩn bị luyện ghi âm xác nhận Stop
cả global AudioPlayer và offline TTS không nuốt lỗi. Chỉ trả lease khi 2 lệnh
native hoàn tất; nếu lỗi, release đúng lease của tác vụ và không mở route/mic.
Hai test pure-policy bổ sung kiểm delayed stop, failure và owner lồng nhau.
Không thay thế kiểm tra audible silence/focus trên thiết bị. Tổng đợt storage,
TTS, scratch và cancellation có 28 test mới; chờ CI head mới.


## 17. Checkpoint kiểm chứng storage / TTS / STT — 2026-11-29

- Code `01c3d13`: workflow **46304788044 PASS 4/4 job**, gồm full analyze,
  locale, toàn Cabin và video/file-session regression. **28 test mới PASS**
  (26 trong Cabin + 2 test facade/mutex ở video_stt_session_test).
- Nghe **46303912726 PASS 19/19 job** trên `1a870de`; thay đổi runtime sau đó
  chỉ là siết chuẩn bị TTS Stop, đã qua full oracle/code `01c3d13`.
- Đọc **46303723791 PASS**; head `ad231e2` chỉ chuyển vị trí 2 nhãn JSON và
  cập nhật governance, mapping bằng tuyệt đối với code đã test. Web build
  **46304900170 PASS**, docs **46304900156 PASS** trên head đó.
- Cả **4.177** mapping kế thừa giữ nguyên, pack **4.179 × 8** khớp generated,
  README guard/diff check xanh, 15 YAML/162 bash block đúng cú pháp. Legacy
  generator vẫn **1.018 stale override** như baseline target, không hạ guard.
- Native Android **46304788071 đang chạy**, chưa nhận kết quả PASS. Hợp thử
  với target `fbc9e8c` còn đúng add/add size_guard.yml do sửa YAML thật; không
  khôi phục mã lỗi để giấu xung đột. Chưa merge/rebase/force-push.

Chưa nghiệm thu Android/Windows về quyền, thiếu dung lượng, focus, lifecycle,
accessibility hoặc nguồn liên tục khi tách TTS khỏi system-loopback. Không có
thiết bị trong sandbox để cung cấp bằng chứng đó; CI không thay thế thử thực.
Policy dọn orphan/picker/CLI cache và lựa chọn kiến trúc lossless capture cần
review/QA như §4–7 và ADR; không tự sweep hoặc thay capture path khi chưa đo.


## 18. Rebase được owner chấp thuận — xử lý conflict PR #246

Owner chọn rebase nhánh hiện tại (cho phép force-with-lease có kiểm tra HEAD),
không nhập nhánh đích bằng merge commit và chưa cho merge PR. Đích mới là
`01f352d`, đã có PLAN-057 controls Đọc/Nghe cùng sửa import read_top_bar; giữ
nguyên code/test mới của đích, không chỉ cập nhật trên snapshot fbc9e8c cũ.

- Replay đủ 18 commit trên cùng nhánh, giữ bản sửa size_guard.yml có run block,
  GH_TOKEN và truyền RELEASE_TAG qua env. Workflow Nghe giữ test 5-slot mới.
- Đối chiếu lib/packages/test với cây hợp thử trước rebase: bằng nhau. Không
  dùng lựa chọn một phía để làm rơi code đã merge ở đích hay code Cabin.
- Union priority pack **4.190 × 8**, giữ toàn bộ giá trị cả 4.179 mapping cũ và
  4.174 mapping đích; English overrides union 4.409, không đổi giá trị chung.
- Giữ mọi dòng không rỗng trong cả hai bản KANBAN/PLAN; chỉ loại bản lặp ở
  đuôi OPT-001 do replay tài liệu cũ, vì những dòng đó vẫn ở card Cabin đúng.
- ADR ghi/nghe lại đề xuất trước đây 0055 nay **0061**, tránh trùng ADR-0055
  controls đã vào đích. ADR controls của đích giữ nguyên. Lịch sử cũ không sửa
  số ngược thời gian; trạng thái các ADR Cabin vẫn chờ review.
- Refresh số liệu hiện hành README, giữ phần mô tả/snapshot mới của đích.

Cần CI mới sau rebase; bằng chứng run cũ chỉ áp dụng code trước khi kế thừa
PLAN-057. Không khẳng định QA thiết bị hay lossless loopback từ CI, không
tự dọn cache chung hoặc đổi chính sách lưu. Chưa merge PR.
