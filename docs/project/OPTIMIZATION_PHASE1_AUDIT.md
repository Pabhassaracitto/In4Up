# OPT Phase 1 — Audit hiệu năng & virtualization (5 màn hình lớn)

> Thực hiện 2026-11-29 trên branch `arena/07736fef-in4up`. **Static scan**
> (sandbox không có Flutter SDK / pub.dev) — số liệu đo trực tiếp từ code,
> không ước lượng. Kế hoạch tổng: [`OPTIMIZATION_PLAN_I4U_v1.md`](OPTIMIZATION_PLAN_I4U_v1.md).

## 1. P1-1 Lazy-init khởi động — ✅ đã thực thi

Chi tiết bằng chứng ở card `OPT-001` (KANBAN) và commit diff. Tóm tắt:

| Thành phần | Trước | Sau | Lý do |
|---|---|---|---|
| `TextDeviceProvider.init()` | eager ở main.dart | **lazy** — `library_screen` initState đã gọi `ensureScanned()` (gồm init) | quét thư mục (SAF) chỉ cần khi mở tab Thiết bị |
| `SoundlistProvider.load()` | eager ở main.dart | **lazy** — `soundlist_panel` initState + `_saveMark` đã guard `isLoaded` | chỉ cần khi mở panel Âm mục |
| `DharmaProvider.load()` | eager ở main.dart | **lazy** — `dharma_library_screen` initState kích hoạt `load()` (guard `_loaded`, UI có spinner) | catalog pháp thoại chỉ cần khi mở màn Pháp thoại |
| `AiServiceFacade.initializeAsync()` | eager ở main.dart | **lazy** — choke point trong facade: `sendMessage`/`analyzeSentence`/`analyzeWord`/`importModelFromUser`/`probeModelDownloadFit`/`_analyzeWithRoute` await init (idempotent) | nạp model native 1–2 phút chuyển sang lần dùng AI đầu tiên |
| `OcrService.probeCapabilities()` | eager ở main.dart | **lazy** — trigger ở `ai_model_options_sheet` initState | probe ML Kit chỉ cần số RAM khi mở bảng model |
| STT / Whisper / FFmpeg bootstrap | background (sudah) | giữ nguyên | đã không block startup — ghi nhận là Phase 2 lazy |

**Hành vi không đổi**: mọi op AI vẫn chờ init xong mới chạy (cơ chế idempotent
của `initializeAsync`); chỉ **thời điểm** init thay đổi. Cần CI validate +
nghiệm thu máy (AI chat, phân tích từ, import model, tab Thiết bị/Âm mục/Pháp thoại).

## 2. P1-2 Audit rebuild + virtualization (static)

| Màn hình | Dòng | setState | Consumer/Selector | ListView/Scroll | Kết luận |
|---|---|---|---|---|---|
| `yt_player_screen.dart` | 3,818 | 56 | 0 / 6 | 1 ListView | **Rủi ro cao** — setState dày, chưa Consumer; cần tách + scope rebuild |
| `main_shell.dart` | 3,714 | 14 | 4 / 0 | 0 | **Trung bình** — Consumer đã dùng tốt; cần tách file |
| `listen_mode_screen.dart` | 3,708 | 40 | 12 / 2 | 2 CustomScrollView | **Khá tốt** — pattern Consumer đúng; cần tách file |
| `word_list_screen.dart` | 3,619 | 24 | 1 / 0 | ListView.builder + ListView(children) | **Trung bình** — list chính đã builder (virtualized); SelectionBar rebuild cần scope |
| `write_studio_screen.dart` | 3,533 | 23 | 1 / 2 | 0 | **Trung bình** — cần Consumer cho state text; tách file |

### Virtualization — hiện trạng
- `scrollable_positioned_list` (virtualized, variable-height) **chỉ dùng ở**
  `lib/widgets/karaoke_transcript_view.dart` — đúng cho dòng karaoke.
- Danh sách từ vựng chính dùng `ListView.builder` (lazy) — **đã virtualized**.
- `_SmartGroupsSheet` dùng `ListView(children: [...])` nhưng danh sách **cố định
  nhỏ** (các nhóm smart) — không phải rủi ro.
- **Recommendation**: khi split/tái cấu trúc, audit tất cả `ListView(children:)`
  có nội dung động → đổi `ListView.builder`.

### Recommendation tổng (giảm rebuild + tách đơn thể)
1. **Tách 5 file > 3.5K dòng** thành screen + widgets + services, mỗi bước:
   split → test golden/widget → CI xanh → merge. Thứ tự ưu tiên:
   `yt_player_screen` → `main_shell` → `listen_mode_screen` →
   `word_list_screen` → `write_studio_screen`.
2. **Scope rebuild**:
   - `yt_player_screen`: thêm `Consumer<PlayerProvider>`/`Selector` cho state
     phát — tránh rebuild toàn màn hình khi position/state thay đổi.
   - `word_list_screen`: scope selection bar rebuild qua Consumer/Selector.
   - `write_studio_screen`: Consumer cho state text/analysis.
3. **Quy ước mới**: 1 screen ≤ ~1.500 dòng; `build()` ≤ ~2.000 ký tự
   (ngoại lệ có comment).
4. **Giữ nguyên** các pattern đã tốt (listen_mode Consumer usage).

## 3. P1-3 i18n pack benchmark — ✅ tool sẵn, quyết định chờ dữ liệu

- `tool/i18n_pack_benchmark.dart` — đo thời gian `AppUITranslations.translate()`
  theo locale + kích thước tĩnh pack Dart.
- Chạy: `flutter pub get && dart run tool/i18n_pack_benchmark.dart`
  (trên CI/máy có Flutter — sandbox không chạy được).
- **Quyết định (ADR) chỉ làm khi có baseline**: nếu đa số locale < 10µs/call
  → giữ compiled-in; nếu locale nặng > 50µs/call → đề xuất chuyển pack sang
  asset JSON tải lazy theo locale (giữ contract `AppUITranslations`).

## 4. Thứ tự thực thi tiếp (Phase 1 còn lại)

1. CI validate + nghiệm thu P1-1 (lazy-init) — **ưu tiên đầu**.
2. Chạy benchmark i18n → quyết định ADR.
3. Split + scope rebuild 5 màn hình (mỗi bước kèm test, CI xanh).

## 5. Luật bảo vệ (giống kế hoạch tổng)

- Không đụng UltraTimeStretch FFI / `lib/ffi/`.
- Không gộp 3 kỹ năng SM-2.
- Không làm mất reopen đúng vị trí nguồn.
- Mọi thay đổi kiến trúc: ADR + review. Tối ưu hiệu năng không đổi hành vi
  visible — mỗi thay đổi kèm test regression, CI xanh trước merge.

---

## Phase 2 follow-up — split 5 màn hình lớn (done 2026-11-29)

Theo lộ trình ở trên (yt_player → main_shell → listen_mode → word_list →
write_studio), đã tách **widget thuần** (Stateless/pure, không phụ thuộc state
ngoài) ra khỏi 5 file > 3.5K dòng. Mỗi step chỉ di chuyển UI — **hành vi không
đổi**. Tên class được rename công khai (bỏ `_`) vì private identifier trong
Dart là library-scoped — không thể dùng qua import từ file khác.

| File | Trước | Sau | File widget mới |
|---|---|---|---|
| `yt_player_screen.dart` | 3.818 | **3.613** | `yt_player_widgets.dart` (217) |
| `main_shell.dart` | 3.714 | **3.229** | `main_shell_workspace_widgets.dart` (415) |
| `listen_mode_screen.dart` | 3.708 | **3.551** | `listen_mode_control_widgets.dart` (167) |
| `word_list_screen.dart` | 3.619 | **2.508** | `word_list_widgets.dart` (1.131) |
| `write_studio_screen.dart` | 3.533 | **2.740** | `write_studio_widgets.dart` (804) |

- Tổng 5 file: **18.382 → 15.641 dòng** (giảm ~15%); lib **934** file / **386.710** dòng / features 527.
- Các widget di chuyển nhận dữ liệu qua constructor (provider/callback) —
  phù hợp pattern Consumer/Selector đã audit ở P1-2.
- `word_list_widgets.dart` giữ `SmartGroupsSheet`/`VocabSyncDiagnosticRow`
  (Stateful, dùng `context.read<VocabularyProvider>` — import provider rõ ràng).
- **CẦN nghiệm thu:** sandbox không có Flutter SDK ⇒ chưa `flutter analyze` /
  `flutter test` — cần CI/máy Flutter 3.44.1 chạy cả Phase 1 + Phase 2.
