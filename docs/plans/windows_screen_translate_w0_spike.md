# W0 spike — Dịch màn hình desktop (Windows + Linux): cách đo và bảng kết quả

- **Mã việc:** `XLAT-SCR-WIN-001` · W0 · thư `docs/Bangiao/THU-9-XLAT-SCR-WIN-001-2026-12-10.md`
- **Bản thảo ADR cần số đo này:** `docs/plans/windows_screen_translate_w0_adr_draft.md`
- **Trạng thái:** Windows ⬜ **0/27 mục đã đo** (agent không có máy Windows; owner
  sẽ gửi kết quả sau). Linux: OCR Tesseract **đã đo trong sandbox** trên ảnh tổng
  hợp (mục T); 0/10 mục máy thật (mục L). Ô trống nghĩa là *chưa đo*, không
  phải *đạt*.

Spike chia hai phần vì chúng cần hai thứ khác nhau:

| Phần | Cần gì | Trả lời câu hỏi nào |
|---|---|---|
| **S1** | chỉ cần Windows PowerShell có sẵn | bản Windows, màn hình/DPI/gốc âm, API capture có mặt không, **OCR có tiếng Việt không** |
| **S2** | cần code native chạy được — D-4 đã chốt: đo bằng code capture của W1 | chụp thật, viền vàng, loại overlay khỏi ảnh, nội dung được bảo vệ |
| **T** | Python + `tesserocr` — agent đã chạy | Tesseract đọc chữ màn hình Anh / Việt / Pāḷi tới đâu, tốn bao nhiêu |
| **L** | một máy Linux có desktop | Wayland hay X11, portal có giao diện nào, Tesseract đã cài chưa |

## S1 — chạy script (không cài gì, không build gì)

Script: `scripts/qa/screen_translate_windows_spike.ps1`. Nó **không chụp màn
hình**, không dùng mạng, chỉ ghi một file báo cáo dạng chữ.

> ⚠️ Script này **chưa từng được chạy**. Nó được viết trong sandbox Linux không
> có PowerShell. Phép kiểm duy nhất đã làm: bộ phân tích cú pháp `tree-sitter`
> (bên thứ ba, không phải PowerShell thật) không báo lỗi nào ngoài 10 dòng kiểu
> `[Loại, Tệp, ContentType = WindowsRuntime]` mà nó không biết. Mỗi phép dò được
> bọc `try/catch`: dò nào hỏng sẽ in `[FAIL]` kèm lỗi và các dò khác vẫn chạy.
> Gặp `[FAIL]` thì gửi lại nguyên văn.

1. Chụp một ảnh thử bằng `Win+Shift+S`, lưu thành PNG. Nên có **cả chữ Anh và
   chữ Việt có dấu**, cỡ chữ nhỏ như giao diện thật. Đừng dùng ảnh nhạy cảm:
   chữ nhận dạng được sẽ nằm trong báo cáo.
2. Mở **Windows PowerShell** (bản màu xanh, không phải PowerShell 7), `cd` vào
   thư mục repo.
3. Chạy:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\qa\screen_translate_windows_spike.ps1 -Image C:\duong\dan\anh.png -Languages "en-US,vi"
   ```

4. Script ghi `xlat_scr_win_spike_<build>.txt` ở thư mục hiện tại. Gửi lại file
   đó (dán vào chat hoặc đính vào PR).
5. Lặp lại trên máy còn lại (cần **một máy Windows 10 và một máy Windows 11**),
   nếu được thì có một máy cắm hai màn hình khác tỉ lệ scale.

### Bảng S1

| # | Điều cần đo | Windows 10 | Windows 11 | ADR dùng ở |
|---|---|---|---|---|
| S1-1 | Bản + build (`build=`) | ⬜ | ⬜ | Q3 |
| S1-2 | `GraphicsCaptureSession.IsSupported()` | ⬜ | ⬜ | Q1, Q1b |
| S1-3 | Có thuộc tính `IsCursorCaptureEnabled` | ⬜ | ⬜ | Q1 |
| S1-4 | Có thuộc tính `IsBorderRequired` | ⬜ | ⬜ | Q1 |
| S1-5 | Danh sách `available_recognizer_languages` | ⬜ | ⬜ | Q2 |
| S1-6 | `is_language_supported vi` | ⬜ | ⬜ | Q2, **D-2** |
| S1-7 | `max_image_dimension` | ⬜ | ⬜ | Q2 |
| S1-8 | OCR ảnh thử bằng `en-US`: số dòng, `elapsed_ms`, chữ Anh đúng không | ⬜ | ⬜ | Q2 |
| S1-9 | OCR ảnh thử: chữ Việt **có giữ dấu** không (nhìn bằng mắt) | ⬜ | ⬜ | Q2, **D-2** |
| S1-10 | Box `[trái,trên,phải,dưới]` của 2–3 dòng có khớp vị trí trong Paint | ⬜ | ⬜ | Q4 |
| S1-11 | Mỗi màn hình: `width/height` khớp Settings › Display; `scale` khớp ô Scale | ⬜ | ⬜ | Q4 |
| S1-12 | Hai màn hình: có màn hình nào `left` hoặc `top` **âm** không (ghi lại bố trí) | ⬜ | ⬜ | Q4 |
| S1-13 | `text_scale_factor` khi đổi Settings › Accessibility › Text size | ⬜ | ⬜ | Q4 |

## S2 — cần code native (D-4 đã chốt 2026-12-10: phương án b)

Những điều dưới đây **không đo được bằng script**: chúng cần một chương trình
gọi `Windows.Graphics.Capture` thật. Bản thảo ADR đề xuất phương án (b) ở D-4:
dùng chính code capture của W1 làm phương tiện đo, build bằng `build.yml` bấm
tay, owner chạy `.exe`. Cho tới lúc đó các ô này để trống.

| # | Điều cần đo | Windows 10 | Windows 11 | ADR dùng ở |
|---|---|---|---|---|
| S2-1 | `CreateForMonitor` trả item; kích thước frame = `rcMonitor` của màn hình đó | ⬜ | ⬜ | Q1, Q4 |
| S2-2 | Chụp màn hình A **không** chứa nội dung màn hình B | ⬜ | ⬜ | Q1 · tiêu chí 1 |
| S2-3 | Viền vàng: có hiện không, có lọt vào frame không | ⬜ | ⬜ | Q1 |
| S2-4 | Từ lúc bấm tới lúc có frame (ms); cần mấy nhịp `DwmFlush` sau khi ẩn overlay | ⬜ | ⬜ | Q5 |
| S2-5 | Overlay có `WDA_EXCLUDEFROMCAPTURE` **không** xuất hiện trong frame | ⬜ | ⬜ | Q5 · tiêu chí 4 |
| S2-6 | Chỉ ẩn overlay (không affinity): lần chụp kế **không** thấy overlay cũ | ⬜ | ⬜ | Q5 · tiêu chí 4 |
| S2-7 | Lớp bong bóng xuyên chuột: bấm xuyên được xuống app bên dưới; dải nút vẫn bấm được | ⬜ | ⬜ | Q5 |
| S2-8 | Ứng dụng thường (trình duyệt, Notepad): chụp + OCR ra chữ | ⬜ | ⬜ | tiêu chí 1 |
| S2-9 | Cửa sổ **quyền cao** (Task Manager, app "Run as administrator"): chụp được không, lớp chọn vùng kéo được không | ⬜ | ⬜ | kế hoạch mục 6 |
| S2-10 | Nội dung **được bảo vệ** (video DRM, app chặn chụp): frame đen hay bị loại | ⬜ | ⬜ | Q1b · kế hoạch 3.4 |
| S2-11 | Hộp thoại UAC (secure desktop): hành vi khi đang chụp/chọn vùng | ⬜ | ⬜ | kế hoạch mục 6 |
| S2-12 | Scaling 100/125/150/200%: box vẽ đè khớp chữ gốc | ⬜ | ⬜ | Q4 · tiêu chí 3 |
| S2-13 | Hai màn hình khác scale, một màn hình gốc âm: box vẫn khớp | ⬜ | ⬜ | Q4 · tiêu chí 3 |
| S2-14 | `.exe` build CI chạy trên máy Windows sạch (không có Visual Studio) | ⬜ | ⬜ | Q6 · tiêu chí 7 |

## T — Tesseract trên ảnh tổng hợp `[đã đo: sandbox 2026-12-10]`

Chạy lại được:

```
python3 -m venv /tmp/tsenv && /tmp/tsenv/bin/pip install tesserocr pillow
git clone --depth 1 --filter=blob:none --sparse https://github.com/tesseract-ocr/tessdata_fast /tmp/tessdata_fast
git -C /tmp/tessdata_fast sparse-checkout set --no-cone /eng.traineddata /vie.traineddata /script/Latin.traineddata /script/Vietnamese.traineddata
/tmp/tsenv/bin/python scripts/qa/screen_translate_tesseract_spike.py \
    --tessdata /tmp/tessdata_fast --font /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
```

Điều kiện đo: `tesserocr` 2.13.0 (kèm Tesseract 5.5.4, Leptonica 1.87.0),
`tessdata_fast` @ `8741641`, Debian 12, 2 vCPU Xeon 2,6 GHz. Script vẽ một ảnh
1920×1080 gồm hai cột chữ đã biết trước ở 5 cỡ, rồi so kết quả OCR với chữ gốc.

CER = tỉ lệ ký tự sai (khoảng cách sửa ÷ độ dài chữ gốc); 0 % là đúng hết. Năm số
ứng với cỡ chữ **12 / 14 / 16 / 20 / 28 px**. Nền sáng, `--psm 11`:

| Model | Dữ liệu | Thời gian (một lần chạy; lần khác lệch khoảng 0,1 s) | Câu Anh | Câu Việt | Chữ Việt có dấu đứng rời | Pāḷi Roman |
|---|---|---|---|---|---|---|
| `eng` | 4,11 MB | 1,01 s | 0 / 0 / 0 / 0 / 0 | 23,6 / 23,6 / 27,7 / 23,6 / 22,3 | 100 / 97,7 / 93,0 / 90,7 / 83,7 | 14,9 / 15,6 / 15,6 / 14,3 / 14,3 |
| `vie` | 0,53 MB | 0,95 s | 0,8 / 0 / 1,7 / 0,8 / 0 | 0 / 0 / 6,1 / 0 / 0 | 69,8 / 86,0 / 83,7 / 81,4 / 60,5 | 14,3 / 13,6 / 13,6 / 13,6 / 14,3 |
| `eng+vie` | 4,64 MB | 1,43 s | 0 / 0 / 0 / 0 / 0 | 3,4 / 0,7 / 6,8 / 0,7 / 2,0 | 69,8 / 81,4 / 83,7 / 81,4 / 60,5 | 13,6 / 14,3 / 13,6 / 13,6 / 14,3 |
| `script/Vietnamese` | 1,67 MB | 1,42 s | 0,8 / 0 / 0,8 / 0 / 0 | 0 / 0 / 6,1 / 0 / 0 | 86,0 / 83,7 / 81,4 / 90,7 / 67,4 | 13,6 / 14,3 / 14,3 / 14,3 / 14,3 |
| `script/Latin` | 89,38 MB | 1,53 s | 0 / 0 / 0 / 0 / 0 | 13,5 / 13,5 / 16,2 / 10,8 / 11,5 | 100 / 97,7 / 93,0 / 90,7 / 81,4 | 8,4 / 8,4 / 8,4 / 8,4 / 8,4 |

Các quan sát khác, cùng lần chạy:

- **Nền tối:** CER gần như không đổi, nhưng chậm hơn: 1,5–2,6 s so với 0,9–1,5 s.
- **Hộp dòng** so với hộp mực thật: IoU trung bình 0,99 (Anh, Pāḷi), 0,95 (Việt),
  0,78 (dòng chữ rời).
- **`--psm 3`:** độ đúng tương đương `--psm 11` trên câu (ví dụ `vie` câu Việt
  0 / 0 / 3,4 / 0 / 0). **`--psm 6`: hỏng** — CER 43,5–100 %, IoU 0,00, vì nó coi
  cả ảnh hai cột là một khối.
- **Lỗi cụ thể của `vie` ở 16 px:** đọc "một" thành "mị" và rơi mất "dịch.".
  Vì sao riêng cỡ 16 px thì chưa tìm hiểu.
- **Pāḷi:** mọi model đều làm mất dấu — `ā`→`ä`/`ã`/`a`, `ṃ`→`m`, `ṅ`→`n`/`ñ`,
  `ṭ`→`t`, `ḍ`→`d`, `ṇ`→`n`, `ḷ`→`l` hoặc `|`.

**Phép đo này KHÔNG nói được gì về:** ảnh chụp màn hình thật (ClearType, phông
khác, chữ trên nền ảnh, biểu tượng xen chữ); phóng to ảnh trước khi OCR
(`--scale`, chưa chạy); chương trình dòng lệnh `tesseract` của bản phân phối
(ở đây gọi qua thư viện); máy yếu hơn. Một phông, một ảnh, một lần chạy — đủ
để chọn hướng, chưa đủ để hứa chất lượng.

## L — máy Linux thật (chưa ai chạy)

1. Chụp một ảnh màn hình có cả chữ Anh và chữ Việt, lưu thành `shot.png`.
2. Mở terminal tại thư mục repo, chạy:
   `bash scripts/qa/screen_translate_linux_spike.sh -i shot.png`
3. Gửi lại file `xlat_scr_linux_spike_*.txt` mà script vừa báo.

Script chỉ đọc thông tin: không chụp màn hình, không dùng mạng, không cài gì.
Nó mới chạy trong sandbox không có desktop (mọi mục báo "thiếu") và chạy với
`gdbus` + `tesseract` **giả lập** để thử nhánh "có"; chưa chạy trên desktop thật.

| # | Điều cần đo | GNOME (Wayland) | KDE (Wayland) | X11 | ADR dùng ở |
|---|---|---|---|---|---|
| L-1 | `session=` là gì | ⬜ | ⬜ | ⬜ | L1 |
| L-2 | `portal=running`; phiên bản `Screenshot` | ⬜ | ⬜ | ⬜ | L1 |
| L-3 | Phiên bản `ScreenCast`; `AvailableSourceTypes` | ⬜ | ⬜ | ⬜ | L1 (giai đoạn 2) |
| L-4 | `GlobalShortcuts` có mặt không | ⬜ | ⬜ | ⬜ | phím tắt |
| L-5 | `tesseract` đã cài sẵn chưa; có `vie` chưa | ⬜ | ⬜ | ⬜ | L2, **DL-2** |
| L-6 | `from_stdin: OK` (đọc ảnh qua stdin, không cần file tạm) | ⬜ | ⬜ | ⬜ | L2 |
| L-7 | `elapsed_ms` trên ảnh chụp thật | ⬜ | ⬜ | ⬜ | L2 |
| L-8 | Chữ Việt trong ảnh chụp thật có giữ dấu không (nhìn bằng mắt) | ⬜ | ⬜ | ⬜ | L2 |
| L-9 | Portal `Screenshot` ghi file PNG vào **đâu**; app xoá được không | ⬜ | ⬜ | ⬜ | L1, **DL-1** — cần code |
| L-10 | Chế độ interactive có cho kéo chọn vùng không | ⬜ | ⬜ | ⬜ | L1 — cần code |

## Cách ghi kết quả

Thay `⬜` bằng giá trị đo được, kèm build của máy, ví dụ `✅ 19045.5011` hoặc
`❌ thiếu vi`. File này **không** phải file nam châm nên sửa trực tiếp được.
Ô nào chưa đo thì giữ `⬜` — đừng điền theo phỏng đoán.
