# PLAN-065 Phase 2 — Bộ prompt uỷ quyền S1–S5

> Chốt 2026-12-29 (owner duyệt mô hình: prompt giao việc từng lát →
> sub-agent thi công trên branch riêng → integrator nghiệm thu trước
> khi merge). Baseline: `58c97ee` trên `arena/97d1779c-in4up` (Phase 1
> đóng, B1–B20 đạt). Phase 3 chưa viết prompt — chờ owner xác nhận
> phạm vi (§11 câu 3 trong PLAN-065 chính). Phase 4 tuỳ chọn, không
> thuộc bộ này.

## Cách dùng bộ prompt

- Mỗi lát S1–S5 là **một prompt độc lập**: copy nguyên khối prompt của
  lát (đã gồm khối chung) giao cho sub-agent trên branch riêng đặt tên
  `phase2/s<n>-<slug>` từ baseline mới nhất đã merge.
- Thứ tự: **S1 tuần tự trước** (nền móng `kind`/locator). S2, S3, S4 chạy
  **song song sau S1**. S5 làm **cuối, tuần tự** (đụng điểm nóng UI).
- Sub-agent nộp: các commit theo khuôn `feat(...)`/`test(...)` tách
  bạch + báo cáo gồm run-id hồi quy (`plan065_tests.yml`), run-id corpus
  (`plan065_corpus.yml`) đúng HEAD, và khẳng định annotations sạch ngoài
  cabin date-bomb có từ trước.
- Integrator nghiệm thu theo checklist cuối file này rồi mới merge;
  không merge khi thiếu bằng chứng CI.

## Khối chung — invariant bắt buộc mọi lát (đã gồm trong từng prompt)

1. Không sửa Rust (engine + shim) và không đổi
   `lib/features/pdf_reader/.../pdf_geometry.dart` hay quy ước rect đã
   lưu (lớp chuyển đổi S6 giữ nguyên, kể cả nhánh xoay 180 thực nghiệm).
2. Mọi path truyền xuống engine phải **tuyệt đối** (`MobileSession.open`
   từ chối path tương đối).
3. Cổng ghi ở facade `in4up_docs` fail-closed: không tự thêm tool ngoài
   danh sách lát này cho phép; cần thêm tool phải dừng và báo cáo.
4. i18n: chuỗi mới đăng ký **cả hai** file
   `tool/legacy_ui_english_overrides.json` và
   `lib/core/language/generated_legacy_ui_fallbacks.dart`, khớp nguyên
   văn với literal trong code, JSON hợp lệ. Không chạy generator (đang
   hỏng từ trước).
5. Widget test: mọi nút/kỳ vọng dưới fold dùng
   `scrollUntilVisible` + `ensureVisible` — tuyệt đối không drag theo
   số pixel cố định. Màn dùng `uiText` trong test phải có locale `vi` +
   delegate `Global*`. Không gọi hàm `async` bên trong callback
   `setState`.
6. Sandbox phát triển không có flutter/cargo: validate qua CI. Đọc lỗi
   qua `gh api repos/Pabhassaracitto/In4Up/check-runs/<job>/annotations`
   (tải log thô hay lỗi EOF do blob storage).
7. Corpus: workflow tự chạy khi push; nếu dispatch tay thì chỉ dispatch
   **một lần** rồi chờ đúng run đó (dispatch chồng bị cancel).
8. Không sửa test cabin date-bomb
   (`test/cabin/cabin_vocab_bridge_test.dart`) — ngoài phạm vi, hub/Cabin
   quyết.
9. Trước mỗi commit kiểm `git log -1` trên remote khớp HEAD mong đợi
   (sandbox từng reset HEAD về base); push chỉ branch được giao.

## Prompt S1 — Nền móng `kind` + locator (tuần tự, làm trước)

```
Thi công PLAN-065 Phase 2 lát S1 — nền định danh loại tài liệu.

Bối cảnh: Phase 1 đã đóng tại baseline 58c97ee (Document Tools headless,
burn-in B1-B20). Phase 2 đưa Office nguyên bản vào đường ống học; lát
nền này thêm trục `kind` (Pdf/Word/Slides/Sheets) cho DocumentInfo và
Evidence.locator theo đúng tinh thần "mở lại đúng vị trí nguồn" của
schema MVA, không phá locator cũ. Đọc trước: PLAN-065 §Phase 2, §10.2;
schema doc_info thật trong third_party/artefact (tools.rs + lib.rs);
model DocumentInfo và Evidence.locator hiện tại trong lib/ (grep).

Việc phải làm:
1. Thêm enum DocumentKind {pdf, word, slides, sheets} ở tầng dùng chung
   hợp lý nhất (đề xuất trong báo cáo trước khi code nếu có hai lựa
   chọn). Parse kind cho PDF từ doc_info của engine nếu engine có
   trường thật; nếu không, suy từ đuôi file ở tầng app và ghi rõ quyết
   định này trong báo cáo lát.
2. Evidence.locator thêm trường kind OPTIONAL, mặc định pdf; JSON cũ
   không có kind vẫn parse và round-trip đúng; locator PDF hiện tại
   không đổi hành vi một chút nào.
3. Mọi nơi đọc/ghi locator kiểm tra tương thích ngược; thêm test thuần
   cho: kind parse từng giá trị, locator legacy JSON thiếu kind,
   round-trip đủ bốn kind.

Phạm vi: chỉ model/parser/schema + test. CẤM đụng: pipeline học, UI
Office, Rust, pdf_geometry, quy ước rect đã lưu. Tuân thủ khối chung
INV (đính kèm). Branch: phase2/s1-kind-locator.

Nghiệm thu lát (đo được): hồi quy plan065_tests xanh gồm test mới;
corpus không đổi kết quả (B1-B20 vẫn đạt, không cần thêm burn-in ở lát
này ngoài khẳng định doc_info PDF gắn kind=pdf nếu làm được); báo cáo
ghi rõ kind đến từ đâu (engine hay suy từ đuôi file) kèm bằng chứng.
```

## Prompt S2 — `.docx` chảy vào đường ống học (sau S1; gồm spike go/no-go)

```
Thi công PLAN-065 Phase 2 lát S2 — Word nguyên bản vào đường ống học.

Bối cảnh: baseline gồm S1 đã merge (kind + locator trục kind). §10.2
đã ghi nhóm fixture Office của S4 dời sang cửa Phase 2: docx bảng +
Cyrillic/Hindi. Đọc trước: PLAN-065 §Phase 2; pipeline đọc hiện tại
(grep reading_blocks trong lib/) để tìm điểm nối; corpus hiện tại
(test/great_library/doc_engine_corpus_test.dart).

BƯỚC 0 — SPIKE GO/NO-GO (làm trước, báo cáo số đo rồi mới code lớn):
mở fixture .docx (tự dựng trong code như tiền lệ fixture PDF: có bảng,
đoạn Cyrillic, đoạn Hindi, marker IN4UPMARKER) bằng engine qua shim;
render trang ra RGBA có mực; trích reading_blocks/page_plain_text.
Tiêu chí qua: mở được, số trang khớp kỳ vọng fixture, marker có trong
text trích, khối bảng tách được tối thiểu theo hàng. Nếu trượt tiêu
chí: DỪNG, nộp báo cáo số đo + đề xuất, không code pipeline.

BƯỚC 1 — NỐI ĐƯỜNG ỐNG (chỉ khi spike qua): .docx mở bằng engine thay
trích-text-thô; kết quả chảy vào đúng các bước học sẵn có sau
reading_blocks (câu -> TTS/IPA/CEFR/lưu từ như Text Studio) — không
viết đường học riêng. Locator mang kind=word. PDF giữ nguyên 100%
pdfrx như hiện tại.

Phạm vi: điểm nối pipeline + adapter docx + test. CẤM đụng: các bước
học sau reading_blocks (chỉ nối vào), Rust, pdf_geometry. Tuân thủ
khối chung INV. Branch: phase2/s2-docx-pipeline.

Nghiệm thu lát: burn-in mới B21 trên engine thật (fixture docx: mở,
render có mực, trích đủ marker 3 nhóm ngôn ngữ/bảng); test thuần/fake
cho adapter và điểm nối; hồi quy + corpus xanh kèm run-id đúng HEAD.
```

## Prompt S3 — `.pptx` slide + present mode + đọc-aloud (sau S1)

```
Thi công PLAN-065 Phase 2 lát S3 — Slides nguyên bản.

Bối cảnh: baseline gồm S1 đã merge. Đọc trước: PLAN-065 §Phase 2;
cách PDF reader hiện tại mở/hiển thị trang (điểm mở viewer dùng chung,
KHÔNG đổi PDF viewer); cơ chế đọc-aloud/TTS cue sẵn có của reader.

Việc phải làm:
1. Spike nhỏ (báo cáo số đo trước): fixture .pptx 2-3 slide dựng trong
   code có marker; engine mở được, render từng slide có mực, trích
   được text từng slide. Trượt thì dừng và báo cáo.
2. Viewer slide tối thiểu trong reader hiện có: trang = slide hiển thị
   bằng bitmap engine + lớp text; điều hướng slide trước/sau; locator
   kind=slides.
3. Present mode (toàn màn hình từng slide) và đọc-aloud theo text của
   slide hiện tại bằng TTS cue sẵn có.

Phạm vi: màn hình/điểm mở slide + adapter pptx + test. CẤM đụng: PDF
viewer và đường pdfrx, Rust. Tuân thủ khối chung INV.
Branch: phase2/s3-pptx-slides.

Nghiệm thu lát: burn-in B22 (mở fixture, đủ số slide, text từng slide
chứa marker, render có mực); widget test điều hướng + present mode với
fake session; hồi quy + corpus xanh kèm run-id.
```

## Prompt S4 — `.xlsx` lưới chỉ-đọc + trích bảng học (sau S1)

```
Thi công PLAN-065 Phase 2 lát S4 — Sheets lưới chỉ-đọc.

Bối cảnh: baseline gồm S1 đã merge. Đọc trước: PLAN-065 §Phase 2
("xlsx lưới chỉ-đọc: tìm kiếm, trích bảng thành văn bản học"); công cụ
engine liên quan sheet trong tools.rs (đọc schema thật, không đoán).

Việc phải làm:
1. Spike nhỏ (báo cáo số đo trước): fixture .xlsx dựng trong code (có
   công thức + các ô text/số + marker); engine mở được và đọc được giá
   trị ô (kể cả ô công thức) + đúng kích thước lưới kỳ vọng. Trượt thì
   dừng và báo cáo.
2. Màn hình lưới CHỈ-ĐỌC: cuộn ngang/dọc, tìm kiếm trong lưới (nhảy tới
   ô khớp), locator kind=sheets kèm địa chỉ ô nếu schema cho phép.
3. Trích bảng thành văn bản học: định dạng văn bản cố định (mỗi hàng
   một dòng, ô nối bằng tab) đi vào đường đọc/chép sẵn có. TUYỆT ĐỐI
   không có đường sửa ô ở lát này.

Phạm vi: màn hình lưới + adapter xlsx + test. CẤM đụng: ghi/sửa dữ
liệu nguồn, Rust, pdf_geometry. Tuân thủ khối chung INV.
Branch: phase2/s4-xlsx-grid.

Nghiệm thu lát: burn-in B23 (mở fixture, giá trị ô công thức đúng kỳ
vọng, marker có trong text trích bảng); widget test tìm kiếm với fake;
hồi quy + corpus xanh kèm run-id.
```

## Prompt S5 — Điểm chạm “plug đúng lúc cần” cho Office (cuối, tuần tự)

```
Thi công PLAN-065 Phase 2 lát S5 — plug-moment khi mở Office lần đầu.

Bối cảnh: S2-S4 đã merge; engine pack + EnginePackInstaller +
DocumentEngineGate đã chạy ổn từ Phase 1 (PLAN-065 §13.3 điểm 2).
Đọc trước: §13.3; đường mở file hiện tại cho docx/pptx/xlsx sau S2-S4;
màn hình Document Engine (cài/gỡ pack).

Việc phải làm:
1. Mở .docx/.pptx/.xlsx lần đầu khi CHƯA có engine pack: hiện sheet
   "Cần Document Engine (~41 MB) để mở nguyên bản — Tải về" thay vì lỗi
   mơ hồ; bấm Tải về nối đúng installer sẵn có (kể cả đường nhập gói
   cục bộ nếu người dùng đã có file .i4upack).
2. Có pack rồi thì mở thẳng như S2-S4; tải lỗi/lệch apiVersion thì báo
   rõ và có lối quay lại (không nút chết, không vòng lặp).
3. PDF không đổi hành vi một chút nào (pdfrx như cũ).

Phạm vi: điểm mở file Office + sheet plug + test. Đụng điểm nóng UI:
làm MỘT MÌNH tuần tự sau khi S2-S4 merge. CẤM đụng: installer/gate
core (chỉ gọi), Rust. Tuân thủ khối chung INV.
Branch: phase2/s5-plug-moment.

Nghiệm thu lát: widget test đủ ba trạng thái (chưa pack -> sheet tải;
có pack -> mở thẳng; tải lỗi -> báo rõ, quay lại được) với fake gate/
installer; i18n đủ hai file; hồi quy xanh kèm run-id; corpus không đổi
kết quả.
```

## Checklist nghiệm thu của integrator (trước khi merge mỗi lát)

- [ ] Đọc diff toàn bộ: đúng phạm vi prompt, không đụng vùng cấm, không
      commit rác/backup.
- [ ] Invariant: Rust + `pdf_geometry.dart` không đổi (diff trống ở các
      path đó), path engine tuyệt đối, whitelist không tự nới, i18n đủ
      hai file + JSON hợp lệ.
- [ ] Test mới chạy thật trong CI (đối chiếu số lượng test tăng trong
      log annotations), không chỉ khai báo.
- [ ] Annotations hồi quy + corpus sạch ngoài cabin date-bomb có từ
      trước; run-id đúng HEAD của branch.
- [ ] Chạy lạnh corpus chỉ đúng một run của lát (không dispatch chồng).
- [ ] Merge/rebase sạch; cập nhật bảng tiến độ §10.1 trong PLAN-065 và
      đóng lát bằng dòng tình trạng mới.
- [ ] Ghi nợ mở (nếu có) ngay tại chỗ: text-neo iOS, QA THƯ-59, hay giới
      hạn đã đo trong burn-in.
