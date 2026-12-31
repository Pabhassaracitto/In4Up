# THƯ 53 — `LISTEN-LYRICS-EFFECTS-001`: khảo sát + triển khai hiệu ứng lời động

> **BÁO CÁO CỦA THỢ** · nhánh `arena/f7d0db2d-in4up` (base `arena/01a0251e-in4up` @ `3b26520`)
> Mã việc: `LISTEN-LYRICS-EFFECTS-001` · nguồn: [`THU-53-LISTEN-LYRICS-EFFECTS-001.md`](THU-53-LISTEN-LYRICS-EFFECTS-001.md)
> Trạng thái: **Giai đoạn 1 (khảo sát) xong trong tài liệu này; Giai đoạn 2 (code + test) đã viết, CHƯA chạy được `flutter analyze`/`flutter test` trong sandbox (không có Flutter/Dart SDK).** Xem §7 để biết chính xác cái gì chạy được, cái gì chưa.

---

## 0. Xưng danh

**EM NHẬN `LISTEN-LYRICS-EFFECTS-001` — nhánh `arena/f7d0db2d-in4up`**

Nhận theo hộp thư: `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-53-…md` → `OK` ; `python3 tool/hop_thu.py --nhan LISTEN-LYRICS-EFFECTS-001 --nhanh arena/f7d0db2d-in4up` → in hướng dẫn. Đã **thêm một dòng** vào `docs/project/AGENT-SYNC.md` (file chỉ-thêm). **Không** sửa `KANBAN.md` / `MAILBOX.md` / `README*` / `.github/workflows/*` / `pubspec.yaml` — đúng `tool/nam_cham.txt`. Cổng đổi thẻ 📋 → 🔨 khi land.

**PR:** #419 (base `arena/01a0251e-in4up`). **Commit trên nhánh:** `f868113` (nhận việc) · `db11c8e` (khảo sát) · `5cb4e11` (code) · `5a55c59` (test) · head hiện tại.

> **Một chỗ agent con KHÔNG được ghi (đã kiểm bằng máy):** dòng của mình trong `AGENT-SYNC.md` chỉ được **THÊM**, không được **SỬA** — `tool/nam_cham.txt` khai `THEM|docs/project/AGENT-SYNC.md` và `tool/nam_cham_guard.py` coi việc thay một dòng cũ là ĐỎ. Vì vậy dòng `LISTEN-LYRICS-EFFECTS-001` vẫn ghi `🟡 mới nhận — chưa có commit` dù đã có 5 commit: **cập nhật trạng thái dòng đó là việc của cổng/HUB**, không phải của thợ. Mọi bằng chứng nằm ở PR #419 + tài liệu này.

**Không đụng (chống trùng việc):** #409 (karaoke Tipiṭaka chậm/nhảy bố cục + tô câu) — giữ nguyên luồng Tipiṭaka; THƯ-38 (#386 chọn nhiều tệp), THƯ-39 (#392 A–B), THƯ-47 (#405 phụ đề Video) — không chạm.

---

## 1. Cây hiện tại: file, API và điểm nối THẬT

| Thành phần | File | Vai trò thật (đã đọc mã) |
|---|---|---|
| Danh sách lời (ảo hoá) | `lib/widgets/karaoke_transcript_view.dart` (281 dòng trước khi sửa) | `ScrollablePositionedList.builder` (`scrollable_positioned_list 0.3.8`), `ItemScrollController` + `ItemPositionsListener`; auto-follow đo bằng `itemLeadingEdge/itemTrailingEdge` thật (không đoán chiều cao), `jumpTo` khi dòng đang phát chưa nằm trong vùng nhìn, `scrollTo` 220 ms khi đã thấy; **chỉ coi là người dùng cuộn khi `dragDetails != null`**, huỷ follow 2 500 ms (`Timer` ở dòng 221). Hai chế độ: `context` (nhiều dòng) và `currentLineOnly` (`_singleLine`). |
| Một dòng lời | `lib/widgets/karaoke_lyrics_line.dart` (230 dòng) | `plainLine()` (Text) / `RichText` tô từng từ theo `LrcWord.start` (span khớp bằng `indexOf` trên đúng chuỗi gốc, **không nối token bằng dấu cách** ⇒ không phá dấu câu/CJK); nhánh "nhoè" dùng double-shadow smear (KHÔNG `ImageFilter`, KHÔNG `MaskFilter`); khối Dịch riêng có `GestureDetector` nuốt tap để không seek. |
| Cài đặt hiển thị | `lib/providers/karaoke_settings_provider.dart` (196 dòng) | `KaraokeStyle` (displayMode, fontSize, inactiveFontSize, activeColor, inactiveColor, highlightBackground, textAlign, `sourceVisibility`, `translationVisibility`) + `SharedPreferences` với khoá `karaoke_*`, có **tuần tự hoá lời ghi** (`_saveTail`) và **revision** chống đè khi người dùng chọn trong lúc `load()` còn chạy. |
| Bottom sheet tuỳ chỉnh | `lib/widgets/karaoke_settings_sheet.dart` (247 dòng) | `showAppGlassModalSheet` + `SafeArea(top:false)`, `ChoiceChip`/`SegmentedButton`, mọi nhãn đi qua `context.uiText(...)`. |
| Đọc mốc LRC | `lib/services/lrc_time_parser.dart` (90 dòng) | `parseLrcLine` / `parseLrcContent` — hàm THUẦN; nhận `[mm:ss]`, `[mmm:ss.xx]`, `[hh:mm:ss.xx]`, dấu `,`/`.`; bỏ inline `<mm:ss.xx>`. **Không có mốc kết thúc dòng** — kết thúc luôn suy từ mốc dòng kế. |
| Model LRC | `packages/in4up_stt/lib/stt_lrc_converter.dart` | `LrcLine{timestamp, text, words, uid}`, `LrcWord.start`. Dòng **không** mang `end`. |
| Đồng hồ phát → dòng hiện tại | `lib/screens/understand_mode/understand_provider.dart` | `updatePosition(Duration)` (binary search `_lineIndexAt`, `_computeWordIndex`), `_lastPosition` giữ cả khi pause (LRC tới muộn vẫn chọn đúng dòng), `wordsForLine(i)` ước lượng đều theo `next.timestamp - line.timestamp` (kẹp 0…8 s). |
| Nguồn thời gian | `lib/providers/player_provider.dart` | `_audioService.stateStream.listen(_onStateChanged)` (dòng 309) → `_understandProvider?.updatePosition(state.position)` (dòng 383). Vị trí cập nhật theo tick của audio service (vài trăm ms), **không phải 60 Hz**. |
| Caller | `lib/screens/listen_mode/listen_mode_screen.dart:1168`, `lib/screens/understand_mode/understand_mode_screen.dart:663` | Tab Nghe: `compact: true`, panel cao ~140–260 dp, ẩn/hiện bằng `_showLrcOnMain`. Tab Hiểu: khung lớn. |
| Máy kiểm đã có | `test/karaoke_view_test.dart`, `test/karaoke_timing_test.dart`, `test/karaoke_subtitle_visibility_test.dart`, `test/karaoke_tabs_integration_test.dart` | Đã khoá: cuộn theo dòng thật, 2 trục Gốc×Dịch, hiện tạm, không ImageFilter… ⇒ **mọi thay đổi của thư này phải giữ các test đó xanh**. |

**Kết luận khảo sát:** chỗ nối đúng **không** phải file mới ở cấp screen, mà là **một lớp phủ bọc đúng widget chữ của DÒNG ĐANG PHÁT** (`KaraokeLyricsLine`), nhận **vị trí phát thật** từ `UnderstandProvider.position` (getter mới, chỉ đọc) — không đụng `PlayerProvider`, không đụng `LrcLine`, không thêm dependency.

---

## 2. Thiết kế nhỏ nhất (đã triển khai)

```
LyricsEffectMode (lib/models)                 ← plain | goldDust | leafLetters + LyricsEffectBudget
LyricsEffectWindow/Frame (lib/services, THUẦN) ← cửa sổ dòng + 3 pha, tính từ vị trí phát
ParagraphPointSampler (widgets/lyrics_effects) ← đọc RenderParagraph THẬT của chữ đang vẽ
LyricsEffectParticleField                      ← pool hạt + Float32List, không cấp phát mỗi frame
LyricsEffectPainter                            ← 2 lệnh drawRawPoints/dòng
LyricsEffectOverlay                            ← ticker + điều kiện chạy + fallback
KaraokeStyle.lyricsEffect                      ← lưu bền (khoá mới, mặc định plain)
KaraokeSettingsSheet                           ← 3 chip + ghi chú giảm chuyển động (8 locale)
```

**Vì sao lấy mẫu từ `RenderParagraph` đang vẽ** (không dựng `TextPainter` chép style): chữ trên màn hình đã layout bằng font/theme/text-scale/hướng chữ/bề rộng thật. Chép style là mở **hai nguồn sự thật** (lệch `DefaultTextStyle`, lệch ngắt dòng ⇒ hạt hội tụ vào chỗ không có chữ). Đọc đúng paragraph ⇒ hình chữ khớp tuyệt đối, kể cả tiếng Việt có dấu, Pāḷi/combining, CJK, RTL.

**Luồng thời gian (nguồn duy nhất = vị trí phát):**

| Pha | Khoảng | Hành vi |
|---|---|---|
| `converge` | `min(900 ms, 45 % độ dài dòng)` | hạt bay từ vòng ngoài vào **đúng điểm mẫu**, trễ riêng 0…0.45 nên không dồn cục; chữ từ 0.55 → 1.0 |
| `hold` | phần còn lại | hạt lượn biên độ ~1–2 px quanh điểm mẫu; chữ 1.0 |
| `disperse` | `min(700 ms, 32 % độ dài dòng)` | hạt toả ra + trôi lên + mờ dần |

* Pause ⇒ vị trí không đổi ⇒ khung hình không đổi ⇒ **không notify, không vẽ lại** (tiết kiệm pin). Nguồn phát chỉ báo vài trăm ms một lần, nên khi đang TIẾN có nội suy trần **400 ms**; đứng yên thì không nội suy.
* Seek lùi/tiến, đổi tốc độ, đổi bài: mọi thứ suy từ `position` ⇒ **không có sự kiện cũ được phát lại**, không timestamp giả.
* Thiếu mốc dòng kế (dòng cuối) ⇒ dùng 4 s dự phòng (kẹp trần 10 s), **không ghi vào dữ liệu LRC**.
* Mốc trùng/mốc lùi/cửa sổ < `minWindowMs` (480 ms) ⇒ **`null` ⇒ chữ thường**.

**Fallback (tất cả đều hiện chữ thường ĐẦY ĐỦ, không cắt chữ im lặng):** chế độ plain; `disableAnimations`/`accessibleNavigation`; `TickerMode` tắt (panel ẩn, route khác); app ở nền; `positionOf == null`; cửa sổ không hợp lệ/quá ngắn; render object không phải `RenderParagraph` (dòng đang bị icon/khối ẩn thay thế); dòng > `maxSampledCharacters` (320 ký tự); `getBoxesForSelection` rỗng (script/font lạ); ném exception khi lấy mẫu (bọc `try/catch`).

**Đom đóm tĩnh lặng:** **KHÔNG làm** ở lượt này — đúng câu "chỉ nếu rẻ và đủ test". Nó cần thêm một đường test riêng (nhấp nháy chậm, tương phản thấp) mà lượt này chưa có ngân sách kiểm; thà thiếu một tuỳ chọn còn hơn ship hiệu ứng không được kiểm.

---

## 3. Unicode / font / shaping và khả năng đọc

* Không vẽ lại chữ: chữ do Flutter vẽ như cũ ⇒ shaping, dấu kết hợp (Pāḷi/Devanagari/Sinhala), bidi, emoji ZWJ đều **không bị chạm**.
* Hạt chỉ vẽ THÊM trên `IgnorePointer` + `ExcludeSemantics` (không nuốt tap, không đọc lên TalkBack/VoiceOver). Văn bản, chọn từ, `Semantics(button:true)` của dòng, `HapticFeedback`, long-press copy, tap-để-seek **giữ nguyên**.
* Chữ không bao giờ mờ dưới **0.55** (sàn đọc) và **không có màu/chuyển động nào là cách duy nhất để hiểu lời**: `plain` luôn là mặc định và luôn có sẵn.
* Hạt lấy màu từ token: `AppColors.gold` (bụi) — không hardcode mã màu, không thêm `fontSize` mới dưới 11 sp (cổng `read_listen_understand_owner_requests_test.dart`).

## 4. Tác động tới cuộn / tô chữ / dịch song ngữ / text scale / panel ẩn

| Đường | Tác động |
|---|---|
| Cuộn & auto-follow | Lớp phủ bọc **bên trong** item, không đổi chiều cao item (Stack lấy kích thước theo đúng widget chữ) ⇒ `itemLeadingEdge/TrailingEdge`, `jumpTo/scrollTo`, tạm dừng follow 2 500 ms **không đổi**. |
| Tô từng từ (word highlight) | Không đổi: `RichText` + span giữ nguyên; lớp phủ chỉ vẽ trên nó. |
| Dịch song ngữ | Không đổi: khối Dịch vẫn là anh em của `mainLine` trong `Column`; hạt chỉ phủ `mainLine` (không phủ bản dịch) ⇒ bấm khối dịch để soi vẫn đúng. |
| `textScale` / cỡ chữ | Đổi cỡ chữ ⇒ paragraph layout đổi ⇒ `keyFor` (kích thước + nội dung + hướng chữ) đổi ⇒ **lấy mẫu lại**, cache cũ bị LRU đẩy ra. Không đoán theo `fontSize` khai báo. |
| Màn hẹp / panel compact | Tab Nghe tự dùng **mức nhẹ**: `maxParticles 420`, `sampleStep 9`, `maxSampledCharacters 220`; tab Hiểu dùng mức chuẩn 900/6.5/320. |
| Ẩn panel / rời màn / nền | `TickerMode` + `AppLifecycleState` + `dispose()` dừng ticker, `_resetField()` giải phóng đệm, `_sampler.clear()`, `_frames.dispose()`. |
| Bộ nhớ | Mỗi dòng giữ tối đa `maxParticles` hạt × (2 hoặc 4 float) + 6 float seed + 2 float đích ≈ **≤ 48 KB** ở mức chuẩn; cache điểm ≤ 8 mục, mỗi mục ≤ `maxPoints` `Offset`. |

## 5. Chi phí đo được / CHƯA đo được

**Đo được trong sandbox (không cần Flutter):** số file/dòng thêm, số lệnh vẽ mỗi khung hình (**2** `drawRawPoints`/dòng), số cấp phát mỗi khung hình (**0** — đệm `Float32List` tái sử dụng; chỉ `List<int>` cursor nhỏ trong `writeFrame`), số lần lấy mẫu mỗi dòng (**1**), trần hạt/cache (theo hằng số).

**CHƯA đo được — ghi rõ là chưa kiểm:** thời gian frame/jank, RAM thực, pin/tải trên máy tầm trung/yếu; **mục tiêu 60 fps KHÔNG phải kết quả sẵn có**. Sandbox này **không có Flutter/Dart SDK** ⇒ không chạy được `flutter analyze`, `flutter test`, không `flutter run` để đo. Cần: (a) CI chạy analyze + test; (b) QA máy thật Android tầm trung (DevTools: frame chart + memory) trước khi coi là đạt.

## 6. Tham số cấu hình (yêu cầu của thư: báo ngay trên PR)

| Tham số | Mức chuẩn | Mức nhẹ (tab Nghe compact) | Ghi chú |
|---|---:|---:|---|
| `maxParticles` | **900** | **420** | trần CỨNG; 800–1200 chỉ là giả thuyết của thư, đây là trần *cấu hình được* |
| `sampleStep` | **6.5** logic px | **9** | bước lưới điểm trong mỗi ô chữ |
| `maxSampledCharacters` | **320** | **220** | dài hơn ⇒ chữ thường |
| `minWindowMs` | **480** | 480 | ngắn hơn ⇒ chữ thường |
| `convergeFraction` / `disperseFraction` | 0.45 / 0.32 | 〃 | kẹp tuyệt đối 900 ms / 700 ms |

## 7. Đã chạy / chưa chạy (trung thực)

**Đã chạy trong sandbox (Python, không cần SDK):**

| Lệnh | Kết quả |
|---|---|
| `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-53-LISTEN-LYRICS-EFFECTS-001.md` | `OK: thư đúng dạng và mã còn nhận được.` (exit 0) |
| `python3 tool/hop_thu.py --nhan LISTEN-LYRICS-EFFECTS-001 --nhanh arena/f7d0db2d-in4up` | in hướng dẫn nhận; KANBAN là nam châm ⇒ chỉ thêm dòng AGENT-SYNC |
| `python3 tool/ma_viec_guard.py --check` | `OK: mã việc khớp lệnh` · 0 ĐỎ |
| `python3 tool/dart_glass_lint.py` | `1181 file lib/ · 0 lỗi` |
| `python3 tool/design_lint.py` | `không tái phát` (baseline giữ nguyên) |
| `python3 tool/generate_priority_native_pack.py` + `--check` | `4960 entry × 8 locale` khớp file sinh |
| `python3 scripts/check_commit_ready.py` | xem log ở PR (lint kính + số liệu README + pack i18n) |

**CI GitHub Actions — kết quả THẬT trên head `59a3ebb`** (sandbox không có SDK nên CI là oracle biên dịch):

| Workflow / job | Run | Kết quả |
|---|---|---|
| App Analyze — `Analyze full app (chỉ ERROR là fatal)` | **53022104180** | ✅ success (0 lỗi — gồm cả 3 tệp test mới) |
| App Analyze — `Rule 5 test — chrome UI không tiếng Việt` | 53022104180 | ✅ success |
| PR danh tính (mã việc + nhánh) | 53022104183 | ✅ success (thân PR khai `CON NHẬN … — nhánh …`) |
| Nam châm (chỉ cổng được ghi) | 53022104138 | ✅ success (không đụng README/KANBAN/workflow/pubspec) |
| Docs stats guard | 53022104172 | ❌ **đỏ có chủ ý** — số liệu README còn cũ vì README là nam châm; `Design guard` đã xanh vì đo trên bản tạm |

Chi tiết các run ở head trước (`5a55c59`) — cùng kết luận, để đối chiếu:

| Workflow | Run | Job/bước then chốt | Kết quả |
|---|---|---|---|
| App Analyze + Locale Test (wide oracle) | **53017491028** | `Analyze full app (chỉ ERROR là fatal)` | ✅ success (0 lỗi biên dịch — gồm cả 3 tệp test mới vì `flutter analyze` quét cả `test/`) |
| 〃 | 53017491028 | `Rule 5 test — chrome UI không tiếng Việt (locale ≠ vi)` | ✅ success (5 chuỗi mới không rò tiếng Việt) |
| Listen queue regression tests | **53017490852** | matrix `karaoke_view_test`, `karaoke_timing_test`, `karaoke_tabs_integration_test`, `read_listen_understand_owner_requests_test`… | ✅ success (6m17s) — không hồi quy karaoke/cuộn/2 trục phụ đề |
| Design guard | **53017490855** | design_lint + bảng tab + preview + **README stats trên bản tạm** | ✅ success |
| Read translation regression tests | **53017490912** | — | ✅ success |
| Deploy Flutter web | **53017490955** | build web | ✅ success (biên dịch cả bản web) |

**CHƯA chạy: 3 test MỚI.** `.github/workflows/*` là file nam châm (agent con không sửa) và matrix của `listen_queue_tests.yml` liệt kê từng tệp, **không tự nhặt tệp mới** ⇒ 3 tệp dưới đây mới chỉ được **biên dịch** (analyze xanh), **chưa được THI HÀNH**:

- `test/listen_lyrics_effect_timing_test.dart`
- `test/listen_lyrics_effect_sampler_test.dart`
- `test/listen_lyrics_effect_overlay_test.dart`

Muốn có kết quả thật thì HUB thêm 3 dòng vào matrix (xem §8.1). Cho tới lúc đó, mọi câu về "test xanh" của thư này chỉ đúng ở mức **biên dịch + các bộ test cũ liên quan**, KHÔNG phải "3 test mới đã đạt".

**Nợ kỹ thuật có sẵn, KHÔNG do nhánh này:** `python3 tool/generate_legacy_ui_fallbacks.py` **đỏ trên cây sạch** (`1081 reviewed overrides… vượt sàn 1068`). Đã kiểm bằng `git stash`: lỗi y hệt trước khi sửa. Không sửa (file `tool/*.py` là nam châm) — cần HUB/owner dọn. Nhánh này **không cần** file sinh đó vì chuỗi mới đã nằm trong `tool/priority_native_pack.json` (8 locale) và `AppUITranslations` fallback `en` từ chính pack.

## 8. Việc cần HUB quyết (không tự quyết)

1. **Nối test vào CI:** 3 tệp mới **chưa có trong matrix** nào (`.github/workflows/*` là nam châm). Đề nghị HUB thêm vào `listen_queue_tests.yml` matrix:
   - `test/listen_lyrics_effect_timing_test.dart` (THUẦN, vài giây — nên là GATE)
   - `test/listen_lyrics_effect_sampler_test.dart`
   - `test/listen_lyrics_effect_overlay_test.dart`
2. **Đổi thẻ KANBAN 📋 → 🔨/✅** và ghi SHA thật khi land (agent con không có quyền).
3. **QA máy thật** (Android tầm trung + iOS) cho Bụi vàng/Lá bay: jank, RAM, pin, cảm giác đọc; nhóm vào **beta chung**, không yêu cầu Owner tải bản riêng.
4. **Đom đóm tĩnh lặng**: nếu Owner vẫn muốn, cấp thêm ngân sách test (nó là biến thể của bụi nhưng cần đường kiểm riêng).

## 9. Đối chiếu từng dòng nghiệm thu của thư 53

| Yêu cầu nghiệm thu (thư 53) | Máy kiểm ở đâu | Trạng thái |
|---|---|---|
| Chuyển Thường ↔ hai preset | `listen_lyrics_effect_overlay_test.dart` (plain ⇒ không lớp phủ; goldDust/leafLetters ⇒ có painter) | có máy kiểm, **chưa thi hành trên CI** |
| Chọn lại và khôi phục cài đặt | 〃 nhóm `KaraokeSettingsProvider` (mặc định plain, đọc lại, giá trị lạ, update ghi khoá) | có máy kiểm, chưa thi hành |
| Tiếng Việt có dấu, Pāḷi/combining, CJK, emoji | `listen_lyrics_effect_sampler_test.dart` | có máy kiểm, chưa thi hành |
| Dòng dài/rỗng | 〃 (rỗng ⇒ `null`, > `maxCharacters` ⇒ `null`) + overlay test (dòng dài ⇒ chữ thường) | có máy kiểm, chưa thi hành |
| Fallback + semantics | overlay test (giảm chuyển động, `TickerMode` tắt, `enabled=false`, thiếu mốc, cửa sổ ngắn) — chữ vẫn `find.text` được | có máy kiểm, chưa thi hành |
| Đổi font/locale/khung/text scale | **một phần**: text scale có test (1.6× vẫn lấy mẫu); **khoá cache** đổi theo nội dung + kích thước + hướng chữ + tham số ⇒ đổi font/scale/khung là lấy mẫu lại. Đổi **font family** và **locale** chưa có cây kiểm riêng | thiếu máy kiểm cho font/locale |
| Pause/resume/seek lùi–tiến, đổi tốc độ/bài | `listen_lyrics_effect_timing_test.dart` (cùng vị trí ⇒ cùng khung hình; ngoài cửa sổ ⇒ `null`; đơn điệu theo thời gian) | có máy kiểm, chưa thi hành |
| Mốc thiếu/trùng, callback đến trễ | 〃 (`fromLine`: trùng/lùi ⇒ `null`; dòng cuối dự phòng; kẹp trần) | có máy kiểm, chưa thi hành |
| Scroll/ẩn/mở panel, nền, dispose không leak | **một phần**: `TickerMode` tắt có test; dispose được test gián tiếp (`pumpWidget(SizedBox)` sau mỗi ca có hiệu ứng). **Chưa** có ca riêng cho `AppLifecycleState.paused` | thiếu máy kiểm cho nền/dispose-explicit |
| Không lấy mẫu mỗi frame | overlay test: 10 khung hình nguồn phát tiến ⇒ `onSampled` vẫn **1** | có máy kiểm, chưa thi hành |
| Pool/cache có trần | sampler test (`cacheSize ≤ cacheLimit`), particle test (`count ≤ maxParticles`) | có máy kiểm, chưa thi hành |
| Số lần rebuild/độ nhớt | **chưa đo** — cần DevTools trên máy thật (sandbox không có SDK) | chưa kiểm |
| 60 fps máy tầm trung | **chưa đo** — mục tiêu, không phải kết quả | chưa kiểm |

## 10. File thay đổi

**Mới:** `lib/models/lyrics_effect_mode.dart` · `lib/services/lyrics_effect_timing.dart` · `lib/widgets/lyrics_effects/{paragraph_point_sampler,lyrics_effect_particle_field,lyrics_effect_painter,lyrics_effect_overlay}.dart` · `test/listen_lyrics_effect_{timing,sampler,overlay}_test.dart` · tài liệu này.

**Sửa (tối thiểu, không đổi hành vi mặc định):** `lib/providers/karaoke_settings_provider.dart` (+ `lyricsEffect`, khoá `karaoke_lyrics_effect`) · `lib/widgets/karaoke_settings_sheet.dart` (+ 3 chip) · `lib/widgets/karaoke_lyrics_line.dart` (+ 4 tham số, chỉ bọc khi `isActive && animated && có mốc`) · `lib/widgets/karaoke_transcript_view.dart` (+ 3 tham số, tính cửa sổ dòng) · 2 screen (truyền `effectMode` + `positionOf`) · `lib/screens/understand_mode/understand_provider.dart` (+ getter `position`) · `tool/priority_native_pack.json` + `lib/core/language/generated_priority_native_pack.dart` (5 chuỗi × 8 locale) · `docs/project/AGENT-SYNC.md` (1 dòng).

**Không đổi:** `pubspec.yaml`, `README*`, `KANBAN.md`, `MAILBOX.md`, workflow, `lib/ffi/**`, luồng Tipiṭaka, `LrcLine`/parser LRC.

**Số liệu README cần HUB ghi khi land** (agent con không sửa README — nam châm; CI `Design guard` đã xanh vì nó đo trên bản tạm): `1181` Dart files · `491,256` dòng · `641` file `*_test.dart`.
