# THƯ 59 — HUB In4Up → tester In4Up: QA đóng băng Document Engine, Mindmap và XFDF

> CẤP VIỆC: `PDF-DOCENGINE-QA-001`
> TRẠNG THÁI: 📋 proposed — chờ bộ thử đã xác minh và tester; chưa QA máy thật

## Phạm vi và thời điểm

- Đợt này chỉ nghiệm thu cây `27ee322ca3134524bb0ce2b37df5d9e26f1f255f` trên nhánh nguồn `arena/97d1779c-in4up`. Các commit sau như `3ea8218f`, `330ce328` là Phase 1 tiếp tục và **ngoài phạm vi kết luận đợt đóng băng**. Nếu tester chỉ thấy lỗi ở build sau, ghi nhận riêng và chuyển đội phát triển; không quy thành lỗi của bản đóng băng. Không sửa hay force-push nhánh nguồn.
- Mốc này chưa là tổ tiên nhánh cổng tại `7e4329fa130034a076aa38b97c94db7d99d40a2a`; không gọi một APK beta tổng hợp khác là bản đóng băng. Tổ chức một lượt cùng đợt QA beta chung nếu có thể, nhưng báo cáo riêng kết quả trên build **đúng nguyên cây** này và build tổng hợp: hai mốc không thay thế nhau.
- Kiểm trước nhận: fetch nhánh cổng có card và thư, kiểm thư bằng `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-59-PDF-DOCENGINE-QA-001.md`, kiểm KANBAN/PR/issue tránh giao trùng. Giữ nhánh session hiện có, không reset, không tự tạo bản release hay sửa số liệu cổng. Lập biên bản mỗi lần thử; nếu chưa có tester/thiết bị hoặc vật tư, ghi CHẶN, không tự nhận đã chạy.
- Lịch: HUB chuẩn bị/đối chiếu bộ thử trước, tester chạy ngay trong lượt QA beta tổng hợp kế tiếp khi đủ điều kiện; gửi báo cáo từng mục trong cùng lượt sau khi chạy, HUB lập thư nghiệm thu sau khi nhận và kiểm bằng chứng. Chưa ấn định ngày hay người cụ thể khi chưa có xác nhận nguồn lực.

## Cổng chuẩn bị — HUB/đội phát triển

1. Cung cấp APK Android build từ **đúng** commit nguyên cây `27ee322ca3134524bb0ce2b37df5d9e26f1f255f` (kể cả submodule đúng gitlink), link run/artifact, checksum SHA-256 APK, package ID, versionCode/versionName, ABI và fingerprint chứng chỉ ký; ghi trong biên bản. Không dùng APK build commit sau hoặc build từ cây hợp để kết luận commit này. Chưa có bằng chứng build Android đóng băng ở thời điểm cấp thư. iOS chỉ thử nếu có IPA đúng cùng nguồn, build/ký hợp lệ và thiết bị.
2. Trước cài lên thiết bị có dữ liệu, xác minh APK có thể nâng cấp an toàn theo package ID, chữ ký, versionCode và đường migration; không hứa tương thích chỉ vì cùng tên. Nếu không xác minh được: dừng, dùng máy QA riêng hoặc hồ sơ thử biệt lập; không gỡ ứng dụng, xóa dữ liệu/Dropbox/Tipiṭaka của owner. Không bắt owner QA nhánh riêng. Chỉ thử bằng bản sao PDF và dữ liệu mẫu không nhạy cảm.
3. Cung cấp gói `.i4upack` Android arm64 chính thức, nguồn/revision, checksum độc lập đã đối chiếu và cách khôi phục; tệp lỗi định dạng và tệp hỏng **không thực thi**, không dùng code native lạ; cung cấp PDF gốc sạch, PDF thường/nhiều trang, PDF mã hóa kèm mật khẩu thử, PDF trang 90°/270°, XFDF highlight + ghi chú và kỳ vọng vị trí/nội dung. Ghi tên + checksum mỗi fixture, giấy phép và nguồn; dùng bản sao riêng cho vòng xuất/nhập. Không đoán checksum hay URL khi chưa có. Nếu thiếu gói hoặc fixture, đánh dấu từng mục CHẶN.
4. **Rà an toàn code native trước khi phát pack cho QA:** trên `27ee322`, `verifyEnginePackBytes` gọi `PackFile.verify(bytes)` không truyền `expectedFileSha256`; checksum payload nằm trong chính manifest của gói và digest tính sau được lưu metadata. So với yêu cầu PLAN-065 §13.4 ghim hash từ nguồn tin cậy trước nạp, chưa thấy chứng minh xác thực nguồn độc lập trên đường import này. Đây là phát hiện tĩnh, chưa thử khai thác/thiết bị; HUB và đội phát triển xác minh toàn bộ đường nạp, kiểm soát pack được phát và xử an toàn trước khi thử. Không nới xác minh hoặc chạy pack không rõ nguồn.
5. Hai điểm rà tĩnh cần đối chiếu QA, không tuyên bố kết quả máy thật: `mind_map_screen.dart` nhận title/body, chuyển hai chế độ và gập nhánh; chưa thấy thao tác tạo/sửa/xóa nút trong màn này. `engine_pack_screen.dart` dialog hiện là đoạn tóm tắt MIT/Apache và chỉ đường mã nguồn, chưa thấy văn bản license đầy đủ trong dialog. Nếu checklist không thực hiện được, ghi LỖI/không đáp ứng với ảnh/bước tái hiện; nếu chưa có thiết bị thì CHƯA KIỂM.

## Checklist — Android thật ưu tiên

Mỗi dòng ghi ĐẠT / LỖI / CHẶN / CHƯA KIỂM và bằng chứng, không suy từ unit test. Khi chạy theo thứ tự, chỉ gỡ **engine pack thử nghiệm** trong app, không gỡ app hay dữ liệu user.

- **A. Pack:** chọn file `.i4upack` từ bộ nhớ → cài thành công; gỡ pack, cài lại; file hỏng và sai định dạng → thông báo dễ hiểu, không crash, chức năng cũ còn dùng. Ghi trạng thái trước/sau, cách chọn file, bản gói/hash; file selector từ chối đuôi khác cũng phải báo đúng hành vi.
- **B. Vắng pack:** trước cài hoặc sau gỡ, kiểm các tính năng sẵn có và PDF bình thường tiếp tục hoạt động, không trang trống/nút chết; ghi chính xác chức năng đã kiểm, không khái quát toàn app.
- **C. License:** từ màn cài pack mở license Artefact; nội dung đầy đủ, đọc/cuộn được, đóng trở lại bình thường. Chụp màn hình khi thiếu/hỏng; không thay tiêu chí bằng việc có một dòng tên giấy phép.
- **D. Mindmap:** tạo bản đồ, Map ⇄ Outline nhiều lần, đối chiếu đủ cây và nội dung; sửa tiêu đề nút, xóa nút; xác nhận thay đổi và mở lại khi có chức năng lưu. Nếu thao tác không tồn tại ghi cụ thể. Kiểm Map ⇄ Outline không mất nút/nội dung; ghi dữ liệu đầu vào mẫu.
- **E. XFDF hai chiều:** (a) nhập XFDF mẫu có highlight và ghi chú chữ vào bản sao PDF gốc, đối chiếu đúng trang/vị trí/nội dung; (b) ghi chú trang xoay 90° và 270°, kiểm vị trí trước/sau lưu, đóng/mở; (c) tạo ghi chú trong app → xuất XFDF → nhập vào **bản sao sạch PDF gốc**, đối chiếu vị trí, nội dung và số ghi chú. Ghi loại annotation, trang, góc xoay, ảnh trước/sau và khác biệt về nội dung; không ghi đè bản gốc.
- **F. PDF:** mở, cuộn, chuyển trang, tìm kiếm và xoay PDF thường; PDF mã hóa: mật khẩu sai bị từ chối thân thiện, mật khẩu đúng mở được; không ghi mật khẩu thật vào issue.

**iOS:** chỉ hồi quy PDF reader và mindmap trên bản đúng nguồn nếu có IPA/thiết bị; không kiểm cài/nạp Document Engine, vì đợt này chưa hỗ trợ. Nếu không có điều kiện ghi CHẶN, không coi là đạt hay lỗi engine.

## Báo cáo, lỗi và nghiệm thu

Đầu báo cáo ghi commit đầy đủ, nguồn build/run, checksum APK/IPA, package/version/signing fingerprint, checksum pack/fixtures, thiết bị + OS/ABI, ngày, người kiểm và các điều kiện hỗ trợ. Mỗi mục A–F (và từng E-a/b/c) ghi kết quả, bước, ảnh hoặc bằng chứng tương ứng, fixture, ghi chú. Ảnh chỉ dùng dữ liệu mẫu; không yêu cầu video.

Lỗi tái hiện trên đúng bản đóng băng: tạo issue riêng với mục checklist, thiết bị/Android, bước, kết quả mong đợi/thực tế, ảnh, hash `27ee322`, APK/pack checksum và mức độ; với vấn đề bảo mật không đăng chi tiết khai thác ở issue công khai, báo HUB qua kênh phù hợp. Lỗi chỉ trên commit sau: đánh dấu **ngoài phạm vi đóng băng**, báo đúng SHA và chuyển đội phát triển. Không có bản đúng hoặc không tái hiện → CHẶN/CHƯA KIỂM, không ghi ĐẠT/LỖI giả.

HUB sau khi nhận kết quả sẽ đối chiếu bằng chứng rồi trả thư nghiệm thu từng mục ĐẠT/LỖI, nêu CHẶN/CHƯA KIỂM nếu còn thiếu; lỗi beta cần sửa và xác minh trước stable. Nếu fix nằm sau mốc đóng băng thì kiểm lại như bản riêng, không sửa lịch sử hay đổi kết quả gốc. Bằng chứng hiện có: corpus host [run 53022344655](https://github.com/Pabhassaracitto/In4Up/actions/runs/53022344655) và regression XFDF/mindmap [run 53022344584](https://github.com/Pabhassaracitto/In4Up/actions/runs/53022344584) đều xanh trên `6f544b4065c5309a254f452c6476882daa183c92`, commit trước chỉ khác tài liệu so với `27ee322`; Design guard [53023887524](https://github.com/Pabhassaracitto/In4Up/actions/runs/53023887524) và Deploy [53023887512](https://github.com/Pabhassaracitto/In4Up/actions/runs/53023887512) xanh đúng `27ee322`. Không coi chúng là QA Android/iOS hoặc bằng chứng APK cài được.
