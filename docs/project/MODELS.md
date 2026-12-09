# MODELS — Hướng dẫn đặt/tải model offline (STT · VAD · TTS)

> Áp dụng mọi build flavor. **Ưu tiên dùng trong app**: Home →
> **Quản lý Model AI** — mỗi model có nút **Import** (chọn file có sẵn)
> và **Tải về** (từ mạng, chỉ chạy khi bạn bấm — app không tự tải lúc mở).
> File này dành cho developer/adb — cách làm thủ công khi không có UI.

## Bảng tổng hợp (đặt ĐÚNG thư mục + ĐÚNG tên)

Android: `documents = /sdcard/Android/data/<package>/documents/`

| Flavor | package |
|---|---|
| release | `com.in4up` |
| dev | `com.in4up.dev` |
| beta | `com.in4up.beta` |

Windows: `documents = %LOCALAPPDATA%\<org>\<app>_documents/`

| Model | Thư mục (trong `documents/`) | Tên file | Kích thước | Dùng cho | Bắt buộc? |
|---|---|---|---|---|---|
| **Whisper STT** | `in4up_whisper_models/` | `ggml-tiny-q4_0.bin` (hoặc `ggml-tiny.bin`, `ggml-base.bin`…) | 37-75MB | Bóc băng audio → chữ (Tab Nghe, shadowing) | ✅ dùng STT |
| **Silero VAD** | `sherpa_vad_models/` | `silero_vad.onnx` | 2-5MB | Loại khoảng lặng — tạo lời file 30p nhanh, không đơ | ✅ khuyến nghị (thiếu → fallback chậm, không skip silence thật) |
| **Piper TTS** | `sherpa_piper_models/` | xem bảng giọng bên dưới | ~75MB/giọng | Đọc chữ offline (TTS cabin) | ✅ muốn TTS neural offline |
| **Zipformer ASR** | `sherpa_asr_models/` | `tokens.txt` + `encoder*.onnx` + `decoder*.onnx` + `joiner*.onnx` | 20-438MB/profile | Nhận diện giọng nói trực tiếp offline (Live STT cabin) | ✅ muốn live STT offline không phụ thuộc Google Speech |

## Zipformer ASR — Nhận diện giọng nói trực tiếp offline

```
<documents>/sherpa_asr_models/
  asr-vi-30M-int8/
    tokens.txt
    encoder.int8.onnx
    decoder.onnx
    joiner.int8.onnx
  asr-en-20M-streaming-int8/
    tokens.txt
    encoder-epoch-99-avg-1.int8.onnx
    decoder-epoch-99-avg-1.onnx
    joiner-epoch-99-avg-1.int8.onnx
```

**Tải model Zipformer ASR:**
- Tiếng Việt (30M int8): `https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-zipformer-vi-30M-int8-2026-02-09.tar.bz2`
- English (20M streaming int8): `https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2`

**ZIPFORMER-LANG-001 — NGÀY KIỂM 2026-12-09** (release `asr-models`):

| Profile | Ngôn ngữ | Archive | Bytes | Cỡ hiển thị |
|---|---|---|---:|---:|
| `asr-zh-small-int8` | zh | [sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-zipformer-ctc-small-zh-int8-2025-07-16.tar.bz2) | 50.536.402 | 51 MB |
| `asr-ru-int8` | ru | [sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-zipformer-ru-int8-2025-04-20.tar.bz2) | 60.239.942 | 61 MB |
| `asr-ja-en` | ja, en | [sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2](https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-zipformer-ja-en-reazonspeech-2025-01-17.tar.bz2) | 437.969.761 | 438 MB |

Lệnh kiểm lại:
```sh
gh api repos/k2-fsa/sherpa-onnx/releases/tags/asr-models \
  -q '.assets[]|"\(.name)|\(.size)"' | grep zipformer
```

RU và EN đã nằm trong 25 ngôn ngữ của Parakeet; ZH và JA là hai ngôn ngữ
mới. JA+EN vượt 300 MB nên UI hỏi xác nhận và cảnh báo trước khi tải.

**Giới hạn hiện tại:** ZH là model CTC (`model.int8.onnx` + `tokens.txt`),
không phải transducer ba file. Bộ dò và OfflineRecognizer hiện chỉ hỗ trợ
transducer, nên nút tải/import ZH bị vô hiệu cho đến khi bổ sung CTC. Các tên
archive được kiểm trên release, chưa xác minh chạy thực tế trên thiết bị.

## Piper TTS — 2 layout hợp lệ (app tự nhận cả hai)

```
<documents>/sherpa_piper_models/
  espeak-ng-data/                    ← BẮT BUỘC, dùng chung mọi giọng
  # Layout 1 — bundle k2-fsa chính thức (tải về, giải nén là đủ):
  en_US-libritts_r-medium.onnx
  tokens.txt                         ← tokens DÙNG CHUNG
  # Layout 2 — file riêng từng giọng (rhasspy/user):
  <voice>.onnx
  <voice>_tokens.txt
  <voice>.onnx.json                  ← tuỳ chọn (chứa audio.sample_rate)
```

**Tải giọng (nguồn chính thức, đã verify):**
- Trong app: Home → Quản lý Model AI → Piper → **Tải giọng**
  (ưu tiên VI / EN / ZH / HI, nút xem thêm).
- HuggingFace catalog (onnx + json) — **kiểm lại 2026-12-09**:
  `https://huggingface.co/rhasspy/piper-voices/tree/main`
- Bundle k2-fsa (onnx + tokens + espeak, app thử trước HF):
  `https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models`
- Gợi ý: `vi_VN-vais1000-medium` · `en_US-lessac-medium` ·
  `zh_CN-huayan-medium` · `hi_IN-pratham-medium`
- Sinhala: **ĐÃ CÓ** — `si_LK-google-medium` (medium, ~77 MB, file ONNX
  76.772.275 B) tại `si/si_LK/google/medium/` trong `rhasspy/piper-voices`
  (HF commit `7d19129` "Add si_LK google voice", 2026-11-28). Catalog kiểm lại
  **2026-12-09** (PIPER-SRC-001) nên đã thêm vào app; giọng này ở nhóm
  "Xem thêm ngôn ngữ" vì owner chưa chốt ưu tiên cho Sinhala.
- **Chưa có** giọng bản xứ (kiểm 2026-12-09) — đừng bịa, đừng tải giọng
  ngôn ngữ khác rồi tưởng là lỗi: **Burmese `my_MM`** (HF không có thư mục
  `my/`) · **Tamil `ta_LK`** (chỉ có `ta_IN`).
- Cách kiểm lại (chỉ đọc metadata HF, KHÔNG tải model):
  ```bash
  # ngôn ngữ có những biến thể quốc gia nào → chỉ thấy ta/ta_IN
  curl -s https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/ta
  # một giọng cụ thể: có .onnx + .onnx.json và size thật
  curl -s https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/si/si_LK/google/medium
  # hoặc tra voices.json (263 kB)
  curl -s https://huggingface.co/rhasspy/piper-voices/raw/main/voices.json | grep -o '"si_LK[^"]*"'
  # ngôn ngữ HOÀN TOÀN chưa có: tree API trả 404
  curl -s -o /dev/null -w '%{http_code}\n' \
    https://huggingface.co/api/models/rhasspy/piper-voices/tree/main/my
  ```
  Sau mỗi lần kiểm: ghi ngày vào đây + sửa
  `packages/in4up_stt/lib/tts/piper_voice_catalog.dart` (offer + `unavailableLanguages`).
- VAD: `https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx`

**Luồng trong app (khuyến nghị cho user):**
1. **Import thư mục** — chọn thư mục giọng đã giải nén (app tự copy onnx +
   tokens + json + espeak-ng-data vào chỗ đúng).
2. **Import file** — chọn 1-3 file (`*.onnx` + `*_tokens.txt`/`tokens.txt`
   + `*.onnx.json`).
3. **Tải giọng** — app tải bundle tar.bz2 về `documents/downloads/`,
   hiện hướng dẫn giải nén rồi quay lại Import thư mục.

## adb push (developer)

```bash
PKG=com.in4up   # hoặc com.in4up.dev / com.in4up.beta
DOC=/sdcard/Android/data/$PKG/documents

adb push ggml-tiny-q4_0.bin   $DOC/in4up_whisper_models/
adb push silero_vad.onnx      $DOC/sherpa_vad_models/
# Piper: push CẢ thư mục đã giải nén
adb push vits-piper-en_US-libritts_r-medium/ $DOC/sherpa_piper_models/
# (hoặc adb shell + cp từng file)

# Verify:
adb shell ls $DOC/in4up_whisper_models/ $DOC/sherpa_vad_models/ $DOC/sherpa_piper_models/
```

Lưu ý: `adb push` thư mục vào thư mục CHƯA TỒN TẠI trên Android sẽ tạo
thư mục con mang tên đó — tạo thư mục trước (`adb shell mkdir -p ...`)
hoặc push từng file.

## Quy tắc đã cố định (đừng đổi bừa)

1. **Absolute path qua path_provider** (`getApplicationDocumentsDirectory`)
   — không hardcode `/data/...` (bài học HttpException tablet, handover
   SECTION 1 Rule 1).
2. **Verification**: file tồn tại + size > 1MB trước khi dùng
   (VAD >1MB, Whisper theo minimum mỗi level).
3. **Không auto-download** lúc khởi động — chỉ tải khi user bấm
   (bài học "Connection closed" Battery Saver).
4. **Pointer FFI singleton**: `ensureSherpaBindings()` init 1 lần,
   model giữ trong singleton — không re-init liên tục (xung đột FFI
   whisper.cpp + sherpa_onnx).
5. Model KHÔNG đưa lên GitHub (nặng) — user push vào thiết bị hoặc tải
   trong app.

## Tinh chỉnh chức năng (KHÔNG phải ở đây)

Quản lý Model = nơi DÚNG ĐÚNG để có model. Tinh chỉnh dùng model thì ở
tab chức năng:
- **TTS**: Settings → Text-to-Speech — thứ tự nguồn (Piper/Offline/…),
  tốc độ, chọn giọng (giọng Piper hiện trong danh sách).
- **STT**: Tab Nghe — model Whisper tiny/base khi tạo lời.
- **VAD**: không có UI (threshold mặc định hợp lý 0.5).
