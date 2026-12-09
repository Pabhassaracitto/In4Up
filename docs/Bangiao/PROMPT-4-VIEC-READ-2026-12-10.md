# 4 việc tab Đọc — có mã việc, có nguyên nhân đo được (2026-12-10)

Đọc `docs/project/MA-VIEC-KHOP-LENH.md` trước. Nếu bạn làm MẪU GIAO DIỆN, đọc
thêm `docs/skills/aesthetic-consolidation/SKILL.md`.

**Thứ tự khuyến nghị:** `READ-FOCUS-003` (1) → `READ-RESUME-002` (2) →
`READ-COLOR-004` (3) → `READ-HORIZ-001` (4).
Lý do: việc 1 và 2 chạm trực tiếp nhịp đọc hằng ngày, đã đo được nguyên nhân,
không cần owner duyệt thêm. Việc 3 là thẩm mỹ (cần ảnh trước/sau). Việc 4 là
tính năng mới, cần owner chốt phạm vi trước.

---

# READ-FOCUS-003 — Chế độ đọc một dòng chưa "tập trung", và nút chuyển câu nằm trên gây bất lợi

**Mã việc:** `READ-FOCUS-003`

## Bước 0 — KHAI BÁO DANH TÍNH (bắt buộc)

Câu ĐẦU TIÊN trong báo cáo gửi owner:

> **EM NHẬN `READ-FOCUS-003` — nhánh `{TEN_NHANH}`**

## Bước 0b — khớp lệnh

```bash
grep 'READ-FOCUS-003' docs/project/AGENT-SYNC.md
git log --oneline --all --grep='READ-FOCUS-003' | head -5
```

## Hiện trạng đã ĐO (đừng đo lại, hãy xác nhận)

| Sự thật | Chỗ |
|---|---|
| `singleLineMode` có lưu bền (`read_single_line`) và có công tắc | `controllers/read_mode_controller.dart:26,35-40`; `widgets/read_top_bar.dart:346`; `widgets/read_bottom_dock.dart:1174` |
| `singleLineMode` **chỉ tắt auto-scroll** — KHÔNG đổi cỡ chữ, không đổi bố cục, không làm nổi dòng hiện tại | `services/read_auto_scroll_policy.dart:28` — `if (singleLineMode) return false;` |
| Không có chỗ nào khác đọc `singleLineMode` để thay đổi hiển thị | grep toàn `lib/` chỉ ra 4 chỗ trên |
| Dòng hiện tại được đánh dấu bằng **nền alpha 0.08** + viền 0.25 — rất nhạt | `widgets/text_line_widget.dart:252-270` |
| `isFocusMode` chỉ **ẩn top bar** và đổi vị trí tiêu đề | `read_mode_screen.dart:486,515-525` |

**Kết luận đo được:** "chế độ một dòng" hiện **không phải** chế độ tập trung —
nó chỉ ngừng cuộn tự động. Người dùng không thấy khác biệt ⇒ đúng phàn nàn
"chưa chuẩn".

## Việc phải làm

1. **Làm "một dòng" thành chế độ tập trung thật:**
   - dòng hiện tại: cỡ chữ **≥1.6×** bình thường, đậm hơn, nền/v iền rõ hơn hẳn
     (alpha ≥0.18 nền, ≥0.5 viền);
   - các dòng khác: **mờ đi** (opacity ≤0.35) hoặc ẩn hẳn — chọn 1, ghi lý do;
   - tự cuộn để dòng hiện tại **luôn ở giữa** màn hình (không phải sát đáy).
   Đo bằng test: so `fontSize` và `opacity` của dòng hiện tại vs dòng khác.
2. **Nút chuyển câu:** hiện nằm **phía trên** ⇒ với tablet phải "dùng sức". Phải
   có **một trong hai** (chọn cái ít xung đột với cử chỉ vuốt hơn, ghi lý do):
   - dải nút câu trước/sau ở **1/3 dưới màn hình**, vùng chạm ≥48 dp; **hoặc**
   - vuốt dọc trên vùng đọc để chuyển câu + phản hồi rung nhẹ.
   Không được làm hỏng: cuộn trang, chạm từ để tra, giữ từ để chọn nhiều từ.
3. **Không hồi quy:** ở chế độ thường, cuộn và chạm từ phải y như cũ.

## Nghiệm thu
Test widget cho: cỡ chữ dòng hiện tại > dòng khác; vị trí nút nằm trong 1/3 dưới;
chạm từ vẫn tra được. Ảnh chụp trước/sau. Ghi `chưa kiểm` cho phần cần máy thật.

---

# READ-RESUME-002 — Hỏi "Tiếp tục phát?" mỗi lần bấm phát làm giảm nhịp nghe

**Mã việc:** `READ-RESUME-002`

Câu đầu tiên trong báo cáo: **EM NHẬN `READ-RESUME-002` — nhánh `{TEN_NHANH}`**

## Hiện trạng đã ĐO

| Sự thật | Chỗ |
|---|---|
| Mỗi lần bấm phát, nếu có `anchor` đã lưu ⇒ **luôn** mở hộp thoại chặn | `widgets/smart_playback_bar.dart:135-152` |
| Hộp thoại là `AlertDialog` **giữa màn hình**, 2 nút "Từ đầu" / "Tiếp tục" | `smart_playback_bar.dart:1252-1305` |
| Không có tuỳ chọn "nhớ lựa chọn" / "đừng hỏi lại" | grep `resumePrompt`, `continuePlayback` = 0 |
| Anchor có `ageText` (tuổi của mốc) nhưng **không** dùng để quyết định | `models/playback_anchor.dart`, dùng ở `:1272` |

## Việc phải làm

1. **Mặc định KHÔNG hỏi.** Bấm phát ⇒ phát tiếp từ mốc, **hiện một SnackBar ngắn
   có nút "Từ đầu"** (hành động hoàn tác được, không chặn). Đây là quy tắc
   "hộp thoại chỉ dùng cho việc không hoàn tác được" trong skill thẩm mỹ.
2. **Thêm cài đặt** `Hỏi lại khi phát tiếp` (mặc định **tắt**) cho người thích
   kiểm soát; bật thì giữ hộp thoại nhưng đổi 2 nút thành **nút lớn 48 dp**.
3. **Mốc quá cũ thì đừng phát tiếp:** nếu `anchor` cũ hơn ngưỡng (đề xuất 7 ngày
   hoặc khác chương/tài liệu đã sửa) ⇒ phát từ đầu và nói rõ lý do bằng 1 dòng.
   Lấy ngưỡng từ dữ liệu có thật, ghi số vào PR, đừng đoán.
4. Giữ nguyên: đóng tài liệu vẫn lưu mốc; "Từ đầu" vẫn xoá mốc.

## Nghiệm thu
Test: có anchor + mặc định ⇒ **không** có `AlertDialog`, có SnackBar, phát từ mốc.
Bật "hỏi lại" ⇒ có hộp thoại. Anchor quá cũ ⇒ phát từ đầu.

---

# READ-COLOR-004 — Tô màu loại từ / mức độ khó chưa thẩm mỹ

**Mã việc:** `READ-COLOR-004`

Câu đầu tiên trong báo cáo: **EM NHẬN `READ-COLOR-004` — nhánh `{TEN_NHANH}`**

## Hiện trạng đã ĐO (đây là gốc của "bôi màu chưa thẩm mỹ")

| Sự thật | Chỗ |
|---|---|
| Mỗi từ được tô bằng một `AnimatedContainer` **riêng**, padding ngang 4, bo góc 4 | `widgets/colored_text_widget.dart:613-624` |
| Nền là màu loại từ với **alpha rất thấp 0.12**; độ khó 0.15 | `lib/models/word_analysis.dart:216-229` |
| Bo góc **4** ở đây, nhưng dòng dùng bo góc **12** | `colored_text_widget.dart:623` vs `text_line_widget.dart:249` |
| Viền chồng thêm 4 loại tín hiệu (độ khó 0.5 / tới hạn đỏ 0.45 / ghi chú amber 0.38 / đã lưu 0.28) | `colored_text_widget.dart:594-608` |
| Padding riêng từng từ ⇒ các ô không thẳng cột, chữ bị "nhảy" khi bật/tắt | `colored_text_widget.dart:616-619` |

**Vì sao trông chưa đẹp:** nền alpha 0.12 gần như không thấy nhưng **vẫn** tạo
đường cắt giữa các từ; bo góc 4 lệch với bo góc 12 của dòng; padding từng ô làm
nhịp chữ không đều; và có tới 4 tín hiệu viền khác nhau cùng lúc ⇒ mắt không biết
cái nào quan trọng.

## Việc phải làm — chọn **một** hướng, ghi lý do, kèm ảnh trước/sau

### OWNER ĐÃ CHỐT (2026-12-10): HƯỚNG A

**Tô theo cụm liên tiếp, KHÔNG theo từng từ rời.** Gom các từ cùng màu **liền
nhau** thành MỘT khối nền, bo góc theo dòng (12 — khớp `text_line_widget.dart`),
bỏ padding riêng từng từ ⇒ mắt thấy "cụm từ loại X", không thấy "đường cắt răng
cưa". Không làm hướng B.

Cách làm gợi ý: nhóm `AnalyzedWord` liên tiếp có cùng `getColor(colorMode)` thành
một `List<AnalyzedWord>`, dựng **một** `Container` nền cho cả nhóm, bên trong vẫn
là các từ chạm được riêng lẻ (giữ nguyên `onTap`/`onLongPressStart` của từng từ).

**Phải giữ:** `HitTestBehavior.opaque` + `onLongPressMoveUpdate` cho chọn nhiều từ,
và **cuộn trang dọc** (owner xác nhận đang tốt). Bắt buộc có test chứng minh cả hai.

**Bắt buộc dù chọn hướng nào:**
- **Giảm tín hiệu chồng:** tối đa **2** tín hiệu cùng lúc (màu loại từ + độ khó).
  Ghi chú/tới hạn/đã lưu ⇒ gom vào **một chấm nhỏ 4 px** ở góc, hoặc chỉ hiện khi
  chạm vào từ. Ghi rõ bạn chọn cách nào.
- **Không hồi quy kéo trang:** owner xác nhận hiện **kéo trang vẫn tốt**. Phải
  giữ: `HitTestBehavior.opaque` + `onLongPressMoveUpdate` cho chọn nhiều từ vẫn
  hoạt động, và cuộn dọc không bị nuốt. **Bắt buộc có test** chứng minh cuộn vẫn
  chạy sau khi đổi.
- Đo trước/sau: số `AnimatedContainer` dựng ra cho một dòng, số màu dùng.

## Nghiệm thu
Test: cuộn trang vẫn hoạt động; chọn nhiều từ vẫn hoạt động; test đếm số ô nền
(mong giảm). Ảnh trước/sau ít nhất 2 chế độ tô màu.

---

# READ-HORIZ-001 — Có nên thêm tuỳ chọn đọc theo chiều ngang?

**Mã việc:** `READ-HORIZ-001`

Câu đầu tiên trong báo cáo: **EM NHẬN `READ-HORIZ-001` — nhánh `{TEN_NHANH}`**

### OWNER ĐÃ CHỐT (2026-12-10): phương án (a) — PHÂN TRANG NGANG, và là TUỲ CHỌN

**Mặc định vẫn là đọc DỌC như hiện nay.** Người dùng nào muốn thì bật "Phân trang
ngang" trong cài đặt đọc. Không ai bị đổi trải nghiệm mà không tự chọn.

Nghĩa là:
- Thêm một công tắc (mặc định **tắt**) — tên đề xuất `Phân trang ngang` /
  `Horizontal paging`. Lưu bền như các cài đặt đọc khác.
- Khi **tắt**: hành vi **Y HỆT hiện nay** — không được đổi gì, kể cả tốc độ cuộn,
  vị trí neo, hay cách tô màu.
- Khi **bật**: lật từng **trang** theo chiều ngang, kiểu sách. Văn bản trong mỗi
  trang **vẫn chảy dọc** — chỉ cách CHUYỂN trang là ngang.
- Bỏ phương án (b) "chữ chạy ngang thật" và (c) "chỉ ở chế độ một dòng" — không
  làm, đã chốt.

Ràng buộc bắt buộc khi bật:
1. **Không phá tô màu / chạm từ / chọn nhiều từ** — mỗi trang vẫn là văn bản dọc
   bình thường, chỉ khác khung nhìn.
2. **Vị trí đọc phải giữ khi bật/tắt và khi mở lại app** — lưu theo `lineIndex`,
   không theo số trang (số trang đổi khi người dùng đổi cỡ chữ).
3. **Đổi cỡ chữ / giãn dòng khi đang bật** phải tính lại số trang mà **không nhảy
   mất chỗ đang đọc**.
4. **TTS đang đọc phải tự lật sang trang chứa câu đang đọc.**
5. Vuốt ngang phải **không nuốt** cử chỉ chọn nhiều từ (giữ từ rồi kéo ngang là
   chọn từ, không phải lật trang) — đây là chỗ dễ hỏng nhất, phải có test.

**Không có mã phụ nào khác** — đây là một phần của `READ-HORIZ-001`, không tách.

## Hiện trạng đã ĐO

| Sự thật | Chỗ |
|---|---|
| Tab Đọc đang **dọc**; các `scrollDirection: Axis.horizontal` hiện có là thanh công cụ, không phải vùng đọc | `read_mode_screen.dart:1026`, `read_bottom_bar.dart:52`, `read_text_action_hooks.dart:121` |
| Việc tô màu/ghép cụm từ giả định dòng chảy **dọc** | `colored_text_widget.dart` (Wrap theo bề ngang) |
| Chế độ một dòng dùng cuộn dọc để bám dòng hiện tại | `read_auto_scroll_policy.dart` |

## Khảo sát phải làm (kèm số, không cảm tính)

1. ~~Ba phương án~~ — **đã chốt (a)** ở trên; giữ lại phần mô tả để tra cứu lịch sử:
   - **(a) phân trang ngang** (lật từng trang như sách, giữ văn bản dọc trong
     trang) — dễ nhất, không phá logic tô màu;
   - **(b) chữ chạy ngang thật** (dòng dài, cuộn ngang) — phá vỡ gần như mọi giả
     định hiện tại (tô màu, chọn từ, auto-scroll, chế độ một dòng);
   - **(c) lật ngang chỉ ở chế độ một dòng** (mỗi câu một "trang" ngang) — hẹp
     nhất, ít rủi ro nhất.
2. **Chi phí từng phương án:** file phải sửa, test phải thêm, rủi ro hồi quy.
3. **Đề xuất của bạn** — kèm lý do và cái giá.

## Nghiệm thu
Owner đã chốt (a) + mặc định dọc. Làm đủ 5 ràng buộc ở trên, kèm test cho
mục 2 (giữ vị trí), 3 (đổi cỡ chữ) và 5 (vuốt không nuốt chọn từ).
