# AGENT-SYNC — Bảng tiến độ liên agent (một chỗ đọc, không cần mở từng nhánh)

> **Vì sao có file này.** Owner làm việc với nhiều agent song song nhưng không
> muốn phải mở từng nhánh để xem "xong chưa". Cách cũ (mỗi agent kể tiến độ
> trong nhánh của nó) **không hoạt động**: agent chưa `push` thì không ai đọc
> được, và agent khác không thấy được tiến độ của nó. File này là **bảng ghi
> công khai trên nhánh cổng 251e** — nguồn duy nhất về "ai đang làm gì, tới đâu".
>
> **Luật:** chỉ ghi vào file này khi **đã push** commit có nội dung tương ứng.
> Không push ⇒ không có dòng. Đây là lý do tồn tại của luật: bảng phải phản ánh
> thứ người khác **đọc được**, không phải thứ đang nằm trong máy một agent.

## Cách dùng (3 câu)

1. **Agent** khi nhận việc: `git fetch` → đọc file này → thấy việc của mình ở mục
   *Đang chạy* → thêm/sửa **đúng dòng của mình** → push (hoặc mở PR nếu chưa
   được ghi trực tiếp lên 251e).
2. **Agent** khi xong: đổi trạng thái dòng mình thành `✅ đã push` + ghi **SHA
   ngắn** và **số CI run**. Không đổi dòng của agent khác.
3. **Owner** chỉ đọc **file này** (hoặc `KANBAN.md` cho trạng thái sản phẩm).
   Không cần mở nhánh nào.

## Luật chống "agent im lặng"

| Tình huống | Bắt buộc làm gì |
|---|---|
| Chưa viết được gì | Vẫn tạo dòng với trạng thái `🟡 mới nhận — chưa có commit` |
| Đang làm dở | Cập nhật `⏳ %` + commit gần nhất đã push |
| Bị chặn | `🚫` + chặn bởi **cái gì** (file? card? quyết định của owner?) |
| Xong nhưng CI đỏ | `🔴 CI đỏ` + tên job đỏ. **Không được** ghi ✅ khi CI chưa xanh |
| Sắp nghỉ / hết lượt | Ghi dòng `handoff` + đọc `docs/Bangiao/` trước khi dừng |

Quá **24 giờ** (hoặc **2 lượt làm việc**) không cập nhật ⇒ cổng đánh dấu `😴 im
lặng` và **owner coi như chưa nhận việc** — không giữ chỗ trong bảng.

## Bảng tiến độ (agent sửa dòng của mình ở đây)

| Nhánh | Việc (1 mục tiêu) | Trạng thái | Commit đã push | CI | Chặn bởi |
|---|---|---|---|---|---|
| `arena/01a0251e-in4up` | **Cổng tích hợp**: hợp nhất audit triage, nghiệm thu #281, Lexa→Sara, đồng bộ `main` | ✅ đã push | `a0ac89cd` | App Analyze 7/7 🟢 · Cabin native 🟢 · Docs stats 🟢 · Design 🟢 | — |
| `arena/e91e0d8c-in4up` | PR **#281** Cabin native ML Kit + TTS đọc bản dịch | ✅ **đã nghiệm thu vào 251e** (`aa6be884`) | `aae0b660`..`f802a5a1` | 🟢 trên nhánh PR | không còn chặn — code đã lấy, chỉ còn nghiệm thu máy Android |
| `main` | Bản phát hành | ✅ **= 251e** (`a0ac89cd`), tuyến tính, chỉ nhận fast-forward | = `a0ac89cd` | 7 🟢 / 1 cancel (concurrency) | — |
| `arena/a45a805f-in4up` | Read POS offline + full Aux/Modal/Part, chú giải gọn + Màu IPA thật; 3 prompt: `docs/Bangiao/read-grammar-quality-and-follow-up-lanes.md` | ⏳ PR #326; chưa merge/QA; chờ broad CI sau sửa source pins IPA/pop | `8c5805c` (base 251e `36ad6b4`); runtime `f422cbb` | `f422cbb`: vocabulary-form/goldens, web build, review/audio, knowledge, ML Kit, vocab tools xanh (`48093621211`); broad đang chạy; HEAD mới chỉ sửa pin IPA cũ | Cổng đo lại README stats (hiện 461411 lib lines / 558 test files); không sửa lane grammar/Read khi chưa chốt contract |
| _(trống — agent mới thêm dòng)_ | | | | | |

## Những file **chỉ cổng 251e được sửa** (agent khác cấm đụng)

Đây là danh sách "nam châm xung đột" — mọi agent sửa chúng song song là chắc
chắn đỏ CI:

- `docs/project/KANBAN.md`
- `README.md`, `README.vi.md`
- `pubspec.yaml`
- `lib/l10n/app_*.arb` (26 catalogue)
- `lib/core/language/generated_priority_native_pack.dart` và các file `generated_*`
- `lib/screens/main_shell.dart`
- `docs/project/AGENT-SYNC.md` (file này)

Cần thêm khóa i18n hoặc số liệu README? **Ghi yêu cầu vào PR** (danh sách key +
8 locale), cổng chèn. Đừng tự sửa.

## Hợp đồng dữ liệu giữa các nhánh

Trước khi hai nhánh cần "nói chuyện" với nhau, chốt **trước** ở
`docs/contracts/` (schema JSON + tên hàm + máy trạng thái). Không có file hợp
đồng ⇒ không được coi là "đã xong" dù code chạy được.
