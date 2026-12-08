# VẬN HÀNH — Điều khiển hệ Agent AI của In4Up bằng vài agent

> Viết cho owner (PO), không phải cho lập trình viên. Mục tiêu: bạn chỉ cần
> **2 cửa** và **1 file đọc**, không phải mở 5 nhánh để hỏi "xong chưa".

---

## 0. Mô hình 2 cửa (bỏ mô hình "mỗi việc một agent")

| Cửa | Là ai | Nhận gì | Không nhận gì |
|---|---|---|---|
| **Cửa 1 — Cổng** | nhánh `arena/01a0251e-in4up` (251e) | mọi yêu cầu của bạn; tự chia việc; giữ file chung; nghiệm thu; tag + build + release | — |
| **Cửa 2 — Thợ** | **1** nhánh con, mở khi cổng bảo "việc này cần nhánh riêng" | **1** mục tiêu, **1** vùng file | không đụng KANBAN/README/pubspec/ARB |

Bạn **không cần** mở nhiều agent. Nếu một việc không tách được thành 1 mục
tiêu + 1 vùng file thì nó chưa đủ chín để giao — chia tiếp.

**Vì sao 2 cửa chứ không phải 5:** mọi agent thứ 3 trở đi đều phải sửa file
chung (KANBAN, README, ARB) ⇒ xung đột chắc chắn, và bạn phải đi hỏi từng nơi.
2 cửa là **số cửa nhỏ nhất mà vẫn song song được**.

---

## 1. Vòng chạy chuẩn (bạn chỉ cần nhớ 4 câu lệnh)

Nói với cổng:

| Bạn nói | Cổng làm |
|---|---|
| `"chia việc"` + danh sách | trả về 4 mục (⚠️ cảnh báo · 🗂️ bản đồ tách · 🔗 hợp đồng · 📋 prompt giao việc) |
| `"nghiệm thu #<số PR>"` | đọc diff thật, đối chiếu, lấy code nếu đạt, ghi bằng chứng vào KANBAN |
| `"đồng bộ main"` | fast-forward `main` lên 251e nếu đủ 5 điều kiện "hoàn thiện, ổn" |
| `"làm release"` | bump + tag + build 4 nền tảng + publish |

Bạn chỉ cần **mở `docs/project/KANBAN.md`** (mục lục ở đầu file) và
**`docs/project/AGENT-SYNC.md`** (bảng tiến độ liên agent).

---

## 2. Ba file là "bộ não chung" của các agent

| File | Vai trò | Ai được sửa |
|---|---|---|
| `docs/project/KANBAN.md` | **trạng thái sản phẩm** — việc nào xong/chưa, chờ nghiệm thu máy | chỉ cổng 251e |
| `docs/project/AGENT-SYNC.md` | **tiến độ liên agent** — ai đang làm gì, commit nào đã push, CI nào xanh | mỗi agent sửa **dòng của mình** |
| `docs/contracts/` + `docs/Bangiao/` | **hợp đồng dữ liệu** và **bàn giao** khi một agent dừng | agent tạo, cổng duyệt |

Luật quan trọng nhất: **chưa push thì không có dòng.** Vì thứ chưa push thì
người khác không đọc được — kể cả agent khác, kể cả bạn.

---

## 3. Agent "nói chuyện" với nhau qua file — mẫu dùng ngay

Không cần hạ tầng gì thêm. Giao thức là **file + commit**, thứ đã có sẵn:

### 3.1 Hàng đợi yêu cầu (agent A → agent B)
Tạo `docs/handoff/HQ-<số>-<việc>.md`:

```markdown
# HQ-012 — cần schema từ điển chốt trước khi làm UI

- **Từ:** `feat/data-dict-schema`
- **Đến:** `feat/ui-dict-image`
- **Cần gì:** chốt tên khoá `image.source|url|assetPath` (xem đề xuất dưới)
- **Vì sao chặn:** UI không vẽ được 3 trạng thái nếu chưa biết khoá
- **Đề xuất:** [dán schema]
- **Hạn:** trước khi tôi merge (đang `🟡 chờ`)
- **Trạng thái:** ⏳ mở
```

Bên nhận sửa đúng 2 dòng cuối (`Trạng thái: ✅ trả lời` + câu trả lời) và push.
Bên gửi đọc lại file đó — **không cần hỏi qua chat**.

### 3.2 Bảng tiến độ (mọi agent → bạn)
`docs/project/AGENT-SYNC.md`, mỗi agent một dòng, cập nhật **ngay sau khi push**.

### 3.3 Quy ước commit để máy đọc được
```
feat(<vùng>): <mục tiêu> (<CARD-ID>)
```
Một commit = một mục tiêu = một card. Nhờ vậy `git log --grep <CARD-ID>` là
ra toàn bộ lịch sử của việc đó, không cần hỏi ai.

---

## 4. Vì sao nhánh Arena AI "đứng im không hồi âm"

Các nguyên nhân có thật đã gặp trong repo này:

| Triệu chứng | Nguyên nhân thật | Cách phòng |
|---|---|---|
| Agent im lặng, không trả lời | agent hết lượt / bị ngắt giữa lúc chạy lệnh dài | **luật `🟡`**: phải push dòng nhận việc trong 10 phút đầu ⇒ bạn biết nó có tồn tại |
| Nhánh không nhúc nhích nhưng "đang làm" | lệnh chạy quá lâu (build, test) và bị cắt | giao việc **nhỏ**; cấm chạy build 4 nền tảng trong nhánh con |
| CI đỏ mà agent nói "xanh" | agent đọc run của commit cũ, hoặc tự tuyên bố | bắt buộc ghi **SHA + số run**; cổng kiểm lại |
| Sửa xong nhưng mất khi rebase | nhánh bị force-push/đè | agent con **cấm force-push**; cổng chỉ fast-forward |
| Test thêm vào mà CI không chạy | workflow liệt kê tên file, không glob | kiểm `grep <tên test> .github/workflows/*.yml` trước khi tuyên bố |

**Không có "agent thế thân" tự động.** Cái thay thế được là **file trạng thái**:
nếu agent A chết, agent B đọc `AGENT-SYNC.md` + `docs/handoff/` là tiếp được
ngay, không mất thông tin. Đó chính là điều bạn muốn — và nó bền hơn một
"trợ lý chạy song song", vì trợ lý cũng có thể chết.

---

## 5. Ba luật cứng (không thương lượng)

1. **Tuyến tính**: `251e` và `main` không có merge commit mới. `main` chỉ nhận
   fast-forward từ 251e. Nhánh con vào 251e bằng **rebase hoặc cherry-pick nội
   dung**, không merge.
2. **File chung do cổng giữ**: `KANBAN.md`, `README*.md`, `pubspec.yaml`,
   `lib/l10n/app_*.arb`, `lib/core/language/generated_*`, `main_shell.dart`.
   Agent con cần đổi ⇒ **ghi yêu cầu vào PR**, cổng chèn.
3. **Chưa nghiệm thu máy thật thì card không được `done`**. CI xanh ≠ chạy được
   trên máy người dùng. Repo này đang có **⏳ 100 card** chờ đúng điều đó.

---

## 6. Khi nào bạn phải tự quyết (và chỉ khi đó)

Chỉ 3 loại việc cần bạn, vì máy không tự quyết được:

- **Đánh đổi sản phẩm**: bỏ tính năng hay giữ, ưu tiên cái nào.
- **Nghiệm thu máy thật**: cắm máy, bấm thử, nói "được" hoặc "chưa".
- **Phát hành**: có cho người dùng tải bản này không.

Mọi việc còn lại (chia việc, kiểm chứng, gộp commit, sửa CI, giữ file chung)
cổng tự làm và **báo lại bằng bằng chứng**, không cần bạn nhắc.

---

## 7. Nhịp làm việc đề xuất

| Nhịp | Việc |
|---|---|
| Mỗi lượt bạn mở chat | cổng đọc `AGENT-SYNC.md` trước, báo "có gì mới" trong 3 dòng |
| Khi có PR từ nhánh con | bạn nói `"nghiệm thu #<số>"` — cổng đọc diff thật rồi quyết |
| Khi bạn cầm máy thật | nói tên card; cổng đóng card + ghi bằng chứng bạn đưa |
| Cuối vòng (5–10 việc) | `"làm release"` — tag + build + publish |

Không cần họp, không cần mở từng nhánh. Một file tiến độ, một file trạng thái.
