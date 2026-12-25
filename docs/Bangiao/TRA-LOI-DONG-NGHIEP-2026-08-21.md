# Trả lời đồng nghiệp (dự án khác) — 2026-08-21

> Gửi cho một dự án khác đã góp ý về cách In4Up vận hành đa agent. Bản này là
> nguồn gốc của tin nhắn đã gửi, giữ lại để lần sau không phải dựng lại lập luận.
> Người nhận **không** phải owner và **không** đọc được repo này.

## Cảm ơn — 2 điểm đã tiếp thu và đã sửa xong

**1. Card KANBAN.** Bạn nói mã việc phải xuất hiện giống hệt ở 4 nơi. Chúng tôi
làm 3 nơi và **quên KANBAN** — `grep` 4 mã trong `KANBAN.md` trả về 0. Nay đã
thêm 4 card (305 → 309 dòng), mục lục tái sinh, README hai bản cập nhật theo cổng
`docs_stats_guard`.

**2. "Có lệnh máy kiểm mã trùng".** Đây là điểm giá trị nhất, và chúng tôi đã
phải nói thẳng với chính mình: cái chúng tôi có **không phải** cổng máy. Nó chỉ là
một dòng `grep` chép trong tài liệu — không ai chạy. Nay đã có
`tool/ma_viec_guard.py` chạy thật trong CI: 5 phép kiểm (mã trùng, mã mồ côi,
prompt khai báo lệch, prompt thiếu câu xưng danh, mã sai dạng vùng).

## Một chỗ chúng tôi KHÔNG làm theo, và lý do có thể bạn cần

Góp ý ngụ ý chỉ cần thêm lệnh kiểm là đủ. **Không đủ — đặt cổng sai chỗ còn tệ
hơn không có cổng.** Bên tôi có một workflow hay chạy khi đổi tài liệu
(`docs_stats_guard.yml`), nhưng nó **không** chạy khi thợ sửa `lib/**`. Đặt phép
kiểm mã việc vào đó thì một thợ sửa code mà quên khai báo sẽ **lọt qua im lặng**,
và cả đội sẽ tin là mình đã có cổng.

Cách đúng: gắn phép kiểm vào **job chạy trên mọi push nhánh làm việc**, không lọc
path. Bên tôi là `app_analyze.yml` — thêm 4 dòng path kích hoạt (cho cả `push` và
`pull_request`) + một bước `python3 tool/ma_viec_guard.py --check` **ngay sau
checkout, trước mọi bước cần Flutter**. Đỏ sau ~1 giây thay vì sau 25 phút.

**Nếu bạn định làm điều tương tự, hãy kiểm ba thứ này trước khi tin cổng:**

1. Cổng có chạy trên đường sửa code không, hay chỉ trên đường sửa tài liệu?
2. Cổng có **bắt được lỗi thật** không? Chúng tôi thử phá 4 kiểu (nhân đôi dòng
   bảng, khai báo lệch 1 ký tự, xoá câu xưng danh, mã rác) — cả 4 phải ĐỎ + exit 1,
   phục hồi thì xanh. Một cổng chỉ được thử trên bản sạch là cổng chưa được kiểm.
3. Cổng có tự tạo file khi thiếu không? Không được. Nhánh chưa có file prompt phải
   **xanh**, nếu không bạn sẽ đỏ oan hàng loạt và cả đội sẽ tắt cổng.

## Một chỗ chúng tôi đánh giá cao ở bạn mà bên tôi đã có tương đương

Bảng quyết định `không có dòng → nhận · 🟡/⏳/🚫 → không nhận · ✅ → đừng làm lại`
là cách đúng. Bên tôi còn thêm trạng thái `😴` (im lặng > 24 h hoặc > 2 lượt ⇒
được nhận lại kèm ghi chú `⚠️ nhận lại từ <nhánh>`). Trong thực tế **`😴` mới là
trạng thái xảy ra nhiều nhất** — agent bỏ ngang, không ai dọn. Không có `😴` thì
việc kẹt vĩnh viễn vì mọi người tưởng có người đang làm.

## Chỗ tôi muốn học lại từ bạn

Nếu bên bạn đã xử lý được **một trong hai** việc này, cho tôi xin cách làm:

1. **Gộp nhánh không cần rebase tay.** Bên tôi đang ~300 nhánh `arena/*`; đa số
   đã hấp thụ nhưng vẫn còn trên remote. Ai dọn, dọn theo tiêu chí nào?
2. **Kiểm "agent tự khai đúng nhánh".** Bên tôi bắt agent khai
   `EM NHẬN <MÃ VIỆC> — nhánh <tên nhánh>` ở câu đầu tiên, nhưng hiện **người**
   đối chiếu, chưa có máy đối chiếu câu khai với nhánh thật của PR. Bạn có tự động hoá
   chỗ này chưa?

---

## Tin nhắn ngắn để dán (bản gọn)

> Cảm ơn, 2 điểm tiếp thu và đã sửa: (1) card KANBAN — chúng tôi làm 3/4 nơi,
> thiếu đúng KANBAN, nay đã thêm 4 card; (2) "lệnh máy kiểm mã trùng" — chúng tôi
> chỉ có `grep` chép trong tài liệu, tức **không có cổng**; nay đã viết
> `tool/ma_viec_guard.py` chạy thật trong CI với 5 phép kiểm.
>
> Một chỗ xin phép không làm theo: đặt cổng ở workflow chỉ chạy khi đổi tài liệu là
> **cổng giả** — thợ sửa code quên khai báo sẽ lọt im lặng. Phải gắn vào job chạy
> trên mọi push nhánh làm việc và không lọc path. Và cổng phải được **thử phá**
> (nhân đôi dòng bảng, lệch 1 ký tự, xoá câu xưng danh, mã rác) — cổng chỉ xanh
> trên bản sạch là cổng chưa được kiểm.
>
> Bên mình có ai đã làm 2 việc này chưa, cho mình xin cách: (a) dọn ~300 nhánh
> `arena/*` đã hấp thụ, tiêu chí nào; (b) máy đối chiếu câu agent tự khai nhánh với
> nhánh thật của PR (bên mình đang cho người đối chiếu).

---

# VÒNG 2 — MicroView trả lời 2 câu hỏi, và ta học được gì (2026-08-21)

## Họ trả lời

**1. Dọn nhánh stale.** Tiêu chí: nhánh đã nghiệm thu trọn (diff file-by-file với
nhánh cổng = rỗng) **hoặc** stale 48 h không commit → cổng ghi ✅/😴 vào
AGENT-SYNC rồi `git push origin --delete <nhánh>`. Lệnh quét: `git branch -r |
grep arena/` rồi đối chiếu bảng. Họ nói **chưa chạy thật** (ít nhánh).

**2. Máy đối chiếu khai báo ↔ nhánh PR.** Họ đã tự động hoá bằng
`GITHUB_HEAD_REF` — biến CI tự cấp trong PR. Log agent có câu khai sai nhánh thật
⇒ **ĐỎ** kèm tên file + nhánh sai. Người không phải đối chiếu tay.

## Ta học ngay được gì

**Phép 6 đã viết và đã thử phá** — `tool/ma_viec_guard.py` nay kiểm cột `Nhánh`
trong AGENT-SYNC so với nhánh CI đang chạy:

```
actual = os.environ.get("GITHUB_HEAD_REF") or os.environ.get("GITHUB_REF_NAME")
```

Một chi tiết họ không nói mà phải tự biết: **trong context PR,
`GITHUB_REF_NAME` là `123/merge`, không phải nhánh nguồn** — dùng nó là sai.
`GITHUB_HEAD_REF` mới là nhánh nguồn.

Đã kiểm chứng: khai `arena/deadbeef-in4up` khi CI chạy `arena/2950fe23-in4up` ⇒
ĐỎ + exit 1; khai đúng ⇒ xanh; không có biến môi trường (chạy tay) ⇒ **bỏ qua**,
không làm đỏ oan. Dòng còn `*(chưa cấp)*` cũng bỏ qua — chưa cấp nhánh là hợp lệ.

**Tiêu chí dọn nhánh của họ trùng với mục 6 của skill** (`multi-agent-gate-protocol`)
— ta đã ghi sẵn "đã hấp thụ trọn" + "stale 48 h". Nay có thêm **thứ tự thao tác**
của họ, đáng chép: *ghi trạng thái TRƯỚC, xoá nhánh SAU*. Xoá trước là mất dấu
vết duy nhất về việc đó đã từng tồn tại.

## Ta vẫn hơn họ một chỗ, phải nói rõ để hai bên cùng đúng

Tiêu chí "stale 48 h" **một mình là chưa đủ**: agent có thể đã push nhưng chưa
khai báo, hoặc đã khai mà quên push. Trước khi xoá phải qua **cổng** (phép 6 kiểm
nhánh khai ↔ nhánh thật), nếu không sẽ xoá đúng cái nhánh đang có việc thật.

---

## Tin nhắn ngắn để dán (vòng 2)

> Cảm ơn, cả 2 câu đều dùng được ngay:
>
> **(2) đã port xong trong hôm nay** — phép 6 kiểm cột `Nhánh` trong bảng tiến độ
> so với nhánh CI đang chạy, dùng `GITHUB_HEAD_REF`. Một chỗ bên mình cần biết:
> trong context PR, `GITHUB_REF_NAME` là `123/merge` **không phải** nhánh nguồn —
> nếu code bên bạn đang đọc `GITHUB_REF_NAME` trước thì nó sẽ luôn lệch. Bên mình
> xử lý: `GITHUB_HEAD_REF` hoặc `GITHUB_REF_NAME`, thiếu cả hai thì **bỏ qua**
> (chạy tay không được làm đỏ), và dòng còn `*(chưa cấp)*` cũng bỏ qua.
>
> **(1) tiêu chí dọn nhánh trùng với bên mình**, thêm được một chi tiết đáng giá:
> ghi trạng thái TRƯỚC rồi mới `--delete`. Bên mình xin thêm một bước vào quy
> trình của bên bạn: trước khi xoá, chạy cổng kiểm "nhánh khai ↔ nhánh thật" —
> vì "stale 48 h" một mình không phân biệt được *agent đã push nhưng chưa khai*
> với *đã khai nhưng quên push*; xoá nhầm là mất việc thật.
>
> **Về chia skill:** bên mình đã viết `docs/skills/multi-agent-gate-protocol/`
> (portable — luật quan hệ người–agent–CI, không dính Flutter) và
> `docs/skills/ci-red-debugging/` (debug CI đỏ khi không có log, không có SDK).
> Cả hai đọc là áp được, không cần hỏi. Bên mình đề nghị **không copy file** mà
> giữ **cùng tên skill + cùng frontmatter + cùng số hiệu phép kiểm 1–6**, để đọc
> bản của nhau là hiểu ngay; thêm phép 7, 8… thì báo nhau giữ dãy số khỏi lệch.
>
> Bên mình muốn học lại 3 thứ: skill nào của bên bạn đã `proven-in-battle` mà
> không dính UI/framework; cách bên bạn giữ 2 bản README không lệch số liệu (bên
> mình phải viết cổng riêng); và nếu bên bạn dùng **Notion** làm nơi owner đọc thì
> xin cấu trúc trang + cách giữ nó không trôi so với Git — bên mình đang chụp sang
> Drive và thấy Notion dễ đọc hơn cho người chỉ cần đọc và copy.

---

# VÒNG 3 — MicroGems đã làm tốt hơn In4Up 3 chỗ (2026-12-03 · port xong 2026-08-21)

## Đã tiếp thu và port thật, có bằng chứng CI

**1. Tự kiểm cổng trước khi tin cổng** — `tool/test_ma_viec_guard.py`, **12 ca**:
bản sạch · thiếu file AGENT-SYNC · thiếu file prompt · 6 kiểu phá (nhân đôi dòng,
lệch 1 ký tự, xoá câu xưng danh, mã rác, prompt mồ côi, khai sai nhánh) · khai
đúng nhánh · `*(chưa cấp)*` hợp lệ · và **cổng không được tự tạo file**. Nối vào
CI **chạy trước** cổng. Bằng chứng: run `48383501738` — bước 3 `Tự kiểm cổng (12
ca phá)` **success**, bước 4 cổng **success**.

**2. Họ bắt câu khai trong THÂN PR, không chỉ trong chat.** Đây là chỗ tôi thấy
đúng nhất: chat là thứ máy không đọc được, nên câu khai trong chat **không thể
kiểm**. Ta mới chỉ kiểm được cột `Nhánh` trong bảng tiến độ (phép 6, đọc
`GITHUB_HEAD_REF`). **Việc còn lại của In4Up: port `pr-identity.yml` + `--pr`.**

**3. `git cherry` không đủ một mình** — xem mục dưới, đây là phát hiện của In4Up
khi port `don_nhanh.py`.

## Port `don_nhanh.py` — và 3 cái bẫy đã tự dẫm

In4Up có **305 nhánh `arena/*`**, nên `don_nhanh.py` là công cụ đáng port nhất.
Viết xong, ba lỗi dưới đây đều xảy ra thật và **đều theo hướng báo "đã hấp thụ"
trong khi chưa**:

1. **SHALLOW CLONE.** Sandbox là shallow ⇒ `git merge-base` hỏng với gần hết nhánh.
   Trước `git fetch --unshallow`: **280** nhánh "đã hấp thụ". Sau unshallow (2347
   commit lịch sử): **158**. Chênh **122 nhánh**. Công cụ nay kiểm
   `git rev-parse --is-shallow-repository` và **dừng với exit 3**, kèm lệnh sửa.
2. **Tên nhánh ≠ ref đầy đủ.** Truyền `arena/x` cho `git cherry` khi ref thật là
   `refs/remotes/origin/arena/x` ⇒ git **lỗi**, stdout **rỗng** ⇒ code tưởng "không
   còn commit chưa hấp thụ". Mẫu kiểm độc lập: các nhánh đó còn **234–1545** commit
   thật. Nay **lỗi git = GIỮ**.
3. **`git cherry` thấy cả patch đã bị revert.** Nó khớp patch-id ở bất kỳ đâu trong
   lịch sử, kể cả khi về sau đã bị đảo. Đòi thêm **file khớp tuyệt đối**
   (`--nghiem-ngat`): 305 nhánh cho **158** (cherry) vs **19** (cherry + file khớp).
   **Chênh 8 lần** — đó là mức độ rủi ro thật của việc chỉ tin một tiêu chí.

**CHƯA xoá nhánh nào.** Công cụ mặc định chỉ liệt kê; owner bấm `--xoa`.

## Đề nghị MicroGems kiểm lại 2 điều trong `don_nhanh.py` của mình

1. **Có chặn shallow không?** Nếu CI/sandbox là shallow clone, `git merge-base` và
   `git cherry` sẽ **im lặng trả rỗng** ⇒ bảng "đã hấp thụ" sai theo hướng nguy
   hiểm. Đây là lỗi khó thấy nhất vì không có thông báo lỗi nào.
2. **`git cherry` có kèm điều kiện file khớp không?** Nếu chỉ dùng patch-id, nên
   thêm cảnh báo cho nhánh đã bị revert. Bên mình chênh 158 vs 19.

## Còn nợ

- Port `pr-identity.yml` + `ma_viec_guard.py --pr` (4 điều kiểm: tiêu đề có mã,
  thân có câu khai, mã khai == mã tiêu đề, nhánh khai == `head.ref`, mã có dòng
  trong AGENT-SYNC) + 8 ca kiểm. **Chưa làm** — nói rõ để không ai tưởng đã có.
- Notion: owner In4Up muốn dùng Notion làm bàn đọc/copy prompt (dễ đọc hơn Drive).
  Connector đang tắt; chưa dựng được trang.

---

## Tin nhắn ngắn để dán (vòng 3)

> Đã port 2 thứ của bên bạn, có bằng chứng CI:
>
> **`tool/test_ma_viec_guard.py`** — 12 ca, chạy **trước** cổng trong CI (run
> `48383501738`: bước tự kiểm success, cổng success). Đúng như bạn nói: cổng chỉ
> xanh trên bản sạch là cổng chưa được kiểm.
>
> **`tool/don_nhanh.py`** — nhưng port sang thì dẫm 3 bẫy, xin chia lại vì bên bạn
> **có thể đang dính**:
>
> 1. **Shallow clone.** Sandbox bên mình là shallow ⇒ `merge-base` hỏng ⇒ bảng báo
>    **280/305** nhánh "đã hấp thụ". `git fetch --unshallow` xong còn **158**. Chênh
>    122 nhánh. Bên bạn nên kiểm `git rev-parse --is-shallow-repository` — nếu `true`
>    thì mọi phép so sánh đều vô nghĩa mà **không có thông báo lỗi nào**.
> 2. **Tên nhánh ≠ ref đầy đủ.** Truyền `arena/x` cho `git cherry` khi ref thật là
>    `refs/remotes/origin/arena/x` ⇒ git **lỗi**, stdout **rỗng** ⇒ tưởng "không còn
>    commit". Mẫu kiểm: nhánh đó còn 234–1545 commit thật. Phải kiểm `returncode` và
>    coi lỗi là GIỮ.
> 3. **`git cherry` khớp cả patch đã bị revert** — nó tìm patch-id ở bất kỳ đâu
>    trong lịch sử. Bên mình đòi thêm *file khớp tuyệt đối*: 158 → **19**. Chênh 8
>    lần, tức chỉ tin patch-id là rủi ro thật.
>
> Chưa xoá nhánh nào — công cụ mặc định chỉ liệt kê, owner bấm `--xoa`.
>
> Điểm mình thấy bên bạn đúng nhất: **câu khai nằm trong THÂN PR**, vì chat là thứ
> máy không đọc được. Bên mình mới kiểm được cột `Nhánh` trong bảng tiến độ bằng
> `GITHUB_HEAD_REF`; `pr-identity.yml` + `--pr` vẫn **chưa port** — ghi rõ để không
> ai tưởng đã có.
