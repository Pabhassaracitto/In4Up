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
| Chuyển Thường ↔ hai preset | `listen_lyrics_effect_overlay_test.dart` (plain ⇒ không lớp phủ; goldDust/leafLetters ⇒ có painter); chế độ đọc từ **một** nguồn `KaraokeStyle.lyricsEffect` | có máy kiểm, **chưa thi hành trên CI** |
| Chọn lại và khôi phục cài đặt | 〃 nhóm `KaraokeSettingsProvider` (mặc định plain, đọc lại, giá trị lạ, update ghi khoá) | có máy kiểm, chưa thi hành |
| Tiếng Việt có dấu, Pāḷi/combining, CJK, emoji | `listen_lyrics_effect_sampler_test.dart` | có máy kiểm, chưa thi hành |
| Dòng dài/rỗng | 〃 (rỗng ⇒ `null`, > `maxCharacters` ⇒ `null`) + overlay test (dòng dài ⇒ chữ thường) | có máy kiểm, chưa thi hành |
| Fallback + semantics | overlay test (giảm chuyển động, `TickerMode` tắt, `enabled=false`, thiếu mốc, cửa sổ ngắn) — chữ vẫn `find.text` được | có máy kiểm, chưa thi hành |
| Đổi font/locale/khung/text scale | **một phần**: text scale có test (1.6× vẫn lấy mẫu); **khoá cache** đổi theo nội dung + kích thước + hướng chữ + tham số ⇒ đổi font/scale/khung là lấy mẫu lại. Đổi **font family** và **locale** chưa có cây kiểm riêng | thiếu máy kiểm cho font/locale |
| Pause/resume/seek lùi–tiến, đổi tốc độ/bài | `listen_lyrics_effect_timing_test.dart` (cùng vị trí ⇒ cùng khung hình; ngoài cửa sổ ⇒ `null`; đơn điệu theo thời gian) **+** `listen_lyrics_effect_overlay_test.dart` nhóm «thời gian phát THẬT»: pause ngay sau khi tiến ⇒ khung hình ĐỨNG YÊN 8 khung hình, resume ⇒ chạy tiếp, seek lùi ⇒ theo vị trí mới; đổi tốc độ không đổi hợp đồng vì chỉ đọc `positionOf` | có máy kiểm, chưa thi hành trên CI |
| Mốc thiếu/trùng, callback đến trễ | 〃 (`fromLine`: trùng/lùi ⇒ `null`; dòng cuối dự phòng; kẹp trần) | có máy kiểm, chưa thi hành |
| Scroll/ẩn/mở panel, nền, dispose không leak | `TickerMode` tắt ⇒ chữ thường; **`AppLifecycleState.paused` ⇒ bỏ lớp phủ + dừng ticker, `resumed` ⇒ có lại NGAY** (ca riêng, `handleAppLifecycleStateChanged`); dispose: mỗi ca có hiệu ứng đều kết bằng `pumpWidget(SizedBox)` + `signal.dispose()` ⇒ listener/ticker không rò rỉ | có máy kiểm, chưa thi hành trên CI |
| Không lấy mẫu mỗi frame | overlay test: 10 khung hình nguồn phát tiến ⇒ `onSampled` vẫn **1** | có máy kiểm, chưa thi hành |
| Pool/cache có trần | sampler test (`cacheSize ≤ cacheLimit`), particle test (`count ≤ maxParticles`) | có máy kiểm, chưa thi hành |
| Số lần rebuild/độ nhớt | **chưa đo** — cần DevTools trên máy thật (sandbox không có SDK) | chưa kiểm |
| 60 fps máy tầm trung | **chưa đo** — mục tiêu, không phải kết quả | chưa kiểm |

## 10. File thay đổi

**Mới:** `lib/models/lyrics_effect_mode.dart` · `lib/services/lyrics_effect_timing.dart` · `lib/widgets/lyrics_effects/{paragraph_point_sampler,lyrics_effect_particle_field,lyrics_effect_painter,lyrics_effect_overlay}.dart` · `test/listen_lyrics_effect_{timing,sampler,overlay}_test.dart` · tài liệu này.

**Sửa (tối thiểu, không đổi hành vi mặc định):** `lib/providers/karaoke_settings_provider.dart` (+ `lyricsEffect`, khoá `karaoke_lyrics_effect`) · `lib/widgets/karaoke_settings_sheet.dart` (+ 3 chip) · `lib/widgets/karaoke_lyrics_line.dart` (+ `effectWindow`, `positionOf`, `playingOf`, `playbackSignal`, `effectBudget`; chế độ đọc từ `style.lyricsEffect` — **không** có tham số `effectMode` thứ hai) · `lib/widgets/karaoke_transcript_view.dart` (tính cửa sổ dòng, chuyển tiếp `playingOf`/`playbackSignal`) · 2 screen (truyền `positionOf` + `playingOf` + `playbackSignal` từ `UnderstandProvider`) · `lib/screens/understand_mode/understand_provider.dart` (+ `position`, `isPlaying`/`updatePlaying`) · `lib/providers/player_provider.dart` (bơm `PlaybackStatus.playing` vào `UnderstandProvider`) · `tool/priority_native_pack.json` + `lib/core/language/generated_priority_native_pack.dart` (5 chuỗi × 8 locale) · `docs/project/AGENT-SYNC.md` (1 dòng).

**Không đổi:** `pubspec.yaml`, `README*`, `KANBAN.md`, `MAILBOX.md`, workflow, `lib/ffi/**`, luồng Tipiṭaka, `LrcLine`/parser LRC.

**Số liệu README cần HUB ghi khi land** (agent con không sửa README — nam châm; CI `Design guard` đã xanh vì nó đo trên bản tạm): `1181` Dart files · `491,256` dòng · `641` file `*_test.dart`.

## 11. HUB rà 2027-01-02 — nguyên nhân gốc, cách sửa, ca kiểm mới

HUB **không nghiệm thu** bản `6bcea9f`. Máy dò tạm của HUB (`.github/workflows/thu53-pr419-probe.yml`, đã tự xoá sau khi chạy) chạy **42 ca**, **40 đạt / 2 đỏ**, run **53243290586** trên `arena/01a0251e-in4up@4c3a04d`:

| Ca | Dòng (bản `6bcea9f`) | Mong đợi | Thực tế |
|---|---:|---|---|
| `bật Bụi vàng ở dòng đang phát ⇒ có lớp phủ` | 311 | `true` | **`false`** |
| `dòng quá dài ⇒ chữ thường` | 263 | `false` | **`true`** |

### 11.1 Nguyên nhân gốc (lỗi SẢN PHẨM, không phải expectation)

1. **Hai nguồn sự thật cho chế độ hiệu ứng.** `KaraokeLyricsLine` nhận thêm tham số `effectMode` (mặc định `plain`) song song với `KaraokeStyle.lyricsEffect`. Ca kiểm đặt chế độ ở `style` ⇒ widget đọc tham số mặc định ⇒ `isActive && effectMode.isAnimated` sai ⇒ **không dựng lớp phủ**. Đây là lỗi thiết kế của chính nhánh này, không phải ca kiểm sai.
   **Sửa:** bỏ hẳn `effectMode` khỏi `KaraokeLyricsLine` và `KaraokeTranscriptView`; cổng duy nhất là `style.lyricsEffect.isAnimated`. Ghi chú "đừng dựng lại tham số thứ hai" nằm ngay tại chỗ khai báo.
2. **Nhánh lấy mẫu thất bại không dựng lại cây.** Ba chỗ (`không phải RenderParagraph`, `points` rỗng, `field == null`) chỉ bật cờ `_samplingFailed` mà **không `setState`** ⇒ painter cũ vẫn nằm trong cây ⇒ hiệu ứng "tắt một nửa" (dòng quá dài vẫn còn lớp phủ).
   **Sửa:** gom về một hàm `_failSampling()` = bật cờ + `_resetField()` + `_syncTicker()` + `setState` ⇒ tắt là **chữ thường đầy đủ**.
3. **Không có tín hiệu phát thật ⇒ suy pause sai.** `_effectivePosition` cộng "trôi" tới **400 ms** khi vị trí đứng yên, và `_syncTicker` chỉ khoá theo `_effectPossible` ⇒ sau pause hiệu ứng còn chạy tới 400 ms, ticker vẫn tick mỗi frame khi pause.
   **Sửa:** thêm tín hiệu THẬT `UnderstandProvider.isPlaying` (`updatePlaying`, do `PlayerProvider` bơm từ `PlaybackState.status == playing` ở cả `setUnderstandProvider` và `_onStateChanged`); overlay nhận `playingOf` + `playbackSignal` (một `Listenable`), `_shouldTick = _effectPossible && playing`; pause ⇒ `_stopTicker()` **giữ khung hình cuối** và **đóng băng tại đúng vị trí phát thật** (`_settleAtRealPosition`, bỏ phần trôi ≤400 ms để resume không giật lùi); resume ⇒ reset suy luận và chạy lại từ vị trí thật.

### 11.2 Sửa thêm cùng đợt (để pause/resume/lifecycle đáng tin)

- `didChangeAppLifecycleState`: xuống nền ⇒ `_resumed=false` ⇒ bỏ painter + dừng ticker; **quay lại ⇒ `setState`** để dựng lại NGAY (không có `InheritedWidget` nào đổi ở đó, thiếu `setState` là hiệu ứng tắt hẳn tới lần dựng lại ngẫu nhiên).
- `Listenable` được gắn/gỡ đúng chỗ: `didChangeDependencies`, `didUpdateWidget` (khi đổi instance), `dispose` ⇒ không rò rỉ listener, restart ticker không phụ thuộc việc cha có dựng lại.
- `_settleAtRealPosition` hoãn `notifyListeners` sang post-frame khi đang trong frame (tránh `markNeedsBuild` giữa build).

### 11.3 Ca kiểm thêm (24 ca trong `listen_lyrics_effect_overlay_test.dart`)

| Nhóm | Ca |
|---|---|
| Chế độ/fallback | Thường ⇒ không painter; Bụi vàng ⇒ painter + chữ vẫn `find.text`; Lá bay ⇒ đúng `mode`; giảm chuyển động; thiếu mốc; cửa sổ quá ngắn; text scale 1.6; `TickerMode` tắt; `enabled=false`; **thiếu `playingOf` ⇒ chữ thường (không đoán)**; dòng quá dài |
| Thời gian phát THẬT | **pause ngay sau khi tiến ⇒ khung hình đứng yên qua 8 khung hình**; resume ⇒ chạy tiếp; seek lùi ⇒ `overall` nhỏ hơn; chưa phát ⇒ có lớp phủ nhưng **không** có khung hình; **app xuống nền ⇒ bỏ lớp phủ + dừng, quay lại ⇒ có ngay và chạy tiếp** |
| `KaraokeLyricsLine` | mặc định plain; bật Bụi vàng qua `style` ⇒ có lớp phủ; dòng **không** phát ⇒ không lớp phủ |
| Lưu bền | mặc định plain; đọc lại `leaf_letters`; giá trị lạ ⇒ plain; `update` ghi khoá + giữ trục khác |

### 11.4 Trung thực: những gì CHƯA chạy

- **Chưa chạy lại 3 test trên SHA mới.** Sandbox không có Flutter SDK; workflow dò của HUB đã tự xoá nên 3 tệp chỉ được **biên dịch** (analyze) cho tới khi HUB bật lại máy dò **hoặc** thêm 3 dòng vào matrix `listen_queue_tests.yml`. **Không ca nào bị skip.**
- **Chưa đo** jank/fps/RAM trên máy thật (mục tiêu 60 fps vẫn là mục tiêu, không phải kết quả).
- Ba việc HUB nêu ở bình luận thứ hai (**toggle Thường ↔ preset + lyrics "sóng", waveform thật-vs-giả, đường seek giữa + gộp seek+play**) **chưa làm** trong commit này: chúng sửa cùng widget và cùng `PlayerProvider` nên theo đúng chỉ đạo "một nhánh, bàn ở #419" — đề xuất cắt thành 3 PR nhỏ nối tiếp trên chính nhánh này, thứ tự: (1) toggle có semantics + dừng ticker khi ẩn/pause (đã có sẵn tín hiệu phát), (2) đường seek giữa + chọn dòng bằng phím/trình đọc (chỉ UI, không auto-seek), (3) gộp `seek()`+`play()` thành một hành động có `_intentGeneration`/định danh nguồn, (4) waveform thật-vs-giả. Chờ HUB chốt thứ tự trước khi mở việc.

### 11.5 Bằng chứng CI sau khi sửa (số THẬT, head mới)

| Head | Run | Kết quả | Ghi chú |
|---|---|---|---|
| `4576523` | **53244635670** | ❌ **1 lỗi biên dịch của chính nhánh này**, lan ra ~15 job | `lyrics_effect_overlay.dart:249`: `Method 'sameAs' cannot be called on 'LyricsEffectFrame?'` — `LyricsEffectFrame.at()` trả `null` khi vị trí thật ra ngoài cửa sổ dòng. Đã sửa (`frame != null && …`, và cập nhật sang `null` để bầy hạt biến mất). Lỗi này không thể thấy trước trong sandbox vì **không có Flutter SDK**; CI là oracle và bắt được ngay lần biên dịch đầu. |
| `15b5b37` | **53245440127** | ✅ `Analyze full app (chỉ ERROR là fatal)` · ✅ `Rule 5` · ✅ `PLAN-039 — listen queue, playback races, data and controls` · ✅ `BETA-1.29.0 / L6` · ✅ `L9` · ✅ tất cả bộ test còn lại | 2 job còn đỏ (`Cabin Save test`, `Confirmed forms…`) **cùng một ca**: `test/cabin/cabin_vocab_bridge_test.dart:58` |

**Hai job đỏ còn lại KHÔNG liên quan nhánh này** — đây là "bom ngày" có sẵn trong kho:

- Ca kiểm kỳ vọng `merged.encounteredAt == DateTime(2027)` (tức `2027-01-01 00:00`), nhưng `VocabContext.mergeWith` lấy mốc **muộn hơn** và `context` được tạo bằng `DateTime.now()`. Ngày 2027-01-01 ca này **đỗ do trùng ngày**; từ 2027-01-02 nó **đỏ trên mọi nhánh**, không riêng nhánh này.
- Bằng chứng: `git diff 3b26520 HEAD -- test/cabin lib/models/vocab_context.dart` **rỗng**; ca kiểm đó vào kho từ `389ae9d` (2026-12-24).
- Đề nghị HUB sửa bằng **nguồn sự thật**, không nới kỳ vọng: dùng mốc cố định (ví dụ `DateTime.utc(2023, 5, 1)`) hoặc tiêm đồng hồ, để ca kiểm không phụ thuộc ngày chạy. Agent con **không sửa** vì ngoài phạm vi thư 53 và `test/cabin/**` không thuộc phần này.

**Vẫn CHƯA thi hành 3 tệp test mới** (không có workflow nào quét cả thư mục `test/`, mỗi matrix liệt kê từng tệp; `.github/workflows/*` là nam châm nên agent con không thêm được). Cần HUB **bật lại máy dò tạm** hoặc thêm 3 dòng dưới đây vào matrix `listen_queue_tests.yml`:

```yaml
- test/listen_lyrics_effect_timing_test.dart      # THUẦN, nên là GATE
- test/listen_lyrics_effect_sampler_test.dart
- test/listen_lyrics_effect_overlay_test.dart     # 24 ca, có ca pause/nền/seek
```

## 12. Bổ sung theo HUB rà 2027-01-02 (lần 2) — đường seek giữa, gộp seek+play, sóng thật/ước lượng

HUB (bình luận tổng hợp + bảng theo dõi beta, mốc `dcd816c4` = 50 %) yêu cầu: ba test hiệu ứng phải được **chạy lại trên head mới**; xử lý pause/ticker; bổ sung **center seek + play an toàn** và **sóng thật/placeholder**; kiểm **tương tác** với phần đã có, không chỉ source-scan; và cảnh báo "đừng lặp lại sự cố Sara" ⇒ phải đối chiếu **trước → sau** từng chức năng, cửa vào, mặc định, dữ liệu, cài đặt.

### 12.1 Đối chiếu TRƯỚC → SAU (không vô tình ẩn hay đổi mặc định)

| Chức năng / cửa vào | Trước | Sau | Ai bị ảnh hưởng |
|---|---|---|---|
| Hiệu ứng lời (tab Nghe + tab Hiểu) | không có | **mặc định Thường**; 3 chip trong "Tuỳ chỉnh" (`karaoke_lyrics_effect`) | bật là lựa chọn của người dùng, không tự bật |
| Bấm một dòng lời ở tab Nghe | seek, **không** phát | **y nguyên** | — |
| Bấm một dòng lời ở tab Hiểu | mở bảng soi câu (+ seek nếu khác dòng đang phát) | **y nguyên** — tab Hiểu **không** nhận đường seek giữa | — |
| Đường seek giữa (tab Nghe) | không có | **mới**, chỉ hiện khi bật (`centerSeekEnabled: true` ở tab Nghe); **cuộn không bao giờ tự seek** | màn khác không đổi vì mặc định `false` |
| Nút "về dòng đang phát" | không có | **mới**, chỉ hiện khi người dùng **tắt** bám dòng VÀ màn bật `showReturnToCurrent` (chỉ tab Nghe) | tab Hiểu không đổi |
| Cuộn lời | tự bám dòng sau 2,5 s (drag/mouse wheel/bàn phím/fling) | **y nguyên** — đếm lại 2,5 s vẫn chỉ sau khi cuộn kết thúc | — |
| Sóng âm | hiển thị sóng **giả** khi thiếu file/lỗi giải mã, không phân biệt | vẫn hiển thị cùng dữ liệu (**mặc định không đổi**) nhưng có nhãn "Sóng ước lượng" + nguồn `placeholder` phơi ra cho UI/log | không mất dữ liệu nào |
| Đổi bài | giữ sóng bài CŨ tới khi bài mới trích xong | **xoá ngay** dữ liệu bài cũ khi bắt đầu tải bài mới (`source = none`) | đúng ý "sóng phải thuộc bài đang phát"; nếu trích bài mới lỗi ⇒ nhãn ước lượng |
| `PlayerProvider.seek()` | chuyển tiếp `_audioService.seek` | **y nguyên** | — |
| `PlayerProvider.seekAndPlay()` | không có | **mới**: một generation + so khớp định danh nguồn cho cả cặp seek→play | chỉ tab Nghe dùng (nút giữa) |
| Cài đặt / khoá SharedPreferences | `karaoke_lyrics_effect` | **y nguyên**, không thêm khoá | — |
| Cờ build / quyền / pubspec | — | **không thêm** | — |
| A–B, hàng đợi, phát nền | — | `seekAndPlay` **không** xoá vùng A–B, không đổi thứ tự hàng đợi, không đụng `_wantsPlayback` ngoài đúng lượt | có test |

### 12.2 Mã mới

- `lib/models/waveform_source.dart` — `WaveformSource { none, real, placeholder }` + `isReal/isPlaceholder`.
- `lib/services/lyrics_center_seek.dart` — luật THUẦN: `VisibleLyricEdge`, `nearestIndex` (dòng chứa đường giữa thắng; dòng cao bị cắt vẫn hợp lệ; hoà ⇒ dòng phía sau, tất định), `seekTargetFor` (mốc 0 ms ⇒ `null` — **không đoán**; mốc trùng ⇒ mốc đầu cụm).
- `WaveformProvider`: `source`/`hasRealData`/`isPlaceholder`, trần cứng `maxSamples = 4000`, xoá dữ liệu khi đổi bài, tiêm `extractor` để test thuần (mặc định vẫn chạy trong `Isolate.run`), mọi nhánh giả dữ liệu giờ trả `real: false`.
- `PlayerProvider.seekAndPlay(position, {expectedSource})` — chống "play cũ đè pause/đổi bài".
- `KaraokeTranscriptView`: `centerSeekEnabled` (mặc định **false**), `onCenterSeek`, `showReturnToCurrent` (mặc định **false**), đường giữa `IgnorePointer` + nút 44×44 có `Semantics(button)` + `FocusableActionDetector` (Enter/Space), `HitTestBehavior.translucent` để **không** giành cử chỉ cuộn.
- Màn Nghe: bật đường giữa + nút về dòng đang phát; nhãn "Sóng ước lượng" khi `waveform.isPlaceholder`; 3 chuỗi mới × 8 locale (`tool/priority_native_pack.json` → 4963 entry).

### 12.3 Test hành vi thêm (không phải source-scan)

| Tệp | Số ca | Nội dung |
|---|---:|---|
| `test/listen_lyrics_center_seek_test.dart` | 12 | dòng chứa đường giữa; dòng cao bị cắt; dòng thường thắng dòng cao; gần nhất khi không chứa; **hoà ⇒ tất định** (đảo đầu vào không đổi kết quả); dòng không hợp lệ; rỗng; mốc thật; mốc 0 ms ⇒ không seek; mốc trùng ⇒ mốc đầu cụm; ngoài phạm vi |
| `test/listen_waveform_source_test.dart` | 7 | mặc định `none` + `displayWaveform` **không đổi**; `real`; `placeholder`; extractor ném lỗi ⇒ `placeholder`; trần `maxSamples`; **đổi bài xoá dữ liệu cũ ngay**; **bài cũ về muộn không ghi đè bài mới** |
| `test/listen_seek_and_play_test.dart` | 8 | seek+play thật (fake `AudioPlaybackPort`); **pause chen giữa ⇒ không phát**; **đổi bài chen giữa ⇒ không phát nhầm**; không nguồn; kẹp âm/vượt độ dài; `expectedSource` lệch; **không xoá A–B** |
| `test/karaoke_center_seek_widget_test.dart` | 7 | mặc định tắt ⇒ không đường/nút; bật ⇒ nút 44×44 + bấm gọi **đúng một lần**, không giả làm bấm dòng; **cuộn không seek**; mốc 0 ms ⇒ không gọi; tắt bám dòng ⇒ nút quay về hoạt động; bật bám dòng ⇒ không có nút; **tương tác: Bụi vàng + nút giữa cùng lúc** |

### 12.4 Trung thực: chạy được gì, chưa chạy được gì

- **Chạy được trong sandbox (Python, không cần SDK):** `design_lint` (0 lỗi) · `dart_glass_lint` (1183 file, 0 lỗi) · `ma_viec_guard --check` (0 ĐỎ) · `generate_priority_native_pack --check` (**4963 entry × 8 locale**, khớp file sinh).
- **KHÔNG chạy được `flutter test`:** sandbox không có Flutter/Dart SDK. `.github/workflows/*` là **nam châm** (agent con không sửa), mỗi job liệt kê từng tệp nên **không tự nhặt** 7 tệp trên. Máy dò tạm của HUB (`thu53-pr419-probe.yml`, run 53243290586) **đã bị xoá** sau khi chạy.
  ⇒ Cần HUB bật lại máy dò (hoặc thêm 3 dòng vào `matrix` của `listen_queue_tests.yml`). Danh sách đầy đủ để chạy một lượt: `listen_lyrics_effect_timing_test.dart`, `listen_lyrics_effect_sampler_test.dart`, `listen_lyrics_effect_overlay_test.dart`, `listen_lyrics_center_seek_test.dart`, `listen_waveform_source_test.dart`, `listen_seek_and_play_test.dart`, `karaoke_center_seek_widget_test.dart`.
- **Chưa đo** jank/fps/RAM trên máy thật; QA gom vào **một beta tổng hợp** (HUB điều phối), không yêu cầu Owner thử nhánh riêng.

### 12.5 Rủi ro còn lại (nói trước, không giấu)

1. **Chưa có chứng cứ test chạy** cho 7 tệp trên head này — mới là biên dịch (analyze) nếu CI xanh. Không claim "đã đạt".
2. **Nút giữa chiếm 44×44 ở mép phải** ngay trên danh sách lời: đã dùng `HitTestBehavior.translucent` để kéo dọc vẫn cuộn được, nhưng một cú bấm vào đúng vùng đó sẽ phát dòng giữa **thay vì** bấm dòng lời. Nếu HUB thấy vướng, có thể đổi sang chỉ-trong-khi-cuộn hoặc đặt nút ra ngoài danh sách.
3. **Đường seek giữa chỉ ở tab Nghe.** Tab Hiểu giữ tap = soi câu (đúng chỉ đạo) nên hai tab hành xử khác nhau — cố ý, đã ghi ở trên.
4. **Sóng ước lượng vẫn được vẽ** (chỉ thêm nhãn + nguồn), chưa ẩn hẳn: ẩn hẳn sẽ làm trống vùng sóng ở mọi máy thiếu file, đổi mặc định cũ. Nếu HUB muốn ẩn, đó là một dòng trong `_buildWaveform`.
5. **`seekAndPlay` chưa thay `seek()` ở các chỗ khác** (thanh tiến trình, kéo sóng, A–B): chúng vẫn `seek()` thuần như trước ⇒ hành vi cũ nguyên vẹn.

### 12.6 Bằng chứng CI cho phần bổ sung (số THẬT)

| Head | Run | Kết quả |
|---|---|---|
| `f087f10` | **53304782706** | ❌ `Analyze full app` — **1 lỗi biên dịch trong tệp test mới**: `Target of URI doesn't exist: package:in4up/services/recent_audio_service.dart` (lớp nằm ở `lib/screens/listen_mode/services/`). Toàn bộ `lib/` (đường seek giữa, `seekAndPlay`, `WaveformSource`) **biên dịch sạch** ngay ở run này. Đã sửa. |
| `29ce936` | **53305388708** | ✅ `Analyze full app (chỉ ERROR là fatal)` · ✅ `Rule 5 test — chrome UI không tiếng Việt` · ✅ `PLAN-039 — listen queue, playback races, data and controls` · ✅ `web-build-validation` · ✅ mọi job khác — trừ 2 job dưới |

Hai job còn đỏ **vẫn là "bom ngày" cabin** đã báo ở §11.5 (`cabin_vocab_bridge_test.dart:58` so `DateTime(2027)` = 01/01 với `DateTime.now()`): `analyze-and-locale-test → Cabin Save test (CABIN-SAVE-001)` và `vocabulary-form-regressions → Confirmed forms, phrase classification and save UI`. **Không liên quan nhánh này** (`git diff` vùng `test/cabin`, `lib/models/vocab_context.dart` rỗng).

**Vẫn chưa có chứng cứ THI HÀNH cho 7 tệp test hành vi** (tất cả mới ở mức *biên dịch* nhờ `flutter analyze` quét `test/`). Cần HUB bật lại máy dò hoặc thêm vào matrix — đó là điểm chặn duy nhất còn lại của phần bổ sung này.

## 13. Sửa 5 cạnh tranh chấp HUB nêu khi quét `3f965c11`

HUB nối CI tạm **7 tệp test** trên đúng `3f965c11969ece1391ee4f2bfc233faad7761318` và rà độc lập, nêu 5 cạnh chưa được bảo vệ. Từng điểm sửa ở TẦNG SẢN PHẨM, test chỉ khoá lại hành vi (không nới kỳ vọng để che lỗi).

### 13.1 `WaveformProvider` — đua theo SỐ HIỆU YÊU CẦU

- Thêm `_requestGeneration` (tăng mỗi `loadWaveform`/`reset`/`dispose`) + `_disposed`.
- `_isCurrentRequest(generation, path)` kiểm **cả ba**: chưa dispose, đúng số hiệu, đúng path — ghi state chỉ khi yêu cầu còn hiệu lực. Trình tự **A₁ → B → A₂** (A₂ cùng path A₁) giờ không còn ghi đè/sai `_isLoading`: A₁ và B về muộn đều bị loại.
- `dispose()` tăng số hiệu ⇒ callback về sau **không** `notifyListeners()` trên object đã dispose.
- `reset()` tăng số hiệu + đặt `_isLoading = false`, `_source = none` ⇒ yêu cầu đang treo không ghi vào state mới.
- Mỗi yêu cầu MỚI bắt đầu ở `_source = none`, `_waveformData = []` ⇒ **không gắn nhãn real/placeholder của dữ liệu cũ khi đang tải**.

### 13.2 `_cap` → `_resample`: giảm mẫu ĐỀU trên toàn file

- Bỏ `sublist(0, 4000)` (cắt cụt chỉ giữ phần đầu rồi trải trên **toàn** duration ⇒ lệch thời gian, mất đoạn cuối).
- `_resample(samples, limit)`: chia cả file thành `limit` khoảng đều, giữ **peak** mỗi khoảng ⇒ xung ở ĐẦU/GIỮA/CUỐI đều sống.
- Hợp đồng dữ liệu: bỏ mẫu **không hữu hạn** (NaN/∞), kẹp `0..1`; nếu không còn mẫu dùng được ⇒ `placeholder` (không giả là thật); nguồn `real` chỉ khi có mẫu thật dùng được.

### 13.3 `seekTargetFor` — `[00:00.00]` là mốc HỢP LỆ

- Trước: từ chối mọi `Duration.zero` ⇒ **chặn seek về đầu bài** (sai). Sau: chỉ từ chối mốc **âm**.
- `LrcLine.timestamp` là **non-nullable** ⇒ model hiện **không phân biệt** được "dòng không có mốc" với "mốc 0 thật". Chọn tôn trọng mốc 0 thật (không bịa mốc). Muốn phân biệt triệt để phải thêm **provenance** vào `LrcLine` (gói `in4up_stt`) — đổi hợp đồng dùng chung nên **cần HUB duyệt**, chưa làm.

### 13.4 `seekAndPlay` — lệnh mới nhất thắng ở tầng player

- Thêm `_seekEpoch`, tăng ở **mọi** `seek()` (kể cả kéo thanh/sóng) và ở chính `seekAndPlay`.
- `seekAndPlay` kiểm `_seekEpoch` sau **từng** `await` ⇒ một `seek()` khác chen giữa (kéo thanh) huỷ lệnh cũ, không phát sai mốc.
- Cố ý **không** tăng `_intentGeneration` trong `seek()`: seek bị gọi liên tục khi kéo, tăng generation ở đó sẽ vô hiệu hoá cả nạp bài/loop/lưu vị trí ⇒ đổi hành vi seek thường.
- Bọc `seek`/`play` trong `try/catch` ⇒ lỗi native trả `false`, không ném ra UI.
- **Giới hạn nói thật:** guard sau `await` chỉ chặn được tác dụng phụ **tầng Dart**. Nếu `play()` đã gọi và đang chờ, tác dụng phụ **native** (thiết bị đã phát) **không rút lại được**; test ghi nhận đúng điều đó.

### 13.5 Nút giữa — kéo bắt đầu TRÊN hitbox 44×44

- Sửa thật: phần VẼ của nút (icon + khung) nằm trong `IgnorePointer`. Trước đây icon tự ăn hit test ⇒ `HitTestBehavior.translucent` **không** chuyển được cử chỉ xuống danh sách (đúng nghi ngờ của HUB).
- Test mới dùng `tester.startGesture(tâm nút)` + `moveBy` ⇒ phải **cuộn được** và **không** phát dòng giữa; bấm (tap) vẫn thắng arena (nút ở trên, add trước) nên **không** kích hoạt tap của dòng lời bên dưới.

### 13.6 Test thêm cho 5 cạnh (tổng +15 ca)

| Tệp | Ca mới |
|---|---|
| `listen_waveform_source_test.dart` (13 ca) | xung ĐẦU/GIỮA/CUỐI sống qua giảm mẫu; NaN/∞ bị loại + kẹp 0..1; toàn NaN ⇒ placeholder; nguồn `none` khi đang tải bài khác; **A₁→B→A₂ cùng path**; `reset()` giữa lúc chờ; `dispose()` giữa lúc chờ |
| `listen_seek_and_play_test.dart` (11 ca) | `seek()` khác chen giữa ⇒ không phát + mốc mới thắng; pause chen ĐÚNG lúc `play` đang chờ (ghi nhận native đã gửi); seek ném lỗi ⇒ `false`; bài đã hoàn tất ⇒ phát lại được |
| `karaoke_center_seek_widget_test.dart` (8 ca) | **kéo bắt đầu trên hitbox nút** ⇒ cuộn được, không phát; mốc 0 ms bấm ⇒ **có** phát (mốc hợp lệ) |
| `listen_lyrics_center_seek_test.dart` (13 ca) | mốc 0 hợp lệ ⇒ trả `Duration.zero`; mốc âm ⇒ `null` |

**Vẫn chưa có chứng cứ THI HÀNH** cho bất kỳ tệp nào ở trên (sandbox không có Flutter SDK; workflows là nam châm, máy dò do HUB bật). Không claim xanh.

### 13.7 Bằng chứng CI cho lượt sửa 5 cạnh

| Head | Run | Kết quả |
|---|---|---|
| `e0bac00` | **53312803194** | ✅ `Analyze full app (chỉ ERROR là fatal)` · ✅ `Rule 5 test — chrome UI không tiếng Việt` · ✅ `PLAN-039 — listen queue, playback races, data and controls` · ✅ `web-build-validation` · ✅ `vocabulary-tools`, `mlkit-language-regressions`, `review-audio-regressions`, `knowledge-regressions`, `around-me-native` |
| 〃 | 〃 `analyze-and-locale-test → Cabin Save test (CABIN-SAVE-001)` · `vocabulary-form-regressions` | ❌ **chỉ** "bom ngày" `test/cabin/cabin_vocab_bridge_test.dart:58` (`DateTime(2027)` = 01/01 vs `DateTime.now()`), đã báo từ §11.5 — không liên quan nhánh này |

`flutter analyze` quét cả `test/` ⇒ 4 tệp test của phần này (và 3 tệp hiệu ứng) **biên dịch sạch** trên `e0bac00`. **Chưa thi hành** bất kỳ ca nào (không có SDK trong sandbox; workflows là nam châm). Máy dò tạm HUB dựng cho `3f965c1` **không bao trùm** các commit sau ⇒ cần chạy lại trên `e0bac00` (hoặc SHA mới nhất) với danh sách 7 tệp đã nêu ở §12.4.
