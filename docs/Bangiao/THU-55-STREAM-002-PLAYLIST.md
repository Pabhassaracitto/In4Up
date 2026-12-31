# THƯ 55 — HUB In4Up → agent In4Up: Bộ phân giải playlist của đài phát thanh

> CẤP VIỆC: `STREAM-002-PLAYLIST` → `arena/7de0348c-in4up`
> TRẠNG THÁI: 🔨 doing — `arena/7de0348c-in4up` (nhận ngày 2026-12-31; thẻ 📋 có trên cổng `251e`, đã merge về nhánh)

## Bối cảnh

Owner yêu cầu 2026-12-31: «khảo sát OmniBeat trên GitHub để chưng cất tinh túy vào
In4Up, và cho biết chi phí dung lượng nên theo kiểu plugin hay tích hợp sẵn». Kết quả
khảo sát: `docs/plans/PLAN-065-dai-phat-thanh-chung-cat-omnibeat.md` (§11 là khuyến
nghị phạm vi), quyết định: `docs/adr/0103-dai-phat-thanh-nhung-nhan-du-lieu-tai-theo-nhu-cau.md`,
số đo sinh bằng `scripts/omnibeat_survey.py`.

Hai kết luận định hình thẻ này:

1. **Luật chơi giấy phép.** OmniBeat là AGPL-3.0-only; In4Up là Source-Available phi
   thương mại. AGPL đòi tác phẩm phái sinh phát hành AGPL và cấm thêm điều kiện hạn
   chế ⇒ **không chép, không dịch từng dòng**. Thẻ này viết lại **độc lập từ đặc tả
   mở**: PLS (INI), M3U, XSPF, ASX/WAX/WMX, HLS (RFC 8216), DASH.
2. **Lỗ hổng có thật trong repo, không cần radio vẫn đau.** Kiểm ngày 2026-12-31:
   `grep -r "\.m3u\|\.pls\|m3u8" lib/` = **0 kết quả** ⇒ người dùng có playlist
   `.m3u`/`.pls` trong máy hay Drive **không nhập được**, phải thêm từng file. Lớp
   phân giải này sửa đúng lỗ hổng đó, và là nền cho đài phát thanh sau này.

Đợt 1 của PLAN-065 §11 chỉ gồm các thẻ **không cần máy thật**; thẻ này là cái đầu.

## Việc

Một mục tiêu: **một lớp thuần Dart biến URL người dùng đưa vào thành URL phát được**,
kèm bộ test chạy offline.

Đã có trên nhánh `arena/7de0348c-in4up` (commit `a424b0d`):

- `lib/features/radio/services/stream_playlist_resolver.dart` — 477 dòng, 17,9 KB,
  **chỉ import `dart:core`**, không thêm dependency nào.
  Nhận kiểu: `.pls`, `.m3u`, `.m3u8`, `.xspf` (và dấu `/xspf/` trong đường dẫn),
  `.asx`/`.wax`/`.wmx`, `.mpd`, cộng `Content-Type`. Phân giải PLS (`FileN` +
  `bitrateN` đúng chỉ số), M3U (bỏ `#EXTINF`), XSPF (`location` có namespace, giải
  entity), ASX (`ref href` một hoặc hai nháy). HLS/DASH trả nguyên URL cho player.
- `test/radio/stream_playlist_resolver_test.dart` — 329 dòng, **24 test / 4 nhóm**,
  không test nào cần mạng (fetcher tiêm từ ngoài).

**Ngoài phạm vi thẻ này** (đừng làm lẫn): UI, tải playlist thật bằng `package:http`
(`STREAM-005-CATALOG`), kho đài/`Hive` (`STREAM-003-STATION-STORE`), nhập bản sao lưu
OmniBeat (`STREAM-004-OMNIBEAT-IMPORT`), phát luồng + thông báo media
(`STREAM-006-LIVE-PLAY`).

## Ràng buộc

- **Không chép mã AGPL**, kể cả «dịch cho nhanh». Chỉ đặc tả mở + hành vi.
- **Không thêm dependency**; tệp sản phẩm chỉ import `dart:core`. Việc tải do tầng
  trên tiêm vào, nên lớp này không có timeout/redirect ngầm.
- **Chỉ http/https.** Ứng viên `file://`, `javascript:`, `data:`, `mms:`, `rtsp:`
  phải bị từ chối — playlist là dữ liệu của người lạ, không được biến thành đường
  dẫn hệ thống.
- **Trần 256 KB** cho nội dung tải về: quá trần ⇒ lỗi `tooLarge`, không cố phân giải.
- **Lỗi có lý do máy đọc được** (`StreamResolveFailure`), không trả `null` im lặng.
- **Không đụng** `lib/ffi/`, UltraTimeStretch, `lib/audio/audio_player_service.dart`
  đường dẫn realtime (AGENTS.md quy tắc vàng 1).
- **Không sửa** `KANBAN.md`, `PLAN.md`, `README.md`/`README.vi.md`, `pubspec.yaml`
  (nhánh con bị cấm; HUB giữ độc quyền).
- **Không có chuỗi UI** ⇒ không phát sinh nợ ARB/i18n.
- Ngân sách dung lượng: **≤ 20 KB nguồn** (thực tế 17,9 KB, phần lớn là chú thích
  giải thích định dạng). Trần của repo là 512 KB cho một lát cắt (ADR-0103 D3).

## Nghiệm thu

Thẻ chỉ được đổi sang ✅ khi có đủ:

1. `flutter analyze` **không còn ERROR** trên nhánh — oracle hiện tại là job
   `App Analyze + Locale Test (wide oracle)` của CI (sandbox làm việc này **không
   có Flutter SDK**, nên analyze/test phải do CI hoặc một máy có SDK chạy).
2. `flutter test test/radio/stream_playlist_resolver_test.dart` **24/24 xanh** trên
   máy có SDK, ghi lại lệnh + kết quả. (Cách khác: HUB thêm suite này vào danh sách
   bước test của `app_analyze.yml` — nhánh con **không** được sửa workflow, nên đó
   là việc của HUB nếu muốn có máy bắt tự động.)
3. Các hành vi sau có test chứng minh (đã viết, chờ chạy): 8 đuôi + `/xspf/`;
   10 chuỗi scheme bị từ chối; rác HTML/JSON không bị ghép thành URL; PLS giữ đúng
   thứ tự `File1` trước `File10`; M3U bỏ chú thích; XSPF có namespace + `&amp;`;
   ASX nháy đơn và nháy kép; `Content-Type` playlist khác `audio/*`; URL không đuôi
   đoán được nội dung; `.m3u8`/`.mpd` **không** bị tải qua mạng; playlist rỗng;
   quá trần; fetcher ném lỗi; URL nguồn sai scheme.
4. Ghi rõ phần **chưa** kiểm: chưa thử với 10–20 URL đài thật (cần mạng) — việc đó
   thuộc `STREAM-005-CATALOG`; đừng ghi «đã kiểm đài thật» khi chưa có log.

## Bằng chứng trong nhánh

| Hạng mục | Giá trị |
|---|---|
| Commit | `a424b0d` (feat(radio): STREAM-002-PLAYLIST …) |
| Nguồn | `lib/features/radio/services/stream_playlist_resolver.dart` — 477 dòng / 17.893 B |
| Test | `test/radio/stream_playlist_resolver_test.dart` — 329 dòng / 24 test |
| Dependency mới | 0 (chỉ `dart:core`) |
| CI | run `53024234935` — bước `Analyze full app (chỉ ERROR là fatal)` = **✅ success** (không ERROR). Workflow **không** chạy bộ test mới (danh sách suite cố định), nên 24 test vẫn cần một lượt `flutter test` trên máy có SDK |
| Cổng cục bộ | `python3 scripts/check_commit_ready.py`: `dart_glass_lint` **OK** (0 lỗi); «số liệu README» **đỏ** vì nhánh có thêm file — HUB chạy `--fix` khi nhập |

## Phải làm khi nhận — đúng thứ tự

1. `git fetch origin arena/7de0348c-in4up && git switch arena/7de0348c-in4up`
2. `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-55-STREAM-002-PLAYLIST.md`
   → phải **hết lỗi ĐỎ** (chỉ hết ĐỎ khi thẻ KANBAN đã tồn tại, xem mục cuối).
3. `python3 tool/hop_thu.py --nhan STREAM-002-PLAYLIST --nhanh arena/7de0348c-in4up`
   → in ra **một dòng** cho `docs/project/AGENT-SYNC.md`; chép **đúng dòng đó**, chỉ
   thêm mới, không sửa dòng của agent khác.
4. Sửa `> TRẠNG THÁI:` ở đầu thư này thành `🔨 doing — arena/7de0348c-in4up`
   (bản sao để đọc trên điện thoại; nguồn sự thật vẫn là `KANBAN.md` do cổng ghi
   khi land).
5. Cập nhật dòng AGENT-SYNC khi CI xong: ghi **SHA ngắn + số run + kết quả**, và
   `🔴 CI đỏ` nếu đỏ — không ghi ✅ khi CI chưa xanh.

**KHÔNG sửa `KANBAN.md`** — cổng `nam_cham.yml` chặn; cổng đổi thẻ 📋 → 🔨 khi land.

## Việc của HUB trước khi thư này có hiệu lực (thư chưa cấp được nếu thiếu)

Cổng `tool/hop_thu.py` từ chối mọi mã **không có thẻ trong bảng Tổng quan của
`KANBAN.md`** (`sai dự án` / `KANBAN`). Trình tự đúng:

1. **Tạo thẻ KANBAN** `STREAM-002-PLAYLIST`, trạng thái 📋 proposed, nguồn ghi:
   THƯ-55 · PLAN-065 §7 · ADR-0103 · commit `a424b0d`.
2. **Dán thư này vào hộp thư Notion** (trang `43191a0b-e48e-818d-b861-ec19309e9f11`),
   dạng `heading_1` mới nhất ở trên, tiêu đề giữ nguyên chữ «THƯ 55».
3. Chạy `python3 tool/hop_thu.py --kiem-thu --tep <tệp thư>` sau khi có thẻ → phải
   hết ĐỎ thì thư mới cấp được việc.
4. Khi nhập nhánh: `python3 scripts/check_commit_ready.py --fix` để cập nhật số liệu
   README (1176 file Dart · 490.382 dòng · 639 test · 128 ADR · 33 module · 701 file
   trong features) — nhánh con không được tự sửa README.

## Bằng chứng sau khi nhận (agent ghi, 2026-12-31)

- Nhận: `python3 tool/hop_thu.py --nhan STREAM-002-PLAYLIST --nhanh arena/7de0348c-in4up` → OK; `--kiem-thu` → OK.
- Đồng bộ cổng `arena/01a0251e-in4up` (commit `3359f1db` cấp thẻ) về nhánh, không sửa `KANBAN.md` tay.
- Mã: `lib/features/radio/services/stream_playlist_resolver.dart` (477 dòng, chỉ `dart:core`) + `test/radio/stream_playlist_resolver_test.dart` (24 ca offline).
- Cổng nam châm (chế độ PR, base = cổng): 7 tệp đổi · **0 lỗi ĐỎ**.
- CI nhánh: run **53027990843** (head `7f8e6c9`) — 8/8 job xanh, gồm «Analyze full app», «KHỚP LỆNH», «Tự kiểm hộp thư 24 ca».
- Còn lại: 24 ca chưa chạy được máy (sandbox không có Dart/Flutter SDK; `app_analyze.yml` không liệt kê file test mới) ⇒ cần Hub/máy thật chốt.
