# AUDIT-1.36.1 — Bản đồ triage 33 mục (5 nhóm) → cái gì đã lấy, cái gì chưa

> Mục đích: mỗi vòng owner gửi audit mới, thay vì phân tích lại từ đầu, đối
> chiếu với bảng này. Cột "Đã có trong `main`" = đã chứng minh chạy (tag +
> build 4 nền tảng 🟢). Cột "Card" = nơi theo dõi phần còn lại.
>
> Mốc hiện tại: `main` = nội dung tag **1.36.1** (`d503f640`, build
> `47526239262` **5/5 🟢**) + 3 commit docs. Không lấy tip 251e.

## Quy tắc "hoàn thiện, ổn" (dùng lại mỗi vòng)

Một mục audit chỉ được mang về `main` khi **cả 5 điều** đúng:

1. Code nằm trong **tag có release thật** (không phải nhánh agent).
2. Build `build_final_complete` của **chính tag đó** xanh đủ 4 nền tảng.
3. `Analyze + Locale` trên **đúng cây được tag** xanh (không phải commit khác).
4. Card KANBAN không còn ở `doing` kèm ghi chú "chờ review/nghiệm thu máy"
   **và** không có PR mở đang sửa chính phần đó.
5. Cây `main` sau khi sync **không mất file nào** (kiểm bằng `comm -23`).

Mục nào trượt bất kỳ điều nào → để nguyên trên 251e, chờ vòng sau.

## Nhóm 1 — Agent Runtime / binary native / media engine

| Mục audit | Trạng thái thật (đo trên cây 1.36.1) | Card | Đã có trong `main`? |
|---|---|---|---|
| Whisper `whisper-cli.exe` thiếu DLL / `0xC0000135` (Windows) | Có `whisper_runtime_bootstrap.dart` + `whisper_runtime_installer.dart` + `whisper_runtime_card.dart` (tự cài bộ chạy, chẩn đoán thiếu DLL) — nhưng card vẫn `doing`, **chưa nghiệm thu máy Windows** | `WHISPER-CLI-WIN-001` | ❌ (code có, nhưng tiêu chí 4 trượt) |
| Live Cabin: chế độ hệ thống chọn sai ngôn ngữ nguồn (Windows) | Sửa nằm ở **PR #281** (Cabin ML Kit + TTS), vẫn **mở**, chưa vào 251e | — (PR #281) | ❌ |
| Link model Zipformer | `lib/features/cabin/services/stts_cabin_service.dart` có catalog; link/hosting chưa có bằng chứng build | — | ❌ |
| Model Gemma + kiểm RAM trước khi tải | Có `mascot_model_gate.dart`, `ocr_precheck.dart`, `ai_model_options_sheet.dart` (đọc RAM) — chưa có bằng chứng chạy máy | `AI-NATIVE-WIN-001` | ❌ |
| Link tải yt-dlp trên Windows | `yt_dlp_sidecar.dart`, `yt_downloader.dart`, `yt_service.dart` — chưa có bằng chứng tải thành công trên Windows | — | ❌ |

## Nhóm 2 — UI/UX

| Mục audit | Trạng thái thật | Card | Đã có trong `main`? |
|---|---|---|---|
| Mini player bị cắt ở tab dọc | `lib/screens/listen_mode/widgets/mini_player.dart` + `main_shell.dart` đã có rail dọc **cạnh** nội dung (fix 1.36.1); mini player chưa có test cắt | `WIN-SHELL-001` (done) | ⚠️ một phần (rail đã sửa, mini player chưa) |
| Font serif mặc định | 6 file có `serif`; chưa có quyết định thiết kế trong ADR | — | ❌ |
| Chế độ gương (mirror) bật mặc định | Không tìm thấy `mirrorMode`/`mirror_mode` trong `lib/` | — | ❌ |
| Bong bóng nổi: kéo xuống để đóng | Có `onVerticalDrag`/dismiss ở 2 file; chưa có test hành vi | `CABIN-BUBBLE-001` (`doing`) | ❌ |
| Tương phản chữ ở tab Hiểu | `tool/design_lint.py` đã chặn tái phát (0 lỗi import/const/vùng chết) + `Design guard` chạy trong CI | `DESIGN-TOKENS-001` | ✅ cổng CI có; số chỗ còn nợ: 90 mục dưới baseline |
| Tương phản ở shell tuỳ chọn Sara | Như trên (cùng cổng) | `DESIGN-TOKENS-001` | ✅ cổng CI có |
| Khám phá công cụ "tia chớp" | 2 file có `lightning`; không có card | — | ❌ |
| Nút kéo-thả sắp xếp lẫn với công tắc | 3 file dùng `ReorderableDragStartListener`; không có card | — | ❌ |

## Nhóm 3 — Đọc / Tipiṭaka

| Mục audit | Trạng thái thật | Card | Đã có trong `main`? |
|---|---|---|---|
| Karaoke nhấp nháy từng từ | 67 file liên quan karaoke; `KARAOKE-001` vẫn `doing` (chờ CI PR + nghiệm thu máy) | `KARAOKE-001` | ❌ |
| Chọn từ thông minh: cắt dấu câu + popup sửa được | 5 file `WordSelect`; không có card riêng | — | ❌ |
| Chọn nhiều từ | Chưa có mã tương ứng | — | ❌ |

## Nhóm 4 — Đa nền tảng

| Mục audit | Trạng thái thật | Card | Đã có trong `main`? |
|---|---|---|---|
| Bong bóng dịch màn hình trên desktop | `XLAT-SCR-003` `doing` (chờ logcat + máy thật), `XLAT-SCR-WIN-001` `proposed` (chưa có code/build) | `XLAT-SCR-003`, `XLAT-SCR-WIN-001` | ❌ |
| Widget + phím tắt | `home_widget` có 15 file; chưa có card/ghi chú nghiệm thu | — | ❌ |
| Hướng dẫn Quick Settings (One UI / Tab S9 FE) | 5 file `QuickSettings`; chưa có card tài liệu hướng dẫn | — | ❌ |

## Nhóm 5 — Sản phẩm / repo

| Mục audit | Trạng thái thật | Card | Đã có trong `main`? |
|---|---|---|---|
| VieNeu-TTS: tải theo nhu cầu vs đóng gói sẵn | `TTS-VIENEU-SHIP-001` `doing` — build NDK arm64 🟢 nhưng **từ điển SEA-G2P + nghiệm thu máy** chưa xong | `TTS-VIENEU-SHIP-001` | ❌ |
| Thông điệp "bản build có kèm VieNeu?" | Chưa có chuỗi i18n tương ứng | — | ❌ |
| Màu xanh sót lại sau khi đồng bộ bảng màu Sara | `design_lint.py` báo **0** lỗi "vùng chết 188–206° (xanh lạc quẻ)" | `DESIGN-TOKENS-001` | ✅ |
| Audit nhánh "talking mascot" | 31 file `lipsync`; nhánh mascot chưa được audit thành card | — | ❌ |
| Main = snapshot cũ (gốc của mọi lệch) | Đã content-sync 3 vòng, `main` = 1.36.1 | `MAIN-RESTORE-001` | ✅ |

## Tổng kết vòng 3

- **Lấy về (đã có trong `main`)**: rail dọc 5 tab trên desktop (`WIN-SHELL-001`),
  cổng màu/font tự động trong CI (`Design guard`), toàn bộ nội dung tag 1.36.1
  (Sara live PDF, VieNeu đọc theo câu, TPI-LEARN-002 F8, vocab nâng cao,
  XLAT-SCR-005 S1+S3+S4, CURATED-001, WEB-AUTH-HANDOFF-001, ADR-0088).
- **Không lấy**: 20+ mục còn `doing`/`proposed` — code có thể đã có trên 251e
  nhưng **chưa nghiệm thu máy** hoặc **chưa vào tag nào**, đúng các tiêu chí
  1–4 ở trên.
- **Cần owner xác nhận**: ánh xạ từng số thứ tự #1–#33 ↔ card KANBAN cho các
  mục hiện **chưa có card** (Zipformer link, Gemma/RAM, yt-dlp Windows, serif
  mặc định, mirror mặc định, tia chớp công cụ, kéo-thả sắp xếp, chọn nhiều từ,
  widget/phím tắt, Quick Settings, "có kèm VieNeu?", audit mascot). Có ánh xạ
  thì vòng sau chỉ cần đối chiếu trạng thái, không phải suy lại từ mã nguồn.
