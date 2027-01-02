# PLAN-065 Phase 4b S2 — Ôn tập WordEntry trên nút mindmap — Báo cáo slice

**Branch**: `arena/689b69a6-in4up` (cơ sở `8b78418`). **Slice**: S2 của Phase 4b.
**Ngày báo cáo**: 2027-01-02. **Trạng thái**: implementation và PLAN-065 regression đã xanh trên commit code `aea1740`; lane Analyze rộng còn failure cabin date-bomb có sẵn, còn QA trên thiết bị thật.

## 1. Scope đã thực hiện

Nối từng `MindNode` với một `WordEntry` sẵn có theo đúng `WordEntry.id`; không
tạo identity, từ vựng hoặc scheduler mới. Liên kết là additive:

- JSON: khóa `wid`; JSON cũ thiếu khóa vẫn đọc bình thường.
- Dàn ý: dòng phụ `@word <WordEntry.id>` gắn vào nút gần nhất, không tạo nút con.
- Sheet hành động hiện có: «Gắn từ vựng» / «Bỏ gắn từ vựng» khi kho từ vựng
  sẵn sàng. Picker chỉ liệt kê entry sẵn có; không có nhánh tạo từ mới.

Nút đã gắn đổi nền/viền theo `mới / đang học / đã thuộc` bằng token `AppColors`.
Chế độ «Ôn tập» tự ẩn khi không có entry đã gắn hoặc kho từ vựng chưa sẵn sàng.
Chạm nút đã gắn trong chế độ này mở thẻ lật: mặt chữ (`WordEntry.word`) trước,
mặt nghĩa (`WordEntry.meaning`) sau khi chạm; chỉ sau khi lật mới hiện bốn nút
Lại / Khó / Tốt / Dễ.

Điểm đi qua đúng đường ray sẵn có:
`VocabularyProvider.reviewWordSkill(wordId, Skill.understand, quality)` với
`quality = 1 / 3 / 4 / 5`, tương ứng Again / Hard / Good / Easy trong
`single_word_review_screen.dart`. Không sửa FSRS, SM-2, `learn_by_heart`,
`pdf_geometry.dart`, Rust/shim hay tạo scheduler song song. Provider notify
làm màn vẽ lại; callback chấm điểm cũng yêu cầu `setState` để màu/badge cập
nhật ngay trong phiên.

Nút chưa gắn giữ hành vi cũ: chạm gập/mở nhánh, thumbnail/loa ưu tiên như S1,
và giữ lâu/mở sheet hành động không bị chiếm bởi luồng ôn tập.

## 2. Thành phần chính

- `lib/features/mindmap/mind_node.dart`: `wordId`, `attachWord`/`detachWord`,
  `hasWordLink`, JSON `wid` additive và xử lý ID rỗng/padding.
- `lib/features/mindmap/mind_outline.dart`: parse/serialize `@word` theo cùng
  khuôn dòng phụ `@img`/`@aud`.
- `lib/features/mindmap/mind_word_review.dart` (mới): ánh xạ trạng thái nhớ →
  token, thang quality SM-2, port nối `VocabularyBridge`/`VocabularyProvider`,
  badge và thẻ lật/chấm điểm.
- `lib/features/mindmap/mind_map_screen.dart`: chế độ ôn tập, hit-test nút đã
  gắn, painter/outline màu trạng thái, picker gắn/bỏ entry sẵn có. Canvas Map
  được giữ đúng `canvasSize` trong `InteractiveViewer(constrained: false)` để
  GestureDetector nhận chạm/giữ lâu trên toàn bộ nút. Trạng thái layout
  Sơ đồ/Dàn ý và bật Ôn tập được tách riêng để review vẫn hoạt động ở Dàn ý.
- `tool/priority_native_pack.json` + `lib/core/language/generated_priority_native_pack.dart`:
  9 chuỗi UI mới, đủ 8 locale (`en`, `zh`, `zh_TW`, `hi`, `si`, `my`, `th`, `ja`).

## 3. Test đã thêm

- Pure tests trong `test/mindmap/mind_outline_test.dart`: trạng thái nhớ và
  token, thang `1/3/4/5`, JSON `wid` round-trip và backward-compat, `@word`
  round-trip/không tạo nút con, attach/detach và ID rỗng.
- Widget tests trong `test/mindmap/mind_map_screen_test.dart`: fake
  `MindWordReviewPort` + fake `WordEntry`; chạm nút Map → lật mặt chữ/mặt nghĩa
  → chấm Tốt → kiểm tra quality 4 và badge «Đang học» cập nhật; gắn entry sẵn
  có mà số lượng WordEntry không đổi; nút chưa gắn giữ gập/mở và sheet giữ lâu;
  sau khi đổi sang Dàn ý vẫn mở và lật thẻ ôn tập.

Các widget test dùng locale `vi` + `Global*Localizations.delegate` như harness
hiện có. Không dùng drag cố định.

## 4. Cổng cục bộ

- `python3 tool/dart_glass_lint.py --quiet`: **0 lỗi** (1201 file lib).
- `python3 tool/design_lint.py`: **không tái phát**.
- `python3 tool/gen_tab_palette.py --check`: **OK**.
- `python3 tool/gen_design_preview.py --check`: **OK**.
- `python3 tool/generate_priority_native_pack.py --check`: **OK — 4969 entry**.
- `git diff --check`: **OK**.

`python3 tool/refresh_readme_stats.py --check` local vẫn báo README/KANBAN stats
lệch do số file mới; README là file nam châm nên agent không tự sửa. CI Design
guard cập nhật bản checkout tạm trước khi kiểm như cấu hình hiện hành. Không
tuyên bố `check_commit_ready.py` xanh ở local.

## 5. Regression CI

- Commit code đã kiểm: `aea1740` (`aea1740f1e11b40841a5082d27e84ed158235295`); báo cáo này là commit docs riêng, không thay đổi code.
- PLAN-065 regression: **success**, run **53327931380**; cả hai job
  `plan065-regressions` và `in4up_docs package analyze + test` đều completed.
- URL: https://github.com/Pabhassaracitto/In4Up/actions/runs/53327931380
- Design guard: **success**, run **53327931381**.
- Deploy Flutter web: **success**, run **53327931379**.
- App Analyze + Locale Test: run **53327931418**; step `Analyze full app`
  **success**. Job `vocabulary-form-regressions` **failure** do cabin
  date-bomb (`cabin_vocab_bridge_test.dart`, expected 2027-01-01 nhưng context
  gốc ở thời điểm hiện tại); không phải lỗi S2 và plan cấm sửa cabin date-bomb.
  Các test phụ còn lại của lane rộng không được coi là đã hoàn tất tại chốt báo cáo.
- Web preview: **skipped**, run **53327931453** (không phải kết quả build).

Các run cũ `53312695203` và `53314297540` từng đỏ ở hai widget test Map; đã
sửa canvas/hit-test và xác nhận lại trên HEAD mới, không dùng run cũ làm bằng
chứng xanh. `Analyze full app` ở run Analyze trước đã success; lane còn có
failure đã biết ở `cabin_vocab_bridge_test.dart` (cabin date-bomb), theo INV
của plan không được sửa trong lát S2.

## 6. Nợ QA máy thật — CẦN TRÊN THỰC CÀI

Sandbox không có Flutter SDK/thiết bị thật; chưa tuyên bố chạy được trên máy.
Cần QA thực tế:

1. Hit-test Map trên `InteractiveViewer` ở zoom/thước thật, gồm nút có ảnh/loa
   và nút chưa gắn; giữ lâu sheet không bị luồng ôn tập chiếm.
2. Thẻ bottom sheet trên màn hình nhỏ/ngôn ngữ dài: lật, cuộn nghĩa dài và bốn
   nút chấm điểm không tràn; SafeArea/home indicator.
3. `VocabularyProvider` + Hive thật: `reviewWordSkill` lưu bền, notify và màu
   cập nhật sau khi restart; kiểm tra đúng trục `Skill.understand`.
4. Picker gắn/bỏ entry thật với kho có/không có từ; tự ẩn khi provider thiếu,
   không hiện nút chết và không tạo identity mới.
5. Kiểm trực quan ba trạng thái màu trên thiết bị và các locale ưu tiên; dữ
   liệu outline/JSON cũ không có `wid`/`@word` vẫn mở bình thường.

## 7. Commit

- `bc2b7a9` feat(mindmap): Phase 4b S2 — link WordEntry review on nodes
- `5779a1b` fix(mindmap): finish S2 review interactions
- `78d6159` test(mindmap): Phase 4b S2 — review flow and compatibility
- `6dad1aa` test(mindmap): cover unlinked long-press compatibility
- `91ef5bc` fix(mindmap): size map canvas for node gestures
- `b54345c` fix(mindmap): preserve canvas gestures in interactive viewer
- `aea1740` fix(mindmap): keep review active in outline mode

Commit feat/fix và test tách bạch; báo cáo này được commit riêng sau khi cập
nhật kết quả regression đúng HEAD.
