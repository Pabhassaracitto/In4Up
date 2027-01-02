# PLAN-065 Phase 3 — Bộ prompt uỷ quyền S1–S5

> Owner duyệt phạm vi Phase 3 đầy đủ ngày 2026-12-29 (trả lời §11 câu 3:
> sửa chữ + điền form + ký + redact + kiểm tra/so sánh đều nằm trong
> tham vọng). Mô hình như Phase 2: prompt giao việc từng lát →
> sub-agent thi công trên branch riêng → integrator nghiệm thu trước
> khi merge. Baseline tham chiếu: Phase 1 đóng (`58c97ee`, B1–B20) +
> bộ prompt Phase 2 (`PLAN-065-phase2-delegation-prompts.md`) đang chạy
> song song bởi agent khác — **các lát Phase 3 không phụ thuộc Phase 2**
> (đều là PDF), nhưng dùng chung điểm nóng UI nên xem mục Thứ tự.

## Thứ tự và độ song song

- **S1 sửa chữ** và **S2 điền form**: phần service/adapter song song
  được; phần nút trong `doc_tools_sheet.dart` **tuần tự** (một file một
  người sửa tại một thời điểm — merge theo thứ tự S1 trước, S2 sau).
- **S3 redact** và **S4 ký số**: bề mặt tin cậy — mỗi lát **tuần tự**,
  nghiệm thu kỹ hơn checklist thường (khối TIN CẬY bên dưới là cổng
  cứng, trượt một mục là lát chưa đạt).
- **S5 kiểm tra accessibility/PDF-A + so sánh tài liệu**: chỉ-đọc,
  song song bất kỳ lúc nào, không đụng đường ghi.
- Số hiệu burn-in dành riêng: **B24** sửa chữ, **B25** điền form,
  **B26** redact, **B27** ký số, **B28** kiểm tra/so sánh (B21–B23 đã
  dành cho Phase 2; B1–B20 của Phase 1).

## Khối chung INV (mọi lát — kế thừa Phase 2, chép nguyên văn vào prompt)

1. Không sửa Rust (engine + shim) trừ khi prompt cho phép tường minh;
   không đổi `pdf_geometry.dart`; không đổi quy ước rect đã lưu (lớp S6
   giữ nguyên, kể cả nhánh xoay 180 thực nghiệm).
2. Mọi path truyền xuống engine phải **tuyệt đối**.
3. Cổng facade `in4up_docs` fail-closed: chỉ dùng tool trong danh sách
   lát này; đọc schema thật trong `tools.rs`/`lib.rs` của engine trước
   khi code — tên tool không có thật thì **dừng và báo cáo**, không
   đoán tên/khẩu hiệu.
4. i18n: chuỗi mới đăng ký **cả hai** file
   `tool/legacy_ui_english_overrides.json` và
   `lib/core/language/generated_legacy_ui_fallbacks.dart`, khớp nguyên
   văn literal, JSON hợp lệ; không chạy generator.
5. Widget test: `scrollUntilVisible` + `ensureVisible`, không drag cố
   định; màn dùng `uiText` phải có locale `vi` + delegate `Global*`;
   không gọi hàm `async` trong callback `setState`.
6. Sandbox không có flutter/cargo: validate qua CI, đọc lỗi qua
   annotations của check-run.
7. Corpus tự chạy khi push; dispatch tay chỉ một lần rồi chờ đúng run.
8. Không sửa cabin date-bomb (ngoài phạm vi).
9. Trước commit kiểm `git log -1` trên remote; push chỉ branch được
   giao; nộp báo cáo gồm run-id hồi quy + corpus đúng HEAD.

## Khối TIN CẬY (bắt buộc S1–S4; là cổng nghiệm thu riêng)

- **T1 — Xác nhận trước:** mọi thao tác phá huỷ qua hộp xác nhận;
  redact và ký thêm cảnh báo tin cậy riêng (nội dung ở từng prompt),
  nút xác nhận của redact là nút đỏ như khuôn unprotect/flatten.
- **T2 — Hoàn tác tới khi lưu:** sửa chữ/điền form/redact là edit của
  phiên ghi (bẩn phiên, `edit_undo/redo` dùng được, xuống file khi
  Lưu) đúng khuôn Phase 1 — không có đường ghi thẳng file đích.
- **T3 — Không lộ bí mật:** mật khẩu `.p12`, nội dung vùng redact
  không bao giờ xuất hiện trong log, SnackBar, hay file nội bộ của app;
  args truyền engine chỉ mang dữ liệu tại thời điểm thao tác.
- **T4 — Đo hậu quả thật:** nghiệm thu không tin lời engine báo
  “xong”; phải đo lại file đích bằng `text_extract`/`doc_info`/bytes
  như các burn-in Phase 1 (B17/B19 là tiền lệ khuôn).
- **T5 — Ranh giới ngôn ngữ/font (S1):** ghi rõ trong báo cáo lát chữ
  nào sửa được (Latin không dấu trên fixture font thường) và chữ nào
  chưa (tiếng Việt có dấu tuỳ font nhúng) — không hứa vượt bằng chứng.

## Prompt S1 — Sửa chữ trong PDF (`text_edit`)

```
Thi công PLAN-065 Phase 3 lát S1 — sửa nội dung chữ trong PDF.

Bối cảnh: phiên ghi + sheet công cụ của Phase 1 đã ổn định (handle,
undo/redo, xác nhận phá huỷ, banner bẩn). Đọc trước: schema THẬT của
text_edit trong tools.rs/lib.rs của engine (tên tool, tham số, hệ toạ
độ — KHÔNG đoán); cách Phase 1 nối một thao tác ghi mới (whitelist
facade -> handle -> nút sheet -> fake/gate/widget test -> burn-in).

BƯỚC 0 — SPIKE (báo cáo số đo trước khi làm UI): fixture PDF tự dựng
có một dòng chữ Latin rõ ràng trên font thường + một dòng tiếng Việt
có dấu; gọi text_edit sửa cả hai; lưu ra file mới; đo lại bằng
text_extract. Qua cổng: chữ Latin được thay đúng, chữ cũ không còn
trong text trích; kết quả tiếng Việt ghi đúng nguyên trạng đo được
(đạt hay lỗi font) vào báo cáo — lỗi tiếng Việt KHÔNG chặn lát nhưng
phải báo cáo trung thực đúng T5. Engine không có khả năng theo schema
thật -> dừng, báo cáo.

Việc: thêm text_edit vào whitelist facade (chỉ tên này); handle có
hàm sửa chữ (trang + vùng/text gốc + chữ mới theo đúng schema engine);
UI trong sheet: hộp xác nhận phá huỷ + hai hộp thoại nhập (chữ cũ
gợi ý từ text_extract nếu schema cho phép, chữ mới) — giữ tối giản
đúng khuôn sheet hiện có. Toạ độ hiển thị theo quy ước engine như mọi
tool ghi khác; rect đã lưu của In4Up không đổi.

Phạm vi: facade + handle + nút/hộp thoại trong sheet + test.
CẤM đụng: Rust, pdf_geometry, quy ước rect. Tuân thủ INV + TIN CẬY.
Branch: phase3/s1-text-edit.

Nghiệm thu: burn-in B24 (sửa Latin -> lưu -> text_extract đủ chữ mới,
mất chữ cũ; undo/redo trước khi lưu đúng khuôn); widget test luồng
xác nhận + báo lỗi khi engine từ chối; gate test whitelist; hồi quy +
corpus xanh kèm run-id.
```

## Prompt S2 — Điền form PDF

```
Thi công PLAN-065 Phase 3 lát S2 — điền biểu mẫu (AcroForm) trong PDF.

Bối cảnh: như S1 về khuôn phiên ghi. Đọc schema THẬT các tool form
fields trong tools.rs/lib.rs (liệt kê field, lấy/giá trị, đặt giá trị —
tên tham số theo schema, không đoán); biến thể fields của doc_flatten
đã dùng ở Phase 1 là tiền lệ.

BƯỚC 0 — SPIKE: fixture PDF tự dựng có form fields (text field + một
field lựa chọn nếu schema hỗ trợ) — cách dựng phải tái lập được trong
test (ghi rõ lệ thuộc: nếu fixture phải sinh bằng engine/tool ngoài
thì nêu trong báo cáo). Đo: liệt kê đúng tên/loại field; đặt giá trị;
lưu; đọc lại giá trị bằng tool của engine. Thiếu khả năng -> dừng,
báo cáo.

Việc: whitelist đúng các tool form của lát; handle điền giá trị;
sheet mục "Biểu mẫu": liệt kê field (tên + giá trị hiện tại), nhập
giá trị mới -> áp dụng là edit phiên ghi (undo được tới khi lưu).
Tuỳ chọn flatten riêng fields (đốt giá trị vào trang) dùng lại
doc_flatten fields=true sẵn có, đặt sau confirm như khuôn flatten.

Phạm vi: facade + handle + mục sheet + test. CẤM đụng: Rust, cấu trúc
field gốc (chỉ đặt giá trị), pdf_geometry. INV + TIN CẬY.
Branch: phase3/s2-form-fill.

Nghiệm thu: burn-in B25 (điền 2 field khác loại -> lưu -> đọc lại đúng
giá trị, field còn nguyên cấu trúc, số trang không đổi; flatten tuỳ
chọn ra annotation/field trạng thái đo được); fake/gate/widget test
đủ luồng; hồi quy + corpus xanh kèm run-id.
```

## Prompt S3 — Redact (xoá vùng nhạy cảm khỏi PDF)

```
Thi công PLAN-065 Phase 3 lát S3 — redact vùng nhạy cảm.

Bối cảnh: đây là tính năng TIN CẬY cao nhất Phase 3. Đọc schema THẬT
tool redact trong tools.rs/lib.rs (đầu vào: rect hiển thị? theo text?
theo trang?). Nếu engine chỉ hỗ trợ một dạng đầu vào, lát làm đúng
dạng đó và ghi rõ giới hạn trong UI + báo cáo — không tự bịa dạng còn
lại. Đọc khuôn xác nhận đỏ của unprotect/flatten ở Phase 1.

BƯỚC 0 — SPIKE AN NINH (cổng sống còn của lát): fixture PDF chứa một
chuỗi "nhạy cảm" duy nhất (vd IN4UP-SECRET-001) trong vùng dự định
đỏ; redact vùng đó; lưu; đo BA lớp: (1) text_extract file đích không
còn chuỗi; (2) bytes thô file đích không chứa chuỗi (quét như B15 đã
làm với watermark); (3) doc_info/comment không lộ chuỗi (không ghi
nội dung gốc vào metadata/contents nào). Engine chỉ vẽ HỘP CHE mà
text layer còn nguyên -> lát TRƯỢT cổng tin cậy: dừng, báo cáo như
lỗi an ninh, không làm UI che mắt người dùng.

Việc (khi spike qua): whitelist tool redact; handle; UI tối thiểu
trong sheet: nhập trang + rect hiển thị bằng số (x,y,w,h pt) — chọn
vùng bằng chạm trên viewer là lát sau, ghi rõ trong báo cáo; cảnh báo
tin cậy riêng nguyên văn ý: "Redact xoá hẳn nội dung vùng này khỏi
file khi Lưu. Thao tác không hoàn tác được sau khi lưu." + nút đỏ.

Phạm vi: facade + handle + mục/hộp thoại sheet + test. CẤM đụng:
Rust; TUYỆT ĐỐI không ghi chuỗi nhạy cảm vào log/test failure message
ngoài fixture cố định. INV + TIN CẬY (T1-T4 là cổng cứng).
Branch: phase3/s3-redact.

Nghiệm thu: burn-in B26 đo đủ ba lớp như spike trên file mà người
dùng tạo qua đúng đường handle+save, kèm undo-trước-lưu; widget test
cảnh báo đỏ + huỷ ở hộp xác nhận = không đổi gì; hồi quy + corpus
xanh kèm run-id. Thiếu bất kỳ lớp đo nào = chưa đạt.
```

## Prompt S4 — Ký số + đọc chứng chỉ `.p12`

```
Thi công PLAN-065 Phase 3 lát S4 — ký tài liệu và đọc chứng chỉ.

Bối cảnh: tính năng tin cậy; đọc schema THẬT digital_id_info và mọi
tool ký trong tools.rs/lib.rs trước (đọc thông tin chứng chỉ .p12:
tên người ký/hạn dùng?) — chỉ làm đúng những gì schema thật cho phép.
Đọc khuôn gate + installer ở Phase 1.

BƯỚC 0 — SPIKE: tạo chứng chỉ tự ký phục vụ test (fixture sinh trong
code/CI, KHÔNG commit khoá thật hay mật khẩu thật nào); đọc thông tin
bằng digital_id_info; ký fixture PDF; đọc lại trạng thái chữ ký bằng
tool/doc_info của engine. Thiếu đường ký -> dừng, báo cáo (kể cả khi
chỉ đọc được cert mà không ký được — lát thu hẹp xuống đúng phần đo
được và ghi rõ).

Việc: nhập .p12 qua file picker sẵn có của app; mật khẩu nhập trong
hộp thoại mật khẩu (khuôn sheet Phase 1), chỉ giữ trong bộ nhớ phiên,
KHÔNG vào log/SnackBar/args lưu bền (T3). Trước khi ký: hiện thông tin
chứng chỉ vừa đọc (digital_id_info) để người dùng xác nhận đúng người
ký; ký là thao tác file-cấp-phiên ghi đúng khuôn (dirty->Lưu, undo
trước khi lưu nếu engine cho); cảnh báo tin cậy riêng: chữ ký gắn với
danh tính chứng chỉ, file đã ký không nên sửa tiếp.

Phạm vi: facade + handle + UI sheet/hộp thoại + test. CẤM đụng: Rust;
không lưu mật khẩu ở bất kỳ đâu ngoài RAM của phiên. INV + TIN CẬY.
Branch: phase3/s4-sign.

Nghiệm thu: burn-in B27 (cert test tự ký: đọc đúng thông tin; ký ->
lưu -> đọc lại trạng thái ký đúng; sai mật khẩu cert -> báo lỗi rõ,
không crash, file không đổi); widget test luồng xác nhận danh tính
chứng chỉ + huỷ; hồi quy + corpus xanh kèm run-id. Bất kỳ nơi nào lộ
mật khẩu ra log/args bền = trượt nghiệm thu.
```

## Prompt S5 — Kiểm tra accessibility/PDF-A + so sánh tài liệu

```
Thi công PLAN-065 Phase 3 lát S5 — hai tiện ích kiểm tra chỉ-đọc.

Bối cảnh: an toàn nhất Phase 3 (không ghi file). Đọc schema THẬT các
tool kiểm tra trong tools.rs/lib.rs (accessibility check? PDF/A
validate? doc compare?) — chỉ làm đúng tool có thật; tool nào không
có thì ghi "chưa có" trong báo cáo thay vì tự chế tiêu chí.

Việc:
1. Mục "Kiểm tra" trong sheet: chạy kiểm tra trên tài liệu đang mở
   (kể cả thay đổi chưa lưu hay chỉ bản đã lưu — theo đúng ngữ nghĩa
   tool, ghi rõ trong UI), hiện báo cáo dạng danh sách mục đạt/lỗi kèm
   diễn giải ngắn bằng tiếng Việt (i18n hai file).
2. So sánh hai tài liệu: chọn file gốc qua picker (path tuyệt đối),
   báo cáo khác biệt đo được theo tool engine (trang lệch nhau, text
   khác) ở mức nghèo dữ liệu nhất mà schema cho phép — không tự dựng
   diff engine riêng.
3. Cả hai là thao tác chạy-xong-xem, KHÔNG bẩn phiên, không nút Lưu
   liên quan; busy state đúng khuôn sheet.

Phạm vi: hai nút/mục mới trong sheet + service đọc + test. CẤM đụng:
đường ghi, Rust. INV (T1/T2 không áp vì chỉ-đọc).
Branch: phase3/s5-check-compare.

Nghiệm thu: burn-in B28 (fixture cố tình lỗi accessibility theo
schema đo được -> báo cáo nêu đúng mục lỗi; hai file khác nhau một
trang -> báo cáo chỉ đúng khác biệt đó; file giống hệt -> báo cáo
không khác biệt); widget test hiện báo cáo với fake; hồi quy + corpus
xanh kèm run-id.
```

## S4a (thay thế S4 sau spike NO-GO) — Mở rộng shim + ký cấp file

> Owner chốt **phương án A ngày 2026-12-29** (§10.1 dòng P3-S4). Lát này
> **được sửa Rust — nhưng CHỈ trong shim của ta**
> (`packages/in4up_docs/rust`); engine upstream `third_party/artefact`
> chỉ đọc, diff ở đó phải trống. Đây là ngoại lệ INV tường minh duy
> nhất của Phase 3; toàn bộ phần còn lại giữ nguyên.

```
Thi công PLAN-065 Phase 3 lát S4a — đọc chứng chỉ .p12 qua shim mới +
ký tài liệu ra bản sao (file-level).

Bối cảnh đã đo (spike đóng tại §10.1 dòng P3-S4, integrator đã đối
chiếu rev da4a929): tool ký sign_* có thật qua execute; digital_id_info
là hàm UniFFI độc lập (engine/mobile/src/lib.rs:227) chưa lộ qua
C-ABI; sign_document luôn ghi file ra `out` ngay. Đọc trước: spike
report; shim hiện tại packages/in4up_docs/rust/src/lib.rs (khuôn
C-ABI: chuỗi JSON tự do + hàm free, copy-buffer, catch_unwind,
session map); facade Dart document_session.dart; mẫu file-level
doc_combine/doc_reduce trong doc_engine_write_service.dart.

BƯỚC 0 — SHIM (host trước): thêm C-ABI trong shim bọc
`digital_id_info(path, password)` của mobile crate (link trực tiếp
như các lời gọi MobileSession hiện có — không dlopen symbol mới).
Trả JSON cùng khuôn các hàm chuỗi hiện có; lỗi sai mật khẩu map về
kind đọc được phía Dart (không để lỗi lạ không tên). Cargo test host
trong shim crate: mint chứng chỉ test bằng sign_id_create (qua engine
trực tiếp trong test Rust) rồi đọc lại bằng hàm mới — đúng
name/issuer/self_signed/hạn; sai mật khẩu => lỗi đúng kind. Chạy lane
CI host hiện có của shim và ghi run-id.

BƯỚC 1 — FACADE DART: DocumentSession thêm đường đọc thông tin chứng
chỉ (đề xuất tên digitalIdInfo(path, password)) trả model thuần đã
parse; engine vắng mặt => null như mọi đường đọc khác (gate
fail-closed). Whitelist ghi thêm ĐÚNG MỘT tool: 'sign_document'. Đưa
'sign_list' vào danh sách chỉ-đọc đã duyệt (UI/burn-in kiểm trạng
thái ký). CẤM thêm sign_id_create/sign_trust/windows/keychain vào
whitelist lát này.

BƯỚC 2 — SERVICE + UI (file-level như combine/reduce): service có
hàm ký bản sao — mở phiên trên file nguồn, gọi sign_document
{doc, id: đường dẫn .p12 TUYỆT ĐỐI, out: TUYỆT ĐỐI, password}; đích
mặc định `<tên-gốc>-da-ky.pdf` cùng thư mục, tồn tại thì hỏi xác
nhận ghi đè. Sheet mục Bảo mật thêm "Ký tài liệu…": chọn .p12 bằng
file_picker sẵn có -> hộp thoại mật khẩu (khuôn sheet hiện có) ->
đọc thông tin chứng chỉ bằng digitalIdInfo và HIỆN tên/issuer/hạn để
xác nhận đúng người ký -> hộp xác nhận cảnh báo tin cậy (bản sao đã
ký ghi ra file riêng; file gốc nguyên vẹn; chữ ký gắn danh tính
chứng chỉ) -> ký -> SnackBar báo tên file đích. Mật khẩu chỉ ở RAM
phiên: cấm log, cấm SnackBar, cấm nằm trong bất kỳ args nào được lưu
bền (args truyền engine tại thời điểm gọi là đường duy nhất).

Phạm vi: packages/in4up_docs/rust (shim) + facade Dart + service +
sheet + test. CẤM: sửa engine upstream (diff third_party/artefact
phải trống), sign_trust/windows/keychain, tạo chứng chỉ trong UI
(sign_id_create chỉ dùng trong test để mint cert). INV Phase 3 giữ
nguyên trừ ngoại lệ shim ở trên; khối TIN CẬY áp dụng với T2 thay
bằng "file gốc nguyên vẹn" (ký không đụng tài liệu đang mở).

Nghiệm thu: shim host cargo test xanh (run-id lane host); burn-in
B27 (mint cert test -> digitalIdInfo đọc đúng; sai mật khẩu báo lỗi
rõ; ký ra bản sao -> sign_list báo trạng thái ký và bytes file gốc
không đổi); test Dart thuần cho parser DigitalIdInfo + gate vắng
mặt; widget test đủ luồng (đọc cert, huỷ ở xác nhận, ký xong); hồi
quy + corpus xanh kèm run-id. Lộ mật khẩu ở bất kỳ đâu ngoài args
lúc gọi = trượt nghiệm thu.
Branch: phase3/s4a-shim-signing.
```

## Checklist nghiệm thu bổ sung riêng Phase 3 (ngoài checklist Phase 2)

- [ ] S3: cả ba lớp đo redact đều có trong burn-in (text + bytes +
      metadata) — thiếu một lớp là chưa đạt, không ngoại lệ.
- [ ] S4: grep toàn diff không có mật khẩu/khoá thật; args không chứa
      mật khẩu ở dạng lưu bền; sai mật khẩu có đường báo lỗi đã test.
- [ ] S1: báo cáo lát nêu đúng ranh giới dấu/font đã đo (T5).
- [ ] Mọi lát ghi: hộp xác nhận hiện trước khi đổi phiên; huỷ ở hộp
      xác nhận = phiên không bẩn (có test).
- [ ] Điểm nóng sheet: các lát S1/S2/S3/S4 sửa `doc_tools_sheet.dart`
      được merge tuần tự; integrator kiểm tra không mất nút của lát
      trước sau mỗi lần merge.
