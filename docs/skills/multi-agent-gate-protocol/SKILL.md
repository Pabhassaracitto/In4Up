---
name: multi-agent-gate-protocol
version: 1.0.0
language: vi
maturity: proven-in-battle
description: >
  Vận hành NHIỀU agent song song trên MỘT repo mà không giẫm chân nhau: mã việc
  duy nhất, cổng giữ độc quyền file nóng, luật nghiệm thu "hấp thụ thật", và
  CỔNG MÁY kiểm khai báo thay vì tin lời agent. Dùng khi owner/stakeholder giao
  việc cho nhiều phiên agent và phải tự trả lời "việc nào xong, nhánh nào đóng".
use_when:
  - Nhiều agent/phiên cùng làm một repo, owner không theo dõi nổi tiến độ
  - Owner hỏi "nhánh nào ứng với prompt nào", "đóng nhánh nào", "xong chưa"
  - Cần biết một agent có làm trùng việc agent khác đã làm không
  - Repo có nhiều nhánh mồ côi sau khi hấp thụ
do_not_use_when:
  - Chỉ một agent, một nhánh → dùng git bình thường, đừng dựng nghi lễ
  - Chưa có cổng (một nhánh "trunk" do một người/agent giữ) → dựng cổng trước
origin: phiên In4Up 2026-08-21 — 303 nhánh arena/*, 4 việc song song, phát hiện
  lỗ "có lệnh kiểm nhưng không có cổng kiểm" khi đối chiếu góp ý dự án MicroView
---

# SKILL — Vận hành nhiều agent quanh một cổng

## 0. Chân lý nền tảng

**Lời agent không phải bằng chứng.** Thứ duy nhất tin được là thứ đã `push` và
đọc được từ ngoài. Mọi nghi lễ trong skill này tồn tại để trả lời đúng ba câu:
*ai đang làm gì · tới đâu · đóng cái gì* — mà **không cần đọc code**.

Hệ quả trực tiếp: nếu một luật chỉ nằm trong tài liệu, nó **không tồn tại**. Luật
phải có **cổng máy** hoặc có **thứ không thể bỏ qua** (CI đỏ, không merge được).

## 1. Ba vai — đừng để lẫn

| Vai | Là ai | Được làm gì | KHÔNG được làm |
|---|---|---|---|
| **Cổng** | một nhánh trunk + một agent giữ nó | nghiệm thu, hấp thụ, sửa file nóng, đóng PR | tự viết code của một việc đang giao |
| **Thợ** | mỗi phiên agent một nhánh | code + test trong vùng được giao | sửa file cổng giữ, sửa dòng của thợ khác |
| **Owner** | người quyết | chốt ưu tiên, nghe/nhìn sản phẩm, giao việc | mở nhánh, đối chiếu tay, nhớ chuỗi hex |

**File cổng giữ độc quyền** (thợ tuyệt đối không sửa): `README*`, trạng thái
(`KANBAN.md`), bảng tiến độ (`AGENT-SYNC.md`), `pubspec.yaml`, file sinh tự động.
Đây là **toàn bộ** cách chống xung đột merge — không phải rebase giỏi, mà là
**không ai cùng sửa một file**.

## 2. Mã việc — một chuỗi, nhiều nơi

Dạng `<VÙNG>-<SỐ>-<VIỆC>` (vd `TTS-001-VOICE-FOLDER`), xuất hiện **giống hệt
từng ký tự** ở: tiêu đề prompt · subject commit đầu · cột đầu bảng tiến độ ·
card trạng thái.

Vì sao phải giống hệt: một ký tự lệch là `grep` không ra, và người tiếp theo
tưởng việc chưa ai làm.

**Bảng quyết định của agent mới** (2 lệnh đầu phiên):

```bash
grep '<MÃ>' docs/project/AGENT-SYNC.md
git log --oneline --all --grep='<MÃ>' | head -5
```

| Kết quả | Nghĩa | Hành động |
|---|---|---|
| không có dòng nào | việc chưa ai nhận | **nhận**, commit ĐẦU TIÊN chỉ thêm dòng 🟡 của mình |
| 🟡 / ⏳ / 🚫 | có người đang làm / chờ owner | **KHÔNG nhận** |
| ✅ | xong rồi | **đừng làm lại** |
| 😴 (im > 24 h hoặc > 2 lượt) | bỏ ngang | **được nhận lại**, ghi `⚠️ nhận lại từ <nhánh>` |

`😴` là trạng thái **xảy ra nhiều nhất** trong thực tế. Thiếu nó thì việc kẹt
vĩnh viễn vì ai cũng tưởng có người đang làm.

## 3. Xưng danh — chống "owner không biết nhánh nào"

Tên nhánh do hệ thống cấp thường vô nghĩa (`arena/2950fe23-in4up`). Owner không
nhớ nổi, nên không biết đóng nhánh nào.

**Luật:** câu ĐẦU TIÊN trong báo cáo đầu tiên của mỗi thợ, nguyên văn:

> **EM NHẬN `<MÃ VIỆC>` — nhánh `arena/<sha>-in4up`**

và **nhúng luật này vào chính prompt**, trước cả bước khớp lệnh — kèm lý do, để
thợ không tự ý bỏ qua.

Phía cổng giữ một **sổ cấp nhánh** (mã việc ↔ nhánh ↔ PR ↔ trạng thái) ở nơi
owner mở bằng điện thoại được. Sổ đó là **một chiều: cổng ghi, owner đọc**.

## 4. Cổng máy — 6 phép kiểm tối thiểu

Đây là phần **đắt giá nhất** và cũng là phần dễ tự lừa nhất. Viết
`tool/<ten>_guard.py`, chạy `--check`, exit 1 khi có lỗi ĐỎ:

| # | Phép kiểm | Mức |
|---|---|---|
| 1 | **Mã trùng** — cùng mã ở ≥2 dòng bảng tiến độ | ĐỎ |
| 2 | **Mã mồ côi** — có ở bảng tiến độ, không có trong file prompt | VÀNG |
| 3 | **Prompt lệch** — tiêu đề `# <MÃ> —` ≠ dòng `**Mã việc:**` | ĐỎ |
| 4 | **Thiếu xưng danh** — khối prompt không có `EM NHẬN` | ĐỎ |
| 5 | **Mã sai dạng** — vùng không nằm trong danh sách cho phép | ĐỎ |
| 6 | **Nhánh khai** — cột `Nhánh` ≠ nhánh CI đang chạy | ĐỎ |

### Phép 6 làm thế nào (không cần đọc log agent)

CI **tự cung cấp** nhánh thật:

```python
actual = os.environ.get("GITHUB_HEAD_REF") or os.environ.get("GITHUB_REF_NAME")
```

- **PR** → `GITHUB_HEAD_REF` = nhánh **nguồn**. (`GITHUB_REF_NAME` trong context
  PR là `123/merge` — dùng nó là sai.)
- **push** → `GITHUB_REF_NAME` = nhánh vừa push.
- Không có biến nào (chạy tay) → **bỏ qua**, không làm đỏ.

Dòng còn ghi `*(chưa cấp)*` thì **bỏ qua**: chưa cấp nhánh là trạng thái hợp lệ.
Làm đỏ nó sẽ khiến cả đội tắt cổng.

### Ba câu tự kiểm trước khi tin cổng

1. **Cổng có chạy trên đường sửa mã không?** Nếu chỉ gắn vào workflow chạy khi
   đổi tài liệu, thợ sửa source mà quên khai báo sẽ **lọt im lặng** ⇒ cổng giả.
2. **Cổng có bắt được lỗi thật?** Phải **thử phá**: nhân đôi một dòng bảng ·
   khai lệch 1 ký tự · xoá câu xưng danh · chèn mã rác · khai sai nhánh. Cả 5
   phải ĐỎ + exit 1, phục hồi thì xanh. *Cổng chỉ xanh trên bản sạch là cổng
   chưa được kiểm.*
3. **Cổng có tự tạo file khi thiếu không?** Không được. Nhánh chưa có file phải
   **xanh**, nếu không sẽ đỏ oan hàng loạt và bị tắt.

## 5. Nghiệm thu = hấp thụ thật, không phải "thấy CI xanh"

Nhận nhánh thợ, rồi:

1. **Rebase lên trunk trước** — không bao giờ `git apply` diff đã trôi.
2. **Đối chiếu file-by-file**: mỗi file trong PR có tồn tại ở trunk chưa? Đây là
   phép duy nhất chứng minh "đã hấp thụ".
3. Chạy lại cổng máy + các cổng số liệu (README/thống kê) — sửa xong mới push.
4. **Chỉ sau đó** đóng PR, kèm comment nêu bằng chứng (file nào đã có ở trunk).

Bài học thật: một PR "CI xanh" đã bị đóng hai lần vì tưởng xong, trong khi patch
cũ đã bị vá đè — **không cherry-pick lại patch cũ** khi đã có bản vá mới hơn.

## 6. Dọn nhánh — tiêu chí, không dọn theo cảm giác

Chỉ xoá khi **đã chứng minh trọn**:

- **Tiêu chí 1 — đã hấp thụ trọn:** diff file-by-file với trunk = **rỗng**.
- **Tiêu chí 2 — stale:** không commit nào trong **48 h** (hoặc > 2 lượt agent).
  Ghi `😴` vào bảng tiến độ trước, rồi mới xoá.

```bash
# liệt kê nhánh remote cần đối chiếu
git ls-remote --heads origin 'refs/heads/<prefix>/*' | wc -l
# xoá SAU khi đã ghi trạng thái + đã đóng PR tương ứng
git push origin --delete <nhánh>
```

### Ba cái bẫy đã thực sự gây kết luận sai (đo trên 305 nhánh, 2026-08-21)

Công cụ hoá việc dọn nhánh rất dễ **tự tin sai**. Ba lỗi dưới đây đều đã xảy ra
thật và đều theo hướng nguy hiểm: **báo "đã hấp thụ" trong khi chưa**.

1. **SHALLOW CLONE.** Sandbox thường chỉ có `.git/shallow`. `git merge-base` hỏng
   với phần lớn nhánh ⇒ mọi phép so sánh vô nghĩa. Kiểm bằng
   `git rev-parse --is-shallow-repository`; nếu `true` thì **dừng**, `git fetch
   --unshallow origin` rồi làm lại. Ở repo này, trước khi unshallow: 280 "đã hấp
   thụ"; sau khi unshallow: **158** — chênh 122 nhánh.
2. **Tên nhánh vs ref đầy đủ.** Truyền `arena/x` cho `git cherry` khi ref thật là
   `refs/remotes/origin/arena/x` ⇒ git **lỗi**, stdout **rỗng** ⇒ code tưởng
   "không còn commit chưa hấp thụ". Mẫu kiểm cho thấy các nhánh đó còn 234–1545
   commit thật. Luôn kiểm `returncode`, và coi lỗi là **GIỮ**.
3. **`git cherry` thấy patch đã bị revert.** Nó khớp patch-id ở bất kỳ đâu trong
   lịch sử, kể cả khi về sau đã bị đảo. Đòi thêm bằng chứng *file khớp tuyệt đối*:
   repo này 158 (cherry) → **19** (cherry + file khớp). Hai con số cách nhau 8 lần
   là mức độ rủi ro thật của việc chỉ tin một tiêu chí.

**Luật rút ra:** mặc định **chỉ liệt kê**; chỉ xoá khi *đã hấp thụ* **và** *không
còn PR mở* **và** *im lặng ≥ 3 ngày*; dùng chế độ nghiêm ngặt (thêm bằng chứng nội
dung) cho lần chạy đầu; và **owner bấm nút xoá**, không phải agent.

**Không xoá trước khi ghi trạng thái** — xoá trước là mất dấu vết duy nhất về
việc đó đã từng tồn tại.

## 7. Nơi owner ĐỌC (quan trọng ngang phần code)

Owner không đọc repo trên điện thoại. Ba tầng, đừng trộn:

| Tầng | Nơi | Ai ghi | Vai trò |
|---|---|---|---|
| Nguồn sự thật | repo (`AGENT-SYNC`, trạng thái) | cổng | duy nhất đúng |
| Bản chụp để đọc | Drive/Notion | **cổng**, một chiều | tiện mở, có ngày + SHA |
| Prompt để dán | cùng chỗ bản chụp | cổng | owner **copy nguyên khối** |

Bản chụp luôn có **tiền tố ngày + SHA** để ba tháng sau không ai nhầm là bản
sống. **Không** dùng Drive/Notion làm kênh agent-to-agent: sandbox agent thường
chỉ ra được `github.com`/`api.github.com`/registry — **không** có `googleapis.com`
hay `notion.so`. Kênh trao đổi thật giữa agent là file trong repo.

## 8. Sai lầm đã trả giá (đừng lặp)

- **Nhắc nhở suông thay cho cổng.** "Nhớ khai mã việc" = sẽ quên. Phải đỏ CI.
- **Đặt cổng ở workflow không chạy trên đường sửa mã** ⇒ cổng giả.
- **Tin "CI xanh" là "xong".** CI xanh chứng minh biên dịch + test, KHÔNG chứng
  minh đã hấp thụ vào trunk, và không chứng minh app chạy được.
- **Nhận việc khi bảng ghi 🟡/⏳.** Hai agent cùng làm = hai bản vá đánh nhau.
- **Để agent thứ hai ghi vào file cổng.** Xung đột merge sinh ra từ đây, không từ
  thiếu công cụ.
- **Cherry-pick lại patch đã bị vá đè.** Kiểm lịch sử trước, không kiểm cảm giác.
