# SHERPA-CLONE-001 — WP0 báo cáo thẩm định Go/No-Go (chỉ điều tra)

> Mã việc: `SHERPA-CLONE-001` · Thư: `docs/Bangiao/THU-44-SHERPA-CLONE-001.md`
> Nhánh: `arena/bf1dd1f3-in4up` · Base: `e7da1ce` (nhánh HUB `arena/01a0251e-in4up`)
> Ngày điều tra: 2026-12-25 · Phạm vi: **chỉ điều tra và báo cáo.** Không sửa code sản phẩm, không sửa dependency, không tải/nhúng model vào repo.
> Trạng thái: **chờ HUB quyết định Go/No-Go bằng văn bản.** Báo cáo này không phải Go.

## 0. Tóm tắt cho HUB

| Câu hỏi | Trả lời ngắn | Mức bằng chứng |
|---|---|---|
| ZipVoice có API Dart trong bản đang pin `1.13.8` không? | **Có.** `OfflineTtsZipVoiceModelConfig`, `referenceAudio`, `referenceSampleRate`, `referenceText`, `numSteps` đã có ở tag `v1.13.8`. Giả thuyết THU "phải nâng lên bản mới để có Dart ZipVoice" **không đúng**. | Đã xác minh từ source GitHub tag (không phải pub.dev) |
| Có cần nâng `sherpa_onnx` lên `2.0.x` cho WP1 không? | **Không cần cho ZipVoice.** Nhưng `2.0.0` đã **gỡ espeak-ng và piper-phonemize**; đường Piper `vi_VN-*` hiện tại dùng `dataDir` (espeak) sẽ phải chuyển sang lexicon. Đây là rủi ro lớn nhất. | Đã xác minh release notes + source tag |
| Có clone **tiếng Việt** không? | **No-Go cho tiếng Việt.** ZipVoice công bố hỗ trợ Trung và Anh; không có nguồn chính thức nào trong các mục đã kiểm chứng tiếng Việt. | Đã xác minh (README upstream); thiếu nguồn VI |
| Dung lượng model | int8 distill: **109,2 MB** (archive) + vocoder **54,2 MB** ≈ **163 MB** tải. Cao hơn ước tính THU ở bản fp32. | Số từ GitHub API; chưa tải file về kiểm |
| RAM / RTF | **Chưa công bố** nguồn chính thức. Chỉ có một báo cáo cộng đồng: RTF ~1,0 trên Pixel 10 Pro (không đại diện cho mọi máy). | Chưa xác minh |
| Đề xuất | **Go có điều kiện cho WP1 chỉ ở bản `1.13.8` (không nâng 2.x)**, và chỉ khi Owner chấp nhận phạm vi **EN/ZH**. Nếu Owner cần tiếng Việt cho clone → **No-Go cho phạm vi đó.** Quyết định là của HUB. | — |

## 1. Hiện trạng trong repo (đã đọc, không sửa)

- `packages/in4up_stt/pubspec.yaml`: `sherpa_onnx: ^1.13.6`. `pubspec.lock` resolve `sherpa_onnx 1.13.8` và các gói native `sherpa_onnx_android_arm64 1.13.8` (cùng bộ android/linux/windows/ios/macos/web). Khớp với thư.
- `android/app/build.gradle.kts` (khoảng dòng 118–126): `ndk { abiFilters += "arm64-v8a" }`, nằm trong `defaultConfig`. Khớp với thư.
- Tiếng nói Piper: `packages/in4up_stt/lib/tts/sherpa_piper_tts_core.dart` tạo `OfflineTtsVitsModelConfig(... dataDir: espeak-ng-data ...)` trong worker isolate; kiểm espeak trước khi tạo `OfflineTts` (vì sherpa `exit(1)` nếu thiếu dữ liệu). Catalog/validator: `piper_voice_catalog.dart`, `piper_voice_doctor.dart`, `piper_import_paths.dart`.
- `packages/in4up_stt/lib/sherpa_bindings.dart`: `ensureSherpaBindings()` idempotent, gọi `sherpa.initBindings()` một lần.
- **Không có** code ZipVoice trong repo (`grep -ri zipvoice` chỉ ra tài liệu THU và KANBAN).
- Nhánh clone hiện có (VieNeu, **không phải** sherpa): `lib/features/tts/widgets/voice_clone_section.dart`, `packages/in4up_stt/lib/tts/vieneu_sample_normalizer.dart`. Ghi chú trong file: VieNeu v3 Turbo `has_speaker_encoder = false`, clone dựa trên `ref_codes` (giới hạn 8 s, 48 kHz). Test `test/tts/psrc171_voice_creation_test.dart` khẳng định không còn embedding placeholder. **Chưa kiểm trên máy thật** trong WP0, nên không kết luận chất lượng clone VieNeu. Nhánh này không bị ảnh hưởng bởi WP0.
- `docs/skills/i18n-localization/SKILL.md`: **thiếu** trong tree (đúng như THU cảnh báo). Thư mục `docs/skills/` chỉ có `aesthetic-consolidation`, `ci-red-debugging`, `design-tokens`, `frontend-design`, `multi-agent-gate-protocol`, `ui-ux-pro-max`. Báo cáo lại cho HUB; WP0 không đụng UI nên chưa cần.

## 2. Nguồn đã đối chiếu (ngày truy cập 2026-12-25)

| # | Nguồn | Kết quả |
|---|---|---|
| S1 | `GET api.github.com/repos/k2-fsa/sherpa-onnx/issues/3439` | Issue **open**, tạo 2026-03-29, cập nhật 2026-05-22. PoC cộng đồng Android TTS engine có ZipVoice; ghi RTF ~1,0 trên Pixel 10 Pro (CPU, `zipvoice_distill`, int8). Cũng ghi: 3 file ONNX (encoder/decoder/vocoder), `referenceAudio` + `referenceSampleRate` + `referenceText`, espeak-ng-data copy từ assets, WAV mono 24 kHz PCM s16. **Đây là thông tin của PoC, không phải yêu cầu API chính thức.** Đây cũng là nguồn gốc của khuyến nghị "3–10 s, 24 kHz" trong THU. |
| S2 | Releases `v2.0.0` (2026-10-23), `v2.0.1` (2026-10-26), `v2.0.4` (2026-12-09) | v2.0.0 có mục **"Remove espeak-ng and piper-phonemize from sherpa-onnx" (PR #4055)**. v2.0.0 cũng có "Fix ZipVoice heap overflow for short text at speed > 1" (#4051). v2.0.x bổ sung lexicon/TN cho Piper tiếng Việt (#4373, #4387, #4388, #4392, #4393 và các ví dụ ngôn ngữ khác). |
| S3 | `v1.13.8` (2026-09-10) | Không đề cập ZipVoice trong release notes; nhưng source tag có ZipVoice (xem S4). |
| S4 | Source tag `v1.13.8`, `flutter/sherpa_onnx/lib/src/tts_config.dart` và `tts.dart` | Có `class OfflineTtsZipVoiceModelConfig` (tokens, encoder, decoder, vocoder, dataDir, lexicon, featScale, tShift, targetRms, guidanceScale); `OfflineTtsGenerationConfig` có `referenceAudio`, `referenceSampleRate`, `referenceText`, `numSteps`. `dataDir` **chưa** đánh dấu deprecated. C header `sherpa-onnx/c-api/c-api.h` có `SherpaOnnxOfflineTtsZipVoice…`. |
| S5 | Source tag `v2.0.0` / `v2.0.4`, cùng file | `dataDir` bị đánh dấu `@Deprecated('Ignored since v2.0.0. Use lexicon or phonemeCodepoints instead.')`. ZipVoice dùng `lexicon`. |
| S6 | `dart-api-examples/tts/bin/zipvoice-zh-en-lexicon.dart` và `run-zipvoice-zh-en-lexicon.sh` (branch master) | Ví dụ ZipVoice dùng **lexicon** (không espeak), tham số `--num-steps` mặc định 4, `OfflineTtsGenerationConfig(referenceAudio, referenceSampleRate, referenceText, numSteps, extra: {min_char_in_sentence: 10})`. Script tải `sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2` và `vocos_24khz.onnx` từ release `vocoder-models`. Tên file: `encoder.int8.onnx`, `decoder.int8.onnx`, `tokens.txt`, `lexicon.txt`, `test_wavs/leijun-1.wav`. |
| S7 | `flutter/sherpa_onnx/pubspec.yaml` ở master | `version: 2.0.4`, `sherpa_onnx_android_arm64: 2.0.4`. **pub.dev không truy cập được** (HTTP 000 từ sandbox) nên chưa đối chiếu bản đã publish. |
| S8 | `pypi.org/pypi/sherpa-onnx/json` | Có các bản `1.13.2`…`1.13.8`, `2.0.0`…`2.0.4`; bản mới nhất `2.0.4`. Đây là chỉ dấu phụ, không thay thế pub.dev. |
| S9 | `GET .../releases/tags/tts-models` | Asset (digest sha256 do GitHub API trả): `sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2` 109,2 MB, sha256 `77219c8b40f4ee8d73a7f902305ff6c1128ef9b54461c41b4ca6ed890b6c2803`; `…distill-fp32…` 477,8 MB, sha256 `3b6729d03bf4ba64deeec113048bdbbe55dbc30580b609be76342e0099fd23a8`; `sherpa-onnx-zipvoice-zh-en-emilia.tar.bz2` (không distill, fp32) 634,7 MB, sha256 `098feeb0566875751eb8776b87060b9889b32b17d3649504e4514ce2b6a85100`; `…distill-zh-en-emilia.tar.bz2` 634,8 MB, sha256 `9bcb4076c78d9f31778b54189831d999dcca148f640b3f69a1b3c5975bc63599`; `espeak-ng-data.zip` 9,0 MB, sha256 `bc4525eafe31b4e3f5e43aea495f3169e97dd2544f1bbfe95514ce8a61baee39`. |
| S10 | `GET .../releases/tags/vocoder-models` | `vocos_24khz.onnx` 54,2 MB, sha256 `bcb3b970e384161c4d634f0bb9e999ff1c471b34c9bc0b1049a5014065ed3cc0`. |
| S11 | `k2-fsa/ZipVoice` (GitHub, Apache-2.0, cập nhật 2025-12-02) | README: "Multi-lingual: support Chinese and English." Model ZipVoice / ZipVoice-Distill phát hành 2025-06-16; tải từ HuggingFace. |

## 3. Giả thuyết THU đã kiểm — kết quả

| Giả thuyết trong THU | Kết quả WP0 |
|---|---|
| "nhánh sherpa mới có Dart `OfflineTtsZipVoiceModelConfig`" | **Sai một phần.** Đã có trong `1.13.8` (S4). Bản `2.x` đổi API (dataDir deprecated, ZipVoice dùng lexicon). |
| "thay đổi đóng gói espeak/piper-phonemize" | **Đúng.** `2.0.0` gỡ espeak-ng và piper-phonemize (S2). |
| "ví dụ `dart-api-examples` `zipvoice-zh-en.dart`" | Tồn tại dưới tên `zipvoice-zh-en-lexicon.dart` (S6). |
| "issue `#3439`" | Tồn tại, là PoC cộng đồng ZipVoice Android, open (S1). |
| "tên thành phần: `encoder.int8.onnx`, `fm_decoder.onnx`, `vocos_24khz.onnx`" | Một phần. Xác nhận `encoder.int8.onnx`, `decoder.int8.onnx` (S6), `vocos_24khz.onnx` (S10). **Không** xác nhận được `fm_decoder.onnx` (không mở được archive). |
| "distill int8 encoder+decoder ≈ 104–109 MB, vocoder ≈ 54 MB, tổng ≈ 160 MB" | **Đúng về số:** 109,2 + 54,2 ≈ 163 MB (tải, nén bz2 + vocoder). Số đo thật trên máy chưa có. |
| "bản fp32 551–635 MB" | **Không khớp.** Distill fp32 là 477,8 MB; bản không distill là 634,7 MB (archive). Cộng vocoder: ≈ 532 MB và ≈ 689 MB. Sửa lại con số này trong tài liệu. |
| "ZipVoice hiện có là Trung–Anh" | **Đúng** (S11, S6). |
| "Piper `vi_VN-*` và espeak có thể bị ảnh hưởng khi nâng 2.x" | **Đúng và là rủi ro chính.** Piper VI sang lexicon có trong 2.x (S2: #4373, #4388, #4392…). Chưa thử được trên máy. |

## 4. Rủi ro nâng `1.13.8` → `2.0.x` (WP1)

1. **espeak bị gỡ**: `sherpa_piper_tts_core.dart` hiện dùng `dataDir` (espeak) và kiểm `espeak-ng-data` trước khi tạo `OfflineTts`. Trên 2.x, `dataDir` bị bỏ qua. Piper `vi_VN-vais1000-medium` và `vi_VN-vivos-x_low` **phải chuyển sang lexicon** (`lexicon-vi.txt`, có trong release `tts-models`). Đây là thay đổi hành vi, không chỉ là bump version.
2. **Validator mới**: v2.0.x kiểm config TTS "against the asset manager before loading" (PR #4342). Có thể làm đổi cách `piper_voice_doctor` báo lỗi.
3. **Cấu hình mới**: v2.0.x thêm `numSteps` và progress callback cho ZipVoice (#4268). Không bắt buộc cho WP1.
4. **Trường hợp nên giữ 1.13.8**: ZipVoice có sẵn trong 1.13.8 và không cần thay đổi đường Piper. Nâng 2.x chỉ có lý do khi Owner muốn chuyển Piper sang lexicon hoặc có nhu cầu API khác.
5. **Lockfile và các pin không liên quan** (`just_audio_platform_interface`, `pdfrx`, `whisper_flutter_new`…) phải giữ nguyên theo THU; WP0 không kiểm được việc này vì không chạy `flutter pub get` (không có Flutter SDK trong sandbox).

## 5. Giới hạn môi trường — phải ghi rõ

- `pub.dev` **không truy cập được** từ sandbox (HTTP 000). Thông tin `sherpa_onnx` 1.13.8/2.0.x chỉ đối chiếu qua **source GitHub tag** và **PyPI**. Chưa xác nhận bản Dart đã publish khớp source.
- `huggingface.co` **không nằm trong danh sách host được phép**; model card, license weights và ví dụ Hugging Face **chưa xác minh**.
- Tải file từ `github.com/.../releases/download/...` bị redirect sang `release-assets.githubusercontent.com` và lỗi **SSL_ERROR_SYSCALL**. Vì vậy **chưa tải được archive**, không kiểm được tên file thực trong archive, không tính được sha256 cục bộ. Dùng digest do GitHub API cung cấp (S9, S10), **chưa đối chiếu lại bằng tải về**.
- Không có **Flutter SDK** và **thiết bị Android**: không build, không chạy, không đo RTF/RAM. Mọi số đo thiết bị = **chưa kiểm**.
- Không có nguồn chính thức về **license của weight ZipVoice** và **dataset Emilia**. Cần xác minh trước khi phát hành thương mại. Code `k2-fsa/ZipVoice` là Apache-2.0 (S11). `sherpa-onnx` là Apache-2.0 (theo `LICENSE` upstream, chưa đối chiếu lại trong WP0).
- File `test_wavs/leijun-1.wav` trong archive là mẫu giọng của người thật (ví dụ upstream). **Không** đưa vào repo hoặc APK.

## 6. Lệnh và kiểm tra đã chạy

```
python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-44-SHERPA-CLONE-001.md
  -> "OK: thư đúng dạng và mã còn nhận được."   exit 0

python3 tool/hop_thu.py --nhan SHERPA-CLONE-001 --nhanh arena/bf1dd1f3-in4up
  -> exit 0 (hướng dẫn: thêm 1 dòng AGENT-SYNC, KHÔNG sửa KANBAN)

git fetch origin arena/01a0251e-in4up   -> FETCH_HEAD OK (base hub tồn tại)

curl api.github.com/repos/k2-fsa/sherpa-onnx/issues/3439                    -> 200
curl api.github.com/repos/k2-fsa/sherpa-onnx/releases?per_page=30           -> 200 (v2.0.4 … v1.13.8)
curl api.github.com/repos/k2-fsa/sherpa-onnx/releases/tags/tts-models       -> 200 (digest sha256)
curl api.github.com/repos/k2-fsa/sherpa-onnx/releases/tags/vocoder-models   -> 200
curl api.github.com/repos/k2-fsa/sherpa-onnx/contents/...?ref=v1.13.8|v2.0.0|v2.0.4 -> 200
curl pypi.org/pypi/sherpa-onnx/json                                          -> 200
curl pub.dev/...                                                             -> 000 (không truy cập được)
curl github.com/.../releases/download/tts-models/sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2
  -> SSL_ERROR_SYSCALL (exit 35) — chưa tải được
```

## 7. Khuyến nghị và câu hỏi cần HUB/Owner quyết

1. **Phạm vi ngôn ngữ**: Owner có chấp nhận clone **EN/ZH** (không có tiếng Việt) không? Nếu cần VI → No-Go cho clone VI; giữ đường Piper/VieNeu hiện có.
2. **Phiên bản**: WP1 có giữ `sherpa_onnx 1.13.8` không? Khuyến nghị: **giữ 1.13.8**, không nâng 2.x trong WP1 trừ khi HUB chấp nhận rủi ro Piper/espeak (phải chuyển lexicon, có kiểm thử đầy đủ).
3. **Model**: xác minh license weight và dataset Emilia trước khi phát hành; kiểm tải về và sha256 cục bộ trong môi trường có quyền truy cập `release-assets`.
4. **Số đo**: RAM tối thiểu, RTF, thời gian load **chưa có nguồn chính thức**. Cần đo trên máy Android arm64 thật (WP4).
5. **Dung lượng**: cập nhật con số fp32 trong THU (532–689 MB, không phải 551–635 MB).

Khuyến nghị tổng: **Go có điều kiện cho WP1 ở `1.13.8`, phạm vi EN/ZH**, với điều kiện Owner xác nhận phạm vi và HUB ghi quyết định bằng văn bản. **Chưa đủ bằng chứng** cho: tiếng Việt, số RAM/RTF, license weight, tính toàn vẹn file. Các mục này ghi **chưa kiểm**.

## 8. Ràng buộc đã tuân thủ

- Không sửa code sản phẩm, `pubspec*.yaml`, `pubspec.lock`, `KANBAN.md`, `PLAN.md`, README hay workflow.
- Không tải model vào repo, không nhúng vào APK/assets, không auto-download.
- Chỉ thêm dòng AGENT-SYNC (dấu nhận) và file báo cáo này.
- Không tuyên bố Go; không suy Go từ CI xanh hay PR mở.

## 9. Bổ sung WP0 theo prompt mục 6 (2026-12-25, vẫn chỉ điều tra)

Cùng quy ước: "đã xác minh" = đọc được source/API; "chưa xác minh" = không tìm thấy hoặc không đọc được nguồn. Không có thay đổi code.

| # | Điểm cần thẩm định | Kết quả | Mức |
|---|---|---|---|
| 9.1 | Pattern Dart `piper-lexicon.dart` và `piper-phonemize.dart` (sherpa 2.0.4) | `piper-lexicon.dart` nạp `OfflineTtsVitsModelConfig(model, tokens, lexicon)`, `rule-fsts` tùy chọn, **không dùng espeak**. `piper-phonemize.dart` tạo `phonemeCodepoints` bằng gói `piper_phonemize` (espeak) **bên ngoài** sherpa. → Với In4Up, nhánh **lexicon** là nhánh không kéo espeak vào app; nhánh phonemize kéo GPL vào. | Đã xác minh (source) |
| 9.2 | Nguyên tắc phonemize ngoài sherpa của readeck (#187) | PR #187 của `MartinCa/readeck-audiobook` có thật (merged, nâng sherpa 2.0.1 cho Kokoro/Python). Mô tả PR **không** nói về khóa espeak, bỏ mảnh rỗng hay log một lần; chưa đọc code để xác nhận. | Chưa xác minh chi tiết |
| 9.3 | ZipVoice không nhận `phoneme_codepoints`; thứ tự token = reference trước, text đích sau | **Đúng.** `offline-tts-zipvoice-impl.h` (v2.0.4): khi có `phoneme_codepoints` thì log *"GenerationConfig.phoneme_codepoints is not supported by ZipVoice models and is ignored. Use lexicon or GenerationConfig.tokens"* — tức **bị bỏ qua, không báo lỗi**, nên nguy cơ thật là audio sai âm thầm. Chú thích source: `tokens[0]` dùng cho reference text, `tokens[1..]` cho văn bản sinh. | Đã xác minh (source) |
| 9.4 | `HasTextFrontend()` trong Dart | **Chưa có.** PR k2-fsa/sherpa-onnx#4384 đang **closed, không merge**. `tts.dart` ở `v2.0.4` và `master` không có chuỗi `HasTextFrontend`. → Validator WP2 phải tự kiểm theo metadata/cấu hình, không dựa vào API này. | Đã xác minh (PR + source) |
| 9.5 | Phonemizer không GPL: `floravox-capi` | **Không tìm thấy** trên GitHub search, PyPI (404) và npm (404). Không xác minh được. | Chưa xác minh (không tồn tại trong nguồn kiểm được) |
| 9.6 | Phonemizer không GPL: `voicegarden-lexicons` | Tồn tại: `AACTools/voicegarden-lexicons`. README: dữ liệu lấy chủ yếu từ **Wiktionary → CC BY-SA 4.0** (yêu cầu ghi công và chia sẻ tương tự; cần luật riêng khi đóng gói app); phần mã build Apache-2.0/MIT; không có GPL. `langs.json` có `vie`. **Chưa kiểm** bộ `vie` có khớp tập phoneme của `tokens.txt` các giọng `vi_VN-*` hay không, vì file tokens nằm ở release assets không tải được. GitHub API không nhận diện license của repo (trả `None`). | Đã xác minh (README, langs.json); khớp phoneme chưa xác minh |
| 9.7 | Lexicon tiếng Việt upstream (`lexicon-vi.txt`, `vietnamese-tn.tar.bz2`) | Có trong sherpa 2.0.x: `scripts/piper/vi/generate-lexicon-vi.py` (PR #4373, tác giả Tran Hoai Phu). **Script này dùng `piper_phonemize` với voice `vi` của espeak-ng** để sinh phoneme cho từng âm tiết, tức là **phụ thuộc GPL ở bước sinh lexicon**. Các ví dụ dart/rust/c dùng file này. `vietnamese-tn.tar.bz2` là rule FST, license chưa xác minh. | Đã xác minh (source) |
| 9.8 | Khớp lexicon với 15 giọng `vi_VN-*` trong catalog | Catalog hiện có **15 id** (đếm được): 25hours_single-low, adam1, calmwoman3688, kinhphat, maiphuong, manhdung, minhthu, mytam2, ngochuyen, ngochuyennew, ngocngan3701, vais1000-medium, vivos-x_low, vunga, yannew. **Chưa có bằng chứng** lexicon nào khớp convention phoneme của cả 15 giọng (cần tokens.txt từ release, không tải được). | Chưa xác minh |
| 9.9 | Tiền lệ sidevoice / audiolab / rust-tts-wrapper | `AACTools/rust-tts-wrapper#65` (merged): nâng `1.13.8 → 2.0.1`, mô tả "GPL-free, lexicon front-end", nêu lý do espeak bị gỡ (có thật). `deeeed/audiolab#510` (merged): nâng sherpa-onnx rn lên 2.0.1 (có thật). `sidevoice/sidevoice-engine` README nhắc "sherpa-onnx 1.13.8" nhưng **không tìm thấy PR #132** và không có chứng cứ "espeak câm tiếng". Chưa xác minh chi tiết việc audiolab buộc tải lại model. | Một phần đã xác minh |
| 9.10 | Tương thích ngược thư mục `sherpa_piper_models/` | Đây là **yêu cầu thiết kế**, không phải kết quả điều tra. Cần ràng buộc cho WP2/WP3: chỉ thêm file, không đổi tên/xóa file cũ; giọng đã tải phải đọc được sau khi cập nhật app. | Yêu cầu |

### Hệ quả cho quyết định Go/No-Go

1. **Đường Piper Việt trên 2.x bắt buộc đổi sang lexicon.** Lexicon chính thức được sinh bằng GPL (espeak). Nếu In4Up muốn tránh GPL trong app, cần một lexicon thay thế có chứng minh khớp phoneme của 15 giọng. Hiện **chưa có**. Nếu không, đường 2.x kéo GPL vào hoặc phải dùng lexicon chưa kiểm chứng.
2. **ZipVoice phải dùng `tokens`/`lexicon`, không dùng `phonemeCodepoints`.** Nếu code đưa nhầm trường này, sherpa bỏ qua và phát audio sai mà không báo lỗi. Đây là rủi ro WP2 cần test trực tiếp.
3. **Không có `HasTextFrontend` trong Dart.** Validator phải tự kiểm lexicon/tokens/metadata trước khi tạo `OfflineTts`.
4. **Giữ 1.13.8 vẫn là phương án có bằng chứng nhất** (ZipVoice đã có API, Piper Việt không phải đổi đường). Tiền lệ rust-tts-wrapper/audiolab nâng 2.0.1 nhưng không chứng minh được Piper Việt giữ nguyên chất lượng.

**Khuyến nghị không đổi:** Go có điều kiện cho WP1 chỉ ở `1.13.8` và phạm vi EN/ZH, sau khi Owner xác nhận phạm vi và HUB quyết định bằng văn bản. Bổ sung mục 9 không đủ để cấp Go cho tiếng Việt hay cho nâng 2.x.
