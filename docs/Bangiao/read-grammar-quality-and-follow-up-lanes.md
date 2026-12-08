# Read grammar quality — trạng thái và prompt giao việc

Nguồn: owner yêu cầu rebase 251e, nâng nhận diện dạng từ, màu/chú giải và kiểm
tra công tắc Đọc; cho phép tách phần khác sang agent khác. Base `36ad6b4`.
Nhánh đang giữ lane: `arena/a45a805f-in4up`. Không coi là đã merge/QA thiết bị.

## Lane đang làm trên nhánh này

- Bỏ fallback chỉ nhìn đuôi `ing/ed/ate/ify/ly` để kết luận verb/adverb.
  Inflection trong lexicon phải có root đúng POS và duy nhất; `-ly` từ
  adjective trả adverb, không kế thừa nhầm adjective; thêm `-ied`/`-ily`.
- Thêm dữ liệu English biên soạn, bất quy tắc và negative contractions;
  normalize Unicode không cắt từ có dấu thành một root English khác.
- Context hữu hạn, không vượt punctuation: book/work/can, to + verb vs to +
  noun, this + noun vs this + be. Không gọi đây là tagger/mô hình đầy đủ.
- Lexicon revision làm hết hạn cache; giữ full category + confidence/source
  runtime trên AnalyzedWord. Copy/equality giữ các field này. Không đổi
  WordEntry, identity/aliases/source anchors/SM-2 hay tự ghi nghĩa.
- Read box + continuous + pop/sheet dùng chung full category (Aux/Modal/Part
  không bị ép về V). Chú giải một hàng cuộn có code + tên + tooltip, gồm cả
  nhóm đang tắt để bật lại được; collapse có code thay chấm màu vô danh,
  dismiss và Thông tin màu điều khiển visibility. Không cần bật word boxes
  mới xem được chú giải. Nhãn nhỏ tối thiểu 11sp.
- Công tắc Màu IPA trong Tùy biến chữ dùng ipaColorByType thực sự; nút chú giải
  riêng vẫn dùng ipaLegendVisible. Không ép bật IPA khi người dùng đã ẩn IPA.
- Dark palette bỏ các cặp trùng chính xác (N/Mod, Adv/Number, Det/Punc);
  dùng token có sẵn, không thêm hex/theme mới. Partial custom palette kế
  thừa category còn thiếu thay vì thành trắng. Không ghi đè màu custom.
- Đây KHÔNG phải bảo đảm mọi cặp màu phân biệt được bằng mắt hay đạt kiểm thử
  mù màu. Luôn có tên/code, không dùng màu là tín hiệu duy nhất. Light và
  Noun+Verb Focus vẫn là preset cũ có chủ đích; đánh giá palette toàn diện
  được bàn giao bên dưới.

## Kiểm chứng / tích hợp

- Test mới `test/vocabulary/read_grammar_quality_test.dart` nằm trong CI job
  vocabulary-form-regressions hiện có. Có corpus regression biên soạn,
  negative cases, morphology ambiguity, context, Unicode offsets, cache,
  category copy, wiring renderer, palette và legend widget nhỏ.
- Suite grammar golden hiện có giữ nguyên, không giảm mốc để làm xanh.
- Sửa pin test PSRC-239 để kiểm đúng setting Màu IPA thay vì cố giữ wiring
  cũ chỉ mở chú giải. Các callback/choice/switch/layout/i18n khác giữ nguyên.
- Không có Flutter/Dart local. Kết quả Dart phải lấy từ CI HEAD thật.
- Cổng local design/glass/native pack/diff có thể chạy. README stats dự kiến
  đỏ do file hub giữ độc quyền: nhờ cổng **đo lại** bằng
  `python3 tool/refresh_readme_stats.py` và cập nhật README.md/README.vi.md
  trước khi tích hợp. Không đổi baseline hoặc bỏ guard để làm xanh.
- Không sửa README/generated/ARB/KANBAN/main_shell theo AGENT-SYNC.
  Chuỗi UI tái dùng các key đã có; không có key i18n mới phải chèn.
- Cần QA EN/VI/JA, 320px/chữ lớn, top/bottom dock, box/continuous, IPA on/off,
  legend on/off, custom palette và các câu homograph ngoài corpus.

## Prompt 1 — Giao agent Vocabulary: khép kín lựa chọn loại và vùng cụm

Bạn làm trên nhánh được Arena cấp, rebase 251e trước. Đọc AGENTS.md,
GOVERNANCE, AGENT-SYNC và ADR-0085/0086. Đăng ký dòng riêng, không sửa dòng
agent khác. Lane Read grammar do arena/a45a805f-in4up giữ: không sửa
SyntaxHighlighterService, grammar lexicon/palette/legend hoặc renderers Đọc
khi chưa chốt hợp đồng trong docs/contracts.

Mục tiêu: lựa chọn Từ/Cụm/Câu trực tiếp, nhất quán ở bảng lưu PDF/Web/Read/
Cabin; gợi ý mặc định có bằng chứng, người dùng sửa được. Grammar subtype
độc lập lexical type. Hiển thị/rating cụm theo span riêng, không thay điểm
mỗi từ để giả điểm cụm. Viết hợp đồng span/offset/hit-test trước khi cần sửa
renderer với lane Read. PDF giữ y-up rect và đúng anchors. Thử overlap,
Unicode, ngắt dòng, một từ thuộc nhiều cụm, scroll/reopen. Không gộp SM-2,
không tự alias. Tests + tài liệu + PR vào 251e, chưa merge khi CI đỏ.
README/i18n generated/ARB do cổng cập nhật; gửi key + 8 locale trong PR.

## Prompt 2 — Giao agent Data: durable undo trước destructive dedup

Rebase 251e, đọc AGENT-SYNC/ADR-0086 và đăng ký lane riêng. Mục tiêu đầu:
nhật ký thao tác liên kết bền vững qua restart, idempotent apply/undo,
conflict detection sau edit/sync, crash recovery với lỗi I/O. Không restore
snapshot toàn WordEntry làm mất lượt ôn mới. Chốt schema receipt/state
machine trong docs/contracts trước; bảo toàn IDs, contexts, review histories.

Chưa làm nút gộp/xóa mục trùng cho đến khi durable undo được kiểm chứng.
Giai đoạn dedup tiếp theo cần preview mục giữ lại, metadata/evidence, aliases
ID cũ và chính sách review độc lập được owner duyệt; không sum/average
histories. Test restart, repeated undo, partial failure, concurrent edits,
remote sync, tombstone và reference reopen. Tránh sửa lane grammar/Read.
Gửi PR với các gate/giới hạn rõ; không tuyên bố device QA nếu chưa chạy.

## Prompt 3 — Giao agent Design/Language: đánh giá palette và độ phủ POS

Rebase 251e, đọc AGENT-SYNC, design-tokens AGENT-BRIEF + SKILL. Phối hợp lane
Read hiện tại trước khi đụng grammar_palette/grammar_legend hoặc UI control.
Không chỉ tạo thêm nhiều màu bão hòa. Đo AA trên nền thực tế, khoảng cách
màu/perceptual + protan/deutan/tritan simulation, đảm bảo code/tên/shape
là tín hiệu bổ sung. Đánh giá cả dark/light/focus và custom partial palette;
không đổi user palette âm thầm. Giữ legend gọn, cuộn một hàng, mở rộng/ẩn,
keyboard/semantics, không phải bật box mới hiểu màu.

Về POS: lập corpus versioned có nguồn/quyền sử dụng và holdout tách biệt,
chấm precision/coverage/unknown riêng theo category, thêm homographs,
contractions, derivation vs inflection, literal/idiomatic collocations,
non-English. Không đổi ? thành loại đoán để làm đẹp coverage. Đề xuất dữ
liệu local hoặc model kèm dung lượng/latency/license và uncertainty; không
thêm network runtime khi chưa được owner cho phép. Không sửa SM-2/source
anchors. PR/test + báo số đo thật, không hứa nhận diện đúng mọi trường hợp.
