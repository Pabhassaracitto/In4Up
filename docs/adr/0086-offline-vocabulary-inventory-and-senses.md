# ADR-0086 — Rà soát kho từ, nghĩa riêng và gợi ý cụm từ cục bộ

- Ngày: 2026-12-04
- Trạng thái: Implemented — chờ CI, review và QA thiết bị.
- Nguồn: owner chọn “Toàn bộ nền tảng an toàn” và “Cục bộ trước”.
- Kế thừa: ADR-0085, PR #299 đã rebase-merge vào 251e.

## Bất biến

Không tự gộp/xóa từ, không di chuyển evidence, không sửa UUID cũ, không cộng,
chép hoặc trung bình lịch sử SM-2 Hiểu–Nghe–Đọc. Không gọi AI/dịch vụ nhận diện
mới. Đồng bộ Hive/cloud hiện có của ứng dụng vẫn hoạt động như trước.

## Quyết định

1. **Rà soát kho cũ** ở Word List → ⋮ → Rà soát từ vựng cục bộ. Lập preview
   chỉ đọc, tối đa 200 gợi ý mỗi lượt, có lọc và kiểm tra cả hai mục. Chỉ dùng
   lemma English duy nhất, phải đã có mục đích; bỏ từ mơ hồ, phái sinh, khác
   ngôn ngữ, khác POS/nghĩa được khai báo và alias đã có chủ khác. Kho chưa
   gắn nghĩa/POS vẫn cần người dùng xem hai định nghĩa rồi xác nhận từng dòng;
   không có select-all, không suy diễn hai nghĩa giống nhau từ chữ viết.
2. Xác nhận theo lô chỉ thêm `surfaceForms` vào đích. **Exact entry vẫn thắng**,
   kể cả chưa đánh giá: rà soát KHÔNG phải dedup/migration, KHÔNG đổi điểm hiển
   thị của mục riêng đang tồn tại. UI cảnh báo rõ giới hạn này. Người dùng
   vẫn quản lý mục riêng và tháo alias bằng × như v1. Không âm thầm xóa bản cũ
   chỉ để khiến alias bắt đầu có hiệu lực.
3. Proposal chứa snapshot metadata lexical của cả nguồn và đích. Khi xác nhận,
   kiểm lại proposal trên dữ liệu hiện tại; bỏ gợi ý đã cũ/xung đột. Hive ghi
   một batch, báo lỗi lưu thay vì giả thành công và khôi phục alias trong RAM
   nếu ghi lỗi. Receipt chỉ chứa alias vừa thêm, không chứa/copy lịch sử.
   Có hoàn tác đợt cuối khi còn mở màn hình; nếu metadata đích đã đổi thì bỏ
   qua đích đó, không đè sửa tay. Lịch sử ôn mới không cản trở undo vì không
   bị undo chạm đến. Không hứa transaction xuyên Hive và cloud hay crash-safe
   undo journal. Các lần mở lại không giữ receipt; alias vẫn gỡ được bằng ×.
4. **Nghĩa/POS** là metadata additive trên WordEntry: `senseLabel`,
   `partOfSpeech`, `expressionId`. Cả JSON flat/per-skill và copy giữ nguyên;
   dữ liệu cũ không cần migrate. Knowledge schema v1 chưa có các field này:
   migrator báo unmapped, không làm mất âm thầm. POS là nhãn nhập tay, không
   giả vờ có bộ tagger phân biệt mọi từ loại từ văn cảnh.
5. Word List → sửa mục → Kiểm tra nghĩa và từ loại, hoặc metadata sheet từ
   reader, cho phép sửa nhãn/clear. **Tạo mục nghĩa riêng** là thao tác tường
   minh: cần nhãn nghĩa mới + định nghĩa, tạo UUID mới, ba skill mới = 0,
   không sao chép alias/IPA/evidence/review từ nghĩa cũ. Mục gốc giữ nguyên.
   Không phải chuyển lịch sử sang nghĩa khác. Từ đồng dạng nhiều nghĩa trở
   thành ambiguous với lookup thiếu scope: trả null, không chọn mục đầu tiên.
   Lookup có thể nhận senseLabel/POS để chọn duy nhất; mismatch exact không
   được fallback qua alias. Reader chưa tự suy ra sense từ văn cảnh.
6. **LocalExpressionLexicon v1** là 12 mục từ giảng dạy do dự án biên soạn,
   không nhập dữ liệu có bản quyền bên ngoài, không có mô hình huấn luyện.
   Phân biệt idiom/collocation/phrasal verb bằng ID và nguồn
   `In4Up editorial lexicon v1`. Chỉ khớp chuỗi token liên tục trong English,
   có ranh giới Unicode, bỏ qua hoa/thường và khoảng trắng; không nối qua
   dấu câu/phủ định, không fuzzy stemming, không đoán cụm rời. Trả offsets
   UTF-16 và surface đúng chuỗi gốc. Giới hạn 10.000 ký tự/2.000 token.
7. Gợi ý hiển thị thu gọn trong form lưu và form sửa. Luôn ghi rõ đây là nghĩa
   có thể có, cần kiểm tra ngữ cảnh (có thể nghĩa đen). Chỉ chọn ID nghĩa khi
   cụm bao phủ toàn bộ mục đang sửa; không tự ghi đè định nghĩa, grammar
   subtype, điểm thành phần hoặc anchors. ID chưa biết vẫn round-trip được.
   Gloss là nội dung học tiếng Anh; chrome có VI + 8 locale ưu tiên và
   English fallback. Không thêm auto-save hay gửi văn bản ra ngoài.

## Kiểm chứng và giới hạn nghiệm thu

- Suite `test/vocabulary/` nằm trong job CI `vocabulary-form-regressions`
  hiện có: JSON cũ/mới, copy, lookup theo sense/POS, preview bất biến,
  ambiguity/language/alias conflicts, stale preview/undo, durable Hive,
  lỗi storage, hai form cùng đích, nghĩa mới không đụng mục cũ, Unicode và
  dấu câu/offsets, UI opt-in + undo màn nhỏ, gợi ý thu gọn và i18n.
- Cổng local: check_commit_ready, design_lint, native pack, palette/preview,
  README stats và git diff --check. Flutter/Dart không có trong sandbox:
  các kết quả Dart/widget/build phải lấy từ CI thật, không nhận là đã chạy local.
- Cần QA thiết bị: PDF/Web/Cabin reopen nguồn; EN/VI/JA và chữ lớn; refresh
  preview khi metadata sửa; tạo bank/finance vs bank/river; đóng/mở app sau
  xác nhận và tháo alias; lưu khi disk đầy, đồng bộ nhiều thiết bị.
- Không tuyên bố nhận diện mọi thành ngữ/collocation, tự disambiguation nghĩa,
  word-family graph, mô hình thống kê, migration gộp từ cũ hay hoàn tác xuyên
  phiên. Những phần này cần dataset/đánh giá riêng, không thuộc nền tảng an
  toàn cục bộ đã chọn. Không sửa KANBAN/PLAN/version của hub.

## Tích hợp lại với 251e

- Theo yêu cầu owner, PR #300 rebase lên `d0fe455` của
  `arena/01a0251e-in4up`, giữ cả ba commit Screen Translate mới của nhánh đích.
- Xung đột chỉ ở số liệu README; giải bằng đo lại: 1079 lib Dart,
  441579 dòng lib, 528 test, 107 ADR. Không sửa KANBAN/PLAN của hub.
- CI xanh trước rebase tại `18dd059` (run 47476710189) là checkpoint lịch sử;
  phải chạy lại CI trên HEAD đã rebase trước khi rebase-merge PR #300.
- Hình thức tích hợp: rebase-merge, không tạo merge commit, không force-push
  nhánh đích. QA thiết bị và sync nhiều máy vẫn chưa nghiệm thu.
