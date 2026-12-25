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

---

## 9. `main` là "nơi chuẩn" — vậy lỗi lây sang `main` thì sao? (câu hỏi quan trọng nhất)

Owner hỏi: *"nếu đồng bộ 251e với main hoài thì không cần cơ chế kiểm thử build
bản beta hay gì sao? Lỡ có lỗi nó lây qua main là nơi chuẩn thì sao?"*

Câu trả lời ngắn: **lo ngại này ĐÚNG, và trước 2026-08-21 hệ thống chưa có gì
chặn.** Đã sửa. Dưới đây là toàn bộ cơ chế.

### 9.1 Ba tầng bảo vệ khác nhau — đừng nhầm tầng nào làm gì

| Tầng | Câu hỏi nó trả lời | Công cụ | Chạy khi nào |
|---|---|---|---|
| **A. Tĩnh** | Code có biên dịch được, test có xanh? | `App Analyze` (7 job: analyze, locale, vocabulary, knowledge, review-audio, mlkit, web) | mỗi push có `lib/**` hoặc `test/**` |
| **B. Đóng gói** | Bản cài có **build ra được** trên 4 nền tảng? | `build_final_complete` (Android · iOS · Windows · Linux · SHA256SUMS) | **chỉ khi push TAG** |
| **C. Cài thật** | Bản cài có **chạy được** trên máy người dùng? | không tự động được — **owner cài và bấm thử** | thủ công |

**Điểm mấu chốt:** tầng A **không** phát hiện được lỗi thuộc tầng B và C. Ví dụ
thật trong repo này:
- `whisper-cli.exe` thiếu DLL trên Windows — biên dịch xanh, test xanh, **cài mới lộ**.
- Model VieNeu/Piper không được đóng gói — test xanh, **APK cài mới lộ**.
- IPA thiếu file cấu hình — analyze xanh, **chỉ lộ khi cài lên iPhone**.

⇒ **"CI xanh" KHÔNG đồng nghĩa "main an toàn"**. Đó chính là lỗ hổng owner cảm thấy.

### 9.2 Số đo thật của lỗ hổng (trước khi sửa)

| Chỉ số | Giá trị |
|---|---|
| Tag phát hành gần nhất | `1.37.0` (`eac5d8fd`, 2026-12-06) — build 5/5 🟢 |
| `main` hiện tại | `e3be76ef` |
| **`main` đi trước bản đã đóng gói** | **45 commit** |
| Trong đó | **12 `feat` + 10 `fix`** = **22 commit "có chất" chưa từng được build** |

Nghĩa là: 22 thay đổi hành vi đã nằm trên "nơi chuẩn" mà **chưa từng được đóng
gói lần nào**, chứ chưa nói tới cài thử. Đây đúng là rủi ro owner lo.

### 9.3 Cơ chế đã thêm — cổng `main_guard`

`tool/main_guard.py` + `tool/main_guard_policy.json` + nối vào
`docs_stats_guard.yml` (chỉ chạy khi `github.ref == 'refs/heads/main'`).

**Luật:** `main` chỉ được đi trước tag phát hành gần nhất **tối đa 4 commit**.
Vượt ngưỡng ⇒ CI đỏ, kèm hướng dẫn tag một bản để đóng gói thật.

Vì sao **4** chứ không phải 0 hay 20:
- **0** sẽ chặn cả việc sửa docs ⇒ không thực tế.
- **20** là đúng lỗ hổng hiện tại; vô dụng.
- **4** cho một vòng việc nhỏ (1–2 `feat` + 1–2 `fix`) đi qua, nhưng **không
  bao giờ** tích được 45 commit như hiện tại.

Cổng **không chặn nhánh làm việc** — 251e được tự do đi trước bao xa cũng được.
Nó chỉ chặn `main`, vì `main` là nơi owner và người dùng coi là chuẩn.

### 9.4 Bản beta dùng thế nào (đúng ý owner)

`build_final_complete` đã có sẵn trigger cho tag beta (`[0-9]*-Beta`,
`[0-9]*-beta*`). Quy trình:

```bash
# 1. Đóng băng 251e ở trạng thái muốn kiểm
git tag -a 1.38.0-Beta <sha> -m "beta: kiểm 4 nền tảng trước khi vào main"
git push origin 1.38.0-Beta
# 2. build_final_complete tự chạy 4 nền tảng; xanh hết là CÓ bản đóng gói thật
# 3. Owner cài APK/IPA/zip/tar.gz lên máy thật, bấm thử
# 4. Xong mới fast-forward main sang 251e
```

**Tag beta = "main được phép tiến thêm 4 commit".** Không cần owner cài đủ 4 nền
tảng — chỉ cần **một** nền tảng chạy được, và build 4 nền tảng xanh.

### 9.5 Ba mức "đỏ" và ai xử lý

| Đỏ ở | Nghĩa | Ai sửa | Có chặn main không |
|---|---|---|---|
| `App Analyze` | code không biên dịch / test hỏng | agent đang làm | **có** — không được vào 251e |
| `build_final_complete` | bản cài không đóng gói được | cổng (trước khi tag) | **có** — không tag, không tiến |
| `main_guard` | main đi trước bản build quá xa | cổng | **có** — phải tag beta |
| Cài thật lỗi | bản cài chạy sai | owner báo, cổng sửa | **có** — tag lại, không tiến tiếp |

### 9.6 Điều cổng này KHÔNG làm (nói thật)

- **Không** tự cài lên máy bạn được. Bước "bấm thử" vẫn phải do bạn.
- **Không** phát hiện lỗi chỉ lộ sau nhiều ngày dùng (rò rỉ pin, hỏng cache).
- **Không** thay được một bản beta cho người dùng thật thử.
- Ngưỡng `max_ahead` là **do cổng tự đặt ra**, không phải bạn yêu cầu. Nếu bạn
  thấy 4 quá chặt hoặc quá lỏng, nói số bạn muốn — **bạn** là người quyết.

### 9.7 Vì sao vẫn nên fast-forward `main`, không dùng mô hình "main chỉ merge khi release"

Cách khác (chỉ cập nhật `main` lúc release) cũng đúng, nhưng có hại hơn ở repo
này: `main` sẽ lệch rất xa 251e phần lớn thời gian, và mỗi lần đồng bộ lại là
một lần "big bang" — chính là kiểu lệch 2.221 commit đã gây ra vấn đề trước đây.
Fast-forward + cổng ngưỡng giữ `main` **luôn gần 251e** và **luôn gần bản đã
build** cùng lúc. Đó là lý do chọn cách này.

---

## 10. Khi nào build release thẳng, khi nào phải beta

Câu hỏi owner: *"trường hợp nào build release thẳng bản mới, chừng nào phải chạy beta?"*

### 10.1 Quy tắc một câu

> **Chạm vào thứ người dùng CẢM NHẬN ĐƯỢC ⇒ beta. Chỉ sửa chữ/nhãn/tài liệu ⇒
> release thẳng.**

### 10.2 Bảng quyết định

| Loại thay đổi trong vòng này | Ví dụ thật | Làm gì |
|---|---|---|
| **Bản cài / native / đóng gói** | thêm `.so`, `.dll`, model, sửa `build.gradle.kts`, `pubspec` dependency, R8/proguard | **BẮT BUỘC beta** — `App Analyze` không thấy gì cả |
| **Hành vi người dùng** | từ loại, chú giải, màu, IPA, TTS, đọc PDF, Cabin | **beta** nếu đổi nhiều chỗ; release thẳng được nếu 1–2 `fix` nhỏ, đã có test pin |
| **Dữ liệu / migration khoá lưu** | đổi key setting, schema SRS, định dạng file | **BẮT BUỘC beta** — sai là mất dữ liệu người dùng |
| **Quyền / đăng nhập / OAuth** | Keystore SHA-1, Firebase, web login | **BẮT BUỘC beta** — lỗi chỉ lộ trên máy thật có tài khoản thật |
| **Chỉ docs / nhãn chữ / comment** | KANBAN, ADR, README, chuỗi ARB | **release thẳng** — nhưng phải khác `versionCode` để cài đè được |
| **Đúng 1 lỗi P0 đã tái hiện được** | app văng, không mở được | **release thẳng** (PATCH), nhưng cài thử ngay sau khi build |

### 10.3 Vì sao không thể "release thẳng" cho mọi thứ

`main` đi trước bản đóng gói tối đa **4 commit** (cổng `main_guard` §9). Vượt
ngưỡng là CI đỏ. Vậy mỗi vòng 4 commit bạn **buộc** phải tag một bản — và bản
đó nên là **beta** trước, chứ không phải `Latest` cho người dùng.

### 10.4 Quy trình beta (đã có sẵn trigger)

```bash
# 1. Đóng băng đúng commit muốn kiểm
git tag -a 1.38.0-Beta <sha> -m "beta: kiểm 4 nền tảng"
git push origin 1.38.0-Beta
# 2. build_final_complete tự chạy Android/iOS/Windows/Linux
# 3. Cài 1 bản lên máy thật, bấm thử
# 4. Xong mới: bump version + tag 1.38.0 + release Latest
```

Tag beta **không** chiếm chỗ `Latest` nên người dùng không thấy.

### 10.5 Kiểm chữ ký — chuyện owner gặp "phải xoá app cũ"

Triệu chứng: cài bản GitHub Actions trước, sau đó cài bản build **local** bằng
`flutter build apk --release --flavor stable` ⇒ **"App not installed"** / lỗi gói
⇒ buộc phải gỡ app cũ.

Nguyên nhân đã tìm ra, **không phải lỗi ngẫu nhiên**:

| Nguồn build | Khoá ký | Cài đè lên nhau? |
|---|---|---|
| GitHub Actions **có** 4 secret | **RELEASE keystore** | ✅ được |
| GitHub Actions **thiếu** secret | debug keystore (chỉ warning) | ❌ phải gỡ |
| **Build local** không có `android/key.properties` | **debug keystore** | ❌ phải gỡ |

`android/app/build.gradle.kts` đã tự in cảnh báo đúng câu này:
> `WARNING release: KHÔNG có android/key.properties → ký bằng DEBUG keystore.
> APK cài được nhưng KHÔNG update đè được bản ký khác key (phải gỡ bản cũ).`

**Cách sửa (làm 1 lần, dùng mãi):** build local luôn ký bằng **cùng khoá với CI**.

```bash
# Lấy keystore từ GitHub Secrets về máy (1 lần)
# Secrets → ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD,
#           ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD
echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > android/app/in4up-release.jks
cp android/key.properties.example android/key.properties
# rồi điền storeFile / storePassword / keyAlias / keyPassword
flutter build apk --release --flavor stable --target-platform android-arm64
# Kiểm: log PHẢI in "[in4up-sign] release: ký bằng keystore RELEASE"
```

⚠️ `android/key.properties` và `*.jks` **không được commit** (đã có trong
`.gitignore`). Mất keystore = **không bao giờ update đè được người dùng cũ** ⇒
sao lưu riêng.

**Cổng mới (SIGN-KEY-001):** `scripts/ci/android_verify_apk_signed.sh` nay
**chặn cả chữ ký DEBUG**, không chỉ chặn APK unsigned. Trước đây APK ký debug
lọt qua vì nó "vẫn đã ký". Từ nay CI đỏ nếu APK không phải key phát hành.

---

## 11. Cổng báo đỏ ≠ repo hỏng — bài học 2026-12-08 (MAIN-GUARD-002)

Sự việc thật, ghi lại để không ai lặp lại (kể cả agent):

`Docs stats guard` trên `main` trả **failure** với thông điệp
`[main_guard] chưa có tag phát hành nào trong lịch sử main.`
Đọc câu đó, kết luận tự nhiên là: *"lịch sử `main` hỏng, tag `1.37.0` / `1.36.1`
/ `1.36.0` bị mất"*. **Kết luận đó SAI.**

### 11.1 Nguyên nhân gốc: `actions/checkout` mặc định làm cổng TỰ MÙ

`actions/checkout@v4` mặc định:

```yaml
fetch-depth: 1      # chỉ 1 commit
fetch-tags: false   # KHÔNG lấy tag
```

`main_guard.py` dùng `git describe --tags origin/main` để tìm tag phát hành
gần nhất. Trong một clone sâu **1 commit** và **không có tag**, `describe`
không thể thấy tag nào ⇒ trả rỗng ⇒ cổng rơi vào nhánh *"chưa có tag"* và báo
đỏ **với lý do sai**. Cổng không hỏng vì repo; cổng hỏng vì **thiếu dữ liệu
để tự kiểm tra**.

**Đã sửa (gốc):** `.github/workflows/docs_stats_guard.yml` bước `Checkout` nay
có `with: { fetch-depth: 0, fetch-tags: true }`. **Không ai được gỡ hai dòng
này** — gỡ ra là cổng mù lại và báo đỏ sai.

### 11.2 Cách chẩn đoán ĐÚNG (làm theo thứ tự này, đừng đoán)

```bash
# BƯỚC 0 — LUÔN hỏi câu này trước tiên
git rev-parse --is-shallow-repository
#   true  ⇒ mọi kết luận về lịch sử/tag đều KHÔNG ĐÁNG TIN. Đi bước 1.
#   false ⇒ clone đủ, đọc kết quả được.

# BƯỚC 1 — lấy đủ lịch sử rồi mới kết luận
git fetch --unshallow --tags origin

# BƯỚC 2 — tag có thật nằm trong main không?
git merge-base --is-ancestor 1.37.0 origin/main && echo "CÓ" || echo "KHÔNG"
git describe --tags origin/main        # vd: 1.37.0-51-g639ea573
git rev-list --count origin/main       # tổng số commit
```

Kết quả đo thật ngày 2026-12-08 (sau khi `--unshallow`):

| Câu hỏi | Kết quả | Nghĩa |
|---|---|---|
| `1.37.0` có trong `main`? | **CÓ** | tag không hề mất |
| `git describe origin/main` | `1.37.0-51-g639ea573` | main đi trước tag **51 commit** |
| tổng commit `main` | **2287** | lịch sử đầy đủ |

⇒ **Lịch sử `main` hoàn toàn bình thường.** Cảnh báo "main là nhánh cụt" là
**sai** và đã được đính chính.

### 11.3 Ba nguyên nhân khác nhau — không được gộp làm một

`tool/main_guard.py` nay phân biệt (`diagnose_no_tag()`):

| Mã | Nghĩa | Có phải lỗi repo? | Xử lý |
|---|---|---|---|
| `shallow` | clone nông, cổng mù | **KHÔNG** — lỗi cấu hình CI | thêm `fetch-depth: 0` + `fetch-tags: true`; local: `git fetch --unshallow --tags` |
| `tags` | clone có tag, nhưng **không tag nào nối vào `main`** | CÓ, thật | xem 5 tag cổng in ra, đối chiếu `merge-base --is-ancestor` |
| `none` | clone không có tag phát hành nào | CÓ, thật | mọi commit trên `main` chưa từng được build |

### 11.4 Luật rút ra

1. **`git rev-parse --is-shallow-repository` là câu hỏi ĐẦU TIÊN** trước mọi
   kết luận về lịch sử, tag, ancestry, rebase.
2. Một thông điệp cổng có thể **sai về nguyên nhân** dù đúng về việc "có gì đó
   không ổn". Phải kiểm bằng lệnh git trước khi báo cho owner.
3. Một cổng mà **không tự kiểm được dữ liệu đầu vào của nó** là cổng nguy hiểm
   hơn không có cổng: nó tạo niềm tin sai. Khi viết cổng mới, luôn thêm nhánh
   *"tôi không đủ dữ liệu để kết luận"* — khác hẳn *"dữ liệu sai"*.

### 11.5 `main` hiện vẫn ĐỎ — và lần này là đỏ ĐÚNG

Sau khi sửa, cổng đọc đúng `1.37.0` và báo: **`main` đi trước bản phát hành
51 commit / 25 commit `feat`+`fix` chưa từng được đóng gói**. Đây là **việc
thật cần làm**, không phải lỗi cổng: phải tag một bản (**beta cũng được**)
rồi cài thử trên máy thật. Xem §10 để chọn release thẳng hay beta.

**Không được** nâng `max_ahead` trong `tool/main_guard_policy.json` để "cho
qua" — đó là tự tắt cổng.

### 11.6 Điểm mù thứ ba: sửa cổng mà cổng không chạy

`docs_stats_guard.yml` lọc theo `paths` và **không liệt kê `tool/main_guard.py`**.
Hệ quả: sửa chính cổng thì workflow **không khởi động** ⇒ có thể làm hỏng
`main_guard.py` mà không ai biết. Đã thêm vào cả `push` và `pull_request`:

```yaml
- 'tool/main_guard.py'
- 'tool/main_guard_policy.json'
- '.github/workflows/docs_stats_guard.yml'
```

### 11.7 Điểm mù thứ tư: log Actions không tải được ⇒ đỏ mà không rõ lý do

Log job nằm trên `blob.core.windows.net` và **thường không tải được** từ môi
trường agent (`gh run view --log`, `--log-failed`, `gh api .../jobs/ID/logs`
đều `EOF`). Chỉ **annotation** qua check-runs API là đọc được.

Vì vậy `main_guard.py` nay có `announce()`: in ra stdout **và** phát
`::error title=...::message` khi `GITHUB_ACTIONS=true`. Hai thông điệp **tách
bạch**, không gộp:

| Tình huống | Annotation |
|---|---|
| clone nông | `main_guard (cổng bị mù, không phải repo hỏng)` — *"clone nông nên không thấy tag nào. Đây KHÔNG phải lỗi của main"* |
| vượt ngưỡng thật | `main_guard (đỏ ĐÚNG lý do)` — *"main đi trước bản phát hành '1.37.0' 55 commit (ngưỡng 4); 29 feat+fix chưa từng được đóng gói"* |

**Cách đọc kết quả cổng khi log bị chặn:**

```bash
SHA=<commit sha>
ID=$(gh api "repos/Pabhassaracitto/In4Up/commits/$SHA/check-runs" \
      -q '.check_runs[]|select(.name=="guard")|.id')
gh api "repos/Pabhassaracitto/In4Up/check-runs/$ID/annotations" \
      -q '.[]|select(.message|test("main_guard"))|.message'
```

### 11.8 Trạng thái sau khi sửa (đo trên `main` commit `bdc4a2f4`)

```
[failure] main_guard (đỏ ĐÚNG lý do) ::
  main đi trước bản phát hành '1.37.0' 55 commit (ngưỡng 4);
  29 feat+fix chưa từng được đóng gói.
  Cần tag một bản (beta cũng được) rồi cài thử máy thật.
```

⇒ Cổng **đọc đúng tag**, **báo đúng lý do**, **nói rõ phải làm gì**. `main`
vẫn đỏ — nhưng đây là **việc thật**: 55 commit / 29 feat+fix chưa từng được
đóng gói và cài thử. Việc tiếp theo là **tag một bản beta** (§10), không phải
sửa thêm cổng.

---

## 12. Hướng dẫn AUDIT một bản release (dùng được cho 1.38.0 và mọi bản sau)

Owner hỏi: *"cho tui hướng dẫn audit bản này"*. Đây là quy trình, **làm theo thứ
tự từ trên xuống**, mỗi bước có **kết quả đo được** — không có bước nào là
"cảm thấy ổn".

### 12.1 Nguyên tắc: audit là ĐO, không phải ĐỌC

Một bản release chỉ coi là đã audit khi mỗi mục dưới đây **có con số hoặc bằng
chứng**. "Em đã kiểm rồi" không phải bằng chứng.

| Loại bằng chứng | Đếm được? | Ghi ở đâu |
|---|---|---|
| Job CI xanh | ✅ | `gh run list` / check-runs |
| Test xanh | ✅ | log job |
| Bản cài **chạy được** trên máy thật | ❌ chỉ người thật xác nhận | mục 12.5 |
| Tính năng **có trong bản đóng gói** | ✅ | so `tag` với `commit` |

### 12.2 BƯỚC 1 — Xác nhận bản đóng gói chứa đúng thứ mình nghĩ

Đây là bước **hay bị bỏ nhất** và đã gây sai thật ở bản `1.38.0-Beta` đầu tiên
(tag neo ở `21af2f56`, thiếu 2 commit sau ⇒ tính năng hoàn tác từ vựng **không
có trong APK** dù CI xanh).

```bash
# Tag đang trỏ vào commit nào?
git rev-list -n1 1.38.0-Beta

# Commit đó có phải tip 251e hiện tại?
git log --oneline -1 origin/arena/01a0251e-in4up

# Những commit CÓ trên nhánh nhưng KHÔNG có trong bản đóng gói:
git log --oneline 1.38.0-Beta..origin/arena/01a0251e-in4up
```

Nếu lệnh thứ ba **in ra gì** ⇒ bản cài **thiếu** những thứ đó. Phải tag lại
hoặc ghi rõ "bản này chưa có X".

### 12.3 BƯỚC 2 — Đủ 4 nền tảng + chữ ký

```bash
gh release view 1.38.0-Beta --json assets -q '.assets[]|"\(.name) \(.size)"'
```

Phải thấy **5 asset**: Android APK · iOS IPA · Windows ZIP · Linux tar.gz ·
SHA256SUMS.txt. Thiếu cái nào ⇒ job nền tảng đó đỏ, xem `gh run view <id>`.

Kiểm chữ ký (SIGN-KEY-001) — job phải có 2 bước xanh:

```bash
gh run view <build_run_id> --json jobs \
  -q '.jobs[]|select(.name|test("Android"))|.steps[]|select(.name|test("sign";"i"))|"\(.conclusion) \(.name)"'
```

Phải thấy `Verify APKs are signed` = success. Nếu APK ký **debug keystore**,
người dùng phải xoá app cũ mới cài được — đó là lỗi chặn phát hành.

### 12.4 BƯỚC 3 — Đọc annotation, KHÔNG đọc log

Log job GitHub Actions nằm trên `blob.core.windows.net` và **thường không tải
được**. Annotation thì luôn đọc được:

```bash
SHA=<commit sha>
ID=$(gh api "repos/Pabhassaracitto/In4Up/commits/$SHA/check-runs" \
      -q '.check_runs[]|select(.name=="guard")|.id')
gh api "repos/Pabhassaracitto/In4Up/check-runs/$ID/annotations" -q '.[].message'
```

Với job test, annotation chứa **đúng dòng assertion hỏng** + số dòng — đủ để
sửa mà không cần log.

### 12.5 BƯỚC 4 — Audit trên máy thật (chỉ người làm được)

Máy không chạy được Flutter trong sandbox ⇒ bước này **bắt buộc do owner làm**.
Danh sách kiểm tối thiểu cho `1.38.0`:

| # | Kiểm gì | Cách kiểm | Đạt khi |
|---|---|---|---|
| 1 | Cài đè được | cài lên bản 1.37.0 đang có | **không** phải xoá app cũ, dữ liệu còn nguyên |
| 2 | Trộn 80/20 | tab Đọc → chọn «Trộn» | có chữ trộn, **không** nền trắng |
| 3 | Khẩu hình Sara | cho Sara nói câu dài, nhìn kỹ | mép miệng di chuyển, **không** rách ngang, má không bè |
| 4 | Từ điển Lạc Việt | tra 1 từ có DB Lạc Việt | hiện kết quả, **không** spinner vô hạn |
| 5 | Hoàn tác từ vựng | Rà soát từ vựng → xác nhận → **mở lại màn hình** | nút "Hoàn tác đợt cuối" **hiện** |
| 6 | Tải model | tải 1 model AI + 1 giọng Piper | % tiến trình chạy, không treo, không hết dung lượng |
| 7 | RAM | mở AI chat local + dịch offline cùng lúc | app không bị hệ thống giết |
| 8 | Sinhala | đọc thử văn bản tiếng Sinhala | có tiếng (sau khi thêm `si_LK`) |

Ghi kết quả vào card KANBAN tương ứng: **đạt** ⇒ `✅ done`; **không đạt** ⇒
mở card mới với **triệu chứng + máy + phiên bản**, không sửa mò.

### 12.6 BƯỚC 5 — Chốt

| Kết quả audit | Việc làm |
|---|---|
| 8/8 đạt | tag `1.38.0` (không `-Beta`) trên **cùng commit** → release thành `Latest` |
| có mục không đạt | **không** tag bản chính thức; sửa rồi lặp lại từ 12.2 |

Luật: **beta không tự thành Latest.** Người quyết là owner, sau khi cài thật.

### 12.7 Bẫy đã gặp — ghi để không lặp

1. **Tag neo sai commit** ⇒ bản cài thiếu tính năng dù CI xanh (§12.2).
2. **Test "xanh" do tìm sai chuỗi.** Màn hình import `localized_material.dart`
   thì `Text` bị shim dịch thay thế ⇒ `find.text('chuỗi tiếng Việt')` **luôn
   sai** ở locale `en`. Dùng `AppUITranslations.translate(key,'en')`.
3. **File test không biên dịch được vẫn lọt** nếu cổng không chạy analyzer trên
   nó (đã xảy ra với `b6e60f65`: `isGreaterThan`, `find.descendants`).
4. **Cổng đỏ ≠ repo hỏng** — xem §11, luôn hỏi
   `git rev-parse --is-shallow-repository` trước.
5. **Catalogue nguồn ngoài bị cũ** — `piper_voice_catalog.dart` ghi Sinhala
   "không có" trong khi HuggingFace đã có `si_LK` từ 10 ngày trước. Mọi danh
   sách nguồn ngoài phải có **ngày kiểm** và **cách kiểm lại**.
