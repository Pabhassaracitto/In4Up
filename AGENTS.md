# AGENTS.md — Chỉ mục cho AI agent làm việc trong repo này

> File này để agent (Arena/Claude Code/Cursor/...) định hướng nhanh.
> Người đọc mới: bắt đầu từ đây, đừng dò code mù.

## Skills (tải trước khi làm việc liên quan)

- **`docs/skills/aesthetic-consolidation/SKILL.md`** — bắt buộc đọc trước khi
  THÊM hoặc GỘP thành phần giao diện: tối giản nhưng mạnh mẽ, mỗi thay đổi phải
  trả lời "bỏ cái gì đi", vùng chạm ≥48 dp, một màn hình một màu nhấn.
- **`docs/skills/multi-agent-gate-protocol/SKILL.md`** — **bắt buộc đọc nếu bạn là cổng**
  hoặc nếu có >1 agent cùng làm repo này: mã việc, cổng giữ file nóng, xưng danh,
  6 phép kiểm máy, nghiệm thu = hấp thụ thật, dọn nhánh theo tiêu chí.
- **`docs/skills/ci-red-debugging/SKILL.md`** — bắt buộc đọc khi CI GitHub Actions đỏ
  mà không tải được log (`gh run view --log` EOF) hoặc không có Flutter SDK local.
  Kèm script 1-lệnh `scripts/ci_check.sh` trong cùng folder.
- **`docs/skills/design-tokens/AGENT-BRIEF.md`** — **đọc TRƯỚC** nếu bạn sắp
  sửa một mã màu, `Color`, `TextStyle` hay theme. 2 phút, gồm 3 câu hỏi phải trả
  lời được, bảng "cấm tuyệt đối", và **sáu dạng `const` giết build**.
- **`docs/skills/design-tokens/SKILL.md`** — bắt buộc đọc trước khi đổi MÀU,
  CHỮ, KHOẢNG CÁCH hoặc BỐ CỤC. Nối hai skill nền (`ui-ux-pro-max` —
  `docs/skills/ui-ux-pro-max/`, và `frontend-design` — `docs/skills/frontend-design/`)
  với bộ token thật `lib/core/theme/design_tokens.dart`.

  **Phòng vệ ba tầng cho bảng màu** (GLASS-TAB-003):
  1. `.github/workflows/design_guard.yml` — chạy tự động mọi PR đụng `lib/**`.
     Job `guard`: design_lint + bảng tab + preview + README stats (2 giây, không
     cần Flutter). Job `flutter-theme-tests`: chạy thật 3 bộ test hoà sắc.
  2. `test/theme/tab_harmony_no_shout_test.dart` — khoá bốn cơ chế trỗi **bằng số**.
  3. Tài liệu: `AGENT-BRIEF.md` (ngắn) + `SKILL.md` quy tắc #7/#8 (đầy đủ).

  Chạy tay: `python3 scripts/check_commit_ready.py` gộp cả bốn cổng.
  Luật quan trọng nhất: **skill là kho tra cứu, không phải mệnh lệnh** —
  `design_system.py` sinh palette landing-page khác nhau mỗi lần chạy, không dùng
  làm màu app.
- **`docs/skills/i18n-localization/SKILL.md`** — bắt buộc đọc khi thêm hoặc sửa UI,
  đặc biệt các chức năng mới. Phải kiểm tra chrome, ARB parity và đủ bản dịch
  `hi`/`zh`/`zh_TW`/`si` trước khi coi task hoàn tất.

## Tài liệu kiến trúc (không code mù — đọc trước khi đổi kiến trúc)

- **`docs/strategy/NOBEL-G-FORMULA.md` + `docs/adr/0101-nobel-g-formula-eta-va-in4up-pipeline.md`**
  — **BỘ NÃO PHÁT TRIỂN**: công thức `g = η × λ × n × ln(γ)`. Trước khi thêm tính năng,
  đổi cách hiển thị, hay đổi điều hướng, phải trả lời được: **"cái này đổi trạng thái
  hiểu biết, hay chỉ tạo nhiệt?"** Ba khái niệm khoá: *gôn* (học phải đổi trạng thái —
  bất biến) · *đường đi* (mode/UI/kỹ thuật — khả biến) · *điện trở* (hao phí thành nhiệt).
  Bản trực quan 15 slide: `docs/visual/nobel-g/`. **Bản mẫu bấm thử** (3 pha vs 5 tab):
  `docs/visual/prototype/index.html` — D7 (cấp bậc cửa vào → mode → nguồn) và D8 (8 chánh đạo:
  3 khâu có cửa, 4 nền không cửa). **Bản mẫu 3 tab sau tái điều phối**:
  `docs/visual/prototype/tabs/index.html` — quãng nhớ vẽ bằng gạch chân trên chữ Đọc; che chữ
  ở Nghe; Hiểu = 4 câu hỏi + AI là *action* không phải tab con (§15 + §20).
  **Shell 4 tab + cửa ⚙**: `docs/visual/prototype/shell/index.html` — Home đã bỏ (4 công cụ của nó
  gom vào một cửa); 3 pha là **nhãn**, không phải thanh thứ hai (D19).
  Thẻ mở: `NOBEL-ETA-001` · `NOBEL-RES-001` · `NOBEL-UI-001` · `NOBEL-READ-001` · `NOBEL-TABS-001`. **Lưu ý:** gộp *điều hướng* ≠ gộp *điểm* — quy tắc vàng #2 vẫn nguyên.
- `docs/HANDOFF_MVA_v2.md` — hợp đồng bàn giao MATRIX KNOWLEDGE MVA (schema mục 2,
  isolate boundary mục 4, 8 task, 8 acceptance test).
- `docs/adr/0028-dictionary-preserve-source-and-detail.md` — Dictionary: nguồn MDX/MDD, SQLite, nội dung theo bộ, giới hạn và bước tiếp theo.
- `docs/adr/` — mọi quyết định kiến trúc sau bàn giao đi qua ADR tại đây
  (xem 0001: chuẩn hóa SM-2 về một hàm duy nhất + postmortem; 0027: chấm
  điểm flashcard khi chưa lật thẻ — một cổng `RatingGate` cho nút + vuốt).

## Cấu trúc tài liệu — đọc bản đồ trước khi tìm

- **`docs/tai-lieu/BAN-DO.md`** — **BẢN ĐỒ**: ba câu (*xong chưa* · *vì sao* · *làm gì tiếp*),
  ba loại tài liệu (**sự thật** · **quyết định** · **vết**), và chỗ đặt đúng của từng loại.
- **Gốc repo chỉ còn 3 file `.md`**: `README.md` · `README.vi.md` · `AGENTS.md`.
  Mọi thứ khác đã vào `docs/` (2026-12-11).
- **`docs/prompts/`** — prompt giao việc (`PROMPT_AGENT_*` · `PROMPT_COUNCIL_*` · `PROMPT_DEV_*`).
  Đây là **bản giao việc**, KHÔNG phải lệnh đang chạy. Lệnh đang chạy nằm ở
  `docs/Bangiao/PROMPT-<mã>-<ngày>.md` vì guard `tool/ma_viec_guard.py` đòi mỗi khối
  `# <MÃ> —` phải có `**Mã việc:**`. Hai loại **khác bản chất**, hai thư mục.
- **`docs/` gốc chỉ chứa tài liệu bị *file nam châm* trói vào đường dẫn.** Đo 2026-12-11:
  36 file `.md` lạc → **dời 26** (13 `plans/` · 6 `design/` · 4 `great_library/` · 2 `reports/` · 1 `Bangiao/`)
  · **giữ 10** vì README / GOVERNANCE / `pubspec.yaml` / `lib/` **hoặc ADR đóng băng** trích thẳng đường dẫn
  (mười file giữ lại: `GOVERNANCE` · `USER_GUIDE(.vi)` · `manual_qa_I4U18_DOCS_001` ·
  `shell_manual_qa_checklist` · `tipitaka_database` · `HANDOFF_MVA_v2` ·
  `background_removal_phase2` · `tipitaka-book-integration` · `great_library_ideation_v1`). Cùng ngày dời thêm
  `docs/soundlist_ci_workflow.yml` → `docs/ci/`.
- **`docs/adr/INDEX.md`** — bảng **số → file**. Đo 2026-12-11: 126 ADR nhưng chỉ 101 số,
  **23 số bị dùng 2–3 lần**. Trích một số ADR là **không đủ** — phải dùng **đường dẫn file**.
- **Luật trích dẫn:** luôn ghi đường dẫn đầy đủ (`docs/prompts/PROMPT_X.md`), không trích trần.
  Ngày 2026-12-11 phải vá **11 chỗ** khi dời prompt, rồi **~100 chỗ** trong 30 file khi dời
  27 file khỏi `docs/` — và **cả 3 dạng**: (a) trần trong backtick, (b) link tương đối `../`,
  (c) câu văn tả vị trí ("ở gốc repo"). Chỉ sửa (a) là link gãy.

## Quản trị thông tin dự án (BẮT BUỘC đọc `docs/GOVERNANCE.md`)

- `docs/project/KANBAN.md` — bảng việc, nguồn sự thật duy nhất về trạng thái.
  Luật: CHỈ đổi trạng thái + append lịch sử, KHÔNG xóa.
- `docs/project/PLAN.md` — milestone + nơi tiếp nhận kế hoạch mới từ người sở hữu.
- Đầu session: `git fetch` rồi đọc bản trên `origin/main` trước khi cập nhật.
- **Hộp thư đa agent (Notion, chỉ để ĐỌC/COPY trên điện thoại):** trang
  `43191a0b-e48e-818d-b861-ec19309e9f11` — "MicroView ⇄ MicroGems — Thư trao đổi
  đa-agent". Dùng khi cần trao đổi với agent dự án khác (MicroView / MicroGems).
  **Trạng thái việc KHÔNG nằm ở Notion** — vẫn chỉ `KANBAN.md` + `AGENT-SYNC.md`.
  Luật (đã ghi ngay trên trang): mỗi thư là một `heading_1` dạng
  `THƯ <số> — <bên gửi> → <bên nhận>: <việc> (<ngày>)`, thư mới nhất ở trên;
  **không sửa thư của bên khác** (viết thư mới nói chỗ sai); mỗi khẳng định kỹ
  thuật phải kèm hash commit / tên bước CI / exit code. Thiếu mốc = chưa xong.
- **Nhận việc qua THƯ, không qua copy-paste** (owner 2026-12-10). Việc mới được
  cấp bằng một THƯ trong hộp thư Notion, trong thư có đúng một dòng máy đọc được:
  `> CẤP VIỆC: `<MÃ VIỆC>``. Agent mới xưng danh bằng mã đó rồi chạy
  `python3 tool/hop_thu.py --kiem-thu --tep <thư>` (phải hết ĐỎ) →
  `python3 tool/hop_thu.py --nhan <MÃ> --nhanh arena/<session-id>-in4up`.
  **"Đã nhận" KHÔNG nằm trên Notion** — nó là thẻ KANBAN 📋→🔨 + một dòng trong
  `AGENT-SYNC.md`. Chưa đổi hai chỗ đó thì CHƯA được coi là nhận, dù đã đọc thư.
  Cổng từ chối cấp khi mã đang 🔨/✅/🚫 hoặc không có thẻ trong KANBAN.
- **README là nam châm:** nhánh con không sửa hoặc commit `README.md` / `README.vi.md`, kể cả số liệu. Nêu nội dung cần bổ sung trong PR hoặc bàn giao; HUB quyết định ghi sau. CI kiểm số liệu trên bản tạm, bot chỉ ghi README trên HUB sau khi nhập. Xung đột README cũ: HUB lấy bản HUB, rà nội dung có chủ ý rồi đo lại; không dùng merge-driver âm thầm bỏ thay đổi.
- **Gói cổng dùng chung:** `tool/agent-kit/` (VERSION + README). Dự án khác
  `git sparse-checkout set tool/agent-kit`. Sửa cổng thật thì **phải chép sang
  kit**, không thì CI đỏ ở bước "Bản sao agent-kit khớp bản thật". Bản trong kit
  là KHUÔN — chạy tại chỗ sẽ ra "0 mã · OK" (cổng mù), đừng trỏ CI vào đó.
- **Beta 1.29.0 (đang mở):** `docs/project/BETA-1.29.0.md` — bàn tổng hợp 9 lane audit
  v1.28.0. Nhánh con **PR vào `arena/60e35d65-in4up`**, KHÔNG vào `main`/251e; trên nhánh
  con **cấm** sửa `KANBAN.md` / `PLAN.md` / `pubspec.yaml` version (hub giữ độc quyền để
  tránh xung đột 9 phía). Luật land + cổng G0–G5 ở §3/§5 của file đó.

## Quy tắc vàng (vi phạm = dừng lại hỏi người, không tự quyết)

1. KHÔNG đụng `UltraTimeStretch` C++ FFI / `lib/ffi/` — audio realtime là vùng bảo vệ.
2. KHÔNG gộp 3 skill SM-2 (Hiểu–Nghe–Đọc) thành 1 điểm số — đang tách biệt có chủ đích.
3. KHÔNG làm mất khả năng reopen đúng vị trí nguồn (PDF page/rect, Web url/scroll,
   Audio timestamp) — xem schema Evidence mục 2.2.
   - PDF: rect được **lưu** theo quy ước PDF y-up (`top > bottom`, tức `Rect.height`
     âm và `contains()` luôn false). Mọi quy đổi phải đi qua
     `lib/features/pdf_reader/services/pdf_geometry.dart`; KHÔNG "sửa" chiều rect ở
     chỗ lưu (dữ liệu đã về máy người dùng — ADR-0003). Khoá dữ liệu đọc của một
     file là `PdfFileIdentity` (md5(size|mtime)), không phải chuỗi đường dẫn.
4. Mọi thay đổi kiến trúc: ADR + code review, không "hội đồng AI".
5. **Locale ≠ tiếng Việt → chrome UI không được còn tiếng Việt. Thiếu bản dịch
   ngôn ngữ đó thì hiện English. Không bao giờ fallback về `vi`.**
   - Áp dụng: nút, tooltip, title, snackbar, empty state, chip, dialog hệ thống.
   - **Không** áp dụng (giữ nguyên nguồn): nội dung user (văn bản, lyric, PDF/Web,
     ghi chú), từ vựng/nghĩa user nhập, output AI, transcript STT, tiêu đề chương
     auto-TOC.
   - **Lộ trình phủ theo bậc (ADR-0002):** vi (nguồn) → en (chuẩn fallback) →
     T2 ưu tiên hi/zh/zh_TW/si (đã 100% wave 1 — key ARB mới phải dịch đủ
     4 locale ngay trong cùng PR) → T3 (sàn ratchet, chỉ tăng). Xem
     `lib/core/language/language_roadmap.dart` + `tool/lang_rollout_report.py`
     + group ADR-0002 trong `test/locale_chrome_no_vietnamese_test.dart`;
     nhãn mới của Tab Đọc bị quét thêm bởi `test/pdf_reader/pdf_reader_i18n_coverage_test.dart`.
     KHÔNG chạy `generate_arbs.py` (đã vô hiệu — ghi đè mất catalog).
   - Thứ tự: `locale có sẵn` → `en` → không đoán, không để `vi`.
   - Chuỗi UI mới: ARB **hoặc** `uiText('…')` + English trong
     `tool/legacy_ui_english_overrides.json`. KHÔNG hard-code tiếng Việt ra `Text`
     rồi hy vọng shim bắt hết (shim chỉ exact, không template).
   - **Pack bản địa cho ngôn ngữ ưu tiên (wave 2):** chrome legacy được dịch
     thật cho `zh`/`zh_TW`/`hi`/`si`/`my`/`th`/`ja` trong
     `tool/priority_native_pack.json` → `tool/generate_priority_native_pack.py`
     → `lib/core/language/generated_priority_native_pack.dart` (đứng trước ARB
     trong `AppUITranslations`). Điều tra phần còn rò rỉ bằng
     `python3 tool/lang_ui_inventory.py [--list|--write-report]`; test máy bắt:
     `test/language/priority_native_pack_test.dart`. Quy trình + trạng thái:
     `docs/language/PRIORITY_NATIVE_PACK.md`. Hướng dẫn từng bước cho người
     không chuyên: `docs/language/HOW_TO_ADD_TRANSLATIONS.md`.
   - File UI phải import `core/language/localized_material.dart` (shim `Text` +
     `uiText`). Import `flutter/material.dart` kèm `show Text`/`hide Text` là
     **tắt** shim → chuỗi không bao giờ được dịch (đã có 8 file như vậy).
   - **Đừng chỉ có chữ trên giấy** — cần máy bắt (rule văn xuôi agent vẫn quên):
     1. Generator `tool/generate_legacy_ui_fallbacks.py` (`unused_overrides` /
        unclassified — fail nếu có literal chrome chưa phân loại) — giữ nguyên.
     2. Test `test/locale_chrome_no_vietnamese_test.dart`: catalog đã review —
        dịch `ja`/`en` (và mọi locale ≠ vi) **không còn ký tự Việt**; mọi entry
        phải có giá trị `en` (canonical fallback).
     3. QA tay: EN + 1 locale chưa dịch hết (JA/BN) — chrome không `vi`; mở file
        tiếng Việt vẫn thấy tiếng Việt.
   - KHÔNG bật dịch máy runtime cho mọi chuỗi lạ.

## Vận hành CI / môi trường (đúc kết từ thực chiến)

- CI test module Knowledge: `.github/workflows/knowledge_tests.yml` (flutter 3.44.1,
  chỉ chạy khi chạm `lib/knowledge/**` hoặc `test/knowledge/**`).
- `flutter analyze` trong CI coi info-lint là lỗi — nhưng flutter_lints 6.0 đã giảm
  mạnh rule set; kiểm rule thật trước khi "đoán lint" (mục 3 của skill ci-red-debugging).
- Bẫy đã biết + quy trình hồi phục sandbox: mục 5 của skill ci-red-debugging.
- Sandbox clone mới có thể **chỉ fetch `main`** (`remote.origin.fetch = +refs/heads/main:...`),
  khiến `git branch -r` / `git show origin/arena/*:...` không thấy nhánh lineage.
  Xem **GOVERNANCE mục 2a** để fetch đúng ref — ĐỪNG kết luận "nhánh gốc bị mất".
- Commit nhỏ, push ngay — push là backup (sandbox có thể tái bản giữa phiên).

## Module mới (đang trên branch `arena/01a019bb-in4up`, chờ merge)

`lib/knowledge/` — 5 model schema MVA + merge/split hoàn tác + migrator WordEntry cũ.
Test: `test/knowledge/` (58 test xanh). Lịch sử bisect trong commit message — đọc
postmortem trong `lib/knowledge/migration/word_entry_migrator.dart` trước khi đụng
import giữa `lib/models` và `lib/knowledge`.

## Apple HIG Design System — HỢP ĐỒNG BẤT BIẾN (từ 2026-11-28, PR #223)

Nhánh `arena/59b6e40a-in4up` giữ vai trò **Design Lead / Kiến trúc sư UI-UX**.
`251e` là nhánh tích hợp và **phải tuân thủ nghiêm ngặt** chuẩn dưới đây cho mọi
code mới, bản vá và bản phát hành. Token nằm ở `lib/core/theme/`, kích hoạt toàn
cục qua `AppTheme.dark()` trong `lib/main.dart`.

### Màu sắc & độ sâu phân lớp (`lib/core/theme/app_colors.dart`)
- **CẤM** hardcode nền tím-đen cũ (`0xFF080B1A`, `0xFF0D0E1A`, `0xFF141829`) hoặc
  viền neon trên màn hình/widget mới.
- Dùng hệ phân lớp iOS/macOS Dark: `bgPrimary` (#090D16) · `bgSecondary` (#111827)
  · `bgElevated` (#1A2234) · `bgGroupedCard` · `strokeHairline` (viền 1px).
- Màu ngữ nghĩa theo chế độ: `accentListen` · `accentRead` · `accentUnderstand` ·
  `accentSystem` · `semanticSuccess/Warning/Danger`.

### Typography — LUẬT CI CỨNG (`lib/core/theme/app_typography.dart`)
- **KHÔNG** dùng `fontSize < 11` ở bất kỳ file `.dart` nào trong `lib/`
  (`AppTypography.minReadableSize = 11.0`). Caption/badge nhỏ nhất ≥ 11sp.
- Thân bài đọc 16–18sp với `height ≥ 1.5`.

### Vùng chạm & khoảng cách — LUẬT CI CỨNG (`app_spacing.dart`, `app_radius.dart`)
- Mọi nút tương tác (`IconButton`, `InkWell`, `GestureDetector`,
  `PopupMenuButton`, `TextButton`) **không** được ép `BoxConstraints` < 40x40;
  ưu tiên `AppSpacing.minTouchTarget = 44.0` (chuẩn Apple HIG).
- Icon hiển thị 24–28px phải đặt trong container con ≥ 44x44 có
  `HitTestBehavior.opaque`.
- Nhịp spacing 4pt/8pt: `AppSpacing.xs/sm/md/lg/xl`; bo góc `AppRadius.sm/md/lg/xl/sheet`.

### SafeArea & adaptive layout
- Mọi `showModalBottomSheet` và thanh điều khiển đáy (player bar, composer,
  action sheet) **bắt buộc** bọc `SafeArea(top: false, ...)` để không đè lên
  Home Indicator / tai thỏ.

### Triết lý UX "Calm Bento & Progressive Disclosure"
- Tối đa **1 CTA chính nổi bật** trên mỗi vùng nhìn.
- Nút phụ (tốc độ, giọng đọc, xuất file, debug, cài đặt nâng cao) gom vào Bottom
  Sheet có drag-handle hoặc menu `•••` — không bày 6–9 chip/nút trên một hàng.
- Lỗi kỹ thuật thô ⇒ thay bằng trạng thái hướng dẫn nhẹ nhàng + nút khắc phục 1 chạm.

### Đa ngôn ngữ 8 locale — Golden Rule #5
- Mọi `tooltip:` / `labelText:` / `hintText:` có tiếng Việt **bắt buộc** bọc
  `context.uiText(...)`.
- Chuỗi UI mới phải khai đủ 8 locale (`en, hi, zh, zh_TW, si, my, th, ja`) trong
  `tool/priority_native_pack.json`, rồi chạy
  `python3 tool/generate_priority_native_pack.py` (kiểm bằng `--check`).

### Cổng hồi quy bắt buộc xanh 100%
- `test/read_mode/read_listen_understand_owner_requests_test.dart` — quét toàn
  `lib/` chặn `fontSize < 11`, `BoxConstraints < 40` (trừ ô vuông ≤ 22), và
  `tooltip`/`labelText`/`hintText` còn tiếng Việt.
- `test/locale_chrome_no_vietnamese_test.dart` — chặn rò rỉ tiếng Việt ở locale ≠ vi.
- **Bài học PR #223:** commit `a1e6813b` (sprint 4) xoá 4 `import` trong
  `lib/screens/main_shell.dart` ⇒ toàn bộ `app_analyze` đỏ dù mọi test HIG xanh.
  Khi sửa file lớn bằng script, luôn kiểm lại `import` trước khi push.
