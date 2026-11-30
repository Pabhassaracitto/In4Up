# ADR-0063 — VieNeu v1.32: giữ dữ liệu từng giọng, preset thật và import SAF

- Ngày: 2026-11-28
- Trạng thái: triển khai trên nhánh audit; chưa nghiệm thu âm thanh thiết bị thật.
- Nguồn: audit v1.32.0 của chủ dự án, ảnh chẩn đoán có model + SEA-G2P + giọng nhưng nghe thử không tổng hợp được.

## Bằng chứng

1. `VieneuTtsCore.synthesize` nhận lỗi worker rồi trả `null`; engine/UI chỉ còn câu chung “không tổng hợp được âm thanh”. Đây là mất chẩn đoán, chưa chứng minh được lỗi model của máy người dùng.
2. VieNeu vẫn dùng `FilePicker.getDirectoryPath` + `dart:io`, trong khi app đã có `SafModelFolderService` dùng `ACTION_OPEN_DOCUMENT_TREE` + ContentResolver, giữ đường dẫn tương đối. Không thể coi URI/path SAF là thư mục đọc được trực tiếp.
3. Import file chỉ nhận ba tên chuẩn và lấy thư mục cha làm ID. Trên Android thư mục cha là timestamp của file_picker; flat pack nhiều tên giọng bị gộp. JSON preset upstream bị bỏ qua.
4. audio.cpp ghim tại `f7ac446...`: `session.cpp` yêu cầu voice conditioning; GGUF không có default `minh_quan_pro` tự phát được. `prompt_tts_voice_clone.cpp` gọi speaker encoder từ WAV khi không có embedding. Wrapper cũ bỏ cả embedding ĐÚNG khi có ref codes → upstream có thể nhận audio rỗng.
5. `parse_reference_codes_file` của audio.cpp chỉ đọc số phân cách khoảng trắng; nhận CSV mà không chuẩn hoá là sai. Các frame v3 Turbo có 16 codebooks.

## Quyết định

- Giữ nguyên audio.cpp đã ghim, không sửa submodule hoặc audio realtime.
- Một adapter thuần Dart `vieneu_voice_import.dart` cho JSON preset, thư mục phẳng/nested, chuẩn hoá thành `voices/<id>/{ref_codes.txt,speaker.emb.txt,sample.wav}`.
- Thư mục có nhiều giọng được tách, không dừng quét cây khi thư mục cha có dữ liệu. Mẫu `samples/` của clone không bị đếm thêm thành giọng.
- Sửa an toàn import timestamp đời cũ: tạo các mục riêng với ID `<old>__<name>`, giữ nguyên file gốc, chỉ đánh dấu ẩn mục gộp sau khi ghi các mục mới. Không xoá dữ liệu người dùng.
- Đóng gói 25 preset nhỏ của VieNeu v3 Turbo (180 KB JSON, Apache-2.0, blob + LICENSE/NOTICE trong `assets/tts/vieneu/`), cài vào `_builtin_voices/`. Chỉ alias ID default cũ sang Hải Đăng để giữ prefs; từng preset có dữ liệu embedding/codes thật, không placeholder. Không tải model/audio ở runtime.
- Native giữ cả ref codes và embedding 192 chiều hợp lệ. Vẫn loại placeholder 256 số 0. Clone cũ chỉ có codes + WAV được cấp WAV thật cho speaker encoder. Không chế tạo embedding để báo thành công.
- Lỗi native đi nguyên văn qua isolate; engine vẫn trả failure cho router chung, còn nghe thử trực tiếp không fallback.
- Hai nút import thư mục VieNeu dùng SAF staging trên Android và dọn staging trong finally; hủy picker không mở picker thứ hai. Model được copy qua `.part` rồi rename, tránh copy đè chính nguồn. Probe lại sau khi nhập SEA-G2P, không tái dùng readiness cũ.
- Chẩn đoán “có dữ liệu” không phải “đã phát được”; phải nghe thử mới xác nhận.

## Kiểm chứng

- `scripts/test_vieneu_native.py`: compile wrapper thật bằng g++ với header C ABI đã ghim và recording backend. Kiểm cả codes+embedding, loại placeholder+WAV, trộn stereo về mono và giữ lỗi native. Đây không phải chạy GGUF thật.
- `test/tts/support/vieneu_v132_checks.dart` được gọi bởi suite CI hiện có: toàn bộ 25 preset thật, JSON→25 mục, flat/nested/WAV pack, reimport idempotent, phục hồi mục gộp giữ file gốc, CSV/codebook validation, giải mã lỗi worker, SAF URI→copy→import và hủy/mất quyền.
- Nhóm test discovery dùng engine thật, documents tạm và asset đóng gói; mở picker không nạp native worker.
- Cần thử Android với chính bộ model/user voices: nghe từng preset, từng clone cũ, SAF bộ trọn, picker hủy, và đối chiếu nguyên nhân native nếu còn lỗi. Chưa thể kết luận mọi model mirror đều tương thích.

## Giới hạn

- Không giải mã pickle/PyTorch `.pt` không tin cậy. Pack chỉ có `.pt` mà không WAV hoặc JSON/codes/embedding chuẩn chưa thể dùng; cần mẫu WAV hoặc xuất dữ liệu đúng định dạng.
- Tên giọng đã bị mất hoàn toàn khi các tệp được đặt chung tên generic không thể tự suy ra. Chọn thư mục SAF có cấu trúc thay vì đoán danh tính.
- Âm thanh/tốc độ/chất lượng native và RAM vẫn phải nghiệm thu trên thiết bị. Không gọi “95 test source-scan xanh” là chứng minh đã phát thành công.
