# Đọc / Viết / Ôn tập / Widget — mô hình trình bày & đề xuất

**Trạng thái:** ĐÃ TRIỂN KHAI ĐỦ §1–§6.
**Base:** `arena/01a0251e-in4up` @ `382438c` (đã rebase)
**Ngày:** 2026-11-24

## Bảng đối chiếu: điều đã hứa → điều đã làm

| Mục | Mã việc | Trạng thái | Chỗ sửa |
|---|---|---|---|
| §1 Nút Dịch 3 trạng thái | `READ-TRANSLATE-003` | ✅ | `read_bottom_dock.dart` (`_DockIcon.badgeColor`, `.underline`, `_DockBadge`) |
| §3 Transcript 2 icon + 3 mức mờ | `WRITE-TRANSCRIPT-001` | ✅ | `write_studio_widgets.dart` (`TranscriptCard`, `TranscriptVisibility`), `write_studio_screen.dart` |
| §4 «Hiện đáp án» chấm + diff tại chỗ | `WRITE-FEEDBACK-001` | ✅ | `write_studio_widgets.dart` (`AnswerDiffView`), `write_studio_screen.dart` |
| §4 Cloze: badge tự báo đúng/sai | `WRITE-FEEDBACK-002` | ✅ | `BlankInlineBadge.userAnswer` |
| §5 Mini player không đè nav | `SHELL-MINI-002` | ✅ | `main_shell.dart` (`_buildShellMiniPlayer`, `bottomNavigationBar: Column`) |
| §2 Viết: Luyện dịch | `WRITE-TRANSLATE-001` | ✅ | `WritingTaskType.translate` · `_buildTranslationCard` · `TranslationExerciseResult` |
| §6 Widget thêm từ + IPA tự điền | `WIDGET-ADDWORD-001` | ✅ | `quick_bar.xml` (`btn_add_word`) · `QuickBarWidgetProvider.kt` · `QuickAddWordSheet` · `MainActivity.sharedPlainText` |

**Test canh giữ:** `test/read_mode/write_feedback_transcript_test.dart` (23 pin) ·
`test/read_mode/write_translate_exercise_test.dart` (13 pin) ·
`test/home_widgets/quick_add_word_contract_test.dart` (13 pin, gồm pin Kotlin/XML).
**Đính chính quan trọng:** câu hỏi số 3 ở §8 là **lo vô căn cứ** — xem §1.4.

Mỗi mục dưới đây: **(A) Hiện trạng tôi đo được trong mã** → **(B) Mô hình đề
xuất có sơ đồ** → **(C) Vì sao** → **(D) Rủi ro**.

---

# 1. Nút Dịch — "tổng hợp linh hoạt" như bạn mô tả

Bạn nói đúng và tôi đã hiểu sai hướng. Tôi đề xuất **bỏ ý định bỏ nút**, thay
bằng một nút **3 trạng thái thích ứng** đúng như bạn mô tả.

## 1.1 Hiện trạng

```dart
// read_bottom_dock.dart:169
tooltip: 'Dịch',
onTap: () => tp.setTranslationDisplayMode(
  tp.showTranslation ? hidden : stackedBelow,
),
```

Nút chỉ **bật/tắt hiển thị**. Nếu tài liệu chưa được dịch → bấm không thấy gì.
Nhấn giữ = "làm mờ để luyện nghe" — **không có dấu hiệu nào**.

## 1.2 Mô hình: máy trạng thái 3 bước

```
        ┌──────────────────────────────────────────────┐
        │   NÚT DỊCH — quyết định bằng TRẠNG THÁI       │
        └──────────────────────────────────────────────┘

  Trạng thái          Nút hiển thị            Bấm → xảy ra
  ────────────────────────────────────────────────────────────────
  A. Chưa có bản dịch  ┌──────────┐           DỊCH + HIỆN
     (chưa từng dịch)  │ 🌐 Dịch  │  ●          (1 chạm = 2 việc)
                       └──────────┘
                        màu jade sáng

  B. Đã dịch nhưng ẩn  ┌──────────┐           HIỆN
                       │ 🌐 Dịch  │  ○          (tức thì, không
                       └──────────┘             gọi lại engine)
                        màu trung tính

  C. Đang hiện         ┌──────────┐           ẨN
                       │ 🌐 Dịch  │  ●          (giữ bản dịch
                       └──────────┘             trong bộ nhớ)
                        jade + gạch chân
```

**Quy tắc ngầm định (đây là phần "thông minh"):**

| Tình huống | Hành vi |
|---|---|
| Chưa có bản dịch, bấm | Dịch **cả tài liệu** + hiện ngay (có progress trên header) |
| Đã có, đang ẩn, bấm | Hiện **tức thì** — không gọi engine lại |
| Đang hiện, bấm | Ẩn, **giữ cache** để bấm lại là hiện ngay |
| Đang hiện, **nhấn giữ** | Chuyển sang "chế độ luyện nghe": mờ bản dịch nhưng chạm vào từng dòng thì hiện |
| Chưa dịch, **nhấn giữ** | Dịch + hiện + bật chế độ luyện nghe |

> Điểm khác biệt cốt lõi: **một nút, nhưng phản hồi theo ngữ cảnh.** Người dùng
> không phải nhớ "bây giờ bấm sẽ ra gì" — chỉ cần biết nút này là về bản dịch.

## 1.3 Nút phải tự nói trạng thái — không chỉ đổi màu

Màu một mình không đủ (người mù màu, ánh sáng ngoài trời). Thêm **huy hiệu nhỏ**:

```
   Chưa dịch        Đã dịch, ẩn         Đang hiện
  ┌────────┐       ┌────────┐         ┌────────┐
  │   🌐   │       │   🌐   │         │   🌐   │
  │  Dịch  │       │  Dịch  │         │  Dịch  │
  └────────┘       └────────┘         └────────┘
                    ▁▁▁▁▁▁▁▁           ▔▔▔▔▔▔▔▔
                    gạch mảnh           gạch đậm
                    (có bản dịch)       (đang bật)
```

- **Có gạch chân** = đã có bản dịch trong bộ nhớ.
- **Gạch đậm** = đang hiển thị.
- Nếu đang dịch: gạch chạy như progress bar rất mảnh.

## 1.4 Rủi ro — ĐÍNH CHÍNH (bản trước tôi nói sai)

Bản thảo luận trước tôi viết *"đổi hành vi nút sẽ phá test
`apple_hig_5slot_controls_test`"*. **Sai.** Tôi đã đọc lại cả 9 file test có
chạm tới `read_bottom_dock.dart`:

| File test | Kiểm gì về nút Dịch |
|---|---|
| `apple_hig_5slot_controls_test.dart` | Chỉ `dock.contains("Key('read-bottom-dock-translate')")` — **có nút tồn tại**. Cả file có **0** lần chữ `onTap`. |
| `read_ui_120_contract_test.dart` | Chỉ `smart_playback_bar.dart` (`unawaited(tp.translateAll())`). Không đụng dock. |
| `psrc_235 / 236 / 238 / 239` | Nhãn panel, nhóm cài đặt, cụm `ReadDisplayControls`. Không đụng nút Dịch. |
| `glass_sync_sara_jade_test`, `read_ui_121` | Contract kính / nhãn `IPA`. Không đụng. |
| `read_listen_speak_navigation_audit` | Chip về thư viện. Không đụng. |

⇒ **Không file nào khoá `onTap` của nút Dịch, không file nào đếm số `_DockIcon`,
không file nào pump `ReadBottomDock` thật.** Đổi hành vi 3 trạng thái **không phá
test hiện có**. Rủi ro thật xuống **Thấp**.

### Cái thật sự cần thêm

1. **State:** `translatedLineCount` đã có sẵn
   (`text_provider_translation.dart:516`, đếm dòng có `translation` không rỗng và
   đúng ngôn ngữ đích). Không cần thêm field — dùng
   `tp.translatedLineCount > 0` làm cờ "đã dịch".
2. **Huy hiệu:** `_DockIcon` **đã có sẵn tham số `badge`**
   (`read_bottom_dock.dart:1051`) — hôm nay chỉ nút `•••` dùng để đếm segment.
   Huy hiệu trạng thái dùng lại đúng tham số này, không thêm API.
3. **Test mới** (thuần Dart, không cần Flutter): pin 3 nhánh onTap trong
   `read_bottom_dock.dart` — sẽ viết trong cùng PR.

### Một điểm luật cần biết trước

`read_bottom_dock.dart:19` ghi: *"Không tự gọi `translateAll()` — phát đi qua
`startReadPlayback` (P0)"*. Đó là quy ước **trong comment**, không phải test.
Nếu trạng thái **Chưa dịch** mà bấm Dịch phải **dịch ngay**, ta cần gọi
`unawaited(tp.translateAll())` từ dock — tức là **đảo quy ước này**. Tôi cho là
nên đảo, vì lý do P0 (Play không bị chặn) vẫn nguyên: `translateAll` vốn không
await. Nhưng nếu bạn muốn giữ tuyệt đối, phương án B là trạng thái "Chưa dịch"
chỉ **bật khung rỗng + gọi dịch** qua controller, không đụng dock.

---

# 2. Viết → Bổ sung "Luyện dịch"

## 2.1 Hiện trạng

5 dạng (`_WriteExerciseType`): `Chép` · `Điền từ` · `Chọn đáp án` ·
`Viết lại ý` · `Tóm tắt ngắn`.

Không có dạng nào **luyện dịch** — dù app có engine dịch offline tốt nhất trong
các tính năng.

## 2.2 Mô hình đề xuất — thêm dạng thứ 6: "Luyện dịch"

```
┌──────────────────────────────────────────────────────────┐
│  Chọn bài tập                                             │
│  ┌──────┐ ┌────────┐ ┌────────┐ ┌────────┐ ┌──────┐    │
│  │ Chép │ │ Điền từ│ │Chọn đáp│ │Viết lại│ │Dịch  │◄── │
│  └──────┘ └────────┘ │  án    │ │   ý    │ └──────┘    │
│                       └────────┘ └────────┘   MỚI        │
└──────────────────────────────────────────────────────────┘
```

**Hai chiều, chọn trong card:**

```
┌───────────────────────────────────────────────────────────┐
│  🌐 Luyện dịch                            [Việt → Anh ▾] │
│                                                           │
│  Câu gốc:                                                 │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ Con cáo nâu nhanh nhẹn nhảy qua con chó lười.       │ │
│  └─────────────────────────────────────────────────────┘ │
│                                                           │
│                                    🔊  ◐                 │
│                       (nghe câu gốc)  (mờ/ẩn câu gốc)    │
│                                                           │
│  Bản dịch của bạn:                                        │
│  ┌─────────────────────────────────────────────────────┐ │
│  │                                                     │ │
│  └─────────────────────────────────────────────────────┘ │
│                                                           │
│              [ Kiểm tra ]      [ Câu khác ]               │
└───────────────────────────────────────────────────────────┘
```

**Khi chấm — so sánh 2 bản dịch, không chỉ đúng/sai:**

```
┌───────────────────────────────────────────────────────────┐
│  ✓ 82%  — Sát nghĩa                        [Chi tiết ▾]   │
│                                                           │
│  Bạn viết:  The quick brown fox jumps over the lazy dog.  │
│  Đáp án:    The quick brown fox jumps over the lazy dog.  │
│              ▔▔▔▔▔▔▔▔▔▔▔▔                                  │
│  (từ khác biệt được tô màu — hover để xem gợi ý)          │
│                                                           │
│  💡 "nhảy qua" → "jumps over" — giới từ đi kèm động từ     │
│                                                           │
│  [ Lưu cụm ]  [ Nghe đáp án ]  [ Thử lại ]                │
└───────────────────────────────────────────────────────────┘
```

**Ba mức phản hồi (quan trọng — xem thêm mục 5):**

| Mức | Điều kiện | Hiển thị |
|---|---|---|
| Tốt | ≥ 85% | "Rất sát nghĩa" + chỉ từ khác biệt |
| Gần | 60–84% | Từ khác biệt + 1 gợi ý ngữ pháp/giới từ |
| Cần cố | < 60% | Hiện đáp án đầy đủ + nghe + lưu cụm |

## 2.3 Vì sao đáng làm

- Người học "luyện dịch" là nhu cầu **phổ biến nhất** khi học ngoại ngữ, và app
  đã có `TranslationService` offline → chi phí gần như bằng 0.
- Hai chiều (Việt→Anh, Anh→Việt) khó khác nhau hoàn toàn: chiều *ra* (Việt→Anh)
  khó hơn nhiều và cần cho người Việt học tiếng Anh.
- So sánh **bản dịch của người dùng với bản dịch máy** là cách đánh giá rẻ, không
  cần AI call — khớp với `DictationResult` sẵn có (đã có `missingWords`,
  `extraWords`).

---

# 3. Transcript — 2 icon bên phải (loa + mờ)

## 3.1 Hiện trạng

Trong Write Studio, phần câu gốc hiển thị dạng text tĩnh. Không có loa, không có
nút mờ. Muốn nghe phải bấm "Đọc câu" ở **hàng nút phía dưới** — cách xa mắt.

## 3.2 Mô hình: 2 icon neo phải, luôn ở cạnh dòng tiếng Anh

```
┌───────────────────────────────────────────────────────────┐
│  Câu tiếng Anh:                                            │
│  ┌─────────────────────────────────────────────────────┐  │
│  │ The quick brown fox jumps over the lazy dog.   🔊 ◐ │  │
│  └─────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────┘
                                                     │  │
                        bấm = nghe cả câu ──────────┘  │
                        nhấn giữ = nghe chậm 0.75x      │
                                                       │
                        bấm = làm mờ / hiện chữ ───────┘
```

**Hành vi chi tiết:**

| Icon | Bấm | Nhấn giữ |
|---|---|---|
| 🔊 | Nghe câu (tốc độ chuẩn) | Nghe chậm 0.75× (cho người mới) |
| ◐ | **Làm mờ** chữ (vẫn thấy mờ mờ) | **Ẩn hẳn** (chỉ còn khung) |

Bấm lần nữa để hoàn tác. Ba mức: **rõ → mờ → ẩn**.

**0.75× là con số đã chốt** — và đây là chỗ tôi từng lệch: code ghi `0.7`
trong khi chính đặc tả này ghi 0.75×, không có lý do kỹ thuật nào. Nay tốc độ
nằm ở một hằng số có tên duy nhất (`kSlowSpeakRate = 0.75` trong
`write_studio_widgets.dart`); test so **đúng giá trị hằng số**, nên lệch kiểu
đó không tái diễn được. Ghi chú cho người đọc sau: `0.7` còn xuất hiện trong
`text_provider.dart` cho `TextSegment` của chế độ Nghe — đó là **thang khác**
(0.7 / 0.85 / 1.0 theo độ khó đoạn), cố ý khác, không phải cùng một biến.

**Vì sao 3 mức chứ không phải 2:** khi luyện, bạn cần *"còn nhớ mang máng"* —
mờ đủ để không đọc được nhưng vẫn thấy độ dài câu. Ẩn hẳn khi muốn thử thách
hơn. Đây là điều bạn mô tả: *"chỉ khi bí mới chọn để không làm mờ để thấy rõ"*.

## 3.3 Mô hình áp cho từng bài tập

```
CHÉP (dictation)
┌───────────────────────────────────────────────┐
│  🔊 Đọc câu          ◐ Ẩn câu                 │  ← hàng điều khiển
│  ┌─────────────────────────────────────────┐  │
│  │ The quick brown fox jumps over...       │  │  ← mờ nếu ◐
│  └─────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────┐  │
│  │ (gõ lại từ trí nhớ)                      │  │
│  └─────────────────────────────────────────┘  │
└───────────────────────────────────────────────┘

ĐIỀN TỪ (clozeInput)
┌───────────────────────────────────────────────┐
│  Điền từ còn thiếu:        🔊 nghe cả câu  ◐  │
│  ┌─────────────────────────────────────────┐  │
│  │ The quick ____ fox jumps over the lazy  │  │
│  │ ____.                                    │  │
│  └─────────────────────────────────────────┘  │
│  Ô 1: [__________]   Ô 2: [__________]        │
│                                               │
│  Mặc định: ĐÁP ÁN BỊ ẨN (bạn nói đúng)        │
│  Chỉ hiện khi bấm "Hiện đáp án"               │
└───────────────────────────────────────────────┘

CHỌN ĐÁP ÁN (clozeChoice)
┌───────────────────────────────────────────────┐
│  Chọn từ đúng:            🔊 nghe cả câu  ◐   │
│  ┌─────────────────────────────────────────┐  │
│  │ The quick ____ fox jumps over the lazy  │  │
│  └─────────────────────────────────────────┘  │
│  ○ brown   ○ black   ○ brownish               │
└───────────────────────────────────────────────┘
```

**Điểm mấu chốt bạn nêu:** *"Mặc định làm mờ Transcript chứ hiện sẵn đáp án thì
đâu còn là thử thách nữa, chỉ khi bí mới chọn để không làm mờ để thấy rõ."*

→ Tôi đề xuất **đảo mặc định**: khi vào bài Cloze, chữ **mờ sẵn**. Bấm ◐ để
làm rõ. Hiện tại code **hiện rõ hết** và để `_showAnswer = false` chỉ ẩn đáp án
của ô trống — nhưng cả câu vẫn đọc được, nên có thể suy ra đáp án từ ngữ cảnh mà
không cần nhớ.

---

# 4. Ôn tập — phản hồi tức thì khi "hiện đáp án"

## 4.1 Hiện trạng (đây là lỗi thật, không phải cảm giác)

Bạn nói: *"Nghe bấm hiện đáp án nhưng không thấy kết quả."* Tôi tìm ra nguyên nhân:

```dart
// write_studio_screen.dart ~1470
TextButton.icon(
  onPressed: () => setState(() => _showAnswer = !_showAnswer),
  icon: Icon(_showAnswer ? Icons.visibility_off : Icons.visibility),
  label: Text(_showAnswer ? 'Ẩn đáp án' : 'Hiện đáp án'),
),
...
if (_showAnswer) ...[
  Container(child: Text(currentLine.content)),   // ← chỉ HIỆN CHỮ
],
```

Nút "Hiện đáp án" **chỉ đổi một boolean và in ra câu gốc**. Không có:
- so sánh với cái bạn vừa gõ,
- đánh dấu chỗ đúng/sai,
- màu sắc phản hồi.

Bạn phải tự bấm thêm "Chấm nhanh" **ở nút khác** để thấy kết quả. Nhưng khi đó
kết quả hiện ở **vị trí khác** (FeedbackCard phía dưới) → mắt phải nhảy.

Đây chính xác điều bạn mô tả: *"Việc thấy ngay cái sai hay cái không biết trong
ngữ cảnh hiện tại tức thì giúp vá kiến thức."*

## 4.2 Mô hình: "Hiện đáp án" = chấm + diff ngay tại chỗ

```
TRƯỚC khi bấm (đang làm bài)
┌───────────────────────────────────────────────────┐
│  Nghe và gõ lại:        🔊 Đọc câu    ◐           │
│  ┌─────────────────────────────────────────────┐  │
│  │ the quick brown fox jump over the lazy dog  │  │ ← bạn gõ
│  └─────────────────────────────────────────────┘  │
│           [ Hiện đáp án ]     [ Làm lại ]         │
└───────────────────────────────────────────────────┘

SAU khi bấm — MỌI THỨ TẠI CHỖ, không nhảy mắt
┌───────────────────────────────────────────────────┐
│  Nghe và gõ lại:        🔊 Đọc câu    ◐           │
│  ┌─────────────────────────────────────────────┐  │
│  │ the quick brown fox jump over the lazy dog  │  │
│  └─────────────────────────────────────────────┘  │
│                                                   │
│  ┌─ Đáp án ──────────────────────── 82% ───────┐ │
│  │ the quick brown fox jump▸s◂ over the lazy   │ │
│  │                     ▔▔▔▔                    │ │
│  │ dog                                          │ │
│  │                                              │ │
│  │ ✓ 7 từ đúng   ✗ 1 từ sai   ○ 0 từ thiếu     │ │
│  └──────────────────────────────────────────────┘ │
│                     🔊 Nghe đáp án                │
└───────────────────────────────────────────────────┘
```

**Ba lớp phản hồi, cùng một chỗ:**

1. **Diff trực quan** ngay dưới ô nhập — từ sai tô đỏ, từ thiếu gạch chân vàng,
   từ dư gạch ngang. Không cần đọc bảng số.
2. **Điểm số** ở góc phải card ("82%") — không chiếm chỗ.
3. **Một dòng gợi ý** (nếu có AI): *"'jump' thiếu 's' — chủ ngữ số ít."*

## 4.3 Cùng mô hình cho Cloze

Khi bấm "Kiểm tra" hoặc "Hiện đáp án", mỗi ô trống **tự đổi màu tại chỗ**:

```
CHƯA kiểm tra
│  The quick [ brown ] fox jumps over the lazy [ dog ]  │

ĐÃ kiểm tra — phản hồi tại từng ô
│  The quick [ brown ] ✓  fox jumps over the lazy        │
│            ▔▔▔▔▔▔▔  xanh                              │
│  [ dogg ] ✗  → đúng là "dog"                          │
│  ▔▔▔▔▔▔  đỏ, kèm đáp án đúng bên cạnh ngay tại ô        │
```

Không cần bảng "Đúng 1/2" ở dưới — thông tin đã ở đúng chỗ người dùng đang nhìn.

## 4.4 Nguyên tắc thiết kế (Apple HIG áp dụng)

| Nguyên tắc HIG | Áp dụng cụ thể |
|---|---|
| **Phản hồi tại chỗ** (feedback in place) | Diff hiện ngay dưới ô nhập, không ở card khác |
| **Không làm mất ngữ cảnh** | Không chuyển màn, không mở sheet khi chấm |
| **Một hành động chính** | "Hiện đáp án" = chấm + hiện diff (gộp 2 việc) |
| **Progressive disclosure** | Chi tiết (AI review) thu gọn sau khi xem diff |
| **Trạng thái nhìn thấy được** | Mỗi ô có ✓/✗ tức thì, không phải đoán |

## 4.5 Rủi ro

- `_showAnswer` hiện là 1 boolean dùng chung cho cả 5 dạng bài. Cần tách thành
  trạng thái theo dạng (Chép có `_dictationResult`, Cloze có `_clozeResult`).
- Diff cần thuật toán căn từ (word alignment). Có thể tái dùng logic
  `DictationResult` (`missingWords`, `extraWords`) — đã có sẵn, không cần mới.

---

# 5. Mini player bị ẩn 1 nửa sau thanh điều hướng

## 5.1 Nguyên nhân (tìm ra trong mã)

```dart
// main_shell.dart:2511
MiniPlayer(
  margin: EdgeInsets.fromLTRB(12, 0, 12, glassOn ? 74 : 8),
)

// main_shell.dart:2530
bottom: (_shouldShowShellMiniPlayer ? 78.0 : 12.0) + (glassOn ? 66.0 : 0.0),
```

**Ba hằng số ma thuật** (`74`, `78.0`, `66.0`) mỗi cái cho một thứ khác nhau,
không cái nào đọc từ chiều cao thật của BottomNav. Khi BottomNav đổi chiều cao
(safe area khác nhau trên máy có/không tai thỏ, hoặc `glassOn` bật/tắt), các con
số này **không còn đúng** → mini player chui xuống dưới nav.

## 5.2 Mô hình: đo thay vì đoán

```
       TRƯỚC (hằng số ma thuật)          SAU (đo thật)
       ┌──────────────────┐             ┌──────────────────┐
       │   nội dung       │             │   nội dung       │
       ├──────────────────┤             ├──────────────────┤
       │ ┌──────────────┐ │             │ ┌──────────────┐ │
       │ │ mini player  │ │             │ │ mini player  │ │
       │ └──────────────┘ │             │ └──────────────┘ │
       │ ▔▔▔▔▔ nav ▔▔▔▔▔ │ ← đè        │                  │ ← khoảng hở
       ├──────────────────┤             ├──────────────────┤
       │  ███ nav ███     │             │  ███ nav ███     │
       └──────────────────┘             └──────────────────┘
```

**Cách làm:** dùng `LayoutBuilder` + `MediaQuery.viewPadding.bottom` để tính
chiều cao nav thật, thay vì 3 hằng số. Hoặc đơn giản hơn: đưa mini player vào
`bottomNavigationBar` dưới dạng `Column(mainAxisSize: min)` — Flutter tự xếp,
không bao giờ đè.

```
bottomNavigationBar: Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    if (miniPlayerVisible) MiniPlayer(...),
    _buildBottomNav(context),
  ],
),
```

Đây là cách **Apple Music** làm: mini player là *phần của* thanh dưới, không
phải lớp nổi phía trên nó.

## 5.3 Rủi ro

- Đổi `Stack` → `Column` trong `bottomNavigationBar` có thể ảnh hưởng animation
  mini player (hiện đang `SlideTransition` trong `Stack`).
- Cần test trên máy có safe area khác nhau (iPhone có tai thỏ, Android gesture
  bar).

---

# 6. Widget — thêm nhanh từ vựng từ ngoài màn hình

## 6.1 Hiện trạng

Đã có 5 widget Android:
`ContinueLearning` · `FlashcardSrs` · `QuickBar` · `StreakPulse` · `WordSpotlight`

Nhưng **none** trong số này cho phép **nhập từ mới** từ màn hình chính. Chúng chỉ
*hiển thị* dữ liệu có sẵn.

## 6.2 Mô hình: widget "Thêm từ nhanh"

```
┌──────────────────────────────────┐
│  ➕ Thêm từ                       │
│  ┌────────────────────────────┐  │
│  │ nhập từ...                 │  │
│  └────────────────────────────┘  │
│  ┌────────────────────────────┐  │
│  │ nghĩa...                   │  │
│  └────────────────────────────┘  │
│  [ Lưu ]                          │
└──────────────────────────────────┘
        │
        └─► nếu muốn IPA/cụm/câu → chạm "Lưu"
            sẽ mở sheet trong app (đã điền sẵn từ + nghĩa)
```

**Về IPA tự động:** bạn muốn IPA tự điền. Trong mã có `read_word_ipa.dart` và
có thể tra IPA offline — nhưng **widget Android không chạy Dart**. Nên:

| Bước | Nơi xử lý |
|---|---|
| Nhập từ + nghĩa | Widget (Android RemoteViews) |
| Bấm Lưu | `PendingIntent` → mở Activity |
| **Tra IPA + cụm + câu** | Trong Flutter, ngay khi mở |
| Lưu hoàn chỉnh | Repository |

Nghĩa là: widget chỉ là **cửa vào nhanh**, còn việc làm giàu dữ liệu (IPA, cụm,
câu ví dụ) xảy ra trong app với UI đầy đủ. Đây là cách **Apple Notes** làm với
Quick Note.

## 6.3 Phương án thay thế (nếu không muốn sửa native)

Dùng **Quick Capture** đã có sẵn (`lib/screens/home/quick_capture/`) — mở từ app
shortcut hoặc từ widget QuickBar hiện tại. Ít việc hơn nhiều vì không phải viết
RemoteViews mới.

---

# 7. Bảng ưu tiên tổng hợp

| # | Hạng mục | Tác động | Công sức | Rủi ro | Ghi chú |
|---|---|---|---|---|---|
| 1 | **Ôn tập: phản hồi tại chỗ** (§4) | 🔥🔥🔥 | Vừa | Thấp | Sửa lỗi thật, không phải thêm mới |
| 2 | **Transcript: 2 icon loa + mờ** (§3) | 🔥🔥🔥 | Nhỏ | Thấp | Bạn đã chỉ rõ vị trí |
| 3 | **Nút Dịch 3 trạng thái** (§1) | 🔥🔥 | Nhỏ | **Thấp** — không phá test nào | Dùng `translatedLineCount` + `badge` sẵn có |
| 4 | **Mini player đè nav** (§5) | 🔥🔥 | Nhỏ | Trung | Sửa 3 hằng số ma thuật |
| 5 | **Viết: Luyện dịch** (§2) | 🔥 | Lớn | Trung | Dạng bài tập mới |
| 6 | **Widget thêm từ** (§6) | 🔥 | **Rất lớn** | Cao | Cần Kotlin + RemoteViews |

## Đề xuất thứ tự làm

**Đợt 1** (1 PR): §4 + §3 + §5 — đều là sửa nhỏ, tác động cao, không phá kiến trúc.
**Đợt 2** (1 PR): §1 — cần đổi state + test.
**Đợt 3**: §2 (Luyện dịch) — tính năng mới.
**Đợt 4**: §6 — cần quyết định native hay Quick Capture.

---

# 8. Câu hỏi cần bạn quyết

1. **§4 Ôn tập:** diff hiện **ngay dưới ô nhập** (thay thế dòng chữ hiện tại) hay
   **thay thế cả card** bằng một "kết quả card"? Tôi nghiêng về cái đầu.
2. **§3 Transcript:** 3 mức (rõ → mờ → ẩn) hay chỉ 2 (rõ → mờ)?
3. **§1 Nút Dịch:** (đã tự trả lời — xem §1.4 đính chính: **không phá test nào**;
   tôi sẽ làm 3 trạng thái.) Chỉ còn một điểm cần bạn chốt: có cho phép dock **tự
   gọi** `translateAll()` khi bấm lúc chưa có bản dịch không (đảo quy ước trong
   comment), hay phải đi vòng qua controller?
4. **§5 Mini player:** đồng ý chuyển vào `bottomNavigationBar` (thay đổi cấu trúc)
   hay chỉ sửa hằng số?
5. **§6 Widget:** làm widget native mới (tốn công) hay dùng Quick Capture sẵn có?

---

# 9. Giới hạn của phân tích

- **Không chạy được app** (không có Flutter SDK trong môi trường soạn) → mọi kết
  luận về bố cục dựa trên đọc mã, chưa kiểm bằng mắt trên máy thật.
- **Chưa đo hiệu năng** của diff từng từ (có thể nặng với câu rất dài).
- Số liệu "5 bước → 2 bước" ở bản trước là **ước lượng từ luồng mã**, không phải
  đo người dùng thật.
- Nếu có luồng nào tôi bỏ sót (ví dụ cách dịch khác đã tồn tại), xin chỉ ra.
