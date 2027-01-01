# THƯ-59 — Báo cáo rà soát beta 1.41.1-beta.1

## Kết luận

**Chưa nghiệm thu chức năng trên thiết bị; chưa đủ điều kiện nghiệm thu stable/main.** Mã quản lý pack, mindmap trong phiên và nhập/xuất XFDF đã có trong beta; bằng chứng tự động đạt trong phạm vi bên dưới. Không coi build thành công là bằng chứng thao tác Android/iOS thành công.

Beta công khai [1.41.1-beta.1](https://github.com/Pabhassaracitto/In4Up/releases/tag/1.41.1-beta.1), tag trỏ `dcdd448fc1a2703b0c07325f0feeb67a0e3aa184`, Android `com.in4up` 1.41.1+54 arm64-v8a. [Build đa nền tảng](https://github.com/Pabhassaracitto/In4Up/actions/runs/53085090925) thành công sau khi chạy lại job Android lỗi HTTP 429; APK được kiểm chữ ký và điều kiện nâng cấp so với beta trước và stable 1.41.0. [Kiểm định tệp](https://github.com/Pabhassaracitto/In4Up/actions/runs/53089210067) tải lại và đối chiếu SHA256SUMS, kiểm cấu trúc; không kiểm cài/chạy trên thiết bị. IPA chưa ký.

## Đối chiếu từng mảng

| Mảng | Kết quả rà mã / tự động | Nghiệm thu máy |
|---|---|---|
| A. Pack nhập/gỡ/cài lại và file hỏng | Có màn Home → Document Engine, picker `.i4upack`, kiểm định manifest/payload, OS/ABI, ghi file, gỡ; unit test IO và pack. Build pack CI và kiểm độc lập như dưới. | **CHƯA KIỂM**: chọn file, cài, đóng/mở app, gỡ/cài lại, sai định dạng và file hỏng trên Android. Không gỡ ứng dụng hoặc dữ liệu owner. |
| B. Không có pack | Gate trả null khi vắng pack; reader hiện tại dùng pdfrx. | **CHƯA KIỂM**: PDF thường và chức năng cũ trước/sau khi gỡ pack. |
| C. License | Dialog có MIT, Apache-2.0 và NOTICE của Artefact; nguồn ghi rõ `ATTRIBUTION.md` cho từng crate không được nhúng. | **CHƯA KIỂM** việc mở, cuộn, đóng trên máy; danh mục và nghĩa vụ license của toàn bộ thư viện đi kèm **chưa được xác nhận đầy đủ** để phát hành rộng. |
| D. Mindmap | Từ menu của tài liệu văn bản local có Map ⇄ Outline, thêm/sửa/xóa nút và xác nhận xóa. **Chỉnh sửa chỉ ở bộ nhớ trong phiên; đóng màn hình rồi mở lại sẽ dựng lại từ tài liệu, chưa lưu cây/sửa ngược tài liệu.** | **CHƯA KIỂM** tương tác trên máy. Không dùng làm nơi lưu nội dung thật. Kiểm cả khi tài liệu không có dàn ý; việc mở lại mất chỉnh sửa là giới hạn đã biết, không ghi đạt lưu bền. |
| E. XFDF | Có UI nhập, xem cảnh báo và gộp annotation; xuất XFDF. Test parser/xuất/merge chạy trên host. Không phải trình xử lý đầy đủ mọi loại annotation: một số loại đổi thành highlight, các loại khác bỏ qua; highlight round-trip không giữ tách biệt đầy đủ note và selectedText. | **CHƯA KIỂM** E-a highlight + note ngoài app; E-b vị trí trang 90°/270°; E-c xuất rồi nhập vào bản sao PDF sạch. So sánh hình học/nội dung/số lượng trên máy; dùng dữ liệu mẫu. |
| F. PDF | Reader pdfrx và corpus so sánh engine/pdfrx có test host. | **CHƯA KIỂM** mở/cuộn/tìm/xoay PDF thường, PDF mật khẩu sai/đúng trên thiết bị. |
| Document Engine cho người dùng | Có cổng nạp và `DocEngineToolRunner` chỉ đọc, nhưng tìm trong cây beta không thấy code giao diện/sản phẩm gọi runner này. **Chưa nghiệm thu việc mở Office, thao tác tài liệu nâng cao hay 157 công cụ** chỉ dựa vào việc cài pack. Reader PDF hiện tại không tự biến thành engine mới. | **CHẶN theo phạm vi hiện có** việc QA công cụ engine qua giao diện; cài thành công không chứng minh đã nạp hay chạy tool. |
| iOS | Gate cố ý không hỗ trợ nạp engine bên ngoài; IPA chưa ký. | **CHẶN** kiểm engine trên iOS; reader/mindmap **CHƯA KIỂM**, cần IPA được ký và thiết bị phù hợp. |

## Bằng chứng tự động đúng cây beta

- [PLAN-065 regression](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083947986) trên `dcdd448f`: XFDF import/export, mindmap, installer/gate/runner và analyze/test package `in4up_docs` đều thành công. Có test round-trip parser nhưng **không thay thế** thử trang xoay thật hoặc ứng dụng bên ngoài.
- [Corpus host](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083947992) trên `dcdd448f`: build shim Linux rồi đối chiếu corpus engine với pdfrx và burn-in. Đây không phải native Android.
- [App Analyze + Locale](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083948056), [PDF panel regression](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083951510) và [Design guard](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083948002) trên `dcdd448f` thành công.

## Pack QA Android arm64

[Artifact `in4up-doc-engine-pack`](https://github.com/Pabhassaracitto/In4Up/actions/runs/53048406034) được build trên `a94d9aaad39d56851c336942ed2a1c50029609ea`; khi đối chiếu Git, `.gitmodules`, submodule Artefact, `packages/in4up_docs/rust`, builder pack và workflow build không đổi so với `dcdd448f`. Artifact Actions có thể yêu cầu đăng nhập GitHub và có thời hạn; không phải tệp nằm trong release beta. Siêu dữ liệu lúc rà báo hết hạn 2027-03-31; kiểm lại trước khi dùng.

[Kiểm chứng độc lập tại CI](https://github.com/Pabhassaracitto/In4Up/actions/runs/53166078743/job/164637329304):

- Tệp bên trong artifact: `in4up-doc-engine-android-arm64-v8a-0.14.0.i4upack`, **41.380.900 byte**; SHA-256 **`0a85eaf7ccfa2eb757f50ed5c06367f55067ed807ed0dfefec7edff8e6adc0db`**.
- Manifest `native-engine`, Android `arm64-v8a`, engine `0.14.0`, API `1`; payload là ELF64 AArch64, **96.320.616 byte**; payload SHA-256 `222899f610f300b4cfe75551c4230de5221f932836a69ec5b0645dbf11600213`. Đã đọc ZIP, kiểm CRC và hash payload/pack. Đây không chứng minh `.so` nạp hoặc chạy trên Android thật.
- Artifact Actions là ZIP bao ngoài; dung lượng ZIP ngoài không phải dung lượng `.i4upack` bên trong. Đối chiếu SHA-256 của **tệp `.i4upack` đã giải nén** với giá trị trên qua kênh tin cậy trước khi thử.

## Rủi ro cần xử lý / theo dõi

1. **Nguồn native chưa được xác thực độc lập trong app.** `verifyEnginePackBytes` gọi `PackFile.verify(bytes)` không truyền `expectedFileSha256`; payload hash nằm trong cùng pack. Kiểm tra này phát hiện hỏng/ngẫu nhiên, không chứng minh nguồn tin cậy. Chỉ thử pack CI đã đối chiếu hash qua kênh độc lập trên thiết bị QA; không nhập pack lạ. Trước stable cần thiết kế xác thực nguồn tin cậy và kiểm tra vòng đời cập nhật.
2. **Thay pack cùng phiên bản chưa bảo toàn bản cũ khi lỗi ghi/rename.** Installer tạo thư mục tạm nhưng xóa thư mục đích cũ trước `rename`; nếu rename thất bại sau đó, bản cũ đã bị xóa. Không mô tả toàn bộ thao tác thay thế là atomic có rollback. QA thử trên dữ liệu mẫu; cần test failpoint và phương án rollback trước stable.
3. **Trạng thái sau gỡ khi còn nhiều bản:** installer chọn bản mới nhất và sau khi gỡ có thể quay về bản cũ, nhưng UI đặt trạng thái hiển thị `_installed = null` mà không tải lại ngay. Cần tái hiện/kiểm bằng máy hoặc widget test và sửa nếu xác nhận; mở lại màn hình để kiểm lại trạng thái, không dựa vào một thông báo.
4. **Giới hạn dữ liệu mindmap và XFDF:** mindmap không lưu; XFDF chỉ hỗ trợ tập con, còn hình học xoay 90°/270° chưa có bằng chứng QA thiết bị. Không hứa round-trip không mất thông tin cho mọi file.
5. **License phụ thuộc:** chưa chứng minh đủ attribution/giấy phép của toàn bộ dependency theo bản binary phát hành. Rà riêng trước khi phân phối rộng/stable; việc dialog hiển thị 3 tài liệu upstream không tự chứng minh hoàn tất nghĩa vụ bên thứ ba.

## Hướng dẫn ghi kết quả

Thực hiện checklist [THƯ-59](THU-59-PDF-DOCENGINE-QA-001.md) và [QA beta tổng hợp](QA-BETA-TONG-HOP.md) trên bản beta đã ghi SHA; mỗi ca ghi **ĐẠT / LỖI / CHẶN / CHƯA KIỂM**, thiết bị/OS, bước, checksum APK/pack/fixture và ảnh bằng dữ liệu mẫu. Hiện chưa có bằng chứng máy nên không đánh dấu ca A–F đạt. Dùng bản sao PDF sạch để kiểm XFDF và không thử dữ liệu người dùng thật.
