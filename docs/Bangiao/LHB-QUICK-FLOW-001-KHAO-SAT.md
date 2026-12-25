# LHB-QUICK-FLOW-001 — Khảo sát rút thao tác: Tạo lời & OCR PDF (audit 1.40.1, THƯ 16 P1)

- **Mã việc:** `LHB-QUICK-FLOW-001` · **Nhánh:** `arena/0fbfbac6-in4up` · **Thư cấp:** `docs/Bangiao/THU-16-LHB-QUICK-FLOW-001.md`
- **PR:** #359 (mở sớm khi nhận, commit nhận việc `5aff379`)
- **Trạng thái:** ✅ khảo sát, HUB đính chính số thao tác và phạm vi model — **CHƯA CODE** (thư yêu cầu: bản đề xuất ghi rõ mặc định + điểm Owner chốt *trước khi code*)
- **Đọc code tại:** nhánh này = `55614c4` (hub `arena/01a0251e-in4up`). Mọi dẫn chứng `file:line` đối chiếu tại SHA này.
- **QA máy thật:** **chưa kiểm** (sandbox không có Flutter SDK / thiết bị).

---

## 1. Kết luận rút gọn (đọc trước nếu chỉ có 1 phút)

1. **Tạo lời** đã có sẵn pattern "hành động hợp lý mặc định + thông báo cho đổi" ở tab Đọc
   (`smart_playback_bar.dart:137-146`, READ-RESUME-002). Thư của Owner yêu cầu khảo sát áp dụng pattern này
   sang "Tạo tự động" bằng **đếm ngược ~3 giây**; hành vi cụ thể chưa chốt. Lát cắt khả thi: một component thuần Dart
   (đồng hồ + trạng thái) gắn vào **2 chỗ** — nút «Tạo tự động» (tab Nghe) và hộp thoại lựa chọn
   của Video (nơi đang **bắt buộc 2 chạm** «Bắt đầu» mỗi lần).
2. **OCR PDF**: nút quét đã xuống **2 chạm** cho ca thường (mở sheet → «Quét N trang») — số chạm
   không phải vấn đề thật. Vấn đề thật là **script luôn mặc định Latin**
   (`pdf_ocr_sheet.dart:96`) dù người dùng từng quét tài liệu này bằng Chinese/Devanagari, và
   luồng ảnh `OcrFlow.start` **bắt buộc chọn script mỗi lần** (`ocr_flow.dart:71`) trong khi
   2 luồng khác (`startWithImage`) **không cho chọn luôn** — luôn Latin.
3. **Không tự tải model**: OCR model bundled theo ADR-0075 (gradle `:246-247`), Whisper auto-download
   TẮT (`stt_model_manager.dart:135-138`); model Whisper/sherpa có thể chưa cài và cần người dùng tải hoặc import thủ công. Rủi ro tự động hóa vì vậy
   chủ yếu là: **chạy trùng, chạy khi nguồn/model không khả dụng, ghi đè lời đã lưu, hết giờ trong
   khi người dùng đang đọc thông báo** — tất cả đã có chốt kỹ thuật ở §5–§6.
4. **7 điểm cần Owner chốt trước khi code** — §8. Trong đó quyết định lớn nhất: **hết 3 giây mà
   người dùng không phản ứng thì CHẠY với mặc định hay DỪNG** (D2), và countdown gắn vào luồng nào (D1).

---

## 2. Luồng "Tạo lời" — điểm vào thật (đã xác minh)

### 2.1 Bảng điểm vào

| # | Điểm vào | Đường dẫn code | Engine/route |
|---|---|---|---|
| L1 | Tab Nghe — tile «Tạo lời» (chưa có lời) | `listen_mode_screen.dart:2531-2543` (`Key('listen-studio-lyrics')`, `onTap: _toggleAiPanel :2542`) → panel chứa `_LrcModelSelector` (`:2878`) | xem L2 |
| L2 | Trong panel: nút **«Tạo tự động»** — chạy ngay với mặc định | `listen_mode_screen.dart:3207-3212` → `onGenerate(null, sentence, 'auto', false)` | Whisper level = AUTO, ngôn ngữ `auto`, grouping câu |
| L3 | Trong panel: **«Tùy chỉnh»** → chip Offline sherpa · picker Model · picker Ngôn ngữ · cụm câu/cụm → nút «Tạo lời thoại (LRC — …)» | `:3214-3218` (toggle `_advanced`), chip `:3224-3253`, model `:3255-3277`, ngôn ngữ `:3317-3345`, grouping `:3349-3365`, nút chạy `:3378-3391` → `_generateLrc :3185` | Whisper level tự chọn / sherpa offline |
| L4 | Hỏi lại trước khi chạy (LRC đã lưu / dữ liệu cũ chưa xác minh) | `generate_lrc_actions.dart:18-135` (`confirmAndGenerateLrc`) — hộp thoại «Đã có lời thoại» `:30-58`, «Dữ liệu cũ chưa xác minh» `:61-110` | chặn ghi đè |
| L5 | Tab Video — sheet phụ đề → nút «Tạo lời» | `video_subtitle_sheet.dart:195-198` → `video_player_screen.dart:371` (pop `'generate'`) → `confirmVideoTranscriptReplacement` (`:388`, chỉ khi đã có phụ đề) → `showVideoTranscriptionDialog` (`:394`) | Whisper offline-only, không fallback mạng (`video_transcription_dialog.dart:14-15`) |
| L6 | Hộp thoại lựa chọn Video — **bắt buộc** ngôn ngữ + model rồi «Bắt đầu» | `video_transcription_dialog.dart:20-76` (dropdown `:29-45` và `:47-60`, nút `:68`) → tiến trình `:189-236` (chuẩn bị/chiết xuất/nhận dạng, Hủy, «Chưa có model» → `:211-214` mở QL Model AI) | route do `transcript_route_policy` quyết (L7) |
| L7 | Chọn đường chạy theo **độ dài** (5 phút) | `transcript_route_policy.dart:57-59` (ngưỡng), `:71-104` (`decideTranscriptRoute`) — `inlineShort` / `vadLong` / `sherpaOffline`; gọi tại `player_stt_mixin.dart:407-424` | VAD pipeline cho file ≥5 phút |
| L8 | Không thuộc đợt này: «Tạo lời trong tab Nghe» (chỉ xuất âm thanh sang tab Nghe, `video_player_screen.dart:515-521`), «Mic trực tiếp» / `ListenLiveOfflineMic` (STT trực tiếp, không phải tạo lời file) | — | — |

### 2.2 Bảng trước/sau — số thao tác (chạm)

Ước tính từ code, **chưa đo trên máy thật**: tính cả chạm mở tile/panel hoặc sheet từ màn hình cha, đến nút bắt đầu hoặc thời điểm tự chạy. Không tính mở màn hình cha. "Đề xuất" áp cả D1 (countdown) + D2 (hết giờ = chạy) — nếu Owner chốt khác, số chạm đổi theo.

| Ca | Hiện tại | Đề xuất (nếu D1/D2 = có) | Ghi chú |
|---|---|---|---|
| Nghe · «Tạo tự động», chưa có LRC | **2** (tile → Tạo tự động) | **2 + thanh đếm 3 giây** [Chạy ngay][Hủy][Tùy chỉnh] | Chạm không đổi; thêm cửa sổ can thiệp đổi model |
| Nghe · «Tạo tự động», ĐÃ có LRC | **3** (+ 1 chạm «Tạo lại») | **3** (giữ hộp thoại — chống ghi đè, không countdown qua) | Hộp thoại là chốt an toàn, không rút |
| Nghe · tùy chỉnh, đổi 1 mục (vd ngôn ngữ) | **5** (tile → Tùy chỉnh → mở picker + chọn = 2 → Tạo lời thoại) | **5** — đồng hồ **dừng khi mở chỉnh**, sau chỉnh chạy theo lựa chọn hợp lệ | Đúng ràng buộc thư «ngừng/hủy đồng hồ khi mở chỉnh» |
| Nghe · tùy chỉnh đầy đủ (sherpa + model + ngôn ngữ + cụm) | **2 + 1 + (2+2+1+1) + 1 = 10** | **10** — không tự động hoá phần chọn | «Rút» ở đây không bằng cách bỏ chọn |
| Video · chưa có phụ đề sẵn | **3** (sheet phụ đề → Tạo lời → Bắt đầu) | **2** nếu countdown thay «Bắt đầu» (D1-B): Tạo lời → đếm 3s (Hủy · Chạy ngay · Tùy chỉnh) | Trừ 1 chạm là lợi ích thật duy nhất của countdown ở Video |
| Video · đã có phụ đề | **4** (+«Tiếp tục») | **3-4** | Xác nhận thay phụ đề giữ nguyên |
| Video · đổi model/ngôn ngữ | +2 đến +4 chạm dropdown | giữ — nằm trong «Tùy chỉnh» khi countdown | Dropdown Video **không đánh dấu model đã sẵn sàng** (khác menu tab Nghe `:3268-3273`) — ứng viên sửa lẻ |

### 2.3 Sẵn sàng model & luật không-tự-tải (bằng chứng)

| Engine | Sẵn sàng đo ở đâu | Tự tải? | Preflight hiện có |
|---|---|---|---|
| Whisper (Nghe/Video) | `SttModelInfo.isReady` = `status==downloaded && localPath!=null` (`stt_model_info.dart:314`); menu model đánh dấu `✓` (`listen_mode_screen.dart:3268-3273`) | **KHÔNG** — «Auto-download … vẫn TẮT», chỉ user bấm «Tải về» (`stt_model_manager.dart:135-138`, `ensureModel :139-167` trả lỗi hướng tới QL Model AI) | Video: «Chưa có model» → nút mở QL Model AI (`video_transcription_dialog.dart:211-214`) |
| Sherpa offline (Parakeet/Zipformer VI) | `_sherpaVerdict` đọc **kích thước 4 file** — bản import dở ≠ sẵn sàng (`listen_mode_screen.dart:3119-3147`; `player_stt_mixin.dart:303-337`, bài học AUDIT-1.21.0 #7 tránh SIGSEGV C++) | KHÔNG — import/tải thủ công | Chip tự tắt khi model biến mất (`listen_mode_screen.dart:3104-3110`); nút chạy bị chặn bằng `_sherpaBlockMessage` (`:3163-3184`) |
| OCR ML Kit (Latin/Chinese/Devanagari) | Bundled trong APK/IPA — «OCR model ship kèm bundled SDKs … KHÔNG có bước Tải về» (`ocr_service.dart:7-8`; ADR-0075 §1; `android/app/build.gradle.kts:246-247`) | Không tồn tại bước tải | `OcrService.isAvailable` — chỉ Android/iOS, UI ẩn nút ở desktop/web |

⇒ **Countdown KHÔNG BAO GIỜ được phép dẫn tới tải model** (giữ `ensureModel` tắt), và **không được
bắt đầu khi preflight model chưa qua** — nếu model chưa sẵn: hiện hướng dẫn QL Model AI ngay, không đếm.

### 2.4 Chống ghi đè / chống chạy trùng (nền có sẵn, tái dùng)

- **Không tự chạy khi import bài hát**: PSRC-157 — sheet Tạo lời chỉ mở qua thao tác tường minh
  (`player_stt_mixin.dart:638-652`); cache LRC vẫn tự nạp âm thầm.
- **LRC đã lưu → hỏi trước**: `generate_lrc_actions.dart:30-58`; chạy lại phải `forceRegenerate: true`
  (`player_stt_mixin.dart:356-366`). *Không countdown qua hộp thoại này.*
- **Job đơn luồng**: `_isGeneratingLrc` + `isProcessing` tắt nút (`listen_mode_screen.dart:3206,3219,3377`);
  Video `PopScope canPop: !_running` + Hủy qua job (`video_transcription_dialog.dart:199-227`).
- **Nguồn đổi / rời màn**: `_isCurrentAudio(path, generation)` rà trước mọi bước trong mixin
  (`player_stt_mixin.dart:346,360,407-413,434`); Video cancel khi dispose (`:183-186`).
- **OCR batch**: `OcrFlow.beginJob` vô hiệu job cũ (`ocr_flow.dart:46-55`), hủy giữa chừng **vẫn đưa
  phần đã có vào preview** (`pdf_ocr_sheet.dart:472-486`), snapshot bất biến không overwrite (ADR-0075 §3).

---

## 3. Luồng OCR PDF — điểm vào thật (đã xác minh)

### 3.1 Bảng điểm vào

| # | Điểm vào | Đường dẫn code | Chạm tối thiểu |
|---|---|---|---|
| O1 | PDF — thanh TTS «Quét chữ trang này» → sheet phạm vi | `pdf_tts_bar.dart:330-341` (`PdfOcrSheet.show :334` → `runPdfOcrBatchFlow :336`) | **2** (mở sheet → «Quét N trang» `:272-296`) |
| O2 | PDF — menu ⋮ «Quét OCR» (chặn platform trước) | `pdf_reader_screen.dart:1505-1527` | **2** |
| O3 | Ảnh — shell/library/ngăn kéo: `OcrFlow.start` | `main_shell.dart:912`, `library_screen.dart:420`, `text_library_drawer.dart:435` → `ocr_flow.dart:63-79` | **4+**: chọn script (`:71`, **bắt buộc mỗi lần**) → chọn nguồn → chọn ảnh |
| O4 | Ảnh đã biết đường dẫn: `startWithImage` — **không cho chọn script, luôn Latin** | `ocr_flow.dart:89-99`; caller: `memory_source_launcher.dart:214`, `unified_knowledge_sheet.dart:824` | 0 chọn script (luôn Latin — sai với trang sách Trung/Ấn) |

Trong sheet O1/O2: script field **đứng đầu** và luôn hiện (`pdf_ocr_sheet.dart:148-152`), khởi tạo
`OcrScript _script = OcrScript.latin` (`:96`) — **không đọc ngữ cảnh, không nhớ lựa chọn trước**.

### 3.2 Script ≠ ngôn ngữ (đúng bằng chứng thư)

- `OcrScript { latin, chinese, devanagari }` — đúng 3 giá trị, là **hệ chữ của ML Kit**, không phải ngôn ngữ
  (`ocr_script.dart:2`; map native `ocr_service.dart:667-671`).
- Nhãn picker: **«Latin (Việt, Anh, Pāḷi Roman)»** (`ocr_script_picker.dart:3-7`) ⇒ **tiếng Việt nằm trong
  Latin** — không có "script tiếng Việt", không được coi là riêng.
- ADR-0075 §1: script là tham số **theo request**, Latin mặc định; §9: *«Không đổi nguồn/ngôn ngữ explicit
  từ phỏng đoán OCR»* ⇒ prefill từ lựa chọn đã lưu của chính người dùng khác với "đoán từ kết quả OCR";
  đoán từ **tên file** bị cấm cả bởi thư và ADR.
- `ocr_script.dart:1` ghi «never global state» — prefill đề xuất ở §4 là **điền giá trị mở đầu cho job
  kế**, không biến script thành state toàn cục; cần Owner chốt (D6) vì mâu thuẫn nhẹ với chú thích này.

### 3.3 Ngữ cảnh "đáng tin" — những gì CÓ và những gì THIẾU

| Nguồn ngữ cảnh | Có sẵn? | Bằng chứng | Kết luận |
|---|---|---|---|
| (a) Script đã dùng trong lần quét **cùng tài liệu** này | **Một nửa**: manifest mỗi study lưu `script` + `pdfIdentity` (`ocr_study_store.dart:61-69`), nhưng store chỉ có `save`/`load` — **không có API truy vấn theo pdfIdentity** (`:20`, `:94`) | Đáng tin nhất (người dùng đã tự chọn cho chính tài liệu này) | Cần index nhỏ hoặc tra manifest — chi phí thật, xem D3 |
| (b) Lựa chọn cuối của người dùng (app-wide pref) | **Chưa có** — grep không thấy pref nào cho script | Đáng tin mức vừa | 1 pref bé — chi phí thấp nhất |
| (c) Metadata PDF (pdfrx) | Không dùng ở đâu; không có trường language chuẩn đáng tin | Không đáng tin | **Không dùng** |
| (d) Tên file / đoán từ nội dung | Bị cấm | THƯ 16 · ADR-0075 §9 | **Không dùng** |
| Mặc định an toàn khi thiếu ngữ cảnh | `OcrScript.latin` — phủ Việt + Anh + Pāḷi Roman | `ocr_script_picker.dart:3-7` | **Đúng mặc định đề xuất** |

Lưu ý kỹ thuật: `ocrScriptFromName` **throw** khi giá trị lạ (`ocr_script.dart:4-7`) — đọc pref/manifest
phải bắt lỗi và **fallback Latin**, không được crash (test §7).

---

## 4. Đề xuất lát cắt nhỏ nhất

Nguyên tắc: **mỗi lát cắt tự chứa, test thuần Dart được trên CI, không đổi hành vi đang chạy đúng,
không tự động chạy thao tác tốn phí/nhạy cảm.**

### Lát cắt A — Đếm ngược «Tạo tự động» (Tạo lời)

**Component thuần Dart** `AutoRunCountdown` (mới, không phụ thuộc Flutter widget trong lõi):
trạng thái `idle → counting → fired | cancelled`, tiêm `Ticker`/`DateTime` để test bằng **fake clock**;
kèm widget thanh mảnh (SnackBar-like hoặc bar dưới panel) 3 nút:

- **«Chạy ngay»** — bỏ qua đồng hồ, chạy tức thì (vẫn qua preflight + hộp thoại LRC đã lưu như hiện tại);
- **«Hủy»** — dừng, không chạy gì;
- **«Tùy chỉnh» / «Mở cài đặt»** — **dừng đồng hồ** và mở panel chỉnh (đúng ràng buộc thư: *ngừng/hủy
  đồng hồ khi mở chỉnh*).

**Luật bắt buộc (rút từ thư, ánh xạ vào code có sẵn):**

| Luật thư | Ánh xạ kỹ thuật |
|---|---|
| Không chạy đồng thời / chống chạy 2 lần | Giữ cờ `isProcessing/_isGeneratingLrc`; countdown tự cancel nếu job đã chạy; đếm 1 lần cho 1 tap |
| Hủy khi rời màn / đổi nguồn / lifecycle | `dispose` → cancel; nhận `player.currentSongPath` đổi (`_sttSourceGeneration`) → cancel; WidgetsBindingObserver `paused` → cancel (thư yêu cầu hủy ở lifecycle — **không** chỉ pause) |
| Chỉ chạy khi lựa chọn hợp lệ | Sau «Tùy chỉnh» → nút chạy thường đã có `_sherpaBlockMessage` (`:3163-3184`) + cảnh báo English-only (`:3284-3300`); countdown **không** thay các cửa chặn này |
| Không ghi đè file cũ | Countdown **không** đi vòng qua `confirmAndGenerateLrc`; hộp thoại LRC đã lưu vẫn hiện ở đầu job |
| Không tự tải model | Preflight trước khi **bắt đầu** đếm: Whisper `isReady` / sherpa verdict; chưa sẵn → hiện hướng dẫn QL Model AI, **không đếm** |
| Không gửi dữ liệu / mất phí khi chưa đồng ý | Cả 3 engine (Whisper/sherpa/VAD) offline trên máy — không có đường mạng; giữ nguyên, ghi chú trong test |
| Screen reader, không phụ thuộc phản ứng 3 giây | `Semantics` thông báo «Tạo lời tự động sau 3 giây» + 3 nút có nhãn; **hết giờ mà không phản ứng = theo D2** — người dùng không mất gì vì không bấm kịp (yêu cầu D2 phải chốt phương án an toàn) |
| Tôn trọng cài đặt người dùng | Có thể thêm công tắc «Hỏi trước khi tạo lời tự động» (mặc định theo D4); giá trị đọc qua `StorageService` như `readResumeAskKey` (`smart_playback_bar.dart:141-145`) |

**Gắn vào (theo D1):**
- **(A)** Nút «Tạo tự động» `listen_mode_screen.dart:3207-3212` — thay `onGenerate` trực tiếp bằng
  `countdown.start(defaults)`; chạm không đổi (+0), thêm cửa sổ 3 giây.
- **(B)** Hộp thoại lựa chọn Video `video_transcription_dialog.dart:20-76` — thay «Bắt đầu» bằng
  đếm 3 giây với mặc định `auto/auto`, 3 nút như trên; **trừ 1 chạm** cho ca thường.
- **(C)** Cả hai (đề xuất mặc định của khảo sát này: làm **B trước** — lợi ích chạm thật, rồi A nếu
  Owner muốn cửa sổ can thiệp ở Nghe).

### Lát cắt B — Đúng script cho OCR (không tăng chạm)

1. **Prefill theo thứ tự ngữ cảnh** (giá trị mở đầu, không ép):
   `script của lần quét trước CÙNG pdfIdentity (nếu tra được)` → `pref "lựa chọn cuối"` → `latin`.
   Áp đúng 2 chỗ khởi tạo: `pdf_ocr_sheet.dart:96` và `OcrScriptPicker.show(initial:)` tại
   `ocr_flow.dart:71` (nay luôn mặc định latin — `ocr_script_picker.dart:19`).
2. **Giữ hiển thị rõ**: field «Hệ chữ OCR» đã đứng đầu sheet (`:148-152`) — người dùng thấy giá trị
   đang chạy và đổi trước khi bấm «Quét»; **không** tự động chạy sớm hơn, **không** bỏ qua sheet.
3. **Lát cắt con (theo D5)**: 2 luồng `startWithImage` (Vườn nhớ / knowledge) nay **không có cách
   chọn script nào** — nếu Owner chốt làm, thêm 1 lượt picker với `initial` prefill (tăng 1 chạm ở
   2 luồng ít dùng, đổi đúng với trang Trung/Ấn).
4. **Không làm**: đoán script từ tên file; đổi lựa chọn đang hiển thị ngầm; tự quét lại tài liệu cũ.

### Lát cắt C (đề xuất lẻ, chờ Owner gật — không tự làm trong đợt này)

- Hộp thoại LRC đã lưu → pattern SnackBar «Dùng bản đã lưu · Tạo lại» theo READ-RESUME-002
  (`smart_playback_bar.dart:137-146`) — mặc định an toàn = dùng bản đã lưu, hoàn tác được;
- Dropdown model Video đánh dấu sẵn sàng `✓` như menu tab Nghe (`listen_mode_screen.dart:3268-3273`);
- Nhắc «Tạo lời trong tab Nghe» bớt 1 bước xác nhận (chỉ nếu Owner thấy vướng thật).

---

## 5. Rủi ro & kiểm soát (mỗi rủi ro = đối sách đã chỉ ra chỗ code)

| # | Rủi ro | Đối sách (nơi có sẵn / nơi làm mới) |
|---|---|---|
| R1 | Đếm 3 giây rồi chạy song song job thứ hai (tap lìa, tap 2 nút) | Cờ job đơn luồng sẵn (`_isGeneratingLrc`, `isProcessing`); countdown có token hủy — test «tap hai lần» |
| R2 | Hết giờ đúng lúc người dùng đang mở «Tùy chỉnh» | Luật «mở chỉnh = dừng đồng hồ» — test «mở chỉnh» bằng fake clock |
| R3 | Người dùng rời màn / đổi bài / app xuống nền giữa đếm | `dispose` + `_sttSourceGeneration` + observer `paused` → cancel — test «rời màn», «nền/foreground» |
| R4 | Model chưa sẵn → đếm rồi lỗi / SIGSEGV sherpa | Preflight trước khi đếm (§2.3); giữ nguyên chặn `_sherpaBlockMessage` — test «lỗi» |
| R5 | Ghi đè LRC/OCR đã lưu | Hộp thoại LRC giữ nguyên; snapshot OCR bất biến (ADR-0075 §3) — test «hủy» không mất bản cũ |
| R6 | Tự tải model / gọi mạng ngoài ý muốn | `ensureModel` tắt (`stt_model_manager.dart:135-138`); engine offline-only — test không thấy `downloadModel` được gọi |
| R7 | Prefill script sai lệch so với người dùng đang nghĩ | Field luôn hiện giá trị; đổi tay luôn thắng; không có ngữ cảnh ⇒ Latin rõ ràng — test «không có ngữ cảnh» |
| R8 | Manifest/pref chứa giá trị script lạ → crash | `ocrScriptFromName` throw (`ocr_script.dart:4-7`) → bắt, fallback Latin — test «script không hỗ trợ» |
| R9 | Screen reader không biết đang đếm / không bấm kịp 3 giây | Semantics live region + nút ≥48 dp; phương án «hết giờ» theo D2 đảm bảo không phản ứng cũng không mất gì |
| R10 | Đếm ngược làm chậm thao tác của người dùng quen tay | Có «Chạy ngay» ngay trên thanh; công tắc tắt đếm (D4) |

---

## 6. Các điểm tự động hoá khác — **danh sách trình HUB, không tự chạy**

(Theo thư: «Các điểm tự động khác trình HUB dạng danh sách, không tự chạy thao tác tốn phí/nhạy cảm».)

| Điểm | Đề xuất | Vì sao KHÔNG tự làm |
|---|---|---|
| Tự quét lại PDF đã có lớp chữ | Giữ tắt (mặc định bật «Bỏ qua trang đã có lớp chữ», `pdf_ocr_sheet.dart:236-262`) | Tốn pin/thời gian, không có dữ liệu mới |
| Tự quét toàn bộ thư viện ảnh / PDF vào đêm | Không đề xuất | Thao tác nặng, cần lựa chọn phạm vi tường minh |
| Tự tải model Whisper/sherpa khi thiếu | Không đề xuất — luật phiên cấm (§2.3) | Dung lượng lớn, cấm bởi AUDIT-1.21.0 & ADR-0075 |
| Tự tạo lời khi import bài hát | Không — đã bị PSRC-157 bỏ (`player_stt_mixin.dart:638-652`) | Hồi quy đã xảy ra, owner đã chốt |
| Tự đổi script OCR theo nội dung đã nhận dạng | Không | ADR-0075 §9 cấm suy ngôn ngữ từ phỏng đoán OCR |
| Tự gửi ảnh/tài liệu ra dịch vụ đám mây để OCR | Không — không tồn tại đường này trong app | Nhạy cảm dữ liệu |

---

## 7. Kế hoạch nghiệm thu (viết sẵn để chạy khi code — test thuần Dart, CI chỉ nhận thuần Dart)

### 7.1 Countdown (fake clock — không `sleep` thật)

File đề xuất: `test/lrc_auto_countdown_test.dart` (lõi thuần Dart) + widget test mỏng nếu cần.

| Ca | Kịch bản | Kỳ vọng |
|---|---|---|
| Hết giờ | `tick(3s)` | `fired` đúng 1 lần, đúng 1 job |
| Hủy | bấm Hủy trước khi hết giờ | `cancelled`, **0** job |
| Mở chỉnh | mở «Tùy chỉnh» giữa đếm | đồng hồ `stopped`, **0** job; chọn xong → chạy theo lựa chọn hợp lệ |
| Đổi model trong đếm | đổi level/sherpa trong đếm | giá trị chạy = giá trị **sau** đổi (không chạy với giá trị cũ) |
| Rời màn | `dispose` giữa đếm | cancel, 0 job |
| Đổi nguồn | `currentSongPath` đổi giữa đếm | cancel, 0 job |
| Tap hai lần | «Chạy ngay» ×2 / tap nút khi đã `countdown` đang chạy | đúng 1 job |
| Nền/foreground | observer `paused` giữa đếm | cancel (thư yêu cầu **hủy** ở lifecycle) |
| Lỗi | preflight model fail trước khi đếm | **không** vào trạng thái counting; hiện hướng dẫn QL Model AI |
| Hết giờ im lặng (D2=chạy) | không tương tác 3s | chạy với mặc định đã công bố — không lỗi, không mất lựa chọn |

### 7.2 Lựa chọn OCR

File đề xuất: `test/ocr/ocr_script_prefill_test.dart`.

| Ca | Kỳ vọng |
|---|---|
| Có ngữ cảnh (pref/script đã lưu hợp lệ) | sheet/picker mở với đúng giá trị đã lưu; bấm chạy → `PdfOcrRequest.script` = giá trị đó |
| Không ngữ cảnh | `latin` — nhãn «Latin (Việt, Anh, Pāḷi Roman)» hiển thị rõ |
| Manual override giữa chừng | giá trị tay thắng mọi prefill |
| Giá trị lạ trong pref/manifest (`ocrScriptFromName` throw) | fallback `latin`, không crash |
| Script không hỗ trợ trên nền tảng (desktop/web) | giữ nguyên cổng `isAvailable` — nút ẩn/ báo «OCR chỉ chạy trên Android/iOS» |
| Hủy giữa chừng | partial vẫn vào preview (`pdf_ocr_sheet.dart:472-486`), không mất kết quả |

Kết thúc đợt code: chạy `flutter analyze` + test thuần Dart; **QA máy thật chưa kiểm** tới khi có
kết quả trên thiết bị (ghi rõ trong PR).

---

## 8. ⚠️ Điểm cần Owner CHỐT trước khi code

| ID | Câu hỏi | Đề xuất mặc định của khảo sát |
|---|---|---|
| **D1** | Countdown gắn vào luồng nào? **(A)** «Tạo tự động» tab Nghe · **(B)** hộp thoại lựa chọn Video · **(C)** cả hai · **(D)** không làm countdown | **(B) trước, (A) sau** — B mới thật sự rút được chạm (3→2); A thêm cửa sổ can thiệp nhưng chạm không đổi |
| **D2** | Hết 3 giây mà người dùng **không phản ứng**: **CHẠY** với mặc định hay **DỪNG**? | **CHẠY** (đúng tinh thần «hành động hợp lý mặc định, thông báo nhỏ gọn và cho đổi» của READ-RESUME-002) — nhưng phải chốt vì đây là thay đổi hành vi «Tạo tự động» (nay chạy ngay → giờ chờ 3s) |
| **D3** | Nguồn prefill script OCR: **(a)** pref «lựa chọn cuối» · **(b)** index theo `pdfIdentity` từ manifest study · **(c)** cả hai (b thắng a) · **(d)** không prefill, giữ Latin | **(c)** nếu chấp nhận chi phí index nhỏ; **(a)** nếu muốn lát cắt bé nhất |
| **D4** | Có công tắc «Tắt đếm ngược / hỏi lại» trong cài đặt không? | Có — công tắc «Hỏi trước khi tạo lời tự động», mặc định **bật đếm** (theo D2) |
| **D5** | 2 luồng `startWithImage` (Vườn nhớ, knowledge) — có thêm chọn script không (nay luôn Latin, không có cách chọn)? | Có — 1 picker với prefill, vì đang **sai âm thầm** với trang Trung/Ấn |
| **D6** | ADR-0075 / chú thích `ocr_script.dart:1` («never global state») có cần bổ sung ngữ «prefill từ lựa chọn đã lưu, vẫn là tham số theo job» không? | Có — 1 dòng amendment, tránh hiểu nhầm về sau |
| **D7** | Thời lượng đếm cố định 3s hay theo cài đặt? | Cố định 3s trong đợt đầu; thêm cài đặt nếu có phản hồi |

---

## 9. Nhật ký nhận việc

| Mốc | Bằng chứng |
|---|---|
| Kiểm 3 lớp chống trùng | `hop_thu.py --trang-thai`: thẻ `proposed`; `gh pr list --search LHB-QUICK-FLOW-001`: rỗng; không PR/commit nào khác nhận mã |
| Kiểm thư | `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-16-LHB-QUICK-FLOW-001.md` → **OK, rc=0** |
| Nhận việc | `--nhan LHB-QUICK-FLOW-001 --nhanh arena/0fbfbac6-in4up`; dòng AGENT-SYNC + commit nhận `5aff379`; PR **#359** mở sớm |
| Báo cáo | tài liệu này (commit tiếp theo trên nhánh) |

**Lệnh / exit code:** như trên, tất cả rc=0 · **SHA cuối:** xem `git log` nhánh · **CI:** chạy trên PR #359 ·
**QA máy thật: chưa kiểm.**
