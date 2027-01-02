# PLAN-065 Phase 4 — Bộ prompt uỷ quyền S1–S5 (tuỳ chọn, học UX)

> Phase 4 không thuộc đường critical của engine (PLAN-065 §Phase 4).
> Phần lớn thuần Flutter/Android — không cần engine pack, trừ S5.
> Mô hình như Phase 2/3: prompt từng lát → sub-agent branch riêng →
> integrator nghiệm thu trước khi merge. Baseline: trunk sau nghiệm
> thu vòng 2 phân nhánh con Phase 2/3 (xem §10.1 PLAN-065 chính).
> **S1/S2 là Phase 4b do owner yêu cầu riêng** (§14: gắn ảnh/âm thanh
> vào nút mindmap, ôn tập ngay trên sơ đồ) — nền model
> `imageRef`/`audioRef` đã có sẵn additive trong `MindNode`.

## Thứ tự và điểm nóng

- **S1 media trên nút** → **S2 ôn tập trên sơ đồ**: model song song
  được, phần UI cùng sửa `mind_map_screen.dart` nên merge tuần tự
  (S1 trước, S2 sau).
- **S3 Quick Preview overlay**: độc lập, song song bất kỳ lúc nào;
  cổng thật là QA máy thật (không burn-in engine được) — lát này chỉ
  đạt khi có bằng chứng máy thật hoặc video/test channel đầy đủ.
- **S4 home widget thẻ thật**: độc lập; đụng `lib/features/home_widgets/`
  + Android AppWidget provider.
- **S5 LightCraft ảnh từ vựng**: có spike schema trước (như Phase 2 S2);
  phần engine (nếu có) đi qua facade như Phase 1.

## Khối chung INV (mọi lát)

1. Không sửa Rust/shim; không đổi `pdf_geometry.dart` hay quy ước rect
   đã lưu. S5 dùng engine chỉ qua facade whitelist hiện hành — tool
   ảnh mới phải dừng và báo cáo trước khi đề xuất thêm.
2. Tính năng vắng/thiếu quyền thì **tự ẩn** (đúng khuôn gate/`isAvailable`
   của app) — không bao giờ hiện nút bấm chết hay tự xin quyền hệ thống
   lúc mở app.
3. Design system của app là đường duy nhất: dùng token/glass sẵn có
   (`AppColors`, glass tokens), **không** màu trần (ví dụ `Colors.black`)
   — `design_lint` là cổng CI thật (đã chặn một branch con ở vòng 2).
4. i18n hai file như mọi lát trước; widget test dùng
   `scrollUntilVisible`, không drag cố định; màn dùng `uiText` phải có
   locale `vi` + delegate `Global*` trong test.
5. Mọi đăng ký Android mới (overlay service, AppWidget receiver,
   quyền trong Manifest) phải có **invariant test** theo khuôn
   `test/files/incoming_file_open_test.dart` hiện có.
6. Sandbox không có flutter/cargo/thiết bị: validate qua CI + đọc
   annotations; phần cần máy thật ghi rõ là **nợ QA** trong báo cáo lát,
   không tự tuyên bố “chạy được”.
7. Commit khuôn feat/test tách bạch; nộp run-id hồi quy đúng HEAD (và
   corpus nếu lát đụng engine ở S5). Không sửa cabin date-bomb.

## Prompt S1 — Phase 4b: gắn ảnh + âm thanh vào nút mindmap

```
Thi công PLAN-065 Phase 4 lát S1 (Phase 4b phần media) — nút mindmap
gắn được hình ảnh và nghe đọc ngay trên nút.

Bối cảnh: MindMapScreen hai chế độ (Map ⇄ Outline) đã có
(lib/features/mindmap/); MindNode đã có imageRef/audioRef additive
trong schema JSON (§14 Phase 4b). Đọc trước: mind_map_screen.dart,
mind_node.dart, mind_outline.dart (cách outline text <-> cây round-trip
hiện tại) và test hiện có ở test/mindmap/.

Việc phải làm:
1. Gắn ảnh: chọn ảnh có sẵn trong app (picker/media sẵn có của repo —
   tìm đường chọn ảnh dùng chung, không tự dựng media store mới) ->
   lưu imageRef vào nút; nút hiện thumbnail nhỏ ở cả Map lẫn Outline;
   chạm thumbnail mở xem ảnh toàn màn hình sẵn có của app.
2. Gắn âm thanh: gắn audioRef (ghi/chọn file âm thanh theo hạ tầng
   sẵn có); nút có biểu tượng loa, chạm = nghe ngay trên nút bằng
   player sẵn có của app; đang phát thì có trạng thái trực quan tối
   thiểu (đổi icon), phát lại/chạm lần nữa dừng đúng khuôn.
3. Round-trip không mất ref: qua cả JSON lẫn thân outline text
   (thiết kế cách ghi ref vào outline — ví dụ dòng phụ thụt sâu hơn
   với cú pháp riêng — phải parse lại được nguyên ref; ghi rõ cú pháp
   đã chọn trong báo cáo lát). Dữ liệu cũ không có ref vẫn đọc/đang
   bình thường (test tương thích ngược).

Phạm vi: lib/features/mindmap/ + điểm mở chọn media dùng chung nếu cần
(mở rộng tối thiểu, không fork). CẤM đụng: hệ thống ôn tập (S2),
engine/Rust. Tuân thủ INV. Branch: phase4/s1-mindmap-media.

Nghiệm thu lát: test thuần round-trip JSON + outline cho nút có ảnh
và âm thanh; widget test gắn/mở ảnh, phát/dừng âm thanh với fake
picker/fake player và fake ref trỏ file không tồn tại (báo lỗi nhẹ,
không crash); hồi quy xanh kèm run-id. Nợ QA máy thật ghi rõ.
```

## Prompt S2 — Phase 4b: ôn tập (Anki/FSRS) ngay trên sơ đồ

```
Thi công PLAN-065 Phase 4 lát S2 (Phase 4b phần ôn tập) — kiểm tra
ôn tập ngay trên nút mindmap.

Bối cảnh: baseline gồm S1 đã merge (nút có media). Đọc trước:
PLAN-043 đường ray WordEntry/LearnByHeart (grep trong lib/ — nối vào
đúng hệ sẵn có, TUYỆT ĐỐI không tạo hệ thống từ vựng/scheduler song
song); cách trạng thái nhớ được biểu diễn ở nơi khác trong app (màu
theo độ thành thạo/EMA nếu có).

Việc phải làm:
1. Mỗi nút gắn được với một mục học sẵn có (WordEntry) theo khóa đã có
   của hệ (không tự chế identity mới nếu hệ đã có): nút đổi màu nền/
   viền theo trạng thái nhớ (mới/đang học/đã thuộc) bằng token sẵn có.
2. Chạm vào nút ở chế độ ôn tập: lật xem đáp án (mặt chữ/mặt nghĩa
   theo dữ liệu Word mẫu sẵn có) rồi chấm điểm (lại/khó/tốt/dễ theo
   thang sẵn có của hệ); điểm quay lại scheduler sẵn có, màu nút cập
   nhật ngay trong phiên.
3. Nút không gắn mục học: hiển thị như cũ (không chiếm hành động
   chạm sẵn có: gập/mở nhánh, sheet hành động giữ lâu giữ nguyên).

Phạm vi: mindmap UI + lớp nối WordEntry tối thiểu. CẤM đụng: lõi
FSRS/scheduler (chỉ gọi), tạo hệ từ vựng mới. INV như trên.
Branch: phase4/s2-mindmap-review.

Nghiệm thu lát: test thuần ánh xạ trạng thái nhớ -> màu/token; widget
test luồng lật + chấm điểm với fake WordEntry, nút chưa gắn không đổi
hành vi; hồi quy xanh kèm run-id. Nợ QA máy thật ghi rõ.
```

## Prompt S3 — Quick Preview: thẻ kính nổi trên app khác (Android overlay)

```
Thi công PLAN-065 Phase 4 lát S3 — thẻ kính nổi khi mở file trên app
khác, vuốt lên để vào reader (Quick Preview kiểu Artefact).

Bối cảnh: hạ tầng bong bóng dịch màn hình đã có (screen_translate:
channel + card + vòng đời overlay) — tái dùng khuôn, không dựng hệ
overlay thứ hai. Đọc trước: screen_translate_channel/service hiện
tại, cách quyền overlay được xin/trình bày, điểm mở reader từ intent
file (PSRC-222 router).

BƯỚC 0 — KHẢO SÁT + SPIKE QUYỀN (báo cáo trước khi code UI): quyền
SYSTEM_ALERT_WINDOW trên Android đích: cách xin đúng luồng của app,
hành vi khi bị từ chối/thu hồi giữa chừng, và cách khuôn bong bóng
hiện tại xử lý. Nếu khuôn hiện tại không cho phép hiện thẻ từ intent
file khi app ở nền: đề xuất mở rộng tối thiểu kèm rủi ro — không tự
fork overlay service.

Việc (khi spike qua): khi mở file PDF/Office qua intent mà app đang
ở nền, hiện thẻ kính (glass token sẵn có) nổi trên app đích: tên file
+ xem trước trang đầu nếu lấy được rẻ; vuốt lên/chạm mở vào đúng
reader như đường mở thường (PSRC-222); vuốt xuống/đóng là tắt thẻ.
Thiếu quyền overlay: KHÔNG hiện thẻ, mở thẳng như hiện nay (đúng INV
số 2). Android-only; iOS/web tự ẩn.

Phạm vi: overlay service mở rộng + titik thẻ + test channel. CẤM
đụng: logic dịch màn hình hiện có ngoài điểm tái dùng tối thiểu;
không tự xin quyền lúc mở app. INV như trên.
Branch: phase4/s3-quick-preview.

Nghiệm thu lát: invariant test Manifest/service đăng ký + quyền;
widget/channel test ba trạng thái (có quyền -> thẻ + mở reader; thiếu
quyền -> mở thẳng; thu hồi quyền giữa phiên -> thẻ tự gỡ); hồi quy
xanh kèm run-id. Cổng thật là QA MÁY THẬT (overlay trên app khác) —
nộp bằng chứng máy thật hoặc ghi rõ nợ QA, không tuyên bố đạt thay.
```

## Prompt S4 — Home widget: thẻ SRS thật vẽ đúng khổ widget

```
Thi công PLAN-065 Phase 4 lát S4 — widget màn hình chính vẽ từ card
thật dạng lật (mẫu Artefact "desk cards": render đúng kích thước
widget).

Bối cảnh: hạ tầng home_widgets đã có (snapshot due-count, bridge,
sync coordinator, QuickBar/ContinueLearning). Đọc trước toàn bộ
lib/features/home_widgets/ để xác định phần đã có thật; lát này chỉ
làm phần còn thiếu được xác định trong báo cáo khảo sát đầu lát —
nếu widget thẻ lật đã hoạt động tương đương thì lát thu hẹp còn việc
đồng bộ sau duyệt thẻ + hiển thị đúng khổ, ghi rõ trong báo cáo.

Việc (phạm vi dự kiến — chốt lại sau khảo sát, báo cáo trước khi code
lớn): AppWidget hiển thị thẻ tới hạn thật (mặt trước); chạm vào thẻ
thì lật xem nghĩa ngay trên widget hoặc mở nhanh vào phiên ôn — theo
cơ chế widget sẵn có của app (không tự chế cơ chế mới nếu đã có);
sau khi duyệt thẻ trong app, snapshot widget cập nhật (sync
coordinator sẵn có) không còn thẻ vừa duyệt.

Phạm vi: home_widgets + Android AppWidget provider hiện có. CẤM đụng:
lõi SRS/scheduler (chỉ đọc snapshot), QuickBar slots hiện hữu.
INV như trên. Branch: phase4/s4-home-widget-cards.

Nghiệm thu lát: test snapshot/sync (duyệt thẻ -> snapshot đổi đúng,
thẻ đã duyệt biến mất khỏi widget), invariant test provider đăng ký
trong Manifest; hồi quy xanh kèm run-id. Cần máy thật để xác nhận
hiển thị — nợ QA ghi rõ, không tự tuyên bố đạt thay.
```

## Prompt S5 — LightCraft cho ảnh từ vựng (spike schema trước)

```
Thi công PLAN-065 Phase 4 lát S5 — pipeline sửa ảnh cho ảnh từ vựng
(vocab_image/around-me) bằng LightCraft của engine.

Bối cảnh: LightCraft là pipeline sửa ảnh trong engine ghim (PLAN-065
điểm 4). Đọc schema THẬT các tool ảnh trong tools.rs của đúng revision
ghim (tên tool, tham số, định dạng trả về) — KHÔNG đoán tên tool.
Đọc đường ảnh từ vựng hiện tại (vocab_image/around-me trong lib/).

BƯỚC 0 — SPIKE SCHEMA + ĐO (báo cáo trước khi làm UI):
1. Liệt kê tool ảnh thật sự có (develop/crop/resize/remove-bg hay tên
   tương ứng + schema). Không có tool ảnh trong bảng runtime -> dừng,
   báo cáo, lát đóng ở mức khảo sát.
2. Đo trên host bằng fixture ảnh nhỏ: một thao tác sửa cơ bản nhất
   (ví dụ crop hoặc tăng sáng) -> trả bytes/kích thước đo được.
   Qua cổng: sửa được và đo được bằng bytes đầu ra.

Việc (khi spike qua): thêm đúng tool ảnh của lát vào whitelist facade
(chỉ sau khi spike xanh — đề xuất tường minh trong báo cáo); pipeline
UI tối thiểu ở nơi ảnh từ vựng được chọn/tạo: chọn ảnh -> áp dụng
thao tác đã đo -> lưu thành ảnh của từ (đường lưu sẵn có). Đây là
đường GHI file ảnh mới ra file đích riêng, KHÔNG sửa file gốc.

Phạm vi: facade (chỉ tool đã spike) + adapter ảnh + UI điểm chọn ảnh
từ vựng + test. CẤM đụng: Rust; không fork pipeline ảnh riêng trong
Dart thay engine. INV như trên.
Branch: phase4/s5-lightcraft-vocab.

Nghiệm thu lát: burn-in B29 trên engine thật (fixture ảnh -> sửa ->
file đích khác bytes đầu vào đúng hướng đo được, file gốc nguyên vẹn);
test fake cho adapter + widget test luồng chọn/sửa/lưu tối thiểu;
hồi quy + corpus xanh kèm run-id. Thiếu spike xanh = chưa được viết UI.
```

## Checklist nghiệm thu riêng Phase 4 (ngoài checklist Phase 2)

- [ ] S1/S2: dữ liệu cũ (JSON/outline không ref, nút không gắn mục học)
      có test tương thích ngược; round-trip outline giữ nguyên ref.
- [ ] S2: không xuất hiện scheduler/identity từ vựng mới trong diff
      (chỉ gọi hệ sẵn có).
- [ ] S3/S4: thiếu quyền/không có dữ liệu → tính năng tự ẩn, có test;
      invariant Manifest có mặt; design_lint xanh (không màu trần).
- [ ] S5: báo cáo spike có schema thật trích dẫn + số đo bytes; tool
      mới vào whitelist đúng tên đã đo, không hơn.
- [ ] Mọi lát ghi rõ nợ QA máy thật (nếu có) thay vì tuyên bố đạt thay.
