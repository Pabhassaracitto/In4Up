# THƯ 44 — HUB In4Up → agent In4Up: Thẩm định và thử clone giọng sherpa-onnx (ZipVoice) trên Android

> CẤP VIỆC: `SHERPA-CLONE-001`
> TRẠNG THÁI: 📋 proposed — chờ nhận; WP0 là cổng Go/No-Go, chưa duyệt thi công

## Giao việc và nguyên tắc
Owner đề xuất Hướng B: tận dụng sherpa-onnx đã có để **thẩm định** clone giọng zero-shot ZipVoice trên Android arm64, sau đó chỉ triển khai nếu khả thi và HUB duyệt. Đây là công việc nội bộ In4Up: thư `THU-44` trong `docs/project/MAILBOX.md`; `docs/hub/HUB-MAILBOX.md` là kênh liên dự án, không dùng thay hộp thư nội bộ. HUB nghiệm thu là `arena/01a0251e-in4up`; người duyệt cuối là Owner. Agent dùng **nhánh session thực được Arena cấp**, không tự tạo/đổi nhánh hay merge HUB/main.

**Thứ tự bắt buộc: WP0 → WP1 → WP2 → WP3 → WP4. WP0 chỉ điều tra và báo cáo; tuyệt đối không sửa code sản phẩm hoặc dependency trong WP0.** Sau khi nộp báo cáo WP0/PR/SHA, dừng chờ quyết định Go/No-Go bằng văn bản của HUB; không được suy ra Go từ CI xanh, PR mở hay thư này. Dấu nhận theo quy trình và báo cáo tài liệu WP0 được phép; HUB quản lý trạng thái KANBAN. Mỗi WP một milestone/commit có mã việc, báo SHA, kết quả và giới hạn; không gom báo cáo các WP làm một. Nếu No-Go hoặc không đủ bằng chứng, bàn giao báo cáo và phương án, không code bừa.

## Hiện trạng cần tự kiểm — không coi mọi giả định là kết luận
- HUB `3d85e8f2`: `packages/in4up_stt/pubspec.yaml` khai `sherpa_onnx: ^1.13.6`, `pubspec.lock` resolve `1.13.8`; `android/app/build.gradle.kts` có `abiFilters` arm64-v8a. Phải kiểm lại trên HUB mới khi nhận.
- `packages/in4up_stt/lib/sherpa_bindings.dart` có `ensureSherpaBindings()`; `lib/tts/sherpa_piper_tts_core.dart` dùng `OfflineTts`/VITS trong worker isolate; catalog `piper_voice_catalog.dart`, validator `piper_voice_doctor.dart` và `piper_import_paths.dart`. STT/VAD ở `stt_engine_sherpa.dart` và `vad/sherpa_vad_core.dart`. Kiểm đường dẫn đầy đủ dưới `packages/in4up_stt/`, cách khởi tạo, model/tokens/espeak và vòng đời native trước khi đề xuất thay đổi.
- VieNeu v3 Turbo là đường giọng Việt hiện có; không thay thế hay làm hỏng VieNeu/Piper/STT/VAD. VieNeu đã có luồng nhập mẫu/clone, nhưng ghi chú KANBAN cũ nói embedding có thể là placeholder nếu thiếu `libspeaker_encoder.so`: **không suy ra đã có clone thực**. Đối chiếu luồng này và các PR/việc liên quan để tránh làm trùng hoặc đè nhau.
- Owner cung cấp giả thuyết cần WP0 xác minh bằng nguồn chính thức: nhánh sherpa mới có Dart `OfflineTtsZipVoiceModelConfig`, thay đổi đóng gói espeak/piper-phonemize; ví dụ `dart-api-examples` `zipvoice-zh-en.dart`; issue `k2-fsa/sherpa-onnx#3439`. Tên thành phần model có thể khác (`encoder.int8.onnx`, `fm_decoder.onnx`, `vocos_24khz.onnx`); kiểm theo vai trò và metadata, không tin một tên cứng. Không coi `2.0.x`/API, chất lượng hay tương thích Piper là đã xác nhận trước WP0.
- Giả thuyết model ZipVoice hiện có là Trung–Anh, chưa xác minh tiếng Việt; PocketTTS được nêu là tiếng Anh. Trước khi có nguồn chính thức chứng minh hỗ trợ, **không quảng cáo clone tiếng Việt**: duy trì giọng Việt qua đường hiện có. Nếu không có model Việt mà Owner cần Việt, nêu rõ No-Go cho phạm vi ấy, chờ quyết định.
- Ước tính để kiểm: distill int8 encoder+decoder khoảng 104–109 MB và vocoder khoảng 54 MB, tổng khoảng 160 MB sau tải; bản fp32 551–635 MB không dùng mặc định. Đây không phải số đo xác nhận. Model chỉ tải khi người dùng chủ động đồng ý, on-demand có tiến độ, không nhúng model vào APK/assets hay tự tải khi mở app.
- Reference yêu cầu audio mẫu và transcript chính xác; gợi ý WAV mono PCM s16 24 kHz, 3–10 giây và `numSteps` đổi tốc độ/chất lượng. WP0 xác minh đúng model/API thay vì biến khuyến nghị thành yêu cầu cứng khi chưa có bằng chứng.

## WP0 — Thẩm định Go/No-Go (chỉ điều tra)
Đối chiếu phiên bản `sherpa_onnx` và release notes/breaking changes hiện hành trên pub.dev và upstream GitHub, Dart API ZipVoice, ví dụ chính thức và PoC Android cộng đồng. Với mỗi model: nguồn tải chính thức/URL, danh sách tên file thực + vai trò, ngôn ngữ, dung lượng tải/cài từng file và tổng, license model/vocoder/runtime, tình trạng checksum khi nguồn có, hỗ trợ Android arm64. Đánh giá nguy cơ chuyển `1.13.8` → `2.0.x`, đặc biệt espeak, Piper `vi_VN-*`, STT/VAD, ABI/FFI, kích thước và tích hợp isolate. Bảng phải nêu RAM tối thiểu/RTF **có nguồn hay chưa công bố**, không lấy số Pixel 10 Pro khoảng RTF 1.0 trong issue làm cam kết mọi máy. Phân biệt thông tin model và phiên bản có thể thay đổi.

Nêu lệnh/URL/tài liệu, ngày/phiên bản, bằng chứng, giới hạn môi trường, so sánh phương án và khuyến nghị Go/No-Go; không tải nội dung riêng tư hay nhúng model. Nếu pub.dev/model host không truy cập được hoặc thiết bị vắng, ghi **chưa xác minh**, dùng nguồn chính thức khác khi có, không đoán. Báo HUB SHA báo cáo; **dừng chờ HUB duyệt WP0**. Không code WP1 khi chưa có Go.

## WP1 — Nâng sherpa trên spike và hồi quy, chỉ sau Go WP0
Trên nhánh session được cấp, kiểm/bump phiên bản sherpa đã được HUB duyệt (2.0.x chỉ nếu tồn tại và phù hợp), `flutter pub get`, sửa lỗi build thuộc phạm vi sherpa. Không thay các pin không liên quan như `just_audio_platform_interface: 4.6.0`, `just_audio_web: 0.4.16`, override pdfium/pdfrx hay `whisper_flutter_new`. Giữ Android `arm64-v8a`. Mô tả xử lý espeak/piper-phonemize, FFI, native ABI, phiên bản trước/sau và lý do.

**AT-WP1:** build Android arm64-v8a; thực sự chạy Piper tiếng Việt `vi_VN-vais1000-medium` và `vi_VN-vivos-x_low`, STT và VAD sherpa; nêu model/thiết bị, lệnh/log, kết quả và phạm vi đã kiểm. Nếu Piper fail hoặc không thể chứng minh được do thiếu thiết bị/model, dừng và báo HUB lựa chọn an toàn; không tự chuyển sang WP2 hay phá đường đang dùng.

## WP2 — Lõi ZipVoice song song Piper
Chỉ sau WP1 đạt: tạo lõi `packages/in4up_stt/lib/tts/sherpa_zipvoice_tts_core.dart` song song Piper theo worker isolate/quy ước thư mục; khởi tạo binding an toàn, lifecycle/hủy/lỗi, validator kiểu `piper_voice_doctor` kiểm đủ vai trò encoder/decoder/vocoder/lexicon/tokens và metadata trước native, báo lỗi đọc được, không để `_Exit(-1)`. Đặt catalog riêng hoặc mở rộng catalog thích hợp: ID, ngôn ngữ được chứng minh, kích thước thực, danh sách file/nguồn và checksum **nếu upstream công bố**. Tái sử dụng hạ tầng tải/kiểm có sẵn, không tạo downloader thứ hai hay auto-download.

Hàm sinh nhận `referenceWav`, `referenceText`, text đích, `numSteps?`; xác thực định dạng, mẫu và transcript theo yêu cầu API được WP0 chứng minh, báo lỗi rõ rồi sinh WAV. Không tự nhận diện transcript là chính xác nếu người dùng chưa xác nhận.

**AT-WP2:** unit/widget test validator, file thiếu/hỏng, vai trò/biến thể tên và đầu vào; sinh thật một câu EN/ZH bằng mẫu có quyền trên desktop/emulator nếu hỗ trợ; ghi lệnh, kết quả và đường dẫn mẫu có thể chia sẻ khi được phép. Không tính mock là suy luận native thành công.

## WP3 — UI tối thiểu trong khu TTS
Sau WP2: theo pattern nhập giọng hiện có, cho ghi/chọn file mẫu → nhập/xác nhận transcript → chủ động tải model có tiến độ/dung lượng → nghe thử → lưu/xóa giọng clone; xóa giọng phải xóa file mẫu tương ứng theo lựa chọn, không xóa model dùng chung hoặc dữ liệu người dùng khác. Tối thiểu hiển thị cảnh báo **chỉ clone giọng của chính mình hoặc người đã cho phép**, trước khi xử lý; tránh tải lên mạng âm thanh/transcript và chỉ dùng on-device theo phạm vi được duyệt. Không tự tải model khi mở app.

Trước sửa UI đọc `docs/skills/aesthetic-consolidation/SKILL.md`, `docs/skills/multi-agent-gate-protocol/SKILL.md`, hướng dẫn i18n/ARB parity trong `AGENTS.md`. Owner trỏ `docs/skills/i18n-localization/SKILL.md`, nhưng file này không thấy trong tree HUB lúc cấp thư: kiểm lại; nếu vẫn thiếu thì báo HUB, dùng hướng dẫn i18n hiện có, không giả vờ đã đọc. Đảm bảo locale theo chuẩn dự án, quyền micro, hủy, lỗi, tiếp cận và quản lý mẫu riêng tư.

**AT-WP3:** luồng chạy trọn trên Android, consent hiển thị trước xử lý, không auto-download; test UI/validator và xóa file mẫu. Khi chưa có thiết bị, ghi **chưa kiểm**, không tự xác nhận đạt.

## WP4 — Máy thật và bàn giao
Theo ủy quyền HUB sau các cổng trước, build APK thử nghiệm `arm64-v8a` (không tự release), kiểm trên máy Android thật; ghi thiết bị/SoC/RAM, thời gian load, RTF với `numSteps` mặc định, RAM đỉnh, dung lượng tải/cài, một clip EN/ZH có quyền nghe được và hồi quy Piper Việt/STT/VAD. Bàn giao bảng version trước/sau; model/dung lượng dự kiến so với thực tế; RTF/RAM/phương pháp đo; file đổi và SHA từng WP, lệnh/kết quả/exit code, CI đúng SHA, lỗi/rủi ro/giới hạn ngôn ngữ và đề xuất giữ/lùi/loại. Không có thiết bị hay số đo thì ghi **chưa kiểm**, không tuyên bố nghiệm thu hoặc beta đã xong.

## Ngoài phạm vi và quy trình
Không tự train/convert model Việt, không khẳng định có model Việt nếu chưa có nguồn chính thức; không thay VieNeu, không nhúng model APK, không nâng package/pin ngoài phạm vi. Không tự sửa `KANBAN.md`, `PLAN.md`, version `pubspec.yaml`, README hay workflow/file cổng khi chưa có ủy quyền riêng; không force-push, merge hay phát hành. Đọc `AGENTS.md`, kiểm thư/card/PR/lịch sử chống trùng, chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-44-SHERPA-CLONE-001.md` và `python3 tool/hop_thu.py --nhan SHERPA-CLONE-001 --nhanh <nhánh-session-thực>`; thêm dấu nhận vào `AGENT-SYNC.md`, commit/PR sớm vào HUB. HUB cập nhật card; agent không phải tự chuyển KANBAN sang 🔨. Commit theo `SHERPA-CLONE-001 WP<k>: ...`, báo SHA từng WP. Ưu tiên kiểm nghiệm qua beta nếu dự án được duyệt, không tự release chính thức.
