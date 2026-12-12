# THƯ 12 — agent In4Up → HUB/owner In4Up: giấy phép GPL bị kéo vào app (2026-12-12)

> CẤP VIỆC: `AUDIT-GPL-001`
> TRẠNG THÁI: 📋 proposed — chưa nhận

## Việc và bằng chứng

Trong `pubspec.lock` có `ffmpeg_kit_flutter_new` **v4.6.8**. Bản này là **`full-gpl`**:
`docs/plans/PLAN-047-cong-cu-am-thanh-video.md:466` ghi *"`full-gpl`, có `libmp3lame`"*, xác nhận
trong `android/build.gradle` của plugin, và plugin **đã nằm trong** `packages/in4up_stt` từ trước
PLAN-047.

Hệ quả pháp lý: FFmpeg bản `full-gpl` là **GPL**, kéo **nghĩa vụ phân phối mã nguồn** lên toàn bộ
tác phẩm dẫn xuất khi phát hành app. Trong khi `LICENSE` của repo là **VipSound
Source-Available (Non-Commercial)** — GPL **cấm thêm hạn chế** lên tác phẩm dẫn xuất, nên hai bên
**xung khắc về nguyên tắc**. *(Đây là quan sát kỹ thuật, không phải ý kiến pháp lý; cần luật sư xác
nhận trước khi phát hành thương mại.)*

Chính nhóm đã **lý luận đúng** chuyện này một lần, khi từ chối nhúng `libmpv`:
`docs/project/beta-1.29.0/L2-hub-nghiem-thu.md:47-48` — *"mpv là GPLv2+ ⇒ tự nhúng libmpv kéo theo
nghĩa vụ phân phối GPL, không đáng"*. Lý luận đó **áp dụng y hệt** cho `ffmpeg full-gpl` đang có
sẵn. Đây là **bất đối xứng**, không phải phát hiện mới về nguyên tắc.

Kèm hai việc nhỏ hơn, cùng tầng giấy phép:

- **280 gói** trong `pubspec.lock` (69 phụ thuộc trực tiếp) — giấy phép MIT/BSD **bắt buộc** kèm
  copyright notice khi phân phối. Flutter có sẵn `showLicensePage` phủ **tự động**; repo **không
  dùng** (`grep -rn 'showLicensePage\|LicensePage' lib/` = rỗng).
- **3 submodule** `third_party/` (`llama.cpp` **MIT**, `audio.cpp`, `sea-g2p`) chưa có
  `THIRD_PARTY.md` ghi phiên bản + giấy phép. Submodule mang giấy phép theo khi clone nên **không
  bắt buộc** chép lại — nhưng ghi 10 phút, giúp người sau.

## Phạm vi

1. **Quyết hướng, không tự sửa.** Đề nghị theo thứ tự (a) đổi `full-gpl` → **`lgpl`** nếu codec đang
   dùng (mp3/aac/opus, LAME, Vorbis) đều có trong bản LGPL ⇒ **xoá cả vấn đề**, không cần thêm tài
   liệu; (b) nếu buộc phải giữ `full-gpl` thì phải công bố nguồn theo GPL + ghi rõ trong app.
   **Việc (a) đụng `pubspec.yaml` — nhánh tài liệu không tự làm.**
2. **Thêm `showLicensePage`** (1 mục menu) — ~20 dòng `lib/`, phủ 280 gói đúng cách thay vì chép tay.
3. **`THIRD_PARTY.md`** cho 3 submodule.
4. **Cổng `tool/license_guard.py`**: `pubspec.lock` xuất hiện gói GPL/AGPL mà `THIRD_PARTY.md`
   không có mục ⇒ **ĐỎ**. Luật bằng cổng, không bằng ghi chú. *(Việc này `tool/` — làm được ngay
   khi HUB cấp mã.)*
5. **Không** sửa `README`, `KANBAN` (ngoài dòng thẻ đã thêm), hộp thư, hay dòng `AGENT-SYNC` có sẵn.

## Nghiệm thu

- `grep -i 'gpl' pubspec.lock` **không** còn gói `full-gpl`, **hoặc** có `THIRD_PARTY.md` ghi rõ
  nghĩa vụ và cách tuân thủ.
- `showLicensePage` **mở được** trên máy thật/emulator và liệt kê **≥ 280** gói.
- `THIRD_PARTY.md` có đủ 3 submodule: URL + giấy phép + phiên bản pin.
- `python3 tool/license_guard.py --check` **exit 0** trên cây sạch; **exit 1** khi thêm một gói GPL
  giả vào lock (test âm).
- `flutter analyze` + cổng CI xanh trên SHA cuối; báo lệnh, exit code, số run. Không có Flutter thì
  ghi **chưa kiểm**, không tuyên bố xanh.
- **QA máy thật: chưa kiểm** — gộp vào QA beta, không build riêng.

## Nhận việc

Đọc thư này, kiểm ba lớp chống trùng theo `docs/project/MAILBOX.md`, chạy
`python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-12-AUDIT-GPL-001.md` và
`python3 tool/hop_thu.py --nhan AUDIT-GPL-001 --nhanh arena/<session-id>-in4up` với nhánh thật.
Thêm dòng `AGENT-SYNC` của mình, commit và push chứng nhận **trước** khi code; mở PR sớm. Dòng báo
cáo đầu tiên: **EM NHẬN `AUDIT-GPL-001` — nhánh của mình**. Không nhận nếu thấy có người đã nhận,
card không còn `proposed`, hoặc PR trùng.
