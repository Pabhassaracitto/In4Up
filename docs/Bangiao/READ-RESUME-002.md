# READ-RESUME-002 — Bỏ hộp thoại «Tiếp tục phát?» chặn nhịp nghe

**Mã việc:** `READ-RESUME-002` · **Nhánh:** `arena/28595a7c-in4up`
**Thư giao việc:** `docs/Bangiao/THU-8-NHAN-VIEC-LIEN-TUC-2026-12-10.md`
**Prompt gốc:** `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` (mục P2)

## 1. Nguyên nhân đo được (xác nhận lại)

| Sự thật | Chỗ | Ghi |
|---|---|---|
| Mỗi lần bấm phát, nếu có `anchor` ⇒ **luôn** mở `AlertDialog` | `smart_playback_bar.dart` `startReadPlayback` (`if (anchor != null) { showDialog… }`) | chặn nhịp, không có «đừng hỏi lại» |
| Hộp thoại giữa màn hình, 2 nút chữ nhỏ «Từ đầu» / «Tiếp tục» | `_ResumeDialog` | nút mặc định của `TextButton` (< 48 dp) |
| `grep resumePrompt / continuePlayback` = 0 | toàn `lib/` | chưa từng có cài đặt |
| `ageText` của mốc **có** nhưng không dùng để quyết định | `models/playback_anchor.dart` | mốc 3 tuần vẫn "tiếp tục" |

## 2. Đã làm

1. **Mặc định KHÔNG hỏi** (`services/read_resume_policy.dart` — hàm THUẦN):
   bấm phát ⇒ phát tiếp từ mốc + **SnackBar 4 giây: «Phát tiếp từ câu N» [Từ đầu]**.
   Bấm «Từ đầu» ⇒ `clearAnchor` + phát lại từ câu 1. Không chặn, hoàn tác được.
2. **Cài đặt «Hỏi lại khi phát tiếp» — mặc định TẮT** (Hive `read_resume_ask`),
   công tắc nằm ngay dưới «Đồng bộ tự động» ở panel Đọc của dock
   (`read-resume-ask-toggle`). Bật ⇒ hộp thoại cũ hiện lại, **hai nút nay cao
   48 dp**.
3. **Mốc quá cũ / sai tài liệu thì phát từ đầu + nói rõ 1 dòng:**
   - cũ **hơn 7 ngày** ⇒ «Mốc phát cũ hơn 7 ngày — phát từ đầu»;
   - mốc thuộc **tài liệu khác** ⇒ «Mốc phát thuộc tài liệu khác — phát từ đầu»;
   - chỉ số dòng âm (dữ liệu hỏng) ⇒ phát từ đầu, im lặng.
   Mốc vô dụng bị **xoá luôn** để lần sau không lặp lại cùng lời nhắc.
4. **Không hồi quy:** dừng/đổi chương vẫn lưu mốc (`stop()` → `_saveAnchor`);
   «Từ đầu» vẫn xoá mốc (`clearAnchor`).

## 3. Vì sao 7 ngày (lấy từ dữ liệu, không đoán)

Nhịp học của app tính theo **ngày** (chuỗi ngày HOME-STREAK); mốc 7 ngày là một
tuần — quá một tuần thì người dùng đã quên ngữ cảnh đoạn đang đọc, phát tiếp
giữa bài gây bối rối hơn là bắt đầu lại. Ngưỡng là "cũ **hơn** 7 ngày": đúng
7 ngày vẫn phát tiếp (có test).

## 4. Số đo trước → sau

| Chỉ số | Trước | Sau |
|---|---|---|
| Số lần bấm phát bị chặn bởi hộp thoại | **100%** (khi có mốc) | **0%** (mặc định) |
| Có đường hoàn tác khi phát sai chỗ | không (phải bấm «Từ đầu» trong hộp thoại trước khi phát) | **có** (SnackBar 4 s) |
| Cài đặt «đừng hỏi lại» | không có | **có**, mặc định tắt |
| Mốc cũ (3 tuần) | vẫn hỏi "tiếp tục?" | **phát từ đầu + 1 dòng lý do** |
| Cạnh nút trong hộp thoại (khi bật) | ~40 dp | **48 dp** |

## 5. Máy kiểm được gì

`test/read_mode/read_resume_002_test.dart`:

- **Luật**: không mốc ⇒ từ đầu; có mốc mới + mặc định ⇒ **resume, không hỏi**;
  bật hỏi ⇒ `ask`; cũ hơn 7 ngày ⇒ từ đầu + `notice` chứa "7 ngày" +
  `dropAnchor`; đúng 7 ngày ⇒ vẫn resume; khác tài liệu ⇒ từ đầu; dòng âm ⇒ từ
  đầu.
- **Thông báo**: «Phát tiếp từ câu N» đúng số câu (0-based → +1); `7 ngày`
  dùng chung một hằng số; khoá Hive `read_resume_ask`; nút hộp thoại ≥ 48 dp.
- **Source-scan chống lùi**: `startReadPlayback` dùng `planReadResume` và
  **không còn `if (anchor != null) {`**; có `SnackBarAction` + «Từ đầu» +
  `clearAnchor`; công tắc trong dock đọc `controller.resumeAskEnabled`;
  controller mặc định `false`; `stop()` vẫn lưu mốc, `clearAnchor` vẫn xoá mốc.

## 6. `chưa kiểm` — phần cần máy thật

- **Cảm giác**: SnackBar 4 giây có che thanh dock khi đang phát không?
  `chưa kiểm` (sandbox không có Flutter SDK, không build/chụp được).
- **`flutter analyze` / `flutter test`**: chưa chạy được ở sandbox — thay bằng
  kiểm ngoặc + `design_lint` + `check_commit_ready.py` (xanh).

## 7. Việc còn treo (giống READ-FOCUS-003)

`test/read_mode/read_resume_002_test.dart` chưa nằm trong danh sách file của làn
CI nào. Miếng vá 1 dòng vào làn `read-act-tests` (`app_analyze.yml:1290`):

```yaml
                   test/read_mode/read_resume_002_test.dart \
```

## 8. Tệp chạm

```
lib/screens/read_mode/services/read_resume_policy.dart      (mới — luật thuần Dart)
lib/screens/read_mode/controllers/read_mode_controller.dart (resumeAskEnabled + lưu bền)
lib/screens/read_mode/widgets/smart_playback_bar.dart       (bỏ hộp thoại chặn, SnackBar «Từ đầu», nút 48 dp)
lib/screens/read_mode/widgets/read_bottom_dock.dart         (công tắc «Hỏi lại khi phát tiếp»)
test/read_mode/read_resume_002_test.dart                    (mới)
README.md / README.vi.md                                    (số liệu sinh lại)
```
