# BÁO CÁO — VIENEU-VOICE-INFO-001 (THƯ-45)

> CẤP VIỆC: `VIENEU-VOICE-INFO-001`
> NHÁNH: `arena/4acb16c9-in4up` (PR #403) · base `arena/01a0251e-in4up` (`3473f87a`)
>
> **Cập nhật sau phản hồi HUB:** đã hợp nền mới `3473f87a` (chứa `314b5522`,
> THƯ-34 + THƯ-25). Xung đột xử lý: README lấy nguyên bản HUB (nhánh con không
> ghi README); `tool/priority_native_pack.json` giữ **cả hai** bộ chuỗi —
> 4953 khoá của nền + 13 khoá THƯ-45 = **4966 khoá**, mỗi khoá đủ 8 locale;
> `generate_priority_native_pack.py --check` → OK. Docs stats guard đỏ trên
> nhánh con vì số đo (1176 tệp Dart / 490.335 dòng / 701 tệp features) đã đổi
> so với README — theo chính sách mới, HUB cập nhật sau land.
> PHẠM VI: hiển thị metadata khi CHỌN giọng — không đổi engine, không thêm
> model, không đổi giọng đã chọn, không đụng dữ liệu âm thanh.

## 1. Bảng hiện trạng — các lối chọn giọng đang hoạt động

| # | Lối chọn (file) | Nguồn danh sách | Định danh giọng | Trước THƯ-45 hiển thị | Nghe thử | Sau THƯ-45 |
|---|---|---|---|---|---|---|
| 1 | Cài đặt › Giọng đọc VieNeu-TTS — dropdown `_VieneuVoicePicker` (`lib/features/tts/widgets/tts_settings_section.dart`) | đĩa: `_builtin_voices/` + `voices/` + `cloned_voices/`; metadata: asset `assets/tts/vieneu/voices_v3_turbo.json` | ID lưu trữ (`minh_quan_pro`, `preset_<tên>`) | tên + nhãn «Mặc định / Giọng mẫu / Đã clone» | có (`previewVieneuVoice`) | tên + **Giọng nam/nữ · Miền · Phong cách** (2 dòng, `itemHeight: null`), hoặc «Giọng do bạn tạo» / «chưa có thông tin» |
| 2 | Bottom sheet chọn giọng dùng chung — `showVoicePickerSheet` (`voice_picker_sheet.dart`), mở từ `ReaderVoiceTile` (Cài đặt › Ghi đè theo nơi đọc) và `ReadQuickVoiceBar` (Tab Đọc) | `TtsService.readerVoiceCatalog(engine)` → engine tương ứng (Piper / VieNeu / Sherpa `offline_tts` / Edge) | `TtsVoice.id` | `language · gender · neural` **thô** ⇒ VieNeu hiện chữ «unknown», Piper hiện «neural · neural» | không (chỉ chọn) | dòng 1 = metadata có nguồn / «chưa có thông tin»; dòng 2 = `vi-VN · neural` + gợi ý công dụng (nếu có nhãn phong cách) |
| 3 | Cài đặt › Microsoft Edge (danh sách theo ngôn ngữ `_EdgeVoiceLanguageTile` + dropdown «ghim») | catalog Edge trong engine | `TtsVoice.id` | tên + **♂/♀ mặc định ♀ khi thiếu dữ liệu** | không | dấu giới tính chỉ hiện khi nguồn khai; thiếu ⇒ không hiện dấu (không còn tự gán nữ) |
| 4 | Piper / Sherpa-ONNX (`offline_tts`) / giọng hệ thống | model đã cài trên máy | tên file/voice | `gender` thô | tuỳ engine | «chưa có thông tin về giọng» (nguồn không công bố giới tính/miền/phong cách) |
| 5 | Giọng người dùng import / clone (`voices/`, `cloned_voices/`) | dữ liệu của người dùng | ID thư mục | tên + «Đã clone» | có | «Giọng do bạn tạo» — **không** tự phân loại, không gán metadata presets |
| 6 | «Tạo bản đọc» (`lib/features/tts/vieneu_render/vieneu_render_screen.dart`) | giọng VieNeu Piper | ID | chỉ **tên** giọng sẽ dùng (PSRC-VIENEU-VOICE) | có | giữ nguyên (không phải bảng chọn giọng) |

Ghi chú phạm vi:

- Không có lối chọn nào bị thêm/bớt; danh sách giọng vẫn do engine quyết định.
  Không thêm bộ lọc/tìm theo miền-giới tính-phong cách (THƯ cho phép bỏ qua;
  nếu làm sau thì phải có lựa chọn «tất cả/chưa rõ»).
- Thứ tự danh sách giữ nguyên (mặc định trước, rồi theo ID) — **không** sắp lại
  theo `featured` để không làm đổi thứ tự người dùng đã quen; `featured` vẫn
  được parse và test để dùng khi HUB quyết định hiển thị gợi ý.
- Nợ cũ «UI in ID lưu trữ» **đã trả** cho hai chỗ đọc được ngay: dòng
  «Giọng đọc: …» của `ReaderVoiceTile` và nhãn `ReadQuickVoiceBar` — dùng
  `storedVoiceDisplayName(engineId, voiceId)` (VieNeu: `minh_quan_pro` →
  «Hải Đăng», `preset_<tên>` → `<tên>`; engine khác giữ nguyên; rỗng ⇒
  «Mặc định»). Còn lại: nếu HUB muốn hiện cả **giới tính/miền/phong cách** trên
  hai chỗ đó thì phải tra catalog bất đồng bộ (đổi sang `FutureBuilder`) — để
  lượt sau vì đây là chỗ nhạy cảm về hiệu năng thanh công cụ.

## 2. Kiến trúc đã thêm

1. `packages/in4up_stt/lib/tts/vieneu_voice_metadata.dart` (Dart thuần, không
   Flutter, không plugin)
   - `VieneuVoiceProfile` — namespace catalog. `turboV3` giữ đúng ID cũ
     (`minh_quan_pro`, `preset_<tên>`); `nanoV3` dùng **đúng**
     `kVieneuNanoDiskPrefix` = `nano__<tên>` của THƯ-46
     (`vieneu_nano_catalog.dart`), không tự nghĩ namespace thứ hai ⇒ hai giọng
     trùng tên không bao giờ ghi đè thư mục của nhau. Có test đối chiếu trực
     tiếp: cùng một asset Nano, `VieneuNanoVoice.diskId` == ID lưu trữ mà
     metadata tính ra, và ma trận `style[50][256]` **không** bị đọc thành nhãn
     phong cách.
   - `VieneuVoiceGender` / `VieneuVoiceRegion` / `VieneuVoiceStyle` — chỉ nhận
     giá trị nguồn thật sự khai; giá trị lạ ⇒ `unknown` (không đoán).
   - `VieneuVoiceInfo` — tên, ID lưu trữ, giới tính/miền/phong cách, `featured`,
     `isDefault`, alias, `description` gốc (dữ liệu, không phải chuỗi UI).
   - `VieneuVoiceCatalog` — parse asset/Mirror JSON (`presets` hoặc `voices`),
     tra theo ID / tên (bỏ dấu, không phân biệt hoa-thường) / alias **trong cùng
     profile**; JSON hỏng ⇒ catalog rỗng + `malformed`, không ném lỗi.
   - `vieneuStorageIdCollisions(...)` — máy kiểm ID trùng giữa các profile.
2. `lib/features/tts/voice_metadata_display.dart` — **một chỗ duy nhất** biến
   metadata thành chữ: `voiceLabelSetFor`, `voiceMetadataLine(For)`,
   `voiceUsageHint(For)`, `voiceSecondaryLine(For)`, `voiceGenderMark`,
   `VoiceAttributeChips` (kèm semantics cho TalkBack). Có bản thuần
   (`VoiceTextTranslator`) để test trên VM, và bản dùng `BuildContext`.
3. `TtsVoice` có thêm `region`, `style`, `voiceProfile`, `featured` (tuỳ chọn,
   tương thích ngược — mọi constructor cũ vẫn biên dịch).
4. `VieneuTtsEngine`: nạp catalog MỘT lần/session; ID lưu trữ khi cài preset và
   khi quét đĩa lấy từ **cùng** catalog; metadata chỉ gắn cho giọng đóng sẵn
   (`origin == 'preset'`), không gắn cho giọng clone.
5. Piper: `gender: 'neural'` → `'unknown'` (engine không công bố giới tính).

## 3. i18n

- 13 chuỗi mới khai trong `tool/priority_native_pack.json` với **đủ 8 locale**
  (en, hi, zh, zh_TW, si, my, th, ja) và sinh lại
  `lib/core/language/generated_priority_native_pack.dart`
  (`python3 tool/generate_priority_native_pack.py --check` → OK).
- Locale không ưu tiên (de/fr/es/ar/bn…) rơi về **English** qua pack — test
  khoá lại, không có đường nào hiện tiếng Việt ở locale ≠ vi.
- **Chưa** dùng `tool/legacy_ui_english_overrides.json` được: generator
  `tool/generate_legacy_ui_fallbacks.py` đang đỏ sẵn trên nhánh này (1081 mục
  stale > sàn 1068) — ngoài phạm vi THƯ-45, cần HUB quyết định dọn sàn. Vì vậy
  toàn bộ chuỗi mới đi qua pack (đủ en + 7 locale) thay vì legacy catalog.

## 4. Máy kiểm

`test/tts/support/vieneu_voice_info_checks.dart` — nối vào file test ĐÃ chạy
trong CI (`test/tts/vieneu_state_contract_test.dart`, step
`psrc-183-186-tests` của `app_analyze.yml`), không phải sửa workflow:

- Catalog đọc **asset thật**: 25 preset, 14 nam/11 nữ, Bắc 15 · Trung 2 · Nam 8,
  tự nhiên 11 · kể chuyện 10 · tin tức 4, 10 featured (Adam bựa → Ngọc Trân),
  default Hải Đăng, alias `Minh Quân (Pro)`/`Anh Khôi`/`Mạnh Dũng`, ID
  `minh_quan_pro` + `preset_<tên>`; thêm/bớt giọng vẫn parse (25 **không** phải
  giới hạn runtime).
- Dữ liệu xấu: JSON hỏng/`[]`/`null`, thiếu trường, giới tính `m`, miền lạ,
  featured 0/-3/1.5/'x', alias trùng tên canonical (bị bỏ), hai tên sanitize về
  cùng ID (giữ giọng đầu).
- Namespace: fixture **giả độc lập** (synthetic, không phải asset production)
  mô phỏng 11 giọng Nano Owner nêu giới tính/miền — **chưa xác minh**, THƯ-46 sở
  hữu. Fixture chỉ gán phong cách ở 7 giọng Owner ghi rõ «tin tức»/«truyện»;
  Adam, Trúc Ly, Minh Quân, Mạnh Dũng **để trống phong cách** và trở thành ca
  kiểm «thiếu metadata thì UI không được suy» (có assertion riêng).
- Rà **mapping đầy đủ**: 25 preset ↔ ID lưu trữ duy nhất, round-trip tên/ID/
  alias, giữ ID cũ `minh_quan_pro`; giọng người dùng trùng tên preset (vd. tự
  clone «Trúc Ly») **không** nhận metadata preset.
- Chốt quy tắc gắn metadata vào **một hàm thuần** `vieneuCatalogMetadataFor()`
  (giọng đóng sẵn + ID có trong catalog + tên hiển thị không mâu thuẫn tên
  canonical) để engine không thể gắn nhãn sai cho giọng người dùng tự đặt tên;
  test khoá cả 8 nhánh + pin engine phải dùng hàm này.
- Namespace so với asset Turbo: Mỹ Duyên/Đức Trí khác miền, alias Turbo không áp cho
  Nano, alias Nano không rò sang Turbo, ID không trùng, `assetPath` Nano = null
  ⇒ không sinh giọng ảo.
- Hiển thị + widget thật (`showVoicePickerSheet`): chữ đúng theo ví dụ
  Quang Sơn/Ngọc Trân/Thùy Dung, không có «unknown», «Giọng do bạn tạo», chọn
  xong trả đúng **ID lưu trữ** (không phải tên), «kế thừa» trả `voice: null`,
  màn 320×640 + chữ 1.6× không tràn, locale en ra English, semantics có nhãn
  đọc trọn thông tin.

## 5. Chưa làm / cần máy thật

- **QA Android thật: chưa kiểm** (sandbox không có thiết bị). Nghe thử giọng
  không được kiểm trong lượt này.
- `ReaderVoiceTile` **đã sửa** (dòng phụ hiện tên hiển thị thay ID lưu trữ
  `minh_quan_pro`); **chưa** thêm bộ lọc theo miền/giới tính/phong cách.
- Nano: chỉ có namespace + fixture; **không** đưa 11 giọng Nano vào runtime
  (THƯ-46 quyết định sau Go/No-Go).
- Thông tin cảm nhận (trầm/ấm/cao…) không hiển thị vì nguồn không có — đúng
  yêu cầu «không bịa».

## 6. Bằng chứng CI trên SHA cuối

Nhánh `arena/4acb16c9-in4up`, HEAD **`cb9664b1`** — hợp nền HUB `bf15f419`
(THƯ-46 Nano + I4U-SWITCH-TONE-001 + THƯ-53/54) tại merge commit `4d7ccbf8`.

`pull_request` @`cb9664b1` — run **53307258624** (`App Analyze + Locale Test`):
**8/8 job `success`** — `analyze-and-locale-test`, `knowledge-regressions`,
`mlkit-language-regressions`, `around-me-native`, `vocabulary-form-regressions`,
`vocabulary-tools`, `review-audio-regressions`, `web-build-validation`.

- Bộ kiểm của thư này chạy trong step `psrc-183-186-tests`
  (`test/tts/vieneu_state_contract_test.dart` → `registerVieneuVoiceInfoChecks()`)
  ⇒ `success`. Step `vieneu_nano_catalog_test` (THƯ-46) cũng `success` trên cùng
  cây ⇒ hai namespace cùng sống, không cái nào đè cái nào.
- Workflow khác @`cb9664b1`: Design guard **53307258657** ✅ · Read translation
  **53307258622** ✅ · PLAN-065 regression **53307258637** ✅ · PR danh tính
  **53307258639** ✅ · Nam châm **53307258687** ✅ · Docs stats **53307258733**
  ❌ (§7) · Listen queue **53307258655** (lúc ghi báo cáo còn xếp hàng; trạng
  thái cuối ghi trong bình luận PR).
- Các job nặng chỉ chạy khi `packages/in4up_stt/**` đổi, nên chạy trên
  `4d7ccbf8` — **cùng cây mã nguồn**, khác đúng một chuỗi trong tệp test:
  VieNeu engine build Android arm64 **53306369163** ✅ · Windows x64
  **53306369112** ✅ · Sara face-to-face readiness **53306369217** ✅ · VieNeu
  Nano Android core (JVM) **53306369384** ✅ · Nano kiểm model ghim
  **53306369290** ✅ · Listen queue **53306369231** ✅ · Read **53306369180** ✅ ·
  PLAN-065 corpus **53306369150** ✅ · in4up_docs **53306369145** ✅ · Deploy web
  **53306369328** ✅.
- `App Analyze` trên `4d7ccbf8` ❌ vì **lỗi của tôi**: viết `'$kVieneuNanoDiskPrefixAdam'`,
  Dart đọc thành một định danh duy nhất ⇒ sửa thành `${kVieneuNanoDiskPrefix}Adam`
  ở `cb9664b1`, analyze xanh lại (run trên).
- Sandbox không tải được nhật ký job (`gh run view --log` → EOF), nên bằng chứng
  là kết luận step/job + annotation + nội dung tệp test trong repo.

## 7. Docs stats đỏ — đo được, không phải "lỗi kế thừa"

- Trên **cây nhánh**: `python3 tool/refresh_readme_stats.py --check` →
  `[FAIL] README.md: thiếu/sai số liệu -> ['**1205** Dart files',
  '**497,956** lines', '**716 files**']` (README đang ghi 1204 / 497.350 / 715).
- Trên **cây nền sạch** `bf15f419` (worktree riêng, không có thay đổi của nhánh):
  cùng lệnh → `OK: README.md và README.vi.md khớp số liệu đo thực tế.`
  ⇒ số lệch do nhánh này thêm 1 tệp
  `lib/features/tts/voice_metadata_display.dart` (280 dòng), **không** phải lỗi
  có sẵn của nền.
- `AGENTS.md` (mục "README là nam châm"): nhánh con **không** sửa/commit
  `README.md`/`README.vi.md`, kể cả số liệu — HUB ghi sau khi nhập. Vì vậy bước
  còn lại khi nhập là chạy `python3 tool/refresh_readme_stats.py` rồi commit 2
  tệp README (đúng mẫu `docs/handoff/HQ-001-*`).
