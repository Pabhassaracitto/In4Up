# THƯ 9 — owner → agent: XLAT-SCR-WIN-001 W0 (2026-12-10)

> CẤP VIỆC: `XLAT-SCR-WIN-001`
> TRẠNG THÁI: 🔨 doing — `arena/338cf06a-in4up`

## Việc

Làm **W0** của `XLAT-SCR-WIN-001` — dịch màn hình toàn hệ thống trên Windows
(PLAN-037, `docs/plans/windows_screen_translate_plan.md` mục 4). W0 là
**spike + ADR**, phần kế hoạch ghi rõ là *chặn trước code*. Ba đầu ra:

1. **Bản thảo ADR bổ sung cho ADR-0011** đề xuất sáu quyết định: backend capture (kèm luật
   fallback), backend OCR, Windows tối thiểu, DPI + virtual desktop, cách loại
   overlay của app khỏi ảnh chụp, đóng gói dependency; và hợp đồng method + dữ
   liệu của kênh `in4up/screentranslate` cho Windows.
2. **Bộ spike chạy trên Windows thật**: script không cần build + bảng kết quả
   phải điền, để owner (hoặc agent có máy Windows) đo đúng những điều ADR đang
   giả định.
3. **Danh sách quyết định owner phải chốt** trước khi W1 bắt đầu.

## Ràng buộc đo được — không phải cảm tính

- Sandbox của agent **không có Windows và không có Flutter SDK**. Mọi khẳng định
  về API Windows trong ADR phải mang nhãn `đã đo` (kèm bản Windows + build) hoặc
  `chưa đo`. Không có khẳng định nào được để trần.
- ADR giữ trạng thái **ĐỀ XUẤT** cho tới khi bảng spike có số đo từ **cả**
  Windows 10 và Windows 11 thật. Agent không tự đổi sang "đã chốt".
- Capture chỉ qua `Windows.Graphics.Capture`. WGC bị từ chối hoặc không có ⇒
  trả lỗi capability; **không** rơi âm thầm sang `BitBlt` hay Desktop
  Duplication.
- Privacy giữ nguyên như kế hoạch mục 1 và 3.4: mỗi frame là một thao tác của
  người dùng, không vòng lặp, không ghi frame ra đĩa hay log, không gửi ảnh ra
  mạng, không lách nội dung được bảo vệ.
- Lane Android không đổi: không sửa `android/**`, không đổi tên khoá/method đang
  có của `ScreenTranslateProtocol`.
- Đúng **một** nơi đổi hệ toạ độ (kế hoạch mục 3.1 và 3.3). ADR phải nêu nơi đó.

## Nghiệm thu — cái gì phải CÓ thì W0 mới được coi là xong

- [ ] **Bản thảo** ADR ở `docs/plans/windows_screen_translate_w0_adr_draft.md` có
      đủ sáu quyết định + luật fallback + hợp đồng kênh; mỗi khẳng định về API có
      nhãn `đã đo` / `chưa đo`. Bản thảo chỉ vào `docs/adr/` khi owner chốt, do
      cổng chép (xem Lịch sử dòng 3)
- [ ] Script spike trong `scripts/qa/` + hướng dẫn chạy không quá 5 bước, không
      cần cài Visual Studio hay Flutter
- [ ] Bảng kết quả spike có chỗ điền cho Windows 10 và Windows 11, gồm ca
      "không chụp được" (cửa sổ được bảo vệ, cửa sổ quyền cao, secure desktop)
- [ ] Danh sách quyết định owner phải chốt, mỗi mục có phương án mặc định
- [ ] Cổng cục bộ xanh: `python3 tool/ma_viec_guard.py --check`,
      `python3 tool/hop_thu.py --kiem-thu --tep` thư này,
      `python3 scripts/check_commit_ready.py`
- [ ] **`chưa kiểm`** — số đo trên Windows 10/11 thật và việc owner chốt các
      quyết định: phải do người có máy Windows làm, agent không tự điền

W0 xong **không** làm thẻ `XLAT-SCR-WIN-001` thành ✅. Thẻ chỉ ✅ khi đủ 7 tiêu
chí ở kế hoạch mục 5, đo trên máy Windows thật.

## ⚠️ ĐIỀU CẤM

- **KHÔNG viết code capture / overlay / OCR Windows** (W1–W4) trong thư này.
  W0 chặn code; W1 là thư riêng sau khi ADR được chốt.
- **KHÔNG sửa** `pubspec.yaml`, `.github/workflows/*`, `tool/*.py`,
  `docs/project/KANBAN.md` — file nam châm, cổng `nam_cham.yml` chặn.
- **KHÔNG ghi "done" / ✅** từ tài liệu hay test thuần.
- **KHÔNG gọi `OcrService` ML Kit trên Windows** và không giả vờ nó chạy được.
- **KHÔNG đụng** `lib/ffi/` và UltraTimeStretch (luật vàng trong `AGENTS.md`).

## Phải làm khi nhận — theo đúng thứ tự

1. `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-9-XLAT-SCR-WIN-001-2026-12-10.md`
   → phải hết lỗi ĐỎ.
2. `python3 tool/hop_thu.py --nhan XLAT-SCR-WIN-001 --nhanh arena/338cf06a-in4up`
   → in ra dòng `AGENT-SYNC.md` cần chép. **Chép được dòng đó vào AGENT-SYNC = đã nhận.**
3. Commit đầu tiên có tiền tố `XLAT-SCR-WIN-001`.
4. Làm xong → `python3 tool/hang_doi.py` để đòi việc kế (tính liên tục).

---

## Lịch sử

- 2026-12-10 | tạo | owner qua chat: *"I4 XLAT-SCR-WIN-001 hãy xem hòm thư hay
  agent_sync để nhận việc XLAT-SCR-WIN-001"*. Lúc đó **chưa có thư nào** cấp mã
  này: `python3 tool/hop_thu.py --xem XLAT-SCR-WIN-001` thoát mã 1 trên hub
  `arena/01a0251e-in4up` @ `98d55dd`, hòm thư Notion không có thư, AGENT-SYNC
  không có dòng. Agent `arena/338cf06a-in4up` **tự cấp thư** theo luật owner đã
  đồng ý 2026-12-10 (*"tôi đồng ý có thể chỉ định mã hoặc không cần"*, tiền lệ
  `THU-7-READ-GRAM-001-P2-2026-12-10.md`). Phạm vi tự giới hạn ở W0 vì kế hoạch
  ghi W0 chặn code và sandbox không có máy Windows.
- 2026-12-10 | lưu ý | thư này nằm trên nhánh `arena/338cf06a-in4up`, **chưa có
  trên hub** ⇒ `--xem` trên hub vẫn báo "chưa cấp" cho tới khi nhánh được land.
  Agent con không được ghi thẳng lên hub.
- 2026-12-10 | sửa nghiệm thu | dòng nghiệm thu đầu ban đầu ghi "ADR mới trong
  `docs/adr/`". Đổi thành **bản thảo ở `docs/plans/`** vì hai cổng đo được:
  `tool/refresh_readme_stats.py` đếm `docs/adr/[0-9]*.md` (125) so với README ⇒
  thêm ADR làm `docs_stats_guard` đỏ mà README là file nam châm; và `docs/adr/*`
  là loại chỉ-thêm ⇒ land rồi không sửa được bản thảo khi có số đo. Không nới
  cổng nào; cổng chép vào `docs/adr/` khi owner chốt.
- 2026-12-10 | owner chốt | qua chat: *"Có mở pr vì đây là ngoại lệ được owner
  cho phép, d1 tới d4 đều theo mặc định, còn text sinh ra kia thì tôi chưa tiện,
  khi nào làm tôi gửi, nếu bạn làm được thì hãy làm cho linux luôn thay vì chỉ
  win"*. Hệ quả: (1) mở PR vào hub; (2) D-1…D-4 = phương án mặc định trong bản
  thảo ADR; (3) số đo Windows đến sau, không chờ; (4) **mở rộng phạm vi W0 sang
  Linux**.
- 2026-12-10 | mở rộng phạm vi | W0 thêm lane Linux, cùng luật với phần Windows
  (chỉ spike + bản thảo ADR, không code W1+). Thêm vào nghiệm thu: mục "Lane
  Linux" trong bản thảo ADR; `scripts/qa/screen_translate_tesseract_spike.py`
  (đã chạy, có số đo); `scripts/qa/screen_translate_linux_spike.sh` (chưa chạy
  trên desktop thật); bảng T và L trong file spike. Ràng buộc "chỉ
  `Windows.Graphics.Capture`" đọc cho Linux là "chỉ `xdg-desktop-portal`, không
  `XGetImage`". Linux **chưa có thẻ KANBAN** — agent con không được sửa KANBAN,
  nên phần Linux đi nhờ mã `XLAT-SCR-WIN-001` cho tới khi cổng tạo thẻ (DL-3).
