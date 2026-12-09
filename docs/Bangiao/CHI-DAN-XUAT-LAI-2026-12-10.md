# CHỈ DẪN XUẤT LẠI — 2026-12-10 (viết lại từ đầu, không dựa vào tin nhắn cũ)

> Tệp này thay thế mọi chỉ dẫn rải rác trong tin nhắn. Nếu chỉ đọc một tệp, đọc tệp này.
> Bốn phần: **A. agent thẩm mỹ · B. prompt 4 việc tab Đọc · C. luật rebase/land · D. việc đang mở**.

---

# A. AGENT THẨM MỸ ĐÃ CÓ — không phải làm mới

## A.1 Nó nằm ở đâu

| Thứ | Đường dẫn | Trạng thái |
|---|---|---|
| Skill thẩm mỹ (bản chính) | `docs/skills/aesthetic-consolidation/SKILL.md` | ✅ đã có, `version: 1.0.0`, `maturity: draft` |
| Đã đăng ký cho agent | `AGENTS.md` mục "Skills" | ✅ đã đăng ký |
| 5 skill nền khác đã có | `docs/skills/{design-tokens, frontend-design, ui-ux-pro-max, ci-red-debugging, multi-agent-gate-protocol}/` | ✅ |
| Prompt 4 việc tab Đọc | `docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md` | ✅ đã cập nhật quyết định của anh |

**Cách dùng:** câu lệnh cho agent con là *"đọc `docs/skills/aesthetic-consolidation/SKILL.md`
trước, rồi làm `<MÃ VIỆC>` theo prompt"*. Không cần dán nội dung skill vào tin nhắn —
agent đọc từ repo.

## A.2 Skill đó nói gì (3 câu cốt lõi)

1. **Tối giản không phải ít chi tiết — mà là ít chi tiết TRANH NHAU.** 40 chi tiết xếp
   đúng thứ tự thì vẫn sạch; 5 chi tiết cùng hét lên một lúc là rối.
2. **Bình thường đơn giản, cần thì phức tạp** — mặc định một đường; tuỳ chọn ẩn đi.
3. **Mọi thay đổi phải có lý do đo được** — không có ảnh chụp trước/sau thì không tính.

Quy trình 5 bước trong skill: chụp ảnh thật → kiểm kê từng thành phần → gộp/xoá →
xếp lại thứ tự ưu tiên thị giác → tự hỏi *"tôi đã BỎ ĐƯỢC cái gì?"*. Nếu câu trả lời là
"không bỏ gì, chỉ thêm" thì chưa đạt.

## A.3 Việc anh cần làm để nó thành "agent chuyên trách"

Skill đã có, nhưng chưa có **nhánh riêng** cho người thẩm mỹ. Hai lựa chọn:

- **Khuyến nghị:** giao thẩm mỹ như **một mã việc** (`AUDIT-…` hoặc `READ-…`), agent
  nhận mã đó đọc skill ở trên. Không mở "vai" riêng — mọi thứ đã đi qua mã việc, mở
  vai riêng là mở thêm một đường trạng thái thứ hai.
- Không khuyến nghị: nhánh `arena/<id>-in4up` chuyên thẩm mỹ chạy dài — sẽ đụng mọi
  file UI mà agent khác đang sửa, đúng cái ràng buộc "không restyle lén màn hình người
  khác đang làm".

---

# B. PROMPT 4 VIỆC TAB ĐỌC — đã sửa theo quyết định của anh

Tệp: **`docs/Bangiao/PROMPT-4-VIEC-READ-2026-12-10.md`** (self-contained, có mã việc,
có câu xưng danh bắt buộc). Thứ tự làm: **P1 → P2 → P3 → P4**, không nhảy.

| # | Mã việc | Việc | Trạng thái chốt |
|---|---|---|---|
| P1 | `READ-FOCUS-003` | Chế độ đọc một dòng chưa "tập trung"; nút chuyển câu nằm trên gây bất lợi | mở |
| P2 | `READ-RESUME-002` | Hỏi "Tiếp tục phát?" mỗi lần bấm phát làm giảm nhịp nghe | mở — **cần `docs/contracts/undo-v1.md` trước** (điều kiện của anh) |
| P3 | `READ-COLOR-004` | Tô màu loại từ chưa thẩm mỹ | ✅ **chốt HƯỚNG A** — gom từ cùng màu *liền nhau* thành MỘT khối nền, không tô từng từ rời |
| P4 | `READ-HORIZ-001` | Đọc ngang | ✅ **chốt (a) PHÂN TRANG NGANG, là TUỲ CHỌN** |

## B.1 `READ-HORIZ-001` — trả lời câu anh hỏi: **đúng, mặc định vẫn là dọc**

"Phân trang ngang" là **công tắc mặc định TẮT**. Ai không bật thì trải nghiệm **y hệt
hôm nay**, không được đổi một chi tiết nào. Bật thì lật từng trang theo chiều ngang kiểu
sách, nhưng **văn bản trong mỗi trang vẫn chảy dọc** — chỉ cách *chuyển trang* là ngang.

5 ràng buộc bắt buộc khi làm (đã ghi trong prompt):

1. Không phá tô màu / chạm từ / **chọn nhiều từ**.
2. Vị trí đọc lưu theo **`lineIndex`**, không theo số trang (số trang đổi khi đổi cỡ chữ).
3. Đổi cỡ chữ / giãn dòng khi đang bật: tính lại số trang mà **không nhảy mất chỗ đang đọc**.
4. TTS đang đọc phải **tự lật** sang trang chứa câu đang đọc.
5. Vuốt ngang **không được nuốt** cử chỉ chọn nhiều từ — đây là chỗ dễ hỏng nhất, **phải có test**.

## B.2 `READ-COLOR-004` — hướng A, cụ thể

Nhóm các `AnalyzedWord` **liên tiếp** có cùng `getColor(colorMode)` thành một nhóm, dựng
**một** `Container` nền cho cả nhóm (bo góc 12 — khớp `text_line_widget.dart`), **bỏ
padding riêng từng từ**, bên trong vẫn giữ `onTap` / `onLongPressStart` của từng từ.

Phải giữ: `HitTestBehavior.opaque` + `onLongPressMoveUpdate` (chọn nhiều từ) và **cuộn
trang dọc**. Bắt buộc 2 test: chọn nhiều từ vẫn chạy, cuộn dọc không đổi.

---

# C. LUẬT REBASE / LAND — bản đầy đủ (anh nói "rebasestone", trong repo không có chữ đó)

Trong repo **không tồn tại** thuật ngữ "rebasestone". Cái gần nhất — và là thứ anh cần —
là **luật land tuyến tính**. Ba tầng, đọc theo thứ tự:

## C.1 Luật gốc (bất biến): `docs/GOVERNANCE.md` §4 + §4b

- **251e và `main` là lịch sử TUYẾN TÍNH, không ngoại lệ.**
- **KHÔNG force-push / squash-rewrite / filter-branch trên `main`.** `main` đã bị rewrite
  3 lần trước đây; từ 2026-08-21 là cam kết không làm nữa.
- Đồng bộ nội dung giữa các nhánh = **path-checkout** (`git checkout origin/<nhánh> -- <files>`),
  **không** merge chéo các lineage đã squash (base chung sai ⇒ conflict giả hàng chục file).
- **Không `rebase -f` lịch sử ĐÃ ĐẨY.** Đã đẩy rồi thì chỉ append.
- §6: mỗi task xong ⇒ cập nhật `KANBAN` + `PLAN` trong **1 commit** ("checkpoint kế thừa").

## C.2 Luật cho nhánh con → 251e (để land được tuyến tính)

Nguyên văn hiện hành trong `docs/project/beta-1.29.0/README.md` §2 — áp dụng cho mọi
nhánh con, không riêng beta:

1. **Một commit cho một mã việc.** Không gộp 3 việc vào 1 commit; không tách 1 việc
   thành 6 commit "wip".
2. **KHÔNG merge commit.** Cấm `git merge`, cấm `git pull` (= merge). **Chỉ `git rebase`.**
3. Trước khi push lần cuối: `git rebase origin/arena/01a0251e-in4up` (nhánh cổng có thể đã tiến).
4. Tối đa **1 commit phụ** cho tài liệu của chính việc đó.
5. Tiêu đề commit **bắt đầu bằng mã việc**: `fix(READ-COLOR-004): …` — cổng CI đọc dòng này.
6. `--force-with-lease` **chỉ** trên nhánh của mình; **không bao giờ** force lên nhánh cổng.

**Vì sao khắt khe:** nhánh cổng land bằng `git merge --ff-only` sau khi nhánh con rebase
⇒ lịch sử là một đường thẳng ⇒ `main` nhận nguyên khối, không sinh conflict giả.

## C.3 Quy trình land thực tế (đúng thứ tự, không tắt bước)

```bash
# 1. Lấy tip mới nhất của nhánh cổng
git fetch origin arena/01a0251e-in4up

# 2. Rebase nhánh mình lên tip đó (KHÔNG merge)
git rebase origin/arena/01a0251e-in4up

# 3. Nếu conflict ở file do cổng sở hữu (AGENT-SYNC.md, KANBAN.md, README*):
#    giải theo TỪNG DÒNG, giữ dòng của mình; KHÔNG lấy nguyên cả khối "bên này/bên kia".
#    Kiểm lại:   grep -n '^<<<<<<<\|^>>>>>>>' -r . --include=*.md --include=*.dart

# 4. Chạy đủ cổng ở máy TRƯỚC khi đẩy (4 cổng hiện có)
python3 tool/ma_viec_guard.py --check
python3 tool/test_ma_viec_guard.py
python3 tool/kanban_index.py --check
python3 tool/refresh_readme_stats.py --check

# 5. Đẩy bằng lease, chỉ lên nhánh của mình
git push --force-with-lease origin HEAD:arena/<session-id>-in4up

# 6. Mở PR: base = arena/01a0251e-in4up  (KHÔNG phải main)
#    Thân PR bắt buộc có câu khai danh tính:
#       CON NHẬN `<MÃ VIỆC>` — nhánh `<nhánh>`
#    (từ nay có cổng pr_identity.yml kiểm câu này)

# 7. Land: land tuyến tính, KHÔNG merge commit
gh pr merge <số> --rebase        # hoặc hub ff-only từng nhánh sau khi rebase
```

## C.4 Ba lỗi đã gặp thật — đừng lặp

| Lỗi | Triệu chứng | Cách đúng |
|---|---|---|
| Tạo nhánh tạm bằng `git checkout -B tmp-339` | con trỏ làm việc bị dời, commit xây trên base cũ, push bị từ chối | cứu bằng `git rebase --onto origin/<hub> <base-cũ> <nhánh>` |
| Conflict ở `AGENT-SYNC.md` giải theo khối | mất dòng của bên kia | giải **theo từng dòng**, đối chiếu số cột pipe |
| `git cherry <hub> arena/x` im lặng sai | refs là `refs/remotes/origin/...` ⇒ báo "đã hấp thụ" sai | dùng ref đầy đủ + kiểm `returncode`; lỗi ⇒ GIỮ nhánh |

## C.5 Điều kiện land (không phải "CI xanh là xong")

- Cổng CI xanh **chưa đủ**. Phải có **nghiệm thu**: ảnh chụp màn hình thật, số đo, hoặc
  chủ dự án chạy thử. Sandbox không có Flutter/Dart SDK ⇒ **CI là oracle duy nhất ở đó**,
  còn máy thật thì do anh.
- Thẻ KANBAN chỉ được đổi sang `done` khi có nghiệm thu, không phải khi CI xanh.

---

# D. VIỆC ĐANG MỞ — trạng thái thật lúc viết tệp này

## D.1 PR draft #340 — checks đã XANH (anh nói "chưa xác nhận", giờ xác nhận được)

Nhánh `arena/92c80c93-in4up` → base `arena/01a0251e-in4up`. **1 commit `b44a4347`,
không có merge commit** ⇒ đúng luật C.2.

**14 check, tất cả `pass`**, gồm: `analyze-and-locale-test` (9m44s) · `Bảng màu & token` ·
`Test hoà sắc (flutter)` · `guard` · `build` · `web-build-validation` ·
`read-translation-regressions` · `knowledge-regressions` · `vocabulary-tools` ·
`mlkit-language-regressions` · `review-audio-regressions` · `around-me-native` ·
`vocabulary-form-regressions`. (`build-and-publish` = `skipping`, bình thường với PR.)

⇒ **`flutter test` ĐÃ xanh.** Câu "chưa xác nhận Flutter test xanh" nay không còn đúng.

## D.2 Nhưng #340 chưa đủ điều kiện land — 2 lý do cứng

1. **Thiếu nghiệm thu** theo C.5: chưa có ảnh runtime hai nền. Không có ảnh ⇒ chưa land.
2. **#340 đụng file nam châm** — `README.md`, `README.vi.md`,
   `.github/workflows/app_analyze.yml`, cộng
   `lib/core/language/generated_priority_native_pack.dart`. Theo luật của anh, `README*`
   chỉ cổng được ghi. **Không cổng nào đỏ vì việc này** — đây là lỗ hổng thật, không phải
   lỗi của agent #340 (họ không có cổng nào báo).

**Khuyến nghị của tôi:** viết cổng chặn file nam châm **trước** khi land #340, nếu không
mỗi PR sau lại tự do sửa README/workflow dùng chung và số liệu README sẽ trôi.

## D.3 Các mục #340 tự khai còn thiếu (ghi nhận, chưa xử lý)

S1/W1 · hàng nút · OPP · bản dịch có marker cam. Đúng như họ viết: **không tuyên bố khớp
Eudic** khi còn 4 mục này.

## D.4 Việc khác đang mở

| Việc | Trạng thái |
|---|---|
| Gói `tool/agent-kit/` (VERSION 1.0.0) + `pr_identity.yml` + `ma_viec_guard.py --pr` | ✅ đã push; tự kiểm **24/24**; CI run `48404513411` 3 bước cổng `success` |
| `pr_identity.yml` chạy thật trên GitHub | ⏳ **chưa** — chỉ chạy khi có `pull_request`; mới thử local 8 ca |
| Cổng chặn file nam châm | ❌ chưa có — xem D.2 |
| Drive: `01-QUY-TRINH-KHOP-LENH.md` + `SNAPSHOT-AGENT-SYNC` | ⏳ chờ làm mới |
| Hộp thư Notion đa agent | ✅ đã dùng + cải thiện; THƯ 4 đã gửi MicroView |
| R3D-V1 (A1–A6) | ❌ chưa khởi động — chờ anh chốt phê chuẩn |
| QA `MASCOT-LIPSYNC-001` trên máy thật | ⏳ chờ anh |

---

*Tệp này ghi ngày 2026-12-10. Nếu nội dung lệch với repo, repo đúng — sửa lại tệp này.*
