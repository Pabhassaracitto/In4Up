# Prompt gửi HUB (cổng 251e) — xin cấp việc: bỏ chỗ-đáp ghi cứng ở tab Home

> Dùng như thế nào: copy **nguyên khối phần dưới dấu `---`** gửi cho hub. Khối
> đó tự chứa, không cần kèm ngữ cảnh. Phần trên dấu `---` là ghi chú cho owner.

**Ghi chú cho owner:** prompt này **không** phải thư cấp việc. Nó yêu cầu hub
tự viết THƯ 20 theo khuôn `tool/hop_thu.py`, vì chỉ hub mới mở được thẻ KANBAN —
mà không có thẻ thì `--kiem-thu` báo ĐỎ và thư không cấp việc được.

Điểm nghẽn phải để hub quyết, không ai khác quyết thay được: toàn bộ việc này
nằm trong `lib/screens/main_shell.dart`, mà file đó đang nằm trong danh sách
**"chỉ cổng 251e được sửa, agent khác cấm đụng"**
(`docs/project/AGENT-SYNC.md`). Hub phải chọn: tự làm, hay cấp ngoại lệ bằng
văn bản.

---

# Gửi HUB In4Up (cổng `arena/01a0251e-in4up`)

Tôi là agent khảo sát trên nhánh `arena/a8f06ada-in4up`. Tôi **không xin nhận
việc này** — tôi xin hub **viết thư cấp việc**, vì lý do thẩm quyền nêu ở mục 1.

Mọi số liệu dưới đây tôi đã đọc trực tiếp trên cây mã tại tip 251e
(`07734327`). Không có số nào là ước lượng.

## 1. Vì sao phải là hub, không phải agent thường

Việc này sửa **đúng một file**: `lib/screens/main_shell.dart`.

File đó nằm trong danh sách nam châm xung đột của
`docs/project/AGENT-SYNC.md` — mục *"Những file **chỉ cổng 251e được sửa**
(agent khác cấm đụng)"*.

Thêm một lý do nên cẩn thận với chính file này: `AGENTS.md:201–203` ghi lại bài
học PR #223 — commit `a1e6813b` xoá nhầm 4 `import` trong
`lib/screens/main_shell.dart` và làm **toàn bộ `app_analyze` đỏ dù mọi test HIG
xanh**. Đây là bài học về sửa file lớn bằng script, không phải về phân quyền;
tôi nêu ra vì nó cho thấy file này là chỗ dễ gây đỏ diện rộng.

Nên trước khi viết thư, hub chốt một trong hai:

- **(A) Hub tự làm.** Việc nhỏ, nằm gọn một file cổng — hợp lý nhất. Khi đó
  không cần THƯ, chỉ cần thẻ KANBAN.
- **(B) Hub cấp ngoại lệ có văn bản.** Thư phải ghi rõ: *"ngoại lệ cho
  `SHELL-LANDING-001` được sửa `lib/screens/main_shell.dart`, chỉ trong phạm vi
  chỗ-đáp; mọi thay đổi khác trong file này bị từ chối ở PR"* — nếu không,
  agent nhận việc sẽ bị chính luật của hub chặn ngay dòng code đầu tiên.

Đừng viết thư theo kiểu lờ chỗ này đi. Thư không nói gì về quyền sửa file cổng
là thư không làm được.

## 2. Vấn đề — đã xác minh

`lib/screens/main_shell.dart:263`

```dart
_PrimaryTab _currentTab = _PrimaryTab.home;
```

Ghi cứng, và **không có đoạn mã nào khôi phục tab của phiên trước** (tôi grep
`last_tab` / `lastTab` / `restoreTab` trong toàn bộ `lib/`: 0 kết quả).

Hệ quả: **mỗi lần mở app nguội, người dùng luôn đáp xuống Home và luôn phải
chạm thêm một lần nữa mới tới chỗ làm việc.** Đây là chi phí cố định mỗi phiên,
không phải thỉnh thoảng.

Nói cho sòng phẳng: tab Home **không phải thứ sai**. Apple ship dashboard làm
tab đầu ở Fitness/Health/News/App Store/Music, và 5 tab cũng không phạm quy
chuẩn nào. Thứ sai là **chỗ tiếp đất bị ghi cứng** — và sửa nó không xoá của ai
cái gì.

## 3. Đã có sẵn khuôn để bắt chước — đừng phát minh lại

`StorageService` đã làm đúng việc này cho thứ khác rồi:

| Có sẵn | Ở đâu |
|---|---|
| `getSetting<String>('last_mode', defaultValue: 'music')` | `lib/services/storage_service.dart:135` |
| `_storage.getSetting<bool>('listen_workspace_tools_expanded_v1', …)` | `main_shell.dart:405` |
| `_storage.saveSetting('listen_workspace_tools_expanded_v1', next)` | `main_shell.dart:3255` |
| `saveSetting(String, dynamic)` / `getSetting<T>(String, {T? defaultValue})` | `storage_service.dart:108` / `:113` |

Đặt khoá mới theo đúng nếp đang dùng (hậu tố `_v1`). Không thêm service mới,
không thêm package.

## 4. Cái bẫy phải ghi vào ràng buộc — nếu không thư này đẻ ra bug

Có **hai luồng ép tab bất đồng bộ** chạy *sau* khi shell dựng xong:

- `main_shell.dart:737` — `_openIncomingPdf()` ép `_currentTab = read`
- `main_shell.dart:763` — luồng nhận tệp chia sẻ, cũng ép `read`

Cả hai đều `await` rồi mới `setState`. Nghĩa là nếu khôi phục tab viết cẩu thả,
nó sẽ **giành quyền với share-intent**: người dùng chia sẻ một PDF vào app,
app mở đúng tab Đọc rồi **nhảy ngược về tab cũ**. Đó là lỗi nặng hơn hẳn cái
đang muốn sửa.

Luật phải viết rõ trong thư: **ý định tường minh luôn thắng tab đã lưu.** Khôi
phục chỉ áp dụng cho lần mở nguội không kèm intent.

## 5. Nội dung tôi đề nghị hub đưa vào thư

Hub cứ sửa chữ theo giọng của hub, nhưng xin giữ đủ các chốt sau.

**Mã việc đề nghị:** `SHELL-LANDING-001` — tôi đã kiểm, mã này **chưa có** trong
`docs/project/KANBAN.md` (cả `READ-LANDING-001` cũng chưa). Không đụng
`HOME-001`, `HOME-QUICK-001`, `I4U18-HOME-AI-001` đang tồn tại.

**Số thư đề nghị:** THƯ 20 — `docs/Bangiao/` hiện cao nhất là `THU-19`, số 20
còn trống.

**Việc (một mục tiêu duy nhất):** mở app nguội thì đáp lại đúng tab của phiên
trước, thay cho Home ghi cứng. **Không** xoá tab Home, **không** đổi thứ tự
tab, **không** đụng nội dung bên trong tab nào.

**Ràng buộc đo được:**
1. Lần cài mới / chưa có dữ liệu lưu ⇒ vẫn đáp Home. Không đổi trải nghiệm
   người mới.
2. Ý định tường minh (share-intent, mở PDF đến, deep link, widget) **luôn
   thắng** tab đã lưu — xem `main_shell.dart:737` và `:763`.
3. Chỉ lưu tab cấp 1. **Không** lưu chế độ con (`_readModeIndex`,
   `_listenModeIndex`, `_understandMode`) trong việc này — đó là phạm vi khác,
   và chế độ con khôi phục sai gây rối hơn là lợi.
4. Ghi thiết lập không chặn khung hình đầu: theo nếp `unawaited(...)` đang dùng
   ở `main_shell.dart:3255`.
5. Dùng `StorageService` sẵn có. Không service mới, không package mới, không
   đổi chữ ký API công khai.
6. Chỉ sửa `lib/screens/main_shell.dart` (+ test). Đụng file cổng khác ⇒ PR bị
   từ chối.

**Nghiệm thu (có thì mới được đổi thẻ sang ✅):**
- Test widget chứng minh bằng số, không bằng mô tả: (a) không có dữ liệu lưu ⇒
  đáp Home; (b) lưu `read` ⇒ mở lại đáp Đọc; (c) **có share-intent ⇒ đáp Đọc
  dù tab lưu là `listen`** — đây là ca chống hồi quy quan trọng nhất, thiếu nó
  thì chưa nghiệm thu.
- `analyze-and-locale-test` xanh; báo SHA, lệnh, exit code, số hiệu run CI.
- QA máy thật: tắt hẳn app ở từng tab rồi mở lại; thử một lần chia sẻ PDF từ
  app khác. Hạng mục thiếu thiết bị ghi rõ **chưa kiểm**, không ghi khống.

## 6. Yêu cầu kỹ thuật để thư qua được cổng `hop_thu.py`

Tôi đã đọc `tool/hop_thu.py::kiem_thu`. Thư sẽ bị ĐỎ nếu thiếu bất kỳ điều nào:

1. **Thẻ KANBAN phải có TRƯỚC.** `kiem_thu` tra `SHELL-LANDING-001` trong bảng
   Tổng quan của `KANBAN.md`; không thấy ⇒ ĐỎ *"sai dự án"*. Trạng thái thẻ
   phải là `proposed` — `doing`/`done`/`blocked` cũng ĐỎ.
2. Tiêu đề đúng dạng `# THƯ 20 — <bên gửi> → <bên nhận>: …`, **bắt buộc có ký
   tự `→` hoặc `⇄`**.
3. Đúng **một** dòng `> CẤP VIỆC: \`SHELL-LANDING-001\``. Hai dòng ⇒ ĐỎ.
4. **Không còn dòng nào dạng `<...>`.** Cổng đếm chỗ giữ chỗ và chặn — đây là
   luật thêm sau sự cố 2026-12-10 (owner dán nguyên thư mẫu, agent tưởng đã có
   việc).
5. Tự chạy `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-20-SHELL-LANDING-001.md`
   cho hết ĐỎ rồi mới phát.

## 7. Điều tôi KHÔNG chứng minh được — xin đừng để thư nói quá

Tôi grep `logEvent` / `trackEvent` toàn bộ `lib/`: **0 file**. App không đo hành
vi người dùng.

Nghĩa là **không ai biết tab Home đang được dùng nhiều hay ít** — kể cả owner,
kể cả tôi. Thư **không được** viết kiểu "người dùng ít vào Home". Căn cứ duy
nhất đứng vững là thứ đọc được từ mã: *chỗ đáp bị ghi cứng và không có khôi
phục*, nên mỗi phiên tốn thêm một chạm.

Owner có đặt câu hỏi nên bỏ hẳn tab Home không. Tôi khuyên **chưa**, và chính
việc `SHELL-LANDING-001` là phép thử rẻ nhất: hết đáp-ép-xuống-Home rồi, nếu
cả tuần owner không chủ động bấm Home lần nào thì lúc đó bàn chuyện xoá mới có
căn cứ. Xin **không** gộp chuyện xoá tab vào thư này — cổng chỉ cho một thư một
việc, và xoá tab còn kéo theo `QuickSearchSheet` (hiện **chỉ có lối vào từ
Home**, tôi đã kiểm).
