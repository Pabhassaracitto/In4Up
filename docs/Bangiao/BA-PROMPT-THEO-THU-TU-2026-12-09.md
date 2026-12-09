# Ba prompt gửi thợ — xuất theo thứ tự, ngày 2026-12-09

Cổng (251e) đã verify trực tiếp GitHub trước khi xuất. Mỗi prompt tự chứa —
copy nguyên khối, không cần kèm ngữ cảnh.

## Thứ tự thi hành (owner chốt: tuần tự)

| # | Lane | Vì sao đứng ở vị trí này | Chặn cái gì |
|---|---|---|---|
| **P-A** | Read grammar P1 — khép kín Từ/Cụm/Câu | Lane `arena/a45a805f-in4up` đã code 9 commit và còn sống; P1 là điều kiện owner đặt ra trước P2/P3 | Không chặn ai — chạy được ngay |
| **P-B** | Read grammar P2 — durable undo + `docs/contracts/undo-v1.md` | **Là đường găng**: file hợp đồng undo-v1 chưa tồn tại, mà P-A bị cấm sửa renderer "khi chưa chốt hợp đồng trong docs/contracts" | P-A giai đoạn 2 và mọi lane dedup |
| **P-C** | Read grammar P3 — palette + độ phủ POS | Đo màu/POS trên nền P1+P2 đã ổn định; chạy trước khi có hợp đồng undo là đo trên cát | Không chặn ai |

**Khuyến nghị:** chạy **P-A và P-B song song** (hai lane khác file, không giẫm
nhau: P-A ở `features/vocabulary` + `sheets/word_actions_sheet.dart`; P-B ở
`docs/contracts/` + tầng lưu WordEntry/review history), rồi **P-C sau khi P-B
merge**. Nếu buộc phải tuyệt đối tuần tự thì giữ đúng A → B → C.

---

# P-A — Giao agent Vocabulary: khép kín lựa chọn Từ / Cụm / Câu

Bạn làm trên nhánh Arena cấp, **rebase lên `arena/01a0251e-in4up` trước khi
viết dòng code đầu tiên**. Đọc `AGENTS.md`, `docs/project/AGENT-SYNC.md`,
**ADR-0085** (confirmed vocabulary forms and phrase subtypes) và
**ADR-0086** (offline vocabulary inventory and senses).

## Lane và vùng cấm

Lane Read grammar hiện do **`arena/a45a805f-in4up`** giữ (đã 9 commit, còn
sống, chưa merge vào 251e). Đọc
`docs/Bangiao/read-grammar-quality-and-follow-up-lanes.md` để biết chính xác nó
đã chiếm gì.

- **KHÔNG** sửa `SyntaxHighlighterService`, grammar lexicon/palette/legend,
  hay các renderer vùng Đọc — cho tới khi có hợp đồng trong `docs/contracts/`.
- **KHÔNG** sửa file thuộc cổng: `README.md`, `README.vi.md`, `pubspec.yaml`,
  `lib/l10n/app_*.arb`, `lib/core/language/generated_*`,
  `lib/screens/main_shell.dart`, `docs/project/AGENT-SYNC.md` (chỉ được thêm
  **đúng dòng của bạn**, không sửa dòng agent khác), `docs/project/KANBAN.md`.
- Cần khóa i18n hoặc số liệu README ⇒ ghi yêu cầu **vào PR** (danh sách key +
  8 locale), cổng chèn.

## Mục tiêu

Lựa chọn **Từ / Cụm / Câu** trực tiếp trên chữ, nhất quán ở **cả bốn** bảng
lưu: PDF, Web, Read, Cabin. Gợi ý mặc định phải **có bằng chứng**, người dùng
sửa được.

- Grammar subtype **độc lập** với lexical type — đừng ép cụm về một loại từ.
- Hiển thị và rating của **cụm theo span riêng**; không chia lại điểm của từng
  từ để làm điểm cụm (đó là giả điểm).
- Viết hợp đồng **span / offset / hit-test** trước khi cần sửa renderer với
  lane Read. PDF giữ **y-up rect** và đúng anchors.
- Phải thử: overlap, Unicode (offset theo rune không theo UTF-16), ngắt dòng,
  **một từ thuộc nhiều cụm**, scroll rồi reopen.
- Không gộp SM-2, không tự tạo alias.

## Nghiệm thu

Test + tài liệu + PR vào 251e. **Không merge khi CI đỏ.** Không tuyên bố đã QA
trên máy thật nếu chưa chạy. README/i18n generated/ARB do cổng cập nhật.

---

# P-B — Giao agent Data: durable undo trước destructive dedup

Bạn làm trên nhánh Arena cấp, **rebase lên `arena/01a0251e-in4up` trước**. Đọc
`AGENTS.md`, `docs/project/AGENT-SYNC.md`, **ADR-0086**, và mục
"Prompt 2 — Giao agent Data" trong
`docs/Bangiao/read-grammar-quality-and-follow-up-lanes.md`. Đăng ký **đúng một
dòng** của bạn trong `docs/project/AGENT-SYNC.md`.

## Việc đầu tiên, TRƯỚC mọi dòng code

`docs/contracts/` **chưa tồn tại trong repo** (đã kiểm 2026-12-09). Theo
`docs/project/AGENT-SYNC.md:70–74`: *"Không có file hợp đồng ⇒ không được coi là
đã xong dù code chạy được."* Vậy commit đầu tiên của bạn là
**`docs/contracts/undo-v1.md`**: schema JSON của receipt + state machine
(trạng thái, sự kiện, chuyển tiếp) + danh sách tên hàm. Chưa có hợp đồng thì
lane Vocabulary (P-A) bị chặn không được sửa renderer — nên file này là **đường
găng của cả dây chuyền**, không phải thủ tục.

Nếu cần một agent khác chốt trước khi làm tiếp: dùng `docs/handoff/` theo mẫu,
**không hỏi qua chat của owner**. Quá 2 lượt không trả lời ⇒ tự chọn phương án
mặc định, ghi `⚠️ tự quyết vì quá hạn` rồi làm tiếp.

## Mục tiêu

Nhật ký thao tác **liên kết bền vững qua restart**, `apply`/`undo`
**idempotent**, phát hiện conflict sau edit/sync, crash recovery có lỗi I/O thật.

Ba điều cấm, vì đều là lỗi đã biết của đường tắt:

1. **Không** restore snapshot toàn bộ `WordEntry` — làm vậy sẽ xoá mất lượt ôn
   mới phát sinh sau snapshot.
2. **Chưa** làm nút gộp/xoá mục trùng cho tới khi durable undo được kiểm chứng.
3. **Không** cộng hay lấy trung bình review history khi gộp. Bảo toàn **IDs,
   contexts, review histories**; alias ID cũ trỏ về mục giữ lại.

Giai đoạn dedup (sau khi undo xong) cần **preview mục sẽ giữ lại** + metadata/
evidence + chính sách review độc lập, **owner duyệt trước**.

## Nghiệm thu

Test bắt buộc: restart, undo lặp nhiều lần, partial failure, concurrent edits,
remote sync, tombstone, reference reopen. Tránh đụng lane grammar/Read. PR có
gate và giới hạn rõ ràng; không tuyên bố device QA khi chưa chạy.

---

# P-C — Giao agent Design/Language: đánh giá palette và độ phủ POS

Bạn làm trên nhánh Arena cấp, **rebase lên `arena/01a0251e-in4up`**. Đọc
`AGENTS.md`, `docs/project/AGENT-SYNC.md`, design-tokens `AGENT-BRIEF` + `SKILL`.
**Chỉ bắt đầu sau khi P-A và P-B đã merge** — đo màu và đo POS trên nền đang
đổi là đo trên cát.

Phối hợp lane Read hiện tại trước khi đụng `grammar_palette`, `grammar_legend`
hoặc UI control.

## Palette

- **Không** chỉ tạo thêm nhiều màu bão hòa.
- Đo **AA trên nền thực tế**, không đo trên nền trắng lý thuyết.
- Đo khoảng cách màu **perceptual**, và mô phỏng **protan / deutan / tritan**.
- Code / tên / shape phải là **tín hiệu bổ sung**, màu không bao giờ là tín
  hiệu duy nhất.
- Đánh giá **cả** dark / light / focus **và** custom partial palette. **Không**
  đổi palette người dùng đã đặt một cách âm thầm.
- Legend gọn: cuộn một hàng, mở rộng/ẩn được, keyboard/semantics đầy đủ,
  **không cần bật box mới hiểu màu**.

## Độ phủ POS

- Lập **corpus có version** kèm nguồn và quyền sử dụng, cùng **holdout tách
  biệt**.
- Chấm **precision / coverage / unknown riêng theo từng category**.
- Thêm homographs, contractions, derivation vs inflection, literal/idiomatic
  collocations, và non-English.
- **Không** đổi `?` (unknown) thành một loại đoán để làm đẹp coverage.
- Đề xuất dữ liệu local hoặc model kèm **dung lượng / latency / license** và
  mức bất định. **Không** thêm network runtime khi owner chưa cho phép.
- Không sửa SM-2, không sửa source anchors.

## Nghiệm thu

PR + test + **báo số đo thật**. Không hứa nhận diện đúng mọi trường hợp.

---

## Ghi chú cho cổng (owner đọc, không gửi thợ)

- **PR #335 KHÔNG cần cherry-pick.** Cả 3 commit (`f4a125ca`, `4de4f686`,
  `72ac0bea`) chưa vào 251e, nhưng `design/BAN_GIAO_CHO_AGENT_KHAC.md` trong
  251e **đã có sẵn một khối "CÒN TREO"** (từ PR #332) cùng 4 tham số mắt,
  cùng 2 lỗi prototype, cùng danh sách P1–P3/ADR-0098/undo-v1. Bản trên nhánh
  8f chỉ **trình bày lại**, và **mất** trạng thái mesh 2D
  ("Lỗi 1 đã vá / Lỗi 2 CHƯA VÁ") đang có trong 251e. ⇒ Đóng PR #335 kèm lý do;
  đừng merge hay cherry-pick.
- **PR #332 có payload thật** (mesh `sara_portrait_mesh.dart` +51/−12) và đã
  được **vá chồng** lên nền mới hơn (A.7/A.2 nằm trong 251e rồi). Patch cũ
  **không áp sạch** — phải làm lại trên nền 251e, không `git apply`.
- **PR #336 (ORCH-001)** +961/−11, 4 file, đã có commit tự sửa hex→token; và
  **PR #334 (DPD)** +796/−8, 7 file — cả hai là loại "nghiệm thu được ngay".
- **ZIPFORMER-LANG-001 không có commit nào trên remote.** Nhánh
  `arena/fcdda5a0-in4up` trả **404 Branch not found**; `asr_model_routing.dart`
  lần cuối đổi là `d32fc1ec` (2026-11-05), 0 hit cho 3 bundle mới ở **cả** 251e
  và `main`. Báo cáo "3 kiểm tra tĩnh đạt" là của môi trường không push.
  Hai điều chỉnh kỹ thuật so với báo cáo đó:
  1. Cả ba bundle đều là **transducer** (`zipformer-ru-int8` và
     `zipformer-ja-en-reazonspeech` có encoder/decoder/joiner;
     `zipformer-ctc-small-zh-int8` là **CTC** nên **không** nạp được bằng
     `_findAsrModelInDirSync` — hàm này đòi đủ `encoder + decoder + joiner +
     tokens`). Chỉ **ZH** là CTC; RU và JA+EN dùng được ngay.
  2. Không nên "chặn ZH" hoàn toàn: để profile ZH ở trạng thái **chưa hỗ trợ**
     (`🎛 không nạp được — engine chỉ nhận transducer`), vẫn hiện size + license.
