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

---

## 8. Vì sao "chỉ 1 cổng + 1 thợ" KHÔNG làm chậm tiến độ (đo được)

Owner hỏi đúng chỗ đau: nếu cổng đang bận thì ai nhận việc? Mục này trả lời
bằng số, không bằng cảm giác.

### 8.1 Xung đột không phải thứ làm chậm — số file chung quá ít để lo

Đo trên thực tế PR #326 (21 file, +525/−83): **xung đột duy nhất là
`AGENT-SYNC.md`** — file mà mỗi agent sửa **dòng của mình**. Toàn bộ 17 file
code **không xung đột**. Với PR #281 (8 file code): **0 xung đột code**.

Vì vậy dùng **rebase/cherry-pick** cho file code là đúng (owner nói đúng).
Nhưng `AGENT-SYNC.md`/`README`/`KANBAN` **không nên** cherry-pick: agent con
luôn cầm bản cũ của 3 file này (vì nó rebase từ tip lúc bắt đầu), nên
cherry-pick dòng của nó sẽ **kéo lùi** số liệu README của cổng. Đó là lý do
quy ước: **cổng tự ghi 3 file đó**, agent con chỉ ghi *nội dung việc của mình*.

### 8.2 Nút thắt thật: commit code và commit docs chạy 2 tốc độ khác nhau

Đo trong PR #326: **5 commit code** + **4 commit docs** (bàn giao, ghi chú
phối hợp). 4 commit docs đó không làm gì cho sản phẩm nhưng vẫn phải đi qua
CI. Nếu mỗi vòng lặp đều sinh 4 commit docs thì dây chuyền bị nghẽn ở chỗ
**không sản xuất ra gì**.

**Luật mới (đề xuất, áp ngay nếu owner đồng ý):** trong một nhánh con,
- commit code: bao nhiêu cũng được, mỗi commit một mục tiêu;
- commit docs phối hợp: **gộp vào CUỐI**, tối đa **2** commit cho cả nhánh
  (`docs(sync)` + `docs(bangiao)`). Không rải giữa các commit code.

Lý do: `docs/Bangiao/*` và `AGENT-SYNC.md` **không kích hoạt App Analyze** (path
filter chỉ có `lib/**`, `test/**`, `pubspec*`, workflow) ⇒ chúng chạy 1 job
5 giây, còn code chạy 7 job ~20 phút. Trộn lẫn là tự bắt code phải chờ docs.

### 8.3 Khi cổng bận thì sao — 3 tầng, không cần thêm người

| Tầng | Cơ chế | Trễ thêm |
|---|---|---|
| **Cổng đang chạy việc dài (CI 20 phút)** | agent con **không chờ**: vẫn commit + push vào nhánh mình, ghi dòng `🟡 chờ cổng nghiệm thu` | 0 |
| **Cổng hết lượt / bị ngắt** | bạn mở lượt mới bất kỳ; cổng đọc `AGENT-SYNC.md` + `docs/handoff/` là tiếp được ngay | 1 lượt |
| **Cổng chết hẳn, cần người thay** | mở **1 nhánh Arena mới**, dán đúng 3 dòng: đọc `VAN-HANH-AGENT.md` §1–§5, đọc `AGENT-SYNC.md`, nhận vai cổng | ~5 phút |

**Neo an toàn để không mất gì:** mọi thứ quan trọng nằm trong **git**, không
nằm trong đầu agent. Nếu một cổng chết, cổng sau chỉ cần 3 file:
`AGENT-SYNC.md` (ai làm gì), `docs/handoff/` (ai chờ ai), `KANBAN.md` (cái gì
xong). Không có trạng thái nào chỉ tồn tại trong chat.

### 8.4 Vì sao KHÔNG nên có 3+ agent chạy song song

Mỗi agent thêm vào phải trả 3 loại thuế:
1. **Thuế đồng bộ**: nó rebase từ một tip cũ, nên càng nhiều agent thì càng
   nhiều bản cũ của `AGENT-SYNC`/`README`/`KANBAN` phải dọn.
2. **Thuế CI**: mỗi push kích hoạt 7 job × 20 phút; 3 agent = 3× tải, hàng đợi
   dài ra ⇒ **tất cả** chậm hơn, kể cả cổng.
3. **Thuế review**: owner phải đọc 3 báo cáo thay vì 1, và tự phát hiện 2 báo
   cáo mâu thuẫn nhau.

Số agent tối ưu = **số vùng file độc lập có việc thật đang chạy**. Hiện repo
này có 3–4 lane thật (Read grammar, Dictionary, Bản đồ Ý nghĩa, Cabin) ⇒ **2–3
agent là đúng**, không phải 5.

### 8.5 Nếu owner muốn nhiều agent hơn: chỉ cần tách theo VÙNG FILE

Điều kiện để mở thêm agent mà **không** tăng thuế: hai agent không được sửa
cùng một thư mục. Ví dụ an toàn:

| Agent | Vùng được sở hữu | Không được đụng |
|---|---|---|
| A | `lib/features/grammar/**`, `lib/screens/read_mode/**` | mọi thứ khác |
| B | `lib/features/dictionary/**`, `lib/services/vocab_batch/**` | mọi thứ khác |
| C | `lib/features/cabin/**`, `android/.../cabin/**` | mọi thứ khác |

Nếu hai việc **cần cùng một file** ⇒ chúng **phải** nối tiếp, không song song.
Đây là luật vật lý, không phải quy định hành chính.
