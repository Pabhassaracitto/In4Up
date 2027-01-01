# THƯ 59 — HUB In4Up → tester In4Up: QA beta chung Document Engine, Mindmap và XFDF

> CẤP VIỆC: `PDF-DOCENGINE-QA-001`
> TRẠNG THÁI: 🔨 nhập mã vào cổng beta để QA chung; chưa nghiệm thu chính thức hay QA máy thật

> **Rà beta 1.41.1-beta.1:** xem [báo cáo đối chiếu mã, CI và pack](BAOCAO-THU-59-RA-SOAT-BETA-1.41.1.md). Mindmap chỉ sửa trong phiên, chưa lưu; `DocEngineToolRunner` chưa được giao diện gọi, nên chưa QA được công cụ engine qua UI. Pack QA và fingerprint được ghi trong báo cáo; không cài pack lạ. Các ca máy vẫn CHƯA KIỂM.

## Điều chỉnh phạm vi — nghiệm thu vào beta chung

Theo chỉ đạo owner, HUB nhập mã từ nhánh Document Engine `0786744cd5cf738bd38613aae4fa66e3fdd19c04` vào cổng beta `arena/01a0251e-in4up`. Đợt này **không yêu cầu build hoặc QA riêng** trên `27ee322`: đây là mốc tham chiếu lịch sử, không phải APK thay thế beta. Các sửa license, sửa/thêm/xóa nút mindmap và đóng gói thử đã nằm sau mốc đó và thuộc cây nhập lần này. Kết luận nhập beta không phải nghiệm thu chính thức hay chấp nhận vào main.

Chạy checklist A–F bên dưới trong **một lượt QA beta tổng hợp**, trên APK được xây từ commit beta thực tế; ghi SHA đầy đủ, nguồn build/run, checksum APK, package/version/signing fingerprint, thiết bị/OS và checksum fixture. Không suy kết quả QA máy thật từ test tự động. Phần nào thiếu điều kiện thì ghi CHẶN/CHƯA KIỂM; lỗi tái hiện trên beta được ghi issue và sửa, kiểm lại trước khi xét stable/main. iOS chỉ hồi quy reader/mindmap nếu có điều kiện, không kiểm engine.

**An toàn pack:** đường import hiện kiểm tính toàn vẹn theo manifest trong chính pack, chưa xác thực hash nguồn độc lập trước khi nhận nội dung native. Chỉ cấp và thử pack tạo từ nguồn/build tin cậy, đối chiếu checksum qua kênh độc lập; không cài pack lạ và không thử file native không rõ nguồn. Cần đội phát triển xử lý cơ chế xác thực nguồn trước khi phát hành rộng/stable. Checksum đi kèm cùng artifact chỉ kiểm hỏng khi truyền, tự nó không chứng minh nguồn. Dùng thiết bị/hồ sơ QA và dữ liệu mẫu; không gỡ app hay dữ liệu owner.

Chuẩn bị pack arm64 tin cậy và PDF thường/nhiều trang, PDF mật khẩu thử, trang xoay 90°/270°, XFDF highlight + ghi chú với kỳ vọng vị trí/nội dung, cùng file lỗi không thực thi; ghi nguồn, checksum và bản quyền fixture. Nếu thiếu, đánh dấu CHẶN từng mục liên quan, không trì hoãn các mục beta khác.

Bằng chứng trước nhập: regression XFDF/mindmap [53042339494](https://github.com/Pabhassaracitto/In4Up/actions/runs/53042339494), Analyze [53042339406](https://github.com/Pabhassaracitto/In4Up/actions/runs/53042339406), Design [53042339368](https://github.com/Pabhassaracitto/In4Up/actions/runs/53042339368) xanh trên `0786744c`. CI trên cây hợp và QA máy thật cần kiểm riêng.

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

Lỗi tái hiện trên bản beta tổng hợp: tạo issue riêng với mục checklist, thiết bị/Android, bước, kết quả mong đợi/thực tế, ảnh, SHA beta thực tế, APK/pack checksum và mức độ; với vấn đề bảo mật không đăng chi tiết khai thác ở issue công khai, báo HUB qua kênh phù hợp. Không có bản beta đúng hoặc không tái hiện → CHẶN/CHƯA KIỂM, không ghi ĐẠT/LỖI giả.

HUB sau khi nhận kết quả sẽ đối chiếu bằng chứng rồi trả thư nghiệm thu từng mục ĐẠT/LỖI, nêu CHẶN/CHƯA KIỂM nếu còn thiếu; lỗi beta cần sửa và xác minh trước stable. Sau khi sửa lỗi, kiểm lại trên beta mới và giữ kết quả cũ để đối chiếu. Bằng chứng hiện có: corpus host [run 53022344655](https://github.com/Pabhassaracitto/In4Up/actions/runs/53022344655) và regression XFDF/mindmap [run 53022344584](https://github.com/Pabhassaracitto/In4Up/actions/runs/53022344584) đều xanh trên `6f544b4065c5309a254f452c6476882daa183c92`, commit trước chỉ khác tài liệu so với `27ee322`; Design guard [53023887524](https://github.com/Pabhassaracitto/In4Up/actions/runs/53023887524) và Deploy [53023887512](https://github.com/Pabhassaracitto/In4Up/actions/runs/53023887512) xanh đúng `27ee322`. Không coi chúng là QA Android/iOS hoặc bằng chứng APK cài được.
