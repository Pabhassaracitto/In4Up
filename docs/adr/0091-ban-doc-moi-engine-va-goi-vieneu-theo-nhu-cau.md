# ADR-0091 — «Tạo bản đọc» cho mọi engine + gói VieNeu theo nhu cầu + engine VieNeu cho Windows

- Trạng thái: Accepted — 2026-12-03
- Card: PSRC-RENDER-ANY · PSRC-VIENEU-PACK · PSRC-VIENEU-WIN
- Liên quan: ADR-0083 («Tạo bản đọc» bản đầu, chỉ VieNeu), ADR-0028 (engine
  VieNeu, audio.cpp, module `:vieneu`), PSRC-187 (đọc theo đoạn), GitHub
  issue #17 / #18 (đóng gói VieNeu: kèm sẵn hay tải theo nhu cầu)

## Bối cảnh

Owner nêu ba việc sau bản 1.36.x:

1. **Lối vào «Tạo bản đọc» sai chỗ.** Nút chỉ nằm ở `ReadTopBar`, nhưng bố cục
   dock (mặc định) ẩn thanh trên (`main_shell.dart`) ⇒ trên thực tế lối vào duy
   nhất là Cài đặt › VieNeu. Tạo bản đọc là việc với *văn bản đang đọc*, không
   phải một thiết lập.
2. **Chỉ VieNeu tạo được bản đọc.** App quốc tế; Piper có giọng tốt cho nhiều
   ngôn ngữ, chạy offline và nhanh hơn VieNeu nhiều lần.
3. **VieNeu đóng gói thế nào** (issue #17/#18): engine + model nặng, chỉ phục
   vụ tiếng Việt, làm tăng dung lượng cài cho mọi người. Bản Windows còn báo
   "Bản cài này chưa kèm engine VieNeu-TTS (libvieneu_tts)…".

Điều tra (3):

- APK arm64 1.36.1 = 209 MB; phần VieNeu **trong APK** chỉ là thư viện native
  (`libvieneu_tts.so` + `libaudiocpp.so` + `libsea_g2p_rs.so`, vài MB). Model
  (~188 MB Q8_0), từ điển `sea_g2p.bin` (~60 MB), giọng **chưa bao giờ** nằm
  trong APK — người dùng phải tự tải từ Hugging Face rồi import tay.
- Windows: CI **chưa từng dựng** `vieneu_tts.dll`, và wrapper C++ còn **không
  biên dịch được** cho Windows (`file_exists(fs::path::c_str())` là `wchar_t*`,
  `dlopen`/`dladdr` không có). Câu báo trên Windows đúng sự thật nhưng là lỗi
  đóng gói, và nó gợi ý sai ("cài bản phát hành chính thức" — bản chính thức
  cũng không có).

## Quyết định

### 1. Lối vào «Tạo bản đọc» (PSRC-RENDER-ANY)

- Ngăn **«Đọc»** của dock tab Đọc: `ReadRenderEntryTile`
  (`Key('read-dock-create-rendering')`), cạnh các điều khiển phát.
- Tab **Nghe**: chip nguồn «Tạo bản đọc» (`Key('listen-create-rendering')`)
  cạnh Drive/Dhamma — bản đọc là một *nguồn audio*. Có văn bản đang mở ⇒ dùng
  nó; chưa có ⇒ màn cho dán văn bản. Xong thì nạp lại danh sách gần đây.
- Thanh trên tab Đọc giữ nút cũ (bố cục không dock). Cài đặt › VieNeu chỉ còn
  một liên kết (mở màn với ô dán văn bản).

### 2. Mọi engine offline tạo được bản đọc

- `RenderVoiceChoice.vieneu()` / `.piper(language, voiceId)`; màn có bộ chọn
  engine, ngôn ngữ + giọng Piper. Mặc định theo ngôn ngữ của văn bản (dò trên
  2 000 ký tự đầu) + lựa chọn lần trước (`read_render_engine_v1`): tiếng Việt
  + VieNeu sẵn sàng ⇒ VieNeu; còn lại ⇒ Piper.
- Độ dài đoạn = đọc trực tiếp của engine đó (VieNeu 200, Piper 280) ⇒ đoạn đã
  nghe còn trong `TtsCache` được dùng lại. Khoá job Piper có tiền tố
  `piper_tts:` để không đụng job VieNeu.
- Edge (online) **không** được dùng để tạo bản đọc: phụ thuộc mạng/giới hạn
  dịch vụ, và "studio offline" là mục đích của tính năng.
- Tên lớp/tệp `vieneu_render*`, kênh Android `in4up/vieneu_render`, thư mục
  `Documents/vieneu_renders` giữ nguyên (bản đọc cũ + hợp đồng Kotlin).

### 3. VieNeu: engine đóng gói sẵn, dữ liệu tải theo nhu cầu (có hỏi)

| Phần | Kích thước | Cách phân phối |
|---|---|---|
| Engine native (wrapper + audio.cpp + SEA-G2P) | vài MB | **Đóng gói** — Android arm64, Windows x64 |
| Model `vieneu-v3-turbo-q8_0.gguf` | ~188 MB | **Tải theo nhu cầu**, một chạm |
| Từ điển `sea_g2p.bin` (sha256 ghim) | ~60 MB | **Tải theo nhu cầu**, cùng gói |
| 25 giọng mẫu, mặc định «Hải Đăng» (= `voices/minh_quan_pro` của audio.cpp) | ~180 KB | **Đóng gói** sẵn (`assets/tts/vieneu/voices_v3_turbo.json`) — gói KHÔNG tải giọng |

**Giọng mặc định — một id, một tên, một nguồn (PSRC-VIENEU-VOICE, bổ sung
2026-12-05).** Upstream VieNeu đổi tên «Minh Quân Pro» → «Hải Đăng» (alias còn
trong asset), audio.cpp vẫn gọi cặp dữ liệu đó là `voices/minh_quan_pro`. Bản
đầu của ADR này cho gói tải lại cặp đó + `voices/manifest.json` từ HF ⇒ hai
nguồn cho cùng id (bản tải về bị preset đóng gói che, phí dung lượng), manifest
liệt kê ~25 id không có thư mục, và màn «Tạo bản đọc» không nói giọng nào được
dùng. Quyết định: id lưu trữ GIỮ `minh_quan_pro` (đã nằm trong prefs, khoá
cache, khoá job — đổi id là mất giọng đã chọn và cache), tên hiển thị luôn là
«Hải Đăng» qua `vieneuVoiceDisplayName` (không bao giờ lộ id), gói chỉ tải model
+ từ điển, «Tạo bản đọc» ghi tên giọng theo đúng luật chọn giọng lúc tạo
(`VieneuTtsEngine.resolveVoice`). `test/tts/vieneu_default_voice_test.dart`
chặn lệch giữa hằng số và `default_voice` của asset.

Vì sao **không** tải engine native lúc chạy: Google Play cấm tải mã thực thi
ngoài Play; trên Android 10+ thư mục dữ liệu app không cho thực thi (W^X) nên
`.so` tải về phải qua đường vòng; trên Windows DLL tải về bị SmartScreen/AV
chặn và cần ký riêng. Đổi lại chỉ tiết kiệm vài MB ⇒ không đáng.

Vì sao **không** đóng gói model: ~250 MB chỉ phục vụ người đọc tiếng Việt —
gấp đôi dung lượng APK cho mọi người dùng khác. Play Asset Delivery không áp
dụng cho APK phát hành ngoài Play (kênh phát hành chính của app).

**Không tải ngầm** (trả lời câu hỏi của owner): kể cả khi ngôn ngữ hệ thống
là tiếng Việt. 250 MB qua 4G mà người dùng không biết là tệ hơn một lần bấm;
và người Việt dùng app để học tiếng Anh/Trung sẽ không cần VieNeu. App **gợi
ý** đúng lúc VieNeu có liên quan:

- Cài đặt › VieNeu: thẻ «Gói tiếng Việt VieNeu» (`VieneuPackCard`).
- Màn «Tạo bản đọc» khi chọn VieNeu mà chưa sẵn sàng.

Thẻ kiểm khả năng **trước** khi mời tải: nền tảng không đóng gói engine ⇒ báo
"chưa hỗ trợ, dùng Piper/Edge"; engine không nạp được ⇒ báo "bản cài hỏng,
cài lại"; chỉ khi engine nạp được mới hiện nút tải (kèm hộp thoại xác nhận
dung lượng). `VieneuPackInstaller`: ghi `.part`, tiếp tục bằng HTTP Range khi
mạng đứt, từ điển qua dịch vụ có sẵn (sha256), model đăng ký qua đúng
`TtsService.importVieneuModel` (kiểm GGUF, ghi biến thể, dọn worker, hỏi lại
engine). Nguồn: repo tác giả `pnnbao-ump/VieNeu-TTS-v3-Turbo` (thư mục
`gguf/`) — trùng `download.repo` trong `model_specs/vieneu_v3_turbo.json` của
audio.cpp đã ghim. Import tay vẫn giữ cho máy không có mạng.

### 4. Engine VieNeu cho Windows x64 (PSRC-VIENEU-WIN)

- Wrapper (`native/tts_vieneu/vieneu_tts.cpp`): `LoadLibraryW` +
  `GetProcAddress("sea_g2p_abi_version")` thay `dlopen`; thư mục của DLL qua
  `GetModuleHandleExW`; mọi đường dẫn từ Dart (UTF-8) dựng bằng `fs::u8path`.
  audio.cpp mở file bằng `fopen(char*)` (ANSI code page trên Windows) ⇒ đường
  dẫn có ký tự ngoài ASCII (tên người dùng tiếng Việt) được đổi sang tên ngắn
  8.3 (`GetShortPathNameW`) trước khi đưa xuống engine.
- Dựng bằng **cùng** project CMake với Android (`android/vieneu`): project
  riêng vì llama.cpp trong `windows/CMakeLists.txt` đã khai báo target `ggml`.
  ggml của audio.cpp link **tĩnh** vào `audiocpp.dll` ⇒ không đụng `ggml*.dll`
  của Whisper cạnh `in4up.exe`. Tập lệnh CPU: mặc định của ggml khi
  `GGML_NATIVE=OFF` (AVX2/FMA/F16C) — giống llama.cpp đang ship trên Windows.
- `scripts/build_vieneu_windows.ps1` dựng `vieneu_tts.dll` + `audiocpp.dll` +
  `sea_g2p_rs.dll` (cargo `--no-default-features --features capi`) vào
  `windows/libs/` (đã được glob + install cạnh exe).
  `scripts/ci/verify_vieneu_windows_dlls.ps1` kiểm export bằng `dumpbin`.
- `build_final_complete.yml` (job Windows): dựng engine trước
  `flutter build windows`, kiểm DLL trong thư mục Release sau đó ⇒ **không thể
  phát hành bản Windows thiếu engine**. Workflow riêng
  `vieneu-engine-windows.yml` chạy khi đổi wrapper/CMake/submodule.
- Câu báo tách hai trường hợp (`vieneuEngineBlockerMessage(...,
  engineShipsOnPlatform:)`): Android/Windows thiếu lib ⇒ "Bản cài thiếu hoặc
  hỏng engine… cài lại"; Linux/macOS/iOS ⇒ "VieNeu-TTS chưa hỗ trợ trên nền tảng
  này… dùng Piper hoặc Edge".

## Hệ quả

- Người dùng không đọc tiếng Việt: dung lượng cài không đổi (engine vài MB đã
  có sẵn từ trước trên Android; Windows tăng vài MB).
- Người đọc tiếng Việt: một chạm (~250 MB, có xác nhận) thay vì tự tìm file
  trên Hugging Face rồi import tay.
- Hugging Face là phụ thuộc lúc chạy của gói tiếng Việt. Nếu repo đổi bố cục,
  import tay vẫn dùng được; khi audio.cpp đổi `download.repo` thì cập nhật
  `kVieneuPackRepo` cùng lúc nâng submodule.
- Chưa kiểm được trên máy Windows thật trong sandbox: CI dựng + kiểm export;
  nghiệm thu đọc thật cần một máy Windows (giống quy tắc máy thật của
  `docs/Bangiao/vieneu-voice-preview-2026-11-28.md`).
- Linux/macOS/iOS: chưa đóng gói VieNeu (không có nhu cầu đã biết; audio.cpp
  hỗ trợ — có thể thêm sau bằng cùng project CMake).
