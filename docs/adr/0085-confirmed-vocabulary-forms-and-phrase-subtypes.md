# ADR-0085 — Biến thể từ vựng có xác nhận, phân loại cụm tái sử dụng grammar

- Ngày: 2026-12-04
- Trạng thái: Implemented v1 — chờ code review / CI và QA thiết bị.
- Nguồn: owner đề nghị xử lý s/ed/các dạng từ và nhận diện cụm; đồng ý triển
  khai sau khi rebase 251e. Nhánh `arena/a45a805f-in4up`, rebase lên `aada281`.

## Quyết định

1. `WordEntry` vẫn là nguồn sự thật của kho đang dùng. `word` là dạng lưu,
   `id` bất biến; thêm `surfaceForms` (chỉ các liên kết người dùng xác nhận)
   và `phraseKind` tùy chọn. Không tạo kho mastery mới, không tự migration/gộp
   các mục cũ. JSON cả nhánh legacy score phẳng và per-skill, `copyWith`,
   Hive/cloud JSON giữ các field mới. Migrator sang KnowledgeUnit giữ forms;
   subtype chưa có trong schema KnowledgeUnit được báo là unmapped, không mất
   âm thầm. Không thay schema KnowledgeUnit hay hợp đồng bàn giao.
2. Bộ đề xuất lemma English độc lập, không làm khóa lưu/tìm/chấm. Tra từ gốc
   có bằng chứng từ điển hoặc bảng nhỏ được khai báo, có bất quy tắc, giữ các
   khả năng của saw/better. Không dùng derivation `ly` để chia sẻ điểm. Không
   áp dụng morphology English lên ngôn ngữ khác. Bộ từ điển chưa đầy đủ: cho
   phép nhập tay, không giả vờ nhận diện mọi từ.
3. Khi lưu chi tiết ở PDF/Web/selection/Cabin, field dạng gốc mặc định giữ
   dạng nguồn (hoặc liên kết đã xác nhận). Bấm gợi ý/sửa tay rồi Lưu là xác
   nhận liên kết. Đổi đích làm xóa nghĩa/IPA của dạng cũ khỏi form; ví dụ giữ
   câu nguồn. Smart-fill dùng đích mới, bỏ kết quả trễ nếu đã đổi đích.
   Mục đã có chỉ điền chỗ trống/context; dùng bảng Sửa riêng để ghi đè.
4. Index chỉ tìm exact hoặc alias xác nhận: **exact thắng alias kể cả chưa
   đánh giá**; nhiều candidate thì null, không chọn đầu tiên. Lookup có thể
   scope theo ngôn ngữ (en-GB thuộc en), lookup không có ngôn ngữ thì phải
   duy nhất. Lookup ghi canonical từ form có scope ngôn ngữ. Không ghi đè mục
   cũ chỉ vì cùng chữ. Quick-save một alias đã xác nhận tích lũy context vào
   mục gốc, nhưng không điền IPA/nghĩa của surface vào lemma.
5. Highlight và export metadata/độ khó (bao gồm Web) dùng index. Chỉ kế thừa
   userDifficulty/tín hiệu đã lưu; không chép IPA, nghĩa hay CEFR từ lemma
   sang dạng khác. Hiển thị rõ mục chia sẻ trong tap sheet. Liên kết một dạng
   không chứng minh nghe/đọc được mọi biến thể: giữ ba skill/SM-2 và review
   history nguyên vẹn, không nhân review hay cộng/trung bình điểm.
6. Tháo alias ngay trong metadata bằng chip ×; context và lịch sử không bị
   xóa. “Giữ dạng đã chọn thành mục riêng” tạo/giữ exact override, không
   xóa/gộp mục cũ. Các từ phái sinh, nghĩa khác nhau không tự liên kết.
7. `VocabPhraseAnalyzer` tái dùng GrammarAnalysisService + PhraseBuilder;
   subtype NP/VP/PP/ADJP/ADVP/... là lớp phụ, không mở rộng enum storage cũ.
   Chỉ gắn subtype cho cụm bao phủ đủ đoạn được chọn, giới hạn 64 token /
   1000 ký tự. Giữ offsets theo nguồn, không theo chuỗi lemma. Decompose dùng
   cụm nhận diện thay vì sinh mọi bigram/trigram. Không tự lưu các gợi ý.

## Phạm vi v1 và phần không tuyên bố đã hoàn thành

- Hỗ trợ dạng nguồn đã chọn, lemma nhập tay/gợi ý, alias xác nhận, subtype
  của đoạn chọn, dùng chung độ khó và tháo liên kết.
- PhraseBuilder hiện là heuristic, chưa phải dependency parser/idiom detector
  được huấn luyện. Confidence là trọng số nội bộ, không phải xác suất hiệu chuẩn.
- Chưa cung cấp giao diện gom mục cũ hàng loạt, tách nghĩa/POS đầy đủ, word-family
  graph, tự sinh cả họ biến thể, nhận diện thành ngữ/collocation bằng mô hình,
  hoặc mở rộng vùng chọn của PDF để lưu cụm rời nhau. Không khẳng định biết
  lemma là biết mọi biến thể. Không bật dịch vụ AI/mạng mới.
- Cụm tách rời vẫn cần giữ chính xác các vùng nguồn; không thay rect PDF để
  “khớp” lemma hay giả lưu một bounding substring như một lexical item sạch.

## Kiểm chứng

- `test/vocabulary/`: resolver, exact/alias/ambiguity/language, JSON/copy,
  Hive + provider + highlight/export + unlink, subtype, form và i18n.
- CI job `vocabulary-form-regressions` chạy suite mới, Cabin provenance và
  grammar golden sẵn có; analyze toàn app và các gate đang có giữ nguyên.
- QA cần làm trên thiết bị: chọn studied → study từ PDF/Web/Cabin; kiểm lại
  nguồn mở đúng chỗ, IPA không bị dùng nhầm; đánh giá study rồi chạm studied;
  tạo exact riêng/× unlink; chọn cụm danh từ/cụm giới từ; EN/VI/JA + màn nhỏ.

## Lịch sử

- 2026-12-04 | rebase 251e thành công, triển khai v1 additive; chưa nghiệm thu
  thiết bị. KANBAN/PLAN/version không sửa để tránh xung đột hub.

## Checkpoint kiểm chứng — 2026-12-04

- Code `7041b7b`: [CI run 47442059775](https://github.com/Pabhassaracitto/In4Up/actions/runs/47442059775)
  **7/7 job xanh**, gồm analyze toàn app, bộ regression toàn app, suite forms
  mới + grammar golden/Cabin, Knowledge, vocabulary tools, review/audio,
  ML Kit và compile Web. Design guard, Docs stats, Listen queue và deploy Web
  trên cùng code cũng xanh.
- Đã sửa hai lỗi của test mới (thiếu import enum; giả định mọi TextField của
  ListView đều đã được dựng) và cập nhật chữ ký mock provider hiện hữu. Không
  bỏ/skip assertion để làm xanh CI.
- Màn Đọc đang mở nhận thay đổi rating/link/unlink qua listener, chỉ làm mới
  tín hiệu đã lưu thay vì tokenize lại cả tài liệu. Tháo listener khi dispose;
  bridge không giữ provider đã chết. Đường lưu legacy Read/PDF không tạo thêm
  một exact entry từ alias đã xác nhận sau bước lưu contextual.
- Cổng local Python (import/constructor/theme lint, README stats, native pack,
  tab palette và design preview) xanh. Sandbox không có Flutter SDK; Dart/
  widget/build được kiểm bằng CI nêu trên, không tuyên bố đã chạy local.
- Trạng thái sau checkpoint: **CI xanh; vẫn chờ code review và QA thiết bị**.
  Không tự merge và không thay trạng thái KANBAN/PLAN của hub.

## Chuẩn bị tích hợp tuyến tính — 2026-12-04

- Theo yêu cầu owner: rebase lên `251e` tại `12989bc`, gom lịch sử thành hai
  commit chính (chức năng + tests/i18n/CI; tài liệu + số liệu), sau đó PR vào
  `arena/01a0251e-in4up` bằng rebase-merge, không tạo merge commit.
- Xung đột README được giải bằng đo lại số liệu; danh mục dịch giữ cả các
  entry mức đậm nền/kính mới của 251e và các entry vocabulary. File generated
  được sinh lại từ JSON kết hợp. Kết quả CI trước rebase ở trên là checkpoint
  lịch sử; bản tích hợp phải được kiểm lại trên HEAD của PR.
- ADR vocabulary mới được đổi số 0084 → 0085 trước khi tích hợp vì 251e
  đã có ADR-0084 về design2; giữ nguyên ADR có sẵn của nhánh đích.
