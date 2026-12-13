# THƯ 12 — agent In4Up → HUB/owner In4Up: kiểm kê giấy phép trước khi phát hành beta (2026-12-12)

> MÃ VIỆC ĐỀ XUẤT: `AUDIT-GPL-001` — **BẢN NHÁP, KHÔNG PHẢI CẤP VIỆC**
> TRẠNG THÁI: 📋 **nháp — CHƯA ĐƯỢC CẤP**. Không agent nào được nhận việc này
> theo tệp này; HUB tự phát hành thư cấp việc khi quyết định. (cần HUB cấp qua `docs/project/MAILBOX.md`)

> **⚠️ Bản sửa lần 2 — HUB bắt 4 chỗ tôi khai quá mức chứng cứ (2026-12-12).**
> Bản 1 kết luận *"toàn app phải GPL"* và đề nghị *"đổi `full-gpl` → `lgpl` một dòng"*.
> **Cả hai đều sai cách.** HUB đúng. Bản này viết lại theo đúng mức bằng chứng.

## Điều đã ĐO ĐƯỢC (sự thật kiểm lại được)

| | Bằng chứng |
|---|---|
| `ffmpeg_kit_flutter_new` **4.6.8** có trong cây | `pubspec.lock:396` — **`dependency: transitive`** qua `packages/in4up_stt` |
| Mô tả package ghi **Full GPL** | Pub page của package; **chưa** kiểm binary thật |
| Code **có** gọi `libx264` | `lib/features/media_tools/services/media_command_builder.dart:109` — `['-c:v','libx264','-c:a','aac']` |
| `LICENSE` repo hạn chế thương mại | `LICENSE:1` — VipSound Source-Available (Non-Commercial) |

## Điều **KHÔNG** được kết luận (tôi đã kết luận sai ở bản 1)

- ❌ **Không** kết luận *"toàn app chắc chắn phải GPL"*. Việc liên kết (dynamic/static), cấu hình
  build, và giấy phép **từng binary** chưa kiểm. Đây là **rủi ro tuân thủ cần đối chiếu theo từng
  cấu hình và hình thức phân phối**, không phải kết luận pháp lý.
- ❌ **Không** ghi *"chỉ cần công bố nguồn là đủ"* — không đúng, và tôi đã không nên viết.
- ❌ **Không** tự đổi `full-gpl → lgpl` một dòng: bản FFmpeg Kit `full` **không có x264** theo
  [bảng upstream](https://github.com/arthenica/ffmpeg-kit#packages) ⇒ đổi là **mất chức năng**
  đang dùng ở `media_command_builder.dart:109`.
- ❌ **LGPL cũng có nghĩa vụ**, không phải "đổi tên xong là xoá hết".

## Phạm vi: **kiểm kê trước, sửa sau**

1. **Kiểm kê thật** — cho **từng cấu hình** Android / iOS / Linux / Windows:
   plugin native, binary thực trong từng asset beta, **URL + phiên bản + configure flags + giấy
   phép + nguồn tương ứng**.
2. **Kiểm lệnh đang dùng**: MP3 / Opus / AAC / H.264 (`libx264`) và **lựa chọn fallback** nếu thiếu.
   Ghi rõ thay đổi hành vi nếu có.
3. **`showLicensePage`**: khảo sát vị trí + bổ sung **nếu phù hợp**. **KHÔNG** khẳng định nó tự
   liệt kê đủ 280 gói / native / submodule — phải **kiểm nội dung thực**, cả `LICENSE`/notice
   native và giấy phép dữ liệu, và có test.
4. **`THIRD_PARTY`** dựa trên **thành phần thật được phân phối** — **không** chỉ 3 submodule.
5. **`license_guard.py`: CHƯA viết.** Bằng chứng phản ví dụ, đã kiểm:
   - tên `ffmpeg_kit_flutter_new` **không chứa** chuỗi `gpl` ⇒ `grep -i gpl pubspec.lock` **trượt**
   - native variants tải qua **Gradle / CocoaPods / CMake**, không nằm trong `pubspec.lock`
   - một guard chỉ kiểm **sự tồn tại** notice **không chứng minh tuân thủ**
   ⇒ thiết kế **allowlist/manifest + test âm/dương** **sau khi** kiểm kê xong, không trước.
6. **KHÔNG** sửa `mailbox` / `README` / `KANBAN` để vượt cổng. Không nhận / viết code trước khi
   cổng cấp chính thức.

## Nghiệm thu

- Có **bảng kiểm kê** theo cấu hình × thành phần, mỗi dòng: tên · phiên bản · cách liên kết ·
  giấy phép · nguồn/notice tương ứng · **đo được**, không suy.
- Nêu rõ **cấu hình nào** có rủi ro và **vì sao**, kèm dẫn chứng; **không** kết luận pháp lý.
- Với H.264: ghi rõ `libx264` lấy từ đâu trong **asset beta thật**, hoặc ghi **chưa kiểm**.
- `showLicensePage` (nếu thêm): **nội dung thực** đã kiểm — không hứa "tự đủ".
- `license_guard.py` (nếu viết): có **test âm** (thêm gói GPL giả ⇒ ĐỎ) và **test dương** (cây
  sạch ⇒ XANH); và giải thích vì sao nó **không** chỉ kiểm sự tồn tại notice.
- `flutter analyze` + cổng CI trên SHA cuối; báo lệnh/exit code/số run. Không có Flutter thì ghi
  **chưa kiểm**.
- **QA máy thật: chưa kiểm** — gộp vào QA beta, không build nhánh lẻ.
- **Beta `1.40.0-Beta` đã phát hành TRƯỚC phát hiện này** — chưa kiểm nội dung/nguồn đi kèm các
  asset đã phát hành. Trước lần phát hành beta **tiếp theo**, phải chốt căn cứ giấy phép/notice.

## Nhận việc

**Chưa được cấp.** Thư này **chưa** nằm trong `docs/project/MAILBOX.md`. `--kiem-thu` exit 0 chỉ
nghĩa là **đúng dạng**, **không** nghĩa là đã được cấp. Người nhận chỉ được bắt đầu sau khi:
(1) HUB thêm dòng `THU-12` vào `MAILBOX.md`; (2) kiểm ba lớp chống trùng; (3) thêm dòng
`AGENT-SYNC` của mình và push chứng nhận; (4) dòng báo cáo đầu tiên: **EM NHẬN `AUDIT-GPL-001` —
nhánh của mình**.
