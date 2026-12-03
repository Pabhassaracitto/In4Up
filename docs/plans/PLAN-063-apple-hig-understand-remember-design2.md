# PLAN-063 — I4U Design 2: Quy hoạch Kiến trúc, Ngôn ngữ & Trải nghiệm Tab Hiểu và Tab Nhớ (Apple HIG Calm Bento)

- **Trạng thái**: Hoàn thành toàn diện 3 pha P0, P1 & P2 (`done`)
- **Ngày**: 2026-12-02
- **ADR liên quan**: `docs/adr/0069-apple-hig-understand-remember-design2.md`
- **Kế thừa**: `PLAN-057` (`ADR-0055`), `PLAN-058` (`ADR-0062`), `PLAN-059` (`ADR-0064`), `ADR-0015`, `ADR-0027`

---

## 1. Mục tiêu & Tầm nhìn Chu trình Thụ đắc Ngôn ngữ (SLA Pipeline)

Hoàn thiện nửa sau của vòng lặp học tập 5 trục trong **In4Up** theo chuẩn mực thiết kế của **Apple Human Interface Guidelines (Calm Bento · Progressive Disclosure · Zero Dead-Ends)**:

1. **Đọc & Nghe (*Flow Surfaces*)**: Tiếp nhận nội dung trôi chảy theo nhịp tự nhiên.
2. **Hiểu (*Comprehension Studio*)**: Dừng lại giải mã câu khó, lặp đoạn A–B chính xác theo từng câu, phân tích ngữ pháp – ngữ nghĩa và kiểm chứng bằng nhại lại (*Intake*).
3. **Nhớ (*Unified Memory Sanctuary*)**: Lưu giữ và tưới tắm tri thức dài hạn (Từ vựng · Thuộc lòng · Âm mục) trên một nguồn sự thật duy nhất, phản hồi tức thì, không chồng chéo công cụ (*Retention*).

---

## 2. Bản đồ Chẩn đoán Thực trạng (Vĩ mô & Vi mô)

### 2.1. Tab Hiểu (`lib/screens/understand_mode/` & `lib/screens/main_shell.dart`)
- **Vĩ mô**:
  - Chế độ `Đồng bộ` lặp lại trình phát Karaoke của Tab Nghe nhưng thiếu công cụ giải phẫu câu (`features/grammar`, tra từ không modal); chế độ `Shadowing` duy trì UI thứ hai song song với `SpeakModeScreen`.
  - Cổng chặn cứng `!hasAudio || !hasText` ngăn người đọc văn bản thuần (kinh điển, sách PDF/TXT không có audio) vào Tab Hiểu để mổ xẻ câu.
  - Luồng `Hỏi AI` chuyển hẳn sang màn `AiChatScreen` mới với câu nháp chưa gửi, làm đứt mạch nhìn văn bản gốc.
- **Vi mô**:
  - `MainShell._shouldShowShellMiniPlayer` chưa loại trừ `_PrimaryTab.understand` ⇒ chồng 2 thanh điều khiển phát nhạc ở đáy màn hình, lặp tên bài trên AppBar và giữ 2 `StatusPill` chiếm chỗ ngay cả khi Audio + Text đều đã sẵn sàng.
  - Hướng dẫn dạy *"Long press vào câu trong tab Đồng bộ hoặc dùng nút A–B"*, nhưng `KaraokeTranscriptView` để trống `onLineLongPress` và thanh đáy cuộn ngang không đặt được mốc `A → B` (nút `×` xóa Loop chỉ rộng `12px`).
  - Nạp tệp `.txt / .md / .docx` kèm Audio làm ẩn `GenerateLrcButton` ở màn chờ nhưng vào `_buildSyncTab` lại hiện thông báo cụt bắt quay về Tab Nghe.
  - Các nút chọn số vòng lặp `1..5` (~`28pt`), `SpeedChip` (~`28pt`) chưa đạt sàn chạm `44×44pt`; màu tím neon `0xFF9C27B0` lệch hệ màu ngữ nghĩa `AppColors.accentUnderstand`.

### 2.2. Tab Nhớ (`lib/screens/memory_mode/`)
- **Vĩ mô**:
  - Hai kho dữ liệu chạy song song ngay trên một màn hình: `RememberWorkspaceHeader` + badge đáy đọc `VocabularyProvider` (mở `ReviewTab`), còn `MemoryTopBar` + Vườn Nhớ đọc `MemoryController` (mở `FlashcardPresenter`).
  - Ba giao diện ôn thẻ, ba danh sách từ, ba màn thống kê tách rời; `Thuộc lòng` và `Âm mục` chưa được đặt ngang hàng trong kiến trúc thông tin của Tab Nhớ.
- **Vi mô**:
  - 6 tầng thanh ngang chiếm ~60% chiều dọc màn hình điện thoại (trong đó `_DueIndicator` lặp lại lời nhắc ôn tập lần thứ 3 ngay dưới chip `SRS`).
  - `_MemoryVocabSpeaker` trên từng thẻ gọi `toggleFor` (công tắc toàn cục): bấm loa ở thẻ thứ 2 lại **tắt âm cả vườn** thay vì đọc từ đó; sang chế độ Danh sách thì mất hẳn nút bật/tắt `autoRead`.
  - 3 sheet hoàn chỉnh (`WordDetailSheet`, `ReviewSettingsSheet`, `MemoryStatsSheet`) bị mồ côi 0 caller: chạm thẻ chỉ rung nhẹ mà không mở chi tiết, và mất hoàn toàn lối vào cài đặt `ADR-0027` (*Chấm điểm khi chưa lật thẻ*) hay *Hiện nghĩa trước*.
  - Lưới vườn tính hàng `O(N²)` và lấy số cột của thẻ đầu hàng áp cho cả hàng ⇒ thẻ `Hạt giống` bị ép vào cột 1/4 màn hình khi sắp xếp *A–Z / Mới nhất / Khẩn cấp*.
  - Giai đoạn `bloom` rơi cỡ chữ xuống `10.2sp` (`< 11sp`), `textOpacity = 0.45` (tương phản ~1.7:1 < WCAG AA 4.5:1); sheet hardcode `0xFF0D0D1A`; vuốt xóa ở `MemoryListView` mất trắng không có *Hoàn tác (`Undo`)*; thuật ngữ `"Hột giống"`, `"Nhồi nhét"` chưa chuẩn mực.

---

## 3. Lộ trình Triển khai 3 Pha

### Pha P0 — Khắc phục triệt để Bẫy tương tác, Nối dây Sheet & Chuẩn hóa Apple HIG (Thi công ngay)

#### P0.A — Tab Hiểu (`UNDERSTAND-HIG-P0`)
1. **Khử chồng tầng Chrome ở `MainShell`**:
   - Ẩn `ShellMiniPlayer` và tiêu đề bài nghe lặp trên AppBar khi đang ở `_PrimaryTab.understand`.
   - Ẩn 2 viên `StatusPill (Audio / Text)` trên `_buildUnderstandContextHeader` khi cả hai nguồn đều đã sẵn sàng, nhường không gian thoáng cho thanh chuyển `Đồng bộ | Shadowing` và nút `Hỏi AI`.
2. **Khép kín tương tác Lặp A–B & Tạo lời tại chỗ**:
   - Nối `onLineLongPress` vào `KaraokeTranscriptView` ở `_buildSyncTab`: nhấn giữ câu tự động đặt vòng lặp A–B từ mốc đầu câu đó đến đầu câu kế tiếp và bắt đầu phát lặp ngay kèm phản hồi xúc giác + thông báo nhẹ.
   - Khi đã mở văn bản thuần (`textProvider.hasLyrics`) kèm Audio nhưng `understand.lrcLines.isEmpty`, hiển thị thẻ Calm Bento ngay trong `_buildSyncTab` chứa `GenerateLrcButton` và `LrcEditorPanel` thu gọn (không đẩy người dùng về Tab Nghe).
3. **Thanh Đáy 5 Điểm Chạm Vàng (`5-Slot Non-Scrolling Bar`, `≥44×44pt`)**:
   - Thay `SingleChildScrollView` ngang bằng `Row` 5 vị trí cố định: `[-10s]` · `[▶ / ⏸]` · `[+10s]` · `[A–B / Lặp]` (chạm: đặt A → đặt B → mở sheet tinh chỉnh; nhấn giữ: xóa vòng lặp đang chạy hoặc mở hướng dẫn) · `[Tốc độ]`.
4. **Chuẩn hóa thị giác & Việt ngữ phòng luyện**:
   - Đồng bộ bảng màu `AppColors.accentUnderstand` / `AppColors.surfaceElevated` thay cho tím neon cục bộ; nâng toàn bộ nút số vòng lặp `1..5` và `SpeedChip` lên `≥44×44pt`; Việt hóa tự nhiên các hướng dẫn (`"Thêm âm thanh"`, `"Thêm văn bản"`, `"Nhấn giữ câu muốn lặp"`).

#### P0.B — Tab Nhớ (`REMEMBER-HIG-P0`)
1. **Tách công tắc toàn cục khỏi nút phát từng thẻ**:
   - Bổ sung `MemoryVocabAudio.speakOnce(word)` và `MemoryVocabAudio.toggleAutoRead()` (giữ nguyên `toggleFor` cho tương thích ngược).
   - Nút loa trên từng thẻ `MemoryCardWidget` và từng dòng `MemoryListView` (`44×44pt`) luôn phát ngay từ đó (`speakOnce`), không bao giờ làm tắt chế độ tự đọc của cả vườn.
   - Đưa công tắc toàn cục `Tự đọc` (`Key('memory-top-auto-read')`) lên `MemoryTopBar` để bật/tắt nhất quán ở cả Vườn lẫn Danh sách.
2. **Nối sống lại 3 Sheet mồ côi & Hỗ trợ Đảo mặt thẻ**:
   - Chạm thẻ trong `MemoryGardenView` hoặc dòng trong `MemoryListView` mở `WordDetailSheet` (có đủ nghe phát âm cho mọi từ, chỉnh sửa nhanh thẻ và xóa an toàn). Nhấn giữ thẻ trong Vườn giữ nguyên sheet chấm nhanh 4 nút (`GardenRating`).
   - Thêm nút `Cài đặt ôn tập` (`Key('memory-top-review-settings')`) và `Thống kê vườn nhớ` (`Key('memory-top-stats')`) trên `MemoryTopBar`, đồng thời thêm nút `Cài đặt ôn tập` (`Key('memory-review-settings')`) ngay trên thanh đầu của `FlashcardPresenter`.
   - Nối `MemoryController.startReviewWithSettings(ReviewSettings)` và `showMeaningFirst` vào `_FlipCard` (khi *Hiện nghĩa trước* đang bật, mặt trước hiện nghĩa để gợi nhớ từ vựng và chỉ tự đọc từ sau khi lật thẻ).
3. **Hoàn tác (`Undo`) khi xóa & Dọn tầng Chrome thừa**:
   - Bổ sung `MemoryController.restoreItem(item, index: ...)` và gắn `SnackBarAction('Hoàn tác')` khi vuốt xóa ở `MemoryListView` hoặc xóa từ `WordDetailSheet`.
   - Bỏ `_DueIndicator` trùng lặp trong `MemoryGardenView` để trả lại `44pt` chiều cao cho lưới thẻ.
4. **Thuật toán Lưới Vườn `O(N)` & Chuẩn Tiếp cận WCAG AA**:
   - Tách hàm thuần `buildAdaptiveGardenRows(List<MemoryItem>)` chạy `O(N)`, bảo đảm không thẻ nào vượt quá số cột tối đa của giai đoạn mình (`seed` luôn 1 cột trọn hàng kể cả khi sắp xếp *A–Z*).
   - Nâng sàn `MemoryItem.getFontSize` `≥ 12.0sp`, chữ phụ `≥ 11.0sp`, `textOpacity` `0.88–1.0` đạt chuẩn tương phản WCAG AA trên nền tối; thay toàn bộ `Color(0xFF0D0D1A)` bằng `AppColors.surfaceModal` / `AppColors.bgBase`; chuẩn hóa `"Hạt giống"`, `"Ôn nhanh"`.
5. **Đa ngôn ngữ 8 Locale & Kiểm thử Hồi quy**:
   - Khai báo đầy đủ 8 locale (`en, hi, zh, zh_TW, si, my, th, ja`) trong `tool/priority_native_pack.json`, chạy `generate_priority_native_pack.py --check`.
   - Bổ sung kiểm thử tự động khóa chặt thuật toán phân hàng `O(N)`, khôi phục `restoreItem`, `showMeaningFirst`, `speakOnce` không tắt `autoRead`, 5-slot Tab Hiểu và độ phủ 8 ngôn ngữ.

---

### Pha P1 — Hợp nhất Dữ liệu Nhớ & Mở Cổng Đầu vào Linh hoạt Tab Hiểu (Đã hoàn thành)
1. [x] **Cầu đồng bộ một nguồn sự thật `VocabularyProvider ⇄ MemoryController` (`memory_vocab_sync_logic.dart`)**: Gieo mầm & bổ sung metadata phi phá hủy từ `VocabularyProvider` vào Vườn Nhớ, đồng bộ ngược chi tiết chỉnh sửa qua `VocabularyBridge.syncDetailsForWord`, và hợp nhất một con số `dueCount` / `totalWords` duy nhất giữa huy hiệu `MainShell`, `RememberWorkspaceHeader` và `MemoryModeScreen` (bảo toàn 100% 3 trục SM-2 độc lập *Hiểu · Nghe · Đọc* theo Quy tắc vàng #2).
2. [x] **Segmented Sanctuary trên Tab Nhớ (`RememberSanctuaryBar`)**: Đưa 3 đơn vị ghi nhớ `[ Từ & Khái niệm | Thuộc lòng | Âm mục ]` lên thanh chuyển 3 ngăn chuẩn Apple HIG ngay trong `RememberWorkspaceScreen` (nhúng `LearnByHeartHubScreen(embedded: true)` và `SoundListScreen(embedded: true)` không sinh `AppBar` lồng nhau, giữ nguyên toàn bộ khóa widget của `RememberWorkspaceHeader`).
3. [x] **Tab Hiểu đa phương thức (`understand_input_mode.dart`)**: Cho phép mở thẳng không gian Hiểu khi **chỉ có Text** (đọc câu, nghe TTS, Hỏi AI theo câu, và luyện Shadowing chấm điểm phát âm bằng mẫu TTS) hoặc **chỉ có Audio** (thanh sóng âm + thanh đáy 5 điểm chạm + tạo phụ đề AI / nạp văn bản tại chỗ), kèm fallback `resolveUnderstandAiLines` cho AI Coach.

---

### Pha P2 — Khai mở "Comprehension Studio" & Âm thanh Ngữ cảnh Gốc (Đã hoàn thành)
1. [x] **Inline Sentence Inspector trong Tab Hiểu (`sentence_inspector_logic.dart` · `inline_sentence_inspector.dart`)**: Chạm vào câu (hoặc bật nút `Giải phẫu câu`) ở cả chế độ Karaoke Đồng bộ lẫn chế độ Văn bản độc lập (`Text-only`) mở ngăn giải phẫu 3 ngăn `[ Từ & Cụm | Ngữ pháp | Hỏi Sara ]` ngay trong Tab Hiểu mà không rời màn hình bài học: chạm từ bất kỳ xem nghĩa + IPA tức thì, phân tích cấu trúc câu `StructureSection` + từ loại `GrammarAnalysisService`, nhờ Sara giải thích ngữ nghĩa – ngữ pháp tại chỗ, và **1 chạm gieo vào Vườn Nhớ** kèm nguyên đoạn cắt âm thanh gốc `[audioStart..audioEnd]` cùng neo nguồn (giữ **0% xung đột file** với cụm `karaoke_*` của Tab Nghe).
2. [x] **Phát đoạn cắt Audio người thật & Mở lại nguồn gốc 1 chạm trên Thẻ Nhớ (`memory_context_audio_logic.dart` · `memory_vocab_audio.dart` · `memory_source_launcher.dart`)**: Mở rộng phi phá hủy `VocabContext.fromAudioClip(...)`, đồng bộ `audioPath [audioStart..audioEnd]` qua `VocabularyProvider ⇄ MemoryController`, ưu tiên phát đoạn cắt giọng người thật trên `MemoryCardWidget`, `MemoryListView`, `WordDetailSheet` và `FlashcardPresenter` trước khi tự động fallback sang TTS chuẩn `BCP-47`, đồng thời cung cấp nút **1 chạm mở lại đúng nguồn gốc** (bài nghe tại mốc A–B, trang PDF, bài Web, dòng Đọc, Cabin Luyện nói, đoạn Kinh Tipiṭaka — Quy tắc vàng #3).
3. [x] **Đa ngôn ngữ 8 Locale & Kiểm thử Hồi quy P2 (`memory_audio_clip_and_source_p2_test.dart` · `understand_inline_inspector_p2_test.dart`)**: Phủ đầy đủ 34 chuỗi UI mới trên 8 ngôn ngữ (`en, hi, zh, zh_TW, si, my, th, ja`) trong `priority_native_pack.json` và khóa chặt toàn bộ logic + luồng tương tác P2.1 / P2.2.
4. [x] **Hợp đồng 4 Chốt chặn Phối hợp `LISTEN-DESIGN3-01 × Design 2`**:
   - **Chốt chặn #1 (`onLineTap` tái dùng)**: Tab Hiểu chạm dòng đang phát mở `InlineSentenceInspector` tại chỗ (không seek), chạm dòng khác mới seek — không thêm callback mới vào `KaraokeTranscriptView`.
   - **Chốt chặn #2 (`styleOverride` độc lập qua `resolveUnderstandKaraokeStyle`)**: Tab Nghe giữ nguyên `KaraokeSettingsProvider` gốc (2 trục Gốc × Dịch + 3 preset *Song ngữ / Luyện nghe / Chép chính tả*); sang Tab Hiểu dòng gốc luôn hiển thị rõ (`SubtitleVisibility.clear`) để preset ẩn/mờ không làm trống Tab Hiểu, kèm pill `Bản dịch` riêng bật/tắt bản dịch độc lập không ghi đè Tab Nghe.
   - **Chốt chặn #3 (`PSRC-234`)**: Giải phẫu câu đầy đủ (`Từ & Cụm · Ngữ pháp · Hỏi Sara`) neo trọn trong P2.1 Tab Hiểu.
   - **Chốt chặn #4 (`0% xung đột`)**: `InlineSentenceInspector` neo bằng `AnimatedSize` trong `understand_mode`, giữ `karaoke_transcript_view.dart` và `karaoke_lyrics_line.dart` hoàn toàn độc lập.
