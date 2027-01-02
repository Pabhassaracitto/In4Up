# PLAN-065 Phase 4b S1 — Mindmap media (images + audio) trên nút — Báo cáo slice

**Branch**: `arena/e1f2688a-in4up` (cơ sở `95e8418`). **Slice**: S1 của Phase 4b.
**Ngày báo cáo**: 2027-01-02. **Trạng thái**: ✅ hoàn thành — regression CI xanh.

## 1. Scope đã thực hiện

Gắn **ảnh** và **âm thanh** lên nút mindmap, cả hai chế độ (Sơ đồ + Dàn ý),
theo PLAN-065 §14. Chỉ đụng `lib/features/mindmap/` + điểm gắn media-pick
chung (không fork). **Không đụng** hệ thống review/SRS (S2), engine/Rust (S5),
`pdf_geometry.dart` hay quy ước rect đã lưu.

## 2. Cú pháp dàn ý chữ cho tham chiếu ảnh/âm thanh (@img/@aud)

Design: ref được ghi thành **dòng phụ**, không là nút. Parser gắn ref vào
nút vừa thêm gần nhất (`stack.top`), tuyệt đối không dựng thành nút con.

- **Dòng ref**: `@img <ref>` / `@aud <ref>` — standalone, tiền tố `@img ` /
  `@aud ` + đường dẫn/ref.
- **Thụt lề**: ref của **gốc** đứng đầu body (không thụt); ref của **con**
  thụt sâu hơn nút nó thuộc **một cấp** (2 khoảng trắng). Khi parser gặp
  dòng `@img`/`@aud`, nó gắn vào `stack.top` và **không đổi** `headingBase`/
  depth — ref không tạo nút, không lệch cấu trúc cây.
- **Round-trip**: `mindOutlineText` in ref; `parseMindOutline` đọc lại ra
  đúng ref. Đã test cho gốc + con + cây lồng.
- **Tương thích ngược**: dàn ý cũ **không có** dòng `@img`/`@aud` ⇒ parser
  không đụng tới, cấu trúc giữ nguyên (test backward-compat).
- **JSON**: khóa `img` / `aud` additive — JSON cũ thiếu khóa vẫn đọc bình
  thường, không hỏng dữ liệu.

Cú pháp này được document trực tiếp trong header `mind_outline.dart`.

## 3. Thành phần đã viết

### Mô hình — `mind_node.dart`
`imageRef`/`audioRef` mutable. `attachImage`/`attachAudio` (từ chối ref rỗng/
cắt khoảng trắng), `detachImage`/`detachAudio`, `hasMedia`. JSON keys `img`/`aud`.

### Dàn ý — `mind_outline.dart`
Pattern `@img`/`@aud` + parser gắn `stack.top` + serializer in ref thụt sâu
hơn một cấp. Round-trip chính xác, backward-compat.

### Seam chọn media — `mind_media_picker.dart` (mới)
`MindMediaPicker.pickImage`/`pickAudio` statics, gán đè được cho test. Dùng
`FilePicker.pickFiles` (file_picker) — **reuse shared entry point, không fork**.
Độ dài mở rộng audio: `[mp3, m4a, wav, opus, flac, aac]`.

### Truyền phát âm thanh — `mind_node_audio.dart` (mới)
- `MindNodeAudioPort` (abstract): `setSource`/`play`/`stop`/`dispose`/`playingStream`.
- `_JustAudioNodeAudio`: impl just_audio, `File.existsSync` guard trước khi
  setSource — tệp mất ⇒ `setSource` trả false (không crash).
- `MindNodeAudioController extends ChangeNotifier`: giữ `activeRef`, `isPlaying`,
  `toggle`/`play`/`stop`. Subscribe `playingStream` ở **thân constructor**
  (không phải field initializer — field initializer không có `this` ⇒ không
  gọi `notifyListeners`). `dispose` cancel subscription + dispose player.
  Mirror pattern boundary just_audio hẹp (shadowing) + hủy hợp tác (dict).

### Màn hình — `mind_map_screen.dart`
- Cache ảnh `_nodeImages` (≤32, preload `File.readAsBytes` + `decodeImageFromList`).
- **Map**: painter vẽ thumbnail (top-right, 20×20) + icon loa (top-left, 20×20).
  Icon vẽ bằng **hình học thuần** (Path/Arc/DrawRRect) — `dart:ui` bản này
  **không export** `IconPainter`/`IconStyle`, nên không phụ API thiếu.
  Hit-test qua `_thumbnailHitRect`/`_speakerHitRect` + `_hitMargin` (giãn 4 phía).
- **Outline**: `_buildOutlineThumb` (44×44 chạm, visual 28×28, `File.existsSync`
  kiểm trước — tệp mất ⇒ icon `broken_image` trực tiếp, không phụ `errorBuilder`
  của `Image.file`); icon loa `IconButton` (pause/volume_up, đổi màu `accentListen`).
- Hành động: `_attachImage`/`_attachAudio`/`_removeImage`/`_removeAudio`;
  `_openImage` (File.existsSync guard + Dialog/InteractiveViewer + Đóng — reuse
  pattern `openOcrPageSource`); `_toggleNodeAudio` (phát tại nút, tap lại = dừng);
  `_showLightError` (SnackBar nhẹ, không crash).
- Sheet hành động: tile «Gắn ảnh»/«Bỏ ảnh» + «Gắn âm thanh»/«Bỏ âm thanh»
  (conditional theo ref có/không).
- State subscribe `_audio` (ChangeNotifier) để đổi icon khi trạng thái thay đổi.

### i18n
7 string mới qua priority pack (8 locale: en/hi/zh/zh_TW/si/my/th/ja):
Gắn ảnh, Bỏ ảnh, Gắn âm thanh, Bỏ âm thanh, Phát hoặc dừng, Không mở được
tệp ảnh, Không mở được tệp âm thanh. Import `localized_material.dart`, dùng
`context.uiText(...)`.

## 4. Test

- **Round-trip pure Dart** (`test/mindmap/mind_outline_test.dart`):
  `@img`/`@aud` qua dàn ý (gốc + con + cây lồng), backward-compat, mô hình
  attach/detach, `MindNodeAudioController` (fake port: play/stop/toggle,
  tệp mất ⇒ báo lỗi không phát), seam picker (overridable).
- **Widget** (`test/mindmap/mind_map_screen_test.dart`): gắn ảnh + thumbnail
  (tệp mất ⇒ badge placeholder không crash); chạm thumbnail ảnh mất ⇒ báo
  lỗi nhẹ không mở dialog; gắn âm thanh + chạm loa phát/dừng đổi icon;
  tệp mất ⇒ báo lỗi không phát; menu hiện «Bỏ ảnh»/«Bỏ âm thanh».
  Dùng fake picker + fake player (fake port) + fake ref pointing đến tệp
  **không tồn tại** (graceful error, không crash).

## 5. Regression CI

- **Workflow**: `.github/workflows/plan065_tests.yml` (lane PLAN-065).
- **Run-id (HEAD đúng)**: **53298318159** — **conclusion: success**.
  URL: https://github.com/Pabhassaracitto/In4Up/actions/runs/53298318159
- Job `plan065-regressions`: XFDF import/export + mindmap (outline/media/
  layout/edit/map_screen) + great_library + slides + knowledge + sheets + i18n.

## 6. Cổng cục bộ (local gates)

- `dart_glass_lint.py --quiet`: **0 lỗi** (1200 file lib).
- `design_lint.py`: **không tái phát** (đón 151/766 so với baseline).
- `generate_priority_native_pack.py --check`: **OK** (4960 entry, 8 locale).
- `nam_cham_guard.py`: **pass** (README/KANBAN/workflow không bị đụng —
  README là file nam châm, agent không ghi; số liệu README do cổng
  `readme_stats_fix.py` cập nhật sau land).

## 7. QA debt — CẦN TRÊN THỰC CÀI (REAL-DEVICE)

**Sandbox không có Flutter SDK / cargo / thiết bị thật** — validate qua CI
(đã xanh) + đọc annotation. Các mục **chưa chạy trên thiết bị thật**, cần
QA thực tế trước khi nhận slice:

1. **Media picker thật**: `FilePicker.pickFiles` thực tế trên Android/iOS —
   quyền storage/photo, picker UI, trả ref đúng tệp. Test dùng fake picker.
2. **just_audio thật**: phát âm thanh thực tế từ tệp được chọn — chất lượng
   âm, thời lượng, tự dừng khi phát hết, chuyển nút. Test dùng fake port.
3. **Render ảnh thật**: `decodeImageFromList` + painter thumbnail + viewer
   InteractiveViewer trên thiết bị thật (các định dạng ảnh, ảnh lớn).
4. **Hit-test map thật**: chạm thumbnail/speaker trên CustomPaint ở các tỷ
   lệ zoom (InteractiveViewer) — đảm bảo vùng chạm không lệch.
5. **Permission auto-hide**: nếu permission thiếu, tile gắn ảnh/âm thanh
   phải **tự ẩn** theo gate/`isAvailable` của app (không hiện nút chết,
   không tự yêu cầu quyền khi mở app). Cần kiểm tra trên thiết bị thiếu
   quyền.
6. **Performance**: preload ≤32 ảnh — kiểm tra RAM/jank trên cây lớn.

**Không claim "runs" trên thiết bị thật** — chỉ CI xanh + code review.

## 8. Commit

- `f28a183` feat(mindmap): Phase 4b S1 — attach image/audio to mindmap nodes
- `63c917e` test(mindmap): Phase 4b S1 — round-trip + widget tests
- `97e7c52` fix(mindmap): Phase 4b S1 — import + audio ctor compile fixes
- `c9077f9` fix(mindmap): Phase 4b S1 — Rect.inflate + IconStyle const + test leaf node
- `2190eca` fix(mindmap): Phase 4b S1 — ui.-prefix IconPainter/IconStyle + _hitMargin helper
- `b85fca9` fix(mindmap): Phase 4b S1 — vẽ icon bằng hình học thay IconPainter
- `3da82a5` fix(mindmap): Phase 4b S1 — existsSync-gated outline thumb + reopen sheet in test

Commit tách feat/test (+ fix follow-up cho compile/test issues phát hiện qua CI).
