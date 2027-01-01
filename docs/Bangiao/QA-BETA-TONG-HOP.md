# QA beta tổng hợp — rà hòm thư In4Up

> Mục đích: **một lượt QA trên bản beta tổng hợp**, không yêu cầu chủ dự án QA từng PR. Ghi SHA commit thực tế, link CI/build APK, SHA-256 APK, phiên bản, ABI, package/signing fingerprint, thiết bị và OS; chỉ thử với dữ liệu mẫu. Kết quả nhập beta không phải nghiệm thu main/stable.
>
> Danh sách SỔ THƯ bên dưới là **ảnh chụp trạng thái hộp thư**, không phải bằng chứng mọi thư đã được rà mã hay đã có trong APK. Những nhãn CHỜ NHẬN có thể trễ khi đã có PR: xem đối chiếu dưới đây và kiểm SHA trước khi kết luận. Không coi việc chưa QA máy là blocker tự động để nhập beta; rủi ro mất dữ liệu/bảo mật, code chưa tồn tại hoặc kiểm thử tự động lỗi cần xử lý riêng.

## Checklist một lượt beta (chưa chạy)

- **An toàn cài đặt:** kiểm package/version/chữ ký trước nâng cấp; nếu chưa chắc, dùng thiết bị/hồ sơ QA riêng, không gỡ app/dữ liệu owner. Bản beta phải ghi đúng commit và checksum; bảo toàn PDF, Wordlist và dữ liệu người dùng.
- **THƯ-59, Document Engine/PDF/Mindmap:** chọn/cài/gỡ/cài lại pack hợp lệ; pack hỏng; không có pack vẫn dùng chức năng cũ; license; tạo/sửa/xóa nút, Map ⇄ Outline; XFDF highlight/ghi chú, trang 90°/270°, vòng xuất/nhập PDF sạch; reader thường và PDF mật khẩu sai/đúng. Mindmap hiện chỉ sửa trong phiên, chưa lưu; chưa có UI gọi runner công cụ engine. Chỉ thử pack từ nguồn tin cậy đã đối chiếu checksum; đường import chưa xác thực độc lập nguồn native. Chi tiết [THƯ-59](THU-59-PDF-DOCENGINE-QA-001.md), [kết quả rà và hash pack](BAOCAO-THU-59-RA-SOAT-BETA-1.41.1.md).
- **THƯ-58, Web Reader:** Thừa Tự Pháp, phân miền và Back; chạm từ Pāḷi/Việt, chọn/dịch/TTS, ngoại tuyến và link mở ngoài. Popup/đăng nhập thử bằng dữ liệu thử; Windows chưa nối overlay lỗi. [THƯ-58](THU-58-WEB-THUA-TU-PHAP-001.md).
- **PR #414:** thử nút gạt sáng/tối, chữ lớn và màn hẹp; nhóm ô model Hiểu/Nghe/Nói là nhãn giao diện, chưa lọc năng lực model.
- **Tab Đọc / READ-ICONIZE-002:** bật/tắt icon hóa, chạm/giữ/chọn, phát âm và IPA, đổi ngôn ngữ, chuyển dòng; icon hỏng/thiếu phải giữ chữ. Đối chiếu có/không icon trên mẫu nhiều câu.
- **THƯ-40/39/38/34/25/22:** hồi quy OCR nhiều trang, lặp A–B, chọn nhiều tệp Nghe, ôn chủ đề Wordlist, mép hệ thống và tab chính. Các thư được hộp thư ghi đã nhập; cần đối chiếu SHA APK thực tế trước chạy.
- **THƯ-46 Nano:** parser/spike chỉ là thử nghiệm; chưa có Nano Android để QA như tính năng. Khi runtime có thật mới thử chọn giọng, audio và RTF cùng lượt beta; không suy ra từ test giả lập. Turbo/clone là hồi quy riêng.

Mỗi ca ghi **ĐẠT / LỖI / CHẶN / CHƯA KIỂM**, bước, dữ liệu thử, thiết bị/OS, SHA beta và ảnh phù hợp. Lỗi tái hiện mở issue riêng, sửa và xác minh lại trước stable/main. Không tuyên bố toàn bộ app đạt từ một số ca.

## Đối chiếu PR đang xử lý

- PR #414 `aad68105`: nút gạt và nhóm ô model đã nhập beta; code chỉ nhóm/nhãn, không lọc năng lực model; QA màn hẹp/chữ lớn gom lượt beta.
- THƯ-59 và THƯ-58: mã đã nhập cổng ở `a94d9aaa` và `a6361e1f`; CI cây hợp mới cần xem đúng SHA beta. Không tạo APK riêng frozen.
- READ-ICONIZE-002 #420 `93603397`: code/test nhập beta trong lượt này; test tương tác nguồn [53034378395](https://github.com/Pabhassaracitto/In4Up/actions/runs/53034378395), verify asset host thành công; QA tương tác máy gom ở trên.
- THƯ-54 #418 `5583c0c4`: test Hive mới trong [53051849776](https://github.com/Pabhassaracitto/In4Up/actions/runs/53051849776) xanh, nhưng bỏ pre-check undo có thể ghi một phần rồi khóa khi từ bị sửa khác; đã phản hồi [trên PR](https://github.com/Pabhassaracitto/In4Up/pull/418#issuecomment-8271922405), chưa nhập. Đây là rủi ro dữ liệu, không phải thiếu QA máy.
- THƯ-53 #419: còn rà dừng hiệu ứng/ticker và nối test; THƯ-52 #415: còn rà ngôn ngữ/nguồn; THƯ-51 #416: còn rà bảo toàn DB khi restore. Không coi các PR này đã có trong beta.
- THƯ-50 #411: chờ rà test Kotlin/JVM và test Android gộp beta; THƯ-47 #405: còn kiểm tính nguyên tử khi Apply; THƯ-45 #403: cần rà đường giọng/metadata; THƯ-37 #387: còn race nhập EPUB.
- THƯ-41 #394 và THƯ-44 #401 hiện là khảo sát, không coi như tính năng hoàn thành. THƯ-55 STREAM, THƯ-56 Podcast và THƯ-57 Skypedia cần đối chiếu nhánh/công việc đang có, không giao trùng; Skypedia còn rà nguồn/giấy phép.
- Những PR khác và các thư chưa rà sâu **không mặc định đạt hoặc lỗi**. Xem trạng thái trong hộp thư và PR hiện hành, kiểm code, CI và cây hợp trước quyết định; cập nhật danh sách khi có kết quả.

## Ảnh chụp SỔ THƯ của cổng (trước lượt nhập #420)

| Thư | Mã việc | Nội dung | Trạng thái trong hộp thư |
|---|---|---|---|
| THU-59 | `PDF-DOCENGINE-QA-001` | [QA đóng băng Document Engine, Mindmap và XFDF](../Bangiao/THU-59-PDF-DOCENGINE-QA-001.md) | 📬 BETA · mã nhập cổng, chờ CI cây hợp và QA beta chung |
| THU-58 | `WEB-THUA-TU-PHAP-001` | [Thừa Tự Pháp trong Web Reader](../Bangiao/THU-58-WEB-THUA-TU-PHAP-001.md) | 📬 BETA · PR #421 nhập cổng; chờ CI cây hợp và QA chung |
| THU-57 | `DICT-SKYPEDIA-001` | [Tải từ điển Anh–Việt Skypedia dùng offline](../Bangiao/THU-57-DICT-SKYPEDIA-001.md) | 📬 CHỜ NHẬN · sau lỗi, rà giấy phép |
| THU-56 | `PODCAST-RSS-001` | [Podcast/RSS P1 clean-room](../Bangiao/THU-56-PODCAST-RSS-001.md) | 📬 CHỜ NHẬN · stream mặc định, sau lỗi · đổi số từ THU-55 để tránh trùng |
| THU-55 | `STREAM-002-PLAYLIST` | [Bộ phân giải playlist đài phát thanh](../Bangiao/THU-55-STREAM-002-PLAYLIST.md) | 📬 CHỜ NHẬN · chỉ nhánh `arena/7de0348c-in4up` |
| THU-54 | `VOCAB-TOPIC-MANAGE-001` | [Xóa và gộp chủ đề Wordlist an toàn](../Bangiao/THU-54-VOCAB-TOPIC-MANAGE-001.md) | 📬 CHỜ NHẬN · sau lỗi, khảo sát bảo toàn dữ liệu |
| THU-53 | `LISTEN-LYRICS-EFFECTS-001` | [Khảo sát và làm hiệu ứng lời bài hát động](../Bangiao/THU-53-LISTEN-LYRICS-EFFECTS-001.md) | 📬 CHỜ NHẬN · ý tưởng, sau lỗi |
| THU-52 | `TIPI-TAP-WORDLIST-001` | [Tipiṭaka: chạm tra từ và thêm vào Wordlist](../Bangiao/THU-52-TIPI-TAP-WORDLIST-001.md) | 📬 CHỜ NHẬN · sau lỗi |
| THU-51 | `TIPI-DB-DELETE-AUDIT-001` | [Tipiṭaka: xóa cơ sở dữ liệu không phản ứng](../Bangiao/THU-51-TIPI-DB-DELETE-AUDIT-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-50 | `DICT-BUBBLE-AUDIT-001` | [Nâng cấp bong bóng tra từ Android](../Bangiao/THU-50-DICT-BUBBLE-AUDIT-001.md) | 📬 CHỜ NHẬN · Owner đã thấy, nâng cấp UX |
| THU-49 | `WEB-TRANSLATION-TARGET-001` | [Web Reader chọn ngôn ngữ dịch riêng](../Bangiao/THU-49-WEB-TRANSLATION-TARGET-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-48 | `CABIN-SESSION-RESET-001` | [Cabin bắt đầu phiên mới không lẫn chữ phiên cũ](../Bangiao/THU-48-CABIN-SESSION-RESET-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-47 | `I4U-VIDEO-FLOW-001` | [Video tạo lời không khóa trải nghiệm](../Bangiao/THU-47-I4U-VIDEO-FLOW-001.md) | 📬 CHỜ NHẬN · ưu tiên lỗi |
| THU-46 | `VIENEU-NANO-001` | [Thẩm định VieNeu v3 Nano profile nhanh cho máy chậm](../Bangiao/THU-46-VIENEU-NANO-001.md) | 🔨 ĐÃ NHẬN · PR #402 · WP1 Go có điều kiện; parser thử nghiệm nhập riêng |
| THU-45 | `VIENEU-VOICE-INFO-001` | [Thông tin giới tính, miền và phong cách để chọn giọng đọc](../Bangiao/THU-45-VIENEU-VOICE-INFO-001.md) | 📬 CHỜ NHẬN · thử qua beta |
| THU-44 | `SHERPA-CLONE-001` | [Thẩm định clone giọng sherpa-onnx ZipVoice trên Android](../Bangiao/THU-44-SHERPA-CLONE-001.md) | 📬 CHỜ NHẬN · WP0, chờ HUB Go/No-Go |
| THU-43 | `TTS-MP3-EXPORT-001` | [Xuất âm thanh MP3 cho bản đọc và các luồng phù hợp](../Bangiao/THU-43-TTS-MP3-EXPORT-001.md) | 📬 CHỜ NHẬN · thử qua beta |
| THU-42 | `WORD-READ-EXPORT-001` | [Đọc Word gần nguyên bản và xuất Word](../Bangiao/THU-42-WORD-READ-EXPORT-001.md) | 📬 CHỜ NHẬN · sau sửa lỗi |
| THU-41 | `PDF-STUDY-EXPORT-001` | [Xuất PDF phục vụ đọc và học](../Bangiao/THU-41-PDF-STUDY-EXPORT-001.md) | 🔨 ĐÃ NHẬN #394 · khảo sát, chưa có code xuất |
| THU-40 | `OCR-SCAN-MULTIPAGE-001` | [Quét OCR hơn 10 trang an toàn](../Bangiao/THU-40-OCR-SCAN-MULTIPAGE-001.md) | 🔨 ĐÃ NHẬP #393 · chờ QA Android trước release |
| THU-39 | `LISTEN-AB-CONTEXT-001` | [Lặp A–B: tự chọn câu hoặc khoảng](../Bangiao/THU-39-LISTEN-AB-CONTEXT-001.md) | 🔨 ĐÃ NHẬP #392 · chờ QA Android |
| THU-38 | `LISTEN-MULTI-FILE-001` | [Tab Nghe: chọn nhiều tệp và khảo sát song ngữ](../Bangiao/THU-38-LISTEN-MULTI-FILE-001.md) | 🔨 ĐÃ NHẬP #386 · QA gộp beta · song ngữ chờ quyết |
| THU-37 | `READER-EPUB-001` | [Đọc sách EPUB cơ bản](../Bangiao/THU-37-READER-EPUB-001.md) | 🔨 ĐÃ NHẬN #387 · sửa race nhập đồng thời |
| THU-36 | `VOCAB-CONTEXT-LINK-001` | [Lưu từ và cụm câu kèm ngữ cảnh](../Bangiao/THU-36-VOCAB-CONTEXT-LINK-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-35 | `VOCAB-LEARN-FIRST-001` | [Học thẻ trước khi kiểm tra](../Bangiao/THU-35-VOCAB-LEARN-FIRST-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-34 | `VOCAB-TOPIC-REVIEW-001` | [Ôn wordlist theo chủ đề](../Bangiao/THU-34-VOCAB-TOPIC-REVIEW-001.md) | 🔨 ĐÃ NHẬP #385 · chờ QA Android |
| THU-33 | `BACKUP-LOCAL-SAFE-001` | [Sao lưu và khôi phục cục bộ an toàn](../Bangiao/THU-33-BACKUP-LOCAL-SAFE-001.md) | 📬 CHỜ NHẬN · nhóm 1 sau lỗi |
| THU-32 | `VIENEU-DESKTOP-AUDIT-001` | [VieNeu Windows/Linux báo thiếu engine](../Bangiao/THU-32-VIENEU-DESKTOP-AUDIT-001.md) | 📬 CHỜ NHẬN · kiểm phiên bản desktop thực tế |
| THU-31 | `XLAT-CACHE-AUDIT-001` | [Dịch: bản đệm tải theo từng 30 câu](../Bangiao/THU-31-XLAT-CACHE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-30 | `MEMORY-REVIEW-AUDIT-001` | [Nhớ/Hiểu: ôn tập và điều hướng nguồn PDF](../Bangiao/THU-30-MEMORY-REVIEW-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-29 | `VOCAB-SAVE-AUDIT-001` | [Đọc/Hiểu: lưu từ và cụm câu vào wordlist](../Bangiao/THU-29-VOCAB-SAVE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-28 | `SARA-CHAT-AUDIT-001` | [Sara: phản hồi chậm/sai và rung khi đọc](../Bangiao/THU-28-SARA-CHAT-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-27 | `SYNC-OFFLINE-AUDIT-001` | [Đồng bộ: mất mạng tải mãi](../Bangiao/THU-27-SYNC-OFFLINE-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-26 | `PDF-SPEECH-AUDIT-001` | [PDF: đọc câu bị tải mãi và khựng khi xuống dòng](../Bangiao/THU-26-PDF-SPEECH-AUDIT-001.md) | 📬 CHỜ NHẬN · lỗi audit 1.40.7+52 |
| THU-25 | `READ-EDGE-AUDIT-001` | [Đọc: nội dung chìm dưới thanh điều hướng](../Bangiao/THU-25-READ-EDGE-AUDIT-001.md) | 🔨 ĐÃ NHẬP #381 · chờ QA Android |
| THU-24 | `SARA-BACKGROUND-READ-001` | [Sara đọc nền và bong bóng Android — rà phương án, chưa code](../Bangiao/THU-24-SARA-BACKGROUND-READ-001.md) | 📬 CHỜ NHẬN · chờ Owner chốt |
| THU-23 | `GLIB-CONTRIBUTOR-001` | [Cộng tác viên soạn pack và chuẩn bị công bố Thư Viện Chung](../Bangiao/THU-23-GLIB-CONTRIBUTOR-001.md) | 📬 CHỜ NHẬN · chờ tài liệu |
| THU-22 | `SHELL-LANDING-001` | [Khôi phục tab chính; ngoại lệ file shell có giới hạn](../Bangiao/THU-22-SHELL-LANDING-001.md) | 🔨 ĐÃ NHẬP PR #366 · chờ QA máy thật |
| THU-21 | `LHB-OCR-QUICK-002` | [Thực hiện OCR/tạo lời sau khảo sát THƯ-16](../Bangiao/THU-21-LHB-OCR-QUICK-002.md) | 📬 CHỜ NHẬN |
| THU-20 | `VOCAB-CUTOUT-FIX-002` | [Hoàn tất crop/tách nền, chuyển giao THƯ-15](../Bangiao/THU-20-VOCAB-CUTOUT-FIX-002.md) | 📬 CHỜ NHẬN |
| THU-19 | `SAFE-EDGE-001` | [Giữ tràn màn hình, tránh vùng hệ thống che nội dung — P1](../Bangiao/THU-19-SAFE-EDGE-001.md) | 📬 CHỜ NHẬN |
| THU-18 | `LISTEN-REPEAT-001` | [Lặp một bài/toàn danh sách ngay tab Nghe — P1](../Bangiao/THU-18-LISTEN-REPEAT-001.md) | 📬 CHỜ NHẬN |
| THU-17 | `SARA-DEVICE-AUDIT-001` | [Khảo sát linh vật toàn thiết bị — P2](../Bangiao/THU-17-SARA-DEVICE-AUDIT-001.md) | ✅ ĐÃ NHẬN báo cáo tĩnh #360 · theo dõi riêng #417 |
| THU-16 | `LHB-QUICK-FLOW-001` | [Khảo sát rút thao tác tạo lời và OCR — P1](../Bangiao/THU-16-LHB-QUICK-FLOW-001.md) | ✅ KHẢO SÁT ĐÃ NHẬP — code tiếp THU-21 |
| THU-15 | `VOCAB-CUTOUT-001` | [Around Me chọn vật và tách nền — P1](../Bangiao/THU-15-VOCAB-CUTOUT-001.md) | 🔄 CHUYỂN GIAO — nhận THU-20, không nhận trùng |
| THU-14 | `READ-MIX-FIX-001` | [Khôi phục hiển thị trộn ngôn ngữ — P0](../Bangiao/THU-14-READ-MIX-FIX-001.md) | 📬 CHỜ NHẬN |
| THU-13 | `READ-FOCUS-FIX-001` | [Sửa dòng nổi bật biến mất khi phát — P0](../Bangiao/THU-13-READ-FOCUS-FIX-001.md) | 📬 CHỜ NHẬN |
| THU-11 | `VOCAB-EXP-001` | [Sửa phép mũ recency trong tab Nhớ — xem thư](../Bangiao/THU-11-VOCAB-EXP-001.md) | 📬 CHỜ NHẬN |
| THU-10 | `READ-BG-001` | [Nền đọc kế thừa Tipiṭaka — xem thư](../Bangiao/THU-10-READ-BG-001.md) | 📬 CHỜ NHẬN |
| THU-01 | `HUB-THU-001` | Nhận SKILL-001-MAILBOX từ MicroView, dựng 2 hòm thư | ✅ ĐÃ XONG (2026-12-10) |
