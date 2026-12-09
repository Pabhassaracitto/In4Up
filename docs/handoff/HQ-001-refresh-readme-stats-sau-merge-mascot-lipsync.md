# HQ-001 — chạy lại README stats & rà 2 job nền khi hợp MASCOT-LIPSYNC-001

- **Từ (nhánh):** `arena/ec1978f1-in4up` (MASCOT-LIPSYNC-001, ADR-0100)
- **Đến (nhánh):** `arena/01a0251e-in4up` (cổng tích hợp `251e`)
- **Cần gì:** (1) sau khi merge PR của nhánh này vào cổng, chạy lại
  `python3 tool/refresh_readme_stats.py` rồi commit `README.md` / `README.vi.md` /
  `KANBAN` theo quy ước cổng (`NGHIEM-THU-2026-12-09-ba-nhanh.md` §3); (2) xác nhận
  trên run hậu-merge hai job nền đã được cổng vá thật và nhánh này đã kế thừa qua
  merge cổng `bbfe36f` (`caf1d5b`): `ASR routing (IMPORT-MODELS-001)` — vá tại
  `3a31007` / `3d67881` / `122ec52`, và `vocabulary-form-regressions`
  (`vocab_quick_save_forms_test` dòng 22: `ListView` lướt ngoài viewport) — vá tại `a748101`.
- **Vì sao chặn:** không tự sửa `README*`/`KANBAN` từ nhánh con để tránh xung đột
  quyền sở hữu với cổng; số liệu chỉ đúng tuyệt đối **sau** khi hợp các nhánh. Nhánh
  con cũng không được tự gán `✅` khi CI cổng còn đỏ (`AGENT-SYNC`).
- **Đề xuất:**
  - Số đo read-only tại `caf1d5b` (sau merge cổng `bbfe36f`) (`refresh_readme_stats.py --check`):
    version `1.38.0+43` · arb `26` · `app_en` `656` · lib **`1121`** file /
    **`472,919`** dòng · test **`571`** file · features `31` · ADR **`125`** ·
    plans `61` · native `7822` · workflows `18` · KANBAN `309`
    (`proposed:30, done:155, doing:119, blocked:5`). Các mục README đang lệch:
    `**1121**`, `**472,919**` (`472.919` ở VI), `**571**`, `**125**`, `**665 files**` / `**665 file**`
    (`**665 file**`). **Đo lại sau merge**, không chép cứng số này nếu cổng thay đổi.
  - Với `vocab_quick_save_forms_test` & `IMPORT-MODELS-001`: cổng đã chẩn đoán và
    vá thật (`a748101`, `3a31007`, `3d67881`, `122ec52`); chỉ cần đối chiếu kết quả
    xanh trên run hậu-merge của PR #339, không cần nhánh lipsync sửa chéo.
  - Phương án mặc định nếu không có phản hồi trong 2 lượt: nhánh này vẫn mở PR vào
    cổng kèm bảng số đo trên + mục đỏ nền trong PR body và
    `docs/project/card_updates/MASCOT-LIPSYNC-001-gemini-audit-2026-12-09.md`;
    cổng tự chạy `refresh_readme_stats.py` lúc hợp theo §3 nghiệm thu 3 nhánh.
- **Hạn:** trước khi cổng `251e` chốt gộp vào `main` / đợt nghiệm thu 2026-12-09
- **Trạng thái:** ⏳ mở
