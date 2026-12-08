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
| `main` | Bản phát hành | ✅ **= 251e**, tuyến tính, chỉ nhận fast-forward | = 251e | 🟢 | — |
| `arena/8f2d7daa-in4up` | **Bản đồ Ý nghĩa**: prompt hội đồng (PR #327) + **EVIDENCE 6 mục cho vòng 3** — conceptId/M3, ví dụ test, VocabPack V5, FSRS/ReviewState V6–V7, ADR next 0097, giấy phép D7 | ✅ đã push (PR **#329**, rebase-merge tuyến tính) | `ad12de2`, `f5d1fb1` | Docs stats 🟢 run `48100250791` | — |
| `arena/a8f06ada-in4up` | **MASCOT-SKIN-009** (Mitta Bồ Đề, diện mạo thứ 6) + mesh Live2D + ADR-0095 TTS | ✅ **đã nằm trong 251e** — kiểm **46/46 file khớp tuyệt đối** (so bản cuối nhánh với 251e); không còn gì để nghiệm thu | `cb189cb2` | 🟢 trên 251e | **chuyển giao cho vận hành mới** — xem `design/BAN_GIAO_CHO_AGENT_KHAC.md` |
| `arena/a45a805f-in4up` | **Read grammar quality**: POS theo ngữ cảnh, chú giải gọn, Màu IPA độc lập (PR **#326**) | ✅ **đã nghiệm thu vào 251e** — cherry-pick 5 commit code, 0 xung đột | `8c5805ce` (HEAD nhánh) | App Analyze **7/7 🟢** run `48095061650` | không còn chặn — còn QA máy thật (EN/VI/JA, 320px, dock, custom palette) |
| `arena/acb0a601-in4up` | **DICT-HUB-001** (LRU/prewarm + hub) và **DICT-VIEW-001** (chọn DB/bản gốc + audio MDD trong WebView) | ✅ đã push — PR **#328**, chờ CI/merge | `08f8cc5` | xem check trên PR #328 | QA thiết bị: ảnh/audio bản gốc, RAM batch 8 MiB, màn 400 dp |
| `arena/47d530c8-in4up` | SARA-MESH-001 khẩu hình mesh 2D (A+B1+B2+C+A.2) + ADR-0099 render linh vật + gói mở vòng R3D-V1 | ✅ BÀN GIAO `fa2ab44a` — 3 commit/8 file rebase trên `251e@639ea57`, **PR #332** mở chờ owner merge (đã gom 6→3 commit; ADR renumber 0094→0099 do 251e giữ 0094 cho đăng nhập web) | `fa2ab44a` | 🟢 Docs stats + kanban 🟢 (local) | KHÔNG còn chặn; còn owner: `flutter analyze`+test, eyeball khẩu hình (hệ số 0.30, mũ bao 0.95/0.82 chỉnh bằng mắt; lưu ý Lỗi 2 Bézier CHƯA vá — xem `design/BAN_GIAO_CHO_AGENT_KHAC.md` §CÒN TREO), rồi merge #332 |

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

## Hàng đợi yêu cầu giữa các agent

Khi agent A cần agent B chốt một thứ (schema, tên hàm, thứ tự commit) trước khi
làm tiếp: tạo file trong **`docs/handoff/`** theo mẫu ở `docs/handoff/README.md`.
Không hỏi qua chat của owner, không chờ im lặng.

Quá **2 lượt** không có trả lời ⇒ bên gửi **tự chọn phương án mặc định**, ghi
`⚠️ tự quyết vì quá hạn` trong file rồi làm tiếp. Không dừng cả dây chuyền vì
một câu hỏi treo.
